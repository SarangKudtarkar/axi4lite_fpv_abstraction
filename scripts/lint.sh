#!/usr/bin/env bash
# Open-source syntax/elaboration check (Verilator >= 5). NOT a proof.
set -euo pipefail
cd "$(dirname "$0")/.."
command -v verilator >/dev/null 2>&1 || { echo "ERROR: verilator not found; lint SKIPPED" >&2; exit 2; }
l() {
  local top="$1" out; shift
  echo "lint $top $*" | cut -c1-90
  out="$(verilator --lint-only --assert -Wno-fatal -Iproperties --top-module "$top" "$@" 2>&1)" || { echo "$out" >&2; exit 1; }
}
RTL="rtl/axi4lite_slave_registers.sv rtl/axi4lite_slave_good.sv"
PROT="properties/axi4lite_protocol_sva.sv properties/axi4lite_reset_properties.sv properties/axi4lite_fpv_top.sv"
CHK="forward_progress/forward_progress_counter.sv forward_progress/forward_progress_properties.sv properties/axi4lite_forward_progress.sv data_integrity/symbolic_data_model.sv data_integrity/symbolic_data_properties.sv data_integrity/byte_strobe_properties.sv properties/axi4lite_data_integrity.sv properties/axi4lite_coverage.sv"
l axi4lite_fpv_top $RTL $PROT $CHK
l axi4lite_slave_memory $RTL rtl/axi4lite_slave_memory.sv
while IFS='|' read -r id mod rest; do
  l axi4lite_fpv_top "+define+DUT_MODULE=$mod" $RTL rtl/axi4lite_slave_buggy.sv "bugs/$mod.sv" $PROT $CHK
done < bugs/bug_manifest.txt
a=abstraction
l axi4lite_fpv_top $RTL $PROT $a/01_coi_reduction/*.sv
l axi4lite_fpv_top $RTL $PROT $a/02_cutpoint_abstraction/*.sv
l axi4lite_fpv_top $RTL $PROT $a/03_blackbox_abstraction/*.sv
l mem_top $RTL rtl/axi4lite_slave_memory.sv properties/axi4lite_protocol_sva.sv $a/04_memory_abstraction/*.sv
l axi4lite_fpv_top $RTL $PROT $a/05_data_abstraction/*.sv
l fsm_abs_top $a/06_fsm_abstraction/*.sv
l axi4lite_fpv_top $RTL $PROT $a/07_environment_abstraction/*.sv
l axi4lite_fpv_top $RTL $PROT $a/08_transaction_abstraction/*.sv
l cnt_top $a/09_counter_based_abstraction/*.sv
for t in sp_abstract_top sp_concrete_top sp_check_top sp_replay_top; do l $t spurious_counterexample/*.sv; done
echo "LINT OK (syntax only, no formal result)"
