OP_CHAR  = 0_u8
OP_RANGE = 1_u8
OP_ANY   = 2_u8
OP_SPLIT = 3_u8
OP_JMP   = 4_u8
OP_MATCH = 5_u8

struct Inst
  getter op : UInt8
  getter c1 : UInt8
  getter c2 : UInt8
  getter x : UInt16
  getter y : UInt16

  def initialize(@op : UInt8, @c1 : UInt8, @c2 : UInt8, @x : UInt16, @y : UInt16)
  end
end

PROG = StaticArray[
  Inst.new(OP_SPLIT, 0_u8, 0_u8, 3_u16, 1_u16),
  Inst.new(OP_ANY, 0_u8, 0_u8, 0_u16, 0_u16),
  Inst.new(OP_JMP, 0_u8, 0_u8, 0_u16, 0_u16),
  Inst.new(OP_SPLIT, 0_u8, 0_u8, 4_u16, 8_u16),
  Inst.new(OP_CHAR, 'e'.ord.to_u8, 0_u8, 0_u16, 0_u16),
  Inst.new(OP_CHAR, 'r'.ord.to_u8, 0_u8, 0_u16, 0_u16),
  Inst.new(OP_CHAR, 'r'.ord.to_u8, 0_u8, 0_u16, 0_u16),
  Inst.new(OP_JMP, 0_u8, 0_u8, 12_u16, 0_u16),
  Inst.new(OP_CHAR, 'w'.ord.to_u8, 0_u8, 0_u16, 0_u16),
  Inst.new(OP_CHAR, 'a'.ord.to_u8, 0_u8, 0_u16, 0_u16),
  Inst.new(OP_CHAR, 'r'.ord.to_u8, 0_u8, 0_u16, 0_u16),
  Inst.new(OP_CHAR, 'n'.ord.to_u8, 0_u8, 0_u16, 0_u16),
  Inst.new(OP_RANGE, '0'.ord.to_u8, '9'.ord.to_u8, 0_u16, 0_u16),
  Inst.new(OP_SPLIT, 0_u8, 0_u8, 12_u16, 14_u16),
  Inst.new(OP_CHAR, ':'.ord.to_u8, 0_u8, 0_u16, 0_u16),
  Inst.new(OP_RANGE, 'a'.ord.to_u8, 'z'.ord.to_u8, 0_u16, 0_u16),
  Inst.new(OP_SPLIT, 0_u8, 0_u8, 15_u16, 17_u16),
  Inst.new(OP_SPLIT, 0_u8, 0_u8, 18_u16, 21_u16),
  Inst.new(OP_CHAR, 'd'.ord.to_u8, 0_u8, 0_u16, 0_u16),
  Inst.new(OP_CHAR, 'x'.ord.to_u8, 0_u8, 0_u16, 0_u16),
  Inst.new(OP_JMP, 0_u8, 0_u8, 23_u16, 0_u16),
  Inst.new(OP_CHAR, 'v'.ord.to_u8, 0_u8, 0_u16, 0_u16),
  Inst.new(OP_CHAR, 'k'.ord.to_u8, 0_u8, 0_u16, 0_u16),
  Inst.new(OP_SPLIT, 0_u8, 0_u8, 24_u16, 26_u16),
  Inst.new(OP_RANGE, '0'.ord.to_u8, '9'.ord.to_u8, 0_u16, 0_u16),
  Inst.new(OP_JMP, 0_u8, 0_u8, 27_u16, 0_u16),
  Inst.new(OP_RANGE, 'a'.ord.to_u8, 'f'.ord.to_u8, 0_u16, 0_u16),
  Inst.new(OP_SPLIT, 0_u8, 0_u8, 23_u16, 28_u16),
  Inst.new(OP_MATCH, 0_u8, 0_u8, 0_u16, 0_u16),
]

NUM_STATES =      29
NUM_LINES  = 400_000_u32
LINE_LEN   =      64

