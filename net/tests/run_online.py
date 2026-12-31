#!/usr/bin/env python3
"""Plays whole online sessions with several copies of the game on this computer.

Everything stays local: a small stand-in for the introduction service, one for the address server, and a relay that
adds delay, jitter, loss and outages. Usage: python3 net/tests/run_online.py [name of one test]
"""
import collections, concurrent.futures, heapq, http.server, json, os, pathlib, random, shutil, socket, struct, subprocess, sys
import tempfile, threading, time, traceback

ROOT = pathlib.Path(__file__).resolve().parents[2]
SCREEN = ["--headless"]      # what the copies are drawn on


class Mailbox:
    """The parts of ntfy the game uses."""
    def __init__(self):
        self.topics = collections.defaultdict(list)
        self.lock = threading.Condition()
        box = self

        class Handler(http.server.BaseHTTPRequestHandler):
            protocol_version = "HTTP/1.1"
            def log_message(self, *a): pass
            def do_POST(self):
                body = self.rfile.read(int(self.headers["Content-Length"])).decode()
                with box.lock:
                    n = sum(len(v) for v in box.topics.values()) + 1
                    box.topics[self.path.strip("/")].append({"id": f"m{n}", "event": "message", "message": body})
                    box.lock.notify_all()
                self.send_response(200); self.send_header("Content-Length", "2"); self.end_headers()
                self.wfile.write(b"{}")
            def do_GET(self):
                path, _, query = self.path.partition("?")
                topic = path.strip("/").split("/")[0]
                since = query.partition("since=")[2]
                self.send_response(200); self.send_header("Transfer-Encoding", "chunked"); self.end_headers()
                def line(obj):
                    data = (json.dumps(obj) + "\n").encode()
                    self.wfile.write(b"%x\r\n%s\r\n" % (len(data), data)); self.wfile.flush()
                messages = box.topics[topic]
                at = len(messages)
                if since[-1:] in ("h", "m") and since[:-1].isdigit(): at = 0
                for i, m in enumerate(messages):
                    if m["id"] == since: at = i + 1
                try:
                    line({"event": "open", "id": "o"})
                    while True:
                        with box.lock:
                            if at >= len(messages): box.lock.wait(5)
                            new = messages[at:]
                        at += len(new)
                        for m in new: line(m)
                        if not new: line({"event": "keepalive", "id": "k"})
                except OSError: pass
        self.server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        self.server.daemon_threads = True
        threading.Thread(target=self.server.serve_forever, daemon=True).start()
        self.url = f"http://127.0.0.1:{self.server.server_port}"


class Stun:
    def __init__(self):
        self.sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); self.sock.bind(("127.0.0.1", 0))
        self.address = "127.0.0.1:%d" % self.sock.getsockname()[1]
        threading.Thread(target=self.run, daemon=True).start()
    def run(self):
        while True:
            try: data, who = self.sock.recvfrom(2000)
            except OSError: return  # closed, to be opened elsewhere
            if len(data) < 20 or data[:2] != b"\0\1": continue
            ip = struct.unpack("!I", socket.inet_aton(who[0]))[0] ^ 0x2112A442
            attr = struct.pack("!HHBBHI", 0x20, 8, 0, 1, who[1] ^ 0x2112, ip)
            self.sock.sendto(b"\1\1" + struct.pack("!H", len(attr)) + data[4:20] + attr, who)


class Relay:
    """Sits between a player and the host and spoils the connection."""
    def __init__(self, target, delay=0.0, jitter=0.0, loss=0.0):
        self.target, self.delay, self.jitter, self.loss, self.cut = target, delay, jitter, loss, False
        self.front = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); self.front.bind(("127.0.0.1", 0))
        self.port = self.front.getsockname()[1]
        self.backs, self.heap, self.cv, self.n, self.bytes = {}, [], threading.Condition(), 0, 0
        threading.Thread(target=self.up, daemon=True).start()
        threading.Thread(target=self.out, daemon=True).start()
    def later(self, sock, data, to):
        self.bytes += len(data)
        if self.cut or random.random() < self.loss: return
        with self.cv:
            self.n += 1
            heapq.heappush(self.heap, (time.time() + self.delay + random.random() * self.jitter, self.n, sock, data, to))
            self.cv.notify()
    def up(self):
        while True:
            data, who = self.front.recvfrom(65536)
            if who not in self.backs:
                back = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); back.bind(("127.0.0.1", 0))
                self.backs[who] = back
                threading.Thread(target=self.down, args=(back, who), daemon=True).start()
            self.later(self.backs[who], data, self.target)
    def down(self, back, who):
        while True:
            try: data, _ = back.recvfrom(65536)
            except OSError: continue
            self.later(self.front, data, who)
    def out(self):
        while True:
            with self.cv:
                while not self.heap or self.heap[0][0] > time.time():
                    self.cv.wait(max(0.0, self.heap[0][0] - time.time()) if self.heap else None)
                _, _, sock, data, to = heapq.heappop(self.heap)
            try: sock.sendto(data, to)
            except OSError: pass


