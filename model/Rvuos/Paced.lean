/-
A walk made again whenever it stops ends, whatever other threads do between its calls,
which is "What a holder gave, it takes back" in DESIGN.md, said of the model.
`step` names every place a walk may stop, a step each; which of them the kernel stops at is its pace,
`WALK_STEPS` in `kernel/object.h`, which `paced k` says of a call's outcomes for any pace `k`.
The measure is a state's links, one for every node below another.
Every step of a modelled walk takes one, a revoke's the node it clears and a delete's the child it makes a root,
so a call that stops at pace `k` takes `k` links;
no modelled call makes more than two, a split's halves.
So a run in which each stopped call is followed by fewer calls of others than half of `k`
has fewer rounds than the links it began with, and no such run goes on for ever.
-/
import Rvuos.Forest

namespace Rvuos

/-- A state's links: each node's place in its parent's list. -/
def State.links (s : State) : Nat := (s.kids.map (·.2.length)).sum

/-! What each change to the lists does to the links. -/

theorem assoc_absent {α : Type} (l : List (Nat × α)) (n : Nat) (h : n ∉ l.map (·.1)) : assoc l n = none := by
  induction l with
  | nil => rfl
  | cons x xs ih =>
    simp only [List.map_cons, List.mem_cons, not_or] at h
    simp [assoc, Ne.symm h.1, ih h.2]

theorem unkey_absent {α : Type} (l : List (Nat × α)) (n : Nat) (h : n ∉ l.map (·.1)) : unkey l n = l := by
  unfold unkey
  apply List.filter_eq_self.mpr
  intro x hx
  have : x.1 ≠ n := fun e => h (List.mem_map.mpr ⟨x, hx, e⟩)
  simp [this]

/-- Taking a node's list out of the lists takes its length from the links. -/
theorem links_unkey (L : List (Nat × List Nat)) (n : Nat) (keys : (L.map (·.1)).Nodup) :
    ((unkey L n).map (·.2.length)).sum + ((assoc L n).getD []).length = (L.map (·.2.length)).sum := by
  induction L with
  | nil => simp [unkey, assoc]
  | cons x xs ih =>
    obtain ⟨k, l⟩ := x
    simp only [List.map_cons, List.nodup_cons] at keys
    by_cases hk : k = n
    · subst hk
      have hu : unkey ((k, l) :: xs) k = unkey xs k := by simp [unkey]
      rw [unkey_absent xs k keys.1] at hu
      simp [hu, assoc]; omega
    · have hu : unkey ((k, l) :: xs) n = (k, l) :: unkey xs n := by simp [unkey, hk]
      rw [hu]
      simp only [List.map_cons, List.sum_cons, assoc, hk, ↓reduceIte]
      have := ih keys.2
      omega

/-- Setting a node's list replaces its length in the links. -/
theorem State.links_setKids (s : State) (n : Nat) (l : List Nat) (keys : (s.kids.map (·.1)).Nodup) :
    (s.setKids n l).links + (s.kidsOf n).length = s.links + l.length := by
  have h := links_unkey s.kids n keys
  unfold State.setKids State.links
  unfold State.links at h
  unfold State.kidsOf
  split
  · rename_i hl
    simp only [List.isEmpty_iff] at hl
    subst hl; simp; omega
  · simp; omega

theorem State.links_setCap (s : State) (n : Nat) (c : Cap) : (s.setCap n c).links = s.links := rfl

theorem State.links_eraseCap (s : State) (n : Nat) : (s.eraseCap n).links = s.links := rfl

theorem length_replaceWith {x : Nat} {r : List Nat} : ∀ {l : List Nat}, l.Nodup → x ∈ l →
    (State.replaceWith x r l).length + 1 = l.length + r.length
  | [], _, h => by simp at h
  | y :: ys, hn, h => by
    simp only [List.nodup_cons] at hn
    simp only [State.replaceWith]
    by_cases hy : y = x
    · subst hy
      simp [replaceWith_absent hn.1]; omega
    · have hx : x ∈ ys := by
        rcases List.mem_cons.mp h with e | e
        · exact absurd e.symm hy
        · exact e
      have := length_replaceWith (r := r) hn.2 hx
      simp [hy]; omega

