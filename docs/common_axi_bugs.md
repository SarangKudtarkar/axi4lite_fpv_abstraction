# Common AXI4-Lite bugs: bug / property / abstraction map

Expected result of every row: counterexample on the named assertion (other assertions may fail too). Not yet confirmed in JasperGold.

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

## Required scenario list to bug number

1:01 2:15 3:02 4:16 5:17 6:03 7:18 8:11 9:19 10:04 11:13 12:07 13:06 14:20 15:08 16:21 17:22 18:05 19:23 20:09 21:14 22:24 23:25 24:10 25:26 26:27 27:28 28:29 29:30 30:12 31:31

## Bug 01: Incorrect AWREADY: stays high while an address is pending

* Buggy RTL: `bugs/bug01_aw_w_handshake.sv` (`BUG=1` in `rtl/axi4lite_slave_buggy.sv`)
* Assertion: `a_aw_single`
* Expected failure / counterexample: AW accepted, no W yet, second AW accepted and overwrites the first
* Root cause: AWREADY ignores aw_pend
* Corrected behaviour: AWREADY = !aw_pend && !BVALID

## Bug 02: Assumes AW and W arrive together

* Buggy RTL: `bugs/bug02_aw_w_ordering.sv` (`BUG=2` in `rtl/axi4lite_slave_buggy.sv`)
* Assertion: `a_wr_bounded`
* Expected failure / counterexample: AW alone then W alone: both accepted, never any B
* Root cause: write commits only when aw_fire and w_fire coincide
* Corrected behaviour: buffer each half and commit when both are held

## Bug 03: BVALID deasserted before BREADY

* Buggy RTL: `bugs/bug03_bvalid_not_held.sv` (`BUG=3` in `rtl/axi4lite_slave_buggy.sv`)
* Assertion: `a_bvalid_hold`
* Expected failure / counterexample: BREADY low in the BVALID cycle, BVALID falls
* Root cause: BVALID is a one-cycle pulse
* Corrected behaviour: hold BVALID until b_fire

## Bug 04: RVALID deasserted before RREADY

* Buggy RTL: `bugs/bug04_rvalid_not_held.sv` (`BUG=4` in `rtl/axi4lite_slave_buggy.sv`)
* Assertion: `a_rvalid_hold`
* Expected failure / counterexample: RREADY low in the RVALID cycle, RVALID falls
* Root cause: RVALID is a one-cycle pulse
* Corrected behaviour: hold RVALID until r_fire

## Bug 05: Incorrect address decoding between write and read

* Buggy RTL: `bugs/bug05_read_write_address_mismatch.sv` (`BUG=5` in `rtl/axi4lite_slave_buggy.sv`)
* Assertion: `a_sym_rdata`
* Expected failure / counterexample: write word 1, read word 1, old value returned
* Root cause: write index taken from address bits [4:3]
* Corrected behaviour: both paths decode bits [3:2]

## Bug 06: Incorrect BRESP

* Buggy RTL: `bugs/bug06_wrong_bresp.sv` (`BUG=6` in `rtl/axi4lite_slave_buggy.sv`)
* Assertion: `a_bresp_correct`
* Expected failure / counterexample: supported address, WSTRB=0001, BRESP=SLVERR
* Root cause: partial-strobe writes answered SLVERR
* Corrected behaviour: BRESP depends on address decode only

## Bug 07: Incorrect RDATA

* Buggy RTL: `bugs/bug07_wrong_rdata.sv` (`BUG=7` in `rtl/axi4lite_slave_buggy.sv`)
* Assertion: `a_sym_rdata`
* Expected failure / counterexample: write word 0, read word 0, word 1 returned
* Root cause: read index has bit 0 inverted
* Corrected behaviour: read the decoded word

## Bug 08: WSTRB ignored

* Buggy RTL: `bugs/bug08_wstrb_ignored.sv` (`BUG=8` in `rtl/axi4lite_slave_buggy.sv`)
* Assertion: `a_sym_rdata`
* Expected failure / counterexample: WSTRB=0000 changes the register
* Root cause: all four lanes always written
* Corrected behaviour: write only strobed lanes

## Bug 09: Simultaneous read/write: read response dropped

* Buggy RTL: `bugs/bug09_simultaneous_read_write.sv` (`BUG=9` in `rtl/axi4lite_slave_buggy.sv`)
* Assertion: `a_rd_bounded`
* Expected failure / counterexample: AR accepted on a write-commit edge, no R ever
* Root cause: RVALID not set when a write commits on the AR edge
* Corrected behaviour: read and write paths are independent

