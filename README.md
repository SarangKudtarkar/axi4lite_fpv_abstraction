# AXI4-Lite FPV Abstraction Training (JasperGold)

> **Proof status.** The generator writes files. It does not run JasperGold. Every proof outcome in this repository is an EXPECTED result until your own tool run produces `build/results/*.status`.

## 1. Project overview
A single-outstanding AXI4-Lite slave with protocol, reset, progress, data-integrity and coverage properties, nine abstraction demonstrations, a spurious-counterexample refinement flow and 31 injected bugs.

## 2. Learning objectives
Write sound environments; choose abstractions and state their direction (over/under-approximation); tell spurious from genuine counterexamples; use counters and symbolic data; detect vacuity.

## 3. Prerequisites
SystemVerilog, SVA basics, bash, git, make. JasperGold FPV for proofs. Optional: Verilator 5 (lint, random sanity test), tclsh.

## 4. JasperGold installation and setup
Installation is site specific (Cadence installer and licence). Ensure `jg` is on PATH or set `JG=`, and the licence variable your site uses (`CDS_LIC_FILE` / `LM_LICENSE_FILE`). See `docs/jaspergold_commands.md`.

```bash
make help
make lint        # open-source syntax check only
make formal      # JasperGold baseline
make all         # everything
```

Suggested learning order: RTL, `make protocol`, `make bugs BUG=03`, abstractions 01-08, `make progress`, spurious flow, `make integrity`, `make coverage`, `make all`, `scripts/check_repo.sh --final`.

## 5. Repository architecture
```mermaid
flowchart TB
  M[free master inputs] --> H[properties/axi4lite_fpv_top.sv]
  H --> D[DUT: rtl/ or bugs/]
  ENV[master assumptions] --- H
  CHK[bound checkers: protocol, reset, progress, data, coverage] --- H
  J[jaspergold/*.tcl] --> H
  J --> R[build/results/*.status]
```
| Directory | Content |
|---|---|
| `rtl/` | reference, memory-backed and bug-injection RTL |
| `properties/` | harness, assumptions, assertions, covers |
| `abstraction/` | nine demos, each with models, `run.tcl`, README |
| `forward_progress/`, `spurious_counterexample/`, `data_integrity/` | major demonstrations |
| `bugs/` | 31 variants and manifest |
| `jaspergold/`, `scripts/`, `sim_sanity/` | execution |
| `docs/`, `expected_results/` | reading material |

## 6. AXI4-Lite protocol


| Channel | Master drives | Slave drives | Fire |
|---|---|---|---|
| AW | AWVALID, AWADDR | AWREADY | `aw_fire` |
| W | WVALID, WDATA, WSTRB | WREADY | `w_fire` |
| B | BREADY | BVALID, BRESP | `b_fire` |
| AR | ARVALID, ARADDR | ARREADY | `ar_fire` |
| R | RREADY | RVALID, RDATA, RRESP | `r_fire` |

Rules checked:
1. Once VALID is high it stays high, with stable payload, until the handshake.
2. A source must not wait for READY before raising VALID; READY may wait for VALID.
3. AW and W are independent: any order, or the same cycle.
4. BVALID only after both the AW and W handshakes; RVALID only after the AR handshake.
5. VALIDs are low during reset.
6. AXI4-Lite has no bursts, no IDs, and no EXOKAY. Responses: OKAY 00, SLVERR 10, DECERR 11.

```mermaid
sequenceDiagram
  participant M as Master
  participant S as Slave
  M->>S: W (data first is legal)
  M->>S: AW
  S-->>M: B (held until BREADY)
  M->>S: AR
  S-->>M: R (held until RREADY)
```

Design contract of this slave, stricter than AXI: single outstanding per direction; READY low in reset; response VALID one cycle after the last request handshake; SLVERR for word index >= NUM_REGS.
Not implemented: AWPROT/ARPROT.

## 7. RTL architecture
```mermaid
flowchart LR
  AW --> BUF[aw_pend / w_pend buffers]
  W --> BUF
  BUF --> DEC[write decoder] --> RB[register bank]
  BUF --> B[BVALID / BRESP]
  AR --> RDEC[read decoder] --> RB
  RB --> R[RVALID / RDATA / RRESP]
```
`axi4lite_slave_if` (channels), `axi4lite_addr_decoder`, `axi4lite_regbank` or `axi4lite_ram`. **Single outstanding** write and read. Asynchronous reset clears all transaction state and registers (not the RAM). `NUM_REGS` is configurable on the RTL; the checkers and harness assume the default 4 (change their `NUM_REGS` too).

## 8. FPV methodology
1. Environment first: only master rules are assumed. 2. Covers before trusting proofs. 3. Safety, then progress. 4. Abstract only when needed, and record the direction. 5. Triage every counterexample. 6. Inject bugs to show the checkers can fail.

## 9. Cone of Influence (COI) Reduction

Implementation: `abstraction/01_coi_reduction/`.

**Definition.** Only the logic that can affect a property's signals (transitive fan-in, including assumptions) needs to be in its proof.

