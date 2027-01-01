(*
  The model against solana-sbpf 0.27.0's own description of each version,
  recorded in `sbpfVersionTable`:

  - `flags_<ver>`, for every version: every per-version flag
    (`program.rs:46-110`) has the recorded value;

  and for each version the model executes (`supported` with every feature
  off), whose rows alone record opcodes and probes:

  - `opcodes_<ver>`: `known_opcode` holds of exactly the opcodes
    `RequisiteVerifier` accepts (`opcode_failures` is empty);
  - each recorded probe slot decodes exactly when the verifier accepts
    it;
  - every accepted opcode is the opcode of some slot in that version's
    recorded instruction cases, which `sbpfDiffCvTest` replays.

  A disagreement fails the build.
*)
Theory sbpfVersionTest
Ancestors
  sbpfIsa sbpfIsaCv cv_std
Libs
  cv_transLib wordsLib sbpfFeatures sbpfVersionTable sbpfDiffCases sbpfDiffCasesV1 sbpfDiffCasesV2
  sbpfDiffCasesV3

(* The positions of the probes on which `decode` and the verifier disagree *)
Definition slot_failures_def:
  slot_failures ver n [] = [] ∧
  slot_failures ver n ((w, next, ok)::ps) =
    (if IS_SOME (decode ver w next) = ok then [] else [n:num]) ++
    slot_failures ver (n + 1) ps
End

val () = cv_auto_trans slot_failures_def;

(* The opcodes below 256 on which `known_opcode` and the list `ops` of the
   opcodes the verifier accepts disagree *)
Definition opcode_failures_def:
  opcode_failures ver ops =
    FILTER (λopc. ¬(known_opcode ver opc ⇔ MEM opc ops)) (COUNT_LIST 256)
End

val () = cv_auto_trans opcode_failures_def;

fun w64 s = wordsSyntax.mk_wordi (Arbnum.fromString s, 64);

(* The recorded instruction cases of each version *)
fun case_texts "V0" = map #text sbpfDiffCases.cases
  | case_texts "V1" = map #text sbpfDiffCasesV1.cases
  | case_texts "V2" = map #text sbpfDiffCasesV2.cases
  | case_texts "V3" = map #text sbpfDiffCasesV3.cases
  | case_texts v = raise Fail ("sbpfVersionTest: no cases for " ^ v);

(* The opcodes of a program's slots, skipping each `lddw`'s second slot *)
fun text_opcodes [] = []
  | text_opcodes (w :: ws) =
      let val opc = Arbnum.toInt (Arbnum.mod (Arbnum.fromString w, Arbnum.fromInt 256))
      in opc :: text_opcodes (if opc = 0x18 andalso not (null ws) then tl ws else ws) end;

