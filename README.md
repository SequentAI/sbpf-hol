# sbpf-hol

Executable HOL4 semantics for the Solana sBPF instruction set, based on
the [solana-sbpf 0.24.0 interpreter](https://github.com/anza-xyz/sbpf/tree/v0.24.0)
under Agave v4.4.1's configuration. The model executes sBPF V0, V1, V2 and
V3, including the stack layouts with and without SIMD-0460. Execution of V4
returns `Unsupported`.

| version | executed | verifier opcodes | instruction cases (plain, SIMD-0460) | syscall cases |
|---|---|---|---|---|
| V0 | yes | 91 | 5,907 + 5,907 | 80 |
| V1 | yes | 91 | 5,929 + 5,929 | 80 |
| V2 | yes | 100 | 7,322 + 7,322 | 80 |
| V3 | yes | 113 | 6,366 + 6,366 | 80 |
| V4 | `Unsupported` | | | |

Each version's plain instruction cases also run a second time with direct
mapping on, which must not change their outcome: Agave reads
`account_data_direct_mapping` only under SIMD-0460.

V1 differs from V0 only in the stack: a program moves its own frame pointer
with `add64 r10, imm` (a multiple of 64), calls don't move it, and frames have
no gaps. A failed load or store names its region even on the stack, where V0
reports the stack frame.

V2 has V1's stack and changes the instruction set:
- `mul`, `div` and `mod` are replaced by the product, quotient and remainder
  class (`0x06`): `uhmul`, `udiv`, `urem`, `lmul`, `shmul`, `sdiv` and `srem`,
  where a signed division of the most negative value by -1 fails with
  `DivideOverflow`;
- `lddw` is replaced by `mov32` and `hor64`, which ors its immediate into the
  high half of the register;
- `neg` and `le` are gone;
- loads and stores move to new opcodes;
- `add32` and `sub32` zero-extend their result where V0 sign-extends it,
  `mov32` from a register sign-extends, and `sub` with an immediate
  subtracts the register from the immediate;
- `callx` takes its target from the source register.

V2's cases are the shared programs encoded for V2 (each `lddw` split into
`mov32` and `hor64`, loads and stores at their new opcodes, `callx`'s
register in the source field), except those that use a removed instruction,
plus cases of its own. The syscall cases' metered loops count down with
`add64 r6, -1` at V2, where `sub64 r6, 1` computes `1 - r6`.

V3 keeps V0's fixed frames, without gaps, and adds:
- the 22 `jmp32` conditional jumps;
- static calls: `call` with source register 1 calls the instruction `imm`
  slots after the next one, source 0 is a syscall by key, and any other
  source fails with `UnsupportedInstruction`;
- `callx` taking its target from the destination register.

Agave runs V3 even where V0 execution is disabled, and V3's replays run
that way. The read-only text is mapped at address 0 (in the tests, which
build it) rather than at the text's own address 0x1_0000_0000.

`sbpfVersionTest` checks the values of every version's 15 version flags
(`program.rs`) against solana-sbpf. For each executed version it also
checks that `known_opcode` holds of exactly the opcodes `RequisiteVerifier`
accepts, that `decode` agrees with the verifier on each recorded probe slot,
and that every accepted opcode occurs in a recorded case. One flag only
matters outside execution: `enable_stricter_elf_headers` (ELF loading).

`isa/` defines decoding, machine state and memory, and execution through
`step`, `exec`, and the syscall-parameterized `run`. It also includes
state well-formedness theorems and a `cv_trans` translation for
kernel-checked evaluation with `cv_eval`.

Building `sbpfHolTheory` replays the recorded interpreter outcomes in
`tests/`. The tests compare results, instruction counts, registers and PC
before the last instruction, and memory contents, including cases that invoke solana-sbpf's test
syscalls. See [upstream test coverage](tests/UPSTREAM.md).

Install [holbuild](https://github.com/HOL-Theorem-Prover/holbuild) and
Poly/ML, then run the commands below. The
[Poly/ML setup action](.github/actions/setup-polyml/action.yml) defines
the `polyml-tag` used by CI.

```sh
holbuild buildhol
holbuild -j4 build sbpfHolTheory
holbuild check sbpfHolTheory sbpfIsaTheory sbpfIsaPropsTheory sbpfIsaCvTheory \
  sbpfDiffTestTheory sbpfDiffCvTestTheory sbpfDiffCvTestV1Theory \
  sbpfDiffCvTestV2Theory sbpfDiffCvTestV3Theory sbpfSyscallTestTheory \
  sbpfVersionTestTheory
```

Sequent's work is distributed under the [BSD 3-Clause license](LICENSE).
See [NOTICE](NOTICE) for material adapted from solana-sbpf under the
[Apache 2.0 license](LICENSE-APACHE).
