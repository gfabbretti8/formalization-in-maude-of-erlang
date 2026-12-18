--- A call that matches no clause of a function makes the process crash,
--- like Erlang's function_clause error.

(add-module(

  main() -> fact(-1) .

  fact(0) -> 1 ;
  fact(N) when N > 0 -> N * fact(N - 1) .

, main, empty))