theorem length_insertAfter (b n : Nat) : ∀ (l : List Nat), (State.insertAfter b n l).length ≤ l.length + 1
  | [] => by simp [State.insertAfter]
  | y :: ys => by
    simp only [State.insertAfter]
    split
    · simp
    · have := length_insertAfter b n ys; simp; omega

section
variable {s : State}

/-- A step of a revoke, or a delete of a node with a parent: one link fewer. -/
theorem Forest.links_detachErase (h : Forest s) {n p : Nat} (hp : n ∈ s.kidsOf p) :
    ((s.detachAdopt n).eraseCap n).links + 1 = s.links := by
  have hpn : p ≠ n := by intro e; subst e; exact h.not_self hp
  unfold State.detachAdopt
  rw [(h.parent?_eq n p).mpr hp]
  dsimp only
  rw [State.links_eraseCap]
  have k1 := State.links_setKids s p (State.replaceWith n (s.kidsOf n) (s.kidsOf p)) h.keys
  have k2 := State.links_setKids (s.setKids p (State.replaceWith n (s.kidsOf n) (s.kidsOf p))) n []
    (State.setKids_keys _ _ _ h.keys)
  rw [State.kidsOf_setKids] at k2; simp only [Ne.symm hpn, ↓reduceIte] at k2
  have k3 := length_replaceWith (r := s.kidsOf n) (h.nodup p) hp
  simp at k2
  omega

theorem links_attach (s : State) (p : Option Nat) (n : Nat) (keys : (s.kids.map (·.1)).Nodup) :
    (s.attach p n).links ≤ s.links + 1 := by
  cases p with
  | none => simp [State.attach]
  | some p =>
    have := State.links_setKids s p (n :: s.kidsOf p) keys
    simp [State.attach]; simp at this; omega

theorem links_store (s : State) (n : Nat) (c : Cap) (p : Option Nat) (keys : (s.kids.map (·.1)).Nodup) :
    (store s n c p).links ≤ s.links + 1 := by
  unfold store
  exact links_attach _ p n keys

theorem store_keys (s : State) (n : Nat) (c : Cap) (p : Option Nat) (keys : (s.kids.map (·.1)).Nodup) :
    ((store s n c p).kids.map (·.1)).Nodup := by
  unfold store State.attach
  split
  · exact keys
  · exact State.setKids_keys _ _ _ keys

theorem links_attachBeside (s : State) (b n : Nat) (keys : (s.kids.map (·.1)).Nodup) :
    (s.attachBeside b n).links ≤ s.links + 1 := by
  unfold State.attachBeside
  split
  · omega
  · rename_i p _
    have k := State.links_setKids s p (State.insertAfter b n (s.kidsOf p)) keys
    have := length_insertAfter b n (s.kidsOf p)
    omega

/-- A move keeps every link, or loses some where its destination had children, which a forest's empty node has not. -/
theorem Forest.links_move (h : Forest s) {src dst : Nat} {c : Cap} (hsrc : s.cap? src = some c) :
    (s.move src dst).links ≤ s.links := by
  unfold State.move
  rw [hsrc]
  dsimp only
  -- The words move first, which leaves the lists as they were.
  have e1 : ((s.eraseCap src).setCap dst c).links = s.links := rfl
  have e2 : ∀ x, ((s.eraseCap src).setCap dst c).kidsOf x = s.kidsOf x := fun _ => rfl
  have keys1 : (((s.eraseCap src).setCap dst c).kids.map (·.1)).Nodup := h.keys
  -- Then the source's children go to the destination.
  have tail : ∀ s2 : State, (s2.kids.map (·.1)).Nodup → s2.kidsOf src = s.kidsOf src →
      ((s2.setKids src []).setKids dst (s.kidsOf src)).links ≤ s2.links := by
    intro s2 keys2 kid2
    have k3 := State.links_setKids s2 src [] keys2
    have k4 := State.links_setKids (s2.setKids src []) dst (s.kidsOf src) (State.setKids_keys _ _ _ keys2)
    rw [kid2] at k3
    simp at k3
    omega
  cases hp : s.parent? src with
  | none =>
    have := tail _ keys1 (e2 src)
    simp only []; omega
  | some p =>
    have hm : src ∈ s.kidsOf p := (h.parent?_eq src p).mp hp
    have hpn : src ≠ p := by intro e; subst e; exact h.not_self hm
    have k2 := State.links_setKids ((s.eraseCap src).setCap dst c) p (State.replaceWith src [dst] (s.kidsOf p)) keys1
    have kr := length_replaceWith (r := [dst]) (h.nodup p) hm
    rw [e1, e2] at k2
    simp at kr
    have kid : (((s.eraseCap src).setCap dst c).setKids p (State.replaceWith src [dst] (s.kidsOf p))).kidsOf src =
        s.kidsOf src := by rw [State.kidsOf_setKids]; simp only [hpn, ↓reduceIte]; rfl
    have := tail _ (State.setKids_keys _ _ _ keys1) kid
    simp only []; omega

