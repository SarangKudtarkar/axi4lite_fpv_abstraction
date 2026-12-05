source jaspergold/setup.tcl
set d spurious_counterexample
set files [list $d/concrete_model.sv $d/abstract_model.sv $d/refinement_example.sv $d/counter_based_spurious_check.sv]
# 1. abstract model: counterexample expected
fpv_load sp_abstract_top $files
fpv_clock_reset
fpv_prove
fpv_judge sp1_abstract {a_bvalid_needs_both}
# inspect:  visualize -violation -property sp_abstract_top.u_obs.a_bvalid_needs_both -new_window
# 2. replay that stimulus on the concrete model: bad state not reached
fpv_load sp_replay_top $files
fpv_clock_reset
fpv_prove
fpv_judge sp2_replay
# 3. concrete model, all stimuli: property proven
fpv_load sp_concrete_top $files
fpv_clock_reset
fpv_prove
fpv_judge sp3_concrete
# 4. abstraction is an over-approximation (simulation relation)
fpv_load sp_check_top $files
fpv_clock_reset
fpv_prove
fpv_judge sp4_relation
# 5. refined abstraction: proven
fpv_load sp_abstract_top $files {SP_REFINED}
fpv_clock_reset
fpv_prove
fpv_judge sp5_refined
# 6. contrast: a GENUINE bug. Same property, CEX replays on the concrete model.
fpv_load sp_replay_top $files {SP_BUG=1}
fpv_clock_reset
fpv_prove
fpv_judge sp6_genuine {a_replay_no_bvalid}
