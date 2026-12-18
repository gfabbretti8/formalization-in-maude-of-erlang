# Forward semantics of Erlang

Executable semantics of a fragment of Erlang in Maude.  Run it with

    maude framework.maude

and load one of the programs in `examples/`.  See the README at the root of
the repository for the commands, the supported fragment and the structure of
the semantics; every file starts with a comment describing its content.

The files are organised so that the generator (`../generator`) can derive
the reversible semantics: `base.maude` loads everything below the system
level, `system.maude` contains module `SYSTEM` and `rew-rules.maude` module
`TRANSITIONS` (see `../docs/input-format.md`).

`examples/plain-erlang/` contains ordinary Erlang programs used as reference;
they use features that are not supported and cannot be loaded.

This code started from the Erlang verifier of Martin Neuhäußer,
<https://github.com/martin-neuhaeusser/erlang-verifier>, distributed under
the GPL (see `LICENSE`).