end

/-! The pace: a call's outcomes, a stop after its walks took `k` steps at least, each a link. -/

/--
`cap_stop_here`: of the outcomes a walk names, a step each, the first numbered `i`,
none where it stops before its call's walks have taken `k` steps.
-/
def pacedFrom (k : Nat) : Nat → List Outcome → List Outcome
  | _, [] => []
  | i, o :: os => (if o.ret == .again && i < k then [] else [o]) ++ pacedFrom k (i + 1) os

/-- A call's outcomes as the kernel reaches them at pace `k`. -/
def paced (k : Nat) (outs : List Outcome) : List Outcome := pacedFrom k 1 outs

theorem mem_pacedFrom {k : Nat} {o : Outcome} : ∀ {i : Nat} {outs : List Outcome}, o ∈ pacedFrom k i outs → o ∈ outs
  | _, [], h => by simp [pacedFrom] at h
  | i, x :: xs, h => by
    simp only [pacedFrom, List.mem_append] at h
    rcases h with h | h
    · split at h
      · simp at h
      · simp at h; subst h; exact List.mem_cons_self ..
    · exact List.mem_cons_of_mem _ (mem_pacedFrom h)

/-- At pace none, every place a walk may stop is one it stops at. -/
theorem pacedFrom_zero : ∀ (i : Nat) (outs : List Outcome), pacedFrom 0 i outs = outs
  | _, [] => rfl
  | i, o :: os => by simp [pacedFrom, pacedFrom_zero (i + 1) os]

@[simp] theorem Ret.again_beq_again : (Ret.again == Ret.again) = true := rfl
@[simp] theorem Ret.regs_beq_again (l : List Nat) : (Ret.regs l == Ret.again) = false := rfl
@[simp] theorem Ret.status_beq_again (k : Nat) : (Ret.status k == Ret.again) = false := rfl
@[simp] theorem Ret.fault_beq_again : (Ret.fault == Ret.again) = false := rfl

theorem ret_beq_again {k : Ret} (h : k ≠ .again) : (k == .again) = false := by
  cases k <;> first | rfl | exact absurd rfl h

/--
A list of outcomes, the `j`th of which, a stop, comes after the walk took `i + j` links from a state with `L`,
and every other leaves `L` at most.
-/
def PacesFrom (i L : Nat) (outs : List Outcome) : Prop :=
  ∀ j o, outs[j]? = some o → o.st.links + (if o.ret == .again then i + j else 0) ≤ L

theorem PacesFrom.nil (i L : Nat) : PacesFrom i L [] := by intro j o h; simp at h

