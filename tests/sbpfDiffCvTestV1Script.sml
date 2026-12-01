(* Replay the recorded V1 interpreter outcomes (`sbpfDiffReplay`). *)
Theory sbpfDiffCvTestV1
Ancestors
  sbpfDiffTest
Libs
  cv_transLib wordsLib sbpfDiffReplay sbpfDiffCasesV1 sbpfDiffCasesV1Vasa

val () = sbpfDiffReplay.replay “V1” sbpfDiffReplay.all_off " at V1" sbpfDiffCasesV1.cases sbpfDiffCasesV1Vasa.cases;