class Player:
    def __init__(self, session, name, tiny=False, extra=()):
        self.dir, self.name, self.n = session.dir, name, 0
        self.log = open(self.dir / f"{name}.log", "w")
        self.proc = subprocess.Popen(["godot"] + SCREEN + [ "--path", str(ROOT), "--max-fps", "60", "--script",
            "res://net/tests/peer.gd", "--", f"--dir={self.dir}", f"--name={name}", f"--player-id={name}", f"--player-name={name}",
            f"--introducer={session.box.url}", f"--stun={session.stun.address}"] + ["--tiny-world"] * tiny + list(extra), stdout=self.log, stderr=self.log,
            env={**os.environ, "XDG_DATA_HOME": str(self.dir / ("home_" + name))})  # saves and settings of their own
        self.wait(lambda m: m.get("up"))
    def said(self):
        path = self.dir / f"{self.name}.out"
        return [json.loads(l) for l in path.read_text().splitlines() if l.endswith("}")] if path.exists() else []
    def wait(self, test, limit=40, start=0):
        end = time.time() + limit
        while time.time() < end:
            for m in self.said()[start:]:
                if test(m): return m
            assert self.proc.poll() is None, f"{self.name} stopped"
            time.sleep(0.05)
        raise AssertionError(f"{self.name}: nothing after {limit}s; last heard {self.said()[-4:]}")
    def mark(self): return len(self.said())
    def order(self, **what):
        with open(self.dir / f"{self.name}.in", "a") as f: f.write(json.dumps(what) + "\n")
    def call(self, method, *args): self.order(do="call", method=method, args=list(args))
    def ui(self, what, *args):
        m = self.mark(); self.order(do="ui", call=what, args=list(args))
        return self.wait(lambda x: x.get("ui") == what, 40, m)["answer"]
    def report(self):
        self.n += 1
        self.order(do="report", id=self.n)
        return self.wait(lambda m: m.get("report") == self.n)
    def until(self, test, limit=20):
        end = time.time() + limit
        while time.time() < end:
            r = self.report()
            if test(r): return r
            time.sleep(0.2)
        raise AssertionError(f"{self.name}: never happened; {json.dumps(r)[:1500]}")
    def state(self, wanted, limit=40, start=0): return self.wait(lambda m: m.get("state") == wanted, limit, start)


class Session:
    def __init__(self):
        self.dir = pathlib.Path(tempfile.mkdtemp(prefix="venturer_net_"))
        self.box, self.stun, self.players = Mailbox(), Stun(), []
    def player(self, name, tiny=False):
        p = Player(self, name, tiny); self.players.append(p); return p
    def host(self, tiny=False):
        h = self.player("Ann", tiny); h.call("host_session", {})
        self.code = h.wait(lambda m: m.get("state") == "lobby")["code"]
        self.port = h.report()["port"]
        return h
    def close(self):
        errors = []
        for p in self.players:
            p.proc.kill(); p.proc.wait()
            text = (self.dir / f"{p.name}.log").read_text()
            errors += [f"{p.name}: {l}" for l in text.splitlines() if "ERROR" in l and "still in use at exit" not in l]
        return errors


def seat(report, name): return next((s for s in report["roster"] if s["name"].startswith(name)), None)


def test_code_only(s):
    """Three players find each other with nothing but the code, and a fourth is refused."""
    h = s.host()
    time.sleep(1)
    a, b, c = s.player("Bob"), s.player("Cat"), s.player("Dan")
    for p in (a, b):
        p.call("join_session", s.code.lower()); p.state("lobby")
    r = h.until(lambda r: len(r["roster"]) == 3)
    assert len({x["station"] for x in r["roster"]}) == 3, r["roster"]
    c.call("join_session", s.code)
    assert "full" in c.wait(lambda m: "failed" in m)["failed"]
    c.call("join_session", "ABCDE-ABCDE")
    assert "Nobody" in c.wait(lambda m: "Nobody" in m.get("failed", ""), 40)["failed"]
    c.call("join_session", f"ABCDE-ABCDE@127.0.0.1:{s.port}")
    c.wait(lambda m: "answered" in m.get("failed", ""))
    a.call("share_page", "torpedoes")
    h.until(lambda r: r["pages"] == 1); b.until(lambda r: r["pages"] == 1)
    text = json.dumps(s.box.topics)
    assert s.code.replace("-", "") not in text and "127.0" not in text and str(s.port) not in text
    h.call("leave_session")
    assert "closed the crew" in a.wait(lambda m: "failed" in m)["failed"]
    a.call("join_session", s.code)
    assert "gone home" in a.wait(lambda m: "gone home" in m.get("failed", ""))["failed"]


def test_ask_first(s):
    """The host lets newcomers in one by one, can turn them away, and can shut the hatch."""
    h = s.host()
    h.order(do="setting", key="multiplayer/join_policy", value="ask")
    h.order(do="answers", names={"Bob": True, "Cat": False})
    time.sleep(1)
    a, b, c = s.player("Bob"), s.player("Cat"), s.player("Dan")
    a.call("join_session", s.code); b.call("join_session", s.code)
    a.state("lobby")
    assert "let you in" in b.wait(lambda m: "failed" in m)["failed"]
    assert [x["name"] for x in h.report()["roster"]] == ["Ann", "Bob"]
    h.order(do="setting", key="multiplayer/join_policy", value="closed")
    time.sleep(.3)
    c.call("join_session", s.code)
    assert "closed" in c.wait(lambda m: "failed" in m)["failed"]


