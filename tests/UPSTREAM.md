# solana-sbpf's own tests at V0, V1, V2 and V3

These cases adapt solana-sbpf v0.24.0's `tests/execution.rs` to sBPF V0, V1,
V2 and V3. The instruction tests go in the instruction case files and the 12
that call syscalls in the syscall case files (below). They use upstream's
assembly or bytes, input and instruction budget. The cases are named
`up_<test>` or `up_<test>_<k>` for tests with multiple programs. Upstream
usually assembles at V4. These cases assemble and run at each version with
Agave v4.5.2's configuration, the solana-sbpf v0.27.0 interpreter and a 32 KiB heap, and record the
resulting interpreter outcome: in `sbpfDiffCases.sml` at V0,
`sbpfDiffCasesV1.sml` at V1, `sbpfDiffCasesV2.sml` at V2 and
`sbpfDiffCasesV3.sml` at V3. A program runs at every version that has its
instructions, so most cases appear once per version. The exceptions:
- the 52 `BPF_JMP32` programs of `test_conditional_jumps` and
  `up_test_stack_gaps_v3` run only at V3;
- `test_pqr_v2`, `test_err_pqr_divide_by_zero`,
  `test_err_pqr_divide_overflow` and `test_hor64` run only at V2;
- V2 lacks `mul`, `div`, `mod`, `neg` and `le`, so the 71 programs that use
  them don't run there: all of `test_pqr_v0`, `test_mul`, `test_div`,
  `test_mod`, `test_le`, `test_lmul128`, `test_lmul_loop` and `test_prime`,
  2 of `test_neg`'s 4 and 1 of `test_err_capped_before_exception`'s 2.

At V2 the recorder splits each `lddw` into `mov32` and `hor64` (two slots,
so jump offsets hold), and moves the loads and stores of byte programs to
V2's opcodes; the assembler does the latter itself. Upstream's budget
counts an `lddw` as one instruction, so at V2 a program's budget grows by
one per `lddw` in it. For `up_test_lddw_5` the budget stays at five so
execution stops just after `callx`, which skips the first slot of the
split `lddw`. At V0 and V3 the
assembler emits upstream's `add64 r10, imm` as `or64 r0, 0`; at V1 and V2 it
is the instruction that moves the frame pointer. At V3 the assembler encodes a `call` to a label as a
relative call and a `syscall` as a static one. Adaptation (c) keeps
the program of a loop over versions that runs at the version recorded.
Adaptation (d) uses Agave's configuration.

The 12 upstream tests that call syscalls are in `sbpfSyscallCases.sml` (V0),
`sbpfSyscallCasesV1.sml` (V1), `sbpfSyscallCasesV2.sml` (V2) and
`sbpfSyscallCasesV3.sml` (V3). `sbpfSyscallTest` runs them with the five
reference test syscalls from solana-sbpf's `test_utils/src/syscalls.rs`. The
recorder registers all five under Agave's configuration and initializes r2 to
zero. At V1 and V2, `test_stack2` and `test_string_stack` fail with an
access violation before their first syscall: V1 starts r10 at the top of
the stack, and the programs' `add64 r10, 64` moves it 64 bytes past the
top, so their first store is outside the stack. `sbpfDiffCasesVasa.sml`,
`sbpfDiffCasesV1Vasa.sml`, `sbpfDiffCasesV2Vasa.sml` and
`sbpfDiffCasesV3Vasa.sml` record the same
instruction programs with SIMD-0460 enabled. The replay also runs every plain
instruction case again with direct mapping on, which must give the same
outcome. This repository contains the
recorded outcomes and their HOL4 replay. Reproducing the observations
requires a recorder.

Verifier rejections below are V0's; V1 accepts the same 91 opcodes, V2 100
and V3 those 91 and the 22 `jmp32` ones (`sbpfVersionTest`).