(* The model's per-version flags; a row must give each exactly once *)
val flag_names =
  ["manual_stack_frame_bump", "stack_frame_gaps", "enable_pqr",
   "explicit_sign_extension_of_results", "swap_sub_reg_imm_operands",
   "disable_neg", "callx_uses_src_reg", "disable_lddw", "disable_le",
   "move_memory_instruction_classes", "static_syscalls",
   "enable_stricter_elf_headers", "enable_lower_rodata_vaddr", "enable_jmp32",
   "callx_uses_dst_reg"];

fun sorted xs = Listsort.sort String.compare xs;

fun check_flags version flags =
  let
    val () =
      if sorted (map #1 flags) = sorted flag_names then () else
      raise Fail ("sbpfVersionTest: " ^ version ^ ": the row's flags are not the model's 15")
    val ver = Parse.Term [QUOTE version]
    fun flag (name, b) =
      let val t = mk_comb (Parse.Term [QUOTE name], ver) in if b then t else mk_neg t end
  in EQT_ELIM (EVAL (list_mk_conj (map flag flags))) end;

fun check_row ({version, flags, opcodes, slots} : sbpfVersionTable.version_row) =
  let
    val flags_th = check_flags version flags
    val ver = Parse.Term [QUOTE version]
    val executed = aconv (rhs (concl (EVAL “supported ^ver ^(sbpfFeatures.all_off)”))) T
  in
    if not executed then
      if null opcodes andalso null slots then
        (print ("sbpfVersionTest: " ^ version ^ ": " ^ Int.toString (length flags) ^
                " flags agree with solana-sbpf (not executed)\n");
         (version, flags_th, NONE))
      else raise Fail ("sbpfVersionTest: " ^ version ^
                       " is not executed but its row records opcodes or probes")
    else
  let
    val () =
      if null slots then raise Fail ("sbpfVersionTest: " ^ version ^ ": no probe slots")
      else ()
    val ops = listSyntax.mk_list (map numSyntax.term_of_int opcodes, “:num”)
    val opcodes_th = cv_eval “opcode_failures ^ver ^ops”
    val () =
      if listSyntax.is_nil (rhs (concl opcodes_th)) then () else
      raise Fail ("sbpfVersionTest: " ^ version ^ ": known_opcode and the verifier disagree on " ^
                  term_to_string (rhs (concl opcodes_th)))
    val probe_ty = “:word64 # word64 option # bool”
    fun probe (w, next, ok) =
      pairSyntax.list_mk_pair
        [w64 w,
         (case next of NONE => optionSyntax.mk_none “:word64”
                     | SOME n => optionSyntax.mk_some (w64 n)),
         if ok then T else F]
    (* in batches of 500, numbered from `i` *)
    fun failures _ [] = []
      | failures i ps =
          let
            val (b, rest) =
              if length ps <= 500 then (ps, [])
              else (List.take (ps, 500), List.drop (ps, 500))
            val tm = listSyntax.mk_list (map probe b, probe_ty)
            val th = cv_eval “slot_failures ^ver ^(numSyntax.term_of_int i) ^tm”
          in
            map numSyntax.int_of_term (fst (listSyntax.dest_list (rhs (concl th)))) @
            failures (i + 500) rest
          end
    val bad = failures 0 slots
    val () =
      if null bad then () else
      raise Fail ("sbpfVersionTest: " ^ version ^ ": decode and the verifier disagree on " ^
                  Int.toString (length bad) ^ " of " ^ Int.toString (length slots) ^
                  " probe slots, first " ^ #1 (List.nth (slots, hd bad)))
    val seen = List.concat (map text_opcodes (case_texts version))
    val missing = List.filter (fn opc => not (List.exists (fn x => x = opc) seen)) opcodes
    val () =
      if null missing then () else
      raise Fail ("sbpfVersionTest: no " ^ version ^ " case has the opcodes " ^
                  String.concatWith ", " (map Int.toString missing))
  in
    print ("sbpfVersionTest: " ^ version ^ ": " ^ Int.toString (length flags) ^
           " flags, " ^ Int.toString (length opcodes) ^ " opcodes, each in a recorded case, " ^
           Int.toString (length slots) ^ " probe slots agree with solana-sbpf\n");
    (version, flags_th, SOME opcodes_th)
  end
  end;

val checked = map check_row sbpfVersionTable.rows;

fun checked_th v sel =
  case List.find (fn (x, _, _) => x = v) checked of
    SOME row => sel row
  | NONE => raise Fail ("sbpfVersionTest: no recorded row for " ^ v);

fun opcodes_th v = valOf (checked_th v #3);

Theorem flags_V0 = checked_th "V0" #2
Theorem opcodes_V0 = opcodes_th "V0"
Theorem flags_V1 = checked_th "V1" #2
Theorem opcodes_V1 = opcodes_th "V1"
Theorem flags_V2 = checked_th "V2" #2
Theorem opcodes_V2 = opcodes_th "V2"
Theorem flags_V3 = checked_th "V3" #2
Theorem opcodes_V3 = opcodes_th "V3"
Theorem flags_V4 = checked_th "V4" #2

(* With V0 execution disabled only V3 runs; re-enabling it brings back V0
   to V2 (agave `syscalls/src/lib.rs:331-349`). V4 never runs. *)
val v0_off = sbpfFeatures.v0_off;
val v0_back = “^v0_off with reenable_sbpf_v0_execution := T”;

Theorem supported_v0_off = EQT_ELIM (EVAL
  “¬supported V0 ^v0_off ∧ ¬supported V1 ^v0_off ∧ ¬supported V2 ^v0_off ∧
   supported V3 ^v0_off ∧ ¬supported V4 ^v0_off ∧
   supported V0 ^v0_back ∧ supported V1 ^v0_back ∧ supported V2 ^v0_back ∧
   supported V3 ^v0_back ∧ ¬supported V4 ^v0_back”)
