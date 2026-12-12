# Project directory structure
rpc/
│
├── ebin/
│
├── src/
│   └── file_sync_rpc.erl
│
├── server1/
│   └── public/
│
├── server2/
│   └── public/
│
└── server3/
    └── public/


# Setting up the directory
mkdir -p src
mkdir -p ebin

mkdir -p server1/public
mkdir -p server2/public
mkdir -p server3/public

# Compile
erlc -o ebin src/file_sync_rpc.erl

# Terminal 1 — Server 1
cd server1
erl -pa ../ebin -sname server1@root -setcookie sync_cookie

# check node
node().
# result
'server1@root'

# Terminal 2 — Server 2
cd server2
erl -pa ../ebin -sname server2@root -setcookie sync_cookie
node().

# Terminal 3 — Server 3
cd server3
erl -pa ../ebin -sname server3@root -setcookie sync_cookie
node().

# Connect each node
# Terminal 1
net_adm:ping('server2@root').
net_adm:ping('server3@root').
nodes().

# Terminal 2
net_adm:ping('server1@root').
net_adm:ping('server2@root').
nodes().

# Terminal 3
net_adm:ping('server1@root').
net_adm:ping('server2@root').
nodes().

# Running file_sync_rpc

# Terminal 1
file_sync_rpc:start().

# Terminal 2
file_sync_rpc:start().

# Terminal 3
file_sync_rpc:start().


