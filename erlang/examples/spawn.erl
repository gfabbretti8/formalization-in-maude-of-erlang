--- Concurrent example: spawning processes with zero, one and two arguments.

(add-module(

  start() ->
    erlang : spawn(zero, []),
    erlang : spawn(one, [1]),
    erlang : spawn(two, [1 | 2]),
    ok .

  zero() -> done .

  one(X) -> X + 1 .

  two(X, Y) -> X + Y .

, start, empty))
