# Cutpoint Abstraction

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
