-module(telemetry_sup).
-behaviour(supervisor).

-export([start_link/0, init/1]).

start_link() ->
    supervisor:start_link({local, ?MODULE}, ?MODULE, []).

init([]) ->
    SupFlags = #{
        strategy => one_for_one,
        intensity => 5,
        period => 10
    },

    ChildSpecs = [
        #{
            id => telemetry_aggregator,
            start => {telemetry_aggregator, start_link, []},
            restart => permanent,
            shutdown => 5000,
            type => worker,
            modules => [telemetry_aggregator]
        },
        #{
            id => telemetry_worker_1,
            start => {telemetry_worker, start_link, [telemetry_worker_1]},
            restart => permanent,
            shutdown => 5000,
            type => worker,
            modules => [telemetry_worker]
        },
        #{
            id => telemetry_worker_2,
            start => {telemetry_worker, start_link, [telemetry_worker_2]},
            restart => permanent,
            shutdown => 5000,
            type => worker,
            modules => [telemetry_worker]
        }
    ],

    {ok, {SupFlags, ChildSpecs}}.
