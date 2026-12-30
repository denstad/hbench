require "json"

class ServiceGroup
  property errors : Int64 = 0_i64
  property bytes : Int64 = 0_i64
  property lats = Array(Int64).new
end

def parse_u64(s : String) : Int64?
  return nil unless /\A[0-9]+\z/.matches?(s)
  s.to_i64?
end

header_seen = false
matched = 0_i64
filtered = 0_i64
malformed = 0_i64
groups = Hash(String, ServiceGroup).new

STDIN.each_line do |raw|
  line = raw.strip
  next if line.empty? || line.starts_with?('#')
  if !header_seen && line == "ts,env,service,path,status,latency_ms,bytes"
    header_seen = true
    next
  end

  parts = line.split(',')
  if parts.size != 7
    malformed += 1
    next
  end

  ts = parse_u64(parts[0])
  env, svc, path = parts[1], parts[2], parts[3]
  status = parse_u64(parts[4])
  lat = parse_u64(parts[5])
  nbytes = parse_u64(parts[6])

  if ts.nil? || env.empty? || svc.empty? || path.empty? ||
     status.nil? || status < 100 || status > 599 || lat.nil? || nbytes.nil?
    malformed += 1
    next
  end

  if env != "prod" || path == "/health"
    filtered += 1
    next
  end

  matched += 1
  g = groups[svc] ||= ServiceGroup.new
  g.errors += 1 if status >= 500
  g.bytes += nbytes
  g.lats << lat
end

services = groups.map do |name, g|
  lats = g.lats.sort
  cnt = lats.size.to_i64
  idx = ((95_i64 * cnt + 99_i64) // 100_i64 - 1_i64).clamp(0_i64, cnt - 1_i64)
  {
    service: name,
    count:   cnt,
    errors:  g.errors,
    bytes:   g.bytes,
    min_ms:  lats.first,
    avg_ms:  lats.sum // cnt,
    p95_ms:  lats[idx],
    max_ms:  lats.last,
  }
end

services.sort_by! { |r| {-r[:errors], -r[:p95_ms], r[:service]} }

report = {
  matched:   matched,
  filtered:  filtered,
  malformed: malformed,
  services:  services,
}
puts "RESULT=#{report.to_json}"
