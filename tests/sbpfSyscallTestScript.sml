(*
  Differential tests of `run`, the syscall-aware runner: every case in
  `sbpfSyscallCases`, `sbpfSyscallCasesV1` and `sbpfSyscallCasesV3`
  (recorded from solana-sbpf 0.24.0's interpreter at V0, V1 and V3, with
  upstream's test syscalls
  registered) runs under `run (test_sys ver)` with cv_eval, and must agree with the interpreter on the
  result, the instruction count, the registers and pc before the last
  instruction, and the bytes of the stack, heap and input regions. The
  build fails, naming the cases, if any disagree.

  `test_sys` models the test syscalls of solana-sbpf's `test_utils` crate
  (`test_utils/src/syscalls.rs` at v0.24.0) as registered when recording the cases.
  The environment `run` threads through is the syscall registry: key ↦
  which syscall. cv translation specialises `run` to `test_sys`; `run`
  itself is unchanged, so what runs here is `run`.
*)
Theory sbpfSyscallTest
Ancestors
  arithmetic sbpfIsa sbpfIsaCv sbpfDiffTest cv_std
Libs
  cv_transLib wordsLib sbpfSyscallCases sbpfSyscallCasesV1 sbpfSyscallCasesV3

Definition test_digit_def:
  test_digit (d:num) =
    if d < 8 then
      (if d < 4 then (if d < 2 then (if d = 0 then #"0" else #"1")
                      else if d = 2 then #"2" else #"3")
       else if d < 6 then (if d = 4 then #"4" else #"5")
       else if d = 6 then #"6" else #"7")
    else if d < 12 then
      (if d < 10 then (if d = 8 then #"8" else #"9")
       else if d = 10 then #"a" else #"b")
    else if d < 14 then (if d = 12 then #"c" else #"d")
    else if d = 14 then #"e" else #"f"
End

(* The test_digits of `n` in `base` (2..16), followed by `acc` *)
Definition test_digits_def:
  test_digits (base:num) n acc =
    if n < base ∨ base < 2 then test_digit n :: acc
    else test_digits base (n DIV base) (test_digit (n MOD base) :: acc)
Termination
  WF_REL_TAC ‘measure (λ(base,n,acc). n)’ >> rw[DIV_LESS]
End

Definition test_dec_def:
  test_dec n = test_digits 10 n ""
End

(* Rust's `{:#x}` *)
Definition test_hex_def:
  test_hex n = "0x" ++ test_digits 16 n ""
End

Definition test_int_dec_def:
  test_int_dec (i:int) = if i < 0 then "-" ++ test_dec (Num (-i)) else test_dec (Num i)
End

(* `AccessType`'s Display (sbpf `memory_region.rs:450-456`) *)
Definition test_access_str_def:
  test_access_str Load = "reading" ∧ test_access_str Store = "writing"
End

(* The names `generate_access_violation` gives (`memory_region.rs:1013-1020`) *)
Definition test_region_str_def:
  test_region_str Unallocated = "unallocated" ∧
  test_region_str ProgramRegion = "program" ∧
  test_region_str StackRegion = "stack" ∧
  test_region_str HeapRegion = "heap" ∧
  test_region_str InputRegion = "input" ∧
  test_region_str Allocated = "allocated"
End

(* `EbpfError`'s Display (sbpf `error.rs:28-77`) *)
Definition test_ebpf_error_str_def:
  test_ebpf_error_str e =
    case e of
    | ExceededMaxInstructions => "exceeded CUs meter at BPF instruction"
    | ExecutionOverrun =>
        "attempted to execute past the end of the text segment at BPF instruction"
    | DivideByZero => "divide by zero at BPF instruction"
    | UnsupportedInstruction => "unsupported BPF instruction"
    | CallDepthExceeded => "exceeded max BPF to BPF call depth"
    | CallOutsideTextSegment => "callx attempted to call outside of the text segment"
    | AccessViolation acc addr len r =>
        "Access violation " ++ test_access_str acc ++ " " ++ test_dec len ++
        " bytes at address " ++ test_hex (w2n addr) ++ " (in " ++ test_region_str r ++
        " region)"
    | StackAccessViolation acc addr len fr =>
        "Access violation in stack frame " ++ test_int_dec fr ++ " at address " ++
        test_hex (w2n addr) ++ " of size " ++ test_dec len
    | SyscallError s => "Syscall error: " ++ s
End

Definition test_arg_def:
  test_arg n (args:word64 list) = case DROP n args of [] => 0w | v::_ => v
End

(* `generate_access_violation` (sbpf `memory_region.rs:999-1027`) at `ver` *)
Definition test_violation_def:
  test_violation ver acc addr len mem =
    if manual_stack_frame_bump ver then region_violation acc addr len mem
    else access_violation acc addr len mem
End

(* `MemoryMapping::map` (sbpf `memory_region.rs:806-831`): the region and
   host offset of `len` bytes at `addr` *)
Definition test_map_mem_def:
  test_map_mem ver acc addr len mem =
    case find_region addr mem of
    | NONE => INR (test_violation ver acc addr len mem)
    | SOME r =>
        case translate acc r addr len of
        | NONE => INR (test_violation ver acc addr len mem)
        | SOME off => INL (r, off)
End

Datatype:
  test_syscall = MemFrob | GatherBytes | StrCmp | SyscallString | SyscallU64
End

Definition frob_def:
  frob m i 0 = m ∧
  frob m i (SUC n) = frob (insert i (get_byte m i ⊕ 42w) m) (i + 1) n
End

(* `SyscallStrCmp`'s loop over the bytes from host offsets `i` and `j`.
   Upstream reads on past the one byte it mapped, without bounds; past a
   region's end the model reads 0, and no case reads there. *)
Definition strcmp_def:
  strcmp ma (na:num) i mb (nb:num) j =
    let a = w2n (get_byte ma i); b = w2n (get_byte mb j) in
    if a = b ∧ a ≠ 0 ∧ i < na ∧ j < nb then strcmp ma na (i + 1) mb nb (j + 1)
    else if b ≤ a then a - b else b - a
Termination
  WF_REL_TAC ‘measure (λ(ma,na,i,mb,nb,j). na - i)’
End

(* One test syscall at `ver` on r1-r5 (`args`): r0 and the memory, or an
   error *)
Definition call_test_syscall_def:
  call_test_syscall ver s args mem =
    let a1 = test_arg 0 args; a2 = test_arg 1 args in
    case s of
    | GatherBytes =>
        INL (a1 ≪ 32 ‖ a2 ≪ 24 ‖ test_arg 2 args ≪ 16 ‖ test_arg 3 args ≪ 8 ‖ test_arg 4 args, mem)
    | SyscallU64 => INL (0w, mem)
    | SyscallString =>
        if a2 = 0w then INL (0w, mem) else
        (case test_map_mem ver Load a1 (w2n a2) mem of
         | INR e => INR e
         | INL _ => INL (0w, mem))
    | MemFrob =>
        if a2 = 0w then INL (0w, mem) else
        (case test_map_mem ver Store a1 (w2n a2) mem of
         | INR e => INR e
         | INL (r, off) =>
             INL (0w, replace_region (r with bytes := frob r.bytes off (w2n a2)) mem))
    | StrCmp =>
        if a1 = 0w ∨ a2 = 0w then INL (UINT_MAXw, mem) else
        (case test_map_mem ver Load a1 1 mem of
         | INR e => INR e
         | INL (ra, i) =>
             case test_map_mem ver Load a2 1 mem of
             | INR e => INR e
             | INL (rb, j) => INL (n2w (strcmp ra.bytes ra.len i rb.bytes rb.len j), mem))
End

(* The syscall registered at `k` in `env`, run: r0 or the error's text,
   and the memory *)
Definition test_call_def:
  test_call ver k args mem env =
    case lookup k env of
    | NONE => (INR "unregistered", mem)
    | SOME s =>
        case call_test_syscall ver s args mem of
        | INR e => (INR (test_ebpf_error_str e), mem)
        | INL (v, m) => (INL v, m)
End

(* The syscall environment for `run`: `env` maps each registered key to its
   syscall. None consumes compute units. *)
Definition test_sys_def:
  test_sys ver k args mem (left:num) env =
    let (r0, m) = test_call ver k args mem env in SOME (sys_result r0 m left env)
End

Definition run_test_def:
  run_test ver feat prog env st = run (test_sys ver) ver feat prog env st
End

(* `run_def` itself at `sys = test_sys ver`, folded into `run_test`, so the
   translation below runs `run`'s own equation *)
Theorem run_test_eq =
  let
    val th = SPEC_ALL run_def
    val (_, args) = strip_comb (lhs (concl th))
    val th = INST [hd (tl args) |-> “ver:version”] th
    val th = INST_TY_TERM (match_term (hd args) “test_sys ver”) th
  in
    GEN_ALL (CONV_RULE (DEPTH_CONV BETA_CONV)
               (REWRITE_RULE [GSYM run_test_def, LET_THM] th))
  end

val () = cv_auto_trans test_sys_def;

val run_test_pre_def = cv_auto_trans_pre "run_test_pre" run_test_eq;

Theorem run_test_pre[cv_pre]:
  ∀ver feat prog env st. run_test_pre ver feat prog env st
Proof
  ntac 3 gen_tac >>
  completeInduct_on ‘st.budget - st.due’ >> rw[] >>
  simp[Once run_test_pre_def] >> rw[] >>
  first_x_assum irule >> drule exec_syscall >> rw[] >>
  BasicProvers.every_case_tac >>
  gvs[advance_def, call_internal_def, goto_def, push_frame_def, write_reg_def,
      AllCaseEqs()]
QED

(* The test layout: sbpfDiffTest's, with the syscalls registered *)

Definition env_of_def:
  env_of [] = LN ∧
  env_of ((k,s)::ks) = insert k (s:test_syscall) (env_of ks)
End

Definition keys_of_def:
  keys_of [] = LN ∧
  keys_of ((k,s:test_syscall)::ks) = insert k () (keys_of ks)
End

(* The instruction count is what the meter consumed: `budget` less what
   remained at the last syscall, plus what the last stretch counted. *)
Definition check_sys_case_def:
  check_sys_case ver feat sys (text, fns, input, budget, expected, count, regs, stack, heap, inp) ⇔
    case run_test ver feat (test_prog text fns with syscalls := keys_of sys)
           (env_of sys) (test_state_at ver F text input budget) of
    | (st, r, _) =>
        r = expected ∧ budget - st.budget + st.due = count ∧
        (case regs of NONE => T | SOME rs => st.regs ++ [st.pc] = rs) ∧
        (case st.mem of
         | [_; s; h; i] =>
             bytes_match s.bytes stack ∧ bytes_match h.bytes heap ∧
             bytes_match i.bytes inp
         | _ => F)
End

(* The positions of the cases that disagree *)
Definition sys_failures_def:
  sys_failures ver feat sys n [] = [] ∧
  sys_failures ver feat sys n (c::cs) =
    (if check_sys_case ver feat sys c then [] else [n:num]) ++
    sys_failures ver feat sys (n + 1) cs
End

val () = cv_auto_trans sys_failures_def;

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
in
  fun sys_term syscalls =
    list “:num # test_syscall”
      (fn (k, s) => pairSyntax.mk_pair (num k, Parse.Term [QUOTE s])) syscalls
  fun case_term ({text, functions, input, budget, result = r, count, regs,
                  stack, heap, input_out, ...} : sbpfSyscallCases.test_case) =
    pairSyntax.list_mk_pair
      [list “:word64” w64 text,
       list np (fn (k, pc) => pairSyntax.mk_pair (num k, inum pc)) functions,
       list “:word8” (fn i => wordsSyntax.mk_wordii (i, 8)) input,
       inum budget, Parse.Term [QUOTE ("(" ^ r ^ ") : result")], inum count,
       (case regs of
          NONE => optionSyntax.mk_none “:word64 list”
        | SOME rs => optionSyntax.mk_some (list “:word64” w64 rs)),
       list np ipair stack, list np ipair heap, list np ipair input_out]
end;

(* V0 execution disabled: only V3 runs (agave `syscalls/src/lib.rs:333-339`) *)
val v0_off = “^all_off with disable_sbpf_v0_execution := T”;

(* agave 4.4.1 reads `account_data_direct_mapping` only under SIMD-0460, which is
   off here, so every case runs under the features `base` and again with it
   on, and must give the same outcome *)
fun replay ver base what syscalls cases =
  let
    val sys = sys_term syscalls
    val case_ty = type_of (case_term (hd cases))
    val tm = listSyntax.mk_list (map case_term cases, case_ty)
    fun failures (tag, feat) =
      let
        val th = cv_eval “sys_failures ^ver ^feat ^sys 0 ^tm”
        val ns = map numSyntax.int_of_term (fst (listSyntax.dest_list (rhs (concl th))))
      in map (fn i => #name (List.nth (cases, i)) ^ tag) ns end
    val failed = List.concat (map failures
      [("", base),
       (" (direct mapping on)", “^base with account_data_direct_mapping := T”)])
  in
    if null failed then
      print ("sbpfSyscallTest: " ^ Int.toString (length cases) ^ "/" ^
             Int.toString (length cases) ^ " cases" ^ what ^ " agree with solana-sbpf\n")
    else
      raise Fail ("sbpfSyscallTest: " ^ Int.toString (length failed) ^ " of " ^
                  Int.toString (length cases) ^ " cases" ^ what ^ " disagree: " ^
                  String.concatWith ", " (List.take (failed, Int.min (50, length failed))))
  end;

val () = replay “V0” all_off "" sbpfSyscallCases.syscalls sbpfSyscallCases.cases;
val () = replay “V1” all_off " at V1" sbpfSyscallCasesV1.syscalls sbpfSyscallCasesV1.cases;
val () = replay “V3” v0_off " at V3" sbpfSyscallCasesV3.syscalls sbpfSyscallCasesV3.cases;
