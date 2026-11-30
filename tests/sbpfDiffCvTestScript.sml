(* Replay the recorded V0 interpreter outcomes (`sbpfDiffReplay`). *)
Theory sbpfDiffCvTest
Ancestors
  sbpfDiffTest
Libs
  cv_transLib wordsLib sbpfDiffReplay sbpfDiffCases sbpfDiffCasesVasa

val () = sbpfDiffReplay.replay “V0” "" sbpfDiffCases.cases sbpfDiffCasesVasa.cases;
