local MIN_DEPTH = 4
local MAX_DEPTH = 16
local ROUNDS = 2
local THREADS = 16

local function make_tree(depth)
  if depth > 0 then
    local d = depth - 1
    return { make_tree(d), make_tree(d) }
  end
  return {}
end

local function check_tree(n)
  local l = n[1]
  if not l then
    return 1
  end
  return 1 + check_tree(l) + check_tree(n[2])
end

local function run_worker()
  local sum = 0
  for _ = 1, ROUNDS do
    for depth = MIN_DEPTH, MAX_DEPTH, 2 do
      local iters = (1 << (MAX_DEPTH - depth + MIN_DEPTH)) // THREADS
      for _ = 1, iters do
        local t = make_tree(depth)
        sum = sum + check_tree(t)
      end
    end
  end
  io.write(string.format("%d\n", sum))
end

if arg[1] == "--worker" then
  run_worker()
  return
end

local stretch_depth = MAX_DEPTH + 1
local stretch = make_tree(stretch_depth)
local stretch_check = check_tree(stretch)
stretch = nil

local long_lived = make_tree(MAX_DEPTH)

local script = "'" .. arg[0]:gsub("'", "'\\''") .. "'"
local pipes = table.create(THREADS)
for t = 0, THREADS - 1 do
  pipes[t + 1] = assert(io.popen(string.format("lua %s --worker %d", script, t), "r"))
end

local total_check = 0
for t = 1, THREADS do
  local out = pipes[t]:read("a")
  pipes[t]:close()
  total_check = total_check + math.tointeger(out:match("%-?%d+"))
end

local long_check = check_tree(long_lived)

io.write(string.format("RESULT=%d:%d:%d\n", stretch_check, total_check, long_check))
