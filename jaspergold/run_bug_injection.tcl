# Each bug is run on its own. Environment variable BUG=07 selects one.
source jaspergold/setup.tcl
set fh [open bugs/bug_manifest.txt]
set lines [split [string trim [read $fh]] "\n"]
close $fh
set results {}
foreach line $lines {
  lassign [split $line "|"] id mod title prop
  if {[info exists env(BUG)] && $env(BUG) ne "" && $env(BUG) ne $id} continue
  puts "=== bug $id : $title (expect cex on $prop)"
  set files [concat $RTL_FILES rtl/axi4lite_slave_buggy.sv bugs/$mod.sv $PROT_FILES $PROG_FILES $DATA_FILES]
  if {[catch {
    fpv_load axi4lite_fpv_top $files [list DUT_MODULE=$mod]
    fpv_clock_reset
    fpv_prove
    set v [fpv_judge $mod [list $prop] {} 1]
  } msg]} {
    puts "ERROR in $mod: $msg"
    set v FAIL
  }
  lappend results "$id $mod $prop $v"
}
puts "=== bug injection summary (PASS = the expected counterexample was found)"
puts [join $results "\n"]
set fh [open $RESDIR/bug_summary.txt w]
puts $fh [join $results "\n"]
close $fh
fpv_exit
