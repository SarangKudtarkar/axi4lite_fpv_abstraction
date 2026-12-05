# Interactive helpers. In a GUI session, after any run_*.tcl:
#   source jaspergold/inspect.tcl ; show_failures
proc show_failures {} {
  foreach p [get_property_list -include {status {cex ar_cex}}] { puts "FAILED: $p" }
}
proc show_open {} {
  foreach p [get_property_list -include {status {undetermined unknown}}] {
    puts "OPEN: $p"
    # VERSION-DEPENDENT detail query; verify with "help get_property_info"
    catch {puts "  max analysed bound: [get_property_info $p -list min_length]"}
  }
}
proc show_trace {p} { visualize -violation -property $p -new_window }
proc show_cover {p} { visualize -property $p -new_window }