def patrol(s, tiny=False, **bad):
    h = s.host(tiny)
    relay = Relay(("127.0.0.1", s.port), **bad)
    a, b = s.player("Bob"), s.player("Cat")
    a.call("join_session", f"{s.code}@127.0.0.1:{relay.port}"); a.state("lobby")
    b.call("join_session", f"{s.code}@127.0.0.1:{s.port}"); b.state("lobby")
    h.call("start_patrol", {"seed": 5})
    for p in (h, a, b): p.state("in_patrol")
    return h, a, b, relay


def test_poor_link(s):
    """120 to 200 ms each way with 10% loss: orders all arrive, events come in order, the picture keeps up."""
    h, a, b, relay = patrol(s, tiny=True, delay=0.12, jitter=0.08, loss=0.10)
    for p in (h, a, b): p.order(do="send", on=True)
    before = a.report(); relay.bytes = 0
    for angle in (5.0, 12.0, -20.0): a.call("send_command", "rudder", {"angle_deg": angle})
    a.until(lambda r: r["snapshot"]["boat"]["rudder_deg"] == -20.0)
    a.call("send_command", "rudder", {"angle_deg": 90.0})
    assert "30" in a.wait(lambda m: m.get("ok") is False)["reason"]
    a.call("request_time_rate", 8)
    b.until(lambda r: r["vote"].get("by", "").startswith("Bob") and r["vote"]["needed"] == 3)
    time.sleep(10)
    after = a.report()
    seconds = after["snapshot"]["clock"]["time_s"] - before["snapshot"]["clock"]["time_s"]
    rate = (after["states"] - before["states"]) / seconds
    lag = h.report()["snapshot"]["clock"]["time_s"] - after["snapshot"]["clock"]["time_s"]
    assert rate > 3.5, f"only {rate:.1f} states a second"
    ticks = after["ticks"]
    assert ticks == list(range(ticks[0], ticks[0] + len(ticks))), ticks
    assert len(after["voices"]) == 2 and len(after["poses"]) == 2, after["voices"]
    ping = seat(h.report(), "Bob")["ping_ms"]
    assert 200 < ping < 700, ping
    assert abs(after["scene"]["ships"][0]["x_m"] - after["snapshot"]["clock"]["time_s"] * 5.0) < 0.001
    print(f"    {rate:.1f} states/s, {lag:.1f} s between reports, ping {ping} ms, {relay.bytes / seconds / 1000:.0f} kB/s both ways with voice")


def test_real_patrol(s):
    """The real simulation over a poor link: a friend steers, dives and votes, and everyone sees the same boat."""
    h, a, b, relay = patrol(s, delay=0.08, jitter=0.05, loss=0.05)
    a.call("send_command", "rudder", {"angle_deg": 20.0})
    a.call("send_command", "telegraph", {"order": "half"})
    a.until(lambda r: r["snapshot"].get("boat") and r["snapshot"]["boat"]["rudder_deg"] > 10 and r["snapshot"]["boat"]["telegraph"] == "half")
    a.call("send_command", "telegraph", {"order": "warp"})
    a.wait(lambda m: m.get("ok") is False)
    a.call("set_desk", "salvo", 3)
    b.call("set_pause_vote", True)
    r = a.until(lambda r: len(r["snapshot"]["clock"]["pause_votes"]) == 1)
    b.call("set_pause_vote", False)
    relay.bytes = 0; t = time.time(); time.sleep(6)
    rate = relay.bytes / (time.time() - t) / 1000
    mine, theirs = h.report(), a.report()
    for section in ("boat", "weapons", "contacts", "objective", "crew"):
        assert mine["snapshot"][section].__class__ == theirs["snapshot"][section].__class__
        if isinstance(mine["snapshot"][section], dict): assert mine["snapshot"][section].keys() == theirs["snapshot"][section].keys()
    assert abs(mine["snapshot"]["boat"]["heading_deg"] - theirs["snapshot"]["boat"]["heading_deg"]) < 3
    print(f"    real patrol: {rate:.0f} kB/s for one friend, without voice")


def test_dropout(s):
    """The link dies for 15 seconds mid-patrol. The crew covers, then the player returns to the same station."""
    h, a, b, relay = patrol(s, delay=0.03)
    was = seat(h.report(), "Bob")["station"]
    m = a.mark(); relay.cut = True
    a.order(do="mailbox", url="http://127.0.0.1:9")  # or the game finds another way round within seconds
    a.state("reconnecting", 20, m)
    r = h.until(lambda r: not seat(r, "Bob")["connected"])
    assert was in r["stand_in"] and seat(r, "Bob")["stand_in"], r["stand_in"]
    time.sleep(5); relay.cut = False; a.order(do="mailbox", url=s.box.url)
    a.state("in_patrol", 40, m)
    r = h.until(lambda r: seat(r, "Bob")["connected"])
    assert seat(r, "Bob")["station"] == was and was not in r["stand_in"] and len(r["roster"]) == 3
    r = a.until(lambda r: r["snapshot"].get("clock", {}).get("time_s", 0) > 5)
    assert r["starts"] == 1, "the boat was loaded again"
    # A crash instead: the game restarts and joins with the code.
    a.proc.kill(); a.proc.wait(); (s.dir / "Bob.out").unlink(); (s.dir / "Bob.in").unlink()
    h.until(lambda r: not seat(r, "Bob")["connected"])
    a2 = s.player("Bob"); a2.call("join_session", s.code); a2.state("in_patrol")
    r = h.until(lambda r: seat(r, "Bob")["connected"])
    assert seat(r, "Bob")["station"] == was and len(r["roster"]) == 3
    # A quick restart: back before the host has missed the old link. Nothing may be sent to that one afterwards.
    a2.proc.kill(); a2.proc.wait(); (s.dir / "Bob.out").unlink(); (s.dir / "Bob.in").unlink(); old = seat(r, "Bob")["peer_id"]
    a2 = s.player("Bob"); assert seat(h.report(), "Bob")["connected"], "too slow to test this"
    a2.call("join_session", f"{s.code}@127.0.0.1:{s.port}"); a2.state("in_patrol")
    h.until(lambda r: seat(r, "Bob")["peer_id"] != old)
    h.call("set_options", {"note": 1}); a2.until(lambda r: r["options"].get("note") == 1); b.until(lambda r: r["options"].get("note") == 1)
    h.until(lambda r: seat(r, "Bob")["connected"] and len(r["roster"]) == 3)
    # Someone new replaces a player who went for good.
    b.order(do="quit"); h.until(lambda r: not seat(r, "Cat")["connected"])
    d = s.player("Dan"); d.call("join_session", s.code); d.state("in_patrol")
    r = h.until(lambda r: seat(r, "Dan") is not None)
    assert len(r["roster"]) == 3 and seat(r, "Cat") is None
    h.call("remove_player", seat(r, "Dan")["peer_id"])
    assert "removed" in d.wait(lambda m: "failed" in m)["failed"]
    d.call("join_session", f"{s.code}@127.0.0.1:{s.port}")
    d.wait(lambda m: "removed you from this crew" in m.get("failed", ""))
    h.proc.kill()
    a2.state("reconnecting", 30)


