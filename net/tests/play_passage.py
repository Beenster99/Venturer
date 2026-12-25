"""The voyage on the chart between port and patrol area, watched by three complete copies of the game, while friends join, drop out
and come back and the host saves and stops, going out and coming home. Films need a screen, though nothing is drawn on it. About 6 minutes.

    xvfb-run -a python3 net/tests/play_passage.py [out|stop|home|homestop] [theatre=norway]
"""
import json, os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import run_online as R

R.SCREEN = ["--display-driver", "x11", "--rendering-driver", "dummy", "--audio-driver", "Dummy", "--resolution", "640x360"]
parts = [a for a in sys.argv[1:] if "=" not in a] or ["out", "stop", "home", "homestop"]
o = dict(theatre="norway", date="1942-07-01"); o.update(a.split("=", 1) for a in sys.argv[1:] if "=" in a)
T = time.time(); problems = []
FILMS = ("PassageScreen", "PortScreen")


def say(*a): print(f"[{time.time() - T:4.0f}s]", *a, flush=True)
def wrong(*a): problems.append(" ".join(map(str, a))[:900]); say("WRONG", *a)


def look(crew, *words):
    """One line on where everybody is."""
    out = [p.report() for p in crew]
    for p, r in zip(crew, out):
        clock = r["snapshot"].get("clock") or {}
        say("  ", *words, p.name, r["state"], r["game"], r["screens"], f"{clock.get('time_s', -1):.0f}s x{clock.get('multiplier', 0)}",
            r["options"].get("campaign", {}).get("date"), "NOT DRAWN" if r["unseen"] else "")
    return out


def kill(s, p):
    p.proc.kill(); p.proc.wait(); s.players.remove(p)
    log = s.dir / (p.name + ".log"); log.rename(s.dir / f"{p.name}.log.{int(time.time())}")
    for end in (".out", ".in"): (s.dir / (p.name + end)).unlink()


def crew_of(s, *names):
    h = R.whole_game(s, "Ann")[0]
    h.ui("campaign.begin", {"seed": 9, "difficulty": "normal", "theatre": o["theatre"], "date": o["date"]})
    s.code = h.wait(lambda m: m.get("state") == "lobby")["code"]
    return [h] + join(s, h, *names)


def join(s, h, *names):
    """Bob comes through a line that can be cut."""
    out = R.whole_game(s, *names)
    for p in out:
        if p.name == "Bob":
            s.wire = R.Relay(("127.0.0.1", h.report()["port"]), delay=.03, jitter=.02)
        p.call("join_session", s.code + (f"@127.0.0.1:{s.wire.port}" if p.name == "Bob" else ""))
    for p in out: p.wait(lambda m: m.get("state") in ("lobby", "in_patrol"), 90)
    return out


def film(p, limit=30): return p.until(lambda r: r["screen"] in FILMS, limit)


def aboard(crew, where=""):
    """Everybody stands in the boat, sees it, and has the same clock and date."""
    for p in crew:
        try: p.until(lambda r: r["game"] == "PATROL" and r["state"] == "in_patrol" and not r["screens"] and not r["unseen"], 45)
        except AssertionError: wrong(where, p.name, "is not aboard")
    seen = look(crew, where)
    times = [r["snapshot"]["clock"]["time_s"] for r in seen]
    if max(times) - min(times) > 4: wrong(where, "the clocks differ", times)
    if len({r["options"]["campaign"]["date"] for r in seen}) > 1 or sum(x["connected"] for x in seen[0]["roster"]) != len(crew): wrong(where, "another date or crew")


def ashore(crew, patrols, where, all_read=True):
    """The report, then the lobby with the debrief, and the same log for all."""
    for p in crew if all_read else crew[:1]:
        try: p.until(lambda r: r["screen"] == "ReportScreen", 90)
        except AssertionError: wrong(where, p.name, "never saw the report")
    look(crew, where); crew[0].call("return_to_lobby"); in_port(crew, patrols, where)
    for p in crew:
        if p.report()["screen"] != "DebriefScreen": wrong(where, p.name, "has no debrief")


