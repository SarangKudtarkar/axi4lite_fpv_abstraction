source jaspergold/setup.tcl
fpv_load axi4lite_fpv_top [concat $RTL_FILES $PROT_FILES]
fpv_clock_reset
fpv_prove
fpv_judge protocol
fpv_exit
