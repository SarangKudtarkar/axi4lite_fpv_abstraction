# Counter-Based Abstraction

**Definition.** Replace a counter's exact value by a few classes (here zero / non-zero) with nondeterministic movement between them.

**Motivation.** Deep counters force deep traces: reaching the response needs about LAT cycles.

**Concrete model.** `cnt_top` with an 8-bit counter (LAT=200). **Abstract model.** `+define+CNT_ABSTRACT`.

**Abstraction relation.** alpha(busy=0) = IDLE; alpha(busy=1, cnt=k), 0<=k<LAT = WAIT. Each concrete step is an abstract step with `go = (cnt == LAT-1)`.

**State reduction.** The design counter's 8 flops disappear (the demo monitor `age` remains for comparison).

**Properties and expected.**

| Property | concrete | abstract |
|---|---|---|
| `a_cnt_resp_needs_req` | proven | proven |
| `a_cnt_bounded` | proven (may need the helper) | CEX, spurious |
| `a_cnt_live` | not run | proven only with `am_fair_go` |

**Assumptions.** None for safety; `am_fair_go` for abstract liveness. The fairness is justified by the concrete property that `cnt` reaches LAT-1.

**Benefits.** Short traces, small state. **Limitations.** All timing information is gone. **Unsoundness.** Fairness on `go` assumes the very progress you may have wanted to prove: discharge it on the concrete counter.

**Debugging.** If an abstract CEX needs `go` earlier or later than the counter allows, it is spurious; refine with a counter saturating at the value that matters.

Counters as transaction accounting for the AXI slave are shown in `forward_progress/`.

Run (repository root): `jg -fpv -batch -tcl abstraction/09_counter_based_abstraction/run.tcl`

Proof results stated above are EXPECTED outcomes; confirm them in your tool run.
