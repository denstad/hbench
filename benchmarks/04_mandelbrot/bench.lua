local function run_mandelbrot(w, h, max_iter)
  local row_bytes = w >> 3
  local total = row_bytes * h
  local img = table.create(total)

  local inside = 0
  local inv_w = 2.0 / w
  local inv_h = 2.0 / h

  local pos = 1
  for y = 0, h - 1 do
    local ci = y * inv_h - 1.0
    local byte_acc = 0
    for x = 0, w - 1 do
      local cr = x * inv_w - 1.5
      local zr = 0.0
      local zi = 0.0
      local iter = 0
      while iter < max_iter do
        local zr2 = zr * zr
        local zi2 = zi * zi
        if zr2 + zi2 > 4.0 then
          break
        end
        zi = 2.0 * zr * zi + ci
        zr = zr2 - zi2 + cr
        iter = iter + 1
      end
      byte_acc = byte_acc << 1
      if iter == max_iter then
        byte_acc = byte_acc | 1
        inside = inside + 1
      end
      if (x & 7) == 7 then
        img[pos] = byte_acc
        pos = pos + 1
        byte_acc = 0
      end
    end
  end

  local hash = 0xcbf29ce484222325
  for i = 1, total do
    hash = (hash ~ img[i]) * 1099511628211
  end

  return inside, hash
end

local inside, hash = run_mandelbrot(2048, 2048, 256)
io.write(string.format("RESULT=%u:%u\n", inside, hash))
