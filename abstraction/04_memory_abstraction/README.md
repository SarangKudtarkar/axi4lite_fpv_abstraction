# Memory Abstraction

**Definition.** Replace a large array with a smaller or partial model that keeps the relations data proofs need.

**Motivation.** 256x32 bits is 8192 state bits; the data property concerns one word.

**Concrete model.** `axi4lite_slave_memory` with `axi4lite_ram`.

**Abstract models.** (a) reduced depth, `MEM_DEPTH=4`; (b) `axi4lite_ram_symbolic`: one word at a symbolic index, others arbitrary.

**Properties.** `a_mem_raw` per byte lane (read-after-write, partial write); covers for partial write, full read, same-cycle read/write (old value defined), uninitialised read.

**Memory initialisation.** The RAM is not reset. The reference marks bytes `known` once written since reset and compares only those. After a mid-run reset the reference forgets (conservative) although the RAM retains data.

**Assumptions.** `sym_addr` stable, aligned, in range; `tracked_idx` equal to it.

**Expected.** runs a and b: `a_mem_raw` proven, covers hit. Run c: `a_mem_uninit_is_zero` CEX (the expectation is wrong, not the DUT).

**Benefits.** (b) is independent of depth in state bits (the address logic still scales logarithmically).

**Limitations.** (a) cannot find bugs that need more words or high address bits (aliasing at word 128). (b) proves single-address properties only; ordering between two addresses needs two tracked words.

**Unsoundness.** (a) is an UNDER-approximation of the address space: it is not a proof for depth 256 without a separate argument (parametric symmetry, checked decoder). (b) over-approximates, so its safety proofs transfer, given the single-address property form.

**Debugging.** Confirm `tracked_idx == sym_addr` in the trace; a mismatch means the connecting assumption is missing and the CEX is spurious.

Run (repository root): `jg -fpv -batch -tcl abstraction/04_memory_abstraction/run.tcl`

Proof results stated above are EXPECTED outcomes; confirm them in your tool run.
