"""An evening for three, each with a complete copy of the game and pretend hands at the real controls.
One patrol is played on an older version if given, and the second is saved at sea there. This version carries it on with
two friends. One friend's line fails while a torpedo is drawn back, the other's game is killed while listening, the host's game stops
and goes on from its save, and a friend's game is killed at the gun. Then that patrol and another are played. About 15 minutes.

    python3 net/tests/play_evening.py [old=/path/to/an/older/checkout] [seed=3] [limit=240]
"""
import json, os, pathlib, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import run_online as R

o = dict(old="", seed="3", limit="240", kind="look"); o.update(a.split("=", 1) for a in sys.argv[1:])
s = R.Session(); T = time.time(); seen = {}; problems = []; NOW = R.ROOT


def say(*a): print(f"[{time.time() - T:4.0f}s]", *a, flush=True)
def wrong(*a): problems.append(" ".join(map(str, a))[:900]); say("WRONG", *a)
def tube(p, n): return next(t for t in p.report()["snapshot"]["weapons"]["tubes"] if t["id"] == n)


def follow(seconds=0.0):
    end = time.time() + seconds
    while True:
        for p in s.players:
            out = p.said(); k = seen.get(p.name, 0); seen[p.name] = len(out)
            for m in out[k:]:
                for what in ("step", "notice", "progress", "failed", "finished"):
                    if what in m: say(" ", p.name + ":", what, str(m[what])[:220], str(m.get("problem", ""))[:200])
        if time.time() >= end: return
        time.sleep(0.5)


def kill(p):
    p.proc.kill(); p.proc.wait(); s.players.remove(p); seen[p.name] = 0
    log = s.dir / (p.name + ".log"); log.rename(s.dir / f"{p.name}.log.{int(time.time())}")
    for end in (".out", ".in"): (s.dir / (p.name + end)).unlink()


def reopen():
    h = R.whole_game(s, "Ann")[0]
    h.order(do="saves"); about = h.wait(lambda m: "saves" in m)["saves"]; say("saves", json.dumps(about)[:600])
    assert about[0]["at_sea"] and h.ui("campaign.open", about[0]), "the save would not open"
    return h, h.wait(lambda m: m.get("state") == "lobby")["code"]


def home(h, crew, patrols):
    for i in range(300):  # not while they are hunting us
        h.call("send_command", "end_patrol", {}); time.sleep(2); follow()
        c = h.report()["options"]["campaign"]
        if any("the boat was lost" in m.get("problem", "") for m in h.said()):
            say("--- the boat was lost"); time.sleep(8); say(json.dumps(h.report()["snapshot"].get("outcome", {}))[:700]); say("screens", [p.report()["screen"] for p in crew], c["state"]); return False
        if c["state"] == "in_port" and len(c["log"]) == patrols: break
    else: wrong("they could not go home")
    say("DEBRIEF", json.dumps(h.report()["options"]["campaign_debrief"])[:700])
    for p in crew: p.order(do="speed", rate=1.0)
    h.call("return_to_lobby")
    for p in crew: p.until(lambda r: r["screen"] == "DebriefScreen"); p.ui("ui.pop")
    logs = [p.report()["options"]["campaign"]["log"] for p in crew]
    if any(x != logs[0] for x in logs): wrong("the logs differ", [len(x) for x in logs])


def play(crew, limit):
    """Everybody at his post until the patrol ends or time is up."""
    marks = {}
    for p, job in zip(crew, ("errand_helm", "errand_bridge", "errand_third")):
        p.order(do="speed", rate=3.0); marks[p.name] = p.mark(); p.order(do="hands", job=job)
    end = time.time() + limit
    while time.time() < end:
        follow(1.0)
        ends = {p.name: m["problem"] for p in crew for m in p.said()[marks[p.name]:] if "finished" in m}
        if ends:
            if any(ends.values()): wrong("ended with", ends)
            return


