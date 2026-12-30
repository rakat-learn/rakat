-module(udp_chat).
-export([start/2, send_msg/4, stop/1]).

start(Port, Name) ->
    {ok, Socket} = gen_udp:open(Port, [binary, {active, false}]),
    Reader = spawn(fun() -> recv_loop(Socket, Name) end),
    ok = gen_udp:controlling_process(Socket, Reader),
    {ok, #{socket => Socket, reader => Reader}}.

recv_loop(Socket, Name) ->
    case gen_udp:recv(Socket, 0) of
        {ok, {_Ip, Port, Data}} ->
            io:format("[~s from ~p] ~s~n", [Name, Port, Data]),
            recv_loop(Socket, Name);
        {error, closed} ->
            ok
    end.

send_msg(Socket, Host, Port, Text) ->
    gen_udp:send(Socket, Host, Port, list_to_binary(Text)).

stop(#{socket := Socket, reader := Reader}) ->
    exit(Reader, kill),
    gen_udp:close(Socket).