class NfaMatcher
  @visited : StaticArray(UInt32, 29)
  @cur : StaticArray(UInt16, 29)
  @nxt : StaticArray(UInt16, 29)
  @stack : StaticArray(UInt16, 64)
  @gen : UInt32 = 0_u32

  def initialize
    @visited = StaticArray(UInt32, 29).new(0_u32)
    @cur = StaticArray(UInt16, 29).new(0_u16)
    @nxt = StaticArray(UInt16, 29).new(0_u16)
    @stack = StaticArray(UInt16, 64).new(0_u16)
  end

  @[AlwaysInline]
  private def add_state(list : Pointer(UInt16), len : Int32, gen : UInt32, pc : UInt16) : Int32
    vis = @visited.to_unsafe
    stk = @stack.to_unsafe
    prog = PROG.to_unsafe
    sp = 0
    stk[sp] = pc
    sp &+= 1
    while sp > 0
      sp &-= 1
      s = stk[sp]
      next if vis[s] == gen
      vis[s] = gen
      inst = prog[s]
      op = inst.op
      if op == OP_SPLIT
        stk[sp] = inst.y
        sp &+= 1
        stk[sp] = inst.x
        sp &+= 1
      elsif op == OP_JMP
        stk[sp] = inst.x
        sp &+= 1
      else
        list[len] = s
        len &+= 1
      end
    end
    len
  end

  def match(line : Pointer(UInt8), len : Int32) : Bool
    cur = @cur.to_unsafe
    nxt = @nxt.to_unsafe
    prog = PROG.to_unsafe
    @gen &+= 1_u32
    cur_len = add_state(cur, 0, @gen, 0_u16)

    i = 0
    while i < len
      ch = line[i]
      nxt_len = 0
      @gen &+= 1_u32
      gen = @gen
      k = 0
      while k < cur_len
        s = cur[k]
        inst = prog[s]
        op = inst.op
        if op == OP_MATCH
          return true
        elsif op == OP_CHAR
          nxt_len = add_state(nxt, nxt_len, gen, s &+ 1_u16) if ch == inst.c1
        elsif op == OP_RANGE
          nxt_len = add_state(nxt, nxt_len, gen, s &+ 1_u16) if ch >= inst.c1 && ch <= inst.c2
        elsif op == OP_ANY
          nxt_len = add_state(nxt, nxt_len, gen, s &+ 1_u16)
        end
        k &+= 1
      end
      cur_len = nxt_len
      k = 0
      while k < cur_len
        cur[k] = nxt[k]
        k &+= 1
      end
      return false if cur_len == 0
      i &+= 1
    end

    k = 0
    while k < cur_len
      return true if prog[cur[k]].op == OP_MATCH
      k &+= 1
    end
    false
  end
end

@[AlwaysInline]
def next_splitmix(state : UInt64) : {UInt64, UInt64}
  s = state &+ 0x9E3779B97F4A7C15_u64
  z = s
  z = (z ^ z.unsafe_shr(30)) &* 0xBF58476D1CE4E5B9_u64
  z = (z ^ z.unsafe_shr(27)) &* 0x94D049BB133111EB_u64
  {s, z ^ z.unsafe_shr(31)}
end

line_arr = uninitialized UInt8[64]
line = line_arr.to_unsafe
matcher = NfaMatcher.new
rng = 0xCAFEBABE12345678_u64
matches = 0_u64
checksum = 14695981039346656037_u64
hex = "0123456789abcdef".to_unsafe

idx = 0_u32
while idx < NUM_LINES
  rng, r0 = next_splitmix(rng)
  rng, r1 = next_splitmix(rng)
  i = 0_u64
  while i < LINE_LEN.to_u64
    line[i] = (97_u64 &+ ((r0 &+ i &* 7_u64 &+ idx.to_u64) % 26_u64)).to_u8
    i &+= 1_u64
  end

  pos = (r0 & 31_u64).to_i32
  kind = (r0.unsafe_shr(8) & 7_u64).to_u32
  if kind < 5_u32
    if (kind & 1_u32) == 0_u32
      line[pos] = 'e'.ord.to_u8; pos &+= 1
      line[pos] = 'r'.ord.to_u8; pos &+= 1
      line[pos] = 'r'.ord.to_u8; pos &+= 1
    else
      line[pos] = 'w'.ord.to_u8; pos &+= 1
      line[pos] = 'a'.ord.to_u8; pos &+= 1
      line[pos] = 'r'.ord.to_u8; pos &+= 1
      line[pos] = 'n'.ord.to_u8; pos &+= 1
    end
    line[pos] = (48_u64 &+ (r1 % 10_u64)).to_u8; pos &+= 1
    line[pos] = (48_u64 &+ (r1.unsafe_shr(4) % 10_u64)).to_u8; pos &+= 1
    line[pos] = (kind == 4_u32 ? '_' : ':').ord.to_u8; pos &+= 1
    line[pos] = 's'.ord.to_u8; pos &+= 1
    line[pos] = 'h'.ord.to_u8; pos &+= 1
    line[pos] = 'd'.ord.to_u8; pos &+= 1
    if (r1 & 3_u64) == 0_u64
      line[pos] = 'd'.ord.to_u8; pos &+= 1
      line[pos] = 'x'.ord.to_u8; pos &+= 1
    elsif (r1 & 3_u64) == 1_u64
      line[pos] = 'v'.ord.to_u8; pos &+= 1
      line[pos] = 'k'.ord.to_u8; pos &+= 1
    else
      line[pos] = 'g'.ord.to_u8; pos &+= 1
      line[pos] = 'l'.ord.to_u8; pos &+= 1
    end
    line[pos] = hex[r1.unsafe_shr(8) & 15_u64]; pos &+= 1
    line[pos] = hex[r1.unsafe_shr(12) & 15_u64]; pos &+= 1
  end

  if matcher.match(line, LINE_LEN)
    matches &+= 1_u64
    checksum = (checksum ^ idx.to_u64) &* 1099511628211_u64
  end
  idx &+= 1_u32
end

puts "RESULT=#{matches}:#{checksum}"
