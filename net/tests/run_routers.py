#!/usr/bin/env python3
"""Joining through two simulated home routers, using Linux network namespaces. Needs root, iproute2 and iptables.

Nothing leaves this computer: the "internet" is a bridge in its own namespace. Both homes deliberately use the same
192.168.1.x addresses, as real ones often do. Usage: run_routers.py [words from a test's label] [-v]

What this can't show: real routers' own oddities, Windows Firewall itself, a real provider, and how far ntfy.sh and the
address servers can be relied on.
"""
import os, subprocess, sys, json, time, threading, http.server, pathlib
sys.path.insert(0, str(pathlib.Path(__file__).parent))

def sh(line): subprocess.run(line, shell=True, check=True)

if "--inside" not in sys.argv:
    os.execvp("unshare", ["unshare", "-n", "-m", sys.executable, os.path.abspath(__file__), "--inside"] + sys.argv[1:])

import run_online as online
HERE = pathlib.Path(__file__).parent

sh("ip link set lo up; mkdir -p /run/netns; mount -t tmpfs none /run/netns")
sh("ip link add wan type bridge; ip addr add 9.9.0.1/24 dev wan; ip link set wan up")
for n, name in enumerate(["ra", "rb", "pa", "pb", "pc"]): sh(f"ip netns add {name}; ip -n {name} link set lo up")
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

# A second computer in the first house, on the router's other socket
sh("""ip -n ra link add home1 type veth peer name card0 netns pc; ip -n ra link add house type bridge mcast_snooping 0
ip -n ra addr del 192.168.1.1/24 dev home0; ip -n ra link set home0 master house; ip -n ra link set home1 master house up
ip -n ra addr add 192.168.1.1/24 dev house; ip -n ra link set house up
ip -n pc addr add 192.168.1.3/24 dev card0; ip -n pc link set card0 up; ip -n pc route add default via 192.168.1.1
ip -n pa route replace default via 192.168.1.1
ip netns exec ra sysctl -qw net.bridge.bridge-nf-call-iptables=0 2>/dev/null || true""")
# The new kind of address: no translation, but the routers only let answers in
SIX = os.path.exists("/proc/sys/net/ipv6")  # some containers have none
if SIX:
    sh("ip addr add 2001:db8:f::1/64 dev wan nodad; sysctl -qw net.ipv6.conf.all.forwarding=1")
    for router, home, inner, n in (("ra", "pa", "house", 1), ("rb", "pb", "home0", 2)):
        sh(f"""ip netns exec {router} sysctl -qw net.ipv6.conf.all.forwarding=1
    ip -n {router} addr add 2001:db8:f::{n}0/64 dev w nodad; ip -n {router} addr add 2001:db8:{n}::1/64 dev {inner} nodad
    ip -n {home} addr add 2001:db8:{n}::2/64 dev card0 nodad; ip -n {home} route add default via 2001:db8:{n}::1
    ip -n {router} route add 2001:db8:{3 - n}::/64 via 2001:db8:f::{3 - n}0
    ip netns exec {router} ip6tables -A FORWARD -i w -p udp -m conntrack --ctstate NEW -j DROP""")

box, stun = online.Mailbox(), online.Stun()
stun.sock.close(); import socket
stun.sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); stun.sock.bind(("9.9.0.1", 3478))
threading.Thread(target=stun.run, daemon=True).start()
second = online.Stun(); second.sock.close()  # a strict router shows a different port to each server
second.sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); second.sock.bind(("9.9.0.1", 3479))
threading.Thread(target=second.run, daemon=True).start()
server = http.server.ThreadingHTTPServer(("9.9.0.1", 8080), box.server.RequestHandlerClass); server.daemon_threads = True
threading.Thread(target=server.serve_forever, daemon=True).start()
box.url, stun.address = "http://9.9.0.1:8080", "9.9.0.1:3478,9.9.0.1:3479"

real = subprocess.Popen
def in_home(args, **kw):
    if isinstance(args, str): return real(args, **kw)
    home = "pa" if "--name=Ann" in args else "pc" if "--name=Cat" in args else "pb"
    return real(["ip", "netns", "exec", home] + args, **kw)
online.subprocess.Popen = in_home

def inside(place, line): sh(f"ip netns exec {place} {line}")

def set_up(rule_a="MASQUERADE", rule_b="MASQUERADE", opened=False):
    """Both homes as new, with the given ways of changing ports."""
    for r, rule in (("ra", rule_a), ("rb", rule_b)):
        inside(r, "iptables -t nat -F"); inside(r, "iptables -F FORWARD"); inside(r, "iptables -F INPUT")
        inside(r, "iptables -A INPUT -i w -j DROP")
        inside(r, "iptables -A FORWARD ! -i w -j ACCEPT")
        inside(r, "iptables -A FORWARD -i w -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT")
        inside(r, f"iptables -t nat -A POSTROUTING -o w -p udp -j {rule}")
        inside(r, "iptables -t nat -A POSTROUTING -o w -j MASQUERADE")
        inside(r, "conntrack -F 2>/dev/null || true")
    for home in ("pa", "pb"): inside(home, "iptables -F")
    if opened:
        inside("ra", "iptables -t nat -A PREROUTING -i w -p udp --dport 24642 -j DNAT --to 192.168.1.2:24642")
        inside("ra", "iptables -I FORWARD -i w -p udp --dport 24642 -j ACCEPT")

