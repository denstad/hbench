defmodule Bench.Sha256Macros do
  @k [
    0x428A2F98, 0x71374491, 0xB5C0FBCF, 0xE9B5DBA5,
    0x3956C25B, 0x59F111F1, 0x923F82A4, 0xAB1C5ED5,
    0xD807AA98, 0x12835B01, 0x243185BE, 0x550C7DC3,
    0x72BE5D74, 0x80DEB1FE, 0x9BDC06A7, 0xC19BF174,
    0xE49B69C1, 0xEFBE4786, 0x0FC19DC6, 0x240CA1CC,
    0x2DE92C6F, 0x4A7484AA, 0x5CB0A9DC, 0x76F988DA,
    0x983E5152, 0xA831C66D, 0xB00327C8, 0xBF597FC7,
    0xC6E00BF3, 0xD5A79147, 0x06CA6351, 0x14292967,
    0x27B70A85, 0x2E1B2138, 0x4D2C6DFC, 0x53380D13,
    0x650A7354, 0x766A0ABB, 0x81C2C92E, 0x92722C85,
    0xA2BFE8A1, 0xA81A664B, 0xC24B8B70, 0xC76C51A3,
    0xD192E819, 0xD6990624, 0xF40E3585, 0x106AA070,
    0x19A4C116, 0x1E376C08, 0x2748774C, 0x34B0BCB5,
    0x391C0CB3, 0x4ED8AA4A, 0x5B9CCA4F, 0x682E6FF3,
    0x748F82EE, 0x78A5636F, 0x84C87814, 0x8CC70208,
    0x90BEFFFA, 0xA4506CEB, 0xBEF9A3F7, 0xC67178F2
  ]

  defp rotr32_ast(x, n) do
    mask = Bitwise.bsl(1, n) - 1
    lshift = 32 - n

    quote do
      bor(bsr(unquote(x), unquote(n)), bsl(band(unquote(x), unquote(mask)), unquote(lshift)))
    end
  end

  defmacro sha256_rounds do
    w_vars = for i <- 0..15, do: Macro.var(:"w#{i}", nil)
    w_tup = List.to_tuple(w_vars)
    h_vars = for i <- 0..7, do: Macro.var(:"h#{i}", nil)
    state_vars = [
      Macro.var(:a, nil), Macro.var(:b, nil), Macro.var(:c, nil), Macro.var(:d, nil),
      Macro.var(:e, nil), Macro.var(:f, nil), Macro.var(:g, nil), Macro.var(:h, nil)
    ]

    {stmts, _w, final_state} =
      @k
      |> Enum.with_index()
      |> Enum.reduce({[], w_tup, state_vars}, fn {ki, i}, {acc, wt, [va, vb, vc, vd, ve, vf, vg, vh]} ->
        idx = rem(i, 16)
        wi_var = elem(wt, idx)

        w_update =
          if i >= 16 do
            w_m15 = elem(wt, rem(i - 15, 16))
            w_m7 = elem(wt, rem(i - 7, 16))
            w_m2 = elem(wt, rem(i - 2, 16))
            s0 = quote do: bxor(bxor(unquote(rotr32_ast(w_m15, 7)), unquote(rotr32_ast(w_m15, 18))), bsr(unquote(w_m15), 3))
            s1 = quote do: bxor(bxor(unquote(rotr32_ast(w_m2, 17)), unquote(rotr32_ast(w_m2, 19))), bsr(unquote(w_m2), 10))
            [quote do: unquote(wi_var) = band(unquote(wi_var) + unquote(s0) + unquote(w_m7) + unquote(s1), 0xFFFFFFFF)]
          else
            []
          end

        s1_e = quote do: bxor(bxor(unquote(rotr32_ast(ve, 6)), unquote(rotr32_ast(ve, 11))), unquote(rotr32_ast(ve, 25)))
        ch = quote do: bxor(band(unquote(ve), unquote(vf)), band(bxor(unquote(ve), 0xFFFFFFFF), unquote(vg)))
        s0_a = quote do: bxor(bxor(unquote(rotr32_ast(va, 2)), unquote(rotr32_ast(va, 13))), unquote(rotr32_ast(va, 22)))
        maj = quote do: bxor(bxor(band(unquote(va), unquote(vb)), band(unquote(va), unquote(vc))), band(unquote(vb), unquote(vc)))

        round_stmt =
          quote do
            t1 = unquote(vh) + unquote(s1_e) + unquote(ch) + unquote(ki) + unquote(wi_var)
            unquote(vd) = band(unquote(vd) + t1, 0xFFFFFFFF)
            unquote(vh) = band(t1 + unquote(s0_a) + unquote(maj), 0xFFFFFFFF)
          end

        next_state = [vh, va, vb, vc, vd, ve, vf, vg]
        {acc ++ w_update ++ [round_stmt], wt, next_state}
      end)

    [fa, fb, fc, fd, fe, ff, fg, fh] = final_state
    [vh0, vh1, vh2, vh3, vh4, vh5, vh6, vh7] = h_vars

    quote do
      unquote_splicing(stmts)
      {
        band(unquote(vh0) + unquote(fa), 0xFFFFFFFF),
        band(unquote(vh1) + unquote(fb), 0xFFFFFFFF),
        band(unquote(vh2) + unquote(fc), 0xFFFFFFFF),
        band(unquote(vh3) + unquote(fd), 0xFFFFFFFF),
        band(unquote(vh4) + unquote(fe), 0xFFFFFFFF),
        band(unquote(vh5) + unquote(ff), 0xFFFFFFFF),
        band(unquote(vh6) + unquote(fg), 0xFFFFFFFF),
        band(unquote(vh7) + unquote(fh), 0xFFFFFFFF)
      }
    end
  end