## Bug 10: Incorrect reset behaviour

* Buggy RTL: `bugs/bug10_reset_behavior.sv` (`BUG=10` in `rtl/axi4lite_slave_buggy.sv`)
* Assertion: `a_rst_bvalid`
* Expected failure / counterexample: during reset BVALID is high
* Root cause: BVALID reset value is 1
* Corrected behaviour: clear BVALID in reset

## Bug 11: Duplicate B response

* Buggy RTL: `bugs/bug11_duplicate_write.sv` (`BUG=11` in `rtl/axi4lite_slave_buggy.sv`)
* Assertion: `a_no_dup_b`
* Expected failure / counterexample: one write, two B handshakes
* Root cause: B response replayed once after b_fire
* Corrected behaviour: clear BVALID on b_fire

## Bug 12: Transaction dropped under backpressure

* Buggy RTL: `bugs/bug12_dropped_transaction.sv` (`BUG=12` in `rtl/axi4lite_slave_buggy.sv`)
* Assertion: `a_wr_bounded`
* Expected failure / counterexample: RVALID stalled, W accepted, never any B
* Root cause: W beat accepted during a stalled read is discarded
* Corrected behaviour: store every accepted beat

## Bug 13: RVALID without AR

* Buggy RTL: `bugs/bug13_response_without_request.sv` (`BUG=13` in `rtl/axi4lite_slave_buggy.sv`)
* Assertion: `a_r_requires_ar`
* Expected failure / counterexample: write with no read, RVALID rises
* Root cause: a write commit also raises RVALID
* Corrected behaviour: only AR handshake raises RVALID

## Bug 14: Incorrect VALID/READY accounting

* Buggy RTL: `bugs/bug14_handshake_without_ready.sv` (`BUG=14` in `rtl/axi4lite_slave_buggy.sv`)
* Assertion: `a_r_requires_ar`
* Expected failure / counterexample: ARVALID held during r_fire (ARREADY low) produces another R
* Root cause: response generated from ARVALID without ARREADY
* Corrected behaviour: count only ARVALID && ARREADY

## Bug 15: Incorrect WREADY: stays high while data is pending

* Buggy RTL: `bugs/bug15_wready_pending.sv` (`BUG=15` in `rtl/axi4lite_slave_buggy.sv`)
* Assertion: `a_w_single`
* Expected failure / counterexample: two W beats accepted before AW
* Root cause: WREADY ignores w_pend
* Corrected behaviour: WREADY = !w_pend && !BVALID

## Bug 16: AW accepted but W dropped

* Buggy RTL: `bugs/bug16_w_dropped.sv` (`BUG=16` in `rtl/axi4lite_slave_buggy.sv`)
* Assertion: `a_wr_bounded`
* Expected failure / counterexample: AW, later W, no B
* Root cause: W arriving after AW is not recorded
* Corrected behaviour: commit when the second half arrives

## Bug 17: W accepted but AW dropped

* Buggy RTL: `bugs/bug17_aw_dropped.sv` (`BUG=17` in `rtl/axi4lite_slave_buggy.sv`)
* Assertion: `a_wr_bounded`
* Expected failure / counterexample: W, later AW, no B
* Root cause: AW arriving after W is not recorded
* Corrected behaviour: commit when the second half arrives

## Bug 18: BVALID generated prematurely

* Buggy RTL: `bugs/bug18_bvalid_premature.sv` (`BUG=18` in `rtl/axi4lite_slave_buggy.sv`)
* Assertion: `a_b_requires_w`
* Expected failure / counterexample: AW only, BVALID high
* Root cause: response raised on AW alone
* Corrected behaviour: require both halves

## Bug 19: Missing B response

* Buggy RTL: `bugs/bug19_b_missing.sv` (`BUG=19` in `rtl/axi4lite_slave_buggy.sv`)
* Assertion: `a_wr_bounded`
* Expected failure / counterexample: WSTRB=0000 write never answered
* Root cause: no response for zero-strobe writes
* Corrected behaviour: respond to every accepted write

## Bug 20: Incorrect RRESP

* Buggy RTL: `bugs/bug20_wrong_rresp.sv` (`BUG=20` in `rtl/axi4lite_slave_buggy.sv`)
* Assertion: `a_rresp_correct`
* Expected failure / counterexample: read word 3 returns SLVERR
* Root cause: last register answers SLVERR
* Corrected behaviour: RRESP depends on decode hit

## Bug 21: Incorrect byte-lane update

