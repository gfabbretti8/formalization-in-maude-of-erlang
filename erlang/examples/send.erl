--- Concurrent example: two processes send a message to a third one, which
--- receives one of them, depending on the interleaving.

(add-module(

  testsend() ->
    R = erlang : spawn(testreceive, []),
    erlang : spawn(anothersend, [R]),
    R ! arrivederci .

  anothersend(R) ->
    R ! ciao .

  testreceive() ->
    receive
      qualcosa -> no ;
      ciao -> ciao ;
      arrivederci -> tuttobene
    end .

, testsend, empty))
