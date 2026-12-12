-module(multi_process_tasks).
-export([
    run/1,
    run/2,
    await_completion/4,
    worker_loop/1,
    collector_loop/3
]).

run(TotalTasks) when is_integer(TotalTasks), TotalTasks > 0 ->
    run(TotalTasks, 8).

run(TotalTasks, NumWorkers)
  when is_integer(TotalTasks), TotalTasks > 0,
       is_integer(NumWorkers), NumWorkers > 0 ->
    StartTime = erlang:monotonic_time(millisecond),

    CollectorPid = spawn(?MODULE, collector_loop, [self(), TotalTasks, 0]),

    Workers = [spawn(?MODULE, worker_loop, [CollectorPid]) || _ <- lists:seq(1, NumWorkers)],
    WorkerTuple = list_to_tuple(Workers),

    lists:foreach(
        fun(TaskId) ->
            Idx = ((TaskId - 1) rem NumWorkers) + 1,
            WorkerPid = element(Idx, WorkerTuple),
            WorkerPid ! {task, TaskId}
        end,
        lists:seq(1, TotalTasks)
    ),

    await_completion(Workers, NumWorkers, StartTime, 60000).

await_completion(Workers, NumWorkers, StartTime, TimeoutMs) ->
    receive
        {done, CompletedCount} ->
            ElapsedMs = erlang:monotonic_time(millisecond) - StartTime,
            MemMb = erlang:memory(total) / (1024 * 1024),

            lists:foreach(fun(Pid) -> Pid ! stop end, Workers),

            io:format(
                "Completed ~p tasks using ~p workers in ~p ms (~.2f MB BEAM memory)~n",
                [CompletedCount, NumWorkers, ElapsedMs, MemMb]
            ),
            {ok, #{
                tasks => CompletedCount,
                workers => NumWorkers,
                elapsed_ms => ElapsedMs,
                memory_mb => MemMb
            }}
    after TimeoutMs ->
        lists:foreach(fun(Pid) -> Pid ! stop end, Workers),
        {error, timeout}
    end.

worker_loop(CollectorPid) ->
    receive
        {task, _TaskId} ->
            CollectorPid ! task_done,
            worker_loop(CollectorPid);
        stop ->
            ok
    end.

collector_loop(ParentPid, Target, Target) ->
    ParentPid ! {done, Target};
collector_loop(ParentPid, Target, DoneCount) ->
    receive
        task_done ->
            collector_loop(ParentPid, Target, DoneCount + 1)
    end.