def in_port(crew, patrols, where):
    for p in crew:
        try: p.until(lambda r: r["state"] == "lobby" and "LobbyScreen" in r["screens"] and r["screen"] not in FILMS and not r["unseen"], 45)
        except AssertionError: wrong(where, p.name, "is not in port")
    seen = [r["options"]["campaign"] for r in look(crew, where)]
    if any(c["state"] != "in_port" or len(c["log"]) != patrols or c["date"] != seen[0]["date"] or c["log"] != seen[0]["log"] for c in seen):
        wrong(where, "the logs or dates differ", [(c["state"], len(c["log"]), c["date"]) for c in seen])


def go_out(h, crew):
    """To sea, past the harbour if that is filmed, to the chart."""
    R.sail(h, crew)
    for p in crew:
        if film(p)["screen"] == "PortScreen": p.ui("top._end")
    for p in crew: p.until(lambda r: r["screen"] == "PassageScreen")


def homeward(h, crew):
    """Not while somebody is hunting us."""
    for i in range(20):
        m = h.mark(); h.call("send_command", "end_patrol", {})
        said = h.wait(lambda x: x.get("result") == "end_patrol", 20, m)
        if said["ok"]: break
        say("not yet:", said["reason"]); time.sleep(3)
    for p in crew: p.until(lambda r: r["screen"] == "PassageScreen", 30)


def reopen(s, crew, at_sea):
    """The host's game stops where it is, is started again, and goes on from its save. The others are waiting."""
    h = crew[0]; marks = [p.mark() for p in crew[1:]]; kill(s, h)
    h = R.whole_game(s, "Ann")[0]
    h.order(do="saves"); about = h.wait(lambda m: "saves" in m)["saves"][0]
    if about["at_sea"] != at_sea: wrong("the save says at sea:", about["at_sea"])
    assert h.ui("campaign.open", about); h.state("lobby")
    for p, m in zip(crew[1:], marks): p.state("lobby", 120, m)
    return [h] + crew[1:]


def part_out(s):
    """Going out: Bob's line fails for a while, Cat's game is killed and comes back, and Ann asks for speed meanwhile."""
    h, b, c = crew = crew_of(s, "Bob", "Cat")
    go_out(h, crew); look(crew, "sailed")
    h.call("request_time_rate", 30); time.sleep(1.5)
    if h.report()["snapshot"]["clock"]["multiplier"] != 1: wrong("the clock runs on while friends watch")
    m = b.mark(); s.wire.cut = True; kill(s, c); say("Bob's line and Cat's game are gone")
    b.state("reconnecting", 30, m); look([h, b], "alone"); time.sleep(4); s.wire.cut = False
    c, = join(s, h, "Cat"); b.state("in_patrol", 60, m); crew = [h, b, c]; time.sleep(1); seen = look(crew, "back")
    if any(r["snapshot"]["clock"]["multiplier"] != 1 for r in seen): wrong("the clock runs on past those who came back")
    if seen[2]["screen"] in FILMS: wrong("Cat is shown the voyage again")
    aboard(crew, "out")



def part_long(s):
    """Going out: Bob's line is gone from the middle of the film until after its end."""
    h, b = crew = crew_of(s, "Bob"); go_out(h, crew); time.sleep(6); m = b.mark(); s.wire.cut = True
    b.state("reconnecting", 30, m); time.sleep(12); look(crew, "cut off"); s.wire.cut = False
    b.state("in_patrol", 60, m); aboard(crew, "long")


def part_short(s):
    """A short failure, which the game only just notices, near the end of the film."""
    h, b = crew = crew_of(s, "Bob"); go_out(h, crew); time.sleep(8); m = b.mark(); s.wire.cut = True
    b.state("reconnecting", 30, m); s.wire.cut = False; b.state("in_patrol", 60, m); look(crew, "short"); aboard(crew, "short")


