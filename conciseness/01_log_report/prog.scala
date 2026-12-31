import scala.collection.mutable
import scala.io.Source

object Prog {
  final class Acc {
    var errors: Long = 0L
    var bytes: Long = 0L
    val lats = mutable.ArrayBuffer.empty[Long]
  }

  final case class Row(
    service: String,
    count: Long,
    errors: Long,
    bytes: Long,
    minMs: Long,
    avgMs: Long,
    p95Ms: Long,
    maxMs: Long
  )

  private def parseU64(s: String): Long = {
    if (s.isEmpty) return -1L
    var v = 0L
    var i = 0
    while (i < s.length) {
      val c = s.charAt(i)
      if (c < '0' || c > '9') return -1L
      v = v * 10L + (c - '0')
      i += 1
    }
    v
  }

  private def escapeJson(s: String): String = {
    val sb = new StringBuilder(s.length + 2)
    sb.append('"')
    var i = 0
    while (i < s.length) {
      val c = s.charAt(i)
      c match {
        case '"'  => sb.append("\\\"")
        case '\\' => sb.append("\\\\")
        case '\b' => sb.append("\\b")
        case '\f' => sb.append("\\f")
        case '\n' => sb.append("\\n")
        case '\r' => sb.append("\\r")
        case '\t' => sb.append("\\t")
        case x if x < 0x20 => sb.append(f"\\u${x.toInt}%04x")
        case x => sb.append(x)
      }
      i += 1
    }
    sb.append('"')
    sb.toString
  }

  def main(args: Array[String]): Unit = {
    var headerSeen = false
    var matched = 0L
    var filtered = 0L
    var malformed = 0L
    val groups = mutable.HashMap.empty[String, Acc]

    for (raw <- Source.stdin.getLines()) {
      val line = raw.trim
      if (line.nonEmpty && line.charAt(0) != '#') {
        if (!headerSeen && line == "ts,env,service,path,status,latency_ms,bytes") {
          headerSeen = true
        } else {
          val parts = line.split(",", -1)
          if (parts.length != 7) {
            malformed += 1L
          } else {
            val ts = parseU64(parts(0))
            val status = parseU64(parts(4))
            val lat = parseU64(parts(5))
            val nbytes = parseU64(parts(6))
            if (ts < 0 || parts(1).isEmpty || parts(2).isEmpty || parts(3).isEmpty ||
                status < 100 || status > 599 || lat < 0 || nbytes < 0) {
              malformed += 1L
            } else if (parts(1) != "prod" || parts(3) == "/health") {
              filtered += 1L
            } else {
              matched += 1L
              val g = groups.getOrElseUpdate(parts(2), new Acc)
              if (status >= 500) g.errors += 1L
              g.bytes += nbytes
              g.lats += lat
            }
          }
        }
      }
    }

    val rows = groups.map { case (name, g) =>
      val lats = g.lats.sorted
      val cnt = lats.length.toLong
      val sum = lats.sum
      val idx = math.max(0L, math.min(cnt - 1L, (95L * cnt + 99L) / 100L - 1L)).toInt
      Row(name, cnt, g.errors, g.bytes, lats.head, sum / cnt, lats(idx), lats.last)
    }.toArray.sortWith { (a, b) =>
      if (a.errors != b.errors) a.errors > b.errors
      else if (a.p95Ms != b.p95Ms) a.p95Ms > b.p95Ms
      else a.service < b.service
    }

    val sb = new StringBuilder(512)
    sb.append(s"""RESULT={"matched":$matched,"filtered":$filtered,"malformed":$malformed,"services":[""")
    var i = 0
    while (i < rows.length) {
      val r = rows(i)
      if (i > 0) sb.append(',')
      sb.append(s"""{"service":${escapeJson(r.service)},"count":${r.count},"errors":${r.errors},""")
      sb.append(s""""bytes":${r.bytes},"min_ms":${r.minMs},"avg_ms":${r.avgMs},""")
      sb.append(s""""p95_ms":${r.p95Ms},"max_ms":${r.maxMs}}""")
      i += 1
    }
    sb.append("]}")
    println(sb.toString)
  }
}
