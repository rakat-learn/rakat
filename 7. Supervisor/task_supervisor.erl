-module(task_supervisor).
-behaviour(supervisor).

%% Public API
-export([start_link/0]).

%% Supervisor callback
-export([init/1]).

%% Starts the supervisor process
start_link() ->
    supervisor:start_link({local, ?MODULE}, ?MODULE, []).

%% Defines restart strategy, intensity limits, and child worker specifications
init([]) ->
    io:format("[SUPERVISOR] Initializing with one_for_one strategy...~n"),
    SupFlags = #{
        strategy => one_for_one,
        intensity => 3,
        period => 5
    },
    ChildSpecs = [
        #{
            id => worker_a,
            start => {task_worker, start_link, [worker_a]},
            restart => permanent,
            shutdown => 2000,
            type => worker,
            modules => [task_worker]
        },
        #{
            id => worker_b,
            start => {task_worker, start_link, [worker_b]},
            restart => permanent,
            shutdown => 2000,
            type => worker,
            modules => [task_worker]
        }
    ],
    {ok, {SupFlags, ChildSpecs}}.