* Buggy RTL: `bugs/bug21_byte_lane.sv` (`BUG=21` in `rtl/axi4lite_slave_buggy.sv`)
* Assertion: `a_sym_rdata`
* Expected failure / counterexample: WSTRB=0001 updates byte 3
* Root cause: strobe bits applied in reverse order
* Corrected behaviour: strobe i controls byte i

## Bug 22: Read-after-write corruption

* Buggy RTL: `bugs/bug22_read_after_write.sv` (`BUG=22` in `rtl/axi4lite_slave_buggy.sv`)
* Assertion: `a_sym_rdata`
* Expected failure / counterexample: AR right after b_fire returns old value
* Root cause: storage updated one cycle after the B handshake
* Corrected behaviour: commit no later than the response

## Bug 23: Same-address read/write mishandled

* Buggy RTL: `bugs/bug23_same_addr_rw.sv` (`BUG=23` in `rtl/axi4lite_slave_buggy.sv`)
* Assertion: `a_sym_rdata`
* Expected failure / counterexample: partial write and read of same word on one edge
* Root cause: read forwards raw WDATA ignoring strobes
* Corrected behaviour: return the pre-write value

## Bug 24: Payload changes during VALID backpressure corrupt the buffer

* Buggy RTL: `bugs/bug24_payload_sample.sv` (`BUG=24` in `rtl/axi4lite_slave_buggy.sv`)
* Assertion: `a_sym_rdata`
* Expected failure / counterexample: W buffered, next W waits, AW arrives, newer data written
* Root cause: W buffer follows WVALID without WREADY
* Corrected behaviour: sample payload only on handshake

## Bug 25: Response payload changes during backpressure

* Buggy RTL: `bugs/bug25_rdata_unstable.sv` (`BUG=25` in `rtl/axi4lite_slave_buggy.sv`)
* Assertion: `a_rdata_stable`
* Expected failure / counterexample: read stalled while the same word is written
* Root cause: RDATA follows live storage while RVALID
* Corrected behaviour: register RDATA at AR handshake

## Bug 26: Outstanding transaction mishandled during reset

* Buggy RTL: `bugs/bug26_reset_outstanding.sv` (`BUG=26` in `rtl/axi4lite_slave_buggy.sv`)
* Assertion: `a_b_requires_aw`
* Expected failure / counterexample: AW accepted, reset, W alone gets a response
* Root cause: aw_pend not cleared by reset
* Corrected behaviour: reset clears all transaction state

## Bug 27: Outstanding counter off by one

* Buggy RTL: `bugs/bug27_counter_off_by_one.sv` (`BUG=27` in `rtl/axi4lite_slave_buggy.sv`)
* Assertion: `a_ar_single`
* Expected failure / counterexample: second AR accepted while first R pending
* Root cause: up to two reads admitted instead of one
* Corrected behaviour: ARREADY only with zero outstanding

## Bug 28: Counter overflow loses responses

* Buggy RTL: `bugs/bug28_counter_overflow.sv` (`BUG=28` in `rtl/axi4lite_slave_buggy.sv`)
* Assertion: `a_bvalid_hold`
* Expected failure / counterexample: four writes with BREADY low wrap the count to zero
* Root cause: 2-bit pending-B counter without admission limit
* Corrected behaviour: limit admission to counter capacity

## Bug 29: Counter underflow creates responses

* Buggy RTL: `bugs/bug29_counter_underflow.sv` (`BUG=29` in `rtl/axi4lite_slave_buggy.sv`)
* Assertion: `a_b_requires_aw`
* Expected failure / counterexample: BREADY high while idle, count wraps to 3
* Root cause: count decrements on BREADY without BVALID
* Corrected behaviour: decrement only on b_fire

## Bug 30: One read request served twice

* Buggy RTL: `bugs/bug30_accept_twice.sv` (`BUG=30` in `rtl/axi4lite_slave_buggy.sv`)
* Assertion: `a_no_dup_r`
* Expected failure / counterexample: one AR, two R handshakes
* Root cause: request replayed after the first R handshake
* Corrected behaviour: one response per AR handshake

## Bug 31: Incorrect unsupported-address handling

* Buggy RTL: `bugs/bug31_unsupported_addr.sv` (`BUG=31` in `rtl/axi4lite_slave_buggy.sv`)
* Assertion: `a_bresp_correct`
* Expected failure / counterexample: write to 0x10 aliases word 0 and returns OKAY
* Root cause: decoder ignores upper address bits
* Corrected behaviour: full-width range check, SLVERR
