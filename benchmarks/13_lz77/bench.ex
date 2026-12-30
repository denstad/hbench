defmodule Bench do
  import Bitwise

  @corpus_len 16 * 1024 * 1024
  @hash_size 65_536
  @max_dist 32_767
  @max_match 131
  @phrase "GET /api/v2/telemetry/frame?engine=bitters&shader=spirv16&pass=deferred HTTP/1.1\n"
  @phrase_len byte_size(@phrase)
  @phrase_head binary_part(@phrase, 0, 11)
  @phrase_tail binary_part(@phrase, 12, @phrase_len - 12)
  @mask64 0xFFFFFFFFFFFFFFFF
  @fnv_offset 14_695_981_039_346_656_037
  @fnv_prime 1_099_511_628_211

  defp build_random_run(_z, _pos, k, run, acc) when k >= run, do: acc

  defp build_random_run(z, pos, k, run, acc) do
    b = band(bxor(bsr(z, bsl(band(k, 7), 3)), pos + k), 0xFF)
    build_random_run(z, pos, k + 1, run, <<acc::binary, b>>)
  end

  defp build_corpus(pos, _rng, acc) when pos >= @corpus_len, do: acc

  defp build_corpus(pos, rng, acc) do
    rng2 = band(rng + 0x9E3779B97F4A7C15, @mask64)
    z = band(bxor(rng2, bsr(rng2, 30)) * 0xBF58476D1CE4E5B9, @mask64)
    z = band(bxor(z, bsr(z, 27)) * 0x94D049BB133111EB, @mask64)
    z = bxor(z, bsr(z, 31))

    if band(z, 3) != 0 do
      take = min(@corpus_len - pos, @phrase_len)

      chunk =
        if take == @phrase_len do
          ch = ?0 + band(bsr(z, 4), 7)
          <<@phrase_head::binary, ch, @phrase_tail::binary>>
        else
          if take > 12 do
            ch = ?0 + band(bsr(z, 4), 7)
            <<@phrase_head::binary, ch, binary_part(@phrase, 12, take - 12)::binary>>
          else
            binary_part(@phrase, 0, take)
          end
        end

      build_corpus(pos + take, rng2, <<acc::binary, chunk::binary>>)
    else
      run = min(8 + band(bsr(z, 8), 15), @corpus_len - pos)
      chunk = build_random_run(z, pos, 0, run, <<>>)
      build_corpus(pos + run, rng2, <<acc::binary, chunk::binary>>)
    end
  end

  defp init_ht(_ht, i) when i > @hash_size, do: :ok

  defp init_ht(ht, i) do
    :atomics.put(ht, i, 0xFFFFFFFF)
    init_ht(ht, i + 1)
  end

  defp load_u32_le(src, pos) do
    <<v::little-unsigned-32>> = binary_part(src, pos, 4)
    v
  end

  defp hash4(v) do
    bsr(band(v * 2_654_435_761, 0xFFFFFFFF), 16)
  end

  defp emit_literals(_src, lit_start, target, out) when lit_start >= target, do: out

  defp emit_literals(src, lit_start, target, out) do
    chunk = min(target - lit_start, 128)
    part = binary_part(src, lit_start, chunk)
    emit_literals(src, lit_start + chunk, target, <<out::binary, chunk - 1, part::binary>>)
  end

  defp insert_ht_range(_ht, cur, stop, _v, _rest) when cur >= stop, do: :ok

  defp insert_ht_range(ht, cur, stop, v, <<b, rest::binary>>) do
    :atomics.put(ht, hash4(v) + 1, cur)
    v2 = bor(bsr(v, 8), bsl(b, 24))
    insert_ht_range(ht, cur + 1, stop, v2, rest)
  end

  defp insert_ht_range(ht, cur, stop, v, <<>>) when cur < stop do
    :atomics.put(ht, hash4(v) + 1, cur)
    :ok
  end

  defp compress_loop(src, n, ht, ip, lit_start, out) when ip + 4 <= n do
    h = hash4(load_u32_le(src, ip))
    cand = :atomics.get(ht, h + 1)
    :atomics.put(ht, h + 1, ip)

    {best_len, best_dist} =
      if cand != 0xFFFFFFFF and ip > cand and ip - cand <= @max_dist do
        max_l = min(n - ip, @max_match)

        mlen =
          :binary.longest_common_prefix([
            binary_part(src, cand, max_l),
            binary_part(src, ip, max_l)
          ])

        if mlen >= 4, do: {mlen, ip - cand}, else: {0, 0}
      else
        {0, 0}
      end

    if best_len >= 4 do
      out2 = emit_literals(src, lit_start, ip, out)
      out3 = <<out2::binary, 128 + (best_len - 4), best_dist::little-unsigned-16>>
      next_ip = ip + best_len
      stop = min(next_ip, n - 3)

      if ip + 1 < stop do
        v0 = load_u32_le(src, ip + 1)
        extra_len = stop - (ip + 1) - 1
        extra_bytes = if extra_len > 0, do: binary_part(src, ip + 5, extra_len), else: <<>>
        insert_ht_range(ht, ip + 1, stop, v0, extra_bytes)
      end

      compress_loop(src, n, ht, next_ip, next_ip, out3)
    else
      compress_loop(src, n, ht, ip + 1, lit_start, out)
    end
  end

  defp compress_loop(src, n, _ht, _ip, lit_start, out) do
    emit_literals(src, lit_start, n, out)
  end

  defp write_win_lit(_win, <<>>, _op), do: :ok

  defp write_win_lit(win, <<b, rest::binary>>, op) do
    :atomics.put(win, band(op, 32_767) + 1, b)
    write_win_lit(win, rest, op + 1)
  end

  defp copy_match(_win, _op, _dist, 0, acc), do: acc

  defp copy_match(win, op, dist, rem_len, acc) do
    b = :atomics.get(win, band(op - dist, 32_767) + 1)
    :atomics.put(win, band(op, 32_767) + 1, b)
    copy_match(win, op + 1, dist, rem_len - 1, <<acc::binary, b>>)
  end

  defp decompress(<<>>, _win, _op, acc), do: acc

  defp decompress(<<tag, rest::binary>>, win, op, acc) when tag < 128 do
    len = tag + 1
    <<lit::binary-size(^len), rest2::binary>> = rest
    write_win_lit(win, lit, op)
    decompress(rest2, win, op + len, <<acc::binary, lit::binary>>)
  end

  defp decompress(<<tag, dist::little-unsigned-16, rest::binary>>, win, op, acc) do
    len = tag - 128 + 4
    acc2 = copy_match(win, op, dist, len, acc)
    decompress(rest, win, op + len, acc2)
  end

  defp fnv1a(<<b0, b1, b2, b3, b4, b5, b6, b7, rest::binary>>, h) do
    h = band(bxor(h, b0) * @fnv_prime, @mask64)
    h = band(bxor(h, b1) * @fnv_prime, @mask64)
    h = band(bxor(h, b2) * @fnv_prime, @mask64)
    h = band(bxor(h, b3) * @fnv_prime, @mask64)
    h = band(bxor(h, b4) * @fnv_prime, @mask64)
    h = band(bxor(h, b5) * @fnv_prime, @mask64)
    h = band(bxor(h, b6) * @fnv_prime, @mask64)
    h = band(bxor(h, b7) * @fnv_prime, @mask64)
    fnv1a(rest, h)
  end

  defp fnv1a(<<b, rest::binary>>, h) do
    fnv1a(rest, band(bxor(h, b) * @fnv_prime, @mask64))
  end

  defp fnv1a(<<>>, h), do: h

  def main do
    src = build_corpus(0, 0x123456789ABCDEF0, <<>>)
    ht = :atomics.new(@hash_size, signed: false)
    init_ht(ht, 1)

    comp = compress_loop(src, @corpus_len, ht, 0, 0, <<>>)
    win = :atomics.new(32_768, signed: false)
    dec = decompress(comp, win, 0, <<>>)

    if dec != src, do: raise("LZ77 mismatch")

    h = fnv1a(dec, @fnv_offset)
    IO.puts("RESULT=#{byte_size(comp)}:#{h}")
  end
end
