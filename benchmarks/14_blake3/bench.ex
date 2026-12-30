defmodule Bench.Blake3Macros do
  @msg_perm [2, 6, 3, 10, 7, 0, 4, 13, 1, 11, 12, 5, 9, 14, 15, 8]

  defp rotr32_ast(x, n) do
    mask = Bitwise.bsl(1, n) - 1
    lshift = 32 - n

    quote do
      bor(bsr(unquote(x), unquote(n)), bsl(band(unquote(x), unquote(mask)), unquote(lshift)))
    end
  end

  defp g_ast(st, a, b, c, d, mx, my) do
    va = elem(st, a)
    vb = elem(st, b)
    vc = elem(st, c)
    vd = elem(st, d)

    quote do
      unquote(va) = band(unquote(va) + unquote(vb) + unquote(mx), 0xFFFFFFFF)
      unquote(vd) = unquote(rotr32_ast(quote(do: bxor(unquote(vd), unquote(va))), 16))
      unquote(vc) = band(unquote(vc) + unquote(vd), 0xFFFFFFFF)
      unquote(vb) = unquote(rotr32_ast(quote(do: bxor(unquote(vb), unquote(vc))), 12))
      unquote(va) = band(unquote(va) + unquote(vb) + unquote(my), 0xFFFFFFFF)
      unquote(vd) = unquote(rotr32_ast(quote(do: bxor(unquote(vd), unquote(va))), 8))
      unquote(vc) = band(unquote(vc) + unquote(vd), 0xFFFFFFFF)
      unquote(vb) = unquote(rotr32_ast(quote(do: bxor(unquote(vb), unquote(vc))), 7))
    end
  end

  defmacro blake3_rounds do
    st = List.to_tuple(for i <- 0..15, do: Macro.var(:"s#{i}", nil))
    m0 = List.to_tuple(for i <- 0..15, do: Macro.var(:"m#{i}", nil))

    {stmts, _} =
      Enum.reduce(0..6, {[], m0}, fn r, {acc, mt} ->
        round_stmts = [
          g_ast(st, 0, 4, 8, 12, elem(mt, 0), elem(mt, 1)),
          g_ast(st, 1, 5, 9, 13, elem(mt, 2), elem(mt, 3)),
          g_ast(st, 2, 6, 10, 14, elem(mt, 4), elem(mt, 5)),
          g_ast(st, 3, 7, 11, 15, elem(mt, 6), elem(mt, 7)),
          g_ast(st, 0, 5, 10, 15, elem(mt, 8), elem(mt, 9)),
          g_ast(st, 1, 6, 11, 12, elem(mt, 10), elem(mt, 11)),
          g_ast(st, 2, 7, 8, 13, elem(mt, 12), elem(mt, 13)),
          g_ast(st, 3, 4, 9, 14, elem(mt, 14), elem(mt, 15))
        ]

        next_mt =
          if r < 6 do
            @msg_perm |> Enum.map(&elem(mt, &1)) |> List.to_tuple()
          else
            mt
          end

        {acc ++ round_stmts, next_mt}
      end)

    out_exprs =
      for i <- 0..7 do
        quote do: bxor(unquote(elem(st, i)), unquote(elem(st, i + 8)))
      end

    quote do
      unquote_splicing(stmts)
      {unquote_splicing(out_exprs)}
    end
  end
end

