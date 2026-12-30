defmodule Bench do
  import Bitwise

  @n 2_000_000
  @mask64 0xFFFFFFFFFFFFFFFF

  defp fill(_a, i, _s) when i > @n, do: :ok

  defp fill(a, i, s) do
    s2 = band(s + 0x9E3779B97F4A7C15, @mask64)
    z = band(bxor(s2, bsr(s2, 30)) * 0xBF58476D1CE4E5B9, @mask64)
    z = band(bxor(z, bsr(z, 27)) * 0x94D049BB133111EB, @mask64)
    val = bxor(z, bsr(z, 31))
    :atomics.put(a, i, val)
    fill(a, i + 1, s2)
  end

  defp shift_down(a, lo, j, key) when j > lo do
    prev = :atomics.get(a, j - 1)

    if prev > key do
      :atomics.put(a, j, prev)
      shift_down(a, lo, j - 1, key)
    else
      :atomics.put(a, j, key)
    end
  end

  defp shift_down(a, _lo, j, key), do: :atomics.put(a, j, key)

  defp insertion_sort(a, lo, hi, i) when i <= hi do
    key = :atomics.get(a, i)
    shift_down(a, lo, i, key)
    insertion_sort(a, lo, hi, i + 1)
  end

  defp insertion_sort(_a, _lo, _hi, _i), do: :ok

  defp scan_left(a, i, pivot) do
    v = :atomics.get(a, i)
    if v < pivot, do: scan_left(a, i + 1, pivot), else: {i, v}
  end

  defp scan_right(a, j, pivot) do
    v = :atomics.get(a, j)
    if v > pivot, do: scan_right(a, j - 1, pivot), else: {j, v}
  end

  defp partition(a, i, j, pivot) do
    {i2, vi} = scan_left(a, i, pivot)
    {j2, vj} = scan_right(a, j, pivot)

    if i2 >= j2 do
      j2
    else
      :atomics.put(a, i2, vj)
      :atomics.put(a, j2, vi)
      partition(a, i2 + 1, j2 - 1, pivot)
    end
  end

  defp qsort_loop(_a, []), do: :ok

  defp qsort_loop(a, [{lo, hi} | rest]) do
    qsort_inner(a, lo, hi, rest)
  end

  defp qsort_inner(a, lo, hi, stack) when hi <= lo do
    qsort_loop(a, stack)
  end

  defp qsort_inner(a, lo, hi, stack) when hi - lo <= 16 do
    insertion_sort(a, lo, hi, lo + 1)
    qsort_loop(a, stack)
  end

  defp qsort_inner(a, lo, hi, stack) do
    mid = lo + bsr(hi - lo, 1)
    vlo = :atomics.get(a, lo)
    vmid = :atomics.get(a, mid)
    vhi = :atomics.get(a, hi)

    {vlo, vmid} =
      if vmid < vlo do
        :atomics.put(a, lo, vmid)
        :atomics.put(a, mid, vlo)
        {vmid, vlo}
      else
        {vlo, vmid}
      end

    {_vlo, vhi} =
      if vhi < vlo do
        :atomics.put(a, lo, vhi)
        :atomics.put(a, hi, vlo)
        {vhi, vlo}
      else
        {vlo, vhi}
      end

    pivot =
      if vhi < vmid do
        :atomics.put(a, mid, vhi)
        :atomics.put(a, hi, vmid)
        vhi
      else
        vmid
      end

    j = partition(a, lo, hi, pivot)

    if j - lo < hi - (j + 1) do
      stack2 = if j + 1 < hi, do: [{j + 1, hi} | stack], else: stack
      qsort_inner(a, lo, j, stack2)
    else
      stack2 = if lo < j, do: [{lo, j} | stack], else: stack
      qsort_inner(a, j + 1, hi, stack2)
    end
  end

  defp check_sorted(_a, i, _prev) when i > @n, do: 1

  defp check_sorted(a, i, prev) do
    cur = :atomics.get(a, i)
    if prev > cur, do: 0, else: check_sorted(a, i + 1, cur)
  end

  def main do
    a = :atomics.new(@n, signed: false)
    fill(a, 1, 0x123456789ABCDEF0)
    qsort_loop(a, [{1, @n}])
    ok = check_sorted(a, 2, :atomics.get(a, 1))
    v0 = :atomics.get(a, 1)
    vmid = :atomics.get(a, bsr(@n, 1) + 1)
    vlast = :atomics.get(a, @n)
    IO.puts("RESULT=#{ok}:#{v0}:#{vmid}:#{vlast}")
  end
end
