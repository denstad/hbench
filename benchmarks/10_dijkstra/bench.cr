NUM_NODES = 200_000_i64
DEG       =       6_i64
NUM_EDGES = NUM_NODES &* DEG
INF_DIST  = 0x3fffffffffffffff_u64

struct HeapItem
  getter dist : UInt64
  getter node : UInt32

  def initialize(@dist : UInt64, @node : UInt32)
  end
end

class MinHeap
  getter len : Int64 = 0_i64

  @buf : Pointer(HeapItem)
  @cap : Int64

  def initialize
    @cap = 1024_i64
    @buf = Pointer(HeapItem).malloc(@cap)
  end

  def clear : Nil
    @len = 0_i64
  end

  def push(dist : UInt64, node : UInt32) : Nil
    if @len == @cap
      @cap &*= 2_i64
      @buf = @buf.realloc(@cap)
    end
    i = @len
    @len &+= 1_i64
    h = @buf
    while i > 0_i64
      p = (i &- 1_i64).unsafe_shr(1)
      break if h[p].dist <= dist
      h[i] = h[p]
      i = p
    end
    h[i] = HeapItem.new(dist, node)
  end

  def pop : HeapItem
    h = @buf
    top = h[0]
    @len &-= 1_i64
    n = @len
    if n > 0_i64
      last = h[n]
      i = 0_i64
      loop do
        l = i.unsafe_shl(1) &+ 1_i64
        break if l >= n
        r = l &+ 1_i64
        c = (r < n && h[r].dist < h[l].dist) ? r : l
        break if last.dist <= h[c].dist
        h[i] = h[c]
        i = c
      end
      h[i] = last
    end
    top
  end
end

@[AlwaysInline]
def next_splitmix(state : UInt64) : {UInt64, UInt64}
  s = state &+ 0x9e3779b97f4a7c15_u64
  z = s
  z = (z ^ z.unsafe_shr(30)) &* 0xbf58476d1ce4e5b9_u64
  z = (z ^ z.unsafe_shr(27)) &* 0x94d049bb133111eb_u64
  {s, z ^ z.unsafe_shr(31)}
end

to = Pointer(UInt32).malloc(NUM_EDGES)
wt = Pointer(UInt32).malloc(NUM_EDGES)
dist = Pointer(UInt64).malloc(NUM_NODES)

rng = 0x123456789abcdef0_u64
u = 0_i64
while u < NUM_NODES
  base = u &* DEG
  to[base] = (u &+ 1_i64 < NUM_NODES) ? (u &+ 1_i64).to_u32 : 0_u32
  rng, r0 = next_splitmix(rng)
  wt[base] = ((r0 % 997_u64) &+ 1_u64).to_u32
  k = 1_i64
  while k < DEG
    rng, r1 = next_splitmix(rng)
    rng, r2 = next_splitmix(rng)
    to[base &+ k] = (r1 % NUM_NODES.to_u64).to_u32
    wt[base &+ k] = ((r2 % 997_u64) &+ 1_u64).to_u32
    k &+= 1_i64
  end
  u &+= 1_i64
end

heap = MinHeap.new
checksum = 0_u64
max_dist = 0_u64

src = 0_u32
while src < 3_u32
  i = 0_i64
  while i < NUM_NODES
    dist[i] = INF_DIST
    i &+= 1_i64
  end
  heap.clear
  dist[src] = 0_u64
  heap.push(0_u64, src)

  while heap.len > 0_i64
    cur = heap.pop
    next if cur.dist > dist[cur.node]
    base = cur.node.to_i64 &* DEG
    k = 0_i64
    while k < DEG
      v = to[base &+ k]
      nd = cur.dist &+ wt[base &+ k].to_u64
      if nd < dist[v]
        dist[v] = nd
        heap.push(nd, v)
      end
      k &+= 1_i64
    end
  end

  i = 0_i64
  while i < NUM_NODES
    d = dist[i]
    checksum &+= d
    max_dist = d if d > max_dist
    i &+= 1_i64
  end
  src &+= 1_u32
end

puts "RESULT=#{checksum} #{max_dist}"
