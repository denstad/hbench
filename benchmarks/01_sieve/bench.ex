defmodule Bench do
  import Bitwise

  @limit 100_000_000
  @max_k div(@limit - 1, 2)
  @nwords bsr(@max_k, 5) + 1

  defp mark_multiples(bits, j, p) when j <= @max_k do
    idx = bsr(j, 5) + 1
    mask = bsl(1, band(j, 31))
    w = :atomics.get(bits, idx)

    if band(w, mask) == 0 do
      :atomics.put(bits, idx, bor(w, mask))
    end

    mark_multiples(bits, j + p, p)
  end

  defp mark_multiples(_bits, _j, _p), do: :ok

  defp sieve_loop(bits, k) do
    p = bsl(k, 1) + 1

    if p * p <= @limit do
      idx = bsr(k, 5) + 1
      mask = bsl(1, band(k, 31))

      if band(:atomics.get(bits, idx), mask) == 0 do
        mark_multiples(bits, bsr(p * p - 1, 1), p)
      end

      sieve_loop(bits, k + 1)
    end
  end

  defp scan_word(0, _k, count, xsum), do: {count, xsum}

  defp scan_word(inv, k, count, xsum) do
    if band(inv, 1) == 1 do
      scan_word(bsr(inv, 1), k + 1, count + 1, bxor(xsum, bsl(k, 1) + 1))
    else
      scan_word(bsr(inv, 1), k + 1, count, xsum)
    end
  end

  defp count_words(bits, wi, last_wi, last_mask, count, xsum) when wi <= last_wi do
    w = :atomics.get(bits, wi + 1)
    inv = band(bnot(w), 0xFFFFFFFF)

    inv =
      cond do
        wi == 0 -> band(inv, 0xFFFFFFFE)
        wi == last_wi -> band(inv, last_mask)
        true -> inv
      end

    {c2, x2} = scan_word(inv, bsl(wi, 5), count, xsum)
    count_words(bits, wi + 1, last_wi, last_mask, c2, x2)
  end

  defp count_words(_bits, _wi, _last_wi, _last_mask, count, xsum), do: {count, xsum}

  def main do
    bits = :atomics.new(@nwords, signed: false)
    sieve_loop(bits, 1)

    last_wi = @nwords - 1
    rem_bits = band(@max_k, 31) + 1
    last_mask = if rem_bits == 32, do: 0xFFFFFFFF, else: bsl(1, rem_bits) - 1
    {count, xsum} = count_words(bits, 0, last_wi, last_mask, 1, 2)

    IO.puts("RESULT=#{count}:#{xsum}")
  end
end