**Motivation.** Unrelated counters, LFSRs and data paths inflate the nominal state space.

**Concrete model.** `rtl/axi4lite_slave_good.sv` plus 96 bits of noise state (`coi_noise`).

**Abstract model.** None to write: JasperGold applies COI automatically. The demo makes the cone visible.

**Properties.** `a_coi_bresp` (write response), `a_coi_rresp` (read response), `a_coi_reg0_update` (register update), `a_coi_lfsr_nonzero` (noise only).

**Assumptions.** The master assumptions of the harness. Assumptions that mention a signal pull that signal's logic into the cone.

**Expected.** All proven. The AXI property cones exclude `cycle_cnt`, `lfsr`; the LFSR property cone excludes the slave.

**Benefits.** Exact (sound and complete), free, automatic.

**Limitations.** Does not shrink logic that is structurally connected but functionally irrelevant (e.g. 32-bit WDATA in `a_coi_reg0_update`).

**Unsoundness.** None for the reduction itself. A hand-made "COI" done with stopat or black boxes is NOT COI and can add behaviour.

**Debugging / complexity comparison.** Compare per property: flop count in the cone, engine, runtime, trace bound reached. Do not quote a speed-up you did not measure. If an unexpected flop is in a cone, trace it in the schematic/driver view; a wide assumption is the usual cause.

Run (repository root): `jg -fpv -batch -tcl abstraction/01_coi_reduction/run.tcl`

Proof results stated above are EXPECTED outcomes; confirm them in your tool run.

## 10. Cutpoint Abstraction

Implementation: `abstraction/02_cutpoint_abstraction/`.

**Definition.** Disconnect a signal from its driver and let it take any value in any cycle.

**Motivation.** Remove the logic behind the signal (decoder, register bank, wide arithmetic) while proving control behaviour.

**Concrete model.** The reference slave. **Abstract configuration.** `stopat u_dut.u_if.rd_data` (register bank / response boundary) and `stopat u_dut.u_if.wr_hit` (decoder / response boundary). The AXI interface / decoder boundary can be cut the same way at `u_dut.u_if.wr_addr`.

**Cutpoint signals and contracts.**

| Cutpoint | Free behaviour introduced | Restoring relation | Discharged by |
|---|---|---|---|
| `rd_data` | any read data | empty register 0 reads 0 | `a_g_rd0` |
| `wr_hit` | decode flips randomly | `wr_hit == (index < 4)` | `a_g_dec` |

**Properties and expected results.**

| Run | `a_cp_read_latency` | `a_cp_unwritten_reads_zero` | `a_cp_bresp_decode` |
|---|---|---|---|
| concrete | proven | proven | proven |
| cut, unconstrained | proven | CEX (spurious) | CEX (spurious) |
| cut + relations | proven | proven | proven |

**Assumptions.** Master assumptions; in run 3 the two restoring relations, each proven as an assertion in run 4. Never assume a relation you have not proven or justified.

**Benefits.** Large cone reduction; over-approximation, so a safety PROOF on the cut design holds on the original (provided the added assumptions are true of the original).

**Limitations.** Counterexamples may be spurious. Covers reached on a cut design may be unreachable in the real one. Liveness results need extra care.

**Unsoundness.** Only through the restoring assumptions: a wrong or circular assumption removes real behaviour.

**Debugging.** In the CEX, plot the cut signal and what its removed driver would have produced. If they differ, add the weakest relation that excludes that difference, prove it, rerun.

Run (repository root): `jg -fpv -batch -tcl abstraction/02_cutpoint_abstraction/run.tcl`

Proof results stated above are EXPECTED outcomes; confirm them in your tool run.

## 11. Black-Box Abstraction

Implementation: `abstraction/03_blackbox_abstraction/`.

**Definition.** Remove a module's implementation. Its outputs become free unless a behavioural model or constraints replace it.

**Motivation.** Large register files, RAMs and third-party IP dominate state count.

**Concrete model.** `axi4lite_regbank`. **Abstract models.** (a) `elaborate -bbox_m axi4lite_regbank`; (b) `axi4lite_regbank_abstract`, one symbolic register kept exactly.

**Properties and expected results.**

| Property | black box | behavioural model |
|---|---|---|
| `a_bb_rvalid_after_ar` (interface only) | proven | proven |
| `a_bb_reset_value` (needs storage) | CEX, cannot be concluded | proven |

**Why arbitrary outputs mislead.** The CEX shows non-zero read data from a bank that was never written: impossible in the real design. In the other direction, a cover such as "read returns 0xDEADBEEF without a write" becomes reachable and means nothing. And any assumption added on black-box outputs to silence the CEX can hide a real bug inside the box, which is now verified by nobody.

**Assumptions.** `sym_addr` and `tracked_idx` stable and equal (model b).

**Benefits.** State removed entirely (4x32 flops to 32 here; far more for real memories).

**Limitations.** The box itself needs its own verification. The behavioural model must be shown to over-approximate the real block for the tracked behaviour.

**Unsoundness.** A behavioural model that is more restrictive than the RTL (e.g. cannot ever corrupt other registers when the property depends on that) gives false proofs.

