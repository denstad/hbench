# `hbench` — Agent & Contributor Guide

Short guide for contributors and coding agents adding languages, workloads, conciseness ports, memory benchmarks, or harness/site changes to `hbench` and `langbench.org`.

Reference: [METHODOLOGY.md](METHODOLOGY.md) · [CONTRIBUTING.md](CONTRIBUTING.md) · [BENCHMARKS.md](BENCHMARKS.md)

## Core Rules
- **Up-to-date language versions (Hard Rule):** Every language benchmarked in `hbench` must use its current up-to-date stable release compiler/runtime (never outdated distro-frozen toolchains when a newer stable release is available).
- **Active development policy (3-month rule):** Languages that are discontinued or have not received upstream updates in 3 months are automatically removed from the benchmark suite.
- **Output parity first:** Every workload must print the exact deterministic `RESULT=...` line matching `benchmarks/expected.json` (and `conciseness/01_log_report/expected.txt` for conciseness) before timings, Peak RSS, or SLOC scores are recorded.
- **H benchmarks use `--no-gc` / `@[nogc]`:** Speed and memory benchmarks for **H** (`.hln`) use `@[nogc]` / `hlc -O3 --no-gc` only unless specifically profiling GC behavior. Conciseness ports (which do not measure speed or memory) use standard idiomatic `hlc -O2`. Always refer to **H** and **HV** (never `"H-lang"` or `"HV-lang"`).
- **Reproducible reporting:** Record exact warmup count, timed run count, OS/arch, CPU, and exact compiler versions with every published result. Do not hand-edit `results/*.json` with timings or RSS numbers from a different host.
- **Preserve peer language colors:** On charts and site views (`scripts/chart.py`, `src/chart.hln`), keep H in `#E62429`, HV in `#00D4A1`, and retain each peer language's distinct color.
- **Static `README.md`:** Keep `README.md` permanently static (do not add language counts, enumerated language lists, or per-language flag tables to `README.md`). Record workload metadata in `benchmarks/workloads.json` and version history in `CHANGELOG.md`.
- **Hygiene:** Never add personal names, emails, local home paths, hostnames, secrets, or AI meta-commentary to files or commit messages.
- **Auto-deployment:** `langbench.org` auto-deploys from `main` via Cloudflare Workers Builds (`wrangler.jsonc`); `.github/workflows/deploy-site.yml` validates dataset generation and the Astro build on push/PR.

## Build & Verify
Requires `hlc`, a sibling `hllibs` checkout (override with `HLLIBS_DIR=/path/to/hllibs`), and Python 3 for harness tests.

**Linux / macOS / FreeBSD:**
```sh
make build    # builds build/hlbench and build/hlbench-gui
make test     # runs H unit tests (tests/) and Python harness tests
make test-h   # H unit tests only
make test-py  # Python unittest suite only
```

**Windows (PowerShell):**
```powershell
.\scripts\install.ps1 -Local
python -m unittest discover -s tests -p "test_*.py" -v
```

## Running Benchmarks, Memory, Conciseness & Site
```sh
# Timing suite (cold interleaved by default)
python3 scripts/run.py --langs c,cpp,h,hv --warmup 1 --runs 3 --json results.json
python3 scripts/chart.py results.json --out charts/ --theme dark

# Standardized Peak RSS memory benchmark (lower is better; native vfork/wait4 probe)
python3 scripts/memory_bench.py --langs c,h --runs 3 --no-rebuild --json results/memory.json

# Equal-program code conciseness suite (SLOC, non-WS bytes, tokens, anti-golf checks)
python3 scripts/conciseness.py --langs c,h --check-only

# Regenerate langbench.org dataset and verify Astro build
python3 scripts/build_site_data.py
npm --prefix site run build
```
- Keep `--title` short in `scripts/chart.py` so it does not crowd the theme badge.
- Check `scripts/run.py` and `scripts/conciseness.py` staging and permissions when adding a language (e.g., `0700` store dirs for Blood, staged build directories under `build/`).

## Adding a Language
1. Implement all 20 benchmark ports at `benchmarks/<NN_name>/bench.<ext>` matching `benchmarks/expected.json` (same algorithm, constants, and `SplitMix64` PRNG).
2. Implement the equal-program conciseness port at `conciseness/01_log_report/prog.<ext>` following `conciseness/01_log_report/SPEC.md` in clean, idiomatic formatting (no code golfing, lines <= 140 chars, no external packages) matching `conciseness/01_log_report/expected.txt`.
3. Wire build/run/version commands in `scripts/run.py`, `src/runner.hln`, and (if custom comment syntax or staging is needed) `scripts/conciseness.py` and `scripts/memory_bench.py`.
4. Register display label, distinct chart color, metadata, and official verbatim logo in `scripts/chart.py`, `src/chart.hln`, `src/levenshtein.hln`, `scripts/build_site_data.py`, `site/public/logos/`, `site/src/components/LangIcon.astro`, and `THIRD_PARTY_NOTICES.txt`.
5. Update tests in `tests/runner_test.hln`, `tests/levenshtein_test.hln`, and `tests/test_harness.py`, then verify `make test`, `python3 scripts/run.py --langs <id> --check-only`, and `python3 scripts/conciseness.py --langs <id> --check-only`.

## Adding a Workload
1. Place workload files at `benchmarks/<NN_name>/bench.<ext>` producing the exact same `RESULT=` line across all ranked languages.
2. Add the workload metadata entry to `benchmarks/workloads.json` and the expected checksum to `benchmarks/expected.json`.
3. Update `src/levenshtein.hln`, `tests/`, and rebuild `site/` with `python3 scripts/build_site_data.py`.
