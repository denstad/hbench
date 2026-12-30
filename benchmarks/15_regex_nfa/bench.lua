local OP_CHAR = 0
local OP_RANGE = 1
local OP_ANY = 2
local OP_SPLIT = 3
local OP_JMP = 4
local OP_MATCH = 5

local prog_op = {
  OP_SPLIT, OP_ANY, OP_JMP,
  OP_SPLIT, OP_CHAR, OP_CHAR, OP_CHAR, OP_JMP, OP_CHAR, OP_CHAR, OP_CHAR, OP_CHAR,
  OP_RANGE, OP_SPLIT,
  OP_CHAR,
  OP_RANGE, OP_SPLIT,
  OP_SPLIT, OP_CHAR, OP_CHAR, OP_JMP, OP_CHAR, OP_CHAR,
  OP_SPLIT, OP_RANGE, OP_JMP, OP_RANGE, OP_SPLIT,
  OP_MATCH,
}

local prog_c1 = {
  0, 0, 0,
  0, 101, 114, 114, 0, 119, 97, 114, 110,
  48, 0,
  58,
  97, 0,
  0, 100, 120, 0, 118, 107,
  0, 48, 0, 97, 0,
  0,
}

local prog_c2 = {
  0, 0, 0,
  0, 0, 0, 0, 0, 0, 0, 0, 0,
  57, 0,
  0,
  122, 0,
  0, 0, 0, 0, 0, 0,
  0, 57, 0, 102, 0,
  0,
}

local prog_x = {
  4, 0, 1,
  5, 0, 0, 0, 13, 0, 0, 0, 0,
  0, 13,
  0,
  0, 16,
  19, 0, 0, 24, 0, 0,
  25, 0, 28, 0, 24,
  0,
}

local prog_y = {
  2, 0, 0,
  9, 0, 0, 0, 0, 0, 0, 0, 0,
  0, 15,
  0,
  0, 18,
  22, 0, 0, 0, 0, 0,
  27, 0, 0, 0, 29,
  0,
}

local NUM_STATES = 29
local NUM_LINES = 400000
local LINE_LEN = 64

local visited = table.create(NUM_STATES)
for i = 1, NUM_STATES do
  visited[i] = 0
end
local cur = table.create(NUM_STATES)
local nxt = table.create(NUM_STATES)
local stack = table.create(64)
local gen = 0

local function add_state(list, len, g, pc)
  local sp = 1
  stack[1] = pc
  while sp > 0 do
    local s = stack[sp]
    sp = sp - 1
    if visited[s] ~= g then
      visited[s] = g
      local op = prog_op[s]
      if op == OP_SPLIT then
        sp = sp + 1
        stack[sp] = prog_y[s]
        sp = sp + 1
        stack[sp] = prog_x[s]
      elseif op == OP_JMP then
        sp = sp + 1
        stack[sp] = prog_x[s]
      else
        len = len + 1
        list[len] = s
      end
    end
  end
  return len
end

local function nfa_match(line, len)
  gen = gen + 1
  local cur_len = add_state(cur, 0, gen, 1)

  for i = 1, len do
    local ch = line[i]
    local nxt_len = 0
    gen = gen + 1
    local g = gen
    for k = 1, cur_len do
      local s = cur[k]
      local op = prog_op[s]
      if op == OP_MATCH then
        return true
      elseif op == OP_CHAR then
        if ch == prog_c1[s] then
          nxt_len = add_state(nxt, nxt_len, g, s + 1)
        end
      elseif op == OP_RANGE then
        if ch >= prog_c1[s] and ch <= prog_c2[s] then
          nxt_len = add_state(nxt, nxt_len, g, s + 1)
        end
      elseif op == OP_ANY then
        nxt_len = add_state(nxt, nxt_len, g, s + 1)
      end
    end
    cur_len = nxt_len
    if cur_len == 0 then
      return false
    end
    cur, nxt = nxt, cur
  end

  for k = 1, cur_len do
    if prog_op[cur[k]] == OP_MATCH then
      return true
    end
  end
  return false
end

local REM_26 = ((0x4000000000000000 % 26) * 2) % 26
local REM_10 = ((0x4000000000000000 % 10) * 2) % 10

local function umod(x, m, rem)
  if x >= 0 then
    return x % m
  end
  return (((x & 0x7FFFFFFFFFFFFFFF) % m) + rem) % m
end

local HEX = { 48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 97, 98, 99, 100, 101, 102 }
local line = table.create(LINE_LEN)
local rng = 0xCAFEBABE12345678
local matches = 0
local checksum = 0xcbf29ce484222325

for idx = 0, NUM_LINES - 1 do
  rng = rng + 0x9E3779B97F4A7C15
  local r0 = rng
  r0 = (r0 ~ (r0 >> 30)) * 0xBF58476D1CE4E5B9
  r0 = (r0 ~ (r0 >> 27)) * 0x94D049BB133111EB
  r0 = r0 ~ (r0 >> 31)

  rng = rng + 0x9E3779B97F4A7C15
  local r1 = rng
  r1 = (r1 ~ (r1 >> 30)) * 0xBF58476D1CE4E5B9
  r1 = (r1 ~ (r1 >> 27)) * 0x94D049BB133111EB
  r1 = r1 ~ (r1 >> 31)

  local base_v = r0 + idx
  for i = 0, LINE_LEN - 1 do
    line[i + 1] = 97 + umod(base_v + i * 7, 26, REM_26)
  end

  local pos = (r0 & 31) + 1
  local kind = (r0 >> 8) & 7
  if kind < 5 then
    if (kind & 1) == 0 then
      line[pos] = 101; line[pos + 1] = 114; line[pos + 2] = 114
      pos = pos + 3
    else
      line[pos] = 119; line[pos + 1] = 97; line[pos + 2] = 114; line[pos + 3] = 110
      pos = pos + 4
    end
    line[pos] = 48 + umod(r1, 10, REM_10)
    line[pos + 1] = 48 + ((r1 >> 4) % 10)
    line[pos + 2] = (kind == 4) and 95 or 58
    line[pos + 3] = 115; line[pos + 4] = 104; line[pos + 5] = 100
    pos = pos + 6
    local r1m3 = r1 & 3
    if r1m3 == 0 then
      line[pos] = 100; line[pos + 1] = 120
    elseif r1m3 == 1 then
      line[pos] = 118; line[pos + 1] = 107
    else
      line[pos] = 103; line[pos + 1] = 108
    end
    line[pos + 2] = HEX[((r1 >> 8) & 15) + 1]
    line[pos + 3] = HEX[((r1 >> 12) & 15) + 1]
  end

  if nfa_match(line, LINE_LEN) then
    matches = matches + 1
    checksum = (checksum ~ idx) * 1099511628211
  end
end

io.write(string.format("RESULT=%u:%u\n", matches, checksum))
