# Spurious Counterexample Detection and Refinement

```mermaid
flowchart LR
  A[Prove on abstract model] -->|CEX| B[Replay stimulus on concrete]
  B -->|bad state reached| C[Genuine bug: fix RTL]
  B -->|not reached| D[Spurious for this trace]
  D --> E[Add the missing relation] --> A
  A -->|proven| F[Transfers to concrete via simulation relation]
```

## Models
| File | State | Free choices |
|---|---|---|
| `concrete_model.sv` | `aw_taken`, `w_taken`, `BVALID` | none |
| `abstract_model.sv` | `cnt` in {0,1,2}, `BVALID` | `ready_aw`, `ready_w`, `go` |
| `refinement_example.sv` | `f_aw`, `f_w`, `BVALID` | same |

## Abstraction relation
Let concrete state c = (a, w, b) and abstract state s = (n, b'). Define R(c, s) iff n = a + w and b' = b.
Over-approximation: initially R holds; for every concrete step c -> c' with inputs i there is a choice (`ready_aw`, `ready_w`, `go`) = (AWREADY, WREADY, commit) and an abstract step s -> s' with the same visible outputs and R(c', s'). `a_sim_abs_*` check exactly this. Hence every concrete trace is an abstract trace, so a safety property proven on the abstract model holds on the concrete one. The converse is false.

## Abstract failure (illustrative trace, not tool output)
| cycle | AWVALID | WVALID | ready_aw | go | cnt | BVALID | seen_aw | seen_w |
|---|---|---|---|---|---|---|---|---|
| 1 | 1 | 0 | 1 | 1 | 0 | 0 | 0 | 0 |
| 2 | 0 | 0 | - | - | 0 | **1** | 1 | 0 |

`a_bvalid_needs_both` fails in cycle 2.

## Concrete replay
Same master stimulus on `sp_concrete` (`sp_replay_top`): `aw_taken` becomes 1, `have_w` stays false, `commit` is 0, BVALID stays 0. `c_replay_aw_accepted` shows the replay really consumed the AW, so the pass is not vacuous. Why impossible: concrete `commit` requires `have_aw && have_w`; the counter cannot express that.

Replaying one trace only dismisses that trace. The stronger statement is `sp3_concrete`: the property is proven on the concrete model, so EVERY abstract CEX to it is spurious.

## Refinement
Split `cnt` into `f_aw`, `f_w` and require both. Refined state still maps onto concrete state (`a_sim_ref_*`), READY and timing remain free, and `a_bvalid_needs_both` is expected proven (`sp5_refined`). Refinement removes behaviour from the abstraction while keeping all concrete behaviour; adding an unjustified assumption instead could remove real behaviour.

## Not every CEX is spurious
With `SP_BUG=1` the concrete model itself answers after AW alone. The identical replay now reaches BVALID (`sp6_genuine`): genuine bug, fix the RTL, do not refine.

| Question | Spurious | Genuine |
|---|---|---|
| Replays on concrete? | no | yes |
| Depends on a free/cut signal doing something the driver cannot? | yes | no |
| Action | refine abstraction | fix RTL or the property |

## Counterexample replay with your own trace
1. `visualize -violation -property <name> -new_window` and note the master inputs per cycle.
2. Edit the `AWVALID/WVALID/BREADY` assigns in `sp_replay_top`.
3. Rerun `sp2_replay`. (Waveform export commands are release dependent.)

Run: `jg -fpv -batch -tcl spurious_counterexample/run.tcl`
