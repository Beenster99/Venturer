"""One whole campaign patrol with two complete games and both players at work through their real controls: Ann, who hosts,
on the planes and engines, Bob at the periscope and torpedoes. Takes about eight minutes; not part of the usual checks.

    python3 net/tests/two_hands.py <area, or - for the first> <seed> <theatre> <date> [speed]
    python3 net/tests/two_hands.py - 11 norway 1942-03-01
"""
import json, os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import run_online as R
area, seed, theatre, date = sys.argv[1], int(sys.argv[2]), sys.argv[3], sys.argv[4]
s = R.Session(); T = time.time()
def say(*a): print(f"[{time.time()-T:5.0f}s]", *a, flush=True)
seen = {}
def follow():
    for p in s.players:
        out = p.said(); k = seen.get(p.name, 0); seen[p.name] = len(out)
        for m in out[k:]:
            if "step" in m: say(" ", p.name + ":", m["step"])
            if m.get("ok") is False and m.get("reason"): say(" ", p.name, "REFUSED", m["result"], m["reason"])
try:
    h, b = R.whole_game(s, "Ann", "Bob"); say("logs", s.dir)
    h.ui("campaign.begin", {"seed": seed, "difficulty": "normal", "theatre": theatre, "date": date})
    s.code = h.wait(lambda m: m.get("state") == "lobby")["code"]
    time.sleep(1); b.call("join_session", s.code); b.state("lobby")
    c = h.report()["options"]["campaign"]; say("areas", [a["id"] for a in c["areas"] if a["open"]], c["boat"]["class_id"])
    if area != "-": h.call("set_options", {"scenario_id": area})
    R.sail(h, (h, b)); x = h.report()["snapshot"]
    say("at sea; depth", x["boat"]["depth_m"], "clock", x["clock"])
    for p in (h, b): p.order(do="speed", rate=float(sys.argv[5]) if len(sys.argv) > 5 else 4)
    h.call("set_station", "helm"); b.call("set_station", "attack"); time.sleep(1)
    ends = {}
    marks = {p: p.mark() for p in (h, b)}
    h.order(do="hands", job="helm"); b.order(do="hands", job="attack")
    limit = time.time() + 480; worst = 0
    while len(ends) < 2 and time.time() < limit:
        time.sleep(2); follow()
        for p in (h, b):
            for m in p.said()[marks[p]:]:
                if "finished" in m and p.name not in ends: ends[p.name] = m["problem"] or "done"; say(p.name, "finished:", ends[p.name])
        x, y = h.report(), b.report()
        assert x["state"] == y["state"] == "in_patrol", (x["state"], y["state"])
        if x["snapshot"].get("boat") and y["snapshot"].get("boat"): worst = max(worst, abs(x["snapshot"]["boat"]["depth_m"] - y["snapshot"]["boat"]["depth_m"]))
    say("largest difference in depth between the two games", round(worst, 2), "m; stations", {q["name"]: q["station"] for q in x["roster"]}, "sailors at", x["stand_in"])
    end = time.time() + 300; last = ""
    while h.report()["options"]["campaign"]["state"] == "at_sea" and time.time() < end:
        m = h.mark(); h.call("send_command", "end_patrol", {}); time.sleep(3); follow()
        r = [z.get("reason") for z in h.said()[m:] if z.get("result") == "end_patrol"]
        if r and r[-1] != last: last = r[-1]; say("end_patrol:", last)
    for p in (h, b):
        r = p.until(lambda r: r["options"].get("campaign_debrief")); say(p.name, "debrief", json.dumps(r["options"]["campaign_debrief"])[:900])
    h.call("return_to_lobby")
    for p in (h, b): p.until(lambda r: r["screen"] == "DebriefScreen")
    say("both see the debrief")
except BaseException as e: say("PROBLEM", type(e).__name__, str(e)[:700])
follow(); say("errors", s.close()[:10])
