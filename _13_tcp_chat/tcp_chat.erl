-module(tcp_chat).
-export([start_server/2, connect_peer/3, send_message/2, stop/1]).

start_server(Port, Name) ->
    Opts = [binary, {packet, line}, {active, false}, {reuseaddr, true}],
    {ok, ListenSocket} = gen_tcp:listen(Port, Opts),
    Acceptor = spawn(fun() -> accept_loop(ListenSocket, Name) end),
    {ok, #{listen => ListenSocket, acceptor => Acceptor}}.

accept_loop(ListenSocket, Name) ->
    case gen_tcp:accept(ListenSocket) of
        {ok, Socket} ->
            Reader = spawn(fun() -> recv_loop(Socket, Name) end),
            ok = gen_tcp:controlling_process(Socket, Reader),
            accept_loop(ListenSocket, Name);
        {error, closed} ->
            ok
    end.

connect_peer(Host, Port, Name) ->
    Opts = [binary, {packet, line}, {active, false}],
    {ok, Socket} = gen_tcp:connect(Host, Port, Opts),
    Reader = spawn(fun() -> recv_loop(Socket, Name) end),
    ok = gen_tcp:controlling_process(Socket, Reader),
    {ok, Socket}.

recv_loop(Socket, Name) ->
    case gen_tcp:recv(Socket, 0) of
        {ok, Data} ->
            io:format("[~s] ~s", [Name, binary_to_list(Data)]),
            recv_loop(Socket, Name);
        {error, closed} ->
            io:format("[~s] peer disconnected~n", [Name])
    end.

send_message(Socket, Text) ->
    Payload = list_to_binary(Text ++ "\n"),
    gen_tcp:send(Socket, Payload).

stop(#{listen := ListenSocket, acceptor := Acceptor}) ->
    exit(Acceptor, kill),
    gen_tcp:close(ListenSocket).
