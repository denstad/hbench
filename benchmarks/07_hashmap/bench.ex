defmodule Bench do
  import Bitwise

  @mask64 0xFFFFFFFFFFFFFFFF

  defp mix64(x) do
    x = band(x + 0x9E3779B97F4A7C15, @mask64)
    x = band(bxor(x, bsr(x, 30)) * 0xBF58476D1CE4E5B9, @mask64)
    x = band(bxor(x, bsr(x, 27)) * 0x94D049BB133111EB, @mask64)
    bxor(x, bsr(x, 31))
  end

  defp hm_alloc(cap) do
    {
      :atomics.new(cap, signed: false),
      :atomics.new(cap, signed: false),
      :atomics.new(cap, signed: false),
      cap,
      0,
      0
    }
  end

  defp probe_put(keys, vals, states, mask, idx, key, val, first_tomb) do
    st = :atomics.get(states, idx + 1)

    cond do
      st == 0 ->
        target = if first_tomb != -1, do: first_tomb, else: idx
        :atomics.put(keys, target + 1, key)
        :atomics.put(vals, target + 1, val)
        :atomics.put(states, target + 1, 1)
        if first_tomb == -1, do: {1, 1}, else: {1, 0}

      st == 1 and :atomics.get(keys, idx + 1) == key ->
        :atomics.put(vals, idx + 1, val)
        {0, 0}

      st == 2 and first_tomb == -1 ->
        probe_put(keys, vals, states, mask, band(idx + 1, mask), key, val, idx)

      true ->
        probe_put(keys, vals, states, mask, band(idx + 1, mask), key, val, first_tomb)
    end
  end

  defp rehash_loop(_ok, _ov, _os, ocap, i, m) when i >= ocap, do: m

  defp rehash_loop(ok, ov, os, ocap, i, {keys, vals, states, cap, count, used}) do
    if :atomics.get(os, i + 1) == 1 do
      k = :atomics.get(ok, i + 1)
      v = :atomics.get(ov, i + 1)
      mask = cap - 1
      idx = band(mix64(k), mask)
      {dc, du} = probe_put(keys, vals, states, mask, idx, k, v, -1)
      rehash_loop(ok, ov, os, ocap, i + 1, {keys, vals, states, cap, count + dc, used + du})
    else
      rehash_loop(ok, ov, os, ocap, i + 1, {keys, vals, states, cap, count, used})
    end
  end

  defp hm_put({keys, vals, states, cap, count, used}, key, val) do
    {keys, vals, states, cap, count, used} =
      if (used + 1) * 10 >= cap * 7 do
        next_cap = if count * 2 < cap, do: cap, else: cap * 2
        rehash_loop(keys, vals, states, cap, 0, hm_alloc(next_cap))
      else
        {keys, vals, states, cap, count, used}
      end

    mask = cap - 1
    idx = band(mix64(key), mask)
    {dc, du} = probe_put(keys, vals, states, mask, idx, key, val, -1)
    {keys, vals, states, cap, count + dc, used + du}
  end

  defp probe_del(keys, states, mask, idx, key) do
    st = :atomics.get(states, idx + 1)

    cond do
      st == 0 ->
        0

      st == 1 and :atomics.get(keys, idx + 1) == key ->
        :atomics.put(states, idx + 1, 2)
        1

      true ->
        probe_del(keys, states, mask, band(idx + 1, mask), key)
    end
  end

  defp hm_del({keys, vals, states, cap, count, used}, key) do
    mask = cap - 1
    idx = band(mix64(key), mask)
    dc = probe_del(keys, states, mask, idx, key)
    {keys, vals, states, cap, count - dc, used}
  end

  defp probe_get(keys, vals, states, mask, idx, key) do
    st = :atomics.get(states, idx + 1)

    cond do
      st == 0 ->
        :not_found

      st == 1 and :atomics.get(keys, idx + 1) == key ->
        {:ok, :atomics.get(vals, idx + 1)}

      true ->
        probe_get(keys, vals, states, mask, band(idx + 1, mask), key)
    end
  end

  defp put_range(m, i, stop) when i >= stop, do: m

  defp put_range(m, i, stop) do
    m2 = hm_put(m, mix64(i + 1), i * 3 + 7)
    put_range(m2, i + 1, stop)
  end

  defp del_range(m, i, stop) when i >= stop, do: m

  defp del_range(m, i, stop) do
    m2 = hm_del(m, mix64(i + 1))
    del_range(m2, i + 1, stop)
  end

  defp get_range(_keys, _vals, _states, _mask, i, stop, found, vsum) when i >= stop do
    {found, vsum}
  end

  defp get_range(keys, vals, states, mask, i, stop, found, vsum) do
    k = mix64(i + 1)
    idx = band(mix64(k), mask)

    case probe_get(keys, vals, states, mask, idx, k) do
      {:ok, v} ->
        get_range(keys, vals, states, mask, i + 1, stop, found + 1, band(vsum + v, @mask64))

      :not_found ->
        get_range(keys, vals, states, mask, i + 1, stop, found, vsum)
    end
  end

  def main do
    m = hm_alloc(16)
    m = put_range(m, 0, 1_500_000)
    m = del_range(m, 0, 500_000)
    {keys, vals, states, cap, count, _used} = put_range(m, 1_500_000, 2_000_000)

    {found, vsum} = get_range(keys, vals, states, cap - 1, 0, 2_000_000, 0, 0)
    IO.puts("RESULT=#{count}:#{found}:#{vsum}")
  end
end
