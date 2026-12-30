defmodule Bench do
  @n 1024
  @threads 16
  @rows_per div(@n, @threads)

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
    sample2 = if rem(i * @n + j, 7) == 0, do: sample + v, else: sample
    mul_row(ra, bt, i, j + 1, trace2, sample2)
  end

  defp worker_rows(i, r1, _bt, trace, sample) when i >= r1, do: {trace, sample}

  defp worker_rows(i, r1, bt, trace, sample) do
    ra = build_a_row(i)
    {t2, s2} = mul_row(ra, bt, i, 0, trace, sample)
    worker_rows(i + 1, r1, bt, t2, s2)
  end

  def main do
    bt = for(j <- 0..(@n - 1), do: build_bt_col(j)) |> List.to_tuple()
    :persistent_term.put({__MODULE__, :bt}, bt)

    results =
      0..(@threads - 1)
      |> Enum.map(fn t ->
        r0 = t * @rows_per
        r1 = r0 + @rows_per

        Task.async(fn ->
          shared_bt = :persistent_term.get({__MODULE__, :bt})
          worker_rows(r0, r1, shared_bt, 0.0, 0.0)
        end)
      end)
      |> Task.await_many(:infinity)

    {trace, sample} =
      Enum.reduce(results, {0.0, 0.0}, fn {t, s}, {at, as} ->
        {at + t, as + s}
      end)

    tr = trunc(trace * 1_000_000.0 + if(trace < 0.0, do: -0.5, else: 0.5))
    sp = trunc(sample * 1_000_000.0 + if(sample < 0.0, do: -0.5, else: 0.5))
    IO.puts("RESULT=#{tr}:#{sp}")
  end
end
