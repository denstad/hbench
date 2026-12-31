# hbench Synthetic Benchmarks (29 Languages)

> **Disclaimer:** These are **synthetic microbenchmarks**, not real-world applications. Numbers come from one Linux `x86_64` machine (`AMD Ryzen 9 7950X`) and one toolchain snapshot; results will differ across CPUs, OSes, compiler versions, flags, and real application workloads.

For harness rules and scoring details, see [`METHODOLOGY.md`](METHODOLOGY.md). Interactive tables, per-workload matrices, and control-baseline switching live at [langbench.org](https://langbench.org). Language-specific benchmark logs are maintained in:

- **H** (`hlc 0.5.6`): [langbench.org](https://langbench.org) ([`hlangdev/h-lang`](https://github.com/hlangdev/h-lang))
- **HV** (`hvc 0.1.2`): [`hlangdev/hv-lang`](https://github.com/hlangdev/hv-lang) — [`BENCHMARKS.md`](https://github.com/hlangdev/hv-lang/blob/main/BENCHMARKS.md)

---

## Full 29-Language 3-Pass Interleaved Suite (Build `01-01-27`)

### Methodology & Caveats

- **Suite:** 20 synthetic workloads across **29 languages** (`01_sieve`–`15_regex_nfa` single-threaded; `16_mt_mandelbrot`–`20_mt_binary_trees` parallel).
- **Parity check:** Every binary or script prints a deterministic `RESULT=...` checksum verified against `benchmarks/expected.json` (`20/20 exact RESULT= parity across all 29 languages`).
- **Speed sampling:** `3` independent interleaved cold passes × (`1` warmup + `3` timed runs) = `9` timed cold samples per `(language, workload)` cell (`5,220` total cold samples), measuring full process wall-clock lifetime including startup and JIT compilation where applicable. Control baseline is `C (gcc -O3)` anchored at `1.000x` (`Score 100.0`).
- **Memory sampling:** `python3 scripts/memory_bench.py --runs 3` across all 29 languages × 20 workloads (`1,740` Peak RSS observations) using a minimal native `vfork()` + `execvp()` + `wait4()` probe (`ru_maxrss` in KiB). Lower Peak RSS is better.
- **Conciseness suite:** `python3 scripts/conciseness.py` on `conciseness/01_log_report` (equal CSV access-log analyzer & JSON report across all 29 languages, idiomatic formatting, 0 anti-golf warnings, exact byte-for-byte `expected.txt` parity). H uses standard `hlc -O2` for conciseness and `hlc -O3 --no-gc` for speed and memory.
- **Platform & Hardware:** `Linux x86_64`, `AMD Ryzen 9 7950X 16-Core Processor`.
- **Limits and implementation differences:**
  - Cold runs measure full process lifetime, including startup, runtime init, and JIT warmup.
  - C (gcc -O3 -std=c23 -pthread -lm) is fixed as the 1.000x (Score 100.0) control in every pass and every workload.
  - Only languages with 20/20 verified RESULT= output parity receive a rank.
  - 08_binary_trees and 20_mt_binary_trees use different memory strategies across languages: manual/RAII (C, C++, Zig, H --no-gc, Koru, Dewdrop, Mach), Box ownership (Rust, Blood, Sweat), ARC/ORC (Swift, Nim), flat index arenas (Fire), and GC/managed runtimes (HV, D, V, Go, Haskell, Dart, OCaml, Kotlin, C#, F#, Scala, TypeScript, PHP, Elixir, Ruby). Use the Compute 18 view to exclude them.
  - Default release flags differ in ISA and safety defaults: Sweat 1.3.0 emits 512-bit AVX-512 (%zmm) by default on the Ryzen 9 7950X host, and C3 0.8.7 emits 256-bit AVX (%ymm, default --x86cpu=avx1) with unchecked bounds (-O3 implies --safe=no) (C, C++, H, and Rust target baseline x86_64 SSE2); Rust, Go, C#, F#, Kotlin, Swift, Blood, and Sweat keep bounds checks on while C, C++, C3, H (--no-gc), and D (-boundscheck=off) use unchecked compute indexing.
  - HV runs inside its Dual-Plane Broker/Target seccomp-bpf + Landlock sandbox on every timed run.
  - Reported binary sizes for C# (.dll), F# (.dll), Kotlin (.jar), Scala (.jar), Elixir (.beam), TypeScript (.ts), PHP (.php), and Ruby (.rb) exclude the shared runtime/VM.
  - Small gaps (~1-2%) fall within run-to-run noise; inspect the 3-pass [min-max] spread before treating close ranks as distinct.

### Toolchain Versions

| Language | Compiler & Flags | Version |
| :--- | :--- | :--- |
| **Sweat** | `sweat build --release` | `sweat 1.3.0 (self-hosted, Tase Technologies)` |
| **Koru** | `koruc -OReleaseFast` | `koruc 0.1.7` |
| **H** | `hlc -O3 --no-gc` | `hlc 0.5.6` |
| **HV** | `hvc build` | `hvc 0.1.2` |
| **C** | `gcc -O3 -std=c23 -pthread -lm` | `gcc (GCC) 16.2.0` |
| **Zig** | `zig build-exe -O ReleaseFast` | `0.17.1` |
| **Rust** | `rustc -C opt-level=3` | `rustc 1.101.0 (4fe83d837 2026-12-22)` |
| **C++** | `g++ -O3 -std=c++26 -pthread -lm` | `g++ (GCC) 16.2.0` |
| **Blood** | `blood build --release --opt 3` | `blood 0.0.28 (#de7e0ab5, store vintage #b6a0044a)` |
| **Mach** | `mach build -O --no-debug` | `8.28.2` |
| **Swift** | `swiftc -O` | `Swift version 6.4.4 (swift-6.4.4-RELEASE)` |
| **C3** | `c3c compile -O3 -g0` | `C3 Compiler Version: 0.8.7` |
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
| 1 | Sweat | `0.819x` | `122.2` | `0.815x`–`0.830x` | `0.909x` | `0.597x` | `0.863x` | `0.737x` | 6 | `2.9 ms` | `20.6 KiB` |
| 2 | Koru | `0.908x` | `110.2` | `0.882x`–`0.914x` | `0.964x` | `0.759x` | `0.924x` | `0.855x` | 4 | `8354.5 ms` | `75.7 KiB` |
| 3 | **H (`hlc --no-gc`)** | `0.986x` | `101.4` | `0.981x`–`0.991x` | `0.995x` | `0.958x` | `0.980x` | `0.977x` | 0 | `95.1 ms` | `26.3 KiB` |
| 4 | **HV (`hvc`)** | `0.992x` | `100.8` | `0.984x`–`1.006x` | `0.971x` | `1.059x` | `1.002x` | `1.014x` | 0 | `158.0 ms` | `263.3 KiB` |
| 5 | C | `1.000x` | `100.0` | `1.000x`–`1.000x` | `1.000x` | `1.000x` | `1.000x` | `1.000x` | 0 | `71.5 ms` | `15.8 KiB` |
| 6 | Zig | `1.004x` | `99.6` | `0.998x`–`1.012x` | `1.051x` | `0.876x` | `1.050x` | `0.959x` | 3 | `8304.7 ms` | `3972.9 KiB` |
| 7 | Rust | `1.024x` | `97.6` | `1.023x`–`1.030x` | `1.027x` | `1.017x` | `1.017x` | `1.022x` | 0 | `84.0 ms` | `4503.2 KiB` |
| 8 | C++ | `1.025x` | `97.6` | `1.012x`–`1.030x` | `1.025x` | `1.024x` | `1.013x` | `1.024x` | 1 | `342.1 ms` | `17.6 KiB` |
| 9 | Blood | `1.050x` | `95.2` | `1.048x`–`1.049x` | `1.053x` | `1.042x` | `1.010x` | `1.047x` | 0 | `100.1 ms` | `117.3 KiB` |
| 10 | Mach | `1.084x` | `92.2` | `1.070x`–`1.099x` | `1.086x` | `1.078x` | `1.133x` | `1.082x` | 0 | `147.5 ms` | `82.8 KiB` |
| 11 | Swift | `1.119x` | `89.4` | `1.109x`–`1.129x` | `1.103x` | `1.167x` | `1.064x` | `1.135x` | 0 | `312.4 ms` | `23.8 KiB` |
| 12 | C3 | `1.140x` | `87.7` | `1.135x`–`1.154x` | `1.129x` | `1.174x` | `1.124x` | `1.151x` | 2 | `878.6 ms` | `112.7 KiB` |
| 13 | Nim | `1.218x` | `82.1` | `1.195x`–`1.230x` | `1.287x` | `1.033x` | `1.374x` | `1.153x` | 0 | `282.0 ms` | `74.4 KiB` |
| 14 | D | `1.302x` | `76.8` | `1.299x`–`1.310x` | `1.046x` | `2.518x` | `1.026x` | `1.623x` | 2 | `100.3 ms` | `627.9 KiB` |
| 15 | V | `1.327x` | `75.4` | `1.312x`–`1.341x` | `1.254x` | `1.574x` | `1.243x` | `1.405x` | 0 | `159.1 ms` | `792.8 KiB` |
| 16 | Go | `1.465x` | `68.3` | `1.454x`–`1.462x` | `1.423x` | `1.600x` | `1.428x` | `1.509x` | 0 | `125.2 ms` | `2310.6 KiB` |
| 17 | Dewdrop | `1.616x` | `61.9` | `1.607x`–`1.640x` | `1.801x` | `1.168x` | `1.770x` | `1.450x` | 1 | `13.7 ms` | `166.6 KiB` |
| 18 | Haskell | `1.714x` | `58.3` | `1.696x`–`1.732x` | `1.538x` | `2.376x` | `1.955x` | `1.911x` | 1 | `414.5 ms` | `1387.0 KiB` |
| 19 | Dart | `1.902x` | `52.6` | `1.882x`–`1.925x` | `1.638x` | `2.979x` | `1.951x` | `2.209x` | 0 | `630.7 ms` | `6411.7 KiB` |
| 20 | OCaml | `2.131x` | `46.9` | `2.103x`–`2.144x` | `2.149x` | `2.078x` | `2.534x` | `2.113x` | 0 | `98.2 ms` | `2750.7 KiB` |
| 21 | Kotlin | `2.274x` | `44.0` | `2.228x`–`2.300x` | `1.876x` | `4.048x` | `2.547x` | `2.756x` | 0 | `2299.8 ms` | `5806.2 KiB` |
| 22 | C# | `2.593x` | `38.6` | `2.577x`–`2.610x` | `2.215x` | `4.156x` | `2.558x` | `3.034x` | 0 | `362.7 ms` | `5.5 KiB` |
| 23 | F# | `2.795x` | `35.8` | `2.781x`–`2.791x` | `2.411x` | `4.354x` | `2.776x` | `3.240x` | 0 | `648.7 ms` | `8.5 KiB` |
| 24 | Scala | `2.947x` | `33.9` | `2.916x`–`2.968x` | `2.451x` | `5.125x` | `3.188x` | `3.544x` | 0 | `1154.7 ms` | `7.5 KiB` |
| 25 | Fire | `3.135x` | `31.9` | `3.116x`–`3.140x` | `2.596x` | `5.524x` | `3.825x` | `3.787x` | 0 | `99.4 ms` | `40.2 KiB` |
| 26 | TypeScript | `3.512x` | `28.5` | `3.478x`–`3.533x` | `3.048x` | `5.373x` | `3.636x` | `4.047x` | 0 | `33.9 ms` | `4.0 KiB` |
| 27 | PHP | `7.109x` | `14.1` | `7.070x`–`7.157x` | `7.075x` | `7.213x` | `6.819x` | `7.144x` | 0 | `44.3 ms` | `3.8 KiB` |
| 28 | Elixir | `17.689x` | `5.7` | `17.604x`–`17.740x` | `18.140x` | `16.402x` | `22.189x` | `17.250x` | 0 | `268.3 ms` | `9.3 KiB` |
| 29 | Ruby | `20.674x` | `4.8` | `20.587x`–`20.742x` | `21.759x` | `17.734x` | `26.160x` | `19.644x` | 0 | `5.1 ms` | `2.6 KiB` |

### Peak RSS Memory Footprint Rankings (`3` Interleaved Runs/Cell, Lower Is Better)

| Rank | Language | All 20 vs C | Score (`C=100`) | Small Baseline | Heavy Memory | Median RSS | Max RSS | Lowest in Row |
| ---: | :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | Mach | `0.708x` | `141.3` | `0.664x` | `0.633x` | `4,968 KiB` | `104,464 KiB` | 5 |
| 2 | Sweat | `0.735x` | `136.0` | `0.660x` | `0.683x` | `5,064 KiB` | `106,184 KiB` | 6 |
| 3 | Koru | `0.834x` | `119.9` | `0.765x` | `0.822x` | `5,578 KiB` | `105,696 KiB` | 1 |
| 4 | C3 | `0.907x` | `110.3` | `0.784x` | `0.964x` | `6,442 KiB` | `107,328 KiB` | 1 |
| 5 | **H (`hlc --no-gc`)** | `0.929x` | `107.7` | `0.820x` | `0.969x` | `6,312 KiB` | `107,256 KiB` | 0 |
| 6 | Nim | `0.934x` | `107.1` | `0.910x` | `0.909x` | `5,672 KiB` | `133,004 KiB` | 0 |
| 7 | Fire | `0.963x` | `103.8` | `0.939x` | `1.039x` | `7,176 KiB` | `99,496 KiB` | 3 |
| 8 | Zig | `0.968x` | `103.4` | `0.669x` | `0.849x` | `7,486 KiB` | `105,096 KiB` | 1 |
| 9 | Blood | `0.978x` | `102.2` | `0.931x` | `1.018x` | `6,680 KiB` | `132,116 KiB` | 0 |
| 10 | C | `1.000x` | `100.0` | `1.000x` | `1.000x` | `6,472 KiB` | `107,664 KiB` | 0 |
| 11 | **HV (`hvc`)** | `1.073x` | `93.2` | `1.163x` | `1.057x` | `6,636 KiB` | `107,644 KiB` | 0 |
| 12 | Rust | `1.091x` | `91.6` | `1.118x` | `1.067x` | `7,096 KiB` | `108,312 KiB` | 0 |
| 13 | Dewdrop | `1.142x` | `87.6` | `0.672x` | `0.900x` | `7,796 KiB` | `104,504 KiB` | 3 |
| 14 | D | `1.281x` | `78.1` | `1.267x` | `1.342x` | `7,354 KiB` | `155,760 KiB` | 0 |
| 15 | C++ | `1.409x` | `70.9` | `1.761x` | `1.250x` | `8,030 KiB` | `109,552 KiB` | 0 |
| 16 | V | `1.437x` | `69.6` | `1.490x` | `1.482x` | `8,390 KiB` | `109,744 KiB` | 0 |
| 17 | Go | `2.138x` | `46.8` | `2.679x` | `1.658x` | `13,990 KiB` | `137,340 KiB` | 0 |
| 18 | Haskell | `2.177x` | `45.9` | `2.882x` | `1.511x` | `10,854 KiB` | `115,440 KiB` | 0 |
| 19 | OCaml | `2.384x` | `41.9` | `2.490x` | `1.761x` | `14,324 KiB` | `111,076 KiB` | 0 |
| 20 | Swift | `2.407x` | `41.5` | `3.787x` | `1.899x` | `12,674 KiB` | `116,420 KiB` | 0 |
| 21 | Dart | `2.592x` | `38.6` | `2.953x` | `2.285x` | `12,074 KiB` | `307,676 KiB` | 0 |
| 22 | Ruby | `3.951x` | `25.3` | `7.949x` | `2.436x` | `23,384 KiB` | `186,640 KiB` | 0 |
| 23 | C# | `5.999x` | `16.7` | `12.050x` | `4.181x` | `34,062 KiB` | `162,760 KiB` | 0 |
| 24 | F# | `6.591x` | `15.2` | `13.893x` | `4.382x` | `38,248 KiB` | `165,832 KiB` | 0 |
| 25 | Kotlin | `11.595x` | `8.6` | `21.292x` | `8.822x` | `63,802 KiB` | `414,248 KiB` | 0 |
| 26 | Scala | `13.232x` | `7.6` | `25.710x` | `9.681x` | `75,552 KiB` | `417,016 KiB` | 0 |
| 27 | TypeScript | `20.045x` | `5.0` | `30.047x` | `12.313x` | `89,724 KiB` | `864,216 KiB` | 0 |
| 28 | Elixir | `21.443x` | `4.7` | `34.081x` | `15.828x` | `114,552 KiB` | `771,304 KiB` | 0 |
| 29 | PHP | `23.594x` | `4.2` | `43.190x` | `14.871x` | `128,484 KiB` | `1,158,220 KiB` | 0 |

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
| 20 | C3 | `149` | `0.91x` | `2,742` | `999` | `162` | `114` |
| 21 | Koru | `152` | `0.93x` | `4,065` | `1,455` | `166` | `119` |
| 22 | Zig | `155` | `0.94x` | `3,926` | `1,484` | `167` | `100` |
| 23 | V | `162` | `0.99x` | `2,496` | `829` | `172` | `109` |
| 24 | C | `164` | `1.00x` | `3,962` | `1,614` | `178` | `97` |
| 25 | H | `168` | `1.02x` | `2,556` | `851` | `178` | `110` |
| 26 | HV | `172` | `1.05x` | `2,682` | `947` | `185` | `110` |
| 27 | Dewdrop | `210` | `1.28x` | `4,690` | `1,883` | `231` | `106` |
| 28 | Blood | `225` | `1.37x` | `4,169` | `1,725` | `239` | `107` |
| 29 | Mach | `233` | `1.42x` | `4,820` | `2,101` | `251` | `113` |

### H (`0.5.6 --no-gc`) and HV (`0.1.2`) vs C Breakdown (9-Sample Medians)

| Benchmark | C (`gcc`) | H (`hlc --no-gc`) | H / C | HV (`hvc`) | HV / C | Parity Checksum |
| :--- | ---: | ---: | ---: | ---: | ---: | :--- |
| `01_sieve` | 70.65 ms | **68.00 ms** | `0.96x` | **67.39 ms** | `0.95x` | `RESULT=5761455:17422162` |
| `02_nbody` | 745.35 ms | **752.96 ms** | `1.01x` | **752.13 ms** | `1.01x` | `RESULT=-169031665` |
| `03_matmul` | 17.77 ms | **18.62 ms** | `1.05x` | **19.72 ms** | `1.11x` | `RESULT=26242188:15750000` |
| `04_mandelbrot` | 768.02 ms | **821.30 ms** | `1.07x` | **822.39 ms** | `1.07x` | `RESULT=1594960:14681621457362101993` |
| `05_quicksort` | 89.31 ms | **86.56 ms** | `0.97x` | **88.12 ms** | `0.99x` | `RESULT=1:19606741146561:9231308693830019223:18446737634249660920` |
| `06_sha256` | 290.67 ms | **327.68 ms** | `1.13x` | **333.72 ms** | `1.15x` | `RESULT=52bc53846995fd9be5576e1806b9aa336ed6c8a7ca6dba6ee19ca791617d1a53` |
| `07_hashmap` | 115.72 ms | **118.75 ms** | `1.03x` | **113.79 ms** | `0.98x` | `RESULT=1500000:1500000:5625008250000` |
| `08_binary_trees` | 136.77 ms | **150.16 ms** | `1.10x` | **80.35 ms** | `0.59x` | `RESULT=262143:14592688:131071` |
| `09_json_parse` | 9.51 ms | **9.09 ms** | `0.96x` | **10.18 ms** | `1.07x` | `RESULT=200000:3250000:4999950000:4999950000:66666` |
| `10_dijkstra` | 82.79 ms | **85.10 ms** | `1.03x` | **84.43 ms** | `1.02x` | `RESULT=1301433947 4191` |
| `11_fft` | 82.07 ms | **71.92 ms** | `0.88x` | **72.02 ms** | `0.88x` | `RESULT=3998720:789757` |
| `12_raytrace` | 16.16 ms | **16.07 ms** | `0.99x` | **17.02 ms** | `1.05x` | `RESULT=9817260:12124669:15460613` |
| `13_lz77` | 37.83 ms | **35.77 ms** | `0.95x` | **35.26 ms** | `0.93x` | `RESULT=1843973:6235489784869813101` |
| `14_blake3` | 133.23 ms | **140.29 ms** | `1.05x` | **143.30 ms** | `1.08x` | `RESULT=4ec337e3aad2c0aaa15e0b62f2e7d10c41aba0c3a4fa48f439e41c686e797ca7` |
| `15_regex_nfa` | 379.38 ms | **308.53 ms** | `0.81x` | **320.94 ms** | `0.85x` | `RESULT=99806:12534607399846086761` |
| `16_mt_mandelbrot` | 207.85 ms | **218.21 ms** | `1.05x` | **220.58 ms** | `1.06x` | `RESULT=6380124:1738002543:16431120539883852268` |
| `17_mt_matmul` | 17.95 ms | **13.93 ms** | `0.78x` | **15.42 ms** | `0.86x` | `RESULT=2000000:148533203` |
| `18_mt_raytrace` | 71.40 ms | **67.76 ms** | `0.95x` | **71.69 ms** | `1.00x` | `RESULT=39265129:48494499:61838188` |
| `19_mt_blake3` | 23.07 ms | **24.27 ms** | `1.05x` | **23.84 ms** | `1.03x` | `RESULT=7e55f4b606e0aa92765d4bddc23eedee246c3007f5f09ea69c06433f806f1d2c:4276244280556121230` |
| `20_mt_binary_trees` | 53.91 ms | **53.58 ms** | `0.99x` | **75.83 ms** | `1.41x` | `RESULT=262143:29185376:131071` |

## Reproducing Locally

```bash
git clone https://github.com/hlangdev/hbench.git
cd hbench
make build
./build/hlbench all --warmup 1 --runs 3 --json results.json
python3 scripts/memory_bench.py --runs 3 --no-rebuild --json results/memory_20lang.json
python3 scripts/conciseness.py --json results/conciseness.json
```
