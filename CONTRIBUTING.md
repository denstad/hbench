# Contributing to hbench

`hbench` compares **H** (`.hln`) and **HV** (`.hlv`) against peer languages on identical algorithms, inputs, and deterministic outputs.

Read [METHODOLOGY.md](METHODOLOGY.md) before changing timing behavior or adding a language. Recorded results live in [BENCHMARKS.md](BENCHMARKS.md).

## Build and test

You need `hlc`, a sibling `hllibs` checkout (or `HLLIBS_DIR=/path/to/hllibs`), and Python 3 for the harness tests.

```bash
make build
make test
python3 scripts/run.py --check-only
```

`make build` builds `build/hlbench` and `build/hlbench-gui`. `make test` runs the H unit tests (`tests/`) and Python harness tests. `python3 scripts/run.py --check-only` verifies exact `RESULT=` parity against `benchmarks/expected.json` for installed toolchains.

## Adding a language or workload

- Put workload ports at `benchmarks/<NN_name>/bench.<ext>` implementing the same algorithm, constants, PRNG (`SplitMix64`), and workload size, printing the exact `RESULT=` line expected in `benchmarks/expected.json`.
- Wire compilation and execution in both `scripts/run.py` and `src/runner.hln`, and add chart labels/colors in `scripts/chart.py`, `src/chart.hln`, and `src/levenshtein.hln`.
- Keep **H** benchmarks `@[nogc]` / `--no-gc` unless specifically profiling GC behavior. Keep H in `#E62429`, HV in `#00D4A1`, and each peer language's existing distinct chart color.
- Add or update checks in `tests/runner_test.hln`, `tests/levenshtein_test.hln`, and `tests/test_harness.py`.
- When submitting recorded timings, include the exact warmup count, timed run count, OS/arch, CPU model, and exact compiler versions.

## License

All contributions to `hbench` (`hlangdev/hbench`) are submitted under the [BSD 3-Clause License](LICENSE). By opening a pull request, you confirm your changes are original work (or properly attributed compatible code) that you have the right to submit under the BSD 3-Clause License.

## Pull requests

Say what changed and which commands you ran (and paste parity output if you added or updated a port). Keep the change to the files the task needs. Do not add personal names, home paths, email addresses, or machine names.

Commit messages should say why the change was made, in a sentence or two.

Be nice and respectful.