**Debugging.** On a CEX, check whether the offending value originates at a box output. If yes, replay on the concrete design before blaming the DUT.

Run (repository root): `jg -fpv -batch -tcl abstraction/03_blackbox_abstraction/run.tcl`

Proof results stated above are EXPECTED outcomes; confirm them in your tool run.

## 12. Memory Abstraction

Implementation: `abstraction/04_memory_abstraction/`.

**Definition.** Replace a large array with a smaller or partial model that keeps the relations data proofs need.

**Motivation.** 256x32 bits is 8192 state bits; the data property concerns one word.

**Concrete model.** `axi4lite_slave_memory` with `axi4lite_ram`.

**Abstract models.** (a) reduced depth, `MEM_DEPTH=4`; (b) `axi4lite_ram_symbolic`: one word at a symbolic index, others arbitrary.

**Properties.** `a_mem_raw` per byte lane (read-after-write, partial write); covers for partial write, full read, same-cycle read/write (old value defined), uninitialised read.

**Memory initialisation.** The RAM is not reset. The reference marks bytes `known` once written since reset and compares only those. After a mid-run reset the reference forgets (conservative) although the RAM retains data.

**Assumptions.** `sym_addr` stable, aligned, in range; `tracked_idx` equal to it.

**Expected.** runs a and b: `a_mem_raw` proven, covers hit. Run c: `a_mem_uninit_is_zero` CEX (the expectation is wrong, not the DUT).

**Benefits.** (b) is independent of depth in state bits (the address logic still scales logarithmically).

**Limitations.** (a) cannot find bugs that need more words or high address bits (aliasing at word 128). (b) proves single-address properties only; ordering between two addresses needs two tracked words.

**Unsoundness.** (a) is an UNDER-approximation of the address space: it is not a proof for depth 256 without a separate argument (parametric symmetry, checked decoder). (b) over-approximates, so its safety proofs transfer, given the single-address property form.

**Debugging.** Confirm `tracked_idx == sym_addr` in the trace; a mismatch means the connecting assumption is missing and the CEX is spurious.

Run (repository root): `jg -fpv -batch -tcl abstraction/04_memory_abstraction/run.tcl`

Proof results stated above are EXPECTED outcomes; confirm them in your tool run.

## 13. Data Abstraction

Implementation: `abstraction/05_data_abstraction/`.

**Definition.** Replace exact values by classes (zero, all ones, other; non-zero is the union of the last two).

**Motivation.** Control behaviour rarely depends on all 2^32 data values.

**Concrete model.** The slave's 32-bit data path. **Abstract model.** `data_class_model`: a 3-bit set of possible classes for register 0.

**Property.** `a_da_class_sound`: the class of the read data is within the predicted set.

**Assumptions.** Run a: none beyond the protocol. Run b restricts WDATA to three representatives; that is a CONSTRAINT (under-approximation), not an abstraction.

**Expected.** Proven in both; covers hit, including `c_da_precision_lost` (partial write makes the abstract value uninformative).

| Property | Data abstraction OK? |
|---|---|
| handshake, response retention, ordering | yes |
| reset value is zero | yes |
| zero strobe leaves value class unchanged | yes |
| byte-lane steering, WSTRB correctness | **no** - needs exact bits |
| read returns exactly the written word | **no** - use symbolic data (`data_integrity/`) |
| address decode | **no** |

**Benefits.** Small domain, readable counterexamples.

**Limitations.** Swapping two "other" values, reversing byte lanes, or returning the wrong register with the same class all pass.

**Unsoundness.** The set-valued model is sound but weak. Restricting inputs (run b) can hide data-dependent bugs entirely.

**Debugging.** If `a_da_class_sound` fails, compare `exp_set` with the concrete bytes; if the set is too small for a legal partial write, the transfer function is wrong.

Run (repository root): `jg -fpv -batch -tcl abstraction/05_data_abstraction/run.tcl`

Proof results stated above are EXPECTED outcomes; confirm them in your tool run.

## 14. FSM Abstraction

Implementation: `abstraction/06_fsm_abstraction/`.

**Definition.** Merge states into groups and drop states a property cannot observe.

**Motivation.** Fewer states and simpler transition properties.

**Concrete model.** `wr_fsm_concrete` (IDLE, HAVE_AW, HAVE_W, RESP). **Abstract model.** IDLE, COLLECT, RESP.

```mermaid
stateDiagram-v2
  IDLE --> HAVE_AW: AW only
  IDLE --> HAVE_W: W only
  IDLE --> RESP: AW and W
  HAVE_AW --> RESP: W
  HAVE_W --> RESP: AW
  RESP --> IDLE: B handshake
  HAVE_AW --> HAVE_W: FSM_BUG (illegal)
```

**Properties.** Legal-transition preservation at both levels; illegal-transition detection at concrete level.

**Assumptions.** Responses only in RESP; no new request in RESP; no second W in HAVE_W.

**Removal of irrelevant states.** For a property about B-channel retention only RESP vs not-RESP matters; the read FSM is irrelevant and falls out of the cone.

