(* The feature sets the replays and `sbpfVersionTest` run under *)
structure sbpfFeatures =
struct

open HolKernel boolLib sbpfIsaTheory

(* Every feature off: V0 to V3 run, SIMD-0460 and direct mapping are off. *)
val all_off =
  let val ctor = hd (TypeBase.constructors_of “:features”)
      val n = length (fst (strip_fun (type_of ctor)))
  in list_mk_comb (ctor, List.tabulate (n, K F)) end;

(* V0 execution disabled: only V3 runs (agave `syscalls/src/lib.rs:333-339`) *)
val v0_off = “^all_off with disable_sbpf_v0_execution := T”;

end
