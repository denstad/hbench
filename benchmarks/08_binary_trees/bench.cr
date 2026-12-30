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

min_depth = 4
max_depth = 16
stretch_depth = max_depth &+ 1

stretch = make_tree(stretch_depth)
stretch_check = check_tree(stretch)
stretch = nil

long_lived = make_tree(max_depth)

total_check = 0_i64
depth = min_depth
while depth <= max_depth
  iterations = 1 << (max_depth &- depth &+ min_depth)
  check = 0_i64
  i = 0
  while i < iterations
    t = make_tree(depth)
    check &+= check_tree(t)
    i &+= 1
  end
  total_check &+= check
  depth &+= 2
end

long_check = check_tree(long_lived)
puts "RESULT=#{stretch_check}:#{total_check}:#{long_check}"
