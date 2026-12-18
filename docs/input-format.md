# Input format of the generator

`generator/generate.sh SEM_DIR OUT_DIR` derives a reversible semantics from
a forward (non-reversible) semantics written in Maude.  This document lists
what the forward semantics must look like.  The Erlang semantics in
`erlang/` is the reference example.

The generator follows the approach of Lanese and Medić (*A general approach
to derive uncontrolled reversible semantics*, CONCUR 2020): a system is a
composition of *entities*; every rule consumes some entities and produces
others.  The reversible semantics tags entities with keys and records, for
every step, a memory from which the step can be undone.


## Files

`SEM_DIR` must contain three files:

| file | content |
|---|---|
| `base.maude` | loads everything that is below the system level, including module `SEM_ENTITY` |
| `system.maude` | module `SYSTEM` (the system level of the syntax) |
| `rew-rules.maude` | module `TRANSITIONS` (the rules) |

`base.maude` is loaded first, then `system.maude`, then `rew-rules.maude`.
The generator writes two files in `OUT_DIR`:

| file | content |
|---|---|
| `generated-system.maude` | module `SYSTEM`, extended with keys, memories and placeholders |
| `generated-rules.maude` | modules `FWDTRANSITIONS` (rules labelled `fwd`) and `BWDTRANSITIONS` (rules labelled `bwd`) |

To use the result, load in order: `SEM_DIR/base.maude`,
`generator/runtime/keys.maude`, the two generated files, and, for the
rollback, `generator/runtime/rollback.maude`
(see `reversible-erlang/framework.maude`).


## Module `SEM_ENTITY`

Declares the sort `Entity`.  Every kind of entity (in Erlang: processes,
messages, the pid generator) is a subsort of, or an operator into,
`Entity`.  Entities are the unit of causality: each one gets its own key.


## Module `SYSTEM`

Declares the sort `Sys`, the subsort `Entity < Sys`, and the operators that
compose entities into systems, typically an empty system and an
associative-commutative parallel composition:

```maude
mod SYSTEM is
  protecting SEM_ENTITY .
  sort Sys .
  subsort Entity < Sys .
  op #empty-system : -> Sys [ctor] .
  op _||_ : Sys Sys -> Sys [ctor assoc comm id: #empty-system] .
  ...
endm
```

The generator treats **every operator declared in `SYSTEM` as a system-level
operator** and every other term as an entity.  Hence:

* `SYSTEM` must not redeclare entity operators (it must import them);
* it may declare auxiliary functions (such as `#setup-first-proc`) and
  equations: they are kept unchanged;
* `SYSTEM` must not import `NAT-LIST` or define `Key`, `Memory`, `ActKey`,
  `EntityWithKey` or `SContext`: these are added by the generator.

The generated `SYSTEM` additionally imports `SEM_ENTITY_WITH_KEY` and
`CONTEXT` (`generator/runtime/keys.maude`) and declares

```maude
sorts Memory ActKey .
subsorts EntityWithKey Memory SContext < Sys .
op _x_ : Qid NatList -> ActKey .                     *** rule name and step key
op [_;_;_] : ActKey Sys Sys -> Memory [frozen] .     *** [ step ; consumed ; produced ]
```

with `E * key(L)` an entity with its key and `@: key(L)` a placeholder.


## Module `TRANSITIONS`

Contains the rules of the semantics.  Every rule must

* have a **label** (`rl [name] : ...` or `[label name]`): the label is
  recorded in the memories and shown in the history;
* have a left-hand side made only of system-level operators of `SYSTEM`
  applied to entity terms: for instance `E1 || E2`, but not a variable of
  sort `Sys` (that would be considered a single entity) and not a term
  where an entity is nested inside another entity;
* have a right-hand side of the same shape (it may contain system-level
  constants such as `#empty-system`);
* not use variables called `L`, `L'`, `L''`, ... of sort `NatList`: these
  names are used for the generated keys.

`generate.sh` checks these requirements (`generator/validate.maude`) and
stops with a list of the violations, e.g.

```
TRANSITIONS: in rule absorb, the left-hand side contains S:Sys of sort Sys,
which is neither an Entity nor built with the operators of SYSTEM
TRANSITIONS: rule without label, with left-hand side token(0) | token(0)
```

(`tests/generator/bad-input` is a semantics that violates them all).  The
absence of entities nested inside other entities is not checked.

Conditions (including matching conditions `P := T` and rewrite conditions)
are allowed and copied to the forward rules.

Each rule

```maude
crl [name] : E1 || ... || En => T[F1, ..., Fm] if COND .
```

becomes the forward rule

```maude
crl [fwd] : E1 * key L || E2 * key L' || ... || En * key L''...
         => T[F1 * key(1 L), ..., Fm * key(m L)]
            || [ 'name x L ; E1 * key L || ... ; T[@: key(1 L), ..., @: key(m L)] ]
         if COND .
```

and the backward rule that rewrites the right-hand side to the
left-hand side, without condition.  New keys are obtained by prefixing the
key of the first consumed entity with the index (1, 2, ..., m from left to
right) of the produced entity in the right-hand side: since every key is
consumed at most once, keys stay unique.  Keys grow by one number per
step; that is the price of generating them locally, without a shared
counter, which would make every step causally depend on the previous one.  The pair `'name x L` identifies a step uniquely; the rollback
uses `L` to select the memory to undo.


## Initial systems

The initial system must be tagged with keys before running the reversible
rules.  `#add-keys(Sys)` (module `INITIAL-KEYS` in
`generator/runtime/rollback.maude`) does so for any untagged system:
the entities get the keys `key 0`, `key 1`, ...
