# Interview questions and answers

**1. Why can BVALID not depend only on AWVALID?** A response needs both the AW and W handshakes; they are independent channels.

**2. Why must a source not wait for READY before VALID?** The destination may wait for VALID before READY: mutual waiting deadlocks.

**3. Assumption versus assertion?** Assumptions restrict the environment; assertions are obligations of the design. One block's assumption should be another's assertion.

**4. What is over-constraint and how do you find it?** Assumptions excluding legal behaviour. Find it with covers, conflict/vacuity checks, review, and proving the assumptions on the neighbour.

**5. Safety versus liveness?** Safety has a finite counterexample; liveness needs an infinite one (a loop) and usually fairness.

**6. Is `##[1:5]` liveness?** No, it is bounded, therefore safety.

**7. Can a slave guarantee that a write completes?** No. It can guarantee BVALID; completion needs BREADY.

**8. What is a vacuous pass?** An implication proven because its antecedent never occurs.

**9. COI versus cutpoint?** COI removes logic that cannot matter (exact). A cutpoint removes logic that may matter and frees the signal (over-approximation).

**10. A cutpoint run fails. Next step?** Check whether the free signal did something its driver cannot; if so add and PROVE the missing relation. Otherwise it is a real bug.

**11. A cutpoint run proves. Done?** Yes for safety, provided any added assumptions are true; covers on that model prove nothing about reachability.

**12. How do you verify a large memory?** Symbolic address: track one arbitrary word; plus separate checks of decode and ordering as needed.

**13. Does a proof with a 4-deep memory cover 256?** Not by itself. It needs a symmetry/parametric argument and checked address logic.

**14. Why a reference model independent of DUT outputs?** Otherwise the DUT's error becomes the expectation (circular).

**15. How do you handle read and write of the same address in one cycle?** Define it (here: old value), model it, cover it.

**16. What is CEGAR?** Prove on an abstraction; if a CEX is spurious, refine the abstraction to remove it; repeat.

**17. How do you show a CEX is spurious?** Replay on the concrete model, or prove the property on the concrete model; and show the abstraction relation.

**18. Does replaying one trace prove all CEXs spurious?** No, only that trace.

**19. Why can transaction-level proofs miss BVALID retention bugs?** There is no event in the cycle where VALID is wrongly dropped.

**20. Why use saturating or modular counters in monitors?** To keep overflow from hiding errors: assert the bound, use modular difference only where bounded.

**21. How to handle simultaneous increment and decrement?** Net change zero; write it explicitly.

**22. What should happen to counters on reset?** Clear them: reset cancels outstanding transactions. Make reset free mid-run to test this.

**23. Property undetermined at bound 60. Options?** Check required depth, helper invariants, abstraction, engine choice, decomposition. A bound is not a proof.

**24. What is assume-guarantee, and its trap?** Assume a relation in one proof and assert it in another; circular reasoning without a well-founded order is unsound.

**25. FSM grouping risk?** Illegal arcs between states in one group disappear.
