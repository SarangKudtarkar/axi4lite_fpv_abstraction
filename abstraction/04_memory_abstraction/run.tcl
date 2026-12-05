# jg -fpv -batch -tcl abstraction/04_memory_abstraction/run.tcl   (from repository root)
source jaspergold/setup.tcl
set files [concat $RTL_FILES rtl/axi4lite_slave_memory.sv properties/axi4lite_protocol_sva.sv abstraction/04_memory_abstraction/ram_symbolic.sv abstraction/04_memory_abstraction/mem_props.sv abstraction/04_memory_abstraction/mem_top.sv]
# 1. reduced representative memory (4 words)
fpv_load mem_top $files {MEM_DEPTH=4}
fpv_clock_reset
fpv_prove
fpv_judge abs04a_reduced

# 2. full 256-word address space with symbolic-address memory
fpv_load mem_top $files {MEM_DEPTH=256 RAM_MODULE=axi4lite_ram_symbolic}
# make the intentionally undriven signals explicitly free
stopat u_dut.u_ram.tracked_idx
stopat u_dut.u_ram.free_data
fpv_clock_reset
assume -name am_track {u_dut.u_ram.tracked_idx == sym_addr[9:2]}
fpv_prove
fpv_judge abs04b_symbolic

# 3. uninitialised memory: the wrong expectation must fail
fpv_load mem_top $files {MEM_DEPTH=4 MEM_UNINIT_DEMO}
fpv_clock_reset
fpv_prove
fpv_judge abs04c_uninit {a_mem_uninit_is_zero}
