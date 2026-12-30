defmodule Bench do
  import Bitwise

  @num_nodes 200_000
  @deg 6
  @num_edges @num_nodes * @deg
  @inf_dist 0x3FFFFFFFFFFFFFFF
  @mask64 0xFFFFFFFFFFFFFFFF

  defp splitmix64(state) do
    s = band(state + 0x9E3779B97F4A7C15, @mask64)
    z = band(bxor(s, bsr(s, 30)) * 0xBF58476D1CE4E5B9, @mask64)
    z = band(bxor(z, bsr(z, 27)) * 0x94D049BB133111EB, @mask64)
    {bxor(z, bsr(z, 31)), s}
  end

  defp build_edges(_edges, u, _rng) when u >= @num_nodes, do: :ok

  defp build_edges(edges, u, rng) do
    base = u * @deg + 1
    to0 = if u + 1 < @num_nodes, do: u + 1, else: 0
    {r0, rng} = splitmix64(rng)
    wt0 = rem(r0, 997) + 1
    :atomics.put(edges, base, bor(bsl(wt0, 20), to0))

    {r1, rng} = splitmix64(rng)
    {r2, rng} = splitmix64(rng)
    :atomics.put(edges, base + 1, bor(bsl(rem(r2, 997) + 1, 20), rem(r1, @num_nodes)))

    {r1, rng} = splitmix64(rng)
    {r2, rng} = splitmix64(rng)
    :atomics.put(edges, base + 2, bor(bsl(rem(r2, 997) + 1, 20), rem(r1, @num_nodes)))

    {r1, rng} = splitmix64(rng)
    {r2, rng} = splitmix64(rng)
    :atomics.put(edges, base + 3, bor(bsl(rem(r2, 997) + 1, 20), rem(r1, @num_nodes)))

    {r1, rng} = splitmix64(rng)
    {r2, rng} = splitmix64(rng)
    :atomics.put(edges, base + 4, bor(bsl(rem(r2, 997) + 1, 20), rem(r1, @num_nodes)))

    {r1, rng} = splitmix64(rng)
    {r2, rng} = splitmix64(rng)
    :atomics.put(edges, base + 5, bor(bsl(rem(r2, 997) + 1, 20), rem(r1, @num_nodes)))

    build_edges(edges, u + 1, rng)
  end

  defp sift_up(heap, i, item) when i > 1 do
    p = bsr(i, 1)
    pv = :atomics.get(heap, p)

    if pv <= item do
      :atomics.put(heap, i, item)
    else
      :atomics.put(heap, i, pv)
      sift_up(heap, p, item)
    end
  end

  defp sift_up(heap, i, item), do: :atomics.put(heap, i, item)

  defp heap_push(heap, hlen, dist, node_id) do
    hlen2 = hlen + 1
    item = bor(bsl(dist, 20), node_id)
    sift_up(heap, hlen2, item)
    hlen2
  end

  defp sift_down(heap, i, n, last) do
    l = bsl(i, 1)

    if l > n do
      :atomics.put(heap, i, last)
    else
      r = l + 1
      lv = :atomics.get(heap, l)

      {c, cv} =
        if r <= n do
          rv = :atomics.get(heap, r)
          if rv < lv, do: {r, rv}, else: {l, lv}
        else
          {l, lv}
        end

      if last <= cv do
        :atomics.put(heap, i, last)
      else
        :atomics.put(heap, i, cv)
        sift_down(heap, c, n, last)
      end
    end
  end

  defp relax_edges(_edges, _dist, _heap, hlen, _cur_d, _base, 6), do: hlen

  defp relax_edges(edges, dist, heap, hlen, cur_d, base, k) do
    packed = :atomics.get(edges, base + k)
    v = band(packed, 0xFFFFF)
    nd = cur_d + bsr(packed, 20)
    dv = :atomics.get(dist, v + 1)

    hlen2 =
      if nd < dv do
        :atomics.put(dist, v + 1, nd)
        heap_push(heap, hlen, nd, v)
      else
        hlen
      end

    relax_edges(edges, dist, heap, hlen2, cur_d, base, k + 1)
  end

  defp dijkstra_loop(_edges, _dist, _heap, 0), do: :ok

  defp dijkstra_loop(edges, dist, heap, hlen) do
    top = :atomics.get(heap, 1)
    hlen2 = hlen - 1

    if hlen2 > 0 do
      last = :atomics.get(heap, hlen)
      sift_down(heap, 1, hlen2, last)
    end

    cur_d = bsr(top, 20)
    u = band(top, 0xFFFFF)

    if cur_d > :atomics.get(dist, u + 1) do
      dijkstra_loop(edges, dist, heap, hlen2)
    else
      hlen3 = relax_edges(edges, dist, heap, hlen2, cur_d, u * @deg + 1, 0)
      dijkstra_loop(edges, dist, heap, hlen3)
    end
  end

  defp reset_dist(_dist, i) when i > @num_nodes, do: :ok

  defp reset_dist(dist, i) do
    :atomics.put(dist, i, @inf_dist)
    reset_dist(dist, i + 1)
  end

  defp sum_dist(_dist, i, checksum, max_d) when i > @num_nodes, do: {checksum, max_d}

  defp sum_dist(dist, i, checksum, max_d) do
    d = :atomics.get(dist, i)
    max2 = if d > max_d, do: d, else: max_d
    sum_dist(dist, i + 1, checksum + d, max2)
  end

  defp run_sources(_edges, _dist, _heap, 3, checksum, max_d), do: {checksum, max_d}

  defp run_sources(edges, dist, heap, src, checksum, max_d) do
    reset_dist(dist, 1)
    :atomics.put(dist, src + 1, 0)
    hlen = heap_push(heap, 0, 0, src)
    dijkstra_loop(edges, dist, heap, hlen)
    {c2, m2} = sum_dist(dist, 1, checksum, max_d)
    run_sources(edges, dist, heap, src + 1, c2, m2)
  end

  def main do
    edges = :atomics.new(@num_edges, signed: false)
    dist = :atomics.new(@num_nodes, signed: false)
    heap = :atomics.new(@num_edges + 16, signed: false)

    build_edges(edges, 0, 0x123456789ABCDEF0)
    {checksum, max_d} = run_sources(edges, dist, heap, 0, 0, 0)
    IO.puts("RESULT=#{checksum} #{max_d}")
  end
end
