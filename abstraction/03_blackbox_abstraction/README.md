# Black-Box Abstraction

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
