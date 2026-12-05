# jg -fpv -batch -tcl abstraction/08_transaction_abstraction/run.tcl   (from repository root)
source jaspergold/setup.tcl
set t abstraction/08_transaction_abstraction/txn_abstraction.sv
fpv_load axi4lite_fpv_top [concat $RTL_FILES $PROT_FILES $t]
fpv_clock_reset
fpv_prove
fpv_judge abs08a_good

# bug03 (BVALID dropped under backpressure): cycle-level fails at once. At
# transaction level the ordering properties stay proven; the loss shows only
# indirectly, if the master later issues another write.
fpv_load axi4lite_fpv_top [concat $RTL_FILES rtl/axi4lite_slave_buggy.sv bugs/bug03_bvalid_not_held.sv $PROT_FILES $t] {DUT_MODULE=bug03_bvalid_not_held}
fpv_clock_reset
fpv_prove
set bad 0
set fh [open $RESDIR/abs08b_hidden.status w]
foreach {p want} {u_proto.a_bvalid_hold cex u_txn.a_txn_wr_order proven u_txn.a_txn_rd_order proven u_txn.a_txn_rd_single proven u_txn.a_txn_wr_single cex} {
  set st [string tolower [lindex [get_property_info axi4lite_fpv_top.$p -list status] 0]]
  puts $fh "# $p expected=$want got=$st"
  if {![string match *$want $st]} { set bad 1 }
}
puts $fh [expr {$bad ? "FAIL" : "PASS"}]
close $fh