class Homes:
    def __init__(self, upnp=None):
        self.s = s = online.Session.__new__(online.Session)
        s.dir = pathlib.Path(online.tempfile.mkdtemp(prefix="venturer_nat_")); s.box, s.stun, s.players = box, stun, []
        self.router = real(["ip", "netns", "exec", "ra", sys.executable, str(HERE / "fake_upnp.py"), "192.168.1.1", "9.9.0.10", upnp]) if upnp else None
        self.more = ["--upnp"] if upnp else []
        if upnp: time.sleep(.5)
    def __enter__(self): return self
    def __exit__(self, *_):
        for e in self.s.close(): print("     ", e)
        if self.router: self.router.kill(); self.router.wait()
    def player(self, name, *extra):
        p = online.Player(self.s, name, False, self.more + list(extra)); self.s.players.append(p); return p
    def host(self, settled=lambda m: m.get("link", "checking") != "checking"):
        h = self.player("Ann"); h.call("host_session", {})
        self.code = h.wait(lambda m: m.get("state") == "lobby")["code"]
        link = h.wait(settled, 60); self.link = link; time.sleep(1)
        return h
    def join(self, p, text=None):
        start = time.time(); at = p.mark(); p.call("join_session", text or self.code)
        m = p.wait(lambda m: m.get("state") == "lobby" or "failed" in m, 110, at)
        self.took = time.time() - start
        return m.get("failed", "joined")

STRICT = "MASQUERADE --random-fully"

def simple(rule_a, rule_b, opened, upnp, wanted, link=""):
    def run():
        set_up(rule_a, rule_b, opened)
        with Homes(upnp) as t:
            t.host(); said = t.join(t.player("Bob"))
            assert wanted in said, said
            assert link in t.link["text"], t.link
            return said
    return run

def upnp_port_taken():
    """Another computer in the house already has the port, so the router is asked for the next."""
    set_up(rule_b=STRICT)
    with Homes("taken") as t:
        t.host(); said = t.join(t.player("Bob")); assert said == "joined" and t.link["link"] == "open", (said, t.link)

def no_introductions():
    """The service that introduces friends is out of reach for both: the long code still works, and it comes back later."""
    set_up()
    for r in ("ra", "rb"): inside(r, "iptables -I FORWARD -p tcp --dport 8080 -j REJECT")
    with Homes("open") as t:
        h = t.host(lambda m: "isn't answering" in m.get("text", ""))
        b = t.player("Bob"); said = t.join(b); assert "long code" in said, said
        assert t.link["long_code"].endswith("@9.9.0.10:24642"), t.link
        assert t.join(b, t.link["long_code"]) == "joined"
        b.call("leave_session"); at = h.mark()
        for r in ("ra", "rb"): inside(r, "iptables -D FORWARD -p tcp --dport 8080 -j REJECT")
        h.wait(lambda m: m.get("link") == "open" and "answering" not in m["text"], 90, at)
        time.sleep(1); b.until(lambda r: r["state"] == "offline"); assert t.join(b) == "joined"

def host_firewall():
    """Windows Firewall on the host drops whatever it didn't ask for. The host's own knocks still let friends in."""
    set_up(); inside("pa", "iptables -A INPUT -i card0 -p udp -m conntrack --ctstate NEW -j DROP")
    with Homes("open") as t: t.host(); said = t.join(t.player("Bob")); assert said == "joined", said

def same_home():
    """Two computers in one house, with the same firewall on the host's."""
    set_up()
    inside("pa", "iptables -A INPUT -i card0 -p udp -m conntrack --ctstate NEW -j DROP")
    with Homes() as t:
        t.host(); said = t.join(t.player("Cat")); assert said == "joined", said

def no_game_traffic():
    """A friend whose network, like a school's, lets no game traffic out."""
    set_up(); inside("rb", "iptables -I FORWARD -p udp -j DROP")
    with Homes("open") as t:
        t.host(); b = t.player("Bob"); said = t.join(b); assert "own network" in said, said
        r = check(b); assert r["joining_state"] == "poor" and "game" in r["joining"], r

def only_ipv6():
    """The old kind of address carries nothing between the homes, only the new kind does."""
    set_up()
    for r in ("ra", "rb"): inside(r, "iptables -I FORWARD -p udp -j DROP")
    with Homes() as t: t.host(); said = t.join(t.player("Bob")); assert said == "joined", said

