local WIDTH = 4096
local HEIGHT = 4096
local MAX_ITER = 256
local THREADS = 16

local function run_worker(tid)
  local row_bytes = WIDTH >> 3
  local row = table.create(row_bytes)
  local inv_w = 2.0 / WIDTH
  local inv_h = 2.0 / HEIGHT
  local inside = 0
  local total_iters = 0
  local xor_hash = 0

  for y = tid, HEIGHT - 1, THREADS do
    local ci = y * inv_h - 1.0
    local byte_acc = 0
    local rh = 0xcbf29ce484222325 ~ ((y + 1) * 0x9E3779B97F4A7C15)
    for x = 0, WIDTH - 1 do
      local cr = x * inv_w - 1.5
      local zr = 0.0
      local zi = 0.0
      local iter = 0
      while iter < MAX_ITER do
        local zr2 = zr * zr
        local zi2 = zi * zi
        if zr2 + zi2 > 4.0 then
          break
        end
        zi = 2.0 * zr * zi + ci
        zr = zr2 - zi2 + cr
        iter = iter + 1
      end
      total_iters = total_iters + iter
      byte_acc = byte_acc << 1
      if iter == MAX_ITER then
        byte_acc = byte_acc | 1
        inside = inside + 1
      end
      if (x & 7) == 7 then
        row[(x >> 3) + 1] = byte_acc
        rh = (rh ~ byte_acc) * 1099511628211
        byte_acc = 0
      end
    end
    xor_hash = xor_hash ~ rh
  end

  io.write(string.format("%x %x %x\n", inside, total_iters, xor_hash))
end

if arg[1] == "--worker" then
  run_worker(tonumber(arg[2]))
  return
end

local script = "'" .. arg[0]:gsub("'", "'\\''") .. "'"
local pipes = table.create(THREADS)
for t = 0, THREADS - 1 do
  pipes[t + 1] = assert(io.popen(string.format("lua %s --worker %d", script, t), "r"))
end

local inside = 0
local iters = 0
local hash = 0
for t = 1, THREADS do
  local out = pipes[t]:read("a")
  pipes[t]:close()
  local a, b, c = out:match("(%x+)%s+(%x+)%s+(%x+)")
  inside = inside + tonumber(a, 16)
  iters = iters + tonumber(b, 16)
  hash = hash ~ tonumber(c, 16)
end

io.write(string.format("RESULT=%u:%u:%u\n", inside, iters, hash))
