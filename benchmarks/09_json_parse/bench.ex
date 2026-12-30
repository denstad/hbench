defmodule Bench do
  import Bitwise

  @count 100_000

  defp build_json do
    items =
      for i <- 0..(@count - 1) do
        prefix = if i > 0, do: ",{\"id\":", else: "{\"id\":"
        active = if rem(i, 3) != 0, do: ",\"active\":true,\"score\":", else: ",\"active\":false,\"score\":"
        score_i = Integer.to_string(rem(i * 17, 1000))
        frac = rem(i * 31, 100)
        frac_s = if frac < 10, do: "0" <> Integer.to_string(frac), else: Integer.to_string(frac)
        tag1 = if band(i, 1) == 0, do: ",\"tags\":[\"alpha\",", else: ",\"tags\":[\"gamma\","
        tag2 = if band(i, 2) == 0, do: "\"beta\"],\"meta\":{\"x\":", else: "\"delta\"],\"meta\":{\"x\":"
        x_s = Integer.to_string(rem(i * 13, 500))
        y_s = Integer.to_string(-rem(i * 7, 500))

        [prefix, Integer.to_string(i), active, score_i, ".", frac_s, tag1, tag2, x_s, ",\"y\":", y_s, "}}"]
      end

    IO.iodata_to_binary(["[", items, "]"])
  end

  defp skip_ws(<<c, rest::binary>>) when c in [?\s, ?\n, ?\r, ?\t], do: skip_ws(rest)
  defp skip_ws(bin), do: bin

  defp parse_string(<<?", rest::binary>>, sb), do: {rest, sb}
  defp parse_string(<<?\\, _esc, rest::binary>>, sb), do: parse_string(rest, sb + 1)
  defp parse_string(<<_c, rest::binary>>, sb), do: parse_string(rest, sb + 1)
  defp parse_string(<<>>, sb), do: {<<>>, sb}

  defp parse_int(<<c, rest::binary>>, iv) when c >= ?0 and c <= ?9 do
    parse_int(rest, iv * 10 + (c - ?0))
  end

  defp parse_int(bin, iv), do: {bin, iv}

  defp parse_frac(<<c, rest::binary>>, frac, digits) when c >= ?0 and c <= ?9 do
    if digits < 2 do
      parse_frac(rest, frac * 10 + (c - ?0), digits + 1)
    else
      parse_frac(rest, frac, digits)
    end
  end

  defp parse_frac(bin, frac, 0), do: {bin, frac * 100}
  defp parse_frac(bin, frac, 1), do: {bin, frac * 10}
  defp parse_frac(bin, frac, _), do: {bin, frac}

  defp parse_number(<<?-, rest::binary>>, isum, dsum) do
    parse_number_body(rest, -1, isum, dsum)
  end

  defp parse_number(bin, isum, dsum) do
    parse_number_body(bin, 1, isum, dsum)
  end

  defp parse_number_body(bin, sign, isum, dsum) do
    {rest, iv} = parse_int(bin, 0)

    case rest do
      <<?., r2::binary>> ->
        {r3, frac} = parse_frac(r2, 0, 0)
        {r3, isum, dsum + sign * (iv * 100 + frac)}

      _ ->
        {rest, isum + sign * iv, dsum}
    end
  end

  defp parse_object_loop(bin, obj, sb, isum, dsum, trues) do
    <<?", r1::binary>> = skip_ws(bin)
    {r2, sb2} = parse_string(r1, sb)

    r3 =
      case skip_ws(r2) do
        <<?:, after_colon::binary>> -> after_colon
        other -> other
      end

    {r4, obj2, sb3, isum2, dsum2, trues2} = parse_value(r3, obj, sb2, isum, dsum, trues)

    case skip_ws(r4) do
      <<?,, r5::binary>> -> parse_object_loop(r5, obj2, sb3, isum2, dsum2, trues2)
      <<?}, r5::binary>> -> {r5, obj2, sb3, isum2, dsum2, trues2}
      r5 -> {r5, obj2, sb3, isum2, dsum2, trues2}
    end
  end

  defp parse_array_loop(bin, obj, sb, isum, dsum, trues) do
    {r1, obj2, sb2, isum2, dsum2, trues2} = parse_value(bin, obj, sb, isum, dsum, trues)

    case skip_ws(r1) do
      <<?,, r2::binary>> -> parse_array_loop(r2, obj2, sb2, isum2, dsum2, trues2)
      <<?], r2::binary>> -> {r2, obj2, sb2, isum2, dsum2, trues2}
      r2 -> {r2, obj2, sb2, isum2, dsum2, trues2}
    end
  end

  defp parse_value(bin, obj, sb, isum, dsum, trues) do
    case skip_ws(bin) do
      <<?{, rest::binary>> ->
        case skip_ws(rest) do
          <<?}, r2::binary>> -> {r2, obj + 1, sb, isum, dsum, trues}
          r2 -> parse_object_loop(r2, obj + 1, sb, isum, dsum, trues)
        end

      <<?[, rest::binary>> ->
        case skip_ws(rest) do
          <<?], r2::binary>> -> {r2, obj, sb, isum, dsum, trues}
          r2 -> parse_array_loop(r2, obj, sb, isum, dsum, trues)
        end

      <<?", rest::binary>> ->
        {r2, sb2} = parse_string(rest, sb)
        {r2, obj, sb2, isum, dsum, trues}

      <<?t, _, _, _, rest::binary>> ->
        {rest, obj, sb, isum, dsum, trues + 1}

      <<?f, _, _, _, _, rest::binary>> ->
        {rest, obj, sb, isum, dsum, trues}

      <<?n, _, _, _, rest::binary>> ->
        {rest, obj, sb, isum, dsum, trues}

      <<>> ->
        {<<>>, obj, sb, isum, dsum, trues}

      other ->
        {r2, isum2, dsum2} = parse_number(other, isum, dsum)
        {r2, obj, sb, isum2, dsum2, trues}
    end
  end

  def main do
    buf = build_json()
    {_rest, obj, sb, isum, dsum, trues} = parse_value(buf, 0, 0, 0, 0, 0)
    IO.puts("RESULT=#{obj}:#{sb}:#{isum}:#{dsum}:#{trues}")
  end
end
