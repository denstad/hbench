# hbench Synthetic Benchmarks (28 Languages)

> **Disclaimer:** These are **synthetic microbenchmarks**, not real-world applications. Numbers come from one Linux `x86_64` machine (`AMD Ryzen 9 7950X`) and one toolchain snapshot; results will differ across CPUs, OSes, compiler versions, flags, and real application workloads.

For harness rules and scoring details, see [`METHODOLOGY.md`](METHODOLOGY.md). Interactive tables, per-workload matrices, and control-baseline switching live at [langbench.org](https://langbench.org). Language-specific benchmark logs are maintained in:

- **H** (`hlc 0.5.5`): [`hlangdev/h-lang`](https://github.com/hlangdev/h-lang) — [`BENCHMARKS.md`](https://github.com/hlangdev/h-lang/blob/main/BENCHMARKS.md)
- **HV** (`hvc 0.1.2`): [`hlangdev/hv-lang`](https://github.com/hlangdev/hv-lang) — [`BENCHMARKS.md`](https://github.com/hlangdev/hv-lang/blob/main/BENCHMARKS.md)

---

## Full 28-Language 3-Pass Interleaved Suite (Build `12-31-26`)

### Methodology & Caveats

- **Suite:** 20 synthetic workloads across **28 languages** (`01_sieve`–`15_regex_nfa` single-threaded; `16_mt_mandelbrot`–`20_mt_binary_trees` parallel).
- **Parity check:** Every binary or script prints a deterministic `RESULT=...` checksum verified against `benchmarks/expected.json` (`20/20 exact RESULT= parity across all 28 languages`).
- **Speed sampling:** `3` independent interleaved cold passes × (`1` warmup + `3` timed runs) = `9` timed cold samples per `(language, workload)` cell (`5,040` total cold samples), measuring full process wall-clock lifetime including startup and JIT compilation where applicable. Control baseline is `C (gcc -O3)` anchored at `1.000x` (`Score 100.0`).
- **Memory sampling:** `python3 scripts/memory_bench.py --runs 3` across all 28 languages × 20 workloads (`1,680` Peak RSS observations) using a minimal native `vfork()` + `execvp()` + `wait4()` probe (`ru_maxrss` in KiB). Lower Peak RSS is better.
- **Conciseness suite:** `python3 scripts/conciseness.py` on `conciseness/01_log_report` (equal CSV access-log analyzer & JSON report across all 28 languages, idiomatic formatting, 0 anti-golf warnings, exact byte-for-byte `expected.txt` parity). H uses standard `hlc -O2` for conciseness and `hlc -O3 --no-gc` for speed and memory.
- **Platform & Hardware:** `Linux x86_64`, `AMD Ryzen 9 7950X 16-Core Processor`.
- **Limits and implementation differences:**
  - Cold runs measure full process lifetime, including startup, runtime init, and JIT warmup.
  - C (gcc -O3 -std=c23 -pthread -lm) is fixed as the 1.000x (Score 100.0) control in every pass and every workload.
  - Only languages with 20/20 verified RESULT= output parity receive a rank.
  - 08_binary_trees and 20_mt_binary_trees use different memory strategies across languages: manual/RAII (C, C++, Zig, H --no-gc, Koru, Dewdrop, Mach), Box ownership (Rust, Blood, Sweat), ARC/ORC (Swift, Nim), flat index arenas (Fire), and GC/managed runtimes (HV, D, V, Go, Haskell, Dart, OCaml, Kotlin, C#, F#, Scala, TypeScript, PHP, Elixir, Ruby). Use the Compute 18 view to exclude them.
  - Default release flags differ in ISA and safety defaults: Sweat 1.3.0 emits 512-bit AVX-512 (%zmm) by default on the Ryzen 9 7950X host (C, C++, H, and Rust target baseline x86_64 SSE2); Rust, Go, C#, F#, Kotlin, Swift, Blood, and Sweat keep bounds checks on while C, C++, H (--no-gc), and D (-boundscheck=off) use unchecked compute indexing.
  - HV runs inside its Dual-Plane Broker/Target seccomp-bpf + Landlock sandbox on every timed run.
  - Reported binary sizes for C# (.dll), F# (.dll), Kotlin (.jar), Scala (.jar), Elixir (.beam), TypeScript (.ts), PHP (.php), and Ruby (.rb) exclude the shared runtime/VM.
  - Small gaps (~1-2%) fall within run-to-run noise; inspect the 3-pass [min-max] spread before treating close ranks as distinct.

### Toolchain Versions

| Language | Compiler & Flags | Version |
| :--- | :--- | :--- |
| **Sweat** | `sweat build --release` | `sweat 1.3.0 (self-hosted, Tase Technologies)` |
| **Koru** | `koruc -OReleaseFast` | `koruc 0.1.7` |
| **Zig** | `zig build-exe -O ReleaseFast` | `0.17.1` |
| **HV** | `hvc build` | `hvc 0.1.2` |
| **H** | `hlc -O3 --no-gc` | `hlc 0.5.5` |
| **C** | `gcc -O3 -std=c23 -pthread -lm` | `gcc (GCC) 16.2.0` |
| **C++** | `g++ -O3 -std=c++26 -pthread -lm` | `g++ (GCC) 16.2.0` |
| **Rust** | `rustc -C opt-level=3` | `rustc 1.101.0 (4fe83d837 2026-12-22)` |
| **Blood** | `blood build --release --opt 3` | `blood 0.0.28 (#de7e0ab5, store vintage #b6a0044a)` |
| **Mach** | `mach build -O --no-debug` | `8.27.2` |
| **Swift** | `swiftc -O` | `Swift version 6.4.4 (swift-6.4.4-RELEASE)` |
| **Nim** | `nim c -d:release --threads:on` | `Nim Compiler Version 2.4.4 [Linux: amd64]` |
| **D** | `ldc2 -O3 -release -boundscheck=off` | `LDC - the LLVM D compiler (1.43.0)` |
| **V** | `v -prod` | `V 0.5.3 c5e0272` |
| **Go** | `go build` | `go version go1.27.5 linux/amd64` |
| **Dewdrop** | `dew build --opt release` | `dewdrop 0.8.0 (self-hosted)` |
| **Haskell** | `ghc -O2 -threaded -rtsopts` | `The Glorious Glasgow Haskell Compilation System, version 9.14.2` |
| **Dart** | `dart compile exe` | `Dart SDK version: 3.14.5 (stable) (Tue Dec 22 00:00:35 2026 -0800) on "linux_x64"` |
| **OCaml** | `ocamlopt -O2 -nodynlink` | `5.5.2` |
| **Kotlin** | `kotlinc -include-runtime / java -jar` | `info: kotlinc-jvm 2.5.0 (JRE 25.0.5-1+2-LTS)` |
| **C#** | `csc.dll -optimize+ / dotnet` | `11.0.101` |
| **F#** | `fsc.dll --optimize+ / dotnet` | `11.0.101` |
| **Scala** | `scalac / java -cp` | `Scala compiler version 3.10.1 -- Copyright 2002-2026, LAMP/EPFL` |
| **Fire** | `fire build --fast` | `fire 0.0.3-15` |
| **TypeScript** | `node (native TS strip-types)` | `v26.15.1` |
| **PHP** | `php -d opcache.jit=tracing (ZTS + ext-parallel)` | `PHP 8.6.1 (cli) (built: Dec 30 2026 00:59:48) (ZTS)` |
| **Elixir** | `elixirc / elixir (OTP 29 JIT)` | `Elixir 1.20.5 (OTP 29)` |
| **Ruby** | `ruby --yjit --yjit-call-threshold=1` | `ruby 4.1.0 (2026-12-30) +YJIT +PRISM [x86_64-linux]` |

### Speed Rankings (3-Pass Geomean vs C `gcc -O3` = `1.000x`, Lower Is Faster)

| Rank | Language | All 20 vs C | Score (`C=100`) | 3-Pass Spread | ST (`01`–`15`) | MT (`16`–`20`) | Compute 18 | Balanced 50/50 | Fastest in Row | Median Compile | Median Size |
| ---: | :--- | ---: | ---: | :---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | Sweat | `0.827x` | `121.0` | `0.827x`–`0.837x` | `0.911x` | `0.617x` | `0.871x` | `0.750x` | 6 | `2.9 ms` | `20.5 KiB` |
| 2 | Koru | `0.897x` | `111.5` | `0.899x`–`0.915x` | `0.944x` | `0.770x` | `0.911x` | `0.852x` | 5 | `8354.5 ms` | `75.7 KiB` |
| 3 | Zig | `0.985x` | `101.5` | `0.985x`–`0.993x` | `1.026x` | `0.870x` | `1.028x` | `0.945x` | 4 | `8304.7 ms` | `3972.9 KiB` |
| 4 | **HV (`hvc`)** | `0.987x` | `101.3` | `0.989x`–`0.997x` | `0.970x` | `1.042x` | `0.999x` | `1.005x` | 0 | `158.0 ms` | `262.4 KiB` |
| 5 | **H (`hlc --no-gc`)** | `0.994x` | `100.6` | `0.991x`–`0.995x` | `1.000x` | `0.977x` | `0.984x` | `0.989x` | 0 | `94.4 ms` | `26.3 KiB` |
| 6 | C | `1.000x` | `100.0` | `1.000x`–`1.000x` | `1.000x` | `1.000x` | `1.000x` | `1.000x` | 1 | `71.5 ms` | `15.8 KiB` |
| 7 | C++ | `1.021x` | `97.9` | `1.024x`–`1.026x` | `1.027x` | `1.005x` | `1.012x` | `1.016x` | 0 | `342.1 ms` | `17.6 KiB` |
| 8 | Rust | `1.033x` | `96.8` | `1.030x`–`1.044x` | `1.033x` | `1.032x` | `1.024x` | `1.033x` | 0 | `84.0 ms` | `4503.2 KiB` |
| 9 | Blood | `1.038x` | `96.3` | `1.043x`–`1.050x` | `1.050x` | `1.002x` | `1.000x` | `1.026x` | 0 | `100.1 ms` | `117.3 KiB` |
| 10 | Mach | `1.081x` | `92.5` | `1.082x`–`1.105x` | `1.081x` | `1.083x` | `1.135x` | `1.082x` | 0 | `411.7 ms` | `83.8 KiB` |
| 11 | Swift | `1.106x` | `90.4` | `1.107x`–`1.117x` | `1.103x` | `1.116x` | `1.053x` | `1.109x` | 0 | `312.4 ms` | `23.8 KiB` |
| 12 | Nim | `1.229x` | `81.4` | `1.196x`–`1.236x` | `1.293x` | `1.055x` | `1.389x` | `1.168x` | 1 | `282.0 ms` | `74.4 KiB` |
| 13 | D | `1.293x` | `77.3` | `1.302x`–`1.303x` | `1.046x` | `2.446x` | `1.019x` | `1.599x` | 1 | `100.3 ms` | `627.9 KiB` |
| 14 | V | `1.322x` | `75.6` | `1.301x`–`1.342x` | `1.260x` | `1.528x` | `1.230x` | `1.388x` | 0 | `159.1 ms` | `792.8 KiB` |
| 15 | Go | `1.454x` | `68.8` | `1.452x`–`1.491x` | `1.416x` | `1.573x` | `1.423x` | `1.492x` | 0 | `125.2 ms` | `2310.6 KiB` |
| 16 | Dewdrop | `1.625x` | `61.5` | `1.613x`–`1.659x` | `1.814x` | `1.170x` | `1.780x` | `1.457x` | 1 | `13.7 ms` | `166.6 KiB` |
| 17 | Haskell | `1.694x` | `59.0` | `1.688x`–`1.706x` | `1.534x` | `2.279x` | `1.923x` | `1.870x` | 1 | `414.5 ms` | `1387.0 KiB` |
| 18 | Dart | `1.885x` | `53.1` | `1.888x`–`1.899x` | `1.646x` | `2.831x` | `1.935x` | `2.159x` | 0 | `630.7 ms` | `6411.7 KiB` |
| 19 | OCaml | `2.127x` | `47.0` | `2.125x`–`2.129x` | `2.155x` | `2.047x` | `2.528x` | `2.100x` | 0 | `98.2 ms` | `2750.7 KiB` |
| 20 | Kotlin | `2.248x` | `44.5` | `2.238x`–`2.272x` | `1.863x` | `3.951x` | `2.516x` | `2.713x` | 0 | `2299.8 ms` | `5806.2 KiB` |
| 21 | C# | `2.566x` | `39.0` | `2.579x`–`2.596x` | `2.214x` | `3.991x` | `2.527x` | `2.973x` | 0 | `362.7 ms` | `5.5 KiB` |
| 22 | F# | `2.781x` | `36.0` | `2.778x`–`2.806x` | `2.413x` | `4.257x` | `2.753x` | `3.205x` | 0 | `648.7 ms` | `8.5 KiB` |
| 23 | Scala | `2.928x` | `34.2` | `2.921x`–`2.957x` | `2.452x` | `4.984x` | `3.168x` | `3.496x` | 0 | `1154.7 ms` | `7.5 KiB` |
| 24 | Fire | `3.112x` | `32.1` | `3.112x`–`3.133x` | `2.601x` | `5.328x` | `3.800x` | `3.723x` | 0 | `99.4 ms` | `40.2 KiB` |
| 25 | TypeScript | `3.471x` | `28.8` | `3.479x`–`3.501x` | `3.041x` | `5.162x` | `3.592x` | `3.962x` | 0 | `33.9 ms` | `4.0 KiB` |
| 26 | PHP | `7.095x` | `14.1` | `7.101x`–`7.117x` | `7.088x` | `7.117x` | `6.784x` | `7.103x` | 0 | `44.3 ms` | `3.8 KiB` |
| 27 | Elixir | `17.605x` | `5.7` | `17.640x`–`17.867x` | `18.186x` | `15.971x` | `22.113x` | `17.042x` | 0 | `268.3 ms` | `9.4 KiB` |
| 28 | Ruby | `20.840x` | `4.8` | `20.671x`–`21.030x` | `21.992x` | `17.736x` | `26.363x` | `19.749x` | 0 | `5.1 ms` | `2.6 KiB` |

### Peak RSS Memory Footprint Rankings (`3` Interleaved Runs/Cell, Lower Is Better)

| Rank | Language | All 20 vs C | Score (`C=100`) | Small Baseline | Heavy Memory | Median RSS | Max RSS | Lowest in Row |
| ---: | :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | Mach | `0.720x` | `138.8` | `0.685x` | `0.648x` | `5,028 KiB` | `104,500 KiB` | 5 |
| 2 | Sweat | `0.741x` | `134.9` | `0.676x` | `0.696x` | `5,034 KiB` | `106,588 KiB` | 6 |
| 3 | Koru | `0.845x` | `118.4` | `0.801x` | `0.837x` | `5,554 KiB` | `105,524 KiB` | 0 |
| 4 | **H (`hlc --no-gc`)** | `0.932x` | `107.3` | `0.839x` | `0.970x` | `6,346 KiB` | `107,732 KiB` | 1 |
| 5 | Nim | `0.938x` | `106.7` | `0.987x` | `0.916x` | `5,738 KiB` | `133,112 KiB` | 0 |
| 6 | Zig | `0.965x` | `103.6` | `0.689x` | `0.839x` | `7,458 KiB` | `105,184 KiB` | 2 |
| 7 | Fire | `0.968x` | `103.4` | `0.918x` | `1.071x` | `7,068 KiB` | `99,504 KiB` | 3 |
| 8 | C | `1.000x` | `100.0` | `1.000x` | `1.000x` | `6,648 KiB` | `107,352 KiB` | 1 |
| 9 | Blood | `1.000x` | `100.0` | `0.917x` | `1.044x` | `6,826 KiB` | `132,316 KiB` | 0 |
| 10 | Rust | `1.077x` | `92.8` | `1.088x` | `1.063x` | `7,016 KiB` | `107,940 KiB` | 0 |
| 11 | **HV (`hvc`)** | `1.084x` | `92.2` | `1.145x` | `1.076x` | `6,588 KiB` | `107,540 KiB` | 0 |
| 12 | Dewdrop | `1.134x` | `88.2` | `0.682x` | `0.912x` | `7,956 KiB` | `104,312 KiB` | 2 |
| 13 | D | `1.269x` | `78.8` | `1.306x` | `1.342x` | `7,348 KiB` | `155,468 KiB` | 0 |
| 14 | C++ | `1.422x` | `70.3` | `1.798x` | `1.264x` | `8,124 KiB` | `109,172 KiB` | 0 |
| 15 | V | `1.459x` | `68.6` | `1.558x` | `1.492x` | `8,224 KiB` | `109,796 KiB` | 0 |
| 16 | Haskell | `2.205x` | `45.4` | `3.007x` | `1.523x` | `10,894 KiB` | `115,304 KiB` | 0 |
| 17 | Go | `2.206x` | `45.3` | `2.753x` | `1.759x` | `13,990 KiB` | `137,412 KiB` | 0 |
| 18 | OCaml | `2.396x` | `41.7` | `2.559x` | `1.760x` | `14,218 KiB` | `111,392 KiB` | 0 |
| 19 | Swift | `2.429x` | `41.2` | `3.925x` | `1.922x` | `12,708 KiB` | `115,564 KiB` | 0 |
| 20 | Dart | `2.633x` | `38.0` | `3.045x` | `2.348x` | `12,120 KiB` | `308,324 KiB` | 0 |
| 21 | Ruby | `4.002x` | `25.0` | `8.214x` | `2.472x` | `23,494 KiB` | `187,264 KiB` | 0 |
| 22 | C# | `6.063x` | `16.5` | `12.532x` | `4.211x` | `33,674 KiB` | `161,980 KiB` | 0 |
| 23 | F# | `6.681x` | `15.0` | `14.424x` | `4.445x` | `38,630 KiB` | `165,872 KiB` | 0 |
| 24 | Kotlin | `11.659x` | `8.6` | `21.861x` | `8.850x` | `64,150 KiB` | `412,824 KiB` | 0 |
| 25 | Scala | `13.294x` | `7.5` | `26.370x` | `9.733x` | `75,534 KiB` | `418,016 KiB` | 0 |
| 26 | TypeScript | `20.103x` | `5.0` | `30.903x` | `12.246x` | `90,190 KiB` | `786,960 KiB` | 0 |
| 27 | Elixir | `21.542x` | `4.6` | `35.242x` | `15.885x` | `115,166 KiB` | `770,404 KiB` | 0 |
| 28 | PHP | `23.857x` | `4.2` | `44.720x` | `14.970x` | `127,846 KiB` | `1,160,152 KiB` | 0 |

### Equal-Program Code Conciseness (`conciseness/01_log_report`, Lower SLOC Is Shorter)

| Rank | Language | SLOC | vs C | Non-WS Bytes | Tokens | Raw Lines | Max Line |
| ---: | :--- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | Sweat | `63` | `0.38x` | `1,506` | `563` | `68` | `118` |
| 2 | Ruby | `65` | `0.40x` | `1,190` | `434` | `76` | `75` |
| 3 | F# | `67` | `0.41x` | `1,989` | `619` | `75` | `126` |
| 4 | Elixir | `77` | `0.47x` | `1,853` | `688` | `93` | `108` |
| 5 | PHP | `81` | `0.49x` | `1,702` | `608` | `89` | `82` |
| 6 | Haskell | `85` | `0.52x` | `2,546` | `832` | `97` | `115` |
| 7 | Nim | `88` | `0.54x` | `1,684` | `601` | `97` | `80` |
| 8 | D | `89` | `0.54x` | `1,983` | `734` | `97` | `111` |
| 9 | C# | `90` | `0.55x` | `2,370` | `795` | `98` | `131` |
| 10 | Kotlin | `91` | `0.56x` | `2,038` | `692` | `98` | `117` |
| 11 | Dart | `104` | `0.63x` | `1,929` | `672` | `116` | `79` |
| 12 | TypeScript | `110` | `0.67x` | `1,995` | `739` | `125` | `88` |
| 13 | Swift | `110` | `0.67x` | `2,253` | `696` | `120` | `116` |
| 14 | Scala | `114` | `0.69x` | `2,421` | `885` | `122` | `105` |
| 15 | OCaml | `118` | `0.72x` | `2,501` | `822` | `124` | `122` |
| 16 | C++ | `120` | `0.73x` | `3,035` | `1,186` | `133` | `110` |
| 17 | Go | `125` | `0.76x` | `2,192` | `733` | `135` | `75` |
| 18 | Rust | `136` | `0.83x` | `2,562` | `993` | `145` | `129` |
| 19 | Fire | `148` | `0.90x` | `3,569` | `1,300` | `165` | `112` |
| 20 | Koru | `152` | `0.93x` | `4,065` | `1,455` | `166` | `119` |
| 21 | Zig | `155` | `0.94x` | `3,926` | `1,484` | `167` | `100` |
| 22 | V | `162` | `0.99x` | `2,496` | `829` | `172` | `109` |
| 23 | C | `164` | `1.00x` | `3,962` | `1,614` | `178` | `97` |
| 24 | H | `168` | `1.02x` | `2,556` | `851` | `178` | `110` |
| 25 | HV | `172` | `1.05x` | `2,682` | `947` | `185` | `110` |
| 26 | Dewdrop | `210` | `1.28x` | `4,690` | `1,883` | `231` | `106` |
| 27 | Blood | `225` | `1.37x` | `4,169` | `1,725` | `239` | `107` |
| 28 | Mach | `233` | `1.42x` | `4,820` | `2,101` | `251` | `113` |

### H (`0.5.5 --no-gc`) and HV (`0.1.2`) vs C Breakdown (9-Sample Medians)

| Benchmark | C (`gcc`) | H (`hlc --no-gc`) | H / C | HV (`hvc`) | HV / C | Parity Checksum |
| :--- | ---: | ---: | ---: | ---: | ---: | :--- |
| `01_sieve` | 71.35 ms | **71.33 ms** | `1.00x` | **68.13 ms** | `0.95x` | `RESULT=5761455:17422162` |
| `02_nbody` | 747.47 ms | **754.79 ms** | `1.01x` | **757.47 ms** | `1.01x` | `RESULT=-169031665` |
| `03_matmul` | 17.92 ms | **19.01 ms** | `1.06x` | **19.75 ms** | `1.10x` | `RESULT=26242188:15750000` |
| `04_mandelbrot` | 771.23 ms | **822.64 ms** | `1.07x` | **823.08 ms** | `1.07x` | `RESULT=1594960:14681621457362101993` |
| `05_quicksort` | 89.41 ms | **87.80 ms** | `0.98x` | **88.81 ms** | `0.99x` | `RESULT=1:19606741146561:9231308693830019223:18446737634249660920` |
| `06_sha256` | 293.75 ms | **332.07 ms** | `1.13x` | **338.44 ms** | `1.15x` | `RESULT=52bc53846995fd9be5576e1806b9aa336ed6c8a7ca6dba6ee19ca791617d1a53` |
| `07_hashmap` | 116.50 ms | **119.47 ms** | `1.03x` | **115.72 ms** | `0.99x` | `RESULT=1500000:1500000:5625008250000` |
| `08_binary_trees` | 136.33 ms | **160.51 ms** | `1.18x` | **83.85 ms** | `0.62x` | `RESULT=262143:14592688:131071` |
| `09_json_parse` | 9.47 ms | **8.89 ms** | `0.94x` | **10.19 ms** | `1.08x` | `RESULT=200000:3250000:4999950000:4999950000:66666` |
| `10_dijkstra` | 86.02 ms | **86.86 ms** | `1.01x` | **86.28 ms** | `1.00x` | `RESULT=1301433947 4191` |
| `11_fft` | 81.41 ms | **71.44 ms** | `0.88x` | **72.00 ms** | `0.88x` | `RESULT=3998720:789757` |
| `12_raytrace` | 16.33 ms | **15.98 ms** | `0.98x` | **16.93 ms** | `1.04x` | `RESULT=9817260:12124669:15460613` |
| `13_lz77` | 37.88 ms | **35.81 ms** | `0.95x` | **34.33 ms** | `0.91x` | `RESULT=1843973:6235489784869813101` |
| `14_blake3` | 133.81 ms | **140.57 ms** | `1.05x` | **142.37 ms** | `1.06x` | `RESULT=4ec337e3aad2c0aaa15e0b62f2e7d10c41aba0c3a4fa48f439e41c686e797ca7` |
| `15_regex_nfa` | 383.11 ms | **309.74 ms** | `0.81x` | **317.90 ms** | `0.83x` | `RESULT=99806:12534607399846086761` |
| `16_mt_mandelbrot` | 208.11 ms | **220.16 ms** | `1.06x` | **221.59 ms** | `1.06x` | `RESULT=6380124:1738002543:16431120539883852268` |
| `17_mt_matmul` | 19.83 ms | **17.80 ms** | `0.90x` | **18.25 ms** | `0.92x` | `RESULT=2000000:148533203` |
| `18_mt_raytrace` | 68.29 ms | **65.92 ms** | `0.97x` | **70.63 ms** | `1.03x` | `RESULT=39265129:48494499:61838188` |
| `19_mt_blake3` | 26.45 ms | **25.27 ms** | `0.96x` | **25.07 ms** | `0.95x` | `RESULT=7e55f4b606e0aa92765d4bddc23eedee246c3007f5f09ea69c06433f806f1d2c:4276244280556121230` |
| `20_mt_binary_trees` | 55.78 ms | **56.79 ms** | `1.02x` | **71.41 ms** | `1.28x` | `RESULT=262143:29185376:131071` |

## Reproducing Locally

```bash
git clone https://github.com/hlangdev/hbench.git
cd hbench
make build
./build/hlbench all --warmup 1 --runs 3 --json results.json
python3 scripts/memory_bench.py --runs 3 --no-rebuild --json results/memory_20lang.json
python3 scripts/conciseness.py --json results/conciseness.json
```
