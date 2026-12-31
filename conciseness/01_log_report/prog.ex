defmodule Prog do
  defp parse_uint(s) do
    case Integer.parse(s) do
      {n, ""} when n >= 0 and binary_part(s, 0, 1) not in ["+", "-"] -> {:ok, n}
      _ -> :error
    end
  end

  defp parse_row(line) do
    case String.split(line, ",") do
      [ts, env, svc, path, st, lat, bytes] when env != "" and svc != "" and path != "" ->
        with {:ok, _} <- parse_uint(ts),
             {:ok, status} when status in 100..599 <- parse_uint(st),
             {:ok, lat_ms} <- parse_uint(lat),
             {:ok, nbytes} <- parse_uint(bytes) do
          {:ok, env, svc, path, status, lat_ms, nbytes}
        else
          _ -> :malformed
        end

      _ ->
        :malformed
    end
  end

  defp process_line(raw, {header_seen, matched, filtered, malformed, services}) do
    line = String.trim(raw)

    cond do
      line == "" or String.starts_with?(line, "#") ->
        {header_seen, matched, filtered, malformed, services}

      not header_seen and line == "ts,env,service,path,status,latency_ms,bytes" ->
        {true, matched, filtered, malformed, services}

      true ->
        case parse_row(line) do
          :malformed ->
            {header_seen, matched, filtered, malformed + 1, services}

          {:ok, env, _svc, path, _st, _lat, _bytes} when env != "prod" or path == "/health" ->
            {header_seen, matched, filtered + 1, malformed, services}

          {:ok, _env, svc, _path, status, lat, nbytes} ->
            err = if status >= 500, do: 1, else: 0

            updated =
              Map.update(services, svc, {1, err, nbytes, lat, [lat]}, fn {c, e, b, s, ls} ->
                {c + 1, e + err, b + nbytes, s + lat, [lat | ls]}
              end)

            {header_seen, matched + 1, filtered, malformed, updated}
        end
    end
  end

  defp summarize({name, {count, errors, bytes, sum_lat, lats}}) do
    sorted = lats |> Enum.sort() |> List.to_tuple()
    idx = (div(95 * count + 99, 100) - 1) |> max(0) |> min(count - 1)

    %{
      service: name,
      count: count,
      errors: errors,
      bytes: bytes,
      min_ms: elem(sorted, 0),
      avg_ms: div(sum_lat, count),
      p95_ms: elem(sorted, idx),
      max_ms: elem(sorted, count - 1)
    }
  end

  defp format_service(s) do
    ~s({"service":#{JSON.encode!(s.service)},"count":#{s.count},"errors":#{s.errors},"bytes":#{s.bytes},) <>
      ~s("min_ms":#{s.min_ms},"avg_ms":#{s.avg_ms},"p95_ms":#{s.p95_ms},"max_ms":#{s.max_ms}})
  end

  def main do
    {_hdr, matched, filtered, malformed, services} =
      IO.stream(:stdio, :line)
      |> Enum.reduce({false, 0, 0, 0, %{}}, &process_line/2)

    body =
      services
      |> Enum.map(&summarize/1)
      |> Enum.sort_by(&{-&1.errors, -&1.p95_ms, &1.service})
      |> Enum.map_join(",", &format_service/1)

    IO.puts(
      ~s(RESULT={"matched":#{matched},"filtered":#{filtered},"malformed":#{malformed},"services":[#{body}]})
    )
  end
end