theorem PacesFrom.snoc {i L : Nat} {acc : List Outcome} {x : Outcome} (h : PacesFrom i L acc)
    (hx : x.st.links + (if x.ret == .again then i + acc.length else 0) ≤ L) : PacesFrom i L (acc ++ [x]) := by
  intro j o hj
  by_cases hlt : j < acc.length
  · rw [List.getElem?_append_left hlt] at hj; exact h j o hj
  · rw [List.getElem?_append_right (by omega)] at hj
    have he : j = acc.length := by
      rcases Nat.lt_or_ge j (acc.length + 1) with h1 | h1
      · omega
      · rw [List.getElem?_eq_none (by simp; omega)] at hj; simp at hj
    subst he
    simp at hj; subst hj
    exact hx

theorem PacesFrom.append {i L : Nat} {acc rest : List Outcome} (h : PacesFrom i L acc)
    (hr : ∀ o ∈ rest, o.ret ≠ .again ∧ o.st.links ≤ L) : PacesFrom i L (acc ++ rest) := by
  intro j o hj
  by_cases hlt : j < acc.length
  · rw [List.getElem?_append_left hlt] at hj; exact h j o hj
  · rw [List.getElem?_append_right (by omega)] at hj
    obtain ⟨hne, hl⟩ := hr o (List.mem_of_getElem? hj)
    simp [ret_beq_again hne, hl]

/-- What `paced k` keeps of a walk's outcomes: every stop after `k` links at least, every other none more. -/
theorem pacedFrom_links {k L : Nat} : ∀ {i : Nat} {outs : List Outcome}, PacesFrom i L outs →
    ∀ o ∈ pacedFrom k i outs, o.st.links + (if o.ret == .again then k else 0) ≤ L
  | _, [], _, o, ho => by simp [pacedFrom] at ho
  | i, x :: xs, h, o, ho => by
    simp only [pacedFrom, List.mem_append] at ho
    rcases ho with ho | ho
    · split at ho
      · simp at ho
      · rename_i hkeep
        simp at ho; subst ho
        have h0 := h 0 o (by simp)
        by_cases ha : (o.ret == .again) = true
        · simp [ha] at hkeep
          simp only [ha, ↓reduceIte] at h0 ⊢; omega
        · simp only [Bool.not_eq_true] at ha; simp [ha] at h0 ⊢; exact h0
    · refine pacedFrom_links (i := i + 1) (outs := xs) ?_ o ho
      intro j o' hj
      have := h (j + 1) o' (by simpa using hj)
      have e : i + (j + 1) = i + 1 + j := by omega
      rw [e] at this; exact this

theorem paced_links {k L : Nat} {outs : List Outcome} (h : PacesFrom 1 L outs) :
    ∀ o ∈ paced k outs, o.st.links + (if o.ret == .again then k else 0) ≤ L :=
  pacedFrom_links h

theorem finish_ret (st : State) (r : List Nat) : (finish st r).ret ≠ .again := by simp [finish]

