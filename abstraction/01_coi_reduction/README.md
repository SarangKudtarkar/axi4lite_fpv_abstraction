# Cone of Influence (COI) Reduction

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
