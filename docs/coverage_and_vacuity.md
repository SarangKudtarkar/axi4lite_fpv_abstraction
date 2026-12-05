# Coverage and vacuity

## Assertion coverage
| Question | How |
|---|---|
| Activated? | precondition cover of each implication assertion (created by the tool) |
| Succeeded / failed? | `proven` / `cex` status |
| Antecedent unreachable? | precondition or explicit cover `unreachable` |
| Vacuous pass? | proven AND antecedent unreachable |

## Functional coverage (`properties/axi4lite_coverage.sv`)
`c_aw_hs, c_w_hs, c_aw_before_w, c_w_before_aw, c_aw_w_same, c_b_resp, c_b_stall, c_ar_hs, c_r_resp, c_r_stall, c_raw, c_partial_wr, c_simul_rw, c_reset_idle, c_reset_outstanding`

## The vacuity demonstration
```systemverilog
a_vac_naive: assert property (@(posedge ACLK) AWVALID && AWREADY |-> ##[1:5] BVALID);
```
| Run | Assumption | `a_vac_naive` | `c_aw_hs` |
|---|---|---|---|
| `cov_vacuity` | `!AWVALID` | proven (vacuous) | unreachable |
| `cov_naive_real` | legal master | CEX: W can be arbitrarily late | covered |

So the "pass" was worth nothing, and the property was wrong as written. The correct form counts from the edge where both halves are held (`a_resp_after_pair`).

An assertion pass says no trace violates it under the assumptions. If assumptions or design make the antecedent impossible, nothing was checked. Review: covers, precondition covers, assumption conflicts, and proof core / formal coverage.

## Proof coverage
`report -summary`; `get_property_list -include {status proven}` (also `cex`, `undetermined`, `unreachable`); bounds for undetermined properties; `check_cov` for stimuli/checker coverage where licensed (VERSION-DEPENDENT). State-space statistics shown in engine logs differ by release.
