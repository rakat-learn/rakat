### 1> c(telemetry_aggregator), c(telemetry_worker), c(telemetry_sup).
### {ok,telemetry_sup}
### 2> {ok, _SupPid} = telemetry_sup:start_link().
### {ok,<0.83.0>}
### 3> telemetry_worker:ingest(telemetry_worker_1, <<"sensor-01">>, 18).
### ok
### 4> telemetry_worker:ingest(telemetry_worker_2, <<"sensor-02">>, 24).
### ok
### 5> telemetry_aggregator:get_summary().
### #{last_device => <<"sensor-02">>,last_latency_ms => 24,total_events => 2}
### 6> telemetry_worker:ingest(telemetry_worker_1, <<"sensor-03">>, bad_payload).
### ok
### ===ERROR REPORT==== 15-Dec-2026::17:42:43.802428 ===
### 7> telemetry_worker:ingest(telemetry_worker_1, <<"sensor-03">>, 15).
### ok
### 8> telemetry_aggregator:get_summary().
###  #{last_device => <<"sensor-03">>,last_latency_ms => 15,total_events => 3}
