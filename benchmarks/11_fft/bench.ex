defmodule Bench do
  import Bitwise

  @fft_n 262_144
  @fft_passes 12
  @pi 3.14159265358979323846

  # Base case n = 4 (two stages of radix-2 butterflies directly)
  defp fft([r0, r1, r2, r3], [i0, i1, i2, i3], 4, _twiddles) do
    # Bit-reversed order for n=4: (0, 2) and (1, 3)
    ar0 = r0 + r2
    ai0 = i0 + i2
    ar1 = r0 - r2
    ai1 = i0 - i2

    br0 = r1 + r3
    bi0 = i1 + i3
    br1 = r1 - r3
    bi1 = i1 - i3

    # Stage len=4: w0 = (1, 0), w1 = (0, -1) => vr = bi1, vi = -br1
    {[ar0 + br0, ar1 + bi1, ar0 - br0, ar1 - bi1],
     [ai0 + bi0, ai1 - br1, ai0 - bi0, ai1 + br1]}
  end

  defp fft(re, im, n, twiddles) do
    {er, ei, or_, oi} = split_eo(re, im, [], [], [], [])
    half = bsr(n, 1)
    {lr, li} = fft(er, ei, half, twiddles)
    {rr, ri} = fft(or_, oi, half, twiddles)
    {wlen_r, wlen_i} = Map.fetch!(twiddles, n)
    combine(lr, li, rr, ri, 1.0, 0.0, wlen_r, wlen_i, [], [], [], [])
  end

  defp split_eo([], [], er, ei, or_, oi) do
    {:lists.reverse(er), :lists.reverse(ei), :lists.reverse(or_), :lists.reverse(oi)}
  end

  defp split_eo([r0, r1 | tr], [i0, i1 | ti], er, ei, or_, oi) do
    split_eo(tr, ti, [r0 | er], [i0 | ei], [r1 | or_], [i1 | oi])
  end

  defp combine([], [], [], [], _wr, _wi, _wlr, _wli, ur_acc, ui_acc, vr_acc, vi_acc) do
    {
      :lists.reverse(ur_acc, :lists.reverse(vr_acc)),
      :lists.reverse(ui_acc, :lists.reverse(vi_acc))
    }
  end

  defp combine(
         [ur | tur], [ui | tui], [rr | trr], [ri | tri],
         wr, wi, wlr, wli, ur_acc, ui_acc, vr_acc, vi_acc
       ) do
    vr = rr * wr - ri * wi
    vi = rr * wi + ri * wr
    nwr = wr * wlr - wi * wli
    nwi = wr * wli + wi * wlr

    combine(
      tur, tui, trr, tri,
      nwr, nwi, wlr, wli,
      [ur + vr | ur_acc], [ui + vi | ui_acc],
      [ur - vr | vr_acc], [ui - vi | vi_acc]
    )
  end

  defp build_pass_lists(p, i, re, im) when i < 0, do: {re, im}

  defp build_pass_lists(p, i, re, im) do
    v1 = band(i * 73 + p * 31 + 19, 1023)
    v2 = band(i * 19 + p * 97 + 7, 1023)
    build_pass_lists(p, i - 1, [(v1 - 512.0) / 512.0 | re], [(v2 - 512.0) / 1024.0 | im])
  end

  defp sum_stride17([], [], _rem17, sr, si), do: {sr, si}

  defp sum_stride17([r | tr], [i | ti], 0, sr, si) do
    sum_stride17(tr, ti, 16, sr + r, si + i)
  end

  defp sum_stride17([_ | tr], [_ | ti], rem17, sr, si) do
    sum_stride17(tr, ti, rem17 - 1, sr, si)
  end

  defp run_passes(p, _twiddles, sr, si) when p >= @fft_passes, do: {sr, si}

  defp run_passes(p, twiddles, sr, si) do
    {re, im} = build_pass_lists(p, @fft_n - 1, [], [])
    {re2, im2} = fft(re, im, @fft_n, twiddles)
    {sr2, si2} = sum_stride17(re2, im2, 0, sr, si)
    run_passes(p + 1, twiddles, sr2, si2)
  end

  def main do
    twiddles =
      for k <- 1..18, into: %{} do
        len = bsl(1, k)
        ang = -2.0 * @pi / len
        {len, {:math.cos(ang), :math.sin(ang)}}
      end

    {sum_r, sum_i} = run_passes(0, twiddles, 0.0, 0.0)
    qr = trunc(sum_r * 100.0 + if(sum_r < 0.0, do: -0.5, else: 0.5))
    qi = trunc(sum_i * 100.0 + if(sum_i < 0.0, do: -0.5, else: 0.5))
    IO.puts("RESULT=#{qr}:#{qi}")
  end
end
