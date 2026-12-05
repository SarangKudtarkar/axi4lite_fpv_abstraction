# Abstraction techniques

| Technique | Direction | Safety proof transfers? | CEX may be spurious? |
|---|---|---|---|
| COI | exact | yes | no |
| Cutpoint / black box | over-approximation | yes (if added assumptions are true) | yes |
| Reduced memory depth | under-approximation | **no**, without extra argument | no |
| Symbolic memory word | over-approximation for single-address properties | yes | yes |
| Set-valued data classes | over-approximation | yes, for class properties only | yes |
| Input restriction | under-approximation | no | no |
| FSM grouping (monitor view) | weaker property | only the grouped claim | no |
| Environment assumptions | defines the legal space | only if assumptions are true | when too weak |
| Transaction level | weaker property | only the transaction claim | no |
| Counter abstraction with free completion | over-approximation | yes | yes |

## Cone of Influence (COI) Reduction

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

## Cutpoint Abstraction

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

## Black-Box Abstraction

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

## Memory Abstraction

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

## Data Abstraction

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

## FSM Abstraction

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

## Environment Abstraction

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

## Transaction-Level Abstraction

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

## Counter-Based Abstraction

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
