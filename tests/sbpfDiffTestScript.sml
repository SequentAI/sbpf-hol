(* Program, input state and comparisons for instruction-level differential tests. *)
Theory sbpfDiffTest
Ancestors
  sbpfIsaCv cv_std
Libs
  cv_transLib wordsLib

Definition test_heap_size_def:
  test_heap_size = 32768n
End

Definition slots_of_def:
  slots_of i [] m = m ∧
  slots_of i ((w:word64)::ws) m = slots_of (i + 1) ws (insert i w m)
End

Definition text_bytes_def:
  text_bytes i [] m = m ∧
  text_bytes i ((w:word64)::ws) m = text_bytes (i + 8) ws (write_le m i 8 (w2n w))
End

Definition functions_of_def:
  functions_of [] m = m ∧
  functions_of ((k,pc)::fs) m = functions_of fs (insert k (pc:num) m)
End

Definition test_prog_def:
  test_prog text fns =
    <| text := slots_of 0 text LN; text_len := LENGTH text;
       text_vaddr := n2w mm_region_size; functions := functions_of fns LN;
       syscalls := LN |>
End

(* The read-only text for a program created directly from instruction bytes. *)
Definition test_text_region_def:
  test_text_region text =
    <| vaddr := n2w mm_region_size; len := 8 * LENGTH text;
       bytes := text_bytes 0 text LN; writable := F; gap := 0;
       grow := 0; direct := F |>
End

Definition count_nonzero_def:
  count_nonzero [] = 0n ∧
  count_nonzero ((i:num, b:word8)::xs) = (if b = 0w then 0 else 1) + count_nonzero xs
End

Definition bytes_at_def:
  bytes_at m [] = T ∧
  bytes_at m ((i, b)::xs) = (get_byte m i = n2w b ∧ bytes_at m xs)
End

(* `m` holds exactly the nonzero bytes `exp` (offsets distinct) *)
Definition bytes_match_def:
  bytes_match m exp ⇔ bytes_at m exp ∧ count_nonzero (toAList m) = LENGTH exp
End

Definition test_input_bytes_def:
  test_input_bytes i [] m = m ∧
  test_input_bytes i ((b:word8)::bs) m =
    test_input_bytes (i + 1) bs (if b = 0w then m else insert i b m)
End

(* The interpreter starts at slot 0 with one input region, r2 = 0 and a
   fresh meter. The stack has gaps only when SIMD-0460 is off. *)
Definition test_state_def:
  test_state vasa text input budget =
    <| regs := [0w; n2w (4 * mm_region_size)] ++ REPLICATE 8 0w ++
               [n2w (stack_start + stack_frame_size)];
       pc := 0w; frames := []; due := 0; budget := budget;
       mem := [test_text_region text;
               <| vaddr := n2w stack_start; len := max_call_depth * stack_frame_size;
                  bytes := LN; writable := T;
                  gap := if vasa then 0 else stack_frame_size;
                  grow := 0; direct := F |>;
               <| vaddr := n2w (3 * mm_region_size); len := test_heap_size;
                  bytes := LN; writable := T; gap := 0; grow := 0; direct := F |>;
               <| vaddr := n2w (4 * mm_region_size); len := LENGTH input;
                  bytes := test_input_bytes 0 input LN; writable := T;
                  gap := 0; grow := 0; direct := F |>] |>
End

(* `test_state` for `ver`: without stack gaps where the version has none,
   with the read-only text at address 0 under `enable_lower_rodata_vaddr`
   (`elf.rs:490-498`; the text's own address, which `callx` subtracts,
   stays at 0x1_0000_0000), and with r10 at the stack's end under
   `manual_stack_frame_bump` (`vm.rs:382-386`) *)
Definition test_state_at_def:
  test_state_at ver vasa text input budget =
    let st0 = test_state (vasa ∨ ¬stack_frame_gaps ver) text input budget;
        st = if enable_lower_rodata_vaddr ver then
               st0 with mem := (test_text_region text with vaddr := 0w) :: TL st0.mem
             else st0 in
    if manual_stack_frame_bump ver then
      write_reg 10 (n2w (stack_start + max_call_depth * stack_frame_size)) st
    else st
End

Definition check_case_def:
  check_case ver vasa feat (text, fns, input, budget, expected, count, regs, stack, heap, inp) ⇔
    case exec ver feat (test_prog text fns) (test_state_at ver vasa text input budget) of
    | (st, r) =>
        r = expected ∧ st.due = count ∧
        (case regs of NONE => T | SOME rs => st.regs ++ [st.pc] = rs) ∧
        (case st.mem of
         | [_; s; h; i] =>
             bytes_match s.bytes stack ∧ bytes_match h.bytes heap ∧
             bytes_match i.bytes inp
         | _ => F)
End

(* The positions of the cases that disagree *)
Definition failures_def:
  failures ver vasa feat n [] = [] ∧
  failures ver vasa feat n (c::cs) =
    (if check_case ver vasa feat c then [] else [n:num]) ++ failures ver vasa feat (n + 1) cs
End

val () = cv_auto_trans failures_def;
