-module(telemetry_aggregator).
-behaviour(gen_server).

-export([start_link/0, record_metric/2, get_summary/0]).
-export([
    init/1,
    handle_call/3,
    handle_cast/2,
    handle_info/2,
    terminate/2,
    code_change/3
]).

-record(state, {
    total_events = 0,
    last_device = undefined,
    last_latency_ms = 0
}).

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

record_metric(DeviceId, LatencyMs) ->
    gen_server:cast(?MODULE, {metric, DeviceId, LatencyMs}).

get_summary() ->
    gen_server:call(?MODULE, summary).

init([]) ->
    {ok, #state{}}.

handle_call(summary, _From, State) ->
    Summary = #{
        total_events => State#state.total_events,
        last_device => State#state.last_device,
        last_latency_ms => State#state.last_latency_ms
    },
    {reply, Summary, State};
handle_call(_Request, _From, State) ->
    {reply, {error, unknown_call}, State}.

handle_cast({metric, DeviceId, LatencyMs}, State) ->
    NewState = State#state{
        total_events = State#state.total_events + 1,
        last_device = DeviceId,
        last_latency_ms = LatencyMs
    },
    {noreply, NewState};
handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.
