MIN_DEPTH =  4
MAX_DEPTH = 16
ROUNDS    =  2
THREADS   = 16

class Node
  getter left : Node?
  getter right : Node?

  def initialize(@left : Node?, @right : Node?)
  end
end

def make_tree(depth : Int32) : Node
  if depth > 0
    Node.new(make_tree(depth &- 1), make_tree(depth &- 1))
  else
    Node.new(nil, nil)
  end
end

def check_tree(n : Node) : Int64
  if l = n.left
    1_i64 &+ check_tree(l) &+ check_tree(n.right.not_nil!)
  else
    1_i64
  end
end

def tree_worker(tid : Int32, out_sums : Pointer(Int64)) : Nil
  sum = 0_i64
  r = 0
  while r < ROUNDS
    depth = MIN_DEPTH
    while depth <= MAX_DEPTH
      iters = (1 << (MAX_DEPTH &- depth &+ MIN_DEPTH)) // THREADS
      i = 0
      while i < iters
        t = make_tree(depth)
        sum &+= check_tree(t)
        i &+= 1
      end
      depth &+= 2
    end
    r &+= 1
  end
  out_sums[tid] = sum
end

def spawn_worker(tid : Int32, out_sums : Pointer(Int64)) : Thread
  Thread.new { tree_worker(tid, out_sums) }
end

stretch_depth = MAX_DEPTH &+ 1
stretch = make_tree(stretch_depth)
stretch_check = check_tree(stretch)
stretch = nil

long_lived = make_tree(MAX_DEPTH)

out_sums = Pointer(Int64).malloc(THREADS)
threads = Array(Thread).new(THREADS) do |t|
  spawn_worker(t, out_sums)
end

total_check = 0_i64
THREADS.times do |t|
  threads[t].join
  total_check &+= out_sums[t]
end

long_check = check_tree(long_lived)
puts "RESULT=#{stretch_check}:#{total_check}:#{long_check}"
