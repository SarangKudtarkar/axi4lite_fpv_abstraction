# Symbolic Data Integrity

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
