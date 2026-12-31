# Equal Program 01: Service Log Analyzer & JSON Report (`01_log_report`)

Every language implements the exact same practical CLI program: reading an HTTP service access log in CSV format from `stdin`, validating and filtering rows, grouping per-service statistics (including sorted P95 latency), sorting the service table, and printing a deterministic compact JSON summary prefixed with `RESULT=`.

## Input Format (`stdin`)

- Plain ASCII lines separated by `\n` (optional `\r` before `\n` should be tolerated).
- Blank lines (or whitespace-only lines) and lines starting with `#` (after trimming leading spaces/tabs) are ignored and **not** counted as malformed. Lines have no fixed length limit.
- The first non-blank, non-comment line matching `ts,env,service,path,status,latency_ms,bytes` is skipped as the CSV header.
- Every other non-blank, non-comment line is parsed as 7 comma-separated fields:
  1. `ts`: non-negative base-10 integer (`0..9` digits only, non-empty)
  2. `env`: non-empty string (`prod`, `staging`, `dev`, etc.)
  3. `service`: non-empty ASCII service name (no fixed length limit)
  4. `path`: non-empty request path
  5. `status`: base-10 integer in `[100, 599]`
  6. `latency_ms`: non-negative base-10 integer
  7. `bytes`: non-negative base-10 integer
- Any data row that does not have exactly 7 fields or fails any rule above increments `malformed` and is skipped.

## Filtering & Aggregation

- Valid rows with `env != "prod"` OR `path == "/health"` increment `filtered` and are excluded from service aggregates.
- Remaining valid rows increment `matched` and are grouped by `service`:
  - `count`: matched request count
  - `errors`: matched requests with `status >= 500`
  - `bytes`: sum of `bytes`
  - `min_ms`: minimum `latency_ms`
  - `avg_ms`: integer mean `sum(latency_ms) / count` (truncating integer division)
  - `p95_ms`: nearest-rank 95th percentile from sorted ascending latencies `L[0..count-1]` at index `clamp((95 * count + 99) / 100 - 1, 0, count - 1)`
  - `max_ms`: maximum `latency_ms`

## Sorting & Output (`stdout`)

Sort service summaries by:
1. `errors` descending
2. `p95_ms` descending
3. `service` ascending (ASCII lexicographic order)

Print a single deterministic line:

```text
RESULT={"matched":<N>,"filtered":<N>,"malformed":<N>,"services":[{"service":"<name>","count":<N>,"errors":<N>,"bytes":<N>,"min_ms":<N>,"avg_ms":<N>,"p95_ms":<N>,"max_ms":<N>},...]}
```

Service names must be JSON-escaped in output (`"`, `\`, and control characters `< 0x20`). `edge_input.csv` and `edge_expected.txt` cover quotes, backslashes, 64-character service names, and comment lines over 4,096 bytes, and are verified by default in `scripts/conciseness.py`.

## Fairness & Anti-Golf Formatting Rules

- Write clean, idiomatic code as a developer would actually maintain it in each language (standard formatter style such as `clang-format`, `rustfmt`, `gofmt`, `zig fmt`, `hlfmt`, etc.).
- Do **not** pack multiple statements onto one line with semicolons or strip normal newlines/braces to shrink SLOC.
- Keep lines reasonably readable (anti-golf check flags lines exceeding 140 characters or unusually dense statement packing).
- External third-party packages are not allowed; use only the language and its standard library.
- Primary conciseness metric is **SLOC** (non-blank, non-comment lines), reported alongside **non-whitespace bytes** (comment-stripped), **lexical token count**, and **raw lines**.
