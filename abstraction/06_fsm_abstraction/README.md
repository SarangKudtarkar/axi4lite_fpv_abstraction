# FSM Abstraction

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
