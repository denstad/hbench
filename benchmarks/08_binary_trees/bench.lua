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

local min_depth = 4
local max_depth = 16
local stretch_depth = max_depth + 1

local stretch = make_tree(stretch_depth)
local stretch_check = check_tree(stretch)
stretch = nil

local long_lived = make_tree(max_depth)

local total_check = 0
for depth = min_depth, max_depth, 2 do
  local iterations = 1 << (max_depth - depth + min_depth)
  local check = 0
  for _ = 1, iterations do
    local t = make_tree(depth)
    check = check + check_tree(t)
  end
  total_check = total_check + check
end

local long_check = check_tree(long_lived)

io.write(string.format("RESULT=%d:%d:%d\n", stretch_check, total_check, long_check))
