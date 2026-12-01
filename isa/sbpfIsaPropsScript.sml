(* Shape invariants of the ISA state, independent of the memory layout. *)
Theory sbpfIsaProps
Ancestors
  sbpfIsa list pair

(* Saved frames must have the shape that Exit restores. *)
Definition wf_state_def:
  wf_state st ⇔
    LENGTH st.regs = 11 ∧
    LENGTH st.frames < max_call_depth ∧
    EVERY (λfr. LENGTH fr.saved = 4) st.frames
End

Theorem wf_state_updates[simp]:
  (wf_state (st with pc := pc) ⇔ wf_state st) ∧
  (wf_state (st with mem := mem) ⇔ wf_state st) ∧
  (wf_state (st with due := due) ⇔ wf_state st) ∧
  (wf_state (st with budget := budget) ⇔ wf_state st)
Proof
  simp[wf_state_def]
QED

Theorem wf_state_write_reg[simp]:
  wf_state (write_reg n v st) ⇔ wf_state st
Proof
  simp[wf_state_def, write_reg_def]
QED

Theorem wf_state_read_reg:
  wf_state st ∧ n < 11 ⇒ read_reg n st = EL n st.regs
Proof
  strip_tac >>
  `n < LENGTH st.regs` by gvs[wf_state_def] >>
  drule HD_DROP >>
  Cases_on `DROP n st.regs` >> gvs[read_reg_def]
QED

Theorem wf_state_push_frame:
  wf_state st ∧ push_frame stride st = SOME st' ⇒ wf_state st'
Proof
  rw[push_frame_def, AllCaseEqs()] >>
  gvs[wf_state_def, write_reg_def] >> decide_tac
QED

Theorem wf_state_goto:
  wf_state st ∧ goto prog target st = Continue st' ⇒ wf_state st'
Proof
  rw[goto_def, AllCaseEqs()] >> gvs[]
QED

Theorem wf_state_call_internal:
  wf_state st ∧ call_internal stride prog key resolved st = Continue st' ⇒
  wf_state st'
Proof
  rw[call_internal_def, AllCaseEqs()] >> gvs[] >>
  imp_res_tac wf_state_push_frame >> imp_res_tac wf_state_goto
QED

Theorem wf_state_exec_inst:
  wf_state st ∧ exec_inst stride prog i st = Continue st' ⇒ wf_state st'
Proof
  Cases_on `i` >> rw[exec_inst_def, advance_def, AllCaseEqs()] >> gvs[] >>
  imp_res_tac wf_state_call_internal >> imp_res_tac wf_state_push_frame >>
  imp_res_tac wf_state_goto >> gvs[wf_state_def]
QED

Theorem wf_state_step_next:
  wf_state st ∧ step ver feat prog st = Next st' ⇒ wf_state st'
Proof
  rw[step_def, AllCaseEqs()] >> gvs[] >>
  imp_res_tac wf_state_exec_inst >> gvs[]
QED

Theorem wf_state_step_halt:
  wf_state st ∧ step ver feat prog st = Halt st' r ⇒ wf_state st'
Proof
  rw[step_def, AllCaseEqs()] >> gvs[]
QED

Theorem wf_state_exec:
  ∀ver feat prog st.
    wf_state st ⇒ wf_state (FST (exec ver feat prog st))
Proof
  ho_match_mp_tac exec_ind >> rw[] >>
  simp[Once exec_def] >> Cases_on `step ver feat prog st` >>
  imp_res_tac wf_state_step_next >> imp_res_tac wf_state_step_halt >> gvs[]
QED

(* sys_result cannot replace registers or frames. Arbitrary memory, r0 and
   meter changes therefore need no extra syscall contract for this invariant. *)
Theorem wf_state_run:
  ∀sys ver feat prog env st.
    wf_state st ⇒ wf_state (FST (run sys ver feat prog env st))
Proof
  ho_match_mp_tac run_ind >> rw[] >>
  simp[Once run_def] >>
  Cases_on `exec ver feat prog st` >>
  rename1 `exec ver feat prog st = (st1, res)` >>
  `wf_state st1` by metis_tac[wf_state_exec, FST] >>
  Cases_on `res` >> gvs[] >>
  BasicProvers.every_case_tac >> gvs[advance_def] >>
  imp_res_tac wf_state_call_internal >> gvs[]
QED
