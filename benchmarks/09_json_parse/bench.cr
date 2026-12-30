class Parser
  getter obj_count : Int64 = 0_i64
  getter str_bytes : Int64 = 0_i64
  getter int_sum : Int64 = 0_i64
  getter dec_sum : Int64 = 0_i64
  getter true_count : Int64 = 0_i64

  @buf : Pointer(UInt8)
  @len : Int64
  @pos : Int64 = 0_i64

  def initialize(@buf : Pointer(UInt8), @len : Int64)
  end

  private def skip_ws : Nil
    while @pos < @len
      c = @buf[@pos]
      if c == 32_u8 || c == 10_u8 || c == 13_u8 || c == 9_u8
        @pos &+= 1_i64
      else
        break
      end
    end
  end

  private def parse_string : Nil
    @pos &+= 1_i64
    while @pos < @len
      c = @buf[@pos]
      @pos &+= 1_i64
      return if c == 34_u8
      if c == 92_u8 && @pos < @len
        @pos &+= 1_i64
        @str_bytes &+= 1_i64
      else
        @str_bytes &+= 1_i64
      end
    end
  end

  private def parse_object : Nil
    @obj_count &+= 1_i64
    @pos &+= 1_i64
    skip_ws
    if @pos < @len && @buf[@pos] == 125_u8
      @pos &+= 1_i64
      return
    end
    while @pos < @len
      skip_ws
      parse_string
      skip_ws
      @pos &+= 1_i64 if @pos < @len && @buf[@pos] == 58_u8
      parse_value
      skip_ws
      if @pos < @len && @buf[@pos] == 44_u8
        @pos &+= 1_i64
      elsif @pos < @len && @buf[@pos] == 125_u8
        @pos &+= 1_i64
        return
      else
        return
      end
    end
  end

  private def parse_array : Nil
    @pos &+= 1_i64
    skip_ws
    if @pos < @len && @buf[@pos] == 93_u8
      @pos &+= 1_i64
      return
    end
    while @pos < @len
      parse_value
      skip_ws
      if @pos < @len && @buf[@pos] == 44_u8
        @pos &+= 1_i64
      elsif @pos < @len && @buf[@pos] == 93_u8
        @pos &+= 1_i64
        return
      else
        return
      end
    end
  end

  private def parse_number : Nil
    sign = 1_i64
    if @pos < @len && @buf[@pos] == 45_u8
      sign = -1_i64
      @pos &+= 1_i64
    end
    iv = 0_i64
    while @pos < @len
      c = @buf[@pos]
      if c >= 48_u8 && c <= 57_u8
        iv = iv &* 10_i64 &+ (c &- 48_u8).to_i64
        @pos &+= 1_i64
      else
        break
      end
    end
    if @pos < @len && @buf[@pos] == 46_u8
      @pos &+= 1_i64
      frac = 0_i64
      digits = 0
      while @pos < @len
        c = @buf[@pos]
        if c >= 48_u8 && c <= 57_u8
          if digits < 2
            frac = frac &* 10_i64 &+ (c &- 48_u8).to_i64
            digits &+= 1
          end
          @pos &+= 1_i64
        else
          break
        end
      end
      while digits < 2
        frac &*= 10_i64
        digits &+= 1
      end
      @dec_sum &+= sign &* (iv &* 100_i64 &+ frac)
    else
      @int_sum &+= sign &* iv
    end
  end

  def parse_value : Nil
    skip_ws
    return if @pos >= @len
    c = @buf[@pos]
    if c == 123_u8
      parse_object
    elsif c == 91_u8
      parse_array
    elsif c == 34_u8
      parse_string
    elsif c == 116_u8
      @true_count &+= 1_i64
      @pos &+= 4_i64
    elsif c == 102_u8
      @pos &+= 5_i64
    elsif c == 110_u8
      @pos &+= 4_i64
    else
      parse_number
    end
  end
end

@[AlwaysInline]
def append_str(dst : Pointer(UInt8), pos : Int64, s : String) : Int64
  len = s.bytesize.to_i64
  (dst + pos).copy_from(s.to_unsafe, len)
  pos &+ len
end

@[AlwaysInline]
def append_i64(dst : Pointer(UInt8), pos : Int64, v : Int64) : Int64
  if v < 0_i64
    dst[pos] = 45_u8
    pos &+= 1_i64
    v = -v
  end
  tmp = uninitialized UInt8[32]
  n = 0
  if v == 0_i64
    tmp[n] = 48_u8
    n &+= 1
  else
    while v > 0_i64
      tmp[n] = (48_i64 &+ (v % 10_i64)).to_u8
      n &+= 1
      v //= 10_i64
    end
  end
  while n > 0
    n &-= 1
    dst[pos] = tmp[n]
    pos &+= 1_i64
  end
  pos
end

count = 100_000_i64
cap = count &* 128_i64 &+ 64_i64
buf = Pointer(UInt8).malloc(cap)

pos = 0_i64
buf[pos] = 91_u8
pos &+= 1_i64
i = 0_i64
while i < count
  if i > 0_i64
    buf[pos] = 44_u8
    pos &+= 1_i64
  end
  pos = append_str(buf, pos, "{\"id\":")
  pos = append_i64(buf, pos, i)
  pos = append_str(buf, pos, (i % 3_i64 != 0_i64) ? ",\"active\":true,\"score\":" : ",\"active\":false,\"score\":")
  pos = append_i64(buf, pos, (i &* 17_i64) % 1000_i64)
  buf[pos] = 46_u8
  pos &+= 1_i64
  frac = (i &* 31_i64) % 100_i64
  if frac < 10_i64
    buf[pos] = 48_u8
    pos &+= 1_i64
  end
  pos = append_i64(buf, pos, frac)
  pos = append_str(buf, pos, ((i & 1_i64) == 0_i64) ? ",\"tags\":[\"alpha\"," : ",\"tags\":[\"gamma\",")
  pos = append_str(buf, pos, ((i & 2_i64) == 0_i64) ? "\"beta\"],\"meta\":{\"x\":" : "\"delta\"],\"meta\":{\"x\":")
  pos = append_i64(buf, pos, (i &* 13_i64) % 500_i64)
  pos = append_str(buf, pos, ",\"y\":")
  pos = append_i64(buf, pos, -((i &* 7_i64) % 500_i64))
  pos = append_str(buf, pos, "}}")
  i &+= 1_i64
end
buf[pos] = 93_u8
pos &+= 1_i64

p = Parser.new(buf, pos)
p.parse_value
puts "RESULT=#{p.obj_count}:#{p.str_bytes}:#{p.int_sum}:#{p.dec_sum}:#{p.true_count}"
