--- Concurrent example: an echo server forwards to a target process the
--- message it receives.

(add-module(

  main() ->
    E = erlang : spawn(echo, []),
    T = erlang : spawn(target, []),
    T ! [ hello | [world] ],
    E ! T .

  target() ->
    receive
      [hello | [world]] ->
        receive
          B -> B
        end
    end .

  echo() ->
    receive
      P -> P ! pong
    end .

, main, empty))
