
-module(file_sync_rpc).

-behaviour(gen_server).

-export([
    start/0,
    start/1,
    stop/0,
    apply_remote/1
]).

-export([
    init/1,
    handle_call/3,
    handle_cast/2,
    handle_info/2,
    terminate/2,
    code_change/3
]).

-include_lib("kernel/include/file.hrl").

-record(state, {
    root,
    peers = [],
    snapshot = #{},
    interval = 1000
}).

%% =========================================
%% PUBLIC API
%% =========================================

%% Start with all connected Erlang nodes.
start() ->
    start(nodes()).

%% Start with explicitly configured peers.
start(Peers) when is_list(Peers) ->
    gen_server:start_link(
        {local, ?MODULE},
        ?MODULE,
        Peers,
        []
    ).

%% Stop file synchronization.
stop() ->
    gen_server:stop(?MODULE).

%% Receive changes from remote servers.
apply_remote(Event) ->
    gen_server:cast(
        ?MODULE,
        {remote, Event}
    ).

%% =========================================
%% GEN_SERVER INIT
%% =========================================

init(Peers) ->

    Root = filename:absname("public"),

    %% Create public directory if it does not exist.
    filelib:ensure_dir(
        filename:join(Root, "placeholder")
    ),

    %% Initial snapshot.
    Snapshot = scan(Root),

    io:format("~n"),
    io:format("========================================~n"),
    io:format(" FILE SYNC RPC STARTED~n"),
    io:format("========================================~n"),

    io:format("[~p] Monitoring: ~s~n",
        [node(), Root]),

    io:format("[~p] Peers: ~p~n",
        [node(), Peers]),

    io:format("[~p] Polling interval: 1000 ms~n",
        [node()]),

    io:format("========================================~n~n"),

    erlang:send_after(1000, self(), scan),

    {ok, #state{
        root = Root,
        peers = Peers,
        snapshot = Snapshot,
        interval = 1000
    }}.

%% =========================================
%% HANDLE CALL
%% =========================================

handle_call(_Request, _From, State) ->
    {reply, ok, State}.

%% =========================================
%% HANDLE CAST
%% =========================================

%% Receive and apply remote changes.
handle_cast({remote, Event}, State) ->

    case apply_event(State#state.root, Event) of

        ok ->
            io:format(
                "[~p] [REMOTE CHANGE] ~s~n",
                [node(), describe(Event)]
            );

        {error, Reason} ->
            io:format(
                "[~p] [REMOTE ERROR] ~s : ~p~n",
                [node(), describe(Event), Reason]
            );

        Other ->
            io:format(
                "[~p] [REMOTE ERROR] ~s : ~p~n",
                [node(), describe(Event), Other]
            )
    end,

    %% Update snapshot to prevent echo synchronization.
    NewSnapshot = scan(State#state.root),

    {noreply, State#state{
        snapshot = NewSnapshot
    }};

handle_cast(_Message, State) ->
    {noreply, State}.

%% =========================================
%% HANDLE INFO
%% =========================================

handle_info(scan, State) ->

    %% Scan local public directory.
    NewSnapshot = scan(State#state.root),

    %% Detect local changes.
    Events = detect_changes(
        State#state.root,
        State#state.snapshot,
        NewSnapshot
    ),

    %% Broadcast detected changes.
    lists:foreach(
        fun(Event) ->

            io:format(
                "[~p] [LOCAL CHANGE] ~s~n",
                [node(), describe(Event)]
            ),

            broadcast(
                State#state.peers,
                Event
            )

        end,
        Events
    ),

    %% Schedule next scan.
    erlang:send_after(
        State#state.interval,
        self(),
        scan
    ),

    {noreply, State#state{
        snapshot = NewSnapshot
    }};

handle_info(_Message, State) ->
    {noreply, State}.

%% =========================================
%% BROADCAST USING ERLANG RPC
%% =========================================

broadcast(Peers, Event) ->

    lists:foreach(
        fun(Peer) ->

            Result = rpc:cast(
                Peer,
                ?MODULE,
                apply_remote,
                [Event]
            ),

            io:format(
                "[~p] [RPC] Sending to ~p : ~p~n",
                [node(), Peer, Result]
            )

        end,
        Peers
    ).

%% =========================================
%% EVENT DESCRIPTION
%% =========================================

describe({mkdir, Path}) ->
    lists:flatten(
        io_lib:format("CREATE DIRECTORY: ~s", [Path])
    );

describe({put_file, Path, _Binary}) ->
    lists:flatten(
        io_lib:format("CREATE / UPDATE FILE: ~s", [Path])
    );

describe({delete, Path}) ->
    lists:flatten(
        io_lib:format("DELETE: ~s", [Path])
    );

describe(Event) ->
    lists:flatten(
        io_lib:format("UNKNOWN EVENT: ~p", [Event])
    ).

%% =========================================
%% DIRECTORY SCANNER
%% =========================================

scan(Root) ->
    scan_dir(Root, "", #{}).

scan_dir(Directory, Relative, Acc) ->

    case file:list_dir(Directory) of

        {ok, Files} ->

            lists:foldl(
                fun(Name, Map) ->

                    FullPath = filename:join(
                        Directory,
                        Name
                    ),

                    RelativePath =
                        case Relative of
                            "" ->
                                Name;

                            _ ->
                                filename:join(
                                    Relative,
                                    Name
                                )
                        end,

                    case file:read_file_info(FullPath) of

                        %% Directory detected.
                        {ok, #file_info{
                            type = directory
                        }} ->

                            Map1 = maps:put(
                                RelativePath,
                                directory,
                                Map
                            ),

                            scan_dir(
                                FullPath,
                                RelativePath,
                                Map1
                            );

                        %% Regular file detected.
                        {ok, #file_info{
                            type = regular
                        }} ->

                            case file:read_file(FullPath) of

                                {ok, Binary} ->

                                    Hash = erlang:md5(Binary),

                                    maps:put(
                                        RelativePath,
                                        {file, Hash},
                                        Map
                                    );

                                _ ->
                                    Map
                            end;

                        _ ->
                            Map
                    end

                end,
                Acc,
                Files
            );

        _ ->
            Acc
    end.

