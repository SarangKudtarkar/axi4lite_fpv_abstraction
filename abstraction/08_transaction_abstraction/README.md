# Transaction-Level Abstraction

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
