defmodule Bench do
  @n 512

  defp build_a_row(i) do
    for j <- 0..(@n - 1) do
      (rem(i * 131 + j * 17, 1024) - 512.0) / 512.0
    end
    |> List.to_tuple()
  end

  defp build_bt_col(j) do
    for k <- 0..(@n - 1) do
      (rem(k * 37 + j * 97, 1024) - 512.0) / 512.0
    end
    |> List.to_tuple()
  end

  defp dot8(_ra, _cb, @n, acc), do: acc

  defp dot8(ra, cb, k, acc) do
    s =
      elem(ra, k) * elem(cb, k) +
        elem(ra, k + 1) * elem(cb, k + 1) +
        elem(ra, k + 2) * elem(cb, k + 2) +
        elem(ra, k + 3) * elem(cb, k + 3) +
        elem(ra, k + 4) * elem(cb, k + 4) +
        elem(ra, k + 5) * elem(cb, k + 5) +
        elem(ra, k + 6) * elem(cb, k + 6) +
        elem(ra, k + 7) * elem(cb, k + 7)

    dot8(ra, cb, k + 8, acc + s)
  end

  defp mul_row(_ra, _bt, _i, @n, trace, sample), do: {trace, sample}

  defp mul_row(ra, bt, i, j, trace, sample) do
    v = dot8(ra, elem(bt, j), 0, 0.0)
    trace2 = if i == j, do: trace + v, else: trace
    idx = i * @n + j
    sample2 = if rem(idx, 7) == 0, do: sample + v, else: sample
    mul_row(ra, bt, i, j + 1, trace2, sample2)
  end

  defp mul_all(_a, _bt, @n, trace, sample), do: {trace, sample}

  defp mul_all(a, bt, i, trace, sample) do
    {trace2, sample2} = mul_row(elem(a, i), bt, i, 0, trace, sample)
    mul_all(a, bt, i + 1, trace2, sample2)
  end

  def main do
    a = for(i <- 0..(@n - 1), do: build_a_row(i)) |> List.to_tuple()
    bt = for(j <- 0..(@n - 1), do: build_bt_col(j)) |> List.to_tuple()

    {trace, sample} = mul_all(a, bt, 0, 0.0, 0.0)

    tr = trunc(trace * 1_000_000.0 + if(trace < 0.0, do: -0.5, else: 0.5))
    sp = trunc(sample * 1_000_000.0 + if(sample < 0.0, do: -0.5, else: 0.5))
    IO.puts("RESULT=#{tr}:#{sp}")
  end
end
