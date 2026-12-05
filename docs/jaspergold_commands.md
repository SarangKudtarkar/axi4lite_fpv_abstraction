# JasperGold execution

**Status: these scripts were generated, not executed in JasperGold.** Command options vary by release. Lines marked VERSION-DEPENDENT need checking with `help <command>`.

## Setup
* A licensed Cadence Jasper installation with the FPV App; the coverage step additionally needs the coverage app licence available at your site.
* Put `jg` on PATH or set `JG=/path/to/jg`. The licence server is normally given by `CDS_LIC_FILE` or `LM_LICENSE_FILE` (site specific).
* Optional: `JG_TIME_LIMIT` (default `30m`), `JG_FLAGS` (default `-fpv -batch`).

## Commands
| Task | Make | Direct |
|---|---|---|
| baseline regression | `make formal` | `jg -fpv -batch -tcl jaspergold/run_all.tcl` |
| protocol and reset | `make protocol` | `jg -fpv -batch -tcl jaspergold/run_protocol.tcl` |
| forward progress | `make progress` | `jg -fpv -batch -tcl jaspergold/run_forward_progress.tcl` |
| data integrity | `make integrity` | `jg -fpv -batch -tcl jaspergold/run_data_integrity.tcl` |
| abstractions + spurious CEX | `make abstraction` | `jg -fpv -batch -tcl jaspergold/run_abstraction.tcl` |
| one abstraction | | `jg -fpv -batch -tcl abstraction/02_cutpoint_abstraction/run.tcl` |
| bug injection | `make bugs` (one: `make bugs BUG=08`) | `BUG=08 jg -fpv -batch -tcl jaspergold/run_bug_injection.tcl` |
| coverage and vacuity | `make coverage` | `jg -fpv -batch -tcl jaspergold/run_coverage.tcl` |

`run_all.tcl` is the baseline of the corrected slave. `make all` adds lint, abstractions, bugs and coverage.

Each judged run writes `build/results/<run>.status`; the last line is PASS only if the tool statuses equal the expected ones. Make fails if a status file is missing or not PASS.

## Interactive debug
```tcl
source jaspergold/run_protocol.tcl            ;# in a GUI session (jg -fpv)
source jaspergold/inspect.tcl
show_failures
report -summary
get_property_list -include {status {cex ar_cex}}
get_property_info <property> -list status
visualize -violation -property <property> -new_window
visualize -property <cover> -new_window
show_open                                     ;# undetermined + bounds
```

## Abstraction commands used
| Command | Use | Note |
|---|---|---|
| `stopat <signal>` | cutpoint | |
| `elaborate -bbox_m <module>` | black box | |
| `assume -name n {expr}` / `assert -name n {expr}` | restore / discharge relations | |
| `abstract -counter <sig>` | tool counter abstraction | VERSION-DEPENDENT, mentioned only |
| `check_cov -init/-measure/-report` | coverage app | VERSION- and licence-dependent |
| `get_design_info` | cone listing | VERSION-DEPENDENT |

## Convergence checklist
1. Read the bound reached for undetermined properties; compare with the sequential depth needed.
2. Cover first: an unreachable or very deep cover explains a lot.
3. Try another engine set (`set_engine_mode`, options release dependent) and a longer `set_prove_time_limit`.
4. Split properties; remove unrelated assumptions; prove helper invariants and use them (assume-guarantee).
5. Abstract: symbolic address, cutpoint, counter abstraction. Re-check every CEX for spuriousness.
