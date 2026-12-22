/-
A walk made again whenever it stops ends, whatever other threads do between its calls, and however many they are,
which is "What a holder gave, it takes back" in DESIGN.md, said of the model.
While a walk waits to be made again, a call pays for what it made:
a step of a waiting walk for each link, one for every node below another, as `walks_pay` in `kernel/syscall.c` has it.
A step is the walk's own call stopped once more, so `step` says what it does, and it takes a link.
The measure is a state's links and the walks that wait:
no call leaves it higher while a walk waits, and each call the walk's own thread makes leaves it lower,
so that thread makes its call no more often than the measure it began with, whatever share of the processor it has.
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

end

/-! A stop: the walk's step took a link. -/

/-- `cap_revoke_below`'s loop: every stop comes after a node went. -/
theorem revokeLoop_stops (m : Machine) (t slot root : Nat) (r : List Nat) :
    ∀ (fuel : Nat) (s : State) (acc outs : List Outcome), Forest s →
      revokeLoop m t slot root r fuel s acc = some outs →
      ∀ o ∈ outs, o ∈ acc ∨ (o.ret = .again → o.st.links < s.links) := by
  intro fuel
  induction fuel with
  | zero => intro s acc outs _ h; simp [revokeLoop] at h
  | succ fuel ih =>
    intro s acc outs hf h o ho
    unfold revokeLoop at h
    split at h
    · simp at h; subst h; simp at ho
      rcases ho with ho | ho
      · exact Or.inl ho
      · subst ho; exact Or.inr (by simp [finish])
    rename_i n _ hk
    have hn : n ∈ s.kidsOf root := by rw [hk]; simp
    have hd := hf.links_detachErase hn
    dsimp only at h
    split at h
    · simp at h
    split at h
    · simp at h
    repeat' (split at h)
    all_goals first
      | (simp only [Option.some.injEq] at h; subst h; simp at ho
         rcases ho with ho | ho
         · exact Or.inl ho
         · subst ho; exact Or.inr (by simp [finish]))
      | (rcases ih _ _ _ (hf.detachErase hn) h o ho with h' | h'
         · simp at h'
           rcases h' with h' | h'
           · exact Or.inl h'
           · subst h'; exact Or.inr (fun _ => by dsimp only; omega)
         · exact Or.inr (fun ha => by have := h' ha; omega))

/-- `cap_orphan`: every stop comes after a child became a root. -/
theorem deleteRoot_stops (n : Nat) (r : List Nat) (ks : List Nat) :
    ∀ (s : State) (acc : List Outcome) (o : Outcome), (s.kids.map (·.1)).Nodup → ks = s.kidsOf n →
      o ∈ deleteRoot n r ks s acc → o ∈ acc ∨ (o.ret = .again → o.st.links < s.links) := by
  induction ks with
  | nil =>
    intro s acc o _ _ ho
    simp [deleteRoot] at ho
    rcases ho with ho | ho
    · exact Or.inl ho
    · subst ho; exact Or.inr (by simp [finish])
  | cons x xs ih =>
    intro s acc o keys hks ho
    have k := State.links_setKids s n xs keys
    rw [← hks] at k
    simp at k
    simp only [deleteRoot] at ho
    rcases ih _ _ o (State.setKids_keys s n xs keys) (by simp [State.kidsOf_setKids]) ho with h' | h'
    · simp at h'
      rcases h' with h' | h'
      · exact Or.inl h'
      · subst h'; exact Or.inr (fun _ => by dsimp only; omega)
    · exact Or.inr (fun ha => by have := h' ha; omega)

theorem untypedRetype_ret {m : Machine} {s : State} {t u : Nat} {c : Cap} {r : List Nat} {outs : List Outcome}
    (h : untypedRetype m s t u c r = .ok (some outs)) : ∀ o ∈ outs, o.ret ≠ .again := by
  unfold untypedRetype at h
  simp only [bind, Except.bind] at h
  repeat' split at h
  all_goals try (simp [throw, throwThe, MonadExceptOf.throw] at *; done)
  all_goals simp only [pure, Except.pure, Except.ok.injEq, Option.some.injEq, reduceCtorEq] at h
  subst h
  intro o ho; simp at ho; subst ho; simp

/-- A call that stops took a link at least, in every outcome the model names. -/
theorem step_stops {m : Machine} {s : State} {e : Event} {outs : List Outcome} (hf : Forest s)
    (h : step m s e = some outs) {o : Outcome} (ho : o ∈ outs) (ha : o.ret = .again) : o.st.links < s.links := by
  have fin : ∀ {x : State} {r : List Nat}, o ∈ [finish x r] → o.st.links < s.links := by
    intro x r hm; rw [List.mem_singleton] at hm; subst hm; simp [finish] at ha
  rcases step_cases h with ⟨k, hk, rfl⟩ | ⟨t, op, r, slot, node, c, rfl, -, -, hh⟩
  · rw [List.mem_singleton] at ho; subst ho; exact absurd ha hk
  rcases hh with ⟨_, -, -, -, hh⟩ | ⟨-, hh⟩ | ⟨-, hh⟩
  · rcases opCaptable_cases hh with ⟨-, hh⟩ | ⟨-, hh⟩ | ⟨-, hh⟩ | ⟨-, hh⟩ | ⟨-, hh⟩
    · obtain ⟨_, _, _, -, -, rfl⟩ := capCopy_ok hh; exact fin ho
    · obtain ⟨_, _, _, -, -, rfl⟩ := capCopy_ok hh; exact fin ho
    · obtain ⟨_, _, _, -, -, rfl⟩ := capMove_ok hh; exact fin ho
    · rcases capDelete_ok hh with rfl | ⟨n, ⟨_, -, rfl⟩ | ⟨c, -, -, rfl⟩⟩
      · exact fin ho
      · exact fin ho
      · rcases deleteRoot_stops n r _ (s.setCap n c.markGoing) [] o hf.keys rfl ho with h' | h'
        · simp at h'
        · exact h' ha
    · obtain ⟨_, _, _, hw, of⟩ := capRevoke_ok hh
      obtain ⟨o', ho', e, again⟩ := of o ho
      rw [e]
      rcases revokeLoop_stops m t _ _ r _ s [] _ hf hw o' ho' with h' | h'
      · simp at h'
      · exact h' (again ha)
  · obtain ⟨_, -, -, -, -, rfl⟩ := opFrame_ok hh; exact fin ho
  · rcases opUntyped_cases hh with ⟨-, hh⟩ | ⟨-, hh⟩
    · exact absurd ha (untypedRetype_ret hh o ho)
    · obtain ⟨_, _, -, -, -, -, rfl⟩ := untypedSplit_ok hh; exact fin ho

/-! The walks that wait, and what the calls of any threads do to them. -/

/-- A state, and the calls whose walks stopped, each waiting for its thread to make it again: `walkers` in the kernel. -/
structure System where
  st : State
  waits : List Event

/-- What a waiting walk may still cost: the links, and the walks. -/
def System.measure (S : System) : Nat := S.st.links + S.waits.length

/--
`walks_pay`: a step of the first waiting walk for each of `n` links, while one waits.
A walk with no step left waits no more; that it may leave at any time claims less of the kernel than it does.
-/
inductive Pay (m : Machine) : Nat → System → System → Prop where
  | paid (S : System) : Pay m 0 S S
  | none (n : Nat) (s : State) : Pay m n ⟨s, []⟩ ⟨s, []⟩
  | step {n : Nat} {s : State} {w : Event} {ws : List Event} {outs : List Outcome} {o : Outcome} {S : System} :
      step m s w = some outs → o ∈ outs → o.ret = .again → Pay m n ⟨o.st, w :: ws⟩ S → Pay m (n + 1) ⟨s, w :: ws⟩ S
  | over {n : Nat} {s : State} {w : Event} {ws : List Event} {S : System} :
      Pay m n ⟨s, ws⟩ S → Pay m (n + 1) ⟨s, w :: ws⟩ S

/-- The waiting calls of the other threads: a thread's own waits no more once it makes a call. -/
def others (t : Nat) (ws : List Event) : List Event := ws.filter (·.thread != t)

/-- `syscall_dispatch`: a call that stops waits, and one that finishes pays for `n` links, those it made at least. -/
inductive Made (m : Machine) (e : Event) : System → System → Prop where
  | stops {s : State} {ws : List Event} {outs : List Outcome} {o : Outcome} :
      step m s e = some outs → o ∈ outs → o.ret = .again → Made m e ⟨s, ws⟩ ⟨o.st, others e.thread ws ++ [e]⟩
  | ends {s : State} {ws : List Event} {outs : List Outcome} {o : Outcome} {n : Nat} {S : System} :
      step m s e = some outs → o ∈ outs → o.ret ≠ .again → o.st.links ≤ s.links + n →
      Pay m n ⟨o.st, others e.thread ws⟩ S → Made m e ⟨s, ws⟩ S

theorem Pay.measure {m : Machine} {n : Nat} {S S' : System} (h : Pay m n S S') :
    Forest S.st → Forest S'.st ∧ (∀ w ∈ S'.waits, w ∈ S.waits) ∧ (S'.waits ≠ [] → S'.measure + n ≤ S.measure) := by
  induction h with
  | paid S => exact fun hf => ⟨hf, fun _ hw => hw, fun _ => Nat.le_refl _⟩
  | none n s => exact fun hf => ⟨hf, fun _ hw => hw, fun hne => absurd rfl hne⟩
  | step h ho ha _ ih =>
    intro hf
    have hl := step_stops hf h ho ha
    obtain ⟨hf', hw, hm⟩ := ih (step_forest _ _ _ _ hf h _ ho)
    refine ⟨hf', hw, fun hne => ?_⟩
    have := hm hne
    simp only [System.measure, List.length_cons] at hl this ⊢; omega
  | over _ ih =>
    intro hf
    obtain ⟨hf', hw, hm⟩ := ih hf
    refine ⟨hf', fun w h => List.mem_cons_of_mem _ (hw w h), fun hne => ?_⟩
    have := hm hne
    simp only [System.measure, List.length_cons] at this ⊢; omega

theorem others_length (t : Nat) (ws : List Event) : (others t ws).length ≤ ws.length := List.length_filter_le _ _

theorem others_length_lt {v : Event} {ws : List Event} (h : v ∈ ws) : (others v.thread ws).length < ws.length := by
  refine Nat.lt_of_le_of_ne (others_length _ _) fun e => ?_
  have := List.length_filter_eq_length_iff.mp e v h
  simp at this

/-- No thread's call leaves the measure higher while a walk waits after it. -/
theorem Made.measure {m : Machine} {e : Event} {S S' : System} (hf : Forest S.st) (h : Made m e S S') :
    Forest S'.st ∧ (S'.waits ≠ [] → S'.measure ≤ S.measure) := by
  cases h with
  | @stops s ws _ _ h ho ha =>
    have hl := step_stops hf h ho ha
    have := others_length e.thread ws
    refine ⟨step_forest _ _ _ _ hf h _ ho, fun _ => ?_⟩
    simp only [System.measure, List.length_append, List.length_singleton] at hl ⊢; omega
  | @ends s ws _ _ _ _ h ho _ hn hp =>
    have := others_length e.thread ws
    obtain ⟨hf', -, hm⟩ := hp.measure (step_forest _ _ _ _ hf h _ ho)
    refine ⟨hf', fun hne => ?_⟩
    have := hm hne
    simp only [System.measure] at this ⊢; omega

/-- A waiting walk's own call that stops again leaves it lower. -/
theorem Made.measure_own {m : Machine} {v : Event} {S S' : System} (hf : Forest S.st) (h : Made m v S S')
    (hv : v ∈ S.waits) (hv' : v ∈ S'.waits) : S'.measure < S.measure := by
  cases h with
  | @stops s ws _ _ h ho ha =>
    have hl := step_stops hf h ho ha
    have := others_length_lt hv
    simp only [System.measure, List.length_append, List.length_singleton] at hl this ⊢; omega
  | ends h ho _ _ hp =>
    have := (hp.measure (step_forest _ _ _ _ hf h _ ho)).2.1 v hv'
    simp [others] at this

/-- Calls of any threads, in any order, all through which `v` waits, `j` of them its own thread's, which makes it again. -/
inductive Waiting (m : Machine) (v : Event) : Nat → System → System → Prop where
  | start {S : System} : v ∈ S.waits → Waiting m v 0 S S
  | other {j : Nat} {e : Event} {S S' S'' : System} :
      Waiting m v j S S' → Made m e S' S'' → v ∈ S''.waits → Waiting m v j S S''
  | own {j : Nat} {S S' S'' : System} :
      Waiting m v j S S' → Made m v S' S'' → v ∈ S''.waits → Waiting m v (j + 1) S S''

/--
A walk made again whenever it stops ends, whatever the other threads call, how many they are and however often they run:
its thread makes the call no more times than there were links, and walks waiting, as it began to wait.
-/
theorem walk_ends {m : Machine} {v : Event} {j : Nat} {S S' : System} (hf : Forest S.st) (h : Waiting m v j S S') :
    j ≤ S.st.links + S.waits.length := by
  have run : v ∈ S'.waits ∧ Forest S'.st ∧ S'.measure + j ≤ S.measure := by
    induction h with
    | start hv => exact ⟨hv, hf, Nat.le_refl _⟩
    | other _ hc hv ih =>
      obtain ⟨-, hf', hm⟩ := ih hf
      obtain ⟨hf'', hm'⟩ := hc.measure hf'
      have := hm' (List.ne_nil_of_mem hv)
      exact ⟨hv, hf'', by omega⟩
    | own _ hc hv ih =>
      obtain ⟨hw, hf', hm⟩ := ih hf
      have := hc.measure_own hf' hw hv
      exact ⟨hv, (hc.measure hf').1, by omega⟩
  have := run.2.2
  simp only [System.measure] at this; omega

end Rvuos