def test_slow_loading(s):
    """A computer that freezes for 15 seconds while loading is not dropped."""
    h = s.host(); a = s.player("Bob")
    a.call("join_session", f"{s.code}@127.0.0.1:{s.port}"); a.state("lobby")
    h.call("start_patrol", {}); a.state("loading")
    a.order(do="stop", ms=15000)
    h.state("in_patrol", 40); a.state("in_patrol")
    assert h.report()["roster"][1]["connected"]
    assert not [m for m in a.said() if m.get("state") == "reconnecting"]


def test_chatty_loading(s):
    """A computer that reports its loading hundreds of times a second still gets into the patrol."""
    h = s.host(); a = s.player("Bob")
    a.call("join_session", f"{s.code}@127.0.0.1:{s.port}"); a.state("lobby")
    a.order(do="chatter"); time.sleep(0.3)
    h.call("start_patrol", {}); a.state("loading")
    h.state("in_patrol", 15); a.state("in_patrol", 15)


def test_campaign(s):
    """Between patrols the crew shares the campaign, comes back to the lobby together and sails again."""
    h, a, b, relay = patrol(s, delay=0.05, loss=0.03)
    seats = [(x["name"], x["station"]) for x in h.report()["roster"]]
    for turn in range(2):
        marks = [p.mark() for p in (h, a, b)]
        h.call("return_to_lobby")
        for p, m in zip((h, a, b), marks): p.state("lobby", 20, m)
        assert [(x["name"], x["station"]) for x in a.report()["roster"]] == seats
        log = [{"day": i, "text": f"{turn} " + "patrol " * 40} for i in range(130)]  # about 40 KB
        h.call("set_options", {"campaign": {"day": turn, "log": log}})
        for p in (a, b): p.until(lambda r: r["options"].get("campaign", {}).get("log") == log)
        before = b.report()["voices"]
        a.order(do="send", on=True); b.until(lambda r: sum(r["voices"].values()) > sum(before.values()) + 50); a.order(do="send", on=False)
        marks = [p.mark() for p in (h, a, b)]
        h.call("start_patrol", {"seed": 6, "campaign_options": {"date": f"1941-03-0{turn + 2}"}})
        for p, m in zip((h, a, b), marks): p.state("in_patrol", 40, m)
        r = a.until(lambda r: r["snapshot"].get("clock"))
        assert f"1941-03-0{turn + 2}" in json.dumps(r["snapshot"]["clock"]), r["snapshot"]["clock"]
        assert "campaign_options" not in r["options"] and "campaign_options" not in h.report()["options"]


ATTACK_SEED = int(os.environ.get("ATTACK_SEED", "7"))


def test_attack(s):
    """Two friends find, mark and torpedo a ship through the real stations, then slip away."""
    s.players = [Player(s, n, extra=["--whole-game"]) for n in ("Ann", "Bob")]
    h, b = s.players
    h.order(do="situation", name="good_shot", seed=ATTACK_SEED)
    h.call("host_session", {})
    s.code = h.wait(lambda m: m.get("state") == "lobby")["code"]
    time.sleep(1)
    b.call("join_session", s.code)
    h.until(lambda r: len(r["roster"]) == 2)
    for p in s.players: p.call("set_ready", True)
    h.call("start_patrol", {"seed": ATTACK_SEED})
    for p in s.players: p.state("in_patrol", 40)
    # Beginning near her track leaves the outcome to the two players, not to where the ship happens to go.
    h.order(do="hands", job="helm", near=True)
    b.order(do="hands", job="attack")
    for p in s.players: p.order(do="speed", rate=5)
    for p in (b, h):
        done = p.wait(lambda m: "finished" in m, 640)  # a ship lost once takes some eight minutes to meet again
        assert done["problem"] == "", [m["step"] for q in s.players for m in q.said() if "step" in m][-30:] + [done]
    boat = h.report()["snapshot"]["boat"]
    assert boat["alive"]


