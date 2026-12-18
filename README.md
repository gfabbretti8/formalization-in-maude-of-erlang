# A reversible semantics for Erlang in Maude

This repository contains:

1. an executable **forward semantics** of a fragment of Erlang, written in
   Maude (`erlang/`);
2. a **generator** that, given a forward semantics written in a fixed format,
   derives automatically the corresponding **causal-consistent reversible
   semantics** (forward rules that save history, backward rules that undo it)
   following the approach of Lanese and Medić (`generator/`);
3. the **reversible semantics of Erlang** obtained by running the generator on
   (1), together with a causal-consistent **rollback** operator
   (`reversible-erlang/`).

The work is part of the PhD thesis *A reversible theory for distributed
systems with failures* and is described in the paper *Generation of a
Reversible Semantics for Erlang in Maude* (ICFEM 2022), whose sources are in
`docs/icfem-2022`.


## Requirements

[Maude 3.5](https://github.com/maude-lang/Maude/releases), nothing else: the
generator runs in core Maude.  Maude must find its prelude (and `file.maude`): either run the `maude` executable from the directory where it was
unpacked, or set `MAUDE_LIB` to that directory.


## Repository layout

```
erlang/                 forward semantics of Erlang
  syntax.maude            abstract syntax (expressions, patterns, clauses, ...)
  parsing.maude           parser from Erlang source files to the abstract syntax
  environment.maude       variable bindings (environment stacks)
  modenv.maude            module environment (function definitions)
  matching.maude          pattern matching
  label.maude             labels exchanged between expression and system level
  normalisation.maude     expression-level semantics (sequential evaluation)
  corebib.maude           built-in functions: self/0, spawn/2, !, receive
  entity.maude, pid.maude, process.maude, message.maude
                          the entities of a running system
  base.maude              loads all of the above
  system.maude            SYSTEM: systems are parallel compositions of entities
  rew-rules.maude         TRANSITIONS: the system-level rules
  print.maude, loop.maude user interface (Maude LOOP-MODE)
  framework.maude         entry point
  examples/               example programs (examples/plain-erlang contains
                          real Erlang code that is *not* supported, kept as
                          reference)

generator/              derivation of the reversible semantics
  generate.sh             entry point
  syntax-transform.maude  adds keys, memories and placeholders to SYSTEM
  produce-fwd-sem.maude   forward reversible rules (label fwd)
  produce-bwd-sem.maude   backward rules (label bwd)
  code-manipulation.maude entry points of the transformation
  print-module.maude      prints a meta-module as Maude source
  validate.maude          checks that the input respects the format
  helper.maude            meta-level utilities
  runtime/keys.maude      keys and placeholders (used by the generated code)
  runtime/rollback.maude  causal-consistent rollback (semantics independent)

reversible-erlang/      the reversible semantics of Erlang
  generated-system.maude  GENERATED from erlang/system.maude
  generated-rules.maude   GENERATED from erlang/rew-rules.maude
  print.maude, loop.maude user interface
  framework.maude         entry point

tests/                  regression tests (tests/run.sh)
docs/                   paper, technical report, input format of the generator
experimental/           unfinished semantics of the pi-calculus and Orc
references/             related papers
```


## The forward semantics

```
$ cd erlang
$ maude framework.maude
Maude> load examples/purchase.erl
Maude> (pprint-sys)
Maude> (interactive-step(0))
Maude> (fwd-step)
```

Commands (the parentheses are required):

| command | effect |
|---|---|
| `load FILE.erl` | the example files are Maude input containing an `add-module` command |
| `(add-module(PROGRAM, f, ARGS))` | parse `PROGRAM` (a sequence of function definitions, each ending with `.`) and start process `pid(0)` running `f(ARGS)`; `ARGS` is `empty` or a sequence of values |
| `(pprint-sys)` | print the current system |
| `(interactive-step(N))` | let process `pid(N)` perform one system step, if it can |
| `(fwd-step)` | run the system until no rule applies |
| `(fwd-step(K))` | perform at most `K` system steps (useful for non-terminating programs) |

Steps are taken fairly (`metaFrewrite`), so that the processes of a
non-terminating system such as `examples/locker.erl` all make progress.

The semantics has two layers, as in the paper:

* **expressions** (`normalisation.maude`, `corebib.maude`) are evaluated by
  equations on configurations `< Label, EnvStack, Exp >`.  The system level
  asks for a step with a *request* label (`req-gen`, `self(P)`,
  `funcall(ModEnv)`, `req-receive(V)`, `req-spawn(P)`) and the expression
  level answers with what happened (`tau`, `P ! V`, `received`,
  `spawn(F, Args)`, `crashed`);
* **systems** (`rew-rules.maude`) are evolved by the rules of module
  `TRANSITIONS`: `sys-local`, `sys-call`, `sys-self`, `sys-send`,
  `sys-receive`, `sys-spawn` and `sys-crash`.  A message in transit is an
  entity of its own, so mailboxes are unordered, as in the paper.

### Supported fragment

Function definitions with several clauses, patterns and guards
(`f(0) -> 1 ; f(N) when N > 0 -> ...`), variables (including `_`), atoms,
integers with `+ - *` and the comparisons `< > =< >= == /=`, tuples, lists
(`[]`, `[a, b, c]`, `[H | T]`), pattern matching `P = E`, `case` and
`receive` with guards, function calls (local, `erlang:spawn/2` with the
arguments given as a list, `self/0`), `!`.

Not supported: `if`, `fun`s, `andalso`/`orelse`, `;` between guards,
strings, floats, `after`.  Clause bodies are evaluated in their own scope:
bindings made inside a `case` or `receive` clause are not visible after it.
A failing match makes the process crash (`#crashed`), as an uncaught
`badmatch` would; so does a call that matches no clause of a function
(`function_clause`).  `examples/guards.erl` shows the sequential features.


## The reversible semantics

```
$ cd reversible-erlang
$ maude framework.maude
Maude> load ../erlang/examples/purchase.erl
Maude> (fwd-step(6))
Maude> (roll(1))
```

| command | effect |
|---|---|
| `load FILE.erl`, `(add-module(...))` | as above; every entity gets a key |
| `(pprint-sys)` | print the system: every entity is shown with its key, then the history (memories) |
| `(interactive-step(N, 'fwd))` | process `pid(N)` performs one forward step |
| `(interactive-step(N, 'bwd))` | undo a step of `pid(N)` whose effects are all still in the system (typically its last one); it fails if that step has consequences that must be undone first |
| `(fwd-step)`, `(fwd-step(K))` | as above, with the reversible forward rules |
| `(roll(K))` | causal-consistent rollback: undo the step that consumed the entity with key `K` together with all and only the steps that depend on it.  `K` is written as printed, without `key`, e.g. `(roll(1))` or `(roll(2 1 3 0))` |

Each line of the history reads

```
  sys-send key(1) -> key(1 1) key(2 1)
```

meaning: rule `sys-send` consumed the entity with key `key(1)` and produced
the entities with keys `key(1 1)` and `key(2 1)`.

### How the reversible semantics is obtained

Every entity `E` of a system is tagged with a unique key, `E * key(L)`, and
every forward step `LHS => RHS` becomes

```
LHS => RHS' || [ R x L ; LHS ; @: key(L1) || ... || @: key(Ln) ]
```

where the entities of `RHS'` carry fresh keys `key(i L)` derived from the key
`key(L)` of the first entity of the left-hand side, and the memory records the
name `R` of the rule, the whole left-hand side and a placeholder `@: key(Li)`
for each produced entity.  The backward rule is the forward rule read from
right to left: a step can be undone exactly when all the entities that it
produced are present, i.e. none of them has been consumed by a later step.

`roll(K)` (`generator/runtime/rollback.maude`) computes, from the memories,
the set of steps that causally depend on the step that consumed `key(K)` and
undoes them, latest first, using the generated backward rules.  It is
independent of Erlang.


## Regenerating the reversible semantics

```
$ generator/generate.sh                 # erlang/ -> reversible-erlang/
$ generator/generate.sh SEM_DIR OUT_DIR # any semantics in the expected format
```

The generator overwrites only `generated-system.maude` and
`generated-rules.maude`; the user interface (`print.maude`, `loop.maude`,
`framework.maude`) is written by hand for each semantics.  The format that
the input semantics must follow is described in
[`docs/input-format.md`](docs/input-format.md).


## Tests

```
$ tests/run.sh            # MAUDE=/path/to/maude tests/run.sh
$ tests/run.sh --update   # accept the current outputs as expected
```

The suite contains unit tests of the expression semantics and of pattern
matching, runs every example with the forward and with the reversible
semantics, exercises interactive steps, backward steps and rollback, and
checks that the committed generated files are up to date with the
generator.  It runs on every push (`.github/workflows/tests.yml`).


## Credits

The Erlang semantics started from the Erlang verifier of Martin Neuhäußer
(<https://github.com/martin-neuhaeusser/erlang-verifier>, GPL, see
`erlang/LICENSE`).
