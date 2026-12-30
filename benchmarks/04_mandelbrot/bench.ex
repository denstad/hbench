defmodule Bench do
  import Bitwise

  @w 2048
  @h 2048
  @max_iter 256
  @inv_w 2.0 / @w
  @inv_h 2.0 / @h
  @fnv_offset 14_695_981_039_346_656_037
  @fnv_prime 1_099_511_628_211
  @mask64 0xFFFFFFFFFFFFFFFF

  defp iterate(iter, _cr, _ci, _zr, _zi) when iter >= @max_iter, do: @max_iter

  defp iterate(iter, cr, ci, zr, zi) do
    zr2 = zr * zr
    zi2 = zi * zi

    if zr2 + zi2 > 4.0 do
      iter
    else
      iterate(iter + 1, cr, ci, zr2 - zi2 + cr, 2.0 * zr * zi + ci)
    end
  end

  defp row_loop(x, _ci, _byte_acc, inside, hash) when x >= @w, do: {inside, hash}

  defp row_loop(x, ci, byte_acc, inside, hash) do
    cr = x * @inv_w - 1.5
    iter = iterate(0, cr, ci, 0.0, 0.0)
    byte_acc = bsl(byte_acc, 1)

    {byte_acc, inside} =
      if iter == @max_iter do
        {bor(byte_acc, 1), inside + 1}
      else
        {byte_acc, inside}
      end

    if band(x, 7) == 7 do
      hash2 = band(bxor(hash, byte_acc) * @fnv_prime, @mask64)
      row_loop(x + 1, ci, 0, inside, hash2)
    else
      row_loop(x + 1, ci, byte_acc, inside, hash)
    end
  end

  defp col_loop(y, inside, hash) when y >= @h, do: {inside, hash}

  defp col_loop(y, inside, hash) do
    ci = y * @inv_h - 1.0
    {inside2, hash2} = row_loop(0, ci, 0, inside, hash)
    col_loop(y + 1, inside2, hash2)
  end

  def main do
    {inside, hash} = col_loop(0, 0, @fnv_offset)
    IO.puts("RESULT=#{inside}:#{hash}")
  end
end
