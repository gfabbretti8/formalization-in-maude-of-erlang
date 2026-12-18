--- Sequential example: the factorial of 10, computed by a recursive function.
--- Expected final system:  < pid(0) | eint(3628800) >

(add-module(

  fact(X) ->
    case X of
      0 -> 1 ;
      N ->
        Y = N - 1,
        N * fact(Y)
    end .

, fact, 10))
