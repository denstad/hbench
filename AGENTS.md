# `hbench` — Agent & Contributor Guide

Short guide for contributors and coding agents adding workloads, languages, or chart/harness changes to `hbench`.

Reference: [METHODOLOGY.md](METHODOLOGY.md) · [BENCHMARKS.md](BENCHMARKS.md)

## Core Rules
- **Output parity first:** Every workload must print the exact deterministic `RESULT=...` checksum matching all other languages before timings are recorded.
- **H benchmarks use `--no-gc` / `@[nogc]`:** Benchmark **H** (`.hln`) with `@[nogc]` / `--no-gc` only unless specifically profiling GC behavior. Always refer to **H** and **HV** (never `"H-lang"` or `"HV-lang"`).
- **Reproducible reporting:** Record exact warmup count, timed run count, OS/arch, CPU, and exact compiler versions with every published result.
- **Preserve peer language colors:** On benchmark charts (`scripts/chart.py`, `src/chart.hln`), keep H in `#E62429`, HV in `#00D4A1`, and retain each other language's distinct color.
- **Hygiene:** Keep `README.md` static (record changes in `CHANGELOG.md`). Never add personal names, emails, local home paths, hostnames, secrets, or AI meta-commentary to files or commit messages.

## Build & Verify
Requires `hlc` and a sibling `hllibs` checkout (override with `HLLIBS_DIR=/path/to/hllibs`), plus Python 3 for harness tests.
```sh
make build    # builds build/hlbench and build/hlbench-gui
make test     # runs H unit tests (tests/) and Python harness tests
make test-h   # H unit tests only
make test-py  # Python unittest suite only
```

## Running Benchmarks & Charts
```sh
python3 scripts/run.py --langs c,cpp,h,hv --warmup 1 --runs 3 --json results.json
python3 scripts/chart.py results.json --out charts/ --theme dark
python3 scripts/chart.py results.json --out charts/ --theme cinema
```
- Keep `--title` short in `scripts/chart.py` so it does not crowd the theme badge.
- Check `scripts/run.py` staging and permissions when adding a language (e.g., store/build directories under `build/<lang>_<bench>/`).
- `scripts/run.py` runs in cold mode by default and writes `results.json` keyed by `benchmarks`; `build/hlbench` adds warm/cold mode selection and CSV export.

## Adding a Language or Workload
1. Place workload files at `benchmarks/<NN_name>/bench.<ext>` producing the exact same `RESULT=` line.
2. Wire compilation/execution in both `scripts/run.py` and `src/runner.hln`, plus chart labels/colors in `scripts/chart.py`, `src/chart.hln`, and `src/levenshtein.hln`.
3. Add or update assertions in `tests/runner_test.hln`, `tests/levenshtein_test.hln`, and `tests/test_harness.py`, then run `make test`.
