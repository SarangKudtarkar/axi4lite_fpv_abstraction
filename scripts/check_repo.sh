#!/usr/bin/env bash
# Repository consistency checks. --final additionally requires clean tree + tags.
set -uo pipefail
cd "$(dirname "$0")/.."
rc=0
bad() { echo "CHECK FAILED: $*" >&2; rc=1; }
req="README.md Makefile .gitignore create_axi4lite_fpv_repo.sh
rtl/axi4lite_slave_good.sv rtl/axi4lite_slave_buggy.sv rtl/axi4lite_slave_memory.sv rtl/axi4lite_slave_registers.sv
properties/axi4lite_protocol_sva.sv properties/axi4lite_forward_progress.sv properties/axi4lite_data_integrity.sv properties/axi4lite_reset_properties.sv properties/axi4lite_coverage.sv
forward_progress/forward_progress_counter.sv forward_progress/forward_progress_properties.sv forward_progress/README.md
spurious_counterexample/abstract_model.sv spurious_counterexample/concrete_model.sv spurious_counterexample/counter_based_spurious_check.sv spurious_counterexample/refinement_example.sv spurious_counterexample/README.md
data_integrity/symbolic_data_model.sv data_integrity/symbolic_data_properties.sv data_integrity/byte_strobe_properties.sv data_integrity/README.md
jaspergold/setup.tcl jaspergold/run_all.tcl jaspergold/run_protocol.tcl jaspergold/run_forward_progress.tcl jaspergold/run_data_integrity.tcl jaspergold/run_abstraction.tcl jaspergold/run_coverage.tcl jaspergold/run_bug_injection.tcl
expected_results/expected_passes.md expected_results/expected_failures.md expected_results/expected_coverage.md
docs/abstraction_techniques.md docs/axi4lite_protocol.md docs/forward_progress.md docs/spurious_counterexamples.md docs/symbolic_data_integrity.md docs/common_axi_bugs.md docs/jaspergold_commands.md docs/coverage_and_vacuity.md docs/interview_questions.md docs/git_history.md"
for f in $req; do [ -s "$f" ] || bad "missing $f"; done
for i in 01_coi_reduction 02_cutpoint_abstraction 03_blackbox_abstraction 04_memory_abstraction 05_data_abstraction 06_fsm_abstraction 07_environment_abstraction 08_transaction_abstraction 09_counter_based_abstraction; do
  [ -s "abstraction/$i/README.md" ] && [ -s "abstraction/$i/run.tcl" ] || bad "abstraction/$i incomplete"
done
while IFS='|' read -r id mod title prop rest; do
  [ -s "bugs/$mod.sv" ] || bad "missing bugs/$mod.sv"
  grep -rqE "\b$prop *:" properties forward_progress data_integrity || bad "bug $id: assertion $prop not defined"
done < bugs/bug_manifest.txt
# every repository path named in a TCL script must exist
for p in $(grep -rhoE "(rtl|properties|abstraction|forward_progress|data_integrity|spurious_counterexample|bugs|jaspergold)/[A-Za-z0-9_/]+\.(sv|tcl|txt)" --include='*.tcl' jaspergold abstraction forward_progress spurious_counterexample | sort -u); do
  [ -f "$p" ] || bad "referenced file does not exist: $p"
done
if [ "${1:-}" = "--final" ]; then
  want="chore: initialize AXI4-Lite FPV repository
feat: add synthesizable AXI4-Lite slave RTL
feat: add AXI4-Lite protocol assertions
feat: add COI reduction demonstration
feat: add cutpoint abstraction demonstration
feat: add black-box abstraction demonstration
feat: add memory abstraction demonstration
feat: add data abstraction demonstration
feat: add FSM abstraction demonstration
feat: add environment abstraction demonstration
feat: add transaction-level abstraction demonstration
feat: add counter-based forward progress verification
feat: add spurious counterexample detection and refinement
feat: add symbolic data integrity verification
test: add AXI4-Lite bug injection scenarios
feat: add JasperGold formal execution scripts
feat: add formal coverage and vacuity checks
docs: add comprehensive FPV abstraction training guide
build: add Makefile and repository execution workflow
test: add final repository consistency checks"
  [ "$(git log --reverse --format=%s main | head -n 20)" = "$want" ] || bad "mandatory commit sequence differs"
  for t in v0.1-initial-rtl v0.2-protocol-fpv v0.3-abstraction v0.4-progress-and-integrity v0.5-bug-injection v1.0-complete; do
    git rev-parse -q --verify "refs/tags/$t" >/dev/null || bad "missing tag $t"
  done
  [ -z "$(git status --porcelain)" ] || bad "working tree not clean"
  git ls-files --error-unmatch create_axi4lite_fpv_repo.sh >/dev/null 2>&1 || bad "generator not committed"
  git grep -q '`define DUT_MODULE axi4lite_slave_good' main -- properties/axi4lite_fpv_top.sv || bad "main DUT not corrected"
  git grep -qE '^set RTL_FILES.*buggy' main -- jaspergold/setup.tcl && bad "buggy RTL in main default file list"
fi
[ $rc -eq 0 ] && echo "repository consistency checks passed (no formal result implied)"
exit $rc
