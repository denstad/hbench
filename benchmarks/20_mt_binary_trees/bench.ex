defmodule Bench do
  import Bitwise

  @min_depth 4
  @max_depth 16
  @rounds 2
  @threads 16

  defp make_tree(0), do: {nil, nil}
  defp make_tree(depth), do: {make_tree(depth - 1), make_tree(depth - 1)}

  defp check_tree({nil, nil}), do: 1
  defp check_tree({l, r}), do: 1 + check_tree(l) + check_tree(r)

  defp iter_loop(0, _depth, acc), do: acc

  defp iter_loop(n, depth, acc) do
    iter_loop(n - 1, depth, acc + check_tree(make_tree(depth)))
  end

  defp depth_loop(depth, acc) when depth > @max_depth, do: acc

  defp depth_loop(depth, acc) do
    iters = div(bsl(1, @max_depth - depth + @min_depth), @threads)
    depth_loop(depth + 2, iter_loop(iters, depth, acc))
  end

  defp round_loop(0, acc), do: acc
  defp round_loop(r, acc), do: round_loop(r - 1, depth_loop(@min_depth, acc))

  def main do
    stretch_check = check_tree(make_tree(@max_depth + 1))
    long_lived = make_tree(@max_depth)

    total_check =
      1..@threads
      |> Enum.map(fn _ -> Task.async(fn -> round_loop(@rounds, 0) end) end)
      |> Task.await_many(:infinity)
      |> Enum.sum()

    long_check = check_tree(long_lived)
    IO.puts("RESULT=#{stretch_check}:#{total_check}:#{long_check}")
  end
end
