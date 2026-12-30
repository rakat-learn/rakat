-module(native_web).
-export([start/1, stop/1]).

start(Port) ->
    Opts = [binary, {packet, line}, {active, false},
            {reuseaddr, true}, {backlog, 4096}],
    case gen_tcp:listen(Port, Opts) of
        {ok, ListenSocket} ->
            Acceptors = [
		spawn(
			fun() -> accept_loop(ListenSocket) end
		) || _ <- lists:seq(1, 4)
	    ],
            {ok, #{listen => ListenSocket, acceptors => Acceptors}};
        {error, Reason} -> {error, Reason}
    end.

accept_loop(ListenSocket) ->
    case gen_tcp:accept(ListenSocket) of
        {ok, Socket} -> dispatch_socket(ListenSocket, Socket);
        {error, closed} -> ok;
        {error, emfile} -> retry_accept(ListenSocket, 10);
        {error, einval} -> retry_accept(ListenSocket, 50);
        {error, _} -> accept_loop(ListenSocket)
    end.

dispatch_socket(ListenSocket, Socket) ->
    Handler = spawn(fun() -> handle_client(Socket) end),
    case gen_tcp:controlling_process(Socket, Handler) of
        ok -> ok;
        {error, _} -> gen_tcp:close(Socket)
    end,
    accept_loop(ListenSocket).

retry_accept(ListenSocket, DelayMs) ->
    timer:sleep(DelayMs),
    accept_loop(ListenSocket).

handle_client(Socket) ->
    keep_alive_loop(Socket),
    gen_tcp:close(Socket).

keep_alive_loop(Socket) ->
    case gen_tcp:recv(Socket, 0, 5000) of
        {ok, RequestLine} ->
            Keep = drain_headers(Socket, false),
            Resp = route(RequestLine, Keep),
            case gen_tcp:send(Socket, Resp) of
                ok when Keep -> keep_alive_loop(Socket);
                _ -> ok
            end;
        {error, _} -> ok
    end.

drain_headers(Socket, CloseReq) ->
    case gen_tcp:recv(Socket, 0, 5000) of
        {ok, Line} when Line =:= <<"\r\n">>; Line =:= <<"\n">> ->
            not CloseReq;
        {ok, Line} ->
            Close2 = CloseReq orelse is_close_header(Line),
            drain_headers(Socket, Close2);
        {error, _} -> false
    end.

is_close_header(Line) ->
    Lower = string:lowercase(binary_to_list(Line)),
    string:find(Lower, "connection:") =/= nomatch
        andalso string:find(Lower, "close") =/= nomatch.

route(<<"GET / HTTP/1.1", _/binary>>, Keep) ->
    build_response(200, <<"text/plain">>, <<"OK - Native Erlang HTTP Server">>, Keep);
route(<<"GET /health HTTP/1.1", _/binary>>, Keep) ->
    build_response(200, <<"application/json">>, <<"{\"status\":\"ok\"}">>, Keep);
route(_, Keep) ->
    build_response(404, <<"text/plain">>, <<"Not Found">>, Keep).

build_response(Status, ContentType, Body, Keep) ->
    Reason = reason_phrase(Status),
    Len = integer_to_binary(byte_size(Body)),
    Conn = case Keep of true -> <<"keep-alive">>; false -> <<"close">> end,
    [<<"HTTP/1.1 ">>, integer_to_binary(Status), <<" ">>, Reason, <<"\r\n">>,
     <<"Content-Type: ">>, ContentType, <<"\r\n">>,
     <<"Content-Length: ">>, Len, <<"\r\n">>,
     <<"Connection: ">>, Conn, <<"\r\n\r\n">>, Body].

reason_phrase(200) -> <<"OK">>;
reason_phrase(404) -> <<"Not Found">>.

stop(#{listen := ListenSocket, acceptors := Acceptors}) ->
    [exit(Pid, kill) || Pid <- Acceptors],
    gen_tcp:close(ListenSocket).
