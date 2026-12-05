# jg -fpv -batch -tcl abstraction/01_coi_reduction/run.tcl   (from repository root)
source jaspergold/setup.tcl
fpv_load axi4lite_fpv_top [concat $RTL_FILES $PROT_FILES abstraction/01_coi_reduction/coi_noise_and_props.sv]
fpv_clock_reset
fpv_prove
fpv_judge abs01_coi
# VERSION-DEPENDENT: listing the cone of one property. Verify with
# "help get_design_info"; the GUI alternative is the property COI/design browser.
foreach p [get_property_list -include {name *a_coi_*}] {
  if {[catch {puts "COI flops of $p: [get_design_info -property $p -list flop]"} msg]} {
    puts "COI listing not supported with this syntax: $msg"
  }
}
