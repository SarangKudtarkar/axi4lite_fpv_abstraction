# Counter-Based Forward-Progress Verification

## Counters (`forward_progress_counter.sv`)
| Counter | Increment | Decrement |
|---|---|---|
| `aw_acc`, `w_acc`, `ar_acc` | `aw_fire`, `w_fire`, `ar_fire` | never (modulo wrap) |
| `wr_asm` | write assembled (both halves accepted) | never |
| `b_done`, `r_done` | `b_fire`, `r_fire` | never |
| `aw_out`, `w_out` | `aw_fire`, `w_fire` | `b_fire` |
| `ar_out` | `ar_fire` | `r_fire` |
| `wr_wait`, `rd_wait` | response owed and not VALID | reset to 0 otherwise |

Simultaneous increment and decrement leave an outstanding count unchanged.
Free-running counters may wrap: only their modular difference is used.
Outstanding counters saturate, and `*_out_bound` fails long before saturation, so a wrap can never fake a healthy count.
All counters clear on reset: a transaction cancelled by reset is not owed a response.
Single-outstanding constraint: `aw_out`, `w_out`, `ar_out` <= 1 (asserted, not assumed).

## Bounded vs unbounded
| | Bounded | Unbounded (liveness) |
|---|---|---|
| Claim | BVALID/RVALID within `FP_MAX_LAT` (default 2) cycles of the request handshakes | eventually |
| Kind | safety, finite CEX | liveness, lasso CEX |
| Fairness | none | master eventually supplies the other half and raises READY |
| Defines | default | `+define+FPV_LIVENESS` |

The bound is on **VALID**, which the slave controls. The **handshake** also needs BREADY/RREADY: a master that holds them low for ever makes completion impossible, and no slave can fix that. Run `FP_NO_BREADY_FAIRNESS` to see `a_live_bdone` fail with a lasso that keeps BREADY low.
A bounded proof is not a liveness proof with a different engine: it is a stronger claim about latency, true only because this design has a fixed latency.

## Scenarios
AW before W `c_fp_aw_then_w`; W before AW `c_fp_w_then_aw`; together `c_fp_aw_with_w`; backpressure `c_fp_b_stall`, `c_fp_r_stall`; lost `a_wr_conserve` + `a_wr_bounded`; duplicate `a_no_dup_b/r`; premature or unrequested `a_b_needs_pair`, `a_r_needs_req`.

## Debug examples
* bug16 (W after AW dropped): `a_wr_bounded` fails; in the trace `pair_open=1`, `wr_wait` climbs, BVALID stays 0.
* bug11 (duplicate B): `a_no_dup_b`; BVALID high again in the cycle after `b_fire`.
* bug28 (response counter wraps): `a_bvalid_hold`; BVALID falls with BREADY still low.

## Expected outcomes (confirm in your tool)
Reference slave: all bounded assertions proven, all covers hit; all `a_live_*` proven with fairness; `a_live_bdone` CEX without BREADY fairness.

## Run
`make progress` or `jg -fpv -batch -tcl jaspergold/run_forward_progress.tcl`