try:
    if o["old"]:
        R.ROOT = pathlib.Path(o["old"])
    h = R.whole_game(s, "Ann")[0]; say("logs", s.dir)
    h.ui("campaign.begin", {"seed": int(o["seed"]), "difficulty": "normal", "theatre": "mediterranean", "date": "1942-10-20"})
    s.code = h.wait(lambda m: m.get("state") == "lobby")["code"]
    R.sail(h, [h]); time.sleep(5); home(h, [h], 1); say("--- one patrol is in the log, made by", R.ROOT)
    R.sail(h, [h]); h.order(do="speed", rate=3.0); follow(25); was = h.report()["snapshot"]
    assert h.ui("keeper.save"); kill(h); R.ROOT = NOW

    h, s.code = reopen(); say("--- opened by this version")
    log = h.report()["options"]["campaign"]["log"]; assert len(log) == 1, log
    b, c = R.whole_game(s, "Bob", "Cat")
    wire = R.Relay(("127.0.0.1", h.report()["port"]), delay=.03, jitter=.02, loss=.01)
    b.call("join_session", f"{s.code}@127.0.0.1:{wire.port}"); b.state("lobby"); c.call("join_session", s.code); c.state("lobby")
    h.until(lambda r: len(r["roster"]) == 3)
    R.sail(h, [h, b, c]); now = h.report()["snapshot"]
    if now["clock"]["time_s"] < was["clock"]["time_s"] - 1 or [t["state"] for t in now["weapons"]["tubes"]] != [t["state"] for t in was["weapons"]["tubes"]]:
        wrong("the old patrol came back changed", now["clock"]["time_s"], was["clock"]["time_s"])
    follow(2)

    b.order(do="hands", job="quiet_tube"); c.order(do="hands", job="quiet_listen")
    out = lambda r: next((t for t in r["snapshot"]["weapons"]["tubes"] if t["state"] == "service" and t["progress"] > 0.05), None)
    n = out(h.until(lambda r: out(r), 120))["id"]; follow()
    say(f"--- Bob's line fails with No. {n} drawn back"); wire.cut = True; m = b.mark(); time.sleep(4); one = tube(h, n)
    b.state("reconnecting", 20, m); time.sleep(3); two = tube(h, n)
    if two["hands"] != 0 or abs(two["progress"] - one["progress"]) > 0.001: wrong("the torpedo moves without Bob", one, two)
    say("--- Bob's line works again"); wire.cut = False; b.state("in_patrol", 90, m); follow(2)
    try: h.until(lambda r: (lambda t: t["checked"])(next(t for t in r["snapshot"]["weapons"]["tubes"] if t["id"] == n)), 130)
    except AssertionError as e: wrong("Bob never finished No.", n, tube(h, n))
    follow()

    say("--- Cat's game is killed at the phones"); kill(c); time.sleep(6)
    c = R.whole_game(s, "Cat")[0]; m = c.mark(); c.call("join_session", s.code); c.state("in_patrol", 90, m); time.sleep(2)
    c.order(do="hands", job="quiet_listen"); say("--- Cat is back"); follow(20)
    if not any("phones on: true" in x.get("step", "") for x in c.said()): wrong("Cat did not get the phones back")

    n = (out(h.until(lambda r: out(r), 90)) or {}).get("id"); was = h.report()["snapshot"]
    say(f"--- the host's game stops with No. {n} drawn back"); assert h.ui("keeper.save"); mb, mc = b.mark(), c.mark(); kill(h)
    b.state("reconnecting", 40, mb); c.state("reconnecting", 40, mc); follow()
    for p in (b, c): p.order(do="hands_off")
    mb, mc = b.mark(), c.mark(); h, code = reopen()
    if code != s.code: wrong("the crew was given another code")
    wire = None  # the host's port may be another now, so Bob comes in by the code
    c.state("lobby", 120, mc)
    try: b.state("lobby", 60, mb)
    except AssertionError as e:
        say("Bob cannot come back through his test line, so he joins again:", str(e)[:200])
        m = b.mark(); b.call("leave_session"); time.sleep(1); b.call("join_session", s.code); b.state("lobby", 60, m)
    crew = [h, b, c]; h.until(lambda r: len(r["roster"]) == 3); R.sail(h, crew); say("--- all three are at sea again"); follow(1)
    now = tube(h, n); before = next(t for t in was["weapons"]["tubes"] if t["id"] == n)
    if now["progress"] < before["progress"] - 0.01 or now["state"] != "service" and not now["checked"]: wrong("the torpedo was not left as it was", before, now)
    b.order(do="hands", job="quiet_tube"); c.order(do="hands", job="quiet_listen")
    try: h.until(lambda r: next(t for t in r["snapshot"]["weapons"]["tubes"] if t["id"] == n)["checked"], 130)
    except AssertionError as e: wrong("the torpedo drawn back before the save was never finished", tube(h, n))
    follow()

    say("--- up, and Cat to the gun")
    kill(c); c = R.whole_game(s, "Cat")[0]; m = c.mark(); c.call("join_session", s.code); c.state("in_patrol", 90, m)
    h.call("send_command", "surface", {}); h.until(lambda r: r["snapshot"]["boat"]["surfaced"], 240); follow(10)
    c.order(do="hands", job="quiet_gun")
    held = lambda r: json.dumps(r["snapshot"]["weapons"]["guns"]["deck"])
    c.wait(lambda x: "at the gun, held by" in x.get("step", ""), 60); follow(); say("gun:", held(h.report()))
    say("--- Cat's game is killed at the gun"); kill(c); time.sleep(12); say("gun after:", held(h.report()))
    h.order(do="hands", job="quiet_gun")
    try: h.wait(lambda x: "at the gun, held by" in x.get("step", ""), 40)
    except AssertionError as e: wrong("Ann cannot take the gun Cat left", str(e)[-500:])
    follow()
    c = R.whole_game(s, "Cat")[0]; m = c.mark(); c.call("join_session", s.code); c.state("in_patrol", 90, m); time.sleep(2)
    crew = [h, b, c]; say("roster", [(x["name"], x["station"], x["connected"]) for x in h.report()["roster"]])
    say("--- the rest of that patrol")
    for p in crew: p.order(do="hands_off")
    home(h, crew, 2); say("--- home")

    h.ui("campaign.order", "debug_request", {"kind": o["kind"], "area": ""})
    asked = [r for r in h.report()["options"]["campaign"]["requests"] if not r.get("passed")]
    if asked: h.call("set_options", {"scenario_id": asked[0]["area"]}); say("asked:", asked[0]["kind"], asked[0]["area"])
    R.sail(h, crew); time.sleep(2); play(crew, float(o["limit"])); 
    if home(h, crew, 3) is False: raise SystemExit
    times = [p.report()["options"]["campaign"]["day"] for p in crew]; say("days", times)
except SystemExit: pass
except BaseException as e:
    follow(); wrong("stopped:", type(e).__name__, str(e)[:900])
follow(); errors = s.close()
for old in s.dir.glob("*.log.*"): errors += [f"{old.name}: {l}" for l in old.read_text().splitlines() if "SCRIPT ERROR" in l]
say("errors", len(errors), errors[:12]); say("RESULT", "ok" if not problems and not errors else problems)
