defmodule Bench do
  import Bitwise

  @num_lines 400_000
  @line_len 64
  @mask64 0xFFFFFFFFFFFFFFFF
  @fnv_offset 14_695_981_039_346_656_037
  @fnv_prime 1_099_511_628_211
  @hex {?0, ?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?a, ?b, ?c, ?d, ?e, ?f}

  # Bytecode for: .*(err|warn)[0-9]+:[a-z]+(dx|vk)[0-9a-f]+
  @prog {
    {:split, 3, 1},
    {:any},
    {:jmp, 0},
    {:split, 4, 8},
    {:char, ?e},
    {:char, ?r},
    {:char, ?r},
    {:jmp, 12},
    {:char, ?w},
    {:char, ?a},
    {:char, ?r},
    {:char, ?n},
    {:range, ?0, ?9},
    {:split, 12, 14},
    {:char, ?:},
    {:range, ?a, ?z},
    {:split, 15, 17},
    {:split, 18, 21},
    {:char, ?d},
    {:char, ?x},
    {:jmp, 23},
    {:char, ?v},
    {:char, ?k},
    {:split, 24, 26},
    {:range, ?0, ?9},
    {:jmp, 27},
    {:range, ?a, ?f},
    {:split, 23, 28},
    {:match}
  }

  defp eps_closure([], _visited, out), do: out

  defp eps_closure([s | rest], visited, out) do
    bit = bsl(1, s)

    if band(visited, bit) != 0 do
      eps_closure(rest, visited, out)
    else
      visited2 = bor(visited, bit)

      case elem(@prog, s) do
        {:split, x, y} -> eps_closure([x, y | rest], visited2, out)
        {:jmp, x} -> eps_closure([x | rest], visited2, out)
        _ -> eps_closure(rest, visited2, bor(out, bit))
      end
    end
  end

  defp build_eps_table do
    n = tuple_size(@prog)

    for i <- 0..(n - 1) do
      eps_closure([i], 0, 0)
    end
    |> List.to_tuple()
  end

  @match_bit bsl(1, 28)

  defp step_states(0, _ch, _eps, nxt), do: nxt

  defp step_states(mask, ch, eps, nxt) do
    # Isolate lowest set bit via trailing-zero dispatch over active non-epsilon states
    # Use direct bit checks only for states present in mask
    nxt = if band(mask, bsl(1, 1)) != 0, do: bor(nxt, elem(eps, 2)), else: nxt
    nxt = if band(mask, bsl(1, 4)) != 0 and ch == ?e, do: bor(nxt, elem(eps, 5)), else: nxt
    nxt = if band(mask, bsl(1, 5)) != 0 and ch == ?r, do: bor(nxt, elem(eps, 6)), else: nxt
    nxt = if band(mask, bsl(1, 6)) != 0 and ch == ?r, do: bor(nxt, elem(eps, 7)), else: nxt
    nxt = if band(mask, bsl(1, 8)) != 0 and ch == ?w, do: bor(nxt, elem(eps, 9)), else: nxt
    nxt = if band(mask, bsl(1, 9)) != 0 and ch == ?a, do: bor(nxt, elem(eps, 10)), else: nxt
    nxt = if band(mask, bsl(1, 10)) != 0 and ch == ?r, do: bor(nxt, elem(eps, 11)), else: nxt
    nxt = if band(mask, bsl(1, 11)) != 0 and ch == ?n, do: bor(nxt, elem(eps, 12)), else: nxt
    nxt = if band(mask, bsl(1, 12)) != 0 and ch >= ?0 and ch <= ?9, do: bor(nxt, elem(eps, 13)), else: nxt
    nxt = if band(mask, bsl(1, 14)) != 0 and ch == ?:, do: bor(nxt, elem(eps, 15)), else: nxt
    nxt = if band(mask, bsl(1, 15)) != 0 and ch >= ?a and ch <= ?z, do: bor(nxt, elem(eps, 16)), else: nxt
    nxt = if band(mask, bsl(1, 18)) != 0 and ch == ?d, do: bor(nxt, elem(eps, 19)), else: nxt
    nxt = if band(mask, bsl(1, 19)) != 0 and ch == ?x, do: bor(nxt, elem(eps, 20)), else: nxt
    nxt = if band(mask, bsl(1, 21)) != 0 and ch == ?v, do: bor(nxt, elem(eps, 22)), else: nxt
    nxt = if band(mask, bsl(1, 22)) != 0 and ch == ?k, do: bor(nxt, elem(eps, 23)), else: nxt
    nxt = if band(mask, bsl(1, 24)) != 0 and ch >= ?0 and ch <= ?9, do: bor(nxt, elem(eps, 25)), else: nxt
    nxt = if band(mask, bsl(1, 26)) != 0 and ch >= ?a and ch <= ?f, do: bor(nxt, elem(eps, 27)), else: nxt
    nxt
  end

  defp nfa_loop(_line, i, mask, _eps) when i >= @line_len do
    band(mask, @match_bit) != 0
  end

  defp nfa_loop(line, i, mask, eps) do
    if band(mask, @match_bit) != 0 do
      true
    else
      ch = :atomics.get(line, i + 1)
      nxt = step_states(mask, ch, eps, 0)
      if nxt == 0, do: false, else: nfa_loop(line, i + 1, nxt, eps)
    end
  end

  defp splitmix64(st) do
    s = band(st + 0x9E3779B97F4A7C15, @mask64)
    z = band(bxor(s, bsr(s, 30)) * 0xBF58476D1CE4E5B9, @mask64)
    z = band(bxor(z, bsr(z, 27)) * 0x94D049BB133111EB, @mask64)
    {bxor(z, bsr(z, 31)), s}
  end

  defp fill_base(_line, i, _r0, _idx) when i >= @line_len, do: :ok

  defp fill_base(line, i, r0, idx) do
    :atomics.put(line, i + 1, ?a + rem(band(r0 + i * 7 + idx, @mask64), 26))
    fill_base(line, i + 1, r0, idx)
  end

  defp run_lines(_line, _eps, idx, _rng, matches, checksum) when idx >= @num_lines do
    {matches, checksum}
  end

  defp run_lines(line, eps, idx, rng, matches, checksum) do
    {r0, rng} = splitmix64(rng)
    {r1, rng} = splitmix64(rng)
    fill_base(line, 0, r0, idx)

    pos = band(r0, 31) + 1
    kind = band(bsr(r0, 8), 7)

    if kind < 5 do
      pos =
        if band(kind, 1) == 0 do
          :atomics.put(line, pos, ?e)
          :atomics.put(line, pos + 1, ?r)
          :atomics.put(line, pos + 2, ?r)
          pos + 3
        else
          :atomics.put(line, pos, ?w)
          :atomics.put(line, pos + 1, ?a)
          :atomics.put(line, pos + 2, ?r)
          :atomics.put(line, pos + 3, ?n)
          pos + 4
        end

      :atomics.put(line, pos, ?0 + rem(r1, 10))
      :atomics.put(line, pos + 1, ?0 + rem(bsr(r1, 4), 10))
      :atomics.put(line, pos + 2, if(kind == 4, do: ?_, else: ?:))
      :atomics.put(line, pos + 3, ?s)
      :atomics.put(line, pos + 4, ?h)
      :atomics.put(line, pos + 5, ?d)

      case band(r1, 3) do
        0 ->
          :atomics.put(line, pos + 6, ?d)
          :atomics.put(line, pos + 7, ?x)

        1 ->
          :atomics.put(line, pos + 6, ?v)
          :atomics.put(line, pos + 7, ?k)

        _ ->
          :atomics.put(line, pos + 6, ?g)
          :atomics.put(line, pos + 7, ?l)
      end

      :atomics.put(line, pos + 8, elem(@hex, band(bsr(r1, 8), 15)))
      :atomics.put(line, pos + 9, elem(@hex, band(bsr(r1, 12), 15)))
    end

    if nfa_loop(line, 0, elem(eps, 0), eps) do
      cs2 = band(bxor(checksum, idx) * @fnv_prime, @mask64)
      run_lines(line, eps, idx + 1, rng, matches + 1, cs2)
    else
      run_lines(line, eps, idx + 1, rng, matches, checksum)
    end
  end

  def main do
    eps = build_eps_table()
    line = :atomics.new(@line_len, signed: false)
    {matches, checksum} = run_lines(line, eps, 0, 0xCAFEBABE12345678, 0, @fnv_offset)
    IO.puts("RESULT=#{matches}:#{checksum}")
  end
end
