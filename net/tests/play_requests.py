"""One request from the staff, from the order in port to the debrief, by one or two pretend players at their real controls.
Not part of the usual checks: a patrol takes two to ten minutes here.

    python3 net/tests/play_requests.py <kind> [seed=1] [copies=1] [theatre=mediterranean] [date=1941-10-20] [area=] [level=] [speed=4] [limit=900]
"""
import json, os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import run_online as R

LEVEL = dict(look=1, landing=1, rescue=1, uboat=1, fetch=2, ship=2, shell=2, beacon=3, survey=3, raid=4, report=4, harbour=5)
kind = sys.argv[1]
o = dict(seed="1", copies="1", theatre="mediterranean", date="1941-10-20", area="", level="", speed="4", limit="900")
o.update(a.split("=", 1) for a in sys.argv[2:])
level = int(o["level"] or LEVEL[kind])
s = R.Session(); T = time.time()
seen = {}


def say(*a): print(f"[{time.time() - T:4.0f}s]", *a, flush=True)


def follow():
    for p in s.players:
        out = p.said(); k = seen.get(p.name, 0); seen[p.name] = len(out)
        for m in out[k:]:
            if "step" in m: say(" ", p.name + ":", m["step"][:400])
            if m.get("ok") is False and m.get("reason") and m["result"] != "end_patrol": say(" ", p.name, "REFUSED", m["result"], m["reason"])


try:
    crew = R.whole_game(s, *["Ann", "Bob"][:int(o["copies"])])
    if int(o["copies"]) == 1: crew = [crew[0]] if isinstance(crew, list) else [crew]
    h = crew[0]; say("logs", s.dir)
    h.ui("campaign.begin", {"seed": int(o["seed"]), "difficulty": "normal", "theatre": o["theatre"], "date": o["date"]})
    s.code = h.wait(lambda m: m.get("state") == "lobby")["code"]
    if len(crew) > 1:
        time.sleep(1); crew[1].call("join_session", s.code); crew[1].state("lobby")
    port = lambda: h.report()["options"]["campaign"]
    assert h.ui("campaign.order", "debug_level", {"level": (level - 0.5) / 5.0})
    assert h.ui("campaign.order", "debug_request", {"kind": kind, "area": o["area"]}), "it cannot be asked there"
    asked = [r for r in port()["requests"] if r["kind"] == kind and not r.get("passed")][0]
    say(f"level {port()['standing']['level']}; asked for {asked['area']}: {asked['text']}")
    if asked.get("passengers"):
        assert h.ui("campaign.order", "embark", {"request": asked["id"]}), "they could not be taken aboard"
    h.call("set_options", {"scenario_id": asked["area"]})
    R.sail(h, crew)
    marks = {p: p.mark() for p in crew}
    if len(crew) > 1:
        for p in crew: p.order(do="speed", rate=float(o["speed"]))
    for p, job in zip(crew, ["errand"] if len(crew) == 1 else ["errand_helm", "errand_bridge"]): p.order(do="hands", job=job)
    ends = {}
    end = time.time() + float(o["limit"])
    while len(ends) < len(crew) and time.time() < end:
        time.sleep(2); follow()
        for p in crew:
            for m in p.said()[marks[p]:]:
                if "finished" in m and p.name not in ends: ends[p.name] = m["problem"] or "done"; say(p.name, "finished:", ends[p.name])
    assert len(ends) == len(crew), "ran out of time"
    r = h.until(lambda r: r["options"].get("campaign_debrief"))["options"]["campaign_debrief"]
    say("DEBRIEF", kind, json.dumps(r)[:1500])
    h.call("return_to_lobby")
    for p in crew: p.until(lambda r: r["screen"] == "DebriefScreen")
    say("everybody sees the debrief")
except BaseException as e:
    say("PROBLEM", kind, type(e).__name__, str(e)[:500])
follow(); say("errors", s.close()[:10])
