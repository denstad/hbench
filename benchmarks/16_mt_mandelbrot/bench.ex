defmodule Bench do
  import Bitwise

  @width 4096
  @height 4096
  @max_iter 256
  @threads 16
  @inv_w 2.0 / @width
  @inv_h 2.0 / @height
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

  defp row_loop(x, _ci, _byte_acc, inside, iters, rh) when x >= @width do
    {inside, iters, rh}
  end

  defp row_loop(x, ci, byte_acc, inside, iters, rh) do
    cr = x * @inv_w - 1.5
    iter = iterate(0, cr, ci, 0.0, 0.0)
    iters2 = iters + iter
    byte_acc = bsl(byte_acc, 1)

    {byte_acc, inside2} =
      if iter == @max_iter do
        {bor(byte_acc, 1), inside + 1}
      else
        {byte_acc, inside}
      end

    if band(x, 7) == 7 do
      rh2 = band(bxor(rh, byte_acc) * @fnv_prime, @mask64)
      row_loop(x + 1, ci, 0, inside2, iters2, rh2)
    else
      row_loop(x + 1, ci, byte_acc, inside2, iters2, rh)
    end
  end

  defp worker_loop(y, inside, iters, xor_hash) when y >= @height do
    {inside, iters, xor_hash}
  end

  defp worker_loop(y, inside, iters, xor_hash) do
    ci = y * @inv_h - 1.0
    rh0 = bxor(@fnv_offset, band((y + 1) * 0x9E3779B97F4A7C15, @mask64))
    {inside2, iters2, rh} = row_loop(0, ci, 0, inside, iters, rh0)
    worker_loop(y + @threads, inside2, iters2, bxor(xor_hash, rh))
  end

  def main do
    results =
      0..(@threads - 1)
      |> Enum.map(fn tid -> Task.async(fn -> worker_loop(tid, 0, 0, 0) end) end)
      |> Task.await_many(:infinity)

    {inside, iters, hash} =
      Enum.reduce(results, {0, 0, 0}, fn {ins, it, h}, {ai, ait, ah} ->
        {ai + ins, ait + it, bxor(ah, h)}
      end)

    IO.puts("RESULT=#{inside}:#{iters}:#{hash}")
  end
end
