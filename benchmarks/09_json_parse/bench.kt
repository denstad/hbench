private class Parser(val buf: ByteArray, val len: Int) {
    var pos = 0
    var objCount = 0L
    var strBytes = 0L
    var intSum = 0L
    var decSum = 0L
    var trueCount = 0L

    private fun skipWs() {
        val b = buf
        val n = len
        var p = pos
        while (p < n) {
            val c = b[p].toInt()
            if (c == ' '.code || c == '\n'.code || c == '\r'.code || c == '\t'.code) {
                p++
            } else {
                break
            }
        }
        pos = p
    }

    private fun parseString() {
        val b = buf
        val n = len
        var p = pos + 1
        var sb = strBytes
        while (p < n) {
            val c = b[p++].toInt()
            if (c == '"'.code) {
                pos = p
                strBytes = sb
                return
            }
            if (c == '\\'.code && p < n) {
                p++
                sb++
            } else {
                sb++
            }
        }
        pos = p
        strBytes = sb
    }

    private fun parseObject() {
        objCount++
        pos++
        skipWs()
        if (pos < len && buf[pos].toInt() == '}'.code) {
            pos++
            return
        }
        while (pos < len) {
            skipWs()
            parseString()
            skipWs()
            if (pos < len && buf[pos].toInt() == ':'.code) pos++
            parseValue()
            skipWs()
            if (pos < len && buf[pos].toInt() == ','.code) {
                pos++
            } else if (pos < len && buf[pos].toInt() == '}'.code) {
                pos++
                return
            } else {
                return
            }
        }
    }

    private fun parseArray() {
        pos++
        skipWs()
        if (pos < len && buf[pos].toInt() == ']'.code) {
            pos++
            return
        }
        while (pos < len) {
            parseValue()
            skipWs()
            if (pos < len && buf[pos].toInt() == ','.code) {
                pos++
            } else if (pos < len && buf[pos].toInt() == ']'.code) {
                pos++
                return
            } else {
                return
            }
        }
    }

    private fun parseNumber() {
        val b = buf
        val n = len
        var p = pos
        var sign = 1L
        if (p < n && b[p].toInt() == '-'.code) {
            sign = -1L
            p++
        }
        var iv = 0L
        while (p < n) {
            val c = b[p].toInt()
            if (c >= '0'.code && c <= '9'.code) {
                iv = iv * 10L + (c - '0'.code).toLong()
                p++
            } else {
                break
            }
        }
        if (p < n && b[p].toInt() == '.'.code) {
            p++
            var frac = 0L
            var digits = 0
            while (p < n) {
                val c = b[p].toInt()
                if (c >= '0'.code && c <= '9'.code) {
                    if (digits < 2) {
                        frac = frac * 10L + (c - '0'.code).toLong()
                        digits++
                    }
                    p++
                } else {
                    break
                }
            }
            while (digits < 2) {
                frac *= 10L
                digits++
            }
            decSum += sign * (iv * 100L + frac)
        } else {
            intSum += sign * iv
        }
        pos = p
    }

    fun parseValue() {
        skipWs()
        if (pos >= len) return
        val c = buf[pos].toInt()
        when (c) {
            '{'.code -> parseObject()
            '['.code -> parseArray()
            '"'.code -> parseString()
            't'.code -> {
                trueCount++
                pos += 4
            }
            'f'.code -> pos += 5
            'n'.code -> pos += 4
            else -> parseNumber()
        }
    }
}

private fun appendBytes(dst: ByteArray, pos0: Int, src: ByteArray): Int {
    System.arraycopy(src, 0, dst, pos0, src.size)
    return pos0 + src.size
}

private fun appendI64(dst: ByteArray, pos0: Int, v0: Long, tmp: ByteArray): Int {
    var pos = pos0
    var v = v0
    if (v < 0L) {
        dst[pos++] = '-'.code.toByte()
        v = -v
    }
    var n = 0
    if (v == 0L) {
        tmp[n++] = '0'.code.toByte()
    } else {
        while (v > 0L) {
            tmp[n++] = ('0'.code + (v % 10L).toInt()).toByte()
            v /= 10L
        }
    }
    while (n > 0) {
        dst[pos++] = tmp[--n]
    }
    return pos
}

fun main() {
    val count = 100_000L
    val cap = count.toInt() * 128 + 64
    val buf = ByteArray(cap)
    val tmp = ByteArray(32)

    val sId = "{\"id\":".encodeToByteArray()
    val sTrue = ",\"active\":true,\"score\":".encodeToByteArray()
    val sFalse = ",\"active\":false,\"score\":".encodeToByteArray()
    val sAlpha = ",\"tags\":[\"alpha\",".encodeToByteArray()
    val sGamma = ",\"tags\":[\"gamma\",".encodeToByteArray()
    val sBeta = "\"beta\"],\"meta\":{\"x\":".encodeToByteArray()
    val sDelta = "\"delta\"],\"meta\":{\"x\":".encodeToByteArray()
    val sY = ",\"y\":".encodeToByteArray()
    val sEnd = "}}".encodeToByteArray()

    var pos = 0
    buf[pos++] = '['.code.toByte()
    for (i in 0L until count) {
        if (i > 0L) buf[pos++] = ','.code.toByte()
        pos = appendBytes(buf, pos, sId)
        pos = appendI64(buf, pos, i, tmp)
        pos = appendBytes(buf, pos, if (i % 3L != 0L) sTrue else sFalse)
        pos = appendI64(buf, pos, (i * 17L) % 1000L, tmp)
        buf[pos++] = '.'.code.toByte()
        val frac = (i * 31L) % 100L
        if (frac < 10L) buf[pos++] = '0'.code.toByte()
        pos = appendI64(buf, pos, frac, tmp)
        pos = appendBytes(buf, pos, if ((i and 1L) == 0L) sAlpha else sGamma)
        pos = appendBytes(buf, pos, if ((i and 2L) == 0L) sBeta else sDelta)
        pos = appendI64(buf, pos, (i * 13L) % 500L, tmp)
        pos = appendBytes(buf, pos, sY)
        pos = appendI64(buf, pos, -((i * 7L) % 500L), tmp)
        pos = appendBytes(buf, pos, sEnd)
    }
    buf[pos++] = ']'.code.toByte()

    val p = Parser(buf, pos)
    p.parseValue()

    println("RESULT=${p.objCount}:${p.strBytes}:${p.intSum}:${p.decSum}:${p.trueCount}")
}