def other_version():
    set_up()
    with Homes("open") as t:
        h = t.host(); said = t.join(t.player("Bob", "--pretend-version=0.4.0")); assert "you should get" in said, said
        h.wait(lambda m: "0.4.0" in m.get("notice", ""), 10)
        said = t.join(t.s.players[1], t.link["long_code"]); assert "you should get" in said, said

def host_sleeps():
    """The host's laptop sleeps, and the router comes back with another address meanwhile."""
    set_up()
    with Homes() as t:
        h = t.host(); b = t.player("Bob"); assert t.join(b) == "joined"
        at = b.mark(); h.order(do="stop", ms=25000)
        b.wait(lambda m: m.get("state") == "reconnecting", 40, at)
        sh("ip -n ra addr add 9.9.0.11/24 dev w; ip -n ra addr del 9.9.0.10/24 dev w; ip -n ra addr add 9.9.0.11/24 dev w 2>/dev/null || true")
        inside("ra", "conntrack -F 2>/dev/null || true")
        try: b.wait(lambda m: m.get("state") == "lobby", 80, at)
        finally: sh("ip -n ra addr add 9.9.0.10/24 dev w; ip -n ra addr del 9.9.0.11/24 dev w; ip -n ra addr add 9.9.0.10/24 dev w 2>/dev/null || true")

def check(p):
    at = p.mark(); p.call("check_connection")
    r = p.wait(lambda m: "check" in m and not m["check"]["running"], 60, at)["check"]
    for secret in ("9.9.0.", "192.168.", "100.64", p.name, "2001:"): assert secret not in json.dumps(r), r
    return r

def checks(upnp, rule, hosting, word):
    def run():
        set_up(rule, rule)
        with Homes(upnp) as t:
            r = check(t.player("Ann")); assert r["hosting_state"] == hosting and r["joining_state"] == "good" and word in r["copy"], r
            if upnp == "open":
                time.sleep(1); left = subprocess.run(["ip", "netns", "exec", "ra", "iptables-save"], capture_output=True, text=True).stdout
                assert "DNAT" not in left, "the test left the port open"
            return r["copy"] if "-v" in sys.argv else ""
    return run

def check_offline():
    set_up(); inside("ra", "iptables -I FORWARD -j DROP")
    with Homes() as t: r = check(t.player("Ann")); assert "offline" in r["hosting"] and r["verdict"] == "poor", r

TESTS = {
    "two ordinary routers": simple("MASQUERADE", "MASQUERADE", False, None, "joined"),
    "routers that change the port": simple("SNAT --to-source 9.9.0.10:30000-30000", "SNAT --to-source 9.9.0.20:31000-31000", False, None, "joined"),
    "a strict router at the friend's end": simple("MASQUERADE", STRICT, False, None, "blocked"),
    "the same, with the host's port opened by hand": simple("MASQUERADE", STRICT, True, None, "joined"),
    "the same, with a router that opens the port": simple("MASQUERADE", STRICT, False, "open", "joined", "has opened"),
    "both strict, the router refuses": simple(STRICT, STRICT, False, "refuse", "Press Join once more", "would not open"),
    "both strict, two routers in a row": simple(STRICT, STRICT, False, "behind", "let someone else host", "second router"),
    "both strict, a shared address": simple(STRICT, STRICT, False, "shared", "let someone else host", "shares one address"),
    "the port is taken by another computer": upnp_port_taken,
    "the introduction service is down": no_introductions,
    "a firewall on the host's computer": host_firewall,
    "two computers in one house": same_home,
    "a network that blocks games": no_game_traffic,
    **({"nothing but IPv6 between them": only_ipv6} if SIX else {}),
    "a friend on an older version": other_version,
    "the host's laptop sleeps": host_sleeps,
    "check: the router opens the port": checks("open", "MASQUERADE", "good", "test message came through"),
    "check: a router without UPnP": checks(None, "MASQUERADE", "fair", "Without an open port"),
    "check: a strict router": checks(None, STRICT, "poor", "changes the port"),
    "check: a shared address": checks("shared", "MASQUERADE", "fair", "shares one address"),
    "check: two routers in a row": checks("behind", STRICT, "poor", "second router"),
    "check: offline": check_offline,
}
wanted = [a for a in sys.argv[1:] if not a.startswith("-")]
ok = True
for label, test in TESTS.items():
    if wanted and not any(w in label for w in wanted): continue
    start = time.time()
    try: said, good = test() or "", True
    except AssertionError as e: said, good = str(e)[:1500], False
    ok &= good
    print("ok  " if good else "FAIL", f"{label} ({time.time() - start:.0f}s) {said}", flush=True)
if not SIX: print("skip nothing but IPv6 between them: this computer has no IPv6")
os._exit(0 if ok else 1)
