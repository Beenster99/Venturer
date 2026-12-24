"""Three complete copies of the game for two whole patrols of a campaign, with pretend players at the real controls.
On the way the second player's connection fails for a while, and the third player's game is killed and started again.
Not part of the usual checks: it takes about ten minutes. After limit seconds a patrol is ended where it stands.

    python3 net/tests/play_three.py [kind=landing] [seed=3] [speed=3] [limit=300]
"""
import json, os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import run_online as R

o = dict(kind="landing", seed="3", speed="3", limit="300"); o.update(a.split("=", 1) for a in sys.argv[1:])
s = R.Session(); T = time.time(); seen = {}; problems = []; JOBS = dict(Ann="errand_helm", Bob="errand_bridge", Cat="errand_third")


def say(*a): print(f"[{time.time() - T:4.0f}s]", *a, flush=True)
def wrong(*a): problems.append(" ".join(map(str, a))); say("WRONG", *a)
def memory(p): return int(next(l for l in open(f"/proc/{p.proc.pid}/status") if l.startswith("VmRSS")).split()[1]) // 1024


def home(r): return r["options"]["campaign"]["state"] == "in_port" and len(r["options"]["campaign"]["log"]) == patrol


def follow():
    for p in s.players:
        out = p.said(); k = seen.get(p.name, 0); seen[p.name] = len(out)
        for m in out[k:]:
            for what in ("step", "notice", "progress", "failed"):
                if what in m: say(" ", p.name + ":", what, m[what][:260])


def work(p):
    p.order(do="speed", rate=float(o["speed"])); m = p.mark(); p.order(do="hands", job=JOBS[p.name]); return m


def compare(crew, when):
    """Everybody sees the same boat, crew and time."""
    a = [p.report() for p in crew]
    host = a[0]["snapshot"]
    for p, r in zip(crew[1:], a[1:]):
        x = r["snapshot"]
        # A quarter of a second of travel at the ship's present speed, twice over, between two reports
        room = 3.0 * max(1, host["clock"]["multiplier"]) * float(o["speed"])
        if abs(x["clock"]["time_s"] - host["clock"]["time_s"]) > room: wrong(when, p.name, "is at another time", x["clock"]["time_s"], host["clock"]["time_s"])
        if set(x) != set(host): wrong(when, p.name, "lacks", set(host) ^ set(x))
        if [y["name"] for y in r["roster"]] != [y["name"] for y in a[0]["roster"]]: wrong(when, p.name, "has another crew list")
        if {c["id"] for c in x["contacts"]} ^ {c["id"] for c in host["contacts"]} and host["clock"]["multiplier"] == 1: say(when, p.name, "contacts differ for the moment")
    say(when, "%.1f h, %dx" % (host["clock"]["time_s"] / 3600, host["clock"]["multiplier"]), "memory", {p.name: memory(p) for p in crew},
        "crew", [(y["name"], y["station"], y["connected"]) for y in a[0]["roster"]])


try:
    h = R.whole_game(s, "Ann")[0]; time.sleep(3); b = R.whole_game(s, "Bob")[0]; time.sleep(3); c = R.whole_game(s, "Cat")[0]
    crew = [h, b, c]; say("logs", s.dir)
    h.ui("campaign.begin", {"seed": int(o["seed"]), "difficulty": "normal", "theatre": "mediterranean", "date": "1941-10-20"})
    s.code = h.wait(lambda m: m.get("state") == "lobby")["code"]; time.sleep(1)
    wire = R.Relay(("127.0.0.1", h.report()["port"]), delay=.03, jitter=.02, loss=.01)
    b.call("join_session", f"{s.code}@127.0.0.1:{wire.port}"); b.state("lobby")
    c.call("join_session", s.code); c.state("lobby")
    h.until(lambda r: len(r["roster"]) == 3)
    for patrol in (1, 2):
        port = h.report()["options"]["campaign"]
        if patrol == 1:
            assert h.ui("campaign.order", "debug_request", {"kind": o["kind"], "area": ""}), "it cannot be asked there"
        asked = [r for r in h.report()["options"]["campaign"]["requests"] if not r.get("passed")]
        if asked:
            if asked[0].get("passengers"): h.ui("campaign.order", "embark", {"request": asked[0]["id"]})
            h.call("set_options", {"scenario_id": asked[0]["area"]}); say("asked:", asked[0]["kind"], asked[0]["area"])
        begun = [p.mark() for p in crew]
        for p in crew: p.order(do="speed", rate=1.0)
        R.sail(h, crew); say(f"--- patrol {patrol} begins"); time.sleep(2)
        marks = {p.name: work(p) for p in crew}
        start = time.time(); look = start + 20; cut = back = killed = again = False; ends = {}
        while len(ends) < 3 and time.time() - start < float(o["limit"]):
            time.sleep(1); follow(); t = time.time() - start
            for p in crew:
                if p is b and cut and not back or p is c and killed and not again: continue
                for m in p.said()[marks[p.name]:]:
                    if "finished" in m and p.name not in ends: ends[p.name] = m["problem"] or "done"; say(p.name, "finished:", ends[p.name])
            if ends: continue
            if patrol == 1 and t > 40 and not cut: say("--- Bob's line fails"); wire.cut = True; cut = True; gone = b.mark()
            if cut and t > 60 and not back:
                b.state("reconnecting", 5, gone); say("--- and works again"); wire.cut = False
                b.state("in_patrol", 90, gone); time.sleep(2); b.order(do="speed", rate=float(o["speed"])); marks["Bob"] = work(b); back = True
            if patrol == 1 and t > 90 and not killed:
                say("--- Cat's game is killed"); c.proc.kill(); c.proc.wait(); killed = True
                for end in (".out", ".in"): (s.dir / ("Cat" + end)).unlink()
                s.players.remove(c); seen["Cat"] = 0
            if killed and t > 110 and not again:
                c = R.whole_game(s, "Cat")[0]; crew[2] = c; m = c.mark(); c.call("join_session", s.code); c.state("in_patrol", 90, m); say("--- Cat is back at sea"); time.sleep(2)
                marks["Cat"] = work(c); again = True
            if time.time() > look and not (cut and not back) and not (killed and not again): look = time.time() + 30; compare(crew, f"patrol {patrol}:")
        for name, how in ends.items():
            if how != "done": wrong(name, "ended with", how)
        if len(ends) < 3:
            say("--- time is up, so they set course for home")
            for i in range(60):
                h.call("send_command", "end_patrol", {}); time.sleep(2)
                if home(h.report()): break
            else: wrong("they could not go home")
        r = h.until(home)["options"]["campaign_debrief"]
        say("DEBRIEF", json.dumps(r)[:900])
        for p in crew: p.order(do="speed", rate=1.0)
        h.call("return_to_lobby")
        for p in crew: p.until(lambda r: r["screen"] == "DebriefScreen"); p.ui("ui.pop")
        logs = [p.report()["options"]["campaign"]["log"] for p in crew]
        if any(x != logs[0] for x in logs) or len(logs[0]) != patrol: wrong("the logs differ", [len(x) for x in logs])
        say(f"--- patrol {patrol} is over for all three; memory", {p.name: memory(p) for p in crew})
except BaseException as e:
    wrong("stopped:", type(e).__name__, str(e)[:700])
follow(); errors = s.close()
say("errors", len(errors), errors[:12]); say("RESULT", "ok" if not problems and not errors else problems)
