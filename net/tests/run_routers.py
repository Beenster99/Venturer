#!/usr/bin/env python3
"""Joining through two simulated home routers, using Linux network namespaces. Needs root, iproute2 and iptables.

Nothing leaves this computer: the "internet" is a bridge in its own namespace. Both homes deliberately use the same
192.168.1.x addresses, as real ones often do.
"""
import os, subprocess, sys, json, time, threading, http.server, pathlib
sys.path.insert(0, str(pathlib.Path(__file__).parent))

def sh(line): subprocess.run(line, shell=True, check=True)

if "--inside" not in sys.argv:
    os.execvp("unshare", ["unshare", "-n", "-m", sys.executable, os.path.abspath(__file__), "--inside"] + sys.argv[1:])

import run_online as online

sh("ip link set lo up; mkdir -p /run/netns; mount -t tmpfs none /run/netns")
sh("ip link add wan type bridge; ip addr add 9.9.0.1/24 dev wan; ip link set wan up")
for n, name in enumerate(["ra", "rb", "pa", "pb"]): sh(f"ip netns add {name}; ip -n {name} link set lo up")
for router, home, address in (("ra", "pa", "9.9.0.10"), ("rb", "pb", "9.9.0.20")):
    sh(f"""ip link add {router}w type veth peer name w netns {router}; ip link set {router}w master wan up
    ip -n {router} addr add {address}/24 dev w; ip -n {router} link set w up
    ip -n {router} link add home0 type veth peer name card0 netns {home}
    ip -n {router} addr add 192.168.1.1/24 dev home0; ip -n {router} link set home0 up
    ip -n {home} addr add 192.168.1.2/24 dev card0; ip -n {home} link set card0 up; ip -n {home} route add default via 192.168.1.1
    ip netns exec {router} sysctl -qw net.ipv4.ip_forward=1
    ip netns exec {router} iptables -P FORWARD DROP
    ip netns exec {router} iptables -A INPUT -i w -j DROP
    ip netns exec {router} iptables -A FORWARD -i home0 -j ACCEPT
    ip netns exec {router} iptables -A FORWARD -i w -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT""")

box, stun = online.Mailbox(), online.Stun()
stun.sock.close(); import socket
stun.sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); stun.sock.bind(("9.9.0.1", 3478))
threading.Thread(target=stun.run, daemon=True).start()
server = http.server.ThreadingHTTPServer(("9.9.0.1", 8080), box.server.RequestHandlerClass); server.daemon_threads = True
threading.Thread(target=server.serve_forever, daemon=True).start()
box.url, stun.address = "http://9.9.0.1:8080", "9.9.0.1:3478"

real = subprocess.Popen
def in_home(args, **kw):
    if isinstance(args, str): return real(args, **kw)
    home = "pa" if "--name=Ann" in args else "pb"
    return real(["ip", "netns", "exec", home] + args, **kw)
online.subprocess.Popen = in_home

def attempt(rule_a, rule_b, opened=False):
    for r, rule in (("ra", rule_a), ("rb", rule_b)):
        sh(f"ip netns exec {r} iptables -t nat -F; ip netns exec {r} iptables -t nat -A POSTROUTING -o w -p udp -j {rule}; "
           f"ip netns exec {r} iptables -t nat -A POSTROUTING -o w -j MASQUERADE")
    if opened:
        sh("ip netns exec ra iptables -t nat -A PREROUTING -i w -p udp --dport 24642 -j DNAT --to 192.168.1.2:24642; "
           "ip netns exec ra iptables -I FORWARD -i w -p udp --dport 24642 -j ACCEPT")
    sh("for r in ra rb; do ip netns exec $r conntrack -F 2>/dev/null || true; done")
    s = online.Session.__new__(online.Session)
    s.dir = pathlib.Path(online.tempfile.mkdtemp(prefix="venturer_nat_")); s.box, s.stun, s.players = box, stun, []
    try:
        s.host(); time.sleep(1)
        b = s.player("Bob"); start = time.time(); b.call("join_session", s.code)
        m = b.wait(lambda m: m.get("state") == "lobby" or "failed" in m, 100)
        return m.get("failed", "joined"), time.time() - start
    finally: s.close()

ok = True
for label, a, b, opened, wanted in (
        ("two ordinary routers", "MASQUERADE", "MASQUERADE", False, "joined"),
        ("routers that change the port", "SNAT --to-source 9.9.0.10:30000-30000", "SNAT --to-source 9.9.0.20:31000-31000", False, "joined"),
        ("a strict router at the friend's end", "MASQUERADE", "MASQUERADE --random-fully", False, "blocked"),
        ("the same, with the host's port opened", "MASQUERADE", "MASQUERADE --random-fully", True, "joined")):
    said, took = attempt(a, b, opened)
    good = wanted in said; ok &= good
    print("ok  " if good else "FAIL", f"{label}: {said} ({took:.0f}s)", flush=True)
sys.exit(0 if ok else 1)
