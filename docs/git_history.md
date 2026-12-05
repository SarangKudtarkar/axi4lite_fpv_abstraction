# Git history

## Stages
| # | Commit | Purpose |
|---|---|---|
| 1 | chore: initialize AXI4-Lite FPV repository | ignore rules, generator |
| 2 | feat: add synthesizable AXI4-Lite slave RTL | reference RTL |
| 3 | feat: add AXI4-Lite protocol assertions | environment, protocol, reset, harness, tool helpers |
| 4-11 | feat: add ... demonstration | abstractions 01-08 |
| 12 | feat: add counter-based forward progress verification | counters, liveness, abstraction 09 |
| 13 | feat: add spurious counterexample detection and refinement | CEGAR flow |
| 14 | feat: add symbolic data integrity verification | reference model |
| 15 | test: add AXI4-Lite bug injection scenarios | 31 faults |
| 16 | feat: add JasperGold formal execution scripts | run scripts |
| 17 | feat: add formal coverage and vacuity checks | coverage |
| 18 | docs: add comprehensive FPV abstraction training guide | documentation |
| 19 | build: add Makefile and repository execution workflow | workflow |
| 20 | test: add final repository consistency checks | checks, random sanity test |

## Tags
`v0.1-initial-rtl` (2), `v0.2-protocol-fpv` (3), `v0.3-abstraction` (11; the ninth abstraction arrives in 12), `v0.4-progress-and-integrity` (14), `v0.5-bug-injection` (15), `v1.0-complete` (20).

## Branches
`bug-demo/aw-w-handshake` (bug01), `bug-demo/bvalid-retention` (bug03), `bug-demo/rvalid-retention` (bug04), `bug-demo/wstrb-integrity` (bug08), `bug-demo/read-after-write` (bug22), `bug-demo/response-generation` (bug13). Each changes only the default `DUT_MODULE` in the harness and the RTL file list. `main` keeps the corrected slave. On a bug branch `make protocol`/`make integrity` are expected to report mismatches.

## Commands
```bash
git log --oneline --decorate --graph
git status
git show --stat HEAD
git diff v0.1-initial-rtl..v1.0-complete
git checkout <commit-hash>       # inspect a historical stage (detached HEAD)
git switch main
git tag --list
git diff v0.2-protocol-fpv..v0.3-abstraction -- abstraction    # compare abstraction stages
git switch bug-demo/bvalid-retention && make protocol          # run a demonstration
git switch main                                                # revert the demonstration
git restore --source=main -- properties jaspergold             # discard local experiments
```
Commits record development steps only. They are not evidence that any proof ran or passed.