def test_gun(s):
    """One friend works the deck gun and the other passes the shells, and sees them at it."""
    s.players = [Player(s, n, extra=["--whole-game"]) for n in ("Ann", "Bob")]
    h, b = s.players
    h.order(do="situation", name="deep_water", seed=3, changes={"ships": [], "traffic": []})
    h.call("host_session", {})
    s.code = h.wait(lambda m: m.get("state") == "lobby")["code"]
    time.sleep(1)
    b.call("join_session", s.code)
    h.until(lambda r: len(r["roster"]) == 2)
    for p in s.players: p.call("set_ready", True)
    h.call("start_patrol", {"seed": 3})
    for p in s.players: p.state("in_patrol", 40)
    for p in s.players: p.order(do="speed", rate=3)
    h.order(do="hands", job="gun"); b.order(do="hands", job="gun_load")
    for p in (h, b):
        done = p.wait(lambda m: "finished" in m, 100)
        assert done["problem"] == "", (p.name, done["problem"])


def test_friend_dives(s):
    """A friend on a slow line turns the depth dial down from the surface, and she dives."""
    s.players = [Player(s, n, extra=["--whole-game"]) for n in ("Ann", "Bob")]
    h, b = s.players
    h.order(do="situation", name="deep_water", seed=3, changes={"ships": [], "traffic": [], "boat": {"surfaced": True}})
    h.call("host_session", {})
    s.code = h.wait(lambda m: m.get("state") == "lobby")["code"]
    relay = Relay(("127.0.0.1", int(h.report()["port"])), delay=0.12, jitter=0.04, loss=0.02)
    time.sleep(1)
    b.call("join_session", f"{s.code}@127.0.0.1:{relay.port}")
    h.until(lambda r: len(r["roster"]) == 2)
    for p in s.players: p.call("set_ready", True)
    h.call("start_patrol", {"seed": 3})
    for p in s.players: p.state("in_patrol", 40)
    b.order(do="hands", job="quiet_dive")
    done = b.wait(lambda m: "finished" in m, 300)
    assert done["problem"] == "", done["problem"]
    assert h.report()["snapshot"]["boat"]["depth_m"] > 26


def whole_game(s, *names):
    """Complete copies of the game, with their menus and the boat."""
    s.players += [Player(s, n, extra=["--whole-game"]) for n in names]
    return s.players[-len(names):]


def go_home(h, crew):
    """The crew sets course for home, and the patrol ends for everybody."""
    marks = [p.mark() for p in crew]
    h.call("send_command", "end_patrol", {})
    h.until(lambda r: r["options"].get("campaign_debrief") and r["options"]["campaign"]["state"] == "in_port", 90)
    h.call("return_to_lobby")
    for p, m in zip(crew, marks): p.state("lobby", 30, m)
    for p in crew: p.until(lambda r: r["screen"] == "DebriefScreen")


def test_whole_campaign(s):
    """The real campaign with real menus: a friend for one patrol, the next alone, and a patrol gone on with from its save."""
    h, b = whole_game(s, "Ann", "Bob")
    h.ui("campaign.begin", {"seed": 3, "difficulty": "normal"})
    s.code = h.wait(lambda m: m.get("state") == "lobby")["code"]
    time.sleep(1); b.call("join_session", s.code); b.state("lobby")
    seen = h.report()["options"]["campaign"]
    b.until(lambda r: r["options"].get("campaign") == seen)
    assert h.ui("campaign.order", "wait", {"days": 3})
    b.until(lambda r: r["options"]["campaign"]["day"] == seen["day"] + 3)
    assert not b.ui("campaign.order", "wait", {"days": 3}), "a friend gave the campaign an order"
    me = b.report()["id"]
    b.call("set_desk", f"point_{me}", "first_contact")  # a friend points at the chart
    h.until(lambda r: r["desk"].get(f"point_{me}") == "first_contact")
    b.call("set_ready", True); h.until(lambda r: seat(r, "Bob")["ready"])
    h.ui("top._press_go")
    for p in (h, b): p.state("in_patrol", 60)
    there = b.until(lambda r: r["snapshot"].get("clock"))
    assert there["options"]["campaign"]["state"] == "at_sea" and "campaign_options" not in there["options"]
    go_home(h, (h, b))
    for p in (h, b):
        r = p.report()
        assert len(r["options"]["campaign"]["log"]) == 1 and len(r["roster"]) == 2, r["options"]["campaign"]["log"]
    b.call("leave_session"); h.until(lambda r: len(r["roster"]) == 1)
    # Alone now. The game is closed at sea, and the patrol and its campaign go on together.
    m = h.mark(); h.ui("ui.pop"); h.ui("top._press_go"); h.state("in_patrol", 60, m)
    h.until(lambda r: r["snapshot"].get("clock", {}).get("time_s", 0) > 3)
    was = h.report()["snapshot"]["clock"]["time_s"]
    assert h.ui("keeper.save")
    h.proc.kill(); h.proc.wait(); (s.dir / "Ann.out").unlink(); (s.dir / "Ann.in").unlink()
    h, = whole_game(s, "Ann")
    h.order(do="saves"); about = h.wait(lambda m: "saves" in m)["saves"][0]
    assert about["campaign"] and about["at_sea"], about
    assert h.ui("campaign.open", about)
    s.code = h.wait(lambda m: m.get("state") == "lobby")["code"]
    h.ui("top._press_go"); h.state("in_patrol", 60)
    assert h.until(lambda r: r["snapshot"].get("clock"))["snapshot"]["clock"]["time_s"] >= was - 1
    # Someone new comes aboard at sea for the rest of this patrol, and reads the debrief with the host.
    c, = whole_game(s, "Cat")
    c.call("join_session", s.code); c.state("in_patrol", 60)
    c.until(lambda r: r["snapshot"].get("clock"))
    go_home(h, (h, c))
    assert len(c.report()["options"]["campaign"]["log"]) == 2


