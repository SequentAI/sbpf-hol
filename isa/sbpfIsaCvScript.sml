(*
  cv translations of the sBPF instruction set, so `exec` runs under
  `cv_eval`.
*)
Theory sbpfIsaCv
Ancestors
  sbpfIsa cv_std
Libs
  cv_transLib wordsLib

val () = cv_auto_trans sbpfIsaTheory.exec_def;
