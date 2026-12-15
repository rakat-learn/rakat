-module(telemetry_worker).
-behaviour(gen_server).

-export([start_link/1, ingest/3]).
-export([
    init/1,
    handle_call/3,
    handle_cast/2,
    handle_info/2,
    terminate/2,
    code_change/3
]).

-record(state, {name}).

start_link(Name) ->
    gen_server:start_link({local, Name}, ?MODULE, Name, []).

ingest(WorkerName, DeviceId, LatencyMs) ->
    gen_server:cast(WorkerName, {ingest, DeviceId, LatencyMs}).

init(Name) ->
    {ok, #state{name = Name}}.

handle_call(_Request, _From, State) ->
    {reply, {error, unknown_call}, State}.

handle_cast({ingest, _DeviceId, bad_payload}, State) ->
    %% Let It Crash: fail fast on invalid payload and let the supervisor restart
    error(invalid_telemetry_payload),
    {noreply, State};
handle_cast({ingest, DeviceId, LatencyMs}, State) when is_integer(LatencyMs), LatencyMs >= 0 ->
    telemetry_aggregator:record_metric(DeviceId, LatencyMs),
    {noreply, State};
handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.
