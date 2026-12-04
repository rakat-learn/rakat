-module(million_workers).
-export([run/1, worker/0, collector/3, await_completion/2]).

run(Count) when is_integer(Count), Count > 0 ->
    StartTime = erlang:monotonic_time(millisecond),
    CollectorPid = spawn(?MODULE, collector, [self(), Count, 0]),

    %% Spawn Count lightweight worker processes
    Workers = [spawn(?MODULE, worker, []) || _ <- lists:seq(1, Count)],

    %% Send a message to every worker, passing CollectorPid as reply target
    lists:foreach(fun(Pid) -> Pid ! {ping, CollectorPid} end, Workers),

    %% Delegate waiting for completion to a dedicated helper function
    await_completion(Count, StartTime).

worker() ->
    receive
        {ping, ReplyTo} ->
            ReplyTo ! {pong, self()}
    end.

collector(Parent, Target, Target) ->
    Parent ! {done, Target};
collector(Parent, Target, Acc) ->
    receive
        {pong, _FromPid} ->
            collector(Parent, Target, Acc + 1)
    end.

await_completion(Count, StartTime) ->
    receive
        {done, TotalAck} ->
            ElapsedMs = erlang:monotonic_time(millisecond) - StartTime,
            MemBytes = erlang:memory(total),
            MemMb = MemBytes / (1024 * 1024),
            io:format("Completed ~p processes in ~p ms (~.2f MB BEAM memory)~n",
                      [TotalAck, ElapsedMs, MemMb]),
            {ok, #{processes => TotalAck, elapsed_ms => ElapsedMs, memory_mb => MemMb}}
    after 60000 ->
        {error, {timeout, Count}}
    end.