def again(s, h):
    """The host starts the game again and opens the patrol that was saved at sea."""
    (s.dir / "Ann.out").unlink(); (s.dir / "Ann.in").unlink()
    h, = whole_game(s, "Ann")
    h.order(do="saves"); about = h.wait(lambda m: "saves" in m)["saves"][0]
    assert about["at_sea"], about
    assert h.ui("campaign.open", about)
    return h, h.wait(lambda m: m.get("state") == "lobby")["code"]


def test_host_stops(s):
    """The host's game stops at sea. The friend is told, waits, and is taken aboard when the host goes on from the save.
    Then the host leaves on purpose, and the friend comes back with the code they already had."""
    h, b = whole_game(s, "Ann", "Bob")
    h.ui("campaign.begin", {"seed": 9, "difficulty": "normal", "date": "1942-07-01"})
    code = h.wait(lambda m: m.get("state") == "lobby")["code"]
    time.sleep(1); b.call("join_session", code); b.state("lobby")
    sail(h, (h, b))
    b.call("set_station", "sensors"); h.until(lambda r: seat(r, "Bob")["station"] == "sensors")
    h.until(lambda r: r["snapshot"]["clock"]["time_s"] > 5)
    kept = h.report(); assert h.ui("keeper.save")
    m = b.mark(); h.proc.kill(); h.proc.wait()
    b.state("reconnecting", 30, m)
    told = b.wait(lambda x: "stopped answering" in x.get("progress", ""), 90, m)["progress"]
    assert told.startswith("Ann's game") and "saved" in told, told
    m = b.mark()
    h, now = again(s, h)
    assert now == code, "the crew was given another code"
    b.state("lobby", 90, m); assert len(h.until(lambda r: len(r["roster"]) == 2)["roster"]) == 2
    sail(h, (h, b))
    r = h.until(lambda r: r["snapshot"].get("clock"))
    assert r["snapshot"]["clock"]["time_s"] >= kept["snapshot"]["clock"]["time_s"] - 1
    assert seat(r, "Bob")["station"] == "sensors", r["roster"]
    # On purpose this time.
    assert h.ui("keeper.save")
    m = b.mark(); h.call("leave_session")
    told = b.wait(lambda x: "failed" in x, 30, m)["failed"]
    assert "saved on Ann's computer" in told and code[:5] in told, told
    h.order(do="quit"); h.proc.wait(20)
    h, now = again(s, h); assert now == code
    time.sleep(1); m = b.mark(); b.call("join_session", code); b.state("lobby", 60, m)
    sail(h, (h, b))


def test_loading(s):
    """Two friends load a tube with their own hands. The host's game stops half way and goes on from the save, then a friend's
    game stops too. What was done stays done, and between them they finish the tube."""
    h, b = whole_game(s, "Ann", "Bob")
    h.ui("campaign.begin", {"seed": 9, "difficulty": "normal", "date": "1942-07-01"})
    code = h.wait(lambda m: m.get("state") == "lobby")["code"]
    time.sleep(1); b.call("join_session", code); b.state("lobby")
    sail(h, (h, b))
    tube = lambda r, n=2: next(t for t in r["snapshot"]["weapons"]["tubes"] if t["id"] == n)
    h.call("send_command", "silent_running", {"on": True})     # so that no sailor helps
    spares = h.report()["snapshot"]["weapons"]["reloads"]
    h.order(do="hurt", rooms={}, empty_tubes=[2])
    b.until(lambda r: tube(r)["state"] == "empty")
    for p in (h, b): p.order(do="hands", job="quiet_load")
    b.until(lambda r: tube(r)["state"] == "loading" and tube(r)["progress"] >= 0.25, 150)
    for p in (h, b): p.order(do="hands_off")
    time.sleep(3); kept = tube(h.report())
    assert kept["state"] == "loading" and kept["progress"] < 0.95, kept
    assert h.ui("keeper.save")
    m = b.mark(); h.proc.kill(); h.proc.wait(); b.state("reconnecting", 30, m)
    m = b.mark(); h, now = again(s, h); b.state("lobby", 90, m); h.until(lambda r: len(r["roster"]) == 2)
    sail(h, (h, b))
    after = tube(b.until(lambda r: r["snapshot"].get("weapons")))
    assert after["state"] == "loading" and after["stage"] == kept["stage"] and abs(after["progress"] - kept["progress"]) < 0.03, (kept, after)
    h.call("send_command", "silent_running", {"on": True})
    # One stroke or two, and the friend is gone. The host takes over where they left off.
    b.order(do="hands", job="quiet_load")
    h.until(lambda r: tube(r)["progress"] > after["progress"] + 0.05, 90)
    b.proc.kill(); b.proc.wait()
    h.order(do="hands", job="quiet_load")
    done = h.until(lambda r: tube(r)["state"] == "loaded", 180)
    assert done["snapshot"]["weapons"]["reloads"] == spares - 1, done["snapshot"]["weapons"]["reloads"]


