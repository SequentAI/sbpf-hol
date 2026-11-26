(* Replay the recorded V0 interpreter outcomes with cv_eval. A difference
   in the result, instruction count, registers, PC or modified bytes fails
   the build. SIMD-0460 cases use their own recorded outcomes. *)
Theory sbpfDiffCvTest
Ancestors
  sbpfDiffTest
Libs
  cv_transLib wordsLib sbpfDiffCases sbpfDiffCasesVasa

(* Every feature off: V0 runs, SIMD-0460 and direct mapping are off. *)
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
  val result_ty = “:result”
  val results = ref (Redblackmap.mkDict String.compare)
  fun result s =
    case Redblackmap.peek (!results, s) of
      SOME t => t
    | NONE =>
        let val t = Parse.Term [QUOTE ("(" ^ s ^ ") : result")]
        in results := Redblackmap.insert (!results, s, t); t end
in
  fun case_term ({text, functions, input, budget, result = r, count, regs,
                  stack, heap, input_out, ...} : sbpfDiffCases.test_case) =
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

fun failed_cases vasa feat cases =
  let val case_ty = type_of (case_term (hd cases)) in
    List.concat (map (fn batch =>
      let
        val tm = listSyntax.mk_list (map case_term batch, case_ty)
        val th = cv_eval “failures ^vasa ^feat 0 ^tm”
        val ns = map numSyntax.int_of_term (fst (listSyntax.dest_list (rhs (concl th))))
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

val () = report "" sbpfDiffCases.cases (failed_cases F all_off sbpfDiffCases.cases);

(* agave 4.4.1 reads `account_data_direct_mapping` only under SIMD-0460, so with
   SIMD-0460 off every case runs again with it on and must give the same outcome *)
val () = report " with direct mapping on" sbpfDiffCases.cases
  (failed_cases F “^all_off with account_data_direct_mapping := T” sbpfDiffCases.cases);

val vasa_on = “^all_off with virtual_address_space_adjustments := T”;
val vasa_cases = sbpfDiffCasesVasa.cases;
val () = report " with SIMD-0460" vasa_cases (failed_cases T vasa_on vasa_cases);
