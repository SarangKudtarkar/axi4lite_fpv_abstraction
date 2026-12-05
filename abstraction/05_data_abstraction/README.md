# Data Abstraction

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
