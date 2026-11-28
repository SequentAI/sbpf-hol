# sbpf-hol

Executable HOL4 semantics for the Solana sBPF instruction set, based on
the [solana-sbpf 0.24.0 interpreter](https://github.com/anza-xyz/sbpf/tree/v0.24.0)
under Agave v4.4.1's configuration. The model executes sBPF V0, including
the stack layouts with and without SIMD-0460. Execution of V1–V4 returns
`Unsupported`.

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
  sbpfDiffTestTheory sbpfDiffCvTestTheory sbpfSyscallTestTheory
```

Sequent's work is distributed under the [BSD 3-Clause license](LICENSE).
See [NOTICE](NOTICE) for material adapted from solana-sbpf under the
[Apache 2.0 license](LICENSE-APACHE).