| upstream test | status | cases | adaptation or reason |
|---|---|---|---|
| `test_mov32_imm` | ported | `up_test_mov32_imm_1`..`_2` |  |
| `test_mov32_reg` | ported | `up_test_mov32_reg_1`..`_2` |  |
| `test_mov64_imm` | ported | `up_test_mov64_imm_1`..`_2` |  |
| `test_mov64_reg` | ported | `up_test_mov64_reg_1`..`_2` |  |
| `test_bounce` | ported | `up_test_bounce` |  |
| `test_add32_sub32` | ported | `up_test_add32_sub32` |  |
| `test_add64_sub64` | ported | `up_test_add64_sub64` |  |
| `test_lmul128` | ported | `up_test_lmul128` |  |
| `test_alu32_logic` | ported | `up_test_alu32_logic` |  |
| `test_alu64_logic` | ported | `up_test_alu64_logic` |  |
| `test_arsh32_high_shift` | ported | `up_test_arsh32_high_shift` |  |
| `test_arsh32_imm` | ported | `up_test_arsh32_imm` |  |
| `test_arsh32_reg` | ported | `up_test_arsh32_reg` |  |
| `test_arsh64` | ported | `up_test_arsh64` |  |
| `test_lsh64_reg` | ported | `up_test_lsh64_reg` |  |
| `test_rhs32_imm` | ported | `up_test_rhs32_imm` |  |
| `test_rsh64_reg` | ported | `up_test_rsh64_reg` |  |
| `test_be16` | ported | `up_test_be16` |  |
| `test_be16_high` | ported | `up_test_be16_high` |  |
| `test_be32` | ported | `up_test_be32` |  |
| `test_be32_high` | ported | `up_test_be32_high` |  |
| `test_be64` | ported | `up_test_be64` |  |
| `test_pqr_v0` | ported | `up_test_pqr_v0_1`..`_42` | `from_text_bytes` at V0 as upstream; 21 operand rows, imm and reg |
| `test_pqr_v2` | ported | `up_test_pqr_v2_1`..`_96` | `from_text_bytes` at V2 as upstream, only at V2; 48 operand rows, imm and reg |
| `test_err_pqr_divide_by_zero` | ported | `up_test_err_pqr_divide_by_zero_1`..`_8` | `from_text_bytes` at V2 as upstream, only at V2 |
| `test_err_pqr_divide_overflow` | ported | `up_test_err_pqr_divide_overflow_1`..`_8` | `from_text_bytes` at V2 as upstream, only at V2; (d) upstream: a mock loader |
| `test_memory_instructions` | ported | `up_test_memory_instructions_1`..`_16` | (c) the V0 program of the V0/V4 loop |
| `test_hor64` | ported | `up_test_hor64` | only at V2 |
| `test_ldxh_same_reg` | ported | `up_test_ldxh_same_reg` |  |
| `test_err_ldxdw_oob` | ported | `up_test_err_ldxdw_oob` |  |
| `test_err_ldxdw_nomem` | ported | `up_test_err_ldxdw_nomem` |  |
| `test_ldxb_all` | ported | `up_test_ldxb_all` |  |
| `test_ldxh_all` | ported | `up_test_ldxh_all` |  |
| `test_ldxh_all2` | ported | `up_test_ldxh_all2` |  |
| `test_ldxw_all` | ported | `up_test_ldxw_all` |  |
| `test_stxb_all` | ported | `up_test_stxb_all` |  |
| `test_stxb_all2` | ported | `up_test_stxb_all2` |  |
| `test_stxb_chain` | ported | `up_test_stxb_chain` |  |
| `test_exit_capped` | ported | `up_test_exit_capped` | (c) the V0 program of the V0/V4 loop |
| `test_exit_without_value` | ported | `up_test_exit_without_value` | (c) the V0 program of the V0/V4 loop |
| `test_exit` | ported | `up_test_exit` | (c) the V0 program of the V0/V4 loop |
| `test_early_exit` | ported | `up_test_early_exit` | (c) the V0 program of the V0/V4 loop |
| `test_exit_to_nothing_is_capped` | out of scope | | its `entrypoint:` label is at pc 1; cases start at slot 0 |
| `test_ja` | ported | `up_test_ja` |  |
| `test_conditional_jumps` | ported | `up_test_conditional_jumps_1`..`_52` | `from_text_bytes` moved from V3 to each version; the 52 `BPF_JMP32` programs only at V3, as `up_test_conditional_jumps32_1`..`_52` (V0 and V1 verifier: `UnknownOpCode`) |
| `test_stack1` | ported | `up_test_stack1` |  |
| `test_stack2` | ported | `up_test_stack2` | (c) the V0 program of the V0/V3 loop; under `run` (`sbpfSyscallTest`) |
| `test_string_stack` | ported | `up_test_string_stack` | (c) the V0 program of the V0/V3 loop; under `run` (`sbpfSyscallTest`) |
| `test_err_stack_out_of_bound` | ported | `up_test_err_stack_out_of_bound_1`..`_2` | (d) upstream: versions V0..=V4 (assembled at V4), stack frame gaps off |
| `test_dynamic_stack_frames_sbpfv1` | ported | `up_test_dynamic_stack_frames_sbpfv1_1`..`_5` | (d) upstream: V1; at V1 the program moves r10 itself; at V0 the assembler turns every `add64 r10, imm` into a no-op, so frames stay fixed |
| `test_entrypoint_exit` | ported | `up_test_entrypoint_exit` | (c) the V0 program of the V0/V0..=V4 loop |
| `test_stack_call_depth_tracking` | ported | `up_test_stack_call_depth_tracking_1`..`_2` | (c) the V0 program of the V0/V0..=V4 loop; (d) upstream: `max_call_depth` 2 |
| `test_err_mem_access_out_of_bound` | ported | `up_test_err_mem_access_out_of_bound_1`..`_4` | `from_text_bytes` moved from V4 to V0 |
| `test_relative_call_sbpfv0` | out of scope | | loads an ELF file |
| `test_relative_call_sbpfv3` | out of scope | | loads a V3 ELF file |
| `test_bpf_to_bpf_scratch_registers` | ported | `up_test_bpf_to_bpf_scratch_registers` |  |
| `test_syscall_parameter_on_stack` | ported | `up_test_syscall_parameter_on_stack` | (c) the V0 program of the V0/V3 loop; under `run` (`sbpfSyscallTest`) |
| `test_callx` | ported | `up_test_callx` |  |
| `test_err_callx_oob_low` | ported | `up_test_err_callx_oob_low` | (d) upstream: V0 only |
| `test_err_callx_oob_high` | ported | `up_test_err_callx_oob_high` |  |
| `test_err_callx_oob_max` | ported | `up_test_err_callx_oob_max` |  |
| `test_callx_unaligned_text_section` | out of scope | | loads an ELF file |
| `test_bpf_to_bpf_depth` | ported | `up_test_bpf_to_bpf_depth_1`..`_4` | (d) upstream: `max_call_depth` 20 and 64; each run's input and budget kept, all run at 64 |
| `test_err_reg_stack_depth` | ported | `up_test_err_reg_stack_depth_1`..`_2` | (d) upstream: `max_call_depth` 20 and 64; each run's budget kept, all run at 64 |
| `test_call_save` | out of scope | | commented out upstream (TODO), and registers a syscall |
| `test_err_syscall_string` | ported | `up_test_err_syscall_string` | (c) the V0 program of the V0/V3 loop; under `run` (`sbpfSyscallTest`) |
| `test_syscall_string` | ported | `up_test_syscall_string` | (c) the V0 program of the V0/V3 loop; under `run` (`sbpfSyscallTest`) |
| `test_syscall` | ported | `up_test_syscall` | (c) the V0 program of the V0/V3 loop; under `run` (`sbpfSyscallTest`) |
| `test_call_gather_bytes` | ported | `up_test_call_gather_bytes` | (c) the V0 program of the V0/V3 loop; under `run` (`sbpfSyscallTest`) |
| `test_call_memfrob` | ported | `up_test_call_memfrob` | (c) the V0 program of the V0/V3 loop; under `run` (`sbpfSyscallTest`) |
| `test_nested_vm_syscall` | out of scope | | nested VM run from a syscall |
| `test_tight_infinite_loop_conditional` | ported | `up_test_tight_infinite_loop_conditional` |  |
| `test_tight_infinite_loop_unconditional` | ported | `up_test_tight_infinite_loop_unconditional` |  |
| `test_tight_infinite_recursion` | ported | `up_test_tight_infinite_recursion` |  |
| `test_tight_infinite_recursion_callx` | ported | `up_test_tight_infinite_recursion_callx` |  |
| `test_instruction_count_syscall` | ported | `up_test_instruction_count_syscall` | (c) the V0 program of the V0/V3 loop; under `run` (`sbpfSyscallTest`) |
| `test_err_instruction_count_syscall_capped` | ported | `up_test_err_instruction_count_syscall_capped` | (c) the V0 program of the V0/V3 loop; under `run` (`sbpfSyscallTest`) |
| `test_err_non_terminate_capped` | ported | `up_test_err_non_terminate_capped_1`..`_2` |  |
| `test_err_capped_before_exception` | ported | `up_test_err_capped_before_exception_1`..`_2` |  |
| `test_err_exit_capped` | ported | `up_test_err_exit_capped_1`..`_3` |  |
| `test_far_jumps` | ported | `up_test_far_jumps` |  |
| `test_err_call_unresolved` | ported | `up_test_err_call_unresolved` | (d) upstream: V0 only; no syscall is registered, so `syscall Unresolved` is a `call imm` to an unknown key |
| `test_syscall_static` | out of scope | | loads a V3 ELF file |
| `test_syscall_reloc_64_32` | out of scope | | loads a V0 ELF file and calls the `log` syscall |
| `test_reloc_64_64_sbpfv0` | out of scope | | loads an ELF file |
| `test_reloc_64_64` | out of scope | | loads a V3 ELF file |
| `test_reloc_64_relative_sbpfv0` | out of scope | | loads an ELF file |
| `test_reloc_64_relative` | out of scope | | loads a V3 ELF file |
| `test_reloc_64_relative_data` | out of scope | | loads a V3 ELF file |
| `test_reloc_64_relative_data_sbpfv0` | out of scope | | loads an ELF file |
| `test_load_elf_rodata_sbpfv0` | out of scope | | loads an ELF file |
| `test_load_elf_rodata` | out of scope | | loads a V3 ELF file |
| `test_struct_func_pointer_sbpfv0` | out of scope | | loads an ELF file |
| `test_strict_header` | out of scope | | loads a V3 ELF file |
| `test_struct_func_pointer` | out of scope | | loads a V3 ELF file |
| `test_lmul_loop` | ported | `up_test_lmul_loop` |  |
| `test_prime` | ported | `up_test_prime` |  |
| `test_subnet` | ported | `up_test_subnet` |  |
| `test_tcp_port80_match` | ported | `up_test_tcp_port80_match` |  |
| `test_tcp_port80_nomatch` | ported | `up_test_tcp_port80_nomatch` |  |
| `test_tcp_port80_nomatch_ethertype` | ported | `up_test_tcp_port80_nomatch_ethertype` |  |
| `test_tcp_port80_nomatch_proto` | ported | `up_test_tcp_port80_nomatch_proto` |  |
| `test_tcp_sack_match` | ported | `up_test_tcp_sack_match` |  |
| `test_tcp_sack_nomatch` | ported | `up_test_tcp_sack_nomatch` |  |
| `test_total_chaos` | out of scope | | randomized programs, interpreter vs JIT |
| `test_call_imm_does_not_dispatch_syscalls` | ported | `up_test_call_imm_does_not_dispatch_syscalls` | (c) the V0 program of the V0/V3 loop; under `run` (`sbpfSyscallTest`) |
| `test_callx_unsupported_instruction_and_exceeded_max_instructions` | ported | `up_test_callx_unsupported_instruction_and_exceeded_max_instructions` |  |
| `test_capped_after_callx` | ported | `up_test_capped_after_callx` |  |
| `test_err_fixed_stack_out_of_bound` | ported | `up_test_err_fixed_stack_out_of_bound` | (d) upstream: V0 only, `max_call_depth` 3 |
| `test_execution_overrun` | ported | `up_test_execution_overrun_1`..`_3` | (d) upstream: V0 only |
| `test_mov32_reg_truncating` | ported | `up_test_mov32_reg_truncating` | (d) upstream: V0 only |
| `test_lddw` | ported | `up_test_lddw_1`..`_9` | (d) upstream: V0 only. At V2, `up_test_lddw_6` through `up_test_lddw_8` jump to and execute `hor64`. |
| `test_le` | ported | `up_test_le_1`..`_5` | (d) upstream: V0 only |
| `test_neg` | ported | `up_test_neg_1`..`_4` | (d) upstream: V0 only |
| `test_callx_imm` | ported | `up_test_callx_imm` | (d) upstream: V0 only |
| `test_mul` | ported | `up_test_mul_1`..`_6` | (d) upstream: V0 only |
| `test_div` | ported | `up_test_div_1`..`_7` | (d) upstream: V0 only |
| `test_mod` | ported | `up_test_mod_1`..`_5` | (d) upstream: V0 only |
| `test_symbol_relocation` | ported | `up_test_symbol_relocation` | (c) the V0 program of the V0/V3 loop; under `run` (`sbpfSyscallTest`) |
| `test_stack_gaps` | ported | `up_test_stack_gaps`, `up_test_stack_gaps_v3` | (c) the V0 program, and at V3 also the V3..=V4 one |
| `test_direct_stores` | ported | `up_test_direct_stores` | (d) upstream: address translation off and on; on here, so the two runs are one case |

The table covers 121 upstream tests. Of these, 101 are represented here,
some only at some versions (above). The adaptations contribute 245
instruction cases at V0 and V1, 287 at V2, 298 at V3, and 12 syscall cases
to each version's full corpora, which hold 5,907 instruction cases per V0
file, 5,929 per V1 file, 7,322 per V2 file, 6,366 per V3 file and 80
syscall cases per version (see the [README](../README.md)).
