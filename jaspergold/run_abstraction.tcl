# Runs all nine abstraction demos and the spurious-counterexample flow.
foreach s [concat [lsort [glob abstraction/*/run.tcl]] spurious_counterexample/run.tcl] {
  puts "=== $s"
  source $s
}
source jaspergold/setup.tcl
fpv_exit
