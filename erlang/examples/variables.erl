--- Sequential example: variables, arithmetic, tuples and pattern matching.
--- Matching an already bound variable against its value succeeds,
--- the last line fails (Y is 44) and makes the process crash.
--- Expected final system:  < pid(0) | #crashed >

(add-module(

  start() ->
    X = 42,
    Y = X + 2 * 1,
    {A, B} = {X, Y},
    [H | T] = [A | [B]],
    X = H,
    {X, Y} = {42, 44},
    Y = 45 .

, start, empty))
