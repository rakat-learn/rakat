-module(my_gen_server).
-behaviour(gen_server).

-export([start_link/1, get_state/0, do_call/1, do_cast/1, stop/0]).

-export([
    init/1,
    handle_call/3,
    handle_cast/2,
    handle_info/2,
    terminate/2,
    code_change/3
]).

-define(SERVER, ?MODULE).

%%%===================================================================
%%% Public API
%%%===================================================================

start_link(InitialArg) ->
    gen_server:start_link({local, ?SERVER}, ?MODULE, InitialArg, []).

get_state() ->
    gen_server:call(?SERVER, get_state).

do_call(Request) ->
    gen_server:call(?SERVER, {do_call, Request}).

do_cast(Msg) ->
    gen_server:cast(?SERVER, {do_cast, Msg}).

stop() ->
    gen_server:stop(?SERVER).

%%%===================================================================
%%% gen_server Callbacks
%%%===================================================================

init(InitialArg) ->
    State = #{
        init_arg => InitialArg,
        counter => 0
    },
    {ok, State}.

%% Handles synchronous calls (gen_server:call/2,3)
handle_call(get_state, _From, State) ->
    {reply, {ok, State}, State};
handle_call({do_call, Request}, _From, #{counter := Count} = State) ->
    NewCount = Count + 1,
    NewState = State#{counter => NewCount, last_request => Request},
    {reply, {ok, NewCount}, NewState};
handle_call(_Unknown, _From, State) ->
    {reply, {error, unknown_call}, State}.

%% Handles asynchronous casts (gen_server:cast/2)
handle_cast({do_cast, Msg}, #{counter := Count} = State) ->
    NewCount = Count + 1,
    NewState = State#{counter => NewCount, last_cast => Msg},
    {noreply, NewState};
handle_cast(_Unknown, State) ->
    {noreply, State}.

%% Handles out-of-band messages (e.g., plain '!' messages, timeouts, or EXITs)
handle_info(Info, State) ->
    io:format("[~p] Unhandled info message: ~p~n", [?SERVER, Info]),
    {noreply, State}.

%% Cleanup when the server terminates
terminate(Reason, _State) ->
    io:format("[~p] Terminating with reason: ~p~n", [?SERVER, Reason]),
    ok.

%% Handles hot code upgrades
code_change(_OldVsn, State, _Extra) ->
    {ok, State}.
