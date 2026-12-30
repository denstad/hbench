local function insertion_sort(a, lo, hi)
  for i = lo + 1, hi do
    local key = a[i]
    local j = i
    while j > lo and a[j - 1] > key do
      a[j] = a[j - 1]
      j = j - 1
    end
    a[j] = key
  end
end

local function quicksort(a, n)
  if n <= 1 then
    return
  end
  local stack_lo = table.create(128)
  local stack_hi = table.create(128)
  local sp = 1
  stack_lo[1] = 1
  stack_hi[1] = n

  while sp > 0 do
    local lo = stack_lo[sp]
    local hi = stack_hi[sp]
    sp = sp - 1

    while hi > lo do
      if hi - lo <= 16 then
        insertion_sort(a, lo, hi)
        break
      end
      local mid = lo + ((hi - lo) >> 1)
      if a[mid] < a[lo] then a[lo], a[mid] = a[mid], a[lo] end
      if a[hi] < a[lo] then a[lo], a[hi] = a[hi], a[lo] end
      if a[hi] < a[mid] then a[mid], a[hi] = a[hi], a[mid] end
      local pivot = a[mid]

      local i = lo
      local j = hi
      while true do
        while a[i] < pivot do i = i + 1 end
        while a[j] > pivot do j = j - 1 end
        if i >= j then
          break
        end
        a[i], a[j] = a[j], a[i]
        i = i + 1
        j = j - 1
      end

      if j - lo < hi - (j + 1) then
        if j + 1 < hi then
          sp = sp + 1
          stack_lo[sp] = j + 1
          stack_hi[sp] = hi
        end
        hi = j
      else
        if lo < j then
          sp = sp + 1
          stack_lo[sp] = lo
          stack_hi[sp] = j
        end
        lo = j + 1
      end
    end
  end
end

local n = 2000000
local a = table.create(n)
local sign = math.mininteger
local s = 0x123456789ABCDEF0

for i = 1, n do
  s = s + 0x9E3779B97F4A7C15
  local z = s
  z = (z ~ (z >> 30)) * 0xBF58476D1CE4E5B9
  z = (z ~ (z >> 27)) * 0x94D049BB133111EB
  a[i] = (z ~ (z >> 31)) ~ sign
end

quicksort(a, n)

for i = 1, n do
  a[i] = a[i] ~ sign
end

local ult = math.ult
local ok = 1
for i = 2, n do
  if ult(a[i], a[i - 1]) then
    ok = 0
    break
  end
end

io.write(string.format("RESULT=%d:%u:%u:%u\n", ok, a[1], a[(n >> 1) + 1], a[n]))
