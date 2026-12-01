(* Replay the recorded V2 interpreter outcomes (`sbpfDiffReplay`). *)
Theory sbpfDiffCvTestV2
Ancestors
  sbpfDiffTest
Libs
  cv_transLib wordsLib sbpfDiffReplay sbpfDiffCasesV2 sbpfDiffCasesV2Vasa

val () = sbpfDiffReplay.replay “V2” sbpfDiffReplay.all_off " at V2" sbpfDiffCasesV2.cases
           sbpfDiffCasesV2Vasa.cases;