%% =========================================
%% DETECT CHANGES
%% =========================================

detect_changes(Root, Old, New) ->

    OldKeys = maps:keys(Old),
    NewKeys = maps:keys(New),

    %% Detect newly created directories.
    NewDirs = [
        {mkdir, Path}
        || Path <- NewKeys,
           maps:get(Path, New) =:= directory,
           maps:get(Path, Old, undefined) =:= undefined
    ],

    %% Detect new and modified files.
    ChangedFiles = lists:filtermap(
        fun(Path) ->

            case maps:get(Path, New) of

                {file, _Hash} = NewInfo ->

                    case maps:get(
                        Path,
                        Old,
                        undefined
                    ) =:= NewInfo of

                        true ->
                            false;

                        false ->

                            FullPath = filename:join(
                                Root,
                                Path
                            ),

                            case file:read_file(FullPath) of

                                {ok, Binary} ->
                                    {
                                        true,
                                        {put_file, Path, Binary}
                                    };

                                _ ->
                                    false
                            end
                    end;

                _ ->
                    false
            end

        end,
        NewKeys
    ),

    %% Detect deleted files and directories.
    DeletedPaths = [
        Path
        || Path <- OldKeys,
           not maps:is_key(Path, New)
    ],

    %% Delete children before parent directories.
    SortedDeleted = lists:sort(
        fun(A, B) ->
            length(filename:split(A)) >
            length(filename:split(B))
        end,
        DeletedPaths
    ),

    DeletedEvents = [
        {delete, Path}
        || Path <- SortedDeleted
    ],

    NewDirs ++ ChangedFiles ++ DeletedEvents.

%% =========================================
%% APPLY REMOTE CHANGES
%% =========================================

%% Create directory.
apply_event(Root, {mkdir, RelativePath}) ->

    case safe_path(Root, RelativePath) of

        {ok, FullPath} ->

            filelib:ensure_dir(
                filename:join(
                    FullPath,
                    "placeholder"
                )
            );

        Error ->
            Error
    end;

%% Create or update file.
apply_event(Root, {put_file, RelativePath, Binary}) ->

    case safe_path(Root, RelativePath) of

        {ok, FullPath} ->

            case filelib:ensure_dir(FullPath) of

                ok ->
                    file:write_file(
                        FullPath,
                        Binary
                    );

                Error ->
                    Error
            end;

        Error ->
            Error
    end;

%% Delete file or directory.
apply_event(Root, {delete, RelativePath}) ->

    case safe_path(Root, RelativePath) of

        {ok, FullPath} ->

            case file:read_file_info(FullPath) of

                {ok, #file_info{
                    type = directory
                }} ->

                    file:del_dir(FullPath);

                {ok, _} ->

                    file:delete(FullPath);

                {error, enoent} ->
                    ok;

                Error ->
                    Error
            end;

        Error ->
            Error
    end.

%% =========================================
%% PATH VALIDATION
%% =========================================

safe_path(Root, RelativePath) ->

    Parts = filename:split(RelativePath),

    Valid =
        RelativePath =/= "" andalso
        filename:pathtype(RelativePath) =:= relative
        andalso
        not lists:member("..", Parts)
        andalso
        not lists:member(".", Parts),

    case Valid of

        true ->
            {ok, filename:join(Root, RelativePath)};

        false ->
            {error, invalid_path}
    end.

%% =========================================
%% TERMINATE
%% =========================================

terminate(_Reason, _State) ->

    io:format(
        "[~p] FILE SYNC STOPPED~n",
        [node()]
    ),

    ok.

code_change(_OldVersion, State, _Extra) ->
    {ok, State}.
