# Expected failures (illustrative until you run the tool)

| Run | Property expected to fail | Kind |
|---|---|---|
| abs02b_cut | a_cp_unwritten_reads_zero, a_cp_bresp_decode | spurious |
| abs03a_blackbox | a_bb_reset_value | inconclusive (box) |
| abs04c_uninit | a_mem_uninit_is_zero | wrong expectation |
| abs06b_hidden | a_con_have_aw | genuine (injected) |
| abs07a_legal_env | a_bvalid_hold | genuine (bug03) |
| abs08b_hidden | a_bvalid_hold, a_txn_wr_single | genuine (bug03) |
| abs09b_abstract | a_cnt_bounded | spurious |
| fp_no_fairness | a_live_bdone | missing fairness (master stalls) |
| sp1_abstract | a_bvalid_needs_both | spurious |
| sp6_genuine | a_replay_no_bvalid | genuine |
| cov_naive_real | a_vac_naive | wrong property |
| bug01_aw_w_handshake | a_aw_single | genuine (injected) |
| bug02_aw_w_ordering | a_wr_bounded | genuine (injected) |
| bug03_bvalid_not_held | a_bvalid_hold | genuine (injected) |
| bug04_rvalid_not_held | a_rvalid_hold | genuine (injected) |
| bug05_read_write_address_mismatch | a_sym_rdata | genuine (injected) |
| bug06_wrong_bresp | a_bresp_correct | genuine (injected) |
| bug07_wrong_rdata | a_sym_rdata | genuine (injected) |
| bug08_wstrb_ignored | a_sym_rdata | genuine (injected) |
| bug09_simultaneous_read_write | a_rd_bounded | genuine (injected) |
| bug10_reset_behavior | a_rst_bvalid | genuine (injected) |
| bug11_duplicate_write | a_no_dup_b | genuine (injected) |
| bug12_dropped_transaction | a_wr_bounded | genuine (injected) |
| bug13_response_without_request | a_r_requires_ar | genuine (injected) |
| bug14_handshake_without_ready | a_r_requires_ar | genuine (injected) |
| bug15_wready_pending | a_w_single | genuine (injected) |
| bug16_w_dropped | a_wr_bounded | genuine (injected) |
| bug17_aw_dropped | a_wr_bounded | genuine (injected) |
| bug18_bvalid_premature | a_b_requires_w | genuine (injected) |
| bug19_b_missing | a_wr_bounded | genuine (injected) |
| bug20_wrong_rresp | a_rresp_correct | genuine (injected) |
| bug21_byte_lane | a_sym_rdata | genuine (injected) |
| bug22_read_after_write | a_sym_rdata | genuine (injected) |
| bug23_same_addr_rw | a_sym_rdata | genuine (injected) |
| bug24_payload_sample | a_sym_rdata | genuine (injected) |
| bug25_rdata_unstable | a_rdata_stable | genuine (injected) |
| bug26_reset_outstanding | a_b_requires_aw | genuine (injected) |
| bug27_counter_off_by_one | a_ar_single | genuine (injected) |
| bug28_counter_overflow | a_bvalid_hold | genuine (injected) |
| bug29_counter_underflow | a_b_requires_aw | genuine (injected) |
| bug30_accept_twice | a_no_dup_r | genuine (injected) |
| bug31_unsupported_addr | a_bresp_correct | genuine (injected) |