def part_join(s):
    """A new friend joins while the others watch, going out and coming home."""
    h, b = crew = crew_of(s, "Bob"); go_out(h, crew); c, = join(s, h, "Cat"); crew.append(c); time.sleep(1)
    if look(crew, "joined")[2]["screen"] in FILMS: wrong("Cat is shown a voyage that is over")
    aboard(crew, "join")
    b.call("leave_session"); time.sleep(1); kill(s, b); h.until(lambda r: sum(x["connected"] for x in r["roster"]) == 2); crew = [h, c]
    homeward(h, crew); look(crew, "homeward")
    b, = join(s, h, "Bob"); crew = [h, b, c]; look(crew, "joined on the way home"); time.sleep(3); look(crew, "then"); ashore(crew, 1, "join home")


def part_stop(s):
    """Going out: the host saves and its game stops while everybody watches. Nobody sees the voyage twice."""
    h, b, c = crew = crew_of(s, "Bob", "Cat"); go_out(h, crew); time.sleep(3)
    was = h.report()["snapshot"]["clock"]["time_s"]
    if not h.ui("keeper.save"): wrong("not saved")
    crew = reopen(s, crew, True); R.sail(crew[0], crew); time.sleep(1.5); seen = look(crew, "carried on")
    if any(r["screen"] in FILMS for r in seen): wrong("the voyage is shown again")
    if abs(seen[0]["snapshot"]["clock"]["time_s"] - was) > 15: wrong("the clock was at", was)
    aboard(crew, "stop")


def part_home(s):
    """Coming home: Bob's line fails and Cat's game is killed while everybody watches."""
    h, b, c = crew = crew_of(s, "Bob", "Cat"); go_out(h, crew)
    for p in crew: p.ui("top._end")
    aboard(crew, "skipped"); homeward(h, crew)
    look(crew, "homeward"); m = b.mark(); s.wire.cut = True; kill(s, c); b.state("reconnecting", 30, m); time.sleep(1); s.wire.cut = False
    c, = join(s, h, "Cat"); b.state("in_patrol", 60, m); crew = [h, b, c]; look(crew, "back"); time.sleep(6); look(crew, "a little later")
    ashore(crew, 1, "home")


def part_early(s):
    """Coming home: the host skips it and goes ashore while friends are still watching, and they sail again at once."""
    h, b, c = crew = crew_of(s, "Bob", "Cat"); go_out(h, crew)
    for p in crew: p.ui("top._end")
    aboard(crew, "skipped"); homeward(h, crew)
    h.ui("top._end"); ashore(crew, 1, "early", False)
    for p in crew: p.ui("ui.pop")
    R.sail(h, crew); time.sleep(2); look(crew, "out again"); aboard(crew, "again")


def part_homestop(s):
    """Coming home: the host's game stops during the voyage. The patrol is in the log, and everybody is in port."""
    h, b, c = crew = crew_of(s, "Bob", "Cat"); go_out(h, crew)
    for p in crew: p.ui("top._end")
    aboard(crew, "skipped"); homeward(h, crew)
    time.sleep(2); h.ui("keeper.save"); crew = reopen(s, crew, False); in_port(crew, 1, "home, stopped")


for name in parts:
    s = R.Session(); say("---", name, "-", globals()["part_" + name].__doc__.split("\n")[0], s.dir)
    try: globals()["part_" + name](s)
    except BaseException as e:
        wrong(name, "stopped:", type(e).__name__, str(e)[:700])
    errors = s.close()
    for old in s.dir.glob("*.log.*"): errors += [f"{old.name}: {l}" for l in old.read_text().splitlines() if "SCRIPT ERROR" in l]
    if errors: say("errors", len(errors), sorted(set(errors))[:8])
    problems += [e for e in errors if "SCRIPT ERROR" in e][:3]
say("RESULT", "ok" if not problems else problems)