**Expected.** Run a: all proven. Run b (`FSM_BUG`): `a_abs_*` still proven, `a_con_have_aw` CEX.

**Benefits.** Compact reachable-state argument.

**Limitations / unsoundness.** Any violation between two states of the same group is invisible. Group only states whose differences the property cannot distinguish, and keep a concrete-level check for intra-group arcs.

**Debugging.** Plot `state` and the grouped `a` together; an abstract stutter with a concrete change is where hidden bugs live.

Run (repository root): `jg -fpv -batch -tcl abstraction/06_fsm_abstraction/run.tcl`

Proof results stated above are EXPECTED outcomes; confirm them in your tool run.

## 15. Environment Abstraction

Implementation: `abstraction/07_environment_abstraction/`.

**Definition.** Model the AXI master as the set of all behaviours satisfying assumptions.

**Motivation.** Replaces a master implementation with a more general one.

**Assumptions** (module `axi4lite_master_assumptions`, nothing else assumes anything):

| Assumption | Meaning |
|---|---|
| `am_aw_hold`, `am_w_hold`, `am_ar_hold` | VALID retention and payload stability under backpressure |
| `am_reset_quiet` | VALIDs low in reset |

Legal sequencing: AXI4-Lite lets AW and W arrive in any order and the slave back-pressures further requests, so no sequencing assumption is needed. **Assertions** live in separate modules and constrain nothing.

**Concrete model.** Any specific master. **Abstract model.** The free inputs plus the four assumptions.

**Over-constraint demonstration.**

| Run | `a_bvalid_hold` on bug03 | `c_env_b_backpressure` |
|---|---|---|
| legal environment | CEX (bug found) | covered |
| `OVERCONSTRAIN_BREADY` | proven (**false confidence**) | unreachable |

Also try `OVERCONSTRAIN_AWW` with `bugs/bug02_aw_w_ordering.sv`: the ordering bug disappears and `c_env_aw_before_w` becomes unreachable.

**Benefits.** Exhaustive master behaviour. **Limitations.** Assumptions are unverified here; prove them as assertions on the real master or at integration.

**Unsoundness.** Over-constraint hides bugs; under-constraint gives false failures.

**Debugging.** For a false failure find the illegal master behaviour in the CEX and add the narrowest assumption citing the protocol rule. After every new assumption rerun covers and conflict/vacuity analysis.

Run (repository root): `jg -fpv -batch -tcl abstraction/07_environment_abstraction/run.tcl`

Proof results stated above are EXPECTED outcomes; confirm them in your tool run.

## 16. Transaction-Level Abstraction

Implementation: `abstraction/08_transaction_abstraction/`.

**Definition.** Reason about accepted and completed transactions instead of per-cycle channel signals.

**Motivation.** Shorter, intent-level properties that survive pipeline changes.

**Concrete model.** Cycle-level channels checked by `u_proto`. **Abstract model.** `txn_abstraction` (four events).

**Properties.** Completion only for an open transaction; at most one open per direction.

**Assumptions.** Master assumptions.

**Expected.** Reference: all proven. bug03: `a_bvalid_hold` (cycle level) CEX immediately; transaction-level ordering stays proven; `a_txn_wr_single` fails only later, when a second write is accepted while the lost one is still open (a longer trace pointing at the wrong place).

| Bug class | Visible at transaction level? |
|---|---|
| BVALID/RVALID dropped before READY | not at the faulty cycle; only indirectly if another request follows |
| payload glitch during backpressure, restored before handshake | no |
| response that never arrives | no, unless a progress property is added |
| response with no request, duplicate completion | yes |

**Benefits.** Small monitors, easy review. **Limitations.** Blind to timing and handshake legality.

**Unsoundness.** Concluding "protocol verified" from transaction-level proofs is wrong; they are a different, weaker specification.

**Debugging.** On a transaction-level CEX, step down to the channel signals at the cycle of the offending event.

Run (repository root): `jg -fpv -batch -tcl abstraction/08_transaction_abstraction/run.tcl`

Proof results stated above are EXPECTED outcomes; confirm them in your tool run.

## 17. Counter-Based Abstraction

Implementation: `abstraction/09_counter_based_abstraction/`.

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

## 18. Forward-progress verification


### Counters (`forward_progress_counter.sv`)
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

### Bounded vs unbounded
| | Bounded | Unbounded (liveness) |
|---|---|---|
| Claim | BVALID/RVALID within `FP_MAX_LAT` (default 2) cycles of the request handshakes | eventually |
| Kind | safety, finite CEX | liveness, lasso CEX |
| Fairness | none | master eventually supplies the other half and raises READY |
| Defines | default | `+define+FPV_LIVENESS` |

The bound is on **VALID**, which the slave controls. The **handshake** also needs BREADY/RREADY: a master that holds them low for ever makes completion impossible, and no slave can fix that. Run `FP_NO_BREADY_FAIRNESS` to see `a_live_bdone` fail with a lasso that keeps BREADY low.
A bounded proof is not a liveness proof with a different engine: it is a stronger claim about latency, true only because this design has a fixed latency.

