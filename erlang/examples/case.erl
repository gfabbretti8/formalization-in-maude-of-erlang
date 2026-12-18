--- Sequential example: case with several clauses and nested patterns.
--- Expected final system:  < pid(0) | atom("second") >

(add-module(

  classify(P) ->
    case P of
      {point, 0, 0} -> origin ;
      {point, X, X} -> diagonal ;
      [first | Rest] -> first ;
      [Any | [second]] -> second ;
      Other -> other
    end .

  start() ->
    classify([a | [second]]) .

, start, empty))
