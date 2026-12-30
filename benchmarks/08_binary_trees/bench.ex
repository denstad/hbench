defmodule Bench do
  import Bitwise

  @min_depth 4
  @max_depth 16
  @stretch_depth @max_depth + 1

  defp make_tree(0), do: {nil, nil}
  defp make_tree(depth), do: {make_tree(depth - 1), make_tree(depth - 1)}

  defp check_tree({nil, nil}), do: 1
  defp check_tree({l, r}), do: 1 + check_tree(l) + check_tree(r)

  defp iter_loop(0, _depth, acc), do: acc

  defp iter_loop(n, depth, acc) do
    iter_loop(n - 1, depth, acc + check_tree(make_tree(depth)))
  end

  defp depth_loop(depth, total) when depth > @max_depth, do: total

  defp depth_loop(depth, total) do
    iterations = bsl(1, @max_depth - depth + @min_depth)
    check = iter_loop(iterations, depth, 0)
    depth_loop(depth + 2, total + check)
  end

  def main do
    stretch_check = check_tree(make_tree(@stretch_depth))
    long_lived = make_tree(@max_depth)
    total_check = depth_loop(@min_depth, 0)
    long_check = check_tree(long_lived)
    IO.puts("RESULT=#{stretch_check}:#{total_check}:#{long_check}")
  end
end
