-module(task_worker).
-behaviour(gen_server).

%% Public API
-export([start_link/1, run_task/2, crash_now/1]).

%% gen_server callbacks
-export([init/1, handle_call/3, handle_cast/2, terminate/2]).

%% Starts the worker and links it to the calling supervisor
start_link(Name) ->
    gen_server:start_link({local, Name}, ?MODULE, Name, []).

%% Sends a synchronous task to the worker
run_task(Name, Payload) ->
    gen_server:call(Name, {run_task, Payload}).

%% Triggers an intentional crash to demonstrate supervisor recovery
crash_now(Name) ->
    gen_server:cast(Name, crash).

%% Initializes worker state with its registered name
init(Name) ->
    io:format("[WORKER ~p] Started.~n", [Name]),
    {ok, #{name => Name, completed => 0}}.

%% Handles synchronous task execution and increments completed count
handle_call({run_task, Payload}, _From, #{name := Name, completed := Count} = State) ->
    NewCount = Count + 1,
    io:format("[WORKER ~p] Processed ~p (total: ~p).~n", [Name, Payload, NewCount]),
    {reply, {ok, Name, NewCount}, State#{completed => NewCount}}.

%% Handles asynchronous crash request
handle_cast(crash, #{name := Name} = State) ->
    io:format("[WORKER ~p] Crashing intentionally...~n", [Name]),
    exit(simulated_crash),
    {noreply, State}.

%% Logs worker termination
terminate(Reason, #{name := Name}) ->
    io:format("[WORKER ~p] Terminated with reason: ~p.~n", [Name, Reason]),
    ok.
