(*
  The sBPF instruction set.

  Reference: solana-sbpf 0.24.0 (a275924d) `src/interpreter.rs`, `src/ebpf.rs`,
  `src/memory_region.rs`, `src/vm.rs`, under the `Config` agave v4.4.1
  (5bb30402) builds in `syscalls/src/lib.rs:313-358`. sBPF V0, V1, V2 and
  V3 are implemented. V4, and every feature regime the model does not
  implement, gives `Unsupported`.

  `exec` runs instructions until the program exits, fails or reaches a
  syscall; `run` also performs syscalls through the environment parameter
  `sys`.
*)
Theory sbpfIsa
Ancestors
  words sptree integer string
Libs
  wordsLib

(* ------------------------------------------------------------------------
   Version and features
   ------------------------------------------------------------------------ *)

Datatype:
  version = V0 | V1 | V2 | V3 | V4
End

(* The per-version flags, sbpf `program.rs:28-94`, word for word. sbpf's
   `Reserved` version is not modelled, so `≥ V3` is V3 or V4. *)
Definition manual_stack_frame_bump_def:
  manual_stack_frame_bump ver ⇔ ver = V1 ∨ ver = V2
End

Definition stack_frame_gaps_def:
  stack_frame_gaps ver ⇔ ver = V0
End

Definition enable_pqr_def:
  enable_pqr ver ⇔ ver = V2
End

Definition explicit_sign_extension_of_results_def:
  explicit_sign_extension_of_results ver ⇔ ver = V2
End

Definition swap_sub_reg_imm_operands_def:
  swap_sub_reg_imm_operands ver ⇔ ver = V2
End

Definition disable_neg_def:
  disable_neg ver ⇔ ver = V2
End

Definition callx_uses_src_reg_def:
  callx_uses_src_reg ver ⇔ ver = V2
End

Definition disable_lddw_def:
  disable_lddw ver ⇔ ver = V2
End

Definition disable_le_def:
  disable_le ver ⇔ ver = V2
End

Definition move_memory_instruction_classes_def:
  move_memory_instruction_classes ver ⇔ ver = V2
End

Definition static_syscalls_def:
  static_syscalls ver ⇔ ver = V3 ∨ ver = V4
End

Definition enable_stricter_elf_headers_def:
  enable_stricter_elf_headers ver ⇔ ver = V3 ∨ ver = V4
End

Definition enable_lower_rodata_vaddr_def:
  enable_lower_rodata_vaddr ver ⇔ ver = V3 ∨ ver = V4
End

Definition enable_jmp32_def:
  enable_jmp32 ver ⇔ ver = V3 ∨ ver = V4
End

Definition callx_uses_dst_reg_def:
  callx_uses_dst_reg ver ⇔ ver = V3 ∨ ver = V4
End

(* agave v4.4.1 `svm-feature-set/src/lib.rs:3-54`, field for field *)
Datatype:
  features = <|
    move_precompile_verification_to_svm : bool;
    virtual_address_space_adjustments : bool;
    account_data_direct_mapping : bool;
    enable_bpf_loader_set_authority_checked_ix : bool;
    deplete_cu_meter_on_vm_failure : bool;
    abort_on_invalid_curve : bool;
    blake3_syscall_enabled : bool;
    curve25519_syscall_enabled : bool;
    disable_fees_sysvar : bool;
    disable_sbpf_v0_execution : bool;
    disable_sbpf_v0_v1_v2_deployment : bool;
    enable_alt_bn128_compression_syscall : bool;
    enable_alt_bn128_syscall : bool;
    enable_big_mod_exp_syscall : bool;
    enable_get_epoch_stake_syscall : bool;
    enable_poseidon_syscall : bool;
    get_sysvar_syscall_enabled : bool;
    last_restart_slot_sysvar : bool;
    reenable_sbpf_v0_execution : bool;
    remaining_compute_units_syscall_enabled : bool;
    remove_bpf_loader_incorrect_program_id : bool;
    move_stake_and_move_lamports_ixs : bool;
    deprecate_legacy_vote_ixs : bool;
    simplify_alt_bn128_syscall_error_codes : bool;
    fix_alt_bn128_multiplication_input_length : bool;
    increase_tx_account_lock_limit : bool;
    formalize_loaded_transaction_data_size : bool;
    disable_zk_elgamal_proof_program : bool;
    reenable_zk_elgamal_proof_program : bool;
    delay_commission_updates : bool;
    raise_cpi_nesting_limit_to_8 : bool;
    increase_cpi_account_info_limit : bool;
    poseidon_enforce_padding : bool;
    fix_alt_bn128_pairing_length_check : bool;
    alt_bn128_little_endian : bool;
    create_account_allow_prefund : bool;
    bls_pubkey_management_in_vote_account : bool;
    enable_alt_bn128_g2_syscalls : bool;
    commission_rate_in_basis_points : bool;
    custom_commission_collector : bool;
    enable_bls12_381_syscall : bool;
    block_revenue_sharing : bool;
    vote_account_initialize_v2 : bool;
    direct_account_pointers_in_program_input : bool;
    loader_v3_minimum_extend_program_size : bool;
    enable_sha512_syscall : bool;
    relax_post_exec_min_balance_check : bool;
    define_ltds_fee_only_semantics : bool;
    relax_fee_payer_constraint : bool;
    loader_v3_set_program_data_to_elf_length : bool;
    loaderv3_programdata_size_floor : bool
  |>
End

(* The supported feature configurations. SIMD-0460 (`virtual_address_space_adjustments`)
   switches off stack gaps and aligned memory mapping (agave
   `syscalls/src/lib.rs:347,357`) and splits the input into several regions
   (`serialization.rs:150-205`); the memory regions (`find_region`,
   `mem_store`) and `stack_stride` carry that regime, so execution supports either layout. Direct
   mapping (`account_data_direct_mapping`) is read only where SIMD-0460 is on
   too (program-runtime `serialization.rs:163-192, 366, 470-479, 524,
   672-681`, `cpi.rs:306, 1100-1123, 1172, 1229, 1266`, transaction-context
   `transaction.rs:689`; program-runtime `vm.rs:206` and `cpi.rs:353, 464,
   806` only fetch the flag and pass it to those), so with SIMD-0460 off it
   changes nothing and is ignored; with both on, an account's data region
   maps the account's own data (`direct` regions). agave enables V0 to V3
   unless `disable_sbpf_v0_execution` holds without
   `reenable_sbpf_v0_execution`, and then only V3 (`syscalls/src/lib.rs:333-339`);
   all four are modelled. *)
