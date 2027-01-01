# Contributing to hbench & langbench.org

`hbench` is the benchmark suite behind [langbench.org](https://langbench.org). Official published rankings are tested on an **AMD Ryzen 9 7950X on Linux (`x86_64`)** across 3 full interleaved passes. Any programming language can join as long as it follows the same algorithms, deterministic outputs, and measurement rules as every other language in the suite.

Read [METHODOLOGY.md](METHODOLOGY.md) before changing harness timing or submitting a port. Recorded numbers live in [BENCHMARKS.md](BENCHMARKS.md) and `results/`.

## Standardization & Fairness Rules

Every language is judged against the same **C (`gcc -O3 -std=c11 -pthread -lm`)** control on identical work. To keep rankings fair and reproducible, every port must follow these rules:

1. **Full 20/20 coverage for official ranking:** Implement all 20 workloads (`01_sieve` through `20_mt_binary_trees`). Partial ports are not ranked on `langbench.org` because missing slow or fast workloads skews shared averages.
2. **Same algorithm and constants:** Match the reference C implementation's algorithm, iteration counts, input sizes, data structures, and `SplitMix64` PRNG sequence. Do not swap in a different asymptotic algorithm, precompute answers at compile time, memoize across iterations, or skip work.
3. **Exact `RESULT=` checksum parity:** Every workload must print the exact `RESULT=...` line required in `benchmarks/expected.json` to stdout. Any single-digit mismatch fails parity.
4. **Standard release flags only:** Use the compiler or runtime's normal portable release flags (equivalent to `-O3` / `--release`). Do not enable benchmark-specific PGO, custom target-specific hand-tuned assembly, `-ffast-math` / unsafe IEEE-754 relaxations that break parity, or single-benchmark flag overrides.
5. **No hidden C/FFI shortcuts:** Implement each benchmark in the submitted language itself. Do not wrap C libraries (GMP, BLAS, OpenSSL, regex engines, or compiled C helpers) to do the benchmark's core work.
6. **Threading parity on MT workloads (`16`–`20`):** Use the language's standard concurrency mechanism (OS threads, thread pool, or runtime tasks) matching the workload's worker count (`16` workers where specified) and deterministic reduction order.
7. **Transparent memory model:** Document the language's memory management honestly (`Manual`, `GC`, `ARC`, `Arena`, `Ownership`, etc.). For **H**, benchmarks use `@[nogc]` / `--no-gc` unless explicitly profiling the GC itself.
8. **Up-to-date reproducible toolchain setup (Hard Rule):** Every language in `hbench` must be tested on an **up-to-date stable release** of its compiler/runtime. Specify the exact compiler/runtime name, version, install method, and license. Proprietary or closed-source toolchains that cannot be installed and reproduced cleanly on the reference Linux host cannot be ranked.
9. **Active development requirement (3-month rule):** Languages must remain actively maintained. Any language that is no longer developed or has not received upstream updates in **3 months** is automatically removed from the benchmark suite.

## Step-by-Step: Adding a New Language

Pick a short lowercase language ID (for example `nim`, `odin`, `ada`) and standard file extension (`bench.<ext>`):

### 1. Implement all 20 workload ports (plus conciseness port)

Add `benchmarks/<NN_name>/bench.<ext>` for every directory in `benchmarks/`:
- Single-threaded (`01_sieve` through `15_regex_nfa`)
- Multi-threaded (`16_mt_mandelbrot` through `20_mt_binary_trees`)

Also add `conciseness/01_log_report/prog.<ext>` following [`conciseness/01_log_report/SPEC.md`](conciseness/01_log_report/SPEC.md) in clean, idiomatic formatting (no golfing) matching `conciseness/01_log_report/expected.txt`.

Use the C implementation (`benchmarks/<NN_name>/bench.c` and `conciseness/01_log_report/prog.c`) as the reference for constants, loop bounds, PRNG state, and `RESULT=` formatting.

### 2. Wire compilation and execution in the harness

Update both runners so the CLI and GUI stay in sync:
- `scripts/run.py`: Add the language ID, display name, file extension, compiler/runtime version probe, release build command, and run command.
- `src/runner.hln`: Add the matching build, run, and version-probe entries for `build/hlbench` and `build/hlbench-gui`.
- `scripts/chart.py`, `src/chart.hln`, and `src/levenshtein.hln`: Register the display label and a distinct chart color (preserve H `#E62429`, HV `#00D4A1`, and existing peer colors).

### 3. Register metadata and official logo for `langbench.org`

- `scripts/build_site_data.py`: Add the language entry (`name`, `ext`, `color`, `tier`, `flags`, `memory`, `note`).
- `site/public/logos/<id>.<svg|png>` & `site/src/components/LangIcon.astro`: Add the language's official verbatim logo file (SVG preferred, or crisp PNG) and document its owner, source URL, and license in [THIRD_PARTY_NOTICES.txt](THIRD_PARTY_NOTICES.txt).
- When opening a language request or submission issue on GitHub, use the standardized **[Add a Language](.github/ISSUE_TEMPLATE/add-language.yml)** issue form so all compiler, install, flag, memory/threading, logo, and parity fields are filled out consistently.

### 4. Add tests and verify parity locally (Linux, macOS, FreeBSD & Windows)

You need `hlc`, a sibling `hllibs` checkout (or `HLLIBS_DIR=/path/to/hllibs`), Python 3, and the compiler/runtime for the language you are adding.

**Linux / macOS / FreeBSD:**

```bash
make build
make test
python3 scripts/run.py --langs <id> --check-only
python3 scripts/conciseness.py --langs <id> --check-only
python3 scripts/memory_bench.py --langs <id> --runs 1 --only 01_sieve
```

**Windows (PowerShell):**

```powershell
# Install or build hbench locally (auto-installs hlc if missing unless -Offline is set)
.\scripts\install.ps1 -Local

# Run Python harness tests and verify parity for your language
python -m unittest discover -s tests -p "test_*.py" -v
python scripts/run.py --langs <id> --check-only
python scripts/conciseness.py --langs <id> --check-only
```

- `make build` (or `.\scripts\install.ps1 -Local` on Windows) builds `hlbench` and `hlbench-gui`.
- `make test` runs the H unit tests (`tests/`) and Python harness tests (`tests/test_harness.py`). Add or update unit checks in `tests/runner_test.hln`, `tests/levenshtein_test.hln`, and `tests/test_harness.py` when adding a language.
- `python3 scripts/run.py --langs <id> --check-only` verifies `20/20` exact `RESULT=` parity against `benchmarks/expected.json`.
- `python3 scripts/conciseness.py --langs <id> --check-only` verifies exact byte-for-byte parity and reports SLOC, non-whitespace bytes, tokens, and anti-golf warnings.
- Official memory benchmarks (`scripts/memory_bench.py`) use Linux `os.wait4()` `ru_maxrss` and are re-measured together on the reference Linux host alongside the 3-pass timing runs.

You can also double-check output lines in the browser at [langbench.org/submit/](https://langbench.org/submit/) using the H WebAssembly parity checker.

### 5. Official re-measurement & ranking update

To keep hardware and OS noise identical across every ranked language, official numbers published on `langbench.org` are re-measured together on the reference machine (`AMD Ryzen 9 7950X`, `linux x86_64`) across **3 full interleaved passes** (`1` warmup + `3` timed cold runs per pass = `9` timed samples per cell) alongside `C (gcc -O3)` and all other ranked languages.

Do not hand-edit `results/3pass_20lang.json` or `site/src/data/benchmarks.json` with timings from a different machine. If you include local timings in your PR description, list your exact CPU, OS/arch, warmup/run counts, and exact compiler versions.

## Adding a New Workload

New workloads must be deterministic, CPU- or memory-bound, run in roughly 10–500 ms in C (`gcc -O3`), print a single exact `RESULT=...` verification line, and include working ports for the existing ranked languages (or be coordinated in an issue first so all languages stay at 100% coverage).

## License & PR Hygiene

- All contributions to `hbench` (`hlangdev/hbench`) are submitted under the [BSD 3-Clause License](LICENSE). By opening a pull request, you confirm your changes are original work (or properly attributed compatible code) that you have the right to submit under the BSD 3-Clause License.
- **Signed commits required:** All pull request commits must carry a GitHub-verified commit signature (SSH or GPG).
- Keep pull requests focused on the files needed for your change.
- Include the exact commands you ran, your compiler/runtime version, and your `20/20` `--check-only` parity output in the PR description.
- Never include personal names, home directory paths, email addresses, machine hostnames, secrets, or generated scratch files in code, configs, or commit messages.

Be clear, direct, and respectful.
