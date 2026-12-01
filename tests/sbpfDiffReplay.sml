(* Replays one version's recorded interpreter outcomes with cv_eval, for
   `sbpfDiffCvTest` (V0), `sbpfDiffCvTestV1` and `sbpfDiffCvTestV3`. A difference in the result,
   instruction count, registers, PC or modified bytes fails the build.
   SIMD-0460 cases use their own recorded outcomes. *)
structure sbpfDiffReplay =
struct

open HolKernel boolLib bossLib wordsLib cv_transLib sbpfDiffTestTheory

(* A recorded case, as each version's `sbpfDiffCases` file declares it *)
type test_case =
  {name : string, text : string list, functions : (string * int) list,
   input : int list, budget : int, result : string, count : int,
   regs : string list option, stack : (int * int) list,
   heap : (int * int) list, input_out : (int * int) list}

(* Every feature off: V0 to V3 run, SIMD-0460 and direct mapping are off. *)
val all_off =
  let val ctor = hd (TypeBase.constructors_of “:features”)
      val n = length (fst (strip_fun (type_of ctor)))
  in list_mk_comb (ctor, List.tabulate (n, K F)) end;

local
  fun num s = numSyntax.mk_numeral (Arbnum.fromString s)
  fun w64 s = wordsSyntax.mk_wordi (Arbnum.fromString s, 64)
  fun inum i = numSyntax.term_of_int i
  fun list ty f xs = listSyntax.mk_list (map f xs, ty)
  fun ipair (a, b) = pairSyntax.mk_pair (inum a, inum b)
  val np = “:num # num”
  val results = ref (Redblackmap.mkDict String.compare)
  fun result s =
    case Redblackmap.peek (!results, s) of
      SOME t => t
    | NONE =>
        let val t = Parse.Term [QUOTE ("(" ^ s ^ ") : result")]
        in results := Redblackmap.insert (!results, s, t); t end
in
  fun case_term ({text, functions, input, budget, result = r, count, regs,
                  stack, heap, input_out, ...} : test_case) =
    pairSyntax.list_mk_pair
      [list “:word64” w64 text,
       list np (fn (k, pc) => pairSyntax.mk_pair (num k, inum pc)) functions,
       list “:word8” (fn i => wordsSyntax.mk_wordii (i, 8)) input,
       inum budget, result r, inum count,
       (case regs of
          NONE => optionSyntax.mk_none “:word64 list”
        | SOME rs => optionSyntax.mk_some (list “:word64” w64 rs)),
       list np ipair stack, list np ipair heap, list np ipair input_out]
end;

fun chunks n [] = []
  | chunks n xs =
      if length xs <= n then [xs]
      else List.take (xs, n) :: chunks n (List.drop (xs, n));

fun failed_cases ver vasa feat cases =
  let val case_ty = type_of (case_term (hd cases)) in
    List.concat (map (fn batch =>
      let
        val tm = listSyntax.mk_list (map case_term batch, case_ty)
        val th = cv_eval “failures ^ver ^vasa ^feat 0 ^tm”
        val ns = map numSyntax.int_of_term (fst (listSyntax.dest_list (rhs (concl th))))
        (* Collect each batch's garbage: left to itself, Poly/ML grows its
           heap past 12 GB over a version's three replays. *)
        val () = PolyML.fullGC ()
      in map (fn i => #name (List.nth (batch, i))) ns end)
      (chunks 200 cases))
  end;

fun report what cases failed =
  if null failed then
    print ("sbpfDiffCvTest: " ^ Int.toString (length cases) ^ "/" ^
           Int.toString (length cases) ^ " cases" ^ what ^ " agree with solana-sbpf\n")
  else
    raise Fail ("sbpfDiffCvTest: " ^ Int.toString (length failed) ^ " of " ^
                Int.toString (length cases) ^ " cases" ^ what ^ " disagree: " ^
                String.concatWith ", " (List.take (failed, Int.min (50, length failed))));

(* V0 execution disabled: only V3 runs (agave `syscalls/src/lib.rs:333-339`) *)
val v0_off = “^all_off with disable_sbpf_v0_execution := T”;

(* The cases under the features `base`, again with direct mapping on (agave
   4.4.1 reads `account_data_direct_mapping` only under SIMD-0460, so the
   outcome must not change), and the SIMD-0460 cases with it on *)
fun replay ver base what cases vasa_cases =
  (report what cases (failed_cases ver F base cases);
   report (what ^ " with direct mapping on") cases
     (failed_cases ver F “^base with account_data_direct_mapping := T” cases);
   report (what ^ " with SIMD-0460") vasa_cases
     (failed_cases ver T “^base with virtual_address_space_adjustments := T” vasa_cases));

end
