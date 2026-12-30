local function run_sieve(limit)
  local max_k = (limit - 1) >> 1
  local nwords = (max_k >> 6) + 1
  local bits = table.create(nwords)
  for i = 1, nwords do
    bits[i] = 0
  end

  local k = 1
  while true do
    local p = (k << 1) + 1
    if p * p > limit then
      break
    end
    if ((bits[(k >> 6) + 1] >> (k & 63)) & 1) == 0 then
      local j = (p * p - 1) >> 1
      while j <= max_k do
        local idx = (j >> 6) + 1
        bits[idx] = bits[idx] | (1 << (j & 63))
        j = j + p
      end
    end
    k = k + 1
  end

  local count = 1
  local xsum = 2
  for wi = 1, nwords do
    local base_k = (wi - 1) << 6
    local inv = ~bits[wi]
    if wi == 1 then
      inv = inv & (~1)
    end
    local rem = max_k - base_k
    if rem < 63 then
      inv = inv & ((1 << (rem + 1)) - 1)
    end
    while inv ~= 0 do
      local low = inv & (-inv)
      inv = inv ~ low
      -- Compute trailing zero count of power-of-two `low`
      local b = 0
      if (low & 0xFFFFFFFF) == 0 then b = b + 32; low = low >> 32 end
      if (low & 0xFFFF) == 0 then b = b + 16; low = low >> 16 end
      if (low & 0xFF) == 0 then b = b + 8; low = low >> 8 end
      if (low & 0xF) == 0 then b = b + 4; low = low >> 4 end
      if (low & 0x3) == 0 then b = b + 2; low = low >> 2 end
      if (low & 0x1) == 0 then b = b + 1 end
      count = count + 1
      xsum = xsum ~ (((base_k + b) << 1) + 1)
    end
  end

  return count, xsum
end

local count, xsum = run_sieve(100000000)
io.write(string.format("RESULT=%u:%u\n", count, xsum))
