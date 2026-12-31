private class Acc {
    var errors = 0L
    var bytes = 0L
    val lats = mutableListOf<Long>()
}

private data class Row(
    val service: String,
    val count: Long,
    val errors: Long,
    val bytes: Long,
    val minMs: Long,
    val avgMs: Long,
    val p95Ms: Long,
    val maxMs: Long
)

private fun parseU64(s: String): Long? =
    if (s.isNotEmpty() && s.all { it in '0'..'9' }) s.toLongOrNull() else null

private fun escapeJson(s: String): String = buildString(s.length + 2) {
    append('"')
    for (c in s) {
        when (c) {
            '"' -> append("\\\"")
            '\\' -> append("\\\\")
            '\b' -> append("\\b")
            '\u000C' -> append("\\f")
            '\n' -> append("\\n")
            '\r' -> append("\\r")
            '\t' -> append("\\t")
            else -> if (c.code < 0x20) append("\\u%04x".format(c.code)) else append(c)
        }
    }
    append('"')
}

fun main() {
    var headerSeen = false
    var matched = 0L
    var filtered = 0L
    var malformed = 0L
    val groups = mutableMapOf<String, Acc>()

    for (raw in generateSequence(::readlnOrNull)) {
        val line = raw.trim()
        if (line.isEmpty() || line[0] == '#') continue
        if (!headerSeen && line == "ts,env,service,path,status,latency_ms,bytes") {
            headerSeen = true
            continue
        }
        val f = line.split(',')
        if (f.size != 7) {
            malformed++
            continue
        }
        val ts = parseU64(f[0])
        val status = parseU64(f[4])
        val lat = parseU64(f[5])
        val nbytes = parseU64(f[6])
        if (ts == null || f[1].isEmpty() || f[2].isEmpty() || f[3].isEmpty() ||
            status == null || status !in 100L..599L || lat == null || nbytes == null
        ) {
            malformed++
            continue
        }
        if (f[1] != "prod" || f[3] == "/health") {
            filtered++
            continue
        }
        matched++
        val acc = groups.getOrPut(f[2]) { Acc() }
        if (status >= 500L) acc.errors++
        acc.bytes += nbytes
        acc.lats.add(lat)
    }

    val rows = groups.map { (name, acc) ->
        acc.lats.sort()
        val cnt = acc.lats.size.toLong()
        val idx = ((95L * cnt + 99L) / 100L - 1L).coerceIn(0L, cnt - 1L).toInt()
        Row(
            name, cnt, acc.errors, acc.bytes,
            acc.lats.first(), acc.lats.sum() / cnt, acc.lats[idx], acc.lats.last()
        )
    }.sortedWith(
        compareByDescending<Row> { it.errors }
            .thenByDescending { it.p95Ms }
            .thenBy { it.service }
    )

    val servicesJson = rows.joinToString(",") { r ->
        """{"service":${escapeJson(r.service)},"count":${r.count},"errors":${r.errors},""" +
            """"bytes":${r.bytes},"min_ms":${r.minMs},"avg_ms":${r.avgMs},""" +
            """"p95_ms":${r.p95Ms},"max_ms":${r.maxMs}}"""
    }
    println("""RESULT={"matched":$matched,"filtered":$filtered,"malformed":$malformed,"services":[$servicesJson]}""")
}