defmodule Bench do
  import Bitwise
  require Bench.Blake3Macros

  @iv0 0x6A09E667
  @iv1 0xBB67AE85
  @iv2 0x3C6EF372
  @iv3 0xA54FF53A
  @iv4 0x510E527F
  @iv5 0x9B05688C
  @iv6 0x1F83D9AB
  @iv7 0x5BE0CD19

  @flag_chunk_start 1
  @flag_chunk_end 2
  @flag_parent 4
  @flag_root 8

  @buf_len 1_048_576
  @reps 128

  defp compress(
         cv0, cv1, cv2, cv3, cv4, cv5, cv6, cv7,
         m0, m1, m2, m3, m4, m5, m6, m7,
         m8, m9, m10, m11, m12, m13, m14, m15,
         c_lo, c_hi, block_len, flags
       ) do
    s0 = cv0
    s1 = cv1
    s2 = cv2
    s3 = cv3
    s4 = cv4
    s5 = cv5
    s6 = cv6
    s7 = cv7
    s8 = @iv0
    s9 = @iv1
    s10 = @iv2
    s11 = @iv3
    s12 = c_lo
    s13 = c_hi
    s14 = block_len
    s15 = flags
    Bench.Blake3Macros.blake3_rounds()
  end

  defp hash_blocks(<<>>, _b, _c_lo, _c_hi, cv), do: cv

  defp hash_blocks(
         <<m0::little-32, m1::little-32, m2::little-32, m3::little-32,
           m4::little-32, m5::little-32, m6::little-32, m7::little-32,
           m8::little-32, m9::little-32, m10::little-32, m11::little-32,
           m12::little-32, m13::little-32, m14::little-32, m15::little-32,
           rest::binary>>,
         b, c_lo, c_hi, {cv0, cv1, cv2, cv3, cv4, cv5, cv6, cv7}
       ) do
    fl =
      cond do
        b == 0 -> @flag_chunk_start
        b == 15 -> @flag_chunk_end
        true -> 0
      end

    next_cv =
      compress(
        cv0, cv1, cv2, cv3, cv4, cv5, cv6, cv7,
        m0, m1, m2, m3, m4, m5, m6, m7,
        m8, m9, m10, m11, m12, m13, m14, m15,
        c_lo, c_hi, 64, fl
      )

    hash_blocks(rest, b + 1, c_lo, c_hi, next_cv)
  end

  defp merge_stack(total_chunks, new_cv, [left | rest]) when band(total_chunks, 1) == 0 do
    {l0, l1, l2, l3, l4, l5, l6, l7} = left
    {r0, r1, r2, r3, r4, r5, r6, r7} = new_cv
    fl = if total_chunks == 131_072 and rest == [], do: bor(@flag_parent, @flag_root), else: @flag_parent

    parent_cv =
      compress(
        @iv0, @iv1, @iv2, @iv3, @iv4, @iv5, @iv6, @iv7,
        l0, l1, l2, l3, l4, l5, l6, l7,
        r0, r1, r2, r3, r4, r5, r6, r7,
        0, 0, 64, fl
      )

    merge_stack(bsr(total_chunks, 1), parent_cv, rest)
  end

  defp merge_stack(_total_chunks, new_cv, stack), do: [new_cv | stack]

  defp process_chunks(<<>>, counter, stack), do: {counter, stack}

  defp process_chunks(<<chunk::binary-size(1024), rest::binary>>, counter, stack) do
    c_lo = band(counter, 0xFFFFFFFF)
    c_hi = bsr(counter, 32)
    init_cv = {@iv0, @iv1, @iv2, @iv3, @iv4, @iv5, @iv6, @iv7}
    new_cv = hash_blocks(chunk, 0, c_lo, c_hi, init_cv)
    counter2 = counter + 1
    stack2 = merge_stack(counter2, new_cv, stack)
    process_chunks(rest, counter2, stack2)
  end

  defp run_reps(0, _buf, _counter, stack), do: stack

  defp run_reps(rep, buf, counter, stack) do
    {counter2, stack2} = process_chunks(buf, counter, stack)
    run_reps(rep - 1, buf, counter2, stack2)
  end

  defp word_le_hex(w) do
    for shift <- [0, 8, 16, 24], into: "" do
      b = band(bsr(w, shift), 0xFF)
      b |> Integer.to_string(16) |> String.downcase() |> String.pad_leading(2, "0")
    end
  end

  def main do
    buf =
      for i <- 0..(@buf_len - 1), into: <<>> do
        <<band(bxor(i * 31 + 17, bsr(i, 7)), 0xFF)>>
      end

    [root_cv] = run_reps(@reps, buf, 0, [])

    digest =
      root_cv
      |> Tuple.to_list()
      |> Enum.map_join(&word_le_hex/1)

    IO.puts("RESULT=#{digest}")
  end
end