/-- `cap_revoke_below`'s loop: a stop after every step but the last, each step a link. -/
theorem revokeLoop_paces (m : Machine) (t slot root : Nat) (r : List Nat) (L : Nat) :
    ∀ (fuel : Nat) (s : State) (acc outs : List Outcome), Forest s → PacesFrom 1 L acc → s.links + acc.length ≤ L →
      revokeLoop m t slot root r fuel s acc = some outs → PacesFrom 1 L outs := by
  intro fuel
  induction fuel with
  | zero => intro s acc outs _ _ _ h; simp [revokeLoop] at h
  | succ fuel ih =>
    intro s acc outs hf hacc hl h
    unfold revokeLoop at h
    split at h
    · simp at h; subst h
      exact hacc.append (by intro o ho; simp at ho; subst ho; exact ⟨finish_ret _ _, by simp [finish]; omega⟩)
    rename_i n _ hk
    have hn : n ∈ s.kidsOf root := by rw [hk]; simp
    have hf' := hf.detachErase hn
    have hd := hf.links_detachErase hn
    dsimp only at h
    split at h
    · simp at h
    split at h
    · simp at h
    repeat' (split at h)
    all_goals first
      | (simp only [Option.some.injEq] at h; subst h
         exact hacc.append (by intro o ho; simp at ho; subst ho; exact ⟨finish_ret _ _, by simp [finish]; omega⟩))
      | (exact ih _ _ _ hf' hacc (by omega) h)
      | (refine ih _ _ _ hf' (hacc.snoc ?_) (by simp; omega) h
         simp; omega)

/-- `cap_delete` of a root: a stop after every step but the last, each step a child made a root. -/
theorem deleteRoot_paces (n : Nat) (r : List Nat) (L : Nat) :
    ∀ (ks : List Nat) (s : State) (acc : List Outcome), (s.kids.map (·.1)).Nodup → ks = s.kidsOf n →
      PacesFrom 1 L acc → s.links + acc.length ≤ L → PacesFrom 1 L (deleteRoot n r ks s acc) := by
  intro ks
  induction ks with
  | nil =>
    intro s acc _ _ hacc hl
    simp only [deleteRoot]
    exact hacc.append (by intro o ho; simp at ho; subst ho; exact ⟨finish_ret _ _, by simp [finish, State.links_eraseCap]; omega⟩)
  | cons x xs ih =>
    intro s acc keys hks hacc hl
    cases xs with
    | nil =>
      simp only [deleteRoot]
      refine hacc.append ?_
      intro o ho; simp at ho; subst ho
      refine ⟨finish_ret _ _, ?_⟩
      have k := State.links_setKids s n [] keys
      rw [← hks] at k
      simp [finish, State.links_eraseCap]; simp at k; omega
    | cons y ys =>
      simp only [deleteRoot]
      have k := State.links_setKids s n (y :: ys) keys
      rw [← hks] at k
      simp at k
      have keys' := State.setKids_keys s n (y :: ys) keys
      refine ih _ _ keys' (by simp [State.kidsOf_setKids]) (hacc.snoc ?_) (by simp; omega)
      simp; omega

/-! Each call, in every outcome the model names. -/

section
variable {m : Machine} {s : State}

theorem untypedRetype_ret {t u : Nat} {c : Cap} {r : List Nat} {outs : List Outcome}
    (h : untypedRetype m s t u c r = .ok (some outs)) : ∀ o ∈ outs, o.ret ≠ .again := by
  unfold untypedRetype at h
  simp only [bind, Except.bind] at h
  repeat' split at h
  all_goals try (simp [throw, throwThe, MonadExceptOf.throw] at *; done)
  all_goals simp only [pure, Except.pure, Except.ok.injEq, Option.some.injEq, reduceCtorEq] at h
  subst h
  intro o ho; simp at ho; subst ho; simp

/-- The outcomes of a delete or a revoke: the `j`th stop after `j + 1` links, every other none more. -/
theorem walk_paces (hf : Forest s) {t slot op : Nat} {table : Obj} {r : List Nat} {outs : List Outcome}
    (hh : (op = opCapDelete ∧ capDelete s table r = .ok (some outs)) ∨
      (op = opCapRevoke ∧ capRevoke m s t slot table r = .ok (some outs))) : PacesFrom 1 s.links outs := by
  rcases hh with ⟨-, hh⟩ | ⟨-, hh⟩
  · rcases capDelete_ok hh with rfl | ⟨n, ⟨p, hp, rfl⟩ | ⟨c, -, hp, rfl⟩⟩
    · exact (PacesFrom.nil _ _).append (by intro o ho; simp at ho; subst ho; exact ⟨finish_ret _ _, by simp [finish]⟩)
    · refine (PacesFrom.nil _ _).append ?_
      intro o ho; simp at ho; subst ho
      have := hf.links_detachErase ((hf.parent?_eq _ p).mp hp)
      exact ⟨finish_ret _ _, by simp [finish]; omega⟩
    · exact deleteRoot_paces n r s.links _ (s.setCap n c.markGoing) [] hf.keys rfl (PacesFrom.nil _ _)
        (by simp [State.links_setCap])
  · obtain ⟨_, _, hw⟩ := capRevoke_ok hh
    exact revokeLoop_paces m t _ _ r s.links _ s [] _ hf (PacesFrom.nil _ _) (by simp) hw

/--
A call at pace `k` stops only after its walks took `k` links, and makes two at most, a split's halves:
in every outcome the model names, from a forest.
-/
theorem step_links (k : Nat) (m : Machine) (s : State) (e : Event) (outs : List Outcome) (hf : Forest s)
    (h : step m s e = some outs) :
    ∀ o ∈ paced k outs, o.st.links + (if o.ret == .again then k else 0) ≤ s.links + (if o.ret == .again then 0 else 2) := by
  intro o hp
  have ho := mem_pacedFrom hp
  -- Every outcome but a walk's finishes, and makes two links at most.
  have done : ∀ {y : Outcome}, y.ret ≠ .again → y.st.links ≤ s.links + 2 → o ∈ [y] →
      o.st.links + (if o.ret == .again then k else 0) ≤ s.links + (if o.ret == .again then 0 else 2) := by
    intro y hk hx ho
    rw [List.mem_singleton] at ho; subst ho
    simp [ret_beq_again hk]; exact hx
  have fin : ∀ (x : State) (r : List Nat), (finish x r).ret ≠ .again := fun x r => finish_ret x r
  rcases step_cases h with ⟨k, hk, rfl⟩ | ⟨t, op, r, slot, node, c, rfl, -, hc, hh⟩
  · exact done hk (by dsimp only; omega) ho
  rcases hh with ⟨_, -, -, -, hh⟩ | ⟨-, hh⟩ | ⟨-, hh⟩
  · rcases opCaptable_cases hh with ⟨-, hh⟩ | ⟨-, hh⟩ | ⟨-, hh⟩ | hw | hw
    · obtain ⟨_, _, _, -, -, rfl⟩ := capCopy_ok hh
      simp only [Bool.false_eq_true, ↓reduceIte] at ho
      refine done (fin _ _) ?_ ho
      dsimp only [finish]
      refine Nat.le_trans (links_attachBeside _ _ _ hf.keys) ?_
      rw [State.links_setCap]; omega
    · obtain ⟨_, _, _, -, -, rfl⟩ := capCopy_ok hh
      simp only [↓reduceIte] at ho
      refine done (fin _ _) ?_ ho
      dsimp only [finish]
      exact Nat.le_trans (links_store _ _ _ _ hf.keys) (by omega)
    · obtain ⟨_, _, _, hl, -, rfl⟩ := capMove_ok hh
      refine done (fin _ _) ?_ ho
      dsimp only [finish]
      exact Nat.le_trans (hf.links_move (slotLookup_held hl).2) (by omega)
    all_goals
      have hwl := paced_links (k := k)
        (walk_paces (m := m) (t := t) (slot := slot) hf (by first | exact Or.inl hw | exact Or.inr hw)) o hp
      by_cases ha : (o.ret == .again) = true
      · simp only [ha, ↓reduceIte] at hwl ⊢; omega
      · simp only [Bool.not_eq_true] at ha; simp only [ha] at hwl ⊢; simp at hwl ⊢; omega
  · obtain ⟨_, -, -, -, -, rfl⟩ := opFrame_ok hh
    refine done (fin _ _) ?_ ho
    dsimp only [finish]
    exact Nat.le_trans (links_store _ _ _ _ hf.keys) (by omega)
  · rcases opUntyped_cases hh with ⟨-, hh⟩ | ⟨-, hh⟩
    · have hr := untypedRetype_ret hh o ho
      obtain ⟨_, _, -, rfl⟩ := untypedRetype_ok hh
      rw [List.mem_singleton] at ho; subst ho
      refine done hr ?_ (List.mem_singleton_self _)
      exact Nat.le_trans (links_store _ _ _ _ hf.keys) (by omega)
    · obtain ⟨lo, hi, -, -, -, -, rfl⟩ := untypedSplit_ok hh
      refine done (fin _ _) ?_ ho
      dsimp only [finish]
      refine Nat.le_trans (links_store _ _ _ _ (store_keys _ _ _ _ hf.keys)) ?_
      exact Nat.le_trans (Nat.add_le_add_right (links_store _ _ _ _ hf.keys) 1) (by omega)

end

/-! A run: a walk made again whenever it stops, and calls of others between two of its calls. -/

/-- `n` calls, each to an outcome the model names, stopped at any place. -/
inductive Calls (m : Machine) : State → Nat → State → Prop where
  | nil (s : State) : Calls m s 0 s
  | cons {s s' : State} {n : Nat} (e : Event) (outs : List Outcome) (o : Outcome) :
      step m s e = some outs → o ∈ outs → Calls m o.st n s' → Calls m s (n + 1) s'

theorem Calls.links {m : Machine} : ∀ {s s' : State} {n : Nat}, Forest s → Calls m s n s' →
    Forest s' ∧ s'.links ≤ s.links + 2 * n
  | _, _, _, hf, .nil _ => ⟨hf, by omega⟩
  | s, _, _, hf, .cons e outs o h ho rest => by
    have hf' := step_forest m s e outs hf h o ho
    have hl := step_links 0 m s e outs hf h o (by rw [paced, pacedFrom_zero]; exact ho)
    obtain ⟨hf'', hl''⟩ := Calls.links hf' rest
    refine ⟨hf'', ?_⟩
    cases ha : (o.ret == .again) <;> simp only [ha, Bool.false_eq_true, ↓reduceIte] at hl <;> omega

/-- A round: the walk's call `w` stops part way at pace `k`, and then calls of others, `n` of them, run. -/
def Round (k : Nat) (m : Machine) (w : Event) (n : Nat) (s s' : State) : Prop :=
  ∃ outs o, step m s w = some outs ∧ o ∈ paced k outs ∧ o.ret = .again ∧ Calls m o.st n s'

theorem Round.links {k : Nat} {m : Machine} {w : Event} {n : Nat} {s s' : State} (hf : Forest s)
    (h : Round k m w n s s') : Forest s' ∧ s'.links + k ≤ s.links + 2 * n := by
  obtain ⟨outs, o, h, ho, ha, hc⟩ := h
  have hl := step_links k m s w outs hf h o ho
  rw [ha] at hl
  simp only [Ret.again_beq_again, ↓reduceIte] at hl
  obtain ⟨hf', hl'⟩ := Calls.links (step_forest m s w outs hf h o (mem_pacedFrom ho)) hc
  exact ⟨hf', by omega⟩

/-- `j` rounds of a walk at pace `k`, with `n` calls of others at most in each. -/
inductive Rounds (k : Nat) (m : Machine) (w : Event) (n : Nat) : Nat → State → Prop where
  | done (s : State) : Rounds k m w n 0 s
  | more {s s' : State} {j l : Nat} : l ≤ n → Round k m w l s s' → Rounds k m w n j s' → Rounds k m w n (j + 1) s

/--
A walk made again whenever it stops ends, whatever the others do between two of its calls,
while they make fewer calls there than half of its pace `k`:
it stops fewer times than the state it began from has links.
-/
theorem walk_ends {k : Nat} {m : Machine} {w : Event} {n : Nat} (hn : 2 * n < k) :
    ∀ {j : Nat} {s : State}, Forest s → Rounds k m w n j s → j ≤ s.links
  | _, _, _, .done _ => Nat.zero_le _
  | _, _, hf, .more hk hr rest => by
    obtain ⟨hf', hl⟩ := Round.links hf hr
    have := walk_ends hn hf' rest
    omega

/-- No run of such rounds goes on for ever. -/
theorem walk_not_outpaced {k : Nat} {m : Machine} {w : Event} {n : Nat} (hn : 2 * n < k) (f : Nat → State)
    (hf : Forest (f 0)) (h : ∀ i, ∃ l ≤ n, Round k m w l (f i) (f (i + 1))) : False := by
  have run : ∀ i, Forest (f i) ∧ (f i).links + i ≤ (f 0).links := by
    intro i
    induction i with
    | zero => exact ⟨hf, by omega⟩
    | succ i ih =>
      obtain ⟨l, hl, hr⟩ := h i
      obtain ⟨hf', hl⟩ := Round.links ih.1 hr
      exact ⟨hf', by omega⟩
  have := (run ((f 0).links + 1)).2
  omega

end Rvuos