Definition supported_def:
  supported ver feat ⇔
    ver = V3 ∨
    (ver = V0 ∨ ver = V1 ∨ ver = V2) ∧
    (¬feat.disable_sbpf_v0_execution ∨ feat.reenable_sbpf_v0_execution)
End

Theorem supported_V0:
  supported V0 feat ⇔
    ¬feat.disable_sbpf_v0_execution ∨ feat.reenable_sbpf_v0_execution
Proof
  rw[supported_def]
QED

(* ------------------------------------------------------------------------
   Runtime constants: agave's `Config`, with sbpf's address layout
   ------------------------------------------------------------------------ *)

(* agave `syscalls/src/lib.rs:344`, from the compute budget's default
   (`program-runtime/src/execution_budget.rs`, MAX_CALL_DEPTH) *)
Definition max_call_depth_def:
  max_call_depth = 64n
End

(* agave `syscalls/src/lib.rs:345`, the compute budget's STACK_FRAME_SIZE *)
Definition stack_frame_size_def:
  stack_frame_size = 4096n
End

(* sbpf `ebpf.rs:41-51` *)
Definition mm_region_size_def:
  mm_region_size = 4294967296n
End

Definition stack_start_def:
  stack_start = 2 * mm_region_size
End

(* ------------------------------------------------------------------------
   Instructions
   ------------------------------------------------------------------------ *)

Datatype:
  alu = Add | Sub | Mul | Div | Or | And | Lsh | Rsh | Mod | Xor | Mov | Arsh
End

Datatype:
  cond = Jeq | Jgt | Jge | Jset | Jne | Jsgt | Jsge | Jlt | Jle | Jslt | Jsle
End

(* The product, quotient and remainder operations of `enable_pqr`
   (`ebpf.rs:160-176`) *)
Datatype:
  pqr = Uhmul | Udiv | Urem | Lmul | Shmul | Sdiv | Srem
End

(* An immediate is kept sign-extended to 64 bits, as sbpf's `insn.imm: i64`. *)
Datatype:
  operand = Imm word64 | Reg num
End

(* Register numbers are 0..10; sizes are in bytes; offsets are sign-extended.
   `LdxF` and `StF` are `Ldx` and `St` under `manual_stack_frame_bump`, where
   a failed access names its region even on the stack
   (`memory_region.rs:1009`). `Jmp32` compares the low 32 bits
   (`enable_jmp32`). `StaticCall src imm` is `call imm` under
   `static_syscalls`, with its source register field. The V2 forms:
   `Alu32x` is a 32-bit ALU operation under
   `explicit_sign_extension_of_results`, `Rsub32`/`Rsub64` the `sub imm` of
   `swap_sub_reg_imm_operands` (`Rsub32` zero-extends its result: V2, the one
   version that swaps, has `explicit_sign_extension_of_results`), `Hor64` the
   `hor64` of `disable_lddw`, and
   `Pqr32`/`Pqr64` the `enable_pqr` class. *)
Datatype:
  inst = Alu32 alu num operand
       | Alu64 alu num operand
       | Neg32 num
       | Neg64 num
       | Le num num
       | Be num num
       | Lddw num word64
       | Ldx num num num word64
       | St num num word64 operand
       | Ja word64
       | Jmp cond num operand word64
       | Call word32
       | Callx num
       | Exit
       | LdxF num num num word64
       | StF num num word64 operand
       | Jmp32 cond num operand word64
       | StaticCall num word64
       | Alu32x alu num operand
       | Rsub32 num word64
       | Rsub64 num word64
       | Hor64 num word64
       | Pqr32 pqr num operand
       | Pqr64 pqr num operand
End

(* The fields of an instruction slot, as `ebpf::get_insn_unchecked`. *)
Definition slot_opc_def:
  slot_opc (w:word64) = w2n w MOD 256
End

Definition slot_dst_def:
  slot_dst (w:word64) = (w2n w DIV 256) MOD 16
End

Definition slot_src_def:
  slot_src (w:word64) = (w2n w DIV 4096) MOD 16
End

Definition slot_off_def:
  slot_off (w:word64) : word64 = sw2sw (n2w ((w2n w DIV 65536) MOD 65536) : word16)
End

Definition slot_imm_def:
  slot_imm (w:word64) : word64 = sw2sw (n2w (w2n w DIV 4294967296) : word32)
End

Definition alu_of_def:
  alu_of (n:num) =
    if n = 0 then SOME Add else if n = 1 then SOME Sub else
    if n = 2 then SOME Mul else if n = 3 then SOME Div else
    if n = 4 then SOME Or else if n = 5 then SOME And else
    if n = 6 then SOME Lsh else if n = 7 then SOME Rsh else
    if n = 9 then SOME Mod else if n = 10 then SOME Xor else
    if n = 11 then SOME Mov else if n = 12 then SOME Arsh else NONE
End

Definition cond_of_def:
  cond_of (n:num) =
    if n = 1 then SOME Jeq else if n = 2 then SOME Jgt else
    if n = 3 then SOME Jge else if n = 4 then SOME Jset else
    if n = 5 then SOME Jne else if n = 6 then SOME Jsgt else
    if n = 7 then SOME Jsge else if n = 10 then SOME Jlt else
    if n = 11 then SOME Jle else if n = 12 then SOME Jslt else
    if n = 13 then SOME Jsle else NONE
End

(* The operation field of a `BPF_PQR` opcode, its top three bits *)
Definition pqr_of_def:
  pqr_of (n:num) =
    if n = 1 then SOME Uhmul else if n = 2 then SOME Udiv else
    if n = 3 then SOME Urem else if n = 4 then SOME Lmul else
    if n = 5 then SOME Shmul else if n = 6 then SOME Sdiv else
    if n = 7 then SOME Srem else NONE
End

(* The memory opcodes of `move_memory_instruction_classes` (`ebpf.rs:240-262`):
   loads in the 32-bit ALU class, stores in the 64-bit one *)
Definition moved_load_def:
  moved_load = [0x2c; 0x3c; 0x8c; 0x9c] : num list
End

Definition moved_store_def:
  moved_store = [0x27; 0x37; 0x87; 0x97; 0x2f; 0x3f; 0x8f; 0x9f] : num list
End

(* Opcodes of V0 to V3, as the interpreter's match arms for them
   (`interpreter.rs`): V1 changes no opcode; V2 drops `lddw`, `neg`, `le`,
   the 32- and 64-bit `mul`, `div` and `mod` and the memory classes, and
   adds `hor64`, the moved memory opcodes and the PQR class (there is no
   32-bit `uhmul` or `shmul`, `ebpf.rs:320-334`); V3 adds the 22 `jmp32`
   ones (`:489-511`). *)
Definition known_opcode_def:
  known_opcode ver opc ⇔
    (ver = V0 ∨ ver = V1 ∨ ver = V2 ∨ ver = V3) ∧
    ((¬disable_lddw ver ∧ opc = 0x18) ∨
     (¬move_memory_instruction_classes ver ∧
      MEM opc [0x61; 0x69; 0x71; 0x79; 0x62; 0x6a; 0x72; 0x7a;
               0x63; 0x6b; 0x73; 0x7b]) ∨
     (¬disable_neg ver ∧ MEM opc [0x84; 0x87]) ∨
     (¬disable_le ver ∧ opc = 0xd4) ∨
     MEM opc [0xdc; 0x05; 0x85; 0x8d; 0x95] ∨
     ((opc MOD 8 = 4 ∨ opc MOD 8 = 7) ∧ IS_SOME (alu_of (opc DIV 16)) ∧
      ¬(enable_pqr ver ∧ MEM (opc DIV 16) [2; 3; 9])) ∨
     (opc MOD 8 = 5 ∧ IS_SOME (cond_of (opc DIV 16))) ∨
     (enable_jmp32 ver ∧ opc MOD 8 = 6 ∧ IS_SOME (cond_of (opc DIV 16))) ∨
     (move_memory_instruction_classes ver ∧ MEM opc (moved_load ++ moved_store)) ∨
     (disable_lddw ver ∧ opc = 0xf7) ∨
     (enable_pqr ver ∧ opc MOD 8 = 6 ∧ IS_SOME (pqr_of (opc DIV 32)) ∧
      (opc DIV 16 MOD 2 = 0 ⇒ opc DIV 32 ≠ 1 ∧ opc DIV 32 ≠ 5)))
End

Definition size_of_def:
  size_of (opc:num) =
    let m = opc DIV 8 MOD 4 in
    if m = 0 then 4n else if m = 1 then 2 else if m = 2 then 1 else 8
End

Definition shift_ok_def:
  shift_ok bits (imm:word64) ⇔ w2n imm < bits
End

(* `decode ver w next` decodes the slot `w`, whose following slot is `next`
   (`NONE` past the end of the text). It is `NONE` on an opcode the version
   does not have and on every slot the verifier's per-instruction checks
   reject (sbpf `verifier.rs:172-220, 228-416`): registers, nonzero division
   immediates, shift ranges, `le`/`be` widths, `callx` registers (the
   source register under `callx_uses_src_reg`, the destination register
   under `callx_uses_dst_reg`, else the immediate), `lddw`'s second slot,
   and under `manual_stack_frame_bump` the 64-byte alignment of
   `add64 r10, imm` (`:184, 295-297`), the one write to r10 it allows. The
   verifier accepts `call imm` with any source register up to 10 (`:407`).
   Jump targets are the verifier's whole-program check and are not checked
   here. Under `explicit_sign_extension_of_results` the 32-bit `add` and
   `sub` and the register `mov32` are `Alu32x` (V2, the one version with it,
   has no `mul32`); the immediate `mov32` zero-extends at every version and
   stays `Alu32` (`interpreter.rs:314-319`).
   The 64-bit `uhmul`, `udiv` and `urem` zero-extend their immediate
   (`:191, 203, 217`). *)
Definition decode_def:
  decode ver (w:word64) (next:word64 option) =
    let opc = slot_opc w; dst = slot_dst w; src = slot_src w;
        off = slot_off w; imm = slot_imm w;
        store = MEM opc (if move_memory_instruction_classes ver then moved_store
                         else [0x62; 0x6a; 0x72; 0x7a; 0x63; 0x6b; 0x73; 0x7b]);
        bump = (manual_stack_frame_bump ver ∧ opc = 0x07 ∧ dst = 10) in
    if ¬known_opcode ver opc then NONE else
    if 10 < src ∨ (9 < dst ∧ ¬(store ∧ dst = 10) ∧ ¬bump) then NONE else
    if bump ∧ imm && 63w ≠ 0w then NONE else
    if move_memory_instruction_classes ver ∧ MEM opc (moved_load ++ moved_store) then
      (let n = if opc DIV 16 = 2 then 1 else if opc DIV 16 = 3 then 2
               else if opc DIV 16 = 8 then 4 else 8 in
       if MEM opc moved_load then SOME (LdxF n dst src off)
       else SOME (StF n dst off (if opc DIV 8 MOD 2 = 0 then Imm imm else Reg src)))
    else if opc = 0x18 then
      (case next of
       | SOME w2 =>
           if slot_opc w2 = 0 then
             SOME (Lddw dst (n2w (w2n imm MOD 4294967296 +
                                 4294967296 * (w2n (slot_imm w2) MOD 4294967296))))
           else NONE
       | NONE => NONE)
    else if opc = 0x84 then SOME (Neg32 dst)
    else if opc = 0x87 then SOME (Neg64 dst)
    else if opc = 0xd4 ∨ opc = 0xdc then
      (if MEM imm [16w; 32w; 64w] then
         SOME (if opc = 0xd4 then Le (w2n imm) dst else Be (w2n imm) dst)
       else NONE)
    else if opc = 0xf7 then SOME (Hor64 dst imm)
    else if opc = 0x05 then SOME (Ja off)
    else if opc = 0x85 then
      SOME (if static_syscalls ver then StaticCall src imm else Call (w2w imm))
    else if opc = 0x8d then
      (if callx_uses_src_reg ver then (if src < 10 then SOME (Callx src) else NONE)
       else if callx_uses_dst_reg ver then SOME (Callx dst)
       else if w2n imm < 10 then SOME (Callx (w2n imm)) else NONE)
    else if opc = 0x95 then SOME Exit
    else if opc MOD 8 = 1 then
      SOME (if manual_stack_frame_bump ver then LdxF (size_of opc) dst src off
            else Ldx (size_of opc) dst src off)
    else if opc MOD 8 = 2 ∨ opc MOD 8 = 3 then
      (let s = if opc MOD 8 = 2 then Imm imm else Reg src in
       SOME (if manual_stack_frame_bump ver then StF (size_of opc) dst off s
             else St (size_of opc) dst off s))
    else if enable_pqr ver ∧ opc MOD 8 = 6 then
      (case pqr_of (opc DIV 32) of
       | NONE => NONE
       | SOME p =>
           let is_imm = (opc DIV 8 MOD 2 = 0);
               is64 = (opc DIV 16 MOD 2 = 1) in
           if is_imm ∧ MEM p [Udiv; Urem; Sdiv; Srem] ∧ imm = 0w then NONE else
           let s = if ¬is_imm then Reg src
                   else if is64 ∧ MEM p [Uhmul; Udiv; Urem] then Imm (w2w (w2w imm : word32))
                   else Imm imm in
           SOME (if is64 then Pqr64 p dst s else Pqr32 p dst s))
    else if opc MOD 8 = 5 ∨ opc MOD 8 = 6 then
      (case cond_of (opc DIV 16) of
       | NONE => NONE
       | SOME c =>
           let s = if opc DIV 8 MOD 2 = 0 then Imm imm else Reg src in
           SOME (if opc MOD 8 = 5 then Jmp c dst s off else Jmp32 c dst s off))
    else
      case alu_of (opc DIV 16) of
      | NONE => NONE
      | SOME op =>
          let is_imm = (opc DIV 8 MOD 2 = 0);
              bits = if opc MOD 8 = 4 then 32 else 64n in
          if is_imm ∧ (op = Div ∨ op = Mod) ∧ imm = 0w then NONE else
          if is_imm ∧ MEM op [Lsh; Rsh; Arsh] ∧ ¬shift_ok bits imm then NONE else
          let s = if is_imm then Imm imm else Reg src in
          if is_imm ∧ op = Sub ∧ swap_sub_reg_imm_operands ver then
            SOME (if bits = 32 then Rsub32 dst imm else Rsub64 dst imm)
          else if bits = 32 ∧ explicit_sign_extension_of_results ver ∧
                  (op = Add ∨ op = Sub ∨ op = Mov ∧ ¬is_imm) then
            SOME (Alu32x op dst s)
          else SOME (if bits = 32 then Alu32 op dst s else Alu64 op dst s)
End

(* ------------------------------------------------------------------------
   Machine state
   ------------------------------------------------------------------------ *)

(* A memory region (`memory_region.rs:250`): `len` host bytes, absent bytes
   are zero. `gap` is 0 for a contiguous region, else the size of the
   unmapped gap after every `gap` mapped bytes, so the region spans
   `2 * len` addresses (`vm_addr_range`, `:334-341`). `grow` is the length a
   store past the end grows the region to (agave's access violation handler,
   `mem_store`), 0 where it has none. `direct` marks a region over an
   account's own data under direct mapping, not over the serialized input. *)
Datatype:
  region = <| vaddr : word64; len : num; bytes : word8 num_map;
              writable : bool; gap : num; grow : num; direct : bool |>
End
(* A call frame (`vm.rs` `CallFrame`): r6-r9, r10 and the return pc. *)
Datatype:
  frame = <| saved : word64 list; fp : word64; ret_pc : word64 |>
End

(* `regs` holds r0..r10. `due` counts instructions since the meter's last
   checkpoint `budget` (`EbpfVm::due_insn_count`, `previous_instruction_meter`). *)
Datatype:
  state = <| regs : word64 list; pc : word64; frames : frame list;
             due : num; budget : num; mem : region list |>
End

(* The text section as instruction slots, its address, the function
   registry (key ↦ pc) and the syscall registry's keys. *)
Datatype:
  program = <| text : word64 num_map; text_len : num; text_vaddr : word64;
               functions : num num_map; syscalls : num_set |>
End

Datatype:
  access = Load | Store
End

Datatype:
  region_name = Unallocated | ProgramRegion | StackRegion | HeapRegion
              | InputRegion | Allocated
End

(* sbpf `error.rs` `EbpfError`, the variants the interpreter raises at the versions modelled *)
Datatype:
  ebpf_error = ExceededMaxInstructions
             | ExecutionOverrun
             | DivideByZero
             | DivideOverflow
             | UnsupportedInstruction
             | CallDepthExceeded
             | CallOutsideTextSegment
             | AccessViolation access word64 num region_name
             | StackAccessViolation access word64 num int
             | SyscallError string
End

Datatype:
  result = Exited word64 | Failed ebpf_error | AtSyscall num | Unsupported
End

(* What one instruction does, before the meter's bookkeeping *)
Datatype:
  inst_result = Continue state | Stop result
End

(* `Halt st r`: `st` is the state the instruction started from, with the
   instruction counted if the meter let it run. *)
Datatype:
  step_result = Next state | Halt state result
End

(* `regs` always holds 11 registers; the 0 case is never reached. *)
Definition read_reg_def:
  read_reg n st = case DROP n st.regs of [] => 0w | v::_ => v
End

Definition write_reg_def:
  write_reg n v st = st with regs := LUPDATE v n st.regs
End

(* ------------------------------------------------------------------------
   Memory (`memory_region.rs`, as agave configures it)
   ------------------------------------------------------------------------ *)

(* The region an access at `addr` looks in: the last region of `addr`'s
   4 GiB slot that starts at or below it. With one region per slot at the
   slot's base (SIMD-0460 off) that is the aligned mapping's region
   (`AlignedMemoryMapping::find_region`, `:652-660`); with SIMD-0460 the
   input slot holds several sorted regions and it is the unaligned mapping's
   (`UnalignedMemoryMapping::find_region`, `:537-573`) for every address a
   region contains, and fails the same way elsewhere (`access_violation`). *)
Definition find_region_def:
  find_region (addr:word64) [] = NONE ∧
  find_region addr (r::rs) =
    case find_region addr rs of
    | SOME r' => SOME r'
    | NONE =>
        if w2n r.vaddr DIV mm_region_size = w2n addr DIV mm_region_size ∧
           w2n r.vaddr ≤ w2n addr
        then SOME r else NONE
End

Theorem find_region_mem:
  ∀mem. find_region addr mem = SOME r ⇒ MEM r mem ∧ w2n r.vaddr ≤ w2n addr
Proof
  Induct >> rw[find_region_def, AllCaseEqs()] >> gvs[]
QED

(* `vm_to_host_buffer` (`:374-405`): the host offset of an access *)
Definition host_offset_def:
  host_offset r (addr:word64) len =
    if w2n addr < w2n r.vaddr then NONE else
    let off = w2n addr - w2n r.vaddr in
    if r.gap = 0 then (if off + len ≤ r.len then SOME off else NONE)
    else if (off DIV r.gap) MOD 2 = 1 then NONE
    else let hoff = (off DIV r.gap) * r.gap DIV 2 + off MOD r.gap in
         if hoff + len ≤ r.len then SOME hoff else NONE
End

(* `map` (`:806-831`): a store needs a writable region *)
Definition translate_def:
  translate acc r addr len =
    if acc = Store ∧ ¬r.writable then NONE else host_offset r addr len
End

Definition region_contains_def:
  region_contains r (addr:word64) ⇔
    w2n r.vaddr ≤ w2n addr ∧
    w2n addr < w2n r.vaddr + (if r.gap = 0 then r.len else 2 * r.len)
End

(* `generate_access_violation` (`:999-1027`) without its stack-frame case,
   which `manual_stack_frame_bump` versions skip (`:1009`): the error names
   the 4 GiB slot of `addr`, or `Unallocated` outside every region. *)
Definition region_violation_def:
  region_violation acc (addr:word64) len mem =
    let name =
      case find_region addr mem of
      | SOME r =>
          if ¬region_contains r addr then Unallocated else
          let k = w2n addr DIV mm_region_size in
          if k = 1 then ProgramRegion else if k = 2 then StackRegion else
          if k = 3 then HeapRegion else if k = 4 then InputRegion else Allocated
      | NONE => Unallocated in
    AccessViolation acc addr len name
End

(* `generate_access_violation` for versions with fixed stack frames. The
   frame number is `(addr - stack_start) / stack_frame_size` in i64, rounded
   toward zero. *)
Definition access_violation_def:
  access_violation acc (addr:word64) len mem =
    let a = w2n addr;
        frame = if a < stack_start then -&((stack_start - a) DIV stack_frame_size)
                else &((a - stack_start) DIV stack_frame_size) : int in
    if a < 9223372036854775808 ∧ -1 ≤ frame ∧ frame ≤ &max_call_depth then
      StackAccessViolation acc addr len frame
    else region_violation acc addr len mem
End

Definition get_byte_def:
  get_byte m i = case lookup i m of NONE => (0w:word8) | SOME b => b
End

Definition read_le_def:
  read_le m i 0 = 0n ∧
  read_le m i (SUC n) = w2n (get_byte m i) + 256 * read_le m (i + 1) n
End

Definition write_le_def:
  write_le m i 0 (v:num) = m ∧
  write_le m i (SUC n) v =
    write_le (insert i ((n2w (v MOD 256)):word8) m) (i + 1) n (v DIV 256)
End

Definition mem_load_def:
  mem_load (addr:word64) len mem =
    case find_region addr mem of
    | NONE => INR (access_violation Load addr len mem)
    | SOME r =>
        case translate Load r addr len of
        | NONE => INR (access_violation Load addr len mem)
        | SOME off => INL ((n2w (read_le r.bytes off len)):word64)
End

(* The region a store found, `r'` with new bytes or length, back in its
   place: the last region with its address, as `find_region` finds it *)
Definition replace_region_def:
  replace_region r' [] = [] ∧
  replace_region r' (r::rs) =
    if r.vaddr = r'.vaddr ∧ ¬EXISTS (λx. x.vaddr = r'.vaddr) rs then r'::rs
    else r::replace_region r' rs
End

(* agave's access violation handler (transaction-context
   `transaction.rs:590-697`), which `map_with_access_violation_handler`
   (`:838-879`) calls when a store misses: a store past the end of a region
   with handler room grows it to `grow` if the store ends within that room;
   otherwise the region is unchanged and the retry fails as the first try
   did. Loads never grow a region (`transaction.rs:602-604`). *)
Definition handle_store_def:
  handle_store r (addr:word64) len =
    if translate Store r addr len = NONE ∧
       w2n r.vaddr + r.len < w2n addr + len ∧ w2n addr + len ≤ w2n r.vaddr + r.grow
    then r with len := r.grow else r
End

Theorem handle_store_no_grow:
  r.grow = 0 ⇒ handle_store r a n = r
Proof
  rw[handle_store_def]
QED

Definition mem_store_def:
  mem_store (addr:word64) len (v:word64) mem =
    case find_region addr mem of
    | NONE => INR (access_violation Store addr len mem)
    | SOME r =>
        let r = handle_store r addr len in
        case translate Store r addr len of
        | NONE => INR (access_violation Store addr len mem)
        | SOME off =>
            INL (replace_region (r with bytes := write_le r.bytes off len (w2n v)) mem)
End

(* ------------------------------------------------------------------------
   ALU (`interpreter.rs:266-410`)
   ------------------------------------------------------------------------ *)

(* V0 sign-extends the 32-bit add, sub and mul (`sign_extension`, `:168-178`);
   every other 32-bit result is zero-extended. Shift amounts wrap. *)
Definition alu32_def:
  alu32 op (a:word32) (b:word32) : word64 option =
    case op of
    | Add => SOME (sw2sw (a + b))
    | Sub => SOME (sw2sw (a - b))
    | Mul => SOME (sw2sw (a * b))
    | Div => if b = 0w then NONE else SOME (w2w (word_div a b))
    | Mod => if b = 0w then NONE else SOME (w2w (word_mod a b))
    | Or => SOME (w2w (a || b))
    | And => SOME (w2w (a && b))
    | Xor => SOME (w2w (a ⊕ b))
    | Lsh => SOME (w2w (a << (w2n b MOD 32)))
    | Rsh => SOME (w2w (a >>> (w2n b MOD 32)))
    | Arsh => SOME (w2w (a >> (w2n b MOD 32)))
    | Mov => SOME (w2w b)
End

(* `Alu32x`: the 32-bit add and sub zero-extend their result under
   `explicit_sign_extension_of_results` (`sign_extension`, `:168-178`), and
   the register `mov32` sign-extends its source (`:315-319`). *)
Definition alu32x_def:
  alu32x op (a:word32) (b:word32) : word64 option =
    case op of
    | Add => SOME (w2w (a + b))
    | Sub => SOME (w2w (a - b))
    | Mov => SOME (sw2sw b)
    | _ => alu32 op a b
End

Definition alu64_def:
  alu64 op (a:word64) (b:word64) : word64 option =
    case op of
    | Add => SOME (a + b)
    | Sub => SOME (a - b)
    | Mul => SOME (a * b)
    | Div => if b = 0w then NONE else SOME (word_div a b)
    | Mod => if b = 0w then NONE else SOME (word_mod a b)
    | Or => SOME (a || b)
    | And => SOME (a && b)
    | Xor => SOME (a ⊕ b)
    | Lsh => SOME (a << (w2n b MOD 64))
    | Rsh => SOME (a >>> (w2n b MOD 64))
    | Arsh => SOME (a >> (w2n b MOD 64))
    | Mov => SOME b
End

(* The PQR class (`interpreter.rs:415-488`). Signed division and remainder
   round toward zero; they fail on a zero divisor and on the minimum value
   divided by -1. There is no 32-bit `uhmul` or `shmul` (`ebpf.rs:320-334`),
   which `decode` never gives. *)
Definition pqr32_def:
  pqr32 op (a:word32) (b:word32) : word64 + ebpf_error =
    case op of
    | Lmul => INL (w2w (a * b))
    | Udiv => if b = 0w then INR DivideByZero else INL (w2w (word_div a b))
    | Urem => if b = 0w then INR DivideByZero else INL (w2w (word_mod a b))
    | Sdiv => if b = 0w then INR DivideByZero
              else if a = INT_MINw ∧ b = -1w then INR DivideOverflow
              else INL (w2w (word_quot a b))
    | Srem => if b = 0w then INR DivideByZero
              else if a = INT_MINw ∧ b = -1w then INR DivideOverflow
              else INL (w2w (word_rem a b))
    | _ => INR UnsupportedInstruction
End

(* `uhmul` and `shmul` give the high 64 bits of the 128-bit product,
   unsigned and signed, as the interpreter computes them in `u128`/`i128`. *)
Definition pqr64_def:
  pqr64 op (a:word64) (b:word64) : word64 + ebpf_error =
    case op of
    | Lmul => INL (a * b)
    | Uhmul => INL (w2w ((w2w a * w2w b : 128 word) >>> 64))
    | Shmul => INL (w2w ((sw2sw a * sw2sw b : 128 word) >> 64))
    | Udiv => if b = 0w then INR DivideByZero else INL (word_div a b)
    | Urem => if b = 0w then INR DivideByZero else INL (word_mod a b)
    | Sdiv => if b = 0w then INR DivideByZero
              else if a = INT_MINw ∧ b = -1w then INR DivideOverflow
              else INL (word_quot a b)
    | Srem => if b = 0w then INR DivideByZero
              else if a = INT_MINw ∧ b = -1w then INR DivideOverflow
              else INL (word_rem a b)
End

(* The low `n` bytes of `v`, least significant first *)
Definition bytes_le_def:
  bytes_le 0 (v:num) = [] ∧
  bytes_le (SUC n) v = v MOD 256 :: bytes_le n (v DIV 256)
End

Definition num_of_be_def:
  num_of_be [] = 0n ∧
  num_of_be (b::bs) = b * 256 ** LENGTH bs + num_of_be bs
End

(* `le` keeps the low `width` bits; `be` also reverses their bytes. *)
Definition byteswap_def:
  byteswap be width (v:word64) : word64 =
    let n = w2n v MOD 2 ** width in
    if be then n2w (num_of_be (bytes_le (width DIV 8) n)) else n2w n
End

Definition cond_holds_def:
  cond_holds c (a:word64) (b:word64) ⇔
    case c of
    | Jeq => a = b
    | Jne => a ≠ b
    | Jgt => a >+ b
    | Jge => a >=+ b
    | Jlt => a <+ b
    | Jle => a <=+ b
    | Jset => a && b ≠ 0w
    | Jsgt => a > b
    | Jsge => a >= b
    | Jslt => a < b
    | Jsle => a <= b
End

(* The `jmp32` conditions (`interpreter.rs:489-511`): on the low 32 bits,
   signed as i32. Sign extension keeps both orders, equality and whether
   `&&` is zero, so these are the 64-bit conditions on the extended words. *)
Definition cond_holds32_def:
  cond_holds32 c (a:word32) (b:word32) ⇔
    cond_holds c (sw2sw a) (sw2sw b)
End

Definition operand_val_def:
  operand_val (Imm v) st = v ∧
  operand_val (Reg n) st = read_reg n st
End

(* ------------------------------------------------------------------------
   Calls (`interpreter.rs:138-166, 538-604`)
   ------------------------------------------------------------------------ *)

(* How far a call moves r10 (`interpreter.rs:151-162`): not at all under
   `manual_stack_frame_bump`, where the program moves it; otherwise two
   frames where the version has stack frame gaps and `Config` enables them,
   one frame otherwise. agave enables them exactly when SIMD-0460 is off
   (`syscalls/src/lib.rs:347`). *)
Definition stack_stride_def:
  stack_stride ver feat =
    if manual_stack_frame_bump ver then 0
    else if stack_frame_gaps ver ∧ ¬feat.virtual_address_space_adjustments
    then 2 * stack_frame_size else stack_frame_size
End

Definition push_frame_def:
  push_frame stride st =
    if LENGTH st.frames + 1 = max_call_depth then NONE else
    let fr = <| saved := [read_reg 6 st; read_reg 7 st; read_reg 8 st; read_reg 9 st];
                fp := read_reg 10 st; ret_pc := st.pc + 1w |> in
    SOME (write_reg 10 (read_reg 10 st + n2w stride)
            (st with frames := fr :: st.frames))
End

Definition goto_def:
  goto prog target st =
    if target < prog.text_len then Continue (st with pc := n2w target)
    else Stop (Failed CallOutsideTextSegment)
End

(* The internal-call half of `call imm` (`:574-586`), after a syscall with
   the same key, if any, has run (`resolved`). *)
Definition call_internal_def:
  call_internal stride prog key resolved st =
    case lookup key prog.functions of
    | SOME target =>
        (case push_frame stride st of
         | NONE => Stop (Failed CallDepthExceeded)
         | SOME st' => goto prog target st')
    | NONE =>
        if resolved then Continue (st with pc := st.pc + 1w)
        else Stop (Failed UnsupportedInstruction)
End

(* ------------------------------------------------------------------------
   One instruction
   ------------------------------------------------------------------------ *)

Definition advance_def:
  advance st = Continue (st with pc := st.pc + 1w)
End

Definition exec_inst_def:
  exec_inst stride prog i st =
    case i of
    | Alu32 op d s =>
        (case alu32 op (w2w (read_reg d st)) (w2w (operand_val s st)) of
         | NONE => Stop (Failed DivideByZero)
         | SOME v => advance (write_reg d v st))
    | Alu64 op d s =>
        (case alu64 op (read_reg d st) (operand_val s st) of
         | NONE => Stop (Failed DivideByZero)
         | SOME v => advance (write_reg d v st))
    | Alu32x op d s =>
        (case alu32x op (w2w (read_reg d st)) (w2w (operand_val s st)) of
         | NONE => Stop (Failed DivideByZero)
         | SOME v => advance (write_reg d v st))
    | Rsub32 d v =>
        advance (write_reg d (w2w ((w2w v : word32) - w2w (read_reg d st))) st)
    | Rsub64 d v => advance (write_reg d (v - read_reg d st) st)
    | Hor64 d v => advance (write_reg d (read_reg d st || (v << 32)) st)
    | Pqr32 op d s =>
        (case pqr32 op (w2w (read_reg d st)) (w2w (operand_val s st)) of
         | INR e => Stop (Failed e)
         | INL v => advance (write_reg d v st))
    | Pqr64 op d s =>
        (case pqr64 op (read_reg d st) (operand_val s st) of
         | INR e => Stop (Failed e)
         | INL v => advance (write_reg d v st))
    | Neg32 d => advance (write_reg d (w2w (-(w2w (read_reg d st) : word32))) st)
    | Neg64 d => advance (write_reg d (-(read_reg d st)) st)
    | Le w d => advance (write_reg d (byteswap F w (read_reg d st)) st)
    | Be w d => advance (write_reg d (byteswap T w (read_reg d st)) st)
    | Lddw d v => Continue (write_reg d v st with pc := st.pc + 2w)
    | Ldx n d s off =>
        (case mem_load (read_reg s st + off) n st.mem of
         | INR e => Stop (Failed e)
         | INL v => advance (write_reg d v st))
    | St n d off s =>
        (case mem_store (read_reg d st + off) n (operand_val s st) st.mem of
         | INR e => Stop (Failed e)
         | INL m => advance (st with mem := m))
    | LdxF n d s off =>
        (case mem_load (read_reg s st + off) n st.mem of
         | INR _ => Stop (Failed (region_violation Load (read_reg s st + off) n st.mem))
         | INL v => advance (write_reg d v st))
    | StF n d off s =>
        (case mem_store (read_reg d st + off) n (operand_val s st) st.mem of
         | INR _ => Stop (Failed (region_violation Store (read_reg d st + off) n st.mem))
         | INL m => advance (st with mem := m))
    | Ja off => Continue (st with pc := st.pc + 1w + off)
    | Jmp c d s off =>
        Continue (st with pc := if cond_holds c (read_reg d st) (operand_val s st)
                                then st.pc + 1w + off else st.pc + 1w)
    | Jmp32 c d s off =>
        Continue (st with pc := if cond_holds32 c (w2w (read_reg d st)) (w2w (operand_val s st))
                                then st.pc + 1w + off else st.pc + 1w)
    | Call imm =>
        if IS_SOME (lookup (w2n imm) prog.syscalls) then Stop (AtSyscall (w2n imm))
        else call_internal stride prog (w2n imm) F st
    (* `call imm` under `static_syscalls` (`:552-587`): source 0 is a
       syscall by key, source 1 a call to the pc `imm` slots after the next,
       if in the text; anything else is unsupported. *)
    | StaticCall src imm =>
        if src = 0 ∧ IS_SOME (lookup (w2n (w2w imm : word32)) prog.syscalls) then
          Stop (AtSyscall (w2n (w2w imm : word32)))
        else if src = 1 ∧ w2n (st.pc + 1w + imm) < prog.text_len then
          (case push_frame stride st of
           | NONE => Stop (Failed CallDepthExceeded)
           | SOME st' => Continue (st' with pc := st.pc + 1w + imm))
        else Stop (Failed UnsupportedInstruction)
    | Callx r =>
        (case push_frame stride st of
         | NONE => Stop (Failed CallDepthExceeded)
         | SOME st' =>
             goto prog (w2n (read_reg r st - prog.text_vaddr) DIV 8) st')
    | Exit =>
        (case st.frames of
         | [] => if st.budget < st.due then Stop (Failed ExceededMaxInstructions)
                 else Stop (Exited (read_reg 0 st))
         | fr :: frs =>
             Continue (st with <| regs := TAKE 6 st.regs ++ fr.saved ++ [fr.fp];
                                  frames := frs; pc := fr.ret_pc |>))
End

Definition fetch_def:
  fetch prog (pc:num) =
    case lookup pc prog.text of
    | NONE => NONE
    | SOME w => SOME (w, lookup (pc + 1) prog.text)
End

(* The slot at `pc` decodes. A verified program
   satisfies it at every pc execution reaches; `step` gives `Unsupported`
   for a supported `(ver, feat)` only where it fails. *)
Definition slot_ok_def:
  slot_ok ver prog pc ⇔
    case fetch prog pc of
    | NONE => F
    | SOME (w, nxt) => IS_SOME (decode ver w nxt)
End

(* `Interpreter::step` (`:185-610`). The meter is checked before the
   instruction counts (`:188-191`), the text bound after. A slot `decode`
   rejects is `UnsupportedInstruction` if its opcode is unknown, as in the
   interpreter; the verifier rejects every other such slot, so the model
   leaves it `Unsupported`. `due` and `budget` change only here. *)
Definition step_def:
  step ver feat prog st =
    if ¬supported ver feat then Halt st Unsupported
    else if st.budget ≤ st.due then Halt st (Failed ExceededMaxInstructions)
    else
      let st = st with due := st.due + 1 in
      if prog.text_len ≤ w2n st.pc then Halt st (Failed ExecutionOverrun)
      else
        case fetch prog (w2n st.pc) of
        | NONE => Halt st Unsupported
        | SOME (w, nxt) =>
            case decode ver w nxt of
            | NONE => if known_opcode ver (slot_opc w) then Halt st Unsupported
                      else Halt st (Failed UnsupportedInstruction)
            | SOME i =>
                case exec_inst (stack_stride ver feat) prog i st of
                | Continue st' => Next (st' with <| due := st.due; budget := st.budget |>)
                | Stop r => Halt st r
End

Theorem exec_inst_not_unsupported[local]:
  exec_inst stride prog i st ≠ Stop Unsupported
Proof
  Cases_on ‘i’ >>
  rw[exec_inst_def, advance_def, call_internal_def, goto_def, AllCaseEqs()] >>
  BasicProvers.every_case_tac >> gvs[]
QED

Theorem step_not_supported:
  ¬supported ver feat ⇒ step ver feat prog st = Halt st Unsupported
Proof
  rw[step_def]
QED

Theorem step_unsupported:
  step ver feat prog st = Halt st' Unsupported ⇒
  ¬supported ver feat ∨
  (w2n st.pc < prog.text_len ∧ ¬slot_ok ver prog (w2n st.pc))
Proof
  rw[step_def, slot_ok_def, AllCaseEqs()] >> gvs[exec_inst_not_unsupported]
QED

Theorem step_next:
  step ver feat prog st = Next st' ⇒
  st'.budget = st.budget ∧ st'.due = st.due + 1 ∧ st.due < st.budget
Proof
  rw[step_def, AllCaseEqs()] >> gvs[]
QED

Theorem step_halt_syscall:
  step ver feat prog st = Halt st' (AtSyscall k) ⇒
  st'.budget = st.budget ∧ st'.due = st.due + 1 ∧ st'.due ≤ st'.budget
Proof
  rw[step_def, AllCaseEqs()] >> gvs[]
QED

(* Runs until the program exits, fails or reaches a syscall *)
Definition exec_def:
  exec ver feat prog st =
    case step ver feat prog st of
    | Next st' => exec ver feat prog st'
    | Halt st' r => (st', r)
Termination
  WF_REL_TAC ‘measure (λ(ver,feat,prog,st). st.budget - st.due)’ >>
  rw[] >> drule step_next >> simp[]
End

(* Fail closed: a version or feature regime the model doesn't implement
   runs nothing. *)
Theorem exec_not_supported:
  ¬supported ver feat ⇒ exec ver feat prog st = (st, Unsupported)
Proof
  rw[Once exec_def, step_not_supported]
QED

Theorem exec_syscall:
  ∀ver feat prog st st'.
    exec ver feat prog st = (st', AtSyscall k) ⇒
    st'.budget = st.budget ∧ st.due < st'.due ∧ st'.due ≤ st'.budget
Proof
  ho_match_mp_tac exec_ind >> rpt gen_tac >> strip_tac >>
  simp[Once exec_def] >> CASE_TAC >> rw[] >>
  imp_res_tac step_next >> imp_res_tac step_halt_syscall >> gvs[]
QED

(* ------------------------------------------------------------------------
   Syscalls
   ------------------------------------------------------------------------ *)

(* A syscall's outcome: r0 or an error, the memory, the remaining compute
   units, and the environment. *)
Datatype:
  sys_result = <| sys_r0 : word64 + string; sys_mem : region list;
                  sys_remaining : num; sys_env : 'env |>
End

(* `dispatch_syscall` (`:612-618`) and `BuiltinFunctionDefinition::vm`
   (`program.rs:360-379`): the instructions counted so far are consumed,
   the syscall gets r1-r5, and the meter restarts from what remains.
   Then `call imm` goes on to the internal-call lookup (`:574`), which
   under `static_syscalls` only a source register of 1 takes, so there
   execution goes on at the next instruction (`:565-573`). A syscall
   outside the model returns NONE; a result with more compute units than
   it got also fails closed. *)
Definition run_def:
  run sys ver feat prog env st =
    case exec ver feat prog st of
    | (st', AtSyscall k) =>
        let left = st'.budget - st'.due in
        (case sys k (TAKE 5 (DROP 1 st'.regs)) st'.mem left env of
        | NONE => (st', Unsupported, env)
        | SOME res =>
        if left < res.sys_remaining then (st', Unsupported, env) else
        let st1 = st' with <| mem := res.sys_mem; budget := res.sys_remaining;
                              due := 0 |> in
        (case res.sys_r0 of
         | INR e => (st1, Failed (SyscallError e), res.sys_env)
         | INL v =>
             case (if static_syscalls ver then advance (write_reg 0 v st1)
                   else call_internal (stack_stride ver feat) prog k T (write_reg 0 v st1)) of
             | Stop r => (st1, r, res.sys_env)
             | Continue st2 => run sys ver feat prog res.sys_env st2))
    | (st', r) => (st', r, env)
Termination
  WF_REL_TAC ‘measure (λ(sys,ver,feat,prog,env,st). st.budget - st.due)’ >>
  rw[] >> drule exec_syscall >> rw[] >>
  gvs[advance_def, call_internal_def, goto_def, push_frame_def, write_reg_def,
      AllCaseEqs()]
End

Theorem run_exec:
  exec ver feat prog st = (st', r) ∧ (∀k. r ≠ AtSyscall k) ⇒
  run sys ver feat prog env st = (st', r, env)
Proof
  rw[Once run_def] >> Cases_on ‘r’ >> gvs[]
QED