def test_damaged_home(s):
    """A badly damaged T-class: fire in the motor room, two leaks, dark rooms, broken gear. Ann brings her up by hand while Bob
    walks the boat and puts out the fire and stops the leaks. Then they go home, and both read what became of her."""
    h, b = whole_game(s, "Ann", "Bob")
    h.ui("campaign.begin", {"seed": 9, "difficulty": "normal", "date": "1942-07-01"})
    code = h.wait(lambda m: m.get("state") == "lobby")["code"]
    time.sleep(1); b.call("join_session", code); b.state("lobby")
    sail(h, (h, b))
    h.call("set_station", "helm"); b.call("set_station", "engineering")
    h.call("send_command", "assist", {"job": "repair", "on": False})
    h.order(do="hurt", hull=0.55, gear={"attack_periscope": 0.1, "lighting": 0.2, "after_planes": 0.3, "diesels": 0.45},
            rooms={"motor_room": {"fire": 0.35, "smoke": 0.4, "power": False}, "stowage": {"leak": 0.03, "water": 0.13, "power": False}, "messes": {"leak": 0.02, "water": 0.05}})
    hurt = b.until(lambda r: any(c["fire"] > 0 for c in r["snapshot"]["damage"]["compartments"]))
    assert hurt["snapshot"]["damage"]["hull"] < 0.6
    for p in (h, b): p.order(do="speed", rate=3)
    marks = {p: p.mark() for p in (h, b)}
    h.order(do="hands", job="home"); b.order(do="hands", job="repair")
    for p in (h, b):
        done = p.wait(lambda m: "finished" in m, 330, marks[p])
        assert done["problem"] == "", (p.name, done["problem"], [m["step"] for m in p.said() if "step" in m][-12:])
    rooms = {c["id"]: c for c in b.report()["snapshot"]["damage"]["compartments"]}
    assert not any(c["fire"] or c["leak_tps"] for c in rooms.values()), rooms
    r = h.until(lambda r: r["snapshot"]["boat"]["surfaced"]); assert r["snapshot"]["boat"]["alive"]
    for attempt in range(60):  # nobody goes home with a warship close
        m = h.mark(); h.call("send_command", "end_patrol", {})
        answer = h.wait(lambda x: x.get("result") == "end_patrol", 10, m)
        if answer["ok"]: break
        time.sleep(3)
    for p in (h, b):
        r = p.until(lambda r: r["options"].get("campaign_debrief") and r["options"]["campaign"]["state"] == "in_port", 60)
        assert r["options"]["campaign"]["boat"]["hull"] < 0.7, r["options"]["campaign"]["boat"]["hull"]
    h.call("return_to_lobby")
    for p in (h, b): p.until(lambda r: r["screen"] == "DebriefScreen")


def test_campaign_log(s):
    """What a patrol cost is in the log: a torpedo fired in a campaign is counted, and goes from the stores in port."""
    h, = whole_game(s, "Ann")
    h.ui("campaign.begin", {"seed": 3, "difficulty": "normal"}); h.state("lobby")
    h.ui("top._press_go"); h.state("in_patrol", 60)
    h.order(do="speed", rate=8)
    h.call("send_command", "tube_ready", {"tube": 1, "ready": True})
    h.until(lambda r: r["snapshot"].get("weapons") and r["snapshot"]["weapons"]["tubes"][0]["state"] == "ready", 60)
    h.call("send_command", "fire", {"tubes": [1]})
    h.until(lambda r: r["snapshot"]["weapons"]["tubes"][0]["state"] in ("fired", "empty", "loading"), 30)
    end = time.time() + 120
    while h.report()["options"]["campaign"]["state"] == "at_sea" and time.time() < end:  # refused while the torpedo runs
        h.call("send_command", "end_patrol", {}); time.sleep(1)
    h.order(do="speed", rate=1)
    told = h.until(lambda r: r["options"].get("campaign_debrief"))["options"]["campaign_debrief"]
    assert told["torpedoes_fired"] == 1 and not told["lost"], told
    h.call("return_to_lobby"); h.until(lambda r: r["screen"] == "DebriefScreen")


def test_lost_boat(s):
    """The boat is lost with two aboard. The crew is picked up, takes another boat and sails again."""
    h, b = whole_game(s, "Ann", "Bob")
    h.ui("campaign.begin", {"seed": 5, "difficulty": "normal"})
    s.code = h.wait(lambda m: m.get("state") == "lobby")["code"]
    time.sleep(1); b.call("join_session", s.code); b.state("lobby")
    b.call("set_ready", True); h.until(lambda r: seat(r, "Bob")["ready"])
    h.ui("top._press_go")
    for p in (h, b): p.state("in_patrol", 60)
    marks = [p.mark() for p in (h, b)]
    h.order(do="sink")
    for p in (h, b): p.until(lambda r: r["options"].get("campaign_debrief", {}).get("lost"))
    h.call("return_to_lobby")
    for p, m in zip((h, b), marks): p.state("lobby", 30, m)
    for p in (h, b): p.until(lambda r: r["screen"] == "DebriefScreen"); p.ui("ui.pop")
    seen = b.report()["options"]["campaign"]
    ready = [x for x in seen["boats"] if x["state"] == "ready"]
    assert ready, seen["boats"]
    assert h.ui("campaign.order", "take_boat", {"boat": ready[0]["id"]})
    b.until(lambda r: (r["options"]["campaign"]["boat"] or {}).get("id") == ready[0]["id"])
    b.call("set_ready", True); h.until(lambda r: seat(r, "Bob")["ready"])
    marks = [p.mark() for p in (h, b)]
    h.ui("top._press_go")
    for p, m in zip((h, b), marks): p.state("in_patrol", 60, m)
    assert b.report()["options"]["boat_id"] == ready[0]["class_id"]


