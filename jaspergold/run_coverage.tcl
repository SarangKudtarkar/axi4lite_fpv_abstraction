source jaspergold/setup.tcl
set files [concat $RTL_FILES $PROT_FILES $COV_FILES]

# 1. functional cover points on the reference slave: all must be reachable
fpv_load axi4lite_fpv_top $files
fpv_clock_reset
fpv_prove
fpv_judge cov_functional

# 2. vacuity: the naive property is "proven" and its cover is unreachable
fpv_load axi4lite_fpv_top $files {COV_NAIVE VACUITY_DEMO}
fpv_clock_reset
prove -all
set a [get_property_info axi4lite_fpv_top.u_cov.a_vac_naive -list status]
set c [get_property_info axi4lite_fpv_top.u_cov.c_aw_hs -list status]
set ok [expr {[string match -nocase *proven* $a] && [string match -nocase *unreachable* $c]}]
set fh [open $RESDIR/cov_vacuity.status w]
puts $fh "# a_vac_naive=$a c_aw_hs=$c"
puts $fh [expr {$ok ? "PASS" : "FAIL"}]
close $fh
report -summary

# 3. same property without the bad assumption: it was never true
fpv_load axi4lite_fpv_top $files {COV_NAIVE}
fpv_clock_reset
fpv_prove
fpv_judge cov_naive_real {a_vac_naive}

# 4. tool coverage. VERSION- AND LICENCE-DEPENDENT: check "help check_cov".
#    Failures here are reported and do not change the verdicts above.
if {[catch {
  clear -all
  check_cov -init -type all
  eval analyze -sv12 +incdir+properties [concat $RTL_FILES $PROT_FILES $PROG_FILES $DATA_FILES $COV_FILES]
  elaborate -top axi4lite_fpv_top
  fpv_clock_reset
  fpv_prove
  check_cov -measure
  check_cov -report -force -file $RESDIR/coverage.report
} msg]} {
  puts "COVERAGE APP STEP NOT COMPLETED (adapt to your release): $msg"
}
fpv_exit
