let OP_CHAR: UInt8 = 0
let OP_RANGE: UInt8 = 1
let OP_ANY: UInt8 = 2
let OP_SPLIT: UInt8 = 3
let OP_JMP: UInt8 = 4
let OP_MATCH: UInt8 = 5

struct Inst {
    var op: UInt8
    var c1: UInt8
    var c2: UInt8
    var pad: UInt8
    var x: UInt16
    var y: UInt16
}

@inline(__always)
func addState(
    _ prog: UnsafePointer<Inst>,
    _ list: UnsafeMutablePointer<UInt16>,
    _ len: inout Int,
    _ visited: UnsafeMutablePointer<UInt32>,
    _ stack: UnsafeMutablePointer<UInt16>,
    _ gen: UInt32,
    _ pc: UInt16
) {
    var sp = 1
    stack[0] = pc
    while sp > 0 {
        sp &-= 1
        let s = Int(stack[sp])
        if visited[s] == gen {
            continue
        }
        visited[s] = gen
        let inst = prog[s]
        if inst.op == OP_SPLIT {
            stack[sp] = inst.y
            stack[sp &+ 1] = inst.x
            sp &+= 2
        } else if inst.op == OP_JMP {
            stack[sp] = inst.x
            sp &+= 1
        } else {
            list[len] = UInt16(truncatingIfNeeded: s)
            len &+= 1
        }
    }
}

@inline(__always)
func nfaMatch(
    _ prog: UnsafePointer<Inst>,
    _ line: UnsafePointer<UInt8>,
    _ lineLen: Int,
    _ visited: UnsafeMutablePointer<UInt32>,
    _ cur: UnsafeMutablePointer<UInt16>,
    _ nxt: UnsafeMutablePointer<UInt16>,
    _ stack: UnsafeMutablePointer<UInt16>,
    _ genIO: inout UInt32
) -> Bool {
    var curLen = 0
    genIO &+= 1
    var gen = genIO
    addState(prog, cur, &curLen, visited, stack, gen, 0)

    var i = 0
    while i < lineLen {
        let ch = line[i]
        var nxtLen = 0
        genIO &+= 1
        gen = genIO
        var k = 0
        while k < curLen {
            let s = Int(cur[k])
            let inst = prog[s]
            if inst.op == OP_MATCH {
                return true
            } else if inst.op == OP_CHAR {
                if ch == inst.c1 {
                    addState(prog, nxt, &nxtLen, visited, stack, gen, UInt16(truncatingIfNeeded: s &+ 1))
                }
            } else if inst.op == OP_RANGE {
                if ch >= inst.c1 && ch <= inst.c2 {
                    addState(prog, nxt, &nxtLen, visited, stack, gen, UInt16(truncatingIfNeeded: s &+ 1))
                }
            } else if inst.op == OP_ANY {
                addState(prog, nxt, &nxtLen, visited, stack, gen, UInt16(truncatingIfNeeded: s &+ 1))
            }
            k &+= 1
        }
        curLen = nxtLen
        k = 0
        while k < curLen {
            cur[k] = nxt[k]
            k &+= 1
        }
        if curLen == 0 {
            return false
        }
        i &+= 1
    }

    var k = 0
    while k < curLen {
        if prog[Int(cur[k])].op == OP_MATCH {
            return true
        }
        k &+= 1
    }
    return false
}

@inline(__always)
func splitmix64(_ st: inout UInt64) -> UInt64 {
    st &+= 0x9E3779B97F4A7C15
    var z = st
    z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
    z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
    return z ^ (z >> 31)
}

