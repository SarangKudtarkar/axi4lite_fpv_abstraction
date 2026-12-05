#!/usr/bin/env bash
# Random-simulation sanity test (Verilator >= 5 with C++ compiler). NOT formal.
#   sim_sanity/run.sh            reference + all 31 bugs
#   sim_sanity/run.sh 08         reference + one bug
# Build products stay under build/sim (git-ignored; "make clean" removes them).
set -euo pipefail
cd "$(dirname "$0")/.."
command -v verilator >/dev/null 2>&1 || { echo "ERROR: verilator not found; sanity test SKIPPED" >&2; exit 2; }
RTL="rtl/axi4lite_slave_registers.sv rtl/axi4lite_slave_good.sv"
CHK="properties/axi4lite_protocol_sva.sv properties/axi4lite_reset_properties.sv properties/axi4lite_fpv_top.sv forward_progress/forward_progress_counter.sv forward_progress/forward_progress_properties.sv properties/axi4lite_forward_progress.sv data_integrity/symbolic_data_model.sv data_integrity/symbolic_data_properties.sv data_integrity/byte_strobe_properties.sv properties/axi4lite_data_integrity.sv properties/axi4lite_coverage.sv"
out=build/sim; mkdir -p "$out"
one() { # name [extra verilator args]
  local name="$1"; shift
  local d="$out/$name"
  verilator --binary --timing --assert -Wno-fatal -Iproperties --top-module tb_random -j 0 \
    --Mdir "$d" -o sim "$@" $RTL $CHK sim_sanity/tb_random.sv >"$d.build.log" 2>&1 || { cat "$d.build.log"; return 1; }
  : > "$d.log"
  local s
  for s in 0 1 2 3; do
    "$d/sim" "+SYM=$s" "+verilator+seed+$((s+11))" "+verilator+error+limit+100000000" >"$d.seed$s.log" 2>&1 || true
    grep -q SIM_DONE "$d.seed$s.log" || { echo "$name: simulation did not finish, see $d.seed$s.log"; return 1; }
  done
  cat "$d".seed[0-3].log > "$d.log"
}
fired() { grep -E "Assertion failed" "$1" | grep -oE "\ba[m]?_[a-z0-9_]+" | sort -u | tr '\n' ' ' || true; }
rc=0
one reference || exit 1
if grep -q "Assertion failed" "$out/reference.log"; then
  echo "reference : UNEXPECTED  $(fired "$out/reference.log")"; rc=1
else echo "reference : quiet (no assertion or assumption violated)"; fi
while IFS='|' read -r id mod title prop rest; do
  [ $# -eq 0 ] || [ "$1" = "$id" ] || continue
  one "$mod" "+define+DUT_MODULE=$mod" rtl/axi4lite_slave_buggy.sv "bugs/$mod.sv" </dev/null || { rc=1; continue; }
  if grep -qE "Assertion failed.*\b$prop\b" "$out/$mod.log"; then echo "$mod : target $prop fired"
  else echo "$mod : target $prop DID NOT fire; fired: $(fired "$out/$mod.log")"; rc=1; fi
  if grep -qE "Assertion failed.*\bam_" "$out/$mod.log"; then echo "$mod : testbench broke an assumption"; rc=1; fi
done < bugs/bug_manifest.txt
echo "random simulation sanity only; not a formal result"
exit $rc
