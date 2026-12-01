(* Replay the recorded V3 interpreter outcomes (`sbpfDiffReplay`), with V0
   execution disabled, under which agave still runs V3. *)
Theory sbpfDiffCvTestV3
Ancestors
  sbpfDiffTest
Libs
  cv_transLib wordsLib sbpfDiffReplay sbpfDiffCasesV3 sbpfDiffCasesV3Vasa

val () = sbpfDiffReplay.replay “V3” sbpfDiffReplay.v0_off " at V3" sbpfDiffCasesV3.cases
           sbpfDiffCasesV3Vasa.cases;
