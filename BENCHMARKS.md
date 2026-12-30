# hbench Synthetic Benchmarks (32 Languages)

> **Disclaimer:** These are **synthetic microbenchmarks**, not real-world applications. Numbers come from one Linux `x86_64` machine (`AMD Ryzen 9 7950X`) and one toolchain snapshot; results will differ across CPUs, OSes, compiler versions, flags, and real application workloads.

For harness rules and scoring details, see [`METHODOLOGY.md`](METHODOLOGY.md). Interactive tables, per-workload matrices, and control-baseline switching live at [langbench.org](https://langbench.org). Language-specific benchmark logs are maintained in:

- **H** (`hlc 0.5.4`): [`hlangdev/h-lang`](https://github.com/hlangdev/h-lang) — [`BENCHMARKS.md`](https://github.com/hlangdev/h-lang/blob/main/BENCHMARKS.md)
- **HV** (`hvc 0.1.2`): [`hlangdev/hv-lang`](https://github.com/hlangdev/hv-lang) — [`BENCHMARKS.md`](https://github.com/hlangdev/hv-lang/blob/main/BENCHMARKS.md)

---

## Full 32-Language 3-Pass Interleaved Suite (Build `12-30-26`)

### Methodology & Caveats

- **Suite:** 20 synthetic workloads across **32 languages** (`01_sieve`–`15_regex_nfa` single-threaded; `16_mt_mandelbrot`–`20_mt_binary_trees` parallel).
- **Parity check:** Every binary or script prints a deterministic `RESULT=...` checksum verified against `benchmarks/expected.json` (`20/20 exact RESULT= parity across all 32 languages`).
- **Speed sampling:** `3` independent interleaved cold passes × (`1` warmup + `3` timed runs) = `9` timed cold samples per `(language, workload)` cell (`5,760` total cold samples), measuring full process wall-clock lifetime including startup and JIT compilation where applicable. Control baseline is `C (gcc -O3)` anchored at `1.000x` (`Score 100.0`).
- **Memory sampling:** `python3 scripts/memory_bench.py --runs 3` across all 32 languages × 20 workloads (`1,920` Peak RSS observations) using a minimal native `vfork()` + `execvp()` + `wait4()` probe (`ru_maxrss` in KiB). Lower Peak RSS is better.
- **Conciseness suite:** `python3 scripts/conciseness.py` on `conciseness/01_log_report` (equal CSV access-log analyzer & JSON report across all 32 languages, idiomatic formatting, 0 anti-golf warnings, exact byte-for-byte `expected.txt` parity). H uses standard `hlc -O2` for conciseness and `hlc -O3 --no-gc` for speed and memory.
- **Platform & Hardware:** `linux x86_64`, `AMD Ryzen 9 7950X 16-Core Processor`.
- **Limits and implementation differences:**
  - Cold runs measure full process lifetime, including startup, runtime init, and JIT warmup.
  - C (gcc -O3 -std=c11 -pthread -lm) is fixed as the 1.000x (Score 100.0) control in every pass and every workload.
  - Only languages with 20/20 verified RESULT= output parity receive a rank.
  - 08_binary_trees and 20_mt_binary_trees use different memory strategies across languages: manual/RAII (C, C++, Zig, H --no-gc, Koru, Dewdrop, Mach), Box ownership (Rust, Blood, Sweat), ARC/ORC (Swift, Nim), static arenas (Metal), flat index arenas (Fire), and GC/managed runtimes (HV, Alien, D, V, Go, Crystal, Haskell, Dart, OCaml, Kotlin, C#, F#, Scala, TypeScript, PHP, Elixir, Lua, Ruby). Use the Compute 18 view to exclude them.
  - Default release flags differ in ISA and safety defaults: Alien emits AVX2/FMA3 on x86_64; Rust, Go, C#, F#, Kotlin, Swift, Blood, Alien, and Sweat keep bounds checks on while C, C++, H (--no-gc), and D (-boundscheck=off) use unchecked compute indexing.
  - HV runs inside its Dual-Plane Broker/Target seccomp-bpf + Landlock sandbox on every timed run.
  - Reported binary sizes for C# (.dll), F# (.dll), Kotlin (.jar), Scala (.jar), Elixir (.beam), TypeScript (.ts), PHP (.php), Lua (.lua), and Ruby (.rb) exclude the shared runtime/VM.
  - Small gaps (~1-2%) fall within run-to-run noise; inspect the 3-pass [min-max] spread before treating close ranks as distinct.

### Toolchain Versions

| Language | Compiler & Flags | Version |
| :--- | :--- | :--- |
| **Koru** | `koruc -OReleaseFast` | `koruc 0.1.7` |
| **Zig** | `zig build-exe -O ReleaseFast` | `0.17.1` |
| **H** | `hlc -O3 --no-gc` | `hlc 0.5.4` |
| **HV** | `hvc build` | `hvc 0.1.2` |
| **C** | `gcc -O3 -std=c11 -pthread -lm` | `gcc (Debian 14.2.0-19) 14.2.0` |
| **Rust** | `rustc -C opt-level=3` | `rustc 1.101.0 (4fe83d837 2026-12-22)` |
| **C++** | `g++ -O3 -std=c++20 -pthread -lm` | `g++ (Debian 14.2.0-19) 14.2.0` |
| **Blood** | `blood build --release --opt 3` | `blood 0.0.26 (#9278c48e, store vintage #33f2e756)` |
| **Mach** | `mach build -O --no-debug` | `8.27.2` |
| **Swift** | `swiftc -O` | `Swift version 6.4.4 (swift-6.4.4-RELEASE)` |
| **Crystal** | `crystal build --release --no-debug` | `Crystal 1.22.3 [3462c0774] (2026-11-13)` |
| **Nim** | `nim c -d:release --threads:on` | `Nim Compiler Version 2.4.4 [Linux: amd64]` |
| **V** | `v -prod` | `V 0.5.3 c5e0272` |
| **D** | `ldc2 -O3 -release -boundscheck=off` | `LDC - the LLVM D compiler (1.43.0)` |
| **Alien** | `alien --file bench.aln -O2 --out-elf` | `Alien -- Agent Language: Immutable, Effect-safe, Native` |
| **Go** | `go build` | `go version go1.27.5 linux/amd64` |
| **Dewdrop** | `dew build --opt release` | `dewdrop 0.8.0 (self-hosted)` |
| **Haskell** | `ghc -O2 -threaded -rtsopts` | `The Glorious Glasgow Haskell Compilation System, version 9.14.2` |
| **Dart** | `dart compile exe` | `Dart SDK version: 3.14.5 (stable) (Tue Dec 22 00:00:35 2026 -0800) on "linux_x64"` |
| **OCaml** | `ocamlopt -O2 -nodynlink` | `5.3.0` |
| **Kotlin** | `kotlinc -include-runtime / java -jar` | `info: kotlinc-jvm 2.5.0 (JRE 25.0.5-1+2-LTS)` |
| **C#** | `csc.dll -optimize+ / dotnet` | `11.0.101` |
| **F#** | `fsc.dll --optimize+ / dotnet` | `11.0.101` |
| **Scala** | `scalac / java -cp` | `Scala compiler version 3.10.1 -- Copyright 2002-2026, LAMP/EPFL` |
| **Sweat** | `sweat build --release` | `sweat 1.2.4 (self-hosted, Tase Technologies)` |
| **Fire** | `fire build --fast` | `fire 0.0.3.15` |
| **TypeScript** | `node (native TS strip-types)` | `v26.15.1` |
| **Metal** | `metal build --io [--workers] --opt` | `metal x86_64 (no --version flag)` |
| **PHP** | `php -d opcache.jit=tracing (ZTS + ext-parallel)` | `PHP 8.6.0 (cli) (built: Dec 17 2026 17:34:28) (ZTS)` |
| **Elixir** | `elixirc / elixir (OTP 29 JIT)` | `Elixir 1.20.5 (OTP 29)` |
| **Lua** | `lua (5.5.1)` | `Lua 5.5.1  Copyright (C) 1994-2026 Lua.org, PUC-Rio` |
| **Ruby** | `ruby --yjit --yjit-call-threshold=1` | `ruby 4.0.10 (2026-11-19 revision a704b7cd95) +YJIT +PRISM [x86_64-linux]` |

### Speed Rankings (3-Pass Geomean vs C `gcc -O3` = `1.000x`, Lower Is Faster)

| Rank | Language | All 20 vs C | Score (`C=100`) | 3-Pass Spread | ST (`01`–`15`) | MT (`16`–`20`) | Compute 18 | Balanced 50/50 | Fastest in Row | Median Compile | Median Size |
| ---: | :--- | ---: | ---: | :---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | Koru | `0.906x` | `110.4` | `0.890x`–`0.908x` | `0.962x` | `0.756x` | `0.922x` | `0.853x` | 6 | `8326.6 ms` | `75.8 KiB` |
| 2 | Zig | `0.981x` | `102.0` | `0.981x`–`0.992x` | `1.023x` | `0.865x` | `1.023x` | `0.940x` | 2 | `8118.5 ms` | `3972.9 KiB` |
| 3 | **H (`hlc --no-gc`)** | `0.983x` | `101.8` | `0.967x`–`0.996x` | `0.991x` | `0.957x` | `0.969x` | `0.974x` | 1 | `92.9 ms` | `26.4 KiB` |
| 4 | **HV (`hvc`)** | `0.986x` | `101.4` | `0.968x`–`1.001x` | `0.970x` | `1.036x` | `0.995x` | `1.002x` | 0 | `155.3 ms` | `262.4 KiB` |
| 5 | C | `1.000x` | `100.0` | `1.000x`–`1.000x` | `1.000x` | `1.000x` | `1.000x` | `1.000x` | 2 | `59.7 ms` | `15.9 KiB` |
| 6 | Rust | `1.031x` | `97.0` | `1.005x`–`1.044x` | `1.021x` | `1.060x` | `1.021x` | `1.040x` | 0 | `85.6 ms` | `4503.2 KiB` |
| 7 | C++ | `1.043x` | `95.9` | `1.034x`–`1.056x` | `1.054x` | `1.010x` | `1.034x` | `1.032x` | 0 | `201.4 ms` | `16.9 KiB` |
| 8 | Blood | `1.044x` | `95.7` | `1.038x`–`1.048x` | `1.048x` | `1.034x` | `1.004x` | `1.041x` | 1 | `28.8 ms` | `140.1 KiB` |
| 9 | Mach | `1.080x` | `92.6` | `1.061x`–`1.111x` | `1.079x` | `1.084x` | `1.128x` | `1.082x` | 0 | `406.7 ms` | `83.8 KiB` |
| 10 | Swift | `1.112x` | `90.0` | `1.090x`–`1.122x` | `1.096x` | `1.159x` | `1.056x` | `1.127x` | 0 | `319.4 ms` | `23.8 KiB` |
| 11 | Crystal | `1.173x` | `85.3` | `1.167x`–`1.178x` | `1.058x` | `1.599x` | `1.066x` | `1.300x` | 0 | `5080.2 ms` | `681.7 KiB` |
| 12 | Nim | `1.271x` | `78.7` | `1.250x`–`1.276x` | `1.335x` | `1.099x` | `1.434x` | `1.211x` | 1 | `817.5 ms` | `76.5 KiB` |
| 13 | V | `1.304x` | `76.7` | `1.280x`–`1.345x` | `1.249x` | `1.486x` | `1.225x` | `1.362x` | 0 | `197.3 ms` | `792.8 KiB` |
| 14 | D | `1.307x` | `76.5` | `1.287x`–`1.319x` | `1.042x` | `2.579x` | `1.029x` | `1.640x` | 1 | `102.1 ms` | `627.9 KiB` |
| 15 | Alien | `1.332x` | `75.1` | `1.314x`–`1.343x` | `1.420x` | `1.101x` | `1.580x` | `1.250x` | 5 | `53.6 ms` | `90.2 KiB` |
| 16 | Go | `1.467x` | `68.2` | `1.426x`–`1.484x` | `1.422x` | `1.611x` | `1.425x` | `1.513x` | 0 | `79.6 ms` | `2310.6 KiB` |
| 17 | Dewdrop | `1.623x` | `61.6` | `1.603x`–`1.633x` | `1.818x` | `1.154x` | `1.778x` | `1.448x` | 0 | `13.9 ms` | `166.6 KiB` |
| 18 | Haskell | `1.714x` | `58.3` | `1.680x`–`1.724x` | `1.526x` | `2.427x` | `1.949x` | `1.925x` | 1 | `525.6 ms` | `1380.5 KiB` |
| 19 | Dart | `1.882x` | `53.1` | `1.867x`–`1.904x` | `1.635x` | `2.872x` | `1.937x` | `2.167x` | 0 | `611.1 ms` | `6411.7 KiB` |
| 20 | OCaml | `2.191x` | `45.6` | `2.176x`–`2.189x` | `2.139x` | `2.356x` | `2.593x` | `2.245x` | 0 | `84.3 ms` | `1241.3 KiB` |
| 21 | Kotlin | `2.288x` | `43.7` | `2.240x`–`2.302x` | `1.872x` | `4.176x` | `2.554x` | `2.796x` | 0 | `2266.5 ms` | `5806.2 KiB` |
| 22 | C# | `2.599x` | `38.5` | `2.559x`–`2.636x` | `2.206x` | `4.248x` | `2.554x` | `3.061x` | 0 | `354.2 ms` | `5.5 KiB` |
| 23 | F# | `2.793x` | `35.8` | `2.738x`–`2.819x` | `2.404x` | `4.383x` | `2.775x` | `3.246x` | 0 | `634.3 ms` | `8.5 KiB` |
| 24 | Scala | `2.943x` | `34.0` | `2.916x`–`2.966x` | `2.443x` | `5.145x` | `3.181x` | `3.545x` | 0 | `1149.2 ms` | `7.5 KiB` |
| 25 | Sweat | `3.008x` | `33.2` | `2.980x`–`3.029x` | `2.691x` | `4.204x` | `2.918x` | `3.364x` | 0 | `6.1 ms` | `16.1 KiB` |
| 26 | Fire | `3.139x` | `31.9` | `3.087x`–`3.167x` | `2.594x` | `5.565x` | `3.825x` | `3.799x` | 0 | `101.3 ms` | `40.2 KiB` |
| 27 | TypeScript | `3.471x` | `28.8` | `3.429x`–`3.513x` | `2.990x` | `5.432x` | `3.582x` | `4.030x` | 0 | `34.2 ms` | `4.0 KiB` |
| 28 | Metal | `3.643x` | `27.4` | `3.603x`–`3.680x` | `3.469x` | `4.222x` | `4.453x` | `3.827x` | 0 | `1.4 ms` | `6.5 KiB` |
| 29 | PHP | `7.055x` | `14.2` | `6.945x`–`7.157x` | `7.011x` | `7.191x` | `6.752x` | `7.100x` | 0 | `43.0 ms` | `3.8 KiB` |
| 30 | Elixir | `17.593x` | `5.7` | `17.317x`–`17.744x` | `17.984x` | `16.472x` | `22.039x` | `17.211x` | 0 | `269.3 ms` | `9.4 KiB` |
| 31 | Lua | `21.452x` | `4.7` | `21.105x`–`21.728x` | `22.348x` | `18.975x` | `24.797x` | `20.592x` | 0 | `1.1 ms` | `2.6 KiB` |
| 32 | Ruby | `34.454x` | `2.9` | `33.992x`–`34.873x` | `36.380x` | `29.265x` | `43.845x` | `32.629x` | 0 | `5.0 ms` | `2.6 KiB` |

### Peak RSS Memory Footprint Rankings (`3` Interleaved Runs/Cell, Lower Is Better)

| Rank | Language | All 20 vs C | Score (`C=100`) | Small Baseline | Heavy Memory | Median RSS | Max RSS | Lowest in Row |
| ---: | :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | Metal | `0.724x` | `138.1` | `0.829x` | `0.624x` | `5,014 KiB` | `108,696 KiB` | 4 |
| 2 | Mach | `0.793x` | `126.1` | `0.823x` | `0.684x` | `5,016 KiB` | `104,432 KiB` | 4 |
| 3 | Koru | `0.923x` | `108.3` | `0.951x` | `0.844x` | `5,712 KiB` | `105,712 KiB` | 0 |
| 4 | Nim | `0.986x` | `101.4` | `0.968x` | `0.935x` | `5,734 KiB` | `132,884 KiB` | 0 |
| 5 | C | `1.000x` | `100.0` | `1.000x` | `1.000x` | `6,398 KiB` | `107,316 KiB` | 0 |
| 6 | Sweat | `1.016x` | `98.5` | `0.824x` | `1.154x` | `6,008 KiB` | `170,004 KiB` | 3 |
| 7 | **H (`hlc --no-gc`)** | `1.019x` | `98.1` | `1.018x` | `0.980x` | `6,438 KiB` | `107,608 KiB` | 1 |
| 8 | Zig | `1.048x` | `95.4` | `0.833x` | `0.856x` | `7,258 KiB` | `105,208 KiB` | 2 |
| 9 | Fire | `1.057x` | `94.6` | `1.126x` | `1.074x` | `7,126 KiB` | `99,504 KiB` | 2 |
| 10 | Blood | `1.104x` | `90.6` | `1.192x` | `1.063x` | `6,786 KiB` | `132,376 KiB` | 0 |
| 11 | Rust | `1.185x` | `84.4` | `1.349x` | `1.107x` | `6,978 KiB` | `108,352 KiB` | 0 |
| 12 | **HV (`hvc`)** | `1.189x` | `84.1` | `1.396x` | `1.097x` | `6,586 KiB` | `107,740 KiB` | 0 |
| 13 | Dewdrop | `1.250x` | `80.0` | `0.821x` | `0.931x` | `8,018 KiB` | `104,580 KiB` | 3 |
| 14 | C++ | `1.356x` | `73.7` | `1.360x` | `1.312x` | `8,100 KiB` | `109,408 KiB` | 0 |
| 15 | D | `1.390x` | `72.0` | `1.579x` | `1.364x` | `7,410 KiB` | `155,712 KiB` | 0 |
| 16 | V | `1.567x` | `63.8` | `1.869x` | `1.516x` | `7,930 KiB` | `108,956 KiB` | 0 |
| 17 | Lua | `1.657x` | `60.3` | `2.039x` | `2.075x` | `9,070 KiB` | `221,136 KiB` | 1 |
| 18 | Crystal | `1.681x` | `59.5` | `2.217x` | `1.509x` | `8,436 KiB` | `119,248 KiB` | 0 |
| 19 | Go | `2.368x` | `42.2` | `3.529x` | `1.805x` | `13,946 KiB` | `137,396 KiB` | 0 |
| 20 | Haskell | `2.389x` | `41.9` | `3.634x` | `1.535x` | `10,938 KiB` | `115,360 KiB` | 0 |
| 21 | Alien | `2.587x` | `38.7` | `1.613x` | `2.002x` | `16,422 KiB` | `231,468 KiB` | 0 |
| 22 | OCaml | `2.661x` | `37.6` | `3.110x` | `1.862x` | `15,224 KiB` | `111,524 KiB` | 0 |
| 23 | Swift | `2.673x` | `37.4` | `4.802x` | `1.967x` | `12,894 KiB` | `116,888 KiB` | 0 |
| 24 | Dart | `2.841x` | `35.2` | `3.751x` | `2.330x` | `12,018 KiB` | `308,632 KiB` | 0 |
| 25 | Ruby | `4.510x` | `22.2` | `9.095x` | `2.904x` | `21,708 KiB` | `191,488 KiB` | 0 |
| 26 | C# | `6.563x` | `15.2` | `15.062x` | `4.264x` | `34,284 KiB` | `162,508 KiB` | 0 |
| 27 | F# | `7.221x` | `13.8` | `17.322x` | `4.483x` | `38,404 KiB` | `165,776 KiB` | 0 |
| 28 | Kotlin | `12.625x` | `7.9` | `26.189x` | `8.992x` | `63,830 KiB` | `420,916 KiB` | 0 |
| 29 | Scala | `14.443x` | `6.9` | `31.804x` | `9.867x` | `76,442 KiB` | `418,180 KiB` | 0 |
| 30 | TypeScript | `22.047x` | `4.5` | `37.362x` | `12.735x` | `89,396 KiB` | `954,576 KiB` | 0 |
| 31 | Elixir | `23.247x` | `4.3` | `41.746x` | `16.064x` | `114,970 KiB` | `769,472 KiB` | 0 |
| 32 | PHP | `25.651x` | `3.9` | `53.214x` | `15.129x` | `127,896 KiB` | `1,158,220 KiB` | 0 |

### Equal-Program Code Conciseness (`conciseness/01_log_report`, Lower SLOC Is Shorter)

| Rank | Language | SLOC | vs C | Non-WS Bytes | Tokens | Raw Lines | Max Line |
| ---: | :--- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | F# | `64` | `0.50x` | `1,821` | `585` | `71` | `130` |
| 2 | Ruby | `65` | `0.51x` | `1,190` | `434` | `76` | `75` |
| 3 | Haskell | `69` | `0.54x` | `2,148` | `735` | `79` | `115` |
| 4 | Crystal | `70` | `0.55x` | `1,343` | `457` | `82` | `78` |
| 5 | Kotlin | `75` | `0.59x` | `1,719` | `587` | `81` | `117` |
| 6 | Elixir | `77` | `0.60x` | `1,876` | `692` | `93` | `108` |
| 7 | PHP | `81` | `0.63x` | `1,702` | `608` | `89` | `82` |
| 8 | C# | `87` | `0.68x` | `2,196` | `766` | `95` | `118` |
| 9 | Nim | `88` | `0.69x` | `1,684` | `601` | `97` | `80` |
| 10 | D | `88` | `0.69x` | `1,938` | `720` | `96` | `113` |
| 11 | Swift | `92` | `0.72x` | `1,922` | `579` | `101` | `116` |
| 12 | Scala | `92` | `0.72x` | `1,997` | `735` | `99` | `105` |
| 13 | C++ | `99` | `0.77x` | `2,561` | `997` | `111` | `110` |
| 14 | OCaml | `100` | `0.78x` | `2,039` | `680` | `105` | `126` |
| 15 | Dart | `104` | `0.81x` | `1,929` | `672` | `116` | `79` |
| 16 | Lua | `109` | `0.85x` | `2,082` | `680` | `117` | `105` |
| 17 | TypeScript | `110` | `0.86x` | `1,995` | `739` | `125` | `88` |
| 18 | Rust | `117` | `0.91x` | `2,164` | `829` | `125` | `133` |
| 19 | Fire | `118` | `0.92x` | `3,056` | `1,062` | `133` | `112` |
| 20 | Go | `125` | `0.98x` | `2,192` | `733` | `135` | `75` |
| 21 | C | `128` | `1.00x` | `3,209` | `1,278` | `140` | `97` |
| 22 | Koru | `130` | `1.02x` | `3,265` | `1,206` | `143` | `100` |
| 23 | Zig | `133` | `1.04x` | `3,300` | `1,246` | `144` | `100` |
| 24 | V | `138` | `1.08x` | `2,100` | `692` | `147` | `109` |
| 25 | Alien | `146` | `1.14x` | `4,354` | `1,917` | `170` | `107` |
| 26 | H | `167` | `1.30x` | `2,516` | `847` | `177` | `107` |
| 27 | HV | `171` | `1.34x` | `2,642` | `943` | `184` | `107` |
| 28 | Mach | `177` | `1.38x` | `3,811` | `1,610` | `193` | `133` |
| 29 | Dewdrop | `178` | `1.39x` | `4,094` | `1,598` | `197` | `106` |
| 30 | Blood | `182` | `1.42x` | `3,365` | `1,372` | `194` | `107` |
| 31 | Sweat | `251` | `1.96x` | `4,179` | `1,565` | `269` | `109` |
| 32 | Metal | `328` | `2.56x` | `5,017` | `2,360` | `344` | `87` |

### H (`0.5.4 --no-gc`) and HV (`0.1.2`) vs C Breakdown (9-Sample Medians)

| Benchmark | C (`gcc`) | H (`hlc --no-gc`) | H / C | HV (`hvc`) | HV / C | Parity Checksum |
| :--- | ---: | ---: | ---: | ---: | ---: | :--- |
| `01_sieve` | 83.45 ms | **68.58 ms** | `0.82x` | **68.22 ms** | `0.82x` | `RESULT=5761455:17422162` |
| `02_nbody` | 761.69 ms | **754.25 ms** | `0.99x` | **756.80 ms** | `0.99x` | `RESULT=-169031665` |
| `03_matmul` | 18.02 ms | **18.73 ms** | `1.04x` | **19.82 ms** | `1.10x` | `RESULT=26242188:15750000` |
| `04_mandelbrot` | 772.06 ms | **822.06 ms** | `1.06x` | **823.35 ms** | `1.07x` | `RESULT=1594960:14681621457362101993` |
| `05_quicksort` | 89.60 ms | **87.26 ms** | `0.97x` | **88.73 ms** | `0.99x` | `RESULT=1:19606741146561:9231308693830019223:18446737634249660920` |
| `06_sha256` | 280.23 ms | **332.62 ms** | `1.19x` | **337.53 ms** | `1.20x` | `RESULT=52bc53846995fd9be5576e1806b9aa336ed6c8a7ca6dba6ee19ca791617d1a53` |
| `07_hashmap` | 116.07 ms | **114.34 ms** | `0.99x` | **112.95 ms** | `0.97x` | `RESULT=1500000:1500000:5625008250000` |
| `08_binary_trees` | 136.69 ms | **159.79 ms** | `1.17x` | **83.56 ms** | `0.61x` | `RESULT=262143:14592688:131071` |
| `09_json_parse` | 10.07 ms | **8.78 ms** | `0.87x` | **10.28 ms** | `1.02x` | `RESULT=200000:3250000:4999950000:4999950000:66666` |
| `10_dijkstra` | 83.14 ms | **84.67 ms** | `1.02x` | **85.91 ms** | `1.03x` | `RESULT=1301433947 4191` |
| `11_fft` | 80.42 ms | **71.45 ms** | `0.89x` | **71.14 ms** | `0.88x` | `RESULT=3998720:789757` |
| `12_raytrace` | 16.88 ms | **16.33 ms** | `0.97x` | **17.34 ms** | `1.03x` | `RESULT=9817260:12124669:15460613` |
| `13_lz77` | 34.25 ms | **36.27 ms** | `1.06x` | **35.59 ms** | `1.04x` | `RESULT=1843973:6235489784869813101` |
| `14_blake3` | 125.78 ms | **140.93 ms** | `1.12x` | **142.36 ms** | `1.13x` | `RESULT=4ec337e3aad2c0aaa15e0b62f2e7d10c41aba0c3a4fa48f439e41c686e797ca7` |
| `15_regex_nfa` | 383.81 ms | **309.11 ms** | `0.81x` | **317.79 ms** | `0.83x` | `RESULT=99806:12534607399846086761` |
| `16_mt_mandelbrot` | 207.82 ms | **219.48 ms** | `1.06x` | **220.89 ms** | `1.06x` | `RESULT=6380124:1738002543:16431120539883852268` |
| `17_mt_matmul` | 19.76 ms | **15.05 ms** | `0.76x` | **15.54 ms** | `0.79x` | `RESULT=2000000:148533203` |
| `18_mt_raytrace` | 68.47 ms | **63.00 ms** | `0.92x` | **66.34 ms** | `0.97x` | `RESULT=39265129:48494499:61838188` |
| `19_mt_blake3` | 22.25 ms | **22.95 ms** | `1.03x` | **24.35 ms** | `1.09x` | `RESULT=7e55f4b606e0aa92765d4bddc23eedee246c3007f5f09ea69c06433f806f1d2c:4276244280556121230` |
| `20_mt_binary_trees` | 53.22 ms | **56.05 ms** | `1.05x` | **71.61 ms** | `1.35x` | `RESULT=262143:29185376:131071` |

## Reproducing Locally

```bash
git clone https://github.com/hlangdev/hbench.git
cd hbench
make build
./build/hlbench all --warmup 1 --runs 3 --json results.json
python3 scripts/memory_bench.py --runs 3 --no-rebuild --json results/memory_20lang.json
python3 scripts/conciseness.py --json results/conciseness.json
```