### Scenarios
AW before W `c_fp_aw_then_w`; W before AW `c_fp_w_then_aw`; together `c_fp_aw_with_w`; backpressure `c_fp_b_stall`, `c_fp_r_stall`; lost `a_wr_conserve` + `a_wr_bounded`; duplicate `a_no_dup_b/r`; premature or unrequested `a_b_needs_pair`, `a_r_needs_req`.

### Debug examples
* bug16 (W after AW dropped): `a_wr_bounded` fails; in the trace `pair_open=1`, `wr_wait` climbs, BVALID stays 0.
* bug11 (duplicate B): `a_no_dup_b`; BVALID high again in the cycle after `b_fire`.
* bug28 (response counter wraps): `a_bvalid_hold`; BVALID falls with BREADY still low.

### Expected outcomes (confirm in your tool)
Reference slave: all bounded assertions proven, all covers hit; all `a_live_*` proven with fairness; `a_live_bdone` CEX without BREADY fairness.

## 19. Spurious counterexample detection
The abstract write channel remembers only how many halves arrived, so it can respond after AW alone. Full flow below and in `spurious_counterexample/README.md`.

## 20. Counterexample replay
`sp_replay_top` drives the concrete model with the abstract trace's master stimulus and checks that the bad state is not reached, with a cover proving the stimulus was consumed.

## 21. Abstraction refinement

```mermaid
flowchart LR
  A[Prove on abstract model] -->|CEX| B[Replay stimulus on concrete]
  B -->|bad state reached| C[Genuine bug: fix RTL]
  B -->|not reached| D[Spurious for this trace]
  D --> E[Add the missing relation] --> A
  A -->|proven| F[Transfers to concrete via simulation relation]
```

### Models
| File | State | Free choices |
|---|---|---|
| `concrete_model.sv` | `aw_taken`, `w_taken`, `BVALID` | none |
| `abstract_model.sv` | `cnt` in {0,1,2}, `BVALID` | `ready_aw`, `ready_w`, `go` |
| `refinement_example.sv` | `f_aw`, `f_w`, `BVALID` | same |

