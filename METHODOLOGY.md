# Benchmark methodology

hbench compares these implementations on fixed synthetic workloads. Official
published runs (recorded in [`BENCHMARKS.md`](BENCHMARKS.md),
`results/3pass_20lang.json`, and [langbench.org](https://langbench.org)) are
tested on an **AMD Ryzen 9 7950X on Linux (`x86_64`)**. **Synthetic
microbenchmarks are not indicative of real-world application performance.**
Results apply only to the selected compiler versions, flags, machine, and
measurement mode, and do not establish a universal ranking of languages.

## Correctness

`benchmarks/expected.json` stores the reference `RESULT=` line for each workload.
Both runtime runners check selected implementations against that reference,
including single-language runs. Cold-process invocations must print exactly one
nonempty result line. Warmup and timed invocations are checked, and a failed
implementation receives no aggregate timing. Steady sessions check every result.

The references are regression fixtures derived from the existing suite outputs
and checked against full-size C, H, and C# runs. Matching a checksum does not prove
that every internal operation is correct. Changes to workloads require reviewing
the implementation and reference together, rather than accepting a new checksum
automatically. The compile-time runner exits unsuccessfully on output mismatch.

## Measurement modes

The default measures complete process wall time, including allocation, input
generation, output, runtime startup, JIT compilation, and process teardown.
Separate warmup processes warm operating-system caches; they do not warm the JIT
in a later process. Use these results for complete program latency.

`--steady` measures repeated entry-point calls inside one process for C, H, HV,
and Alien. Other languages currently have no steady mode. Allocations, setup,
cleanup, and result printing within an entry point remain inside its interval.
Each language runs in a separate session, so steady sessions are not interleaved.
Do not combine steady and process-lifetime measurements into one ranking.

Cold runs interleave languages by default. The first language rotates every
round, and direction reverses after a complete cycle. Every language occupies
every position equally over multiples of the selected language count. `--grouped`
retains consecutive sampling; `--interleave` explicitly selects the default.

The parity invocation counts as the first requested warmup. It still occurs
with `--warmup 0`. JSON records verification and additional warmup counts
separately, along with the measurement boundary and scheduling policy. Python
reports also record the timed execution order. Raw samples are preserved.

## C-Controlled Ranking & 3-Pass Protocol (`langbench.org`)

Official rankings published on [langbench.org](https://langbench.org) are
tested on an **AMD Ryzen 9 7950X on Linux (`x86_64`)** across all 20 ranked
languages and all 20 workloads using 3 full independent interleaved passes:

- **Cold interleaved runs:** 3 passes × (`1` warmup + `3` timed runs) = `9` timed
  samples per `(language, workload)` cell (`3,600` total timed cold samples).
- **Steady-state runs (`--steady`, separate table):** 3 passes × (`2` warmups +
  `5` timed iterations) = `15` timed samples per cell for C, H, HV, and Alien
  (`1,200` total steady samples). Steady-state timings are never mixed into
  cold-process rankings.
- **Control baseline:** `C (gcc -O3 -std=c11 -pthread -lm)` is anchored at
  `1.000x` (`Score 100.0`) on every workload. For each language `L` and
  workload `w`, `ratio(L, w) = median_9(L, w) / median_9(C, w)`.
- **Equal 1/20 geometric mean:** The primary ranking computes the geometric mean
  of `ratio(L, w)` across all 20 workloads (`Score = 100.0 / Ratio`), so every
  workload carries an exact 5% weight regardless of absolute duration. Because
  the geometric mean of ratios is scale-invariant, switching the control
  baseline on `langbench.org` multiplies all ratios by a constant and preserves
  relative order.
- **Transparent alternate views:** `langbench.org` also computes `Compute 18`
  (excluding `08_binary_trees` and `20_mt_binary_trees`), `Balanced 50/50 ST/MT`
  (`sqrt(GM_ST15 * GM_MT5)`), `ST (15)`, and `MT (5)` directly in freestanding
  H WebAssembly (`langbench_core.wasm`), along with each language's 3-pass
  `[min–max]` spread relative to the active control.
- **Strict equal coverage:** Only languages passing `20/20` exact `RESULT=`
  checksum parity are ranked.

## Comparable coverage and interpretation

Chart aggregates use only workloads with valid timings for every active
language (languages with at least one valid timing). Declared languages with
zero valid timings are listed as N/A without invalidating the shared set for
active languages. Heatmaps retain the available individual measurements. With
no shared workloads across active languages, aggregates display N/A without
numeric ranks. Native ratios against the first selected language likewise use
complete rows for every language's geometric mean. Coverage counts accompany
charts and the native JSON lists aggregate workloads.

A geometric mean weights each included workload equally, regardless of duration.
Report the workload set and separate single-threaded, parallel, and allocation
results when discussing performance. Ratios and sorted bars are point estimates;
small differences require repeated independent runs and uncertainty analysis.
Neither a five-sample median nor its p95 establishes a significant winner.

## Workload and platform differences

OCaml tree workloads allocate a distinct node at every depth, including leaves,
with default GC behavior. Dynamic languages (Ruby, PHP) may use idiomatic
standard-library primitives where appropriate rather than penalizing interpreter
overhead unnecessarily, while matching identical inputs, algorithms, and checksums.

The tree workloads compare several allocation systems: general heap allocation
(including H's `-O3 --no-gc` builds, which use `Heap.alloc`/`Heap.free`),
ownership, managed objects (including HV, which runs H's GC inside its
dual-plane sandbox on `08` and `20`), and Metal's static arena. They cannot
isolate compiler arithmetic performance or compare identical memory-management
policies.

Parallel workloads request 16 workers. Fire's `parFor` worker pool caps at
`MAX_THREADS = 8` (vs 16 threads in other ports). Koru compiles generated Zig
via `koruc -OReleaseFast` (staged in `build/koru_<bench>/`) and uses manual
allocation on `08` and `20`. OCaml uses native OCaml 5 domains
(`Domain.spawn`). Ruby runs with `--yjit --yjit-call-threshold=1` when YJIT is
available in the installed Ruby binary, and uses processes where fork is
available and thread fallbacks elsewhere; these have different sharing and
startup costs from native threads. PHP measurements require ext-parallel for the
parallel suite. Standalone PHP programs retain their serial fallback, but the
runners reject that configuration for MT measurements. The suite does not prove
that fallback threads execute CPU work concurrently on every runtime.

Release flags are toolchain defaults, not a normalized instruction-set or safety
configuration. For example, default SIMD capabilities and bounds checks can
differ. Publish exact versions and flags, CPU, OS, warmup count, run count, and
raw samples. Use matching hardware and runtime settings, avoid competing jobs,
and repeat complete runs before interpreting small differences. Do not use
correctness-check runs made during other builds as performance measurements.

`--compile-time` in the native runner is one build observation; use
`scripts/bench_compile.py` for repeated compilation samples. Binary sizes exclude
shared runtimes and are not installed deployment sizes. `--no-rebuild` reuses
existing artifacts; the reported current compiler version does not certify
which compiler produced a reused binary.
