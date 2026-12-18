--- Sequential features: functions defined by several clauses, with
--- patterns and guards, list literals, the anonymous variable _, and
--- receive clauses with guards.
---
--- main spawns a producer that sends one message for each element of a
--- list, and collects the answers: the positive numbers, classified as
--- small or big together with their factorial, and the others.

(add-module(

  main() ->
    Self = self(),
    Numbers = [3, -1, 7, 0],
    erlang : spawn(producer, [Self, Numbers]),
    collect(len(Numbers), []) .

  producer(_, []) -> done ;
  producer(To, [X | Xs]) when X > 0 -> To ! {pos, X}, producer(To, Xs) ;
  producer(To, [_ | Xs]) -> To ! {skip}, producer(To, Xs) .

  collect(0, Acc) -> Acc ;
  collect(N, Acc) ->
    receive
      {pos, X} when X >= 5 -> collect(N - 1, [{big, X, fact(X)} | Acc]) ;
      {pos, X} -> collect(N - 1, [{small, X, fact(X)} | Acc]) ;
      {skip} -> collect(N - 1, [skipped | Acc])
    end .

  len([]) -> 0 ;
  len([_ | T]) -> 1 + len(T) .

  fact(0) -> 1 ;
  fact(N) when N > 0 -> N * fact(N - 1) .

, main, empty))
