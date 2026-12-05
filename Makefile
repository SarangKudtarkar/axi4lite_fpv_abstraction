JG       ?= jg
JG_FLAGS ?= -fpv -batch
export JG JG_FLAGS
RUN      := scripts/run_jg.sh
BUG      ?=
ABS_RUNS := abs01_coi abs02a_concrete abs02b_cut abs02c_restored abs02d_guarantee abs03a_blackbox abs03b_behavioural abs04a_reduced abs04b_symbolic abs04c_uninit abs05a_class abs05b_restricted abs06a_good abs06b_hidden abs07a_legal_env abs07b_overconstrained abs08a_good abs08b_hidden abs09a_concrete abs09b_abstract abs09c_live sp1_abstract sp2_replay sp3_concrete sp4_relation sp5_refined sp6_genuine
FP_RUNS  := fp_bounded fp_liveness fp_no_fairness
BUG_RUNS  = $(shell awk -F"|" -v b="$(BUG)" 'b=="" || $$1==b {print $$2}' bugs/bug_manifest.txt)

.PHONY: help lint sim-sanity check formal protocol progress integrity abstraction bugs coverage all clean

help:
	@echo "targets: lint formal protocol progress integrity abstraction bugs [BUG=NN] coverage all sim-sanity check clean"
	@echo "JG=$(JG)  JG_FLAGS=$(JG_FLAGS)"
lint:
	scripts/lint.sh
sim-sanity:
	sim_sanity/run.sh
check:
	scripts/check_repo.sh
formal:
	$(RUN) formal jaspergold/run_all.tcl protocol $(FP_RUNS) data_integrity
protocol:
	$(RUN) protocol jaspergold/run_protocol.tcl protocol
progress:
	$(RUN) progress jaspergold/run_forward_progress.tcl $(FP_RUNS)
integrity:
	$(RUN) integrity jaspergold/run_data_integrity.tcl data_integrity
abstraction:
	$(RUN) abstraction jaspergold/run_abstraction.tcl $(ABS_RUNS)
bugs:
	@test -n "$(BUG_RUNS)" || { echo "unknown BUG=$(BUG)"; exit 1; }
	BUG=$(BUG) $(RUN) bugs jaspergold/run_bug_injection.tcl $(BUG_RUNS)
coverage:
	$(RUN) coverage jaspergold/run_coverage.tcl cov_functional cov_vacuity cov_naive_real
all: lint formal abstraction bugs coverage
clean:
	rm -rf ./build/jg ./build/results ./build/sim
	@echo "logs kept in build/logs"
