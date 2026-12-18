--- Concurrent example: a receive with several clauses consumes both
--- messages, in any order.

(add-module(

  start() ->
    P = erlang : spawn(doreceive, []),
    P ! hello,
    P ! world .

  doreceive() ->
    receive
      hello -> got_hello ;
      world -> got_world
    end,
    receive
      hello -> got_hello ;
      world -> got_world
    end .

, start, empty))
