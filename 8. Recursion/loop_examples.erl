-module(loop_examples).
-export([
    countdown/1,
    sum_list/1,
    for_each_demo/1,
    event_loop/1
]).

countdown(0) ->
    io:format("Done!~n"),
    ok;
countdown(N) when is_integer(N), N > 0 ->
    io:format("Count: ~p~n", [N]),
    countdown(N - 1).

sum_list(List) ->
    sum_list(List, 0).

sum_list([], Acc) ->
    Acc;
sum_list([Head | Tail], Acc) ->
    sum_list(Tail, Acc + Head).

for_each_demo(Items) ->
    lists:foreach(fun(Item) ->
        io:format("Item: ~p~n", [Item])
    end, Items),
    [Item * 2 || Item <- Items].

event_loop(State) ->
    receive
        {add, X} ->
            NewState = State + X,
            io:format("State updated to ~p~n", [NewState]),
            event_loop(NewState);
        {get_state, ReplyTo} ->
            ReplyTo ! {state, State},
            event_loop(State);
        stop ->
            io:format("Stopping loop with final state: ~p~n", [State]),
            ok
    end.
