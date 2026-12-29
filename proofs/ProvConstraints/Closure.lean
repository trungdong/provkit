import ProvConstraints.Order

/-!
# `closure` and `hasStrictCycle` compute reachability and strict cycles
-/

namespace Prov

variable {α : Type}

inductive Path (E : List (α × α)) : α → α → Prop
  | refl (x) : Path E x x
  | tail {x y z} (h : Path E x y) (he : (y, z) ∈ E) : Path E x z

theorem Path.head {E : List (α × α)} {x y z : α} (he : (x, y) ∈ E) (h : Path E y z) : Path E x z := by
  induction h with
  | refl => exact .tail (.refl _) he
  | tail _ he' ih => exact .tail ih he'

theorem Path.mono {E F : List (α × α)} (hs : ∀ e ∈ E, e ∈ F) {x y : α} (h : Path E x y) :
    Path F x y := by
  induction h with
  | refl => exact .refl _
  | tail _ he ih => exact .tail ih (hs _ he)

variable [DecidableEq α]

theorem closure_sound {E : List (α × α)} {seen : List α} {x : α} (h : x ∈ closure E seen) :
    ∃ y ∈ seen, Path E y x := by
  fun_induction closure E seen with
  | case1 todo seen he => exact ⟨x, h, .refl _⟩
  | case2 todo seen he ih =>
    obtain ⟨y, hy, hp⟩ := ih h
    have hp : Path todo y x := hp.mono fun e he => (List.mem_filter.1 he).1
    rcases List.mem_append.1 hy with hy | hy
    · exact ⟨y, hy, hp⟩
    · obtain ⟨⟨a, b⟩, hm, rfl⟩ := List.mem_map.1 hy
      obtain ⟨hm, ha⟩ := List.mem_filter.1 hm
      exact ⟨a, by simpa using ha, hp.head hm⟩

theorem closure_closed (E : List (α × α)) (seen : List α) : (∀ x ∈ seen, x ∈ closure E seen) ∧
    ∀ e ∈ E, e.1 ∈ closure E seen → e.2 ∈ closure E seen := by
  fun_induction closure E seen with
  | case1 todo seen he =>
    refine ⟨fun _ h => h, fun e h1 h2 => ?_⟩
    have : e ∈ todo.filter fun e => seen.contains e.1 := List.mem_filter.2 ⟨h1, by simpa using h2⟩
    rw [he] at this; simp at this
  | case2 todo seen he ih =>
    refine ⟨fun x h => ih.1 x (List.mem_append_left _ h), fun e h1 h2 => ?_⟩
    by_cases hs : e.1 ∈ seen
    · exact ih.1 _ (List.mem_append_right _ (List.mem_map.2
        ⟨e, List.mem_filter.2 ⟨h1, by simpa using hs⟩, rfl⟩))
    · exact ih.2 e (List.mem_filter.2 ⟨h1, by simpa using hs⟩) h2

/-- `closure E seen` is what can be reached from `seen` along `E`. -/
theorem mem_closure {E : List (α × α)} {seen : List α} {x : α} :
    x ∈ closure E seen ↔ ∃ y ∈ seen, Path E y x := by
  refine ⟨closure_sound, ?_⟩
  rintro ⟨y, hy, hp⟩
  induction hp with
  | refl => exact (closure_closed E seen).1 _ hy
  | tail _ he ih => exact (closure_closed E seen).2 _ he ih

/-- A list of edges as a graph. -/
def listGraph (E : List (α × α × Bool)) : Graph α := fun x y s => (x, y, s) ∈ E

omit [DecidableEq α] in
theorem reach_iff_path {E : List (α × α × Bool)} {x y : α} :
    (listGraph E).Reach x y ↔ Path (E.map fun e => (e.1, e.2.1)) x y := by
  constructor
  · intro h
    induction h with
    | refl => exact .refl _
    | tail _ he ih => exact .tail ih (List.mem_map.2 ⟨_, he, rfl⟩)
  · intro h
    induction h with
    | refl => exact .refl _
    | tail _ he ih =>
      obtain ⟨⟨a, b, s⟩, hm, h⟩ := List.mem_map.1 he
      cases h
      exact .tail ih hm

theorem hasStrictCycle_iff {E : List (α × α × Bool)} :
    hasStrictCycle E = true ↔ (listGraph E).StrictCycle := by
  simp only [hasStrictCycle, List.any_eq_true, Bool.and_eq_true, List.contains_eq_mem,
    decide_eq_true_eq, mem_closure, List.mem_singleton, exists_eq_left]
  constructor
  · rintro ⟨⟨x, y, s⟩, hm, hs, hp⟩
    simp only at hs hp
    subst hs
    exact ⟨x, y, hm, reach_iff_path.2 hp⟩
  · rintro ⟨x, y, hm, hp⟩
    exact ⟨(x, y, true), hm, rfl, reach_iff_path.1 hp⟩

end Prov
