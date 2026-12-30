require "json"

def parse_u64(s)
  return nil unless s && /\A[0-9]+\z/.match?(s)
  s.to_i
end

header_seen = false
matched = 0
filtered = 0
malformed = 0
groups = {}

STDIN.each_line do |raw|
  line = raw.strip
  next if line.empty? || line.start_with?("#")
  if !header_seen && line == "ts,env,service,path,status,latency_ms,bytes"
    header_seen = true
    next
  end

  parts = line.split(",", -1)
  if parts.length != 7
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
  g = (groups[svc] ||= { errors: 0, bytes: 0, lats: [] })
  g[:errors] += 1 if status >= 500
  g[:bytes] += nbytes
  g[:lats] << lat
end

services = groups.map do |name, g|
  lats = g[:lats].sort
  cnt = lats.length
  idx = ((95 * cnt + 99) / 100 - 1).clamp(0, cnt - 1)
  {
    service: name,
    count: cnt,
    errors: g[:errors],
    bytes: g[:bytes],
    min_ms: lats.first,
    avg_ms: lats.sum / cnt,
    p95_ms: lats[idx],
    max_ms: lats.last
  }
end

services.sort_by! { |r| [-r[:errors], -r[:p95_ms], r[:service]] }

report = {
  matched: matched,
  filtered: filtered,
  malformed: malformed,
  services: services
}
puts "RESULT=#{JSON.generate(report)}"
