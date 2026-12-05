# Environment Abstraction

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