### Abstraction relation
Let concrete state c = (a, w, b) and abstract state s = (n, b'). Define R(c, s) iff n = a + w and b' = b.
Over-approximation: initially R holds; for every concrete step c -> c' with inputs i there is a choice (`ready_aw`, `ready_w`, `go`) = (AWREADY, WREADY, commit) and an abstract step s -> s' with the same visible outputs and R(c', s'). `a_sim_abs_*` check exactly this. Hence every concrete trace is an abstract trace, so a safety property proven on the abstract model holds on the concrete one. The converse is false.

### Abstract failure (illustrative trace, not tool output)
| cycle | AWVALID | WVALID | ready_aw | go | cnt | BVALID | seen_aw | seen_w |
|---|---|---|---|---|---|---|---|---|
| 1 | 1 | 0 | 1 | 1 | 0 | 0 | 0 | 0 |
| 2 | 0 | 0 | - | - | 0 | **1** | 1 | 0 |

`a_bvalid_needs_both` fails in cycle 2.

### Concrete replay
Same master stimulus on `sp_concrete` (`sp_replay_top`): `aw_taken` becomes 1, `have_w` stays false, `commit` is 0, BVALID stays 0. `c_replay_aw_accepted` shows the replay really consumed the AW, so the pass is not vacuous. Why impossible: concrete `commit` requires `have_aw && have_w`; the counter cannot express that.

Replaying one trace only dismisses that trace. The stronger statement is `sp3_concrete`: the property is proven on the concrete model, so EVERY abstract CEX to it is spurious.

### Refinement
Split `cnt` into `f_aw`, `f_w` and require both. Refined state still maps onto concrete state (`a_sim_ref_*`), READY and timing remain free, and `a_bvalid_needs_both` is expected proven (`sp5_refined`). Refinement removes behaviour from the abstraction while keeping all concrete behaviour; adding an unjustified assumption instead could remove real behaviour.

### Not every CEX is spurious
With `SP_BUG=1` the concrete model itself answers after AW alone. The identical replay now reaches BVALID (`sp6_genuine`): genuine bug, fix the RTL, do not refine.

| Question | Spurious | Genuine |
|---|---|---|
| Replays on concrete? | no | yes |
| Depends on a free/cut signal doing something the driver cannot? | yes | no |
| Action | refine abstraction | fix RTL or the property |

### Counterexample replay with your own trace
1. `visualize -violation -property <name> -new_window` and note the master inputs per cycle.
2. Edit the `AWVALID/WVALID/BREADY` assigns in `sp_replay_top`.
3. Rerun `sp2_replay`. (Waveform export commands are release dependent.)

Run: `jg -fpv -batch -tcl spurious_counterexample/run.tcl`

## 22. Symbolic data integrity


**Symbolic address.** `sym_addr` is a free input held stable (`am_sym_stable`) and restricted to a legal word (`am_sym_legal`). One proof covers every register.

**Symbolic data and strobes.** AWADDR, WDATA, WSTRB, ARADDR are unconstrained, so the tool explores all values at once.

**Reference model** (`symbolic_data_model.sv`): built only from handshakes and master payloads.

```systemverilog
for (int i = 0; i < 4; i++)
  if (WSTRB[i]) expected_data[i*8 +: 8] = WDATA[i*8 +: 8];
```

**Sampling.** The model updates on the same edge as the design contract (second of AW/W accepted). An AR on that edge samples the OLD value. The contract is stricter than AXI, which only orders a read after a write once the B handshake has happened; relax `exp_rdata` if your design commits later.

**End to end.** Expected data comes from what the master sent; the comparison is with what the master receives. Never feed DUT outputs into the model.

| Case | Cover |
|---|---|
| full word | `c_strb_full` |
| partial | `c_strb_partial` |
| single byte | `c_strb_single` |
| multiple bytes | `c_strb_multi` |
| zero strobe | `c_strb_zero` |
| read after write | `c_sym_raw` |
| different address in between | `c_sym_other_addr` |
| read under backpressure | `c_sym_read_stalled` |

Response codes for all addresses: `properties/axi4lite_data_integrity.sv`.

**Expected** (reference slave): all assertions proven, all covers hit. bug08/21 fail `a_sym_rdata` / `g_lane[*].a_lane`.

Run: `jg -fpv -batch -tcl jaspergold/run_data_integrity.tcl`

## 23. AXI4-Lite bug scenarios

| Bug | File | Fault | Assertion | Abstraction visibility |
|---|---|---|---|---|
| 01 | `bugs/bug01_aw_w_handshake.sv` | Incorrect AWREADY: stays high while an address is pending | `a_aw_single` | visible: protocol, counters |
| 02 | `bugs/bug02_aw_w_ordering.sv` | Assumes AW and W arrive together | `a_wr_bounded` | hidden by over-constraint AWVALID==WVALID |
| 03 | `bugs/bug03_bvalid_not_held.sv` | BVALID deasserted before BREADY | `a_bvalid_hold` | hidden at transaction level and by BREADY over-constraint |
| 04 | `bugs/bug04_rvalid_not_held.sv` | RVALID deasserted before RREADY | `a_rvalid_hold` | hidden at transaction level |
| 05 | `bugs/bug05_read_write_address_mismatch.sv` | Incorrect address decoding between write and read | `a_sym_rdata` | needs exact data and address; data classes may miss it |
| 06 | `bugs/bug06_wrong_bresp.sv` | Incorrect BRESP | `a_bresp_correct` | needs response relation; lost if response block is cut |
| 07 | `bugs/bug07_wrong_rdata.sv` | Incorrect RDATA | `a_sym_rdata` | may survive data-class abstraction |
| 08 | `bugs/bug08_wstrb_ignored.sv` | WSTRB ignored | `a_sym_rdata` | needs exact bytes |
| 09 | `bugs/bug09_simultaneous_read_write.sv` | Simultaneous read/write: read response dropped | `a_rd_bounded` | visible: counters |
| 10 | `bugs/bug10_reset_behavior.sv` | Incorrect reset behaviour | `a_rst_bvalid` | invisible if reset is only applied initially and not checked |
| 11 | `bugs/bug11_duplicate_write.sv` | Duplicate B response | `a_no_dup_b` | visible: counters, transaction level |
| 12 | `bugs/bug12_dropped_transaction.sv` | Transaction dropped under backpressure | `a_wr_bounded` | visible: counters |
| 13 | `bugs/bug13_response_without_request.sv` | RVALID without AR | `a_r_requires_ar` | visible at transaction level |
| 14 | `bugs/bug14_handshake_without_ready.sv` | Incorrect VALID/READY accounting | `a_r_requires_ar` | hidden if the environment forbids back-to-back AR |
| 15 | `bugs/bug15_wready_pending.sv` | Incorrect WREADY: stays high while data is pending | `a_w_single` | visible: protocol, counters |
| 16 | `bugs/bug16_w_dropped.sv` | AW accepted but W dropped | `a_wr_bounded` | looks legal in a grouped FSM |
| 17 | `bugs/bug17_aw_dropped.sv` | W accepted but AW dropped | `a_wr_bounded` | looks legal in a grouped FSM |
| 18 | `bugs/bug18_bvalid_premature.sv` | BVALID generated prematurely | `a_b_requires_w` | abstract counter of halves cannot prove it |
| 19 | `bugs/bug19_b_missing.sv` | Missing B response | `a_wr_bounded` | invisible to safety-only transaction properties |
| 20 | `bugs/bug20_wrong_rresp.sv` | Incorrect RRESP | `a_rresp_correct` | needs exact address |
| 21 | `bugs/bug21_byte_lane.sv` | Incorrect byte-lane update | `a_sym_rdata` | hidden by data classes for full-word writes |
| 22 | `bugs/bug22_read_after_write.sv` | Read-after-write corruption | `a_sym_rdata` | needs cycle accuracy |
| 23 | `bugs/bug23_same_addr_rw.sv` | Same-address read/write mishandled | `a_sym_rdata` | needs symbolic address and data |
| 24 | `bugs/bug24_payload_sample.sv` | Payload changes during VALID backpressure corrupt the buffer | `a_sym_rdata` | needs exact data |
| 25 | `bugs/bug25_rdata_unstable.sv` | Response payload changes during backpressure | `a_rdata_stable` | hidden at transaction level if restored |
| 26 | `bugs/bug26_reset_outstanding.sv` | Outstanding transaction mishandled during reset | `a_b_requires_aw` | needs a free mid-run reset |
| 27 | `bugs/bug27_counter_off_by_one.sv` | Outstanding counter off by one | `a_ar_single` | visible: counters |
| 28 | `bugs/bug28_counter_overflow.sv` | Counter overflow loses responses | `a_bvalid_hold` | counter abstraction must keep wrap behaviour |
| 29 | `bugs/bug29_counter_underflow.sv` | Counter underflow creates responses | `a_b_requires_aw` | saturating abstract counters hide it |
| 30 | `bugs/bug30_accept_twice.sv` | One read request served twice | `a_no_dup_r` | visible: counters |
| 31 | `bugs/bug31_unsupported_addr.sv` | Incorrect unsupported-address handling | `a_bresp_correct` | hidden if addresses are constrained to the legal range |

Details per bug: `docs/common_axi_bugs.md`.

## 24. SVA explanations
```systemverilog
// retention: if stalled now, still valid next cycle
a_bvalid_hold: assert property (@(posedge ACLK) disable iff (!ARESETn) BVALID && !BREADY |=> BVALID);
// causality: response only if a request was accepted earlier
a_r_requires_ar: assert property (@(posedge ACLK) disable iff (!ARESETn) RVALID |-> ar_out != 0);
// bounded progress (safety)
a_wr_bounded: assert property (@(posedge ACLK) disable iff (!ARESETn) pair_open && !BVALID |-> wr_wait < MAX_LAT);
// liveness (needs fairness on BREADY)
a_live_bdone: assert property (@(posedge ACLK) disable iff (!ARESETn) pair_open |-> s_eventually (BVALID && BREADY));
// symbolic constant
am_sym_stable: assume property (@(posedge ACLK) 1'b1 |=> $stable(sym_addr));
```
`|->` checks in the same cycle, `|=>` in the next. Reset properties deliberately have no `disable iff`.

## 25. JasperGold TCL commands


**Status: these scripts were generated, not executed in JasperGold.** Command options vary by release. Lines marked VERSION-DEPENDENT need checking with `help <command>`.

### Setup
* A licensed Cadence Jasper installation with the FPV App; the coverage step additionally needs the coverage app licence available at your site.
* Put `jg` on PATH or set `JG=/path/to/jg`. The licence server is normally given by `CDS_LIC_FILE` or `LM_LICENSE_FILE` (site specific).
* Optional: `JG_TIME_LIMIT` (default `30m`), `JG_FLAGS` (default `-fpv -batch`).

### Commands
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

### Interactive debug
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

### Abstraction commands used
| Command | Use | Note |
|---|---|---|
| `stopat <signal>` | cutpoint | |
| `elaborate -bbox_m <module>` | black box | |
| `assume -name n {expr}` / `assert -name n {expr}` | restore / discharge relations | |
| `abstract -counter <sig>` | tool counter abstraction | VERSION-DEPENDENT, mentioned only |
| `check_cov -init/-measure/-report` | coverage app | VERSION- and licence-dependent |
| `get_design_info` | cone listing | VERSION-DEPENDENT |

### Convergence checklist
1. Read the bound reached for undetermined properties; compare with the sequential depth needed.
2. Cover first: an unreachable or very deep cover explains a lot.
3. Try another engine set (`set_engine_mode`, options release dependent) and a longer `set_prove_time_limit`.
4. Split properties; remove unrelated assumptions; prove helper invariants and use them (assume-guarantee).
5. Abstract: symbolic address, cutpoint, counter abstraction. Re-check every CEX for spuriousness.

## 26. Formal coverage
Run `make coverage`. Cover list and inspection commands are in the next section and `docs/coverage_and_vacuity.md`.

## 27. Vacuity checking

### Assertion coverage
| Question | How |
|---|---|
| Activated? | precondition cover of each implication assertion (created by the tool) |
| Succeeded / failed? | `proven` / `cex` status |
| Antecedent unreachable? | precondition or explicit cover `unreachable` |
| Vacuous pass? | proven AND antecedent unreachable |

### Functional coverage (`properties/axi4lite_coverage.sv`)
`c_aw_hs, c_w_hs, c_aw_before_w, c_w_before_aw, c_aw_w_same, c_b_resp, c_b_stall, c_ar_hs, c_r_resp, c_r_stall, c_raw, c_partial_wr, c_simul_rw, c_reset_idle, c_reset_outstanding`

### The vacuity demonstration
```systemverilog
a_vac_naive: assert property (@(posedge ACLK) AWVALID && AWREADY |-> ##[1:5] BVALID);
```
| Run | Assumption | `a_vac_naive` | `c_aw_hs` |
|---|---|---|---|
| `cov_vacuity` | `!AWVALID` | proven (vacuous) | unreachable |
| `cov_naive_real` | legal master | CEX: W can be arbitrarily late | covered |

So the "pass" was worth nothing, and the property was wrong as written. The correct form counts from the edge where both halves are held (`a_resp_after_pair`).

An assertion pass says no trace violates it under the assumptions. If assumptions or design make the antecedent impossible, nothing was checked. Review: covers, precondition covers, assumption conflicts, and proof core / formal coverage.

### Proof coverage
`report -summary`; `get_property_list -include {status proven}` (also `cex`, `undetermined`, `unreachable`); bounds for undetermined properties; `check_cov` for stimuli/checker coverage where licensed (VERSION-DEPENDENT). State-space statistics shown in engine logs differ by release.

## 28. Proof debugging
| Symptom | First checks |
|---|---|
| unexpected CEX | reset applied? illegal master behaviour? free/cut signal? symbolic assumption connected? |
| everything proves quickly | covers reachable? assumption conflict? right DUT loaded? |
| undetermined | bound versus needed depth; helper invariant; abstraction |
| cover unreachable | assumption too strong or genuinely dead logic |
| liveness lasso | which master signal is starved? is that fairness legitimate? |

## 29. Expected results
`expected_results/`. These are predictions, not tool output.

## 30. Interview questions and answers

**1. Why can BVALID not depend only on AWVALID?** A response needs both the AW and W handshakes; they are independent channels.

**2. Why must a source not wait for READY before VALID?** The destination may wait for VALID before READY: mutual waiting deadlocks.

**3. Assumption versus assertion?** Assumptions restrict the environment; assertions are obligations of the design. One block's assumption should be another's assertion.

**4. What is over-constraint and how do you find it?** Assumptions excluding legal behaviour. Find it with covers, conflict/vacuity checks, review, and proving the assumptions on the neighbour.

**5. Safety versus liveness?** Safety has a finite counterexample; liveness needs an infinite one (a loop) and usually fairness.

**6. Is `##[1:5]` liveness?** No, it is bounded, therefore safety.

**7. Can a slave guarantee that a write completes?** No. It can guarantee BVALID; completion needs BREADY.

**8. What is a vacuous pass?** An implication proven because its antecedent never occurs.

**9. COI versus cutpoint?** COI removes logic that cannot matter (exact). A cutpoint removes logic that may matter and frees the signal (over-approximation).

**10. A cutpoint run fails. Next step?** Check whether the free signal did something its driver cannot; if so add and PROVE the missing relation. Otherwise it is a real bug.

**11. A cutpoint run proves. Done?** Yes for safety, provided any added assumptions are true; covers on that model prove nothing about reachability.

**12. How do you verify a large memory?** Symbolic address: track one arbitrary word; plus separate checks of decode and ordering as needed.

**13. Does a proof with a 4-deep memory cover 256?** Not by itself. It needs a symmetry/parametric argument and checked address logic.

**14. Why a reference model independent of DUT outputs?** Otherwise the DUT's error becomes the expectation (circular).

**15. How do you handle read and write of the same address in one cycle?** Define it (here: old value), model it, cover it.

**16. What is CEGAR?** Prove on an abstraction; if a CEX is spurious, refine the abstraction to remove it; repeat.

**17. How do you show a CEX is spurious?** Replay on the concrete model, or prove the property on the concrete model; and show the abstraction relation.

**18. Does replaying one trace prove all CEXs spurious?** No, only that trace.

**19. Why can transaction-level proofs miss BVALID retention bugs?** There is no event in the cycle where VALID is wrongly dropped.

**20. Why use saturating or modular counters in monitors?** To keep overflow from hiding errors: assert the bound, use modular difference only where bounded.

**21. How to handle simultaneous increment and decrement?** Net change zero; write it explicitly.

**22. What should happen to counters on reset?** Clear them: reset cancels outstanding transactions. Make reset free mid-run to test this.

**23. Property undetermined at bound 60. Options?** Check required depth, helper invariants, abstraction, engine choice, decomposition. A bound is not a proof.

**24. What is assume-guarantee, and its trap?** Assume a relation in one proof and assert it in another; circular reasoning without a well-founded order is unsound.

**25. FSM grouping risk?** Illegal arcs between states in one group disappear.

## 31. Limitations and assumptions
* No JasperGold run has been made by the generator; syntax of release-dependent commands may need adjustment.
* AxPROT omitted; single outstanding per direction; one clock; checkers assume NUM_REGS=4.
* The data reference encodes the design's commit timing, which is stricter than AXI ordering.
* The abstract memory/register models contain intentionally undriven signals; the run scripts free them with `stopat`. A simulator would tie them off.
* Verilator lint and the random sanity test are not formal proofs.
* Reduced-depth memory and restricted-data runs are under-approximations.
* Convergence benefits of the abstractions are not quantified; measure them in your environment.

## 32. Git development history
See `docs/git_history.md` (`git log --oneline --decorate --graph`).
