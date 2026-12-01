# sbpf-hol

Executable HOL4 semantics for the Solana sBPF instruction set, based on
the [solana-sbpf 0.24.0 interpreter](https://github.com/anza-xyz/sbpf/tree/v0.24.0)
under Agave v4.4.1's configuration. The model executes sBPF V0 and V1,
including the stack layouts with and without SIMD-0460. Execution of V2–V4
returns `Unsupported`.

| version | executed | verifier opcodes | instruction cases (plain, SIMD-0460) | syscall cases |
|---|---|---|---|---|
| V0 | yes | 91 | 5,907 + 5,907 | 80 |
| V1 | yes | 91 | 5,929 + 5,929 | 80 |
| V2 | `Unsupported` | | | |
| V3 | `Unsupported` | | | |
| V4 | `Unsupported` | | | |

Each version's plain instruction cases also run a second time with direct
mapping on, which must not change their outcome: Agave reads
`account_data_direct_mapping` only under SIMD-0460.

V1 differs from V0 only in the stack: a program moves its own frame pointer
with `add64 r10, imm` (a multiple of 64), calls don't move it, and frames have
no gaps. `sbpfVersionTest` checks each executed version against
solana-sbpf: the values of its 15 version flags (`program.rs`), that
`known_opcode` holds of exactly the opcodes `RequisiteVerifier` accepts, that
`decode` agrees with the verifier on each recorded probe slot, and that every
accepted opcode occurs in a recorded case. Two flags only matter outside execution: `enable_stricter_elf_headers`
(ELF loading) and `enable_lower_rodata_vaddr` (the V3 memory layout).

`isa/` defines decoding, machine state and memory, and execution through
`step`, `exec`, and the syscall-parameterized `run`. It also includes
state well-formedness theorems and a `cv_trans` translation for
kernel-checked evaluation with `cv_eval`.

Building `sbpfHolTheory` replays the recorded interpreter outcomes in
`tests/`. The tests compare results, instruction counts, registers and PC before the last instruction,
and memory contents, including cases that invoke solana-sbpf's test
syscalls. See [upstream test coverage](tests/UPSTREAM.md).

Install [holbuild](https://github.com/HOL-Theorem-Prover/holbuild) and
Poly/ML, then run the commands below. The
[Poly/ML setup action](.github/actions/setup-polyml/action.yml) defines
the `polyml-tag` used by CI.

```sh
holbuild buildhol
holbuild -j4 build sbpfHolTheory
holbuild check sbpfHolTheory sbpfIsaTheory sbpfIsaPropsTheory sbpfIsaCvTheory \
  sbpfDiffTestTheory sbpfDiffCvTestTheory sbpfDiffCvTestV1Theory sbpfSyscallTestTheory \
  sbpfVersionTestTheory
```

Sequent's work is distributed under the [BSD 3-Clause license](LICENSE).
See [NOTICE](NOTICE) for material adapted from solana-sbpf under the
[Apache 2.0 license](LICENSE-APACHE).
