# Expected passes (illustrative until you run the tool)
Reference slave `axi4lite_slave_good`:
* protocol: every `u_proto.a_*` and `u_rst.a_*` proven
* progress: every `u_fp.a_*`, `u_accept.a_*` proven; `a_live_*` proven with fairness
* data: `u_data.a_sym_*`, `u_strb.g_lane[*].a_lane`, `u_resp.a_*` proven
* spurious flow: `sp2_replay`, `sp3_concrete`, `sp4_relation`, `sp5_refined` all proven
* abstractions: see each `abstraction/*/README.md`