def sail(h, crew):
    """Everybody is ready, the host puts to sea, and all have the boat of the campaign around them."""
    for p in crew:
        if p is not h: p.call("set_ready", True)
    h.until(lambda r: all(x["ready"] or x["is_host"] for x in r["roster"]))
    marks = [p.mark() for p in crew]
    h.ui("top._press_go")
    for p, m in zip(crew, marks): p.state("in_patrol", 90, m)
    boat = h.report()["options"]["campaign"]["boat"]
    for p in crew:
        r = p.until(lambda r: r["snapshot"].get("weapons") and r["scene"].get("boat"))
        assert r["options"]["boat_id"] == boat["class_id"], (p.name, r["options"]["boat_id"], boat["class_id"])
        assert len(r["snapshot"]["weapons"]["tubes"]) == {"t_class": 10, "u_class": 4, "s_class": 7}[boat["class_id"]] or boat["refits"], len(r["snapshot"]["weapons"]["tubes"])
        assert sorted(r["scene"]["boat"].get("refits", [])) == sorted(boat["refits"]), (p.name, r["scene"]["boat"].get("refits"), boat["refits"])


def test_long_campaign(s):
    """Four patrols one after another with a friend: a refit, two changes of boat, and the game closed at sea in the middle."""
    h, b = whole_game(s, "Ann", "Bob")
    h.ui("campaign.begin", {"seed": 9, "difficulty": "normal", "date": "1942-07-01"})
    h.ui("campaign._engine.set", "standing", 20.0)  # as well thought of as after some good patrols
    s.code = h.wait(lambda m: m.get("state") == "lobby")["code"]
    time.sleep(1); b.call("join_session", s.code); b.state("lobby")
    port = lambda: h.report()["options"]["campaign"]

    def back(): go_home(h, (h, b)); [p.ui("ui.pop") for p in (h, b)]

    sail(h, (h, b)); back()
    # A refit: she goes into dock, cannot sail, and comes out changed.
    refit = next(x for x in port()["refits"] if x["available"] and not x["fitted"])
    assert h.ui("campaign.order", "refit", {"refit": refit["id"]})
    assert port()["boat"]["ready_on"], "she is not in dock"
    assert h.ui("campaign.order", "wait", {"days": min(60, refit["days"] + 1)})
    b.until(lambda r: refit["id"] in r["options"]["campaign"]["boat"]["refits"] and r["options"]["campaign"]["boat"]["ready_on"] is None)
    sail(h, (h, b)); back()
    # Over to the U-class, and the game is closed at sea.
    change = lambda kind: h.ui("campaign.order", "take_boat", {"boat": next(x["id"] for x in port()["boats"] if x["class_id"] == kind and x["state"] == "ready")})
    assert change("u_class")
    sail(h, (h, b))
    h.until(lambda r: r["snapshot"]["clock"]["time_s"] > 5)
    kept = h.report(); assert h.ui("keeper.save")
    h.proc.kill(); h.proc.wait(); (s.dir / "Ann.out").unlink(); (s.dir / "Ann.in").unlink()
    b.state("reconnecting", 30); m = b.mark(); b.call("leave_session"); b.state("offline", 20, m)
    h, = whole_game(s, "Ann")
    h.order(do="saves"); about = h.wait(lambda m: "saves" in m)["saves"][0]
    assert h.ui("campaign.open", about)
    s.code = h.wait(lambda m: m.get("state") == "lobby")["code"]
    time.sleep(1); m = b.mark(); b.call("join_session", s.code); b.state("lobby", 40, m)
    sail(h, (h, b))
    assert h.report()["snapshot"]["clock"]["time_s"] >= kept["snapshot"]["clock"]["time_s"] - 1
    back()
    assert change("s_class"), port()["boats"]
    sail(h, (h, b)); back()
    for p in (h, b):
        log = p.report()["options"]["campaign"]["log"]
        assert [x["class_id"] for x in log] == ["t_class", "t_class", "u_class", "s_class"], log
        assert [x["number"] for x in log] == [1, 2, 3, 4], log


def run(name, test):
    s = Session()
    start = time.time()
    try: test(s); problem = ""
    except Exception: problem = traceback.format_exc(limit=-2)
    errors = s.close()
    if problem or errors:
        print("FAIL", name, problem, *errors[:8], f"(logs in {s.dir})", sep="\n    ", flush=True)
        return False
    shutil.rmtree(s.dir); print(f"ok   {name} ({time.time() - start:.0f}s)", flush=True)
    return True


if __name__ == "__main__":
    wanted = sys.argv[1] if len(sys.argv) > 1 else ""
    tests = [(n, t) for n, t in globals().items() if n.startswith("test_") and wanted in n]
    with concurrent.futures.ThreadPoolExecutor(3) as pool:  # each session has its own services and port
        results = list(pool.map(lambda nt: run(*nt), tests))
    sys.exit(0 if results and all(results) else 1)