end

defmodule Bench do
  import Bitwise
  require Bench.Sha256Macros

  @chunk_len 1_048_576
  @reps 128

  defp compress_block(
         w0, w1, w2, w3, w4, w5, w6, w7,
         w8, w9, w10, w11, w12, w13, w14, w15,
         h0, h1, h2, h3, h4, h5, h6, h7
       ) do
    a = h0
    b = h1
    c = h2
    d = h3
    e = h4
    f = h5
    g = h6
    h = h7
    Bench.Sha256Macros.sha256_rounds()
  end

  defp compress_stream(<<>>, h0, h1, h2, h3, h4, h5, h6, h7) do
    {h0, h1, h2, h3, h4, h5, h6, h7}
  end

  defp compress_stream(
         <<w0::32, w1::32, w2::32, w3::32, w4::32, w5::32, w6::32, w7::32,
           w8::32, w9::32, w10::32, w11::32, w12::32, w13::32, w14::32, w15::32,
           rest::binary>>,
         h0, h1, h2, h3, h4, h5, h6, h7
       ) do
    {n0, n1, n2, n3, n4, n5, n6, n7} =
      compress_block(
        w0, w1, w2, w3, w4, w5, w6, w7,
        w8, w9, w10, w11, w12, w13, w14, w15,
        h0, h1, h2, h3, h4, h5, h6, h7
      )

    compress_stream(rest, n0, n1, n2, n3, n4, n5, n6, n7)
  end

  defp run_reps(0, _chunk, state), do: state

  defp run_reps(r, chunk, {h0, h1, h2, h3, h4, h5, h6, h7}) do
    next = compress_stream(chunk, h0, h1, h2, h3, h4, h5, h6, h7)
    run_reps(r - 1, chunk, next)
  end

  defp hex32(w) do
    w |> Integer.to_string(16) |> String.downcase() |> String.pad_leading(8, "0")
  end

  def main do
    chunk =
      for i <- 0..(@chunk_len - 1), into: <<>> do
        <<band(bxor(i * 31 + 17, bsr(i, 7)), 0xFF)>>
      end

    init = {
      0x6A09E667, 0xBB67AE85, 0x3C6EF372, 0xA54FF53A,
      0x510E527F, 0x9B05688C, 0x1F83D9AB, 0x5BE0CD19
    }

    {h0, h1, h2, h3, h4, h5, h6, h7} = run_reps(@reps, chunk, init)

    total_bits = @chunk_len * @reps * 8
    pad_block = <<0x80, 0::size(440), total_bits::64>>

    {d0, d1, d2, d3, d4, d5, d6, d7} =
      compress_stream(pad_block, h0, h1, h2, h3, h4, h5, h6, h7)

    digest =
      hex32(d0) <> hex32(d1) <> hex32(d2) <> hex32(d3) <>
        hex32(d4) <> hex32(d5) <> hex32(d6) <> hex32(d7)

    IO.puts("RESULT=#{digest}")
  end
end