func runMain() {
    let numStates = 29
    let numLines: UInt32 = 400_000
    let lineLen = 64

    let progArr: [Inst] = [
        Inst(op: OP_SPLIT, c1: 0, c2: 0, pad: 0, x: 3, y: 1),
        Inst(op: OP_ANY,   c1: 0, c2: 0, pad: 0, x: 0, y: 0),
        Inst(op: OP_JMP,   c1: 0, c2: 0, pad: 0, x: 0, y: 0),
        Inst(op: OP_SPLIT, c1: 0, c2: 0, pad: 0, x: 4, y: 8),
        Inst(op: OP_CHAR,  c1: 101, c2: 0, pad: 0, x: 0, y: 0),
        Inst(op: OP_CHAR,  c1: 114, c2: 0, pad: 0, x: 0, y: 0),
        Inst(op: OP_CHAR,  c1: 114, c2: 0, pad: 0, x: 0, y: 0),
        Inst(op: OP_JMP,   c1: 0, c2: 0, pad: 0, x: 12, y: 0),
        Inst(op: OP_CHAR,  c1: 119, c2: 0, pad: 0, x: 0, y: 0),
        Inst(op: OP_CHAR,  c1: 97,  c2: 0, pad: 0, x: 0, y: 0),
        Inst(op: OP_CHAR,  c1: 114, c2: 0, pad: 0, x: 0, y: 0),
        Inst(op: OP_CHAR,  c1: 110, c2: 0, pad: 0, x: 0, y: 0),
        Inst(op: OP_RANGE, c1: 48, c2: 57, pad: 0, x: 0, y: 0),
        Inst(op: OP_SPLIT, c1: 0, c2: 0, pad: 0, x: 12, y: 14),
        Inst(op: OP_CHAR,  c1: 58, c2: 0, pad: 0, x: 0, y: 0),
        Inst(op: OP_RANGE, c1: 97, c2: 122, pad: 0, x: 0, y: 0),
        Inst(op: OP_SPLIT, c1: 0, c2: 0, pad: 0, x: 15, y: 17),
        Inst(op: OP_SPLIT, c1: 0, c2: 0, pad: 0, x: 18, y: 21),
        Inst(op: OP_CHAR,  c1: 100, c2: 0, pad: 0, x: 0, y: 0),
        Inst(op: OP_CHAR,  c1: 120, c2: 0, pad: 0, x: 0, y: 0),
        Inst(op: OP_JMP,   c1: 0, c2: 0, pad: 0, x: 23, y: 0),
        Inst(op: OP_CHAR,  c1: 118, c2: 0, pad: 0, x: 0, y: 0),
        Inst(op: OP_CHAR,  c1: 107, c2: 0, pad: 0, x: 0, y: 0),
        Inst(op: OP_SPLIT, c1: 0, c2: 0, pad: 0, x: 24, y: 26),
        Inst(op: OP_RANGE, c1: 48, c2: 57, pad: 0, x: 0, y: 0),
        Inst(op: OP_JMP,   c1: 0, c2: 0, pad: 0, x: 27, y: 0),
        Inst(op: OP_RANGE, c1: 97, c2: 102, pad: 0, x: 0, y: 0),
        Inst(op: OP_SPLIT, c1: 0, c2: 0, pad: 0, x: 23, y: 28),
        Inst(op: OP_MATCH, c1: 0, c2: 0, pad: 0, x: 0, y: 0)
    ]

    let hexArr: [UInt8] = Array("0123456789abcdef".utf8)
    let line = UnsafeMutablePointer<UInt8>.allocate(capacity: lineLen)
    let visited = UnsafeMutablePointer<UInt32>.allocate(capacity: numStates)
    let cur = UnsafeMutablePointer<UInt16>.allocate(capacity: numStates)
    let nxt = UnsafeMutablePointer<UInt16>.allocate(capacity: numStates)
    let stack = UnsafeMutablePointer<UInt16>.allocate(capacity: 64)
    visited.initialize(repeating: 0, count: numStates)
    defer {
        line.deallocate()
        visited.deallocate()
        cur.deallocate()
        nxt.deallocate()
        stack.deallocate()
    }

    var gen: UInt32 = 0
    var rng: UInt64 = 0xCAFEBABE12345678
    var matches: UInt64 = 0
    var checksum: UInt64 = 14695981039346656037

    progArr.withUnsafeBufferPointer { pb in
        hexArr.withUnsafeBufferPointer { hb in
            let prog = pb.baseAddress!
            let hex = hb.baseAddress!
            var idx: UInt32 = 0
            while idx < numLines {
                let r0 = splitmix64(&rng)
                let r1 = splitmix64(&rng)
                var i = 0
                while i < lineLen {
                    line[i] = UInt8(97 &+ Int((r0 &+ UInt64(i &* 7) &+ UInt64(idx)) % 26))
                    i &+= 1
                }

                var pos = Int(r0 & 31)
                let kind = UInt32((r0 >> 8) & 7)
                if kind < 5 {
                    if (kind & 1) == 0 {
                        line[pos] = 101; line[pos &+ 1] = 114; line[pos &+ 2] = 114
                        pos &+= 3
                    } else {
                        line[pos] = 119; line[pos &+ 1] = 97; line[pos &+ 2] = 114; line[pos &+ 3] = 110
                        pos &+= 4
                    }
                    line[pos] = UInt8(48 &+ Int(r1 % 10))
                    line[pos &+ 1] = UInt8(48 &+ Int((r1 >> 4) % 10))
                    line[pos &+ 2] = (kind == 4) ? 95 : 58
                    line[pos &+ 3] = 115; line[pos &+ 4] = 104; line[pos &+ 5] = 100
                    pos &+= 6
                    if (r1 & 3) == 0 {
                        line[pos] = 100; line[pos &+ 1] = 120
                    } else if (r1 & 3) == 1 {
                        line[pos] = 118; line[pos &+ 1] = 107
                    } else {
                        line[pos] = 103; line[pos &+ 1] = 108
                    }
                    pos &+= 2
                    line[pos] = hex[Int((r1 >> 8) & 15)]
                    line[pos &+ 1] = hex[Int((r1 >> 12) & 15)]
                }

                if nfaMatch(prog, line, lineLen, visited, cur, nxt, stack, &gen) {
                    matches &+= 1
                    checksum = (checksum ^ UInt64(idx)) &* 1099511628211
                }
                idx &+= 1
            }
        }
    }

    print("RESULT=\(matches):\(checksum)")
}

runMain()
