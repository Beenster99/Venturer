"""Makes the crew's voices with ElevenLabs text to speech.

    python3 voices.py <folder for the raw takes> <most credits to use>

Each line is asked for once and kept, so only new lines cost credits. Lines with numbers in them are cut at the words,
so that every bearing, depth and range can be put together from pieces that were spoken in the same place in a sentence.
voice_bank.py then trims, levels and packs them. Needs a key for api.elevenlabs.io in the environment's proxy.
"""
import base64, concurrent.futures as cf, glob, hashlib, json, os, re, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, "../../data")
MODEL = "eleven_v4"
CAST = {  # who: (voice in ElevenLabs' own library, how he speaks)
    "lieutenant": ("onwK4e9ZLuTAKqWW03F9", "calm, clipped, low voice"),
    "hydrophone": ("vMIed7vJke9L7ACW0REf", "quiet, concentrating, low voice"),
    "helm": ("JBFqnCBsd6RMkjVDRZzb", "calm, steady, matter of fact"),
    "torpedo": ("MAy1fRIg5hTqbhiwOUyh", "brisk, matter of fact"),
    "engines": ("lpJ712UnnFDmLdkFINx5", "calm, dry, matter of fact"),
    "lookout": ("IKne3meq5aSn9XLyUdCD", "clear, alert"),
    "stoker": ("s4PhRwAGIyeEpXr8rZJf", "quiet"),
    "cook": ("U5UjeJMsOvyhYhXfZdvZ", "quiet"),
}
URGENT = "urgent, raised voice, not shouting"
SHOUT = "shouting an order"
TENSE = "tense, hushed, almost whispering"
CHAT = {"calm": "quiet, dry, chatting off duty", "after": "relieved, tired, quiet", "hunted": "whispering", "home": "warm, tired, content", "shock": "shaken, raised voice", "wide": "tense, low voice", "hit": "excited, raised voice"}
DIGIT = "oh one two three four five six seven eight nine".split()
SMALL = "zero one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen".split()
TENS = "x x twenty thirty forty fifty sixty seventy eighty ninety".split()
LETTERS = "ABCDEFGHJKLMNPQR"
LINES = []


def key(text):
    return " ".join(re.sub(r"\([^)]*\)", "", text.lower()).translate(str.maketrans("", "", ".,!?:;\"")).split())


def line(who, text, mood=None, says=None):
    """A line said whole. `says` is what to read aloud where it differs from the subtitle."""
    pieces(who, [(says or text, key(text))], mood)


def pieces(who, parts, mood=None):
    LINES.append({"who": who, "mood": mood, "parts": [list(p) for p in parts]})


def bearings(who, before, after=".", mood=None, count=10, take=0):
    """Lines ending in three figures. In ten of them every figure is said in the middle and last, and nought to three first."""
    for i in range(count):
        a, b, c = (i + take) % 4, i, (i * 3 + 5 + 4 * take) % 10
        tail = [(DIGIT[a], f"{a}@1"), (DIGIT[b], f"{b}@2"), (DIGIT[c] + ("" if after[0] == "," else after), f"{c}@3")]
        if after[0] == ",":
            tail.append((after[1:].strip(), key(after)))
        pieces(who, [(w, key(w)) for w in before] + tail, mood)


def names(kind, group):
    out = []
    for f in sorted(glob.glob(f"{DATA}/{kind}/*.json")):
        d = json.load(open(f))
        out += [x["name"] for x in d.get(group, [])] if group else [d["name"]]
    return list(dict.fromkeys(out))


def write_lines():
    n = "lieutenant"
    line(n, "Dive! Dive! Dive!", SHOUT); line(n, "Diving stations.", URGENT); line(n, "Surface!", SHOUT)
    for t in ("Silent running.", "Torpedo hit!", "She's hit but still afloat.", "Casing party on deck. Stand by with a line.", "Battery is low, sir.",
              "The air is getting foul.", "We are below our tested depth.", "The bottom is close.", "Shoal water ahead by the chart.", "We are easy to hear.",
              "She is heavy.", "She is light.", "High-pressure air is low.", "Gas is building up over the battery.", "Grouped down: she cannot give full speed.",
              "Periscope has been up a long time.", "The firing angle is out of date.", "She will not cross our sights now. Hold fire.",
              "I think she is on to us, sir.", "They know we are here.", "At the last point of our route.", "She's going down."):
        line(n, t)
    for t in ("That is meant for us.", "We are hit!", "Aground! Go astern to get her off."):
        line(n, t, URGENT)
    bearings(n, ["Bearing"]); bearings(n, ["Ship in sight,", "bearing"], count=1)
    bearings(n, ["Course", "about"], count=4); bearings(n, ["At the turning point.", "New course"], count=1)
    for i in range(1, 13):
        pieces(n, [("Range", "range"), (SMALL[i] if i < 20 else "twenty", f"#{i}"), ("thousand", "thousand"), (f"{SMALL[(i - 1) % 9 + 1]} hundred", f"#{(i - 1) % 9 + 1}00"), ("yards.", "yards")])
    for c in LETTERS:
        pieces(n, [("Contact", "contact"), (c + ".", key(c))])
    said = {"Type VIIC U-boat": "Type Seven C U-boat", "Submarine hunter, UJ 2200 type": "Submarine hunter, U J twenty-two hundred type", "Destroyer, Type 1936A": "Destroyer, Type nineteen thirty-six A",
            "M35 minesweeper": "M thirty-five minesweeper", "Destroyer Hermes (ZG 3)": "Destroyer Hermes"}
    for s in names("ships", None):
        line(n, s, says=said.get(s, s) + ".")
    pieces(n, [("Coaster,", "coaster"), ("by the look of her.", "by the look of her")])
    line(n, "is not what we took her for", says="She is not what we took her for."); line(n, "She is this", says="She is this:")

    n = "hydrophone"
    bearings(n, ["Propellers heard,", "bearing"], count=1)
    bearings(n, ["Hydrophone effect,", "bearing"]); bearings(n, ["Radar contact,", "bearing about"], count=1)
    bearings(n, ["Torpedo running,", "bearing"], "!", URGENT)
    for c in LETTERS:
        pieces(n, [("Contact", "contact"), (c, key(c)), ("again,", "again")])
    pieces(n, [("Contact", "contact"), ("B", "b"), ("lost.", "lost")])
    line(n, "her propellers are speeding up."); line(n, "her propellers are slowing down.")
    line(n, "Asdic, sir. They are pinging.", says="Azdick, sir. They are pinging."); line(n, "No explosion. That one missed."); line(n, "Torpedo hit!"); line(n, "She's going down.")
    line(n, "Something is scraping along the side. It sounds like a wire."); line(n, "Something heavy knocked against the hull and slid away.")
    for i in range(1, 21):
        pieces(n, [("About", "about"), (SMALL[i] if i < 20 else "twenty", f"#{i}"), ("miles." if i > 1 else "mile.", "miles")], URGENT)

    line(n, "Radar: aircraft,", URGENT)

    n = "helm"
    bearings(n, ["Course"], ", sir.")
    line(n, "Dived."); line(n, "Surfaced. Hatch open.")
    end = [("feet.", "feet")]
    for h in (1, 2, 3, 4):
        pieces(n, [("Depth", "depth"), (f"{SMALL[h]} hundred", f"#{h}00")] + end)
    for i in range(10, 20):
        h = i % 3 + 1; pieces(n, [("Depth", "depth"), (f"{SMALL[h]} hundred and", f"#{h}00&"), (SMALL[i], f"#{i}")] + end)
    for t in range(2, 10):
        pieces(n, [("Depth", "depth"), (TENS[t], f"#{t}0")] + end); pieces(n, [("Depth", "depth"), (TENS[t], f"#{t}0+"), (SMALL[t], f"#{t}")] + end)
    pieces(n, [("Depth", "depth"), ("four hundred and", "#400&"), ("one", "#1")] + end)

    n = "torpedo"
    for t in names("boats", "tubes"):
        spoken = t.replace("No. ", "Number "); spoken = re.sub(r"\d+", lambda m: SMALL[int(m[0])], spoken)
        pieces(n, [(spoken + ",", key(t)), ("tube loaded.", "tube loaded")])
    pieces(n, [("Number two", "no 2"), ("tube ready.", "tube ready")]); pieces(n, [("Number three", "no 3"), ("fired.", "fired")])

    n = "engines"
    for r in names("boats", "compartments"):
        line(n, f"{r}: water coming in.", URGENT); line(n, f"Fire in the {r.lower()}!", URGENT)
        pieces(n, [(r + ",", key(r)), ("leak stopped.", "leak stopped")]); pieces(n, [("Power back in the", "power back in the"), (r.lower() + ".", key(r) + " $")])
    pieces(n, [("Engine room", "engine room"), ("has lost power.", "has lost power")]); pieces(n, [("Fire out in the", "fire out in the"), ("engine room.", "engine room $")])
    for e in names("boats", "equipment"):
        pieces(n, [(e, key(e)), ("out of action.", "out of action")])
    pieces(n, [("Main motors", "main motors"), ("working again.", "working again")])
    for s in ("Port", "Starboard"):
        line(n, f"{s} engine running."); line(n, f"{s} engine stopped."); line(n, f"{s} engine choked.")
    line(n, "Her exhaust valve is shut."); line(n, "No air: the induction is shut, and so is the way up to the bridge.")
    line(n, "Engines stopped. Main motors in hand."); line(n, "Grouped up."); line(n, "Grouped down.")
    line(n, "Water in the engine room! An engine valve is open.", URGENT); line(n, "Battery gas has exploded under the messes!", URGENT)
    line(n, "The bridge hatch is open! Water is pouring down the tower.", URGENT)

    n = "lookout"
    bearings(n, ["Aircraft!", "Bearing"], "!", URGENT); bearings(n, ["Torpedo track,", "bearing"], "!", URGENT, count=1); bearings(n, ["Mine!", "Floating,", "bearing"], "!", URGENT, count=1)
    bearings(n, ["Ship in sight,", "bearing"]); bearings(n, ["Something small in the water,", "bearing"], count=1); bearings(n, ["Wreckage and oil,", "bearing"], count=1)
    for t in ("She has turned away, trailing smoke!", "Hit!", "We are hit!"):
        line(n, t, URGENT)
    for t in ("Planks, a hatch cover and oil. Whatever it was went down some days ago.", "Something small in the water. Too far to make out.", "A raft with nobody on it.",
              "Nobody. Only a water breaker and a torn blanket.", "Airmen, ours, and very cold.", "Enemy sailors. Put a guard on them."):
        line(n, t)
    for t in ("The fishing boat has seen us.", "They are hauling in their nets in a hurry.", "Someone aboard her is waving.", "They have gone back to their nets.",
              "They are standing and looking at us.", "There's a squall coming over.", "Fog coming down.", "The fog is thinning.", "It's coming on to rain.",
              "It's coming on to snow.", "It's clearing."):
        line(n, t)
    line(n, "Her sides are dropping! She has guns behind there!", URGENT)
    for i in range(1, 10):
        pieces(n, [("A raft with", "a raft with"), (SMALL[i], f"#{i}"), ("men on it.", "men on it"), ("One of them is waving.", "one of them is waving")][: 4 if i in (3, 8) else 3])
    pieces(n, [("Six", "#6"), ("men aboard.", "men aboard")])


def landings():
    """Agents put ashore by folboat, and what is seen on the beach."""
    n = "lookout"
    line("lieutenant", "Casing party on deck. Folboat up.", says="Casing party on deck. Fole boat up.")
    for t in ("Folboat away.", "Folboat back aboard."):
        line(n, t, says=t.replace("Folboat", "Fole boat"))
    line(n, "All ashore."); line(n, "Nobody was there."); line(n, "Nobody was there, and they would not stay.")
    for i in (1, 2, 3):
        pieces(n, [("She has", "she has"), (SMALL[i], f"#{i}"), ("with her.", "with her")])
    bearings(n, ["Shots ashore!", "Bearing"], "!", URGENT, count=1); bearings(n, ["A flare ashore,", "bearing"], count=1); bearings(n, ["A light ashore,", "bearing"], count=1)
    for c in "AKRUVND":
        pieces(n, [("It is flashing the letter", "it is flashing the letter"), (c + ".", key(c) + " $")])


def missions():
    """What the other requests from base give the crew to say."""
    n = "lookout"
    line("hydrophone", "Signal sent.")
    line("lieutenant", "Folboat struck down below again.", says="Fole boat struck down below again.")
    line("lieutenant", "She has touched the bottom.")
    bearings(n, ["A red flare low over the water,", "bearing"], count=1); bearings(n, ["An explosion ashore,", "bearing"], count=1)
    line(n, "They have their soundings."); line(n, "All three are back."); line(n, "They could not get near it.")


def signals():
    """The telegraphist reads out what comes in by wireless: from base, and from the other boats of the flotilla."""
    n = "hydrophone"
    flotilla = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../data/campaign/flotilla.json")))
    for name in ["base"] + sorted(b for c in flotilla["classes"].values() for b in c["names"]):
        line(n, f"Signal from {name}.")
    for said in (["Attacked her.", "One hit, we think.", "She is still under way."], ["Heard you from here.", "Well done."],
                 ["She has gone.", "Two hits, and we watched her sink.", "We were in the right place, thanks to you."],
                 ["One hit.", "She has slowed down, but her destroyers will not let us near her again."],
                 ["She went by out of range.", "We could do nothing."], ["Nothing seen here."]):
        pieces(n, [(t, key(t)) for t in said])
    bearings("lookout", ["Smoke over the anchorage,", "bearing"], ", and more of it than there was.", count=1)


def example(template, slot, i):
    """Something to say in a gap, so that the words around it are spoken as part of a sentence."""
    if slot == "b":
        i = i * 7 % 40
        return [(DIGIT[i % 4], f"{i % 4}@1"), (DIGIT[i % 10], f"{i % 10}@2"), (DIGIT[(i * 3 + 1) % 10], f"{(i * 3 + 1) % 10}@3")]
    if slot == "c":
        c = LETTERS[i % len(LETTERS)]
        return [(c, key(c))]
    if slot == "n" and "yards" in template:
        return [(SMALL[i % 9 + 2], f"#{i % 9 + 2}"), ("thousand", "thousand"), (f"{SMALL[i % 9 + 1]} hundred", f"#{i % 9 + 1}00")]
    if slot == "n":
        n = (i % 8 + 2) * 10 if "feet" in template else i % 9 + 2
        return [(TENS[n // 10] if n > 19 else SMALL[n], f"#{n}")]
    if "tube" in template or "fired" in template:
        return [(f"Number {SMALL[i % 6 + 1]}", f"no {i % 6 + 1}")]
    if " engine " in template:
        x = ["Port", "Starboard"][i % 2]
    elif "action" in template or "working" in template:
        x = names("boats", "equipment")[i % 15]
    elif template.startswith("Contact"):
        x = names("ships", None)[2]
    else:
        x = names("boats", "compartments")[i % 9]
    return [(x, key(x))]


def wordings():
    """Every other way of saying a report, from crew_wordings.json, cut at the gaps."""
    i = 0
    for who, templates in json.load(open(os.path.join(HERE, "../crew_wordings.json"))).items():
        for template, forms in templates.items() if who != "note" else []:
            for form in forms:
                parts = []
                for bit in re.split(r"(\{\w\})", form):
                    if re.fullmatch(r"\{\w\}", bit):
                        i += 1
                        parts += example(template, bit[1], i)
                    elif key(bit):
                        parts.append((bit.strip(), key(bit)))
                    elif bit and parts:  # Only a stop or a comma: it belongs to the word before.
                        parts[-1] = (parts[-1][0] + bit.strip(), parts[-1][1] + (" $" if bit.strip() in ".!" and "in the {x}" in form else ""))
                # A gap that ends in a comma or colon takes the mark with it, as it must be spoken.
                for n in range(1, len(parts)):
                    m = re.match(r"[,:.!]+ ?", parts[n][0])
                    if m:
                        parts[n - 1] = (parts[n - 1][0] + m[0].strip(), parts[n - 1][1]); parts[n] = (parts[n][0][m.end():], parts[n][1])
                pieces(who, parts, URGENT if "!" in form else None)


def second_takes():
    bearings("hydrophone", ["Propellers heard,", "bearing"], take=1); bearings("helm", ["Course"], ", sir.", take=1); bearings("lieutenant", ["Bearing"], take=1)
    bearings("lookout", ["Aircraft!", "Bearing"], "!", URGENT, take=1); bearings("lookout", ["Ship in sight,", "bearing"], take=1)
    for t in range(2, 10):
        u = 11 - t
        pieces("helm", [("Depth", "depth"), (TENS[t], f"#{t}0+"), (SMALL[u], f"#{u}"), ("feet.", "feet")])
    # "Oh oh five" runs the noughts together, so the middle one comes from here.
    for who, lead, after, moods in (("hydrophone", "Bearing", ".", (None, TENSE, URGENT)), ("helm", "Course", ", sir.", (None, TENSE)), ("lieutenant", "Bearing", ".", (None, TENSE)), ("lookout", "Bearing", ".", (None, URGENT))):
        for mood in moods:
            for a, c in ((1, 5), (3, 8), (2, 3)):
                pieces(who, [(lead, key(lead)), (DIGIT[a], f"{a}@1"), ("oh", "0@2"), (DIGIT[c] + after, f"{c}@3" + (" sir" if "sir" in after else ""))], mood)
    for i, r in enumerate(names("boats", "compartments")):
        tail = ["We're taking water!", "There's water coming in!"][i % 2]
        pieces("engines", [(r + "!", key(r)), (tail, key(tail))], URGENT)
        lead = ["There's a fire in the", "Fire! Fire in the"][i % 2]
        pieces("engines", [(lead, key(lead)), (r.lower() + "!", key(r) + " $")], URGENT)


def tense():
    """The reports of a boat that is being hunted, or keeping silent."""
    skip = {key(n) for n in names("ships", None)} | {"deck gun", "coaster"}
    for l in [l for l in LINES if l["mood"] is None and l["who"] in ("lieutenant", "hydrophone", "helm", "torpedo", "engines")]:
        k = l["parts"][0][1]
        if k in skip or (l["who"] == "lieutenant" and k == "contact") or any(w in k for w in ("route", "turning point", "ship in sight", "surface", "on the surface", "were up", "engine", "casing", "grouped")) and l["who"] != "engines":
            continue
        LINES.append({**l, "mood": TENSE})


def chatter():
    for talk in json.load(open(os.path.join(HERE, "../crew_chatter.json")))["talk"]:
        for who, text in talk["lines"]:
            pieces(who, [(text, key(text))], CHAT[talk["when"]])


def ask(who, mood, lines, out):
    """Asks for several lines in one breath: it costs less, and the tone holds from one to the next."""
    voice, manner = CAST[who]
    text, at = f"[{mood or manner}] ", {}
    for id, words in lines:
        at[id] = len(text)
        text += words + "\n\n"
    body = {"text": text.strip(), "model_id": MODEL, "seed": 11, "voice_settings": {"stability": 0.5, "similarity_boost": 0.8}}
    r = subprocess.run(["curl", "-sS", "-m", "180", "-w", "\n%header{character-cost}", "-H", "content-type: application/json", "-H", "xi-api-key: x", "-d", json.dumps(body),
        f"https://api.elevenlabs.io/v1/text-to-speech/{voice}/with-timestamps?output_format=mp3_44100_192"], capture_output=True, text=True)
    body, _, cost = r.stdout.rpartition("\n")
    d = json.loads(body) if body.startswith("{") else {}
    if "audio_base64" not in d:
        return f"ERR {body[:300]} {r.stderr[:200]}"
    name = f"{who}_{hashlib.sha1(text.encode()).hexdigest()[:10]}"
    open(f"{out}/{name}.mp3", "wb").write(base64.b64decode(d["audio_base64"]))
    json.dump({"lines": at, "alignment": d["alignment"]}, open(f"{out}/{name}.json", "w"))
    return int(cost or 0)


def jobs():
    for l in LINES:
        text = " ".join(p[0] for p in l["parts"])
        yield hashlib.sha1(f"{l['who']}|{text}|{l['mood']}".encode()).hexdigest()[:10], l, text


if __name__ == "__main__":
    write_lines(); wordings(); tense(); second_takes(); chatter(); landings(); missions(); signals()
    out, most = sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 0
    have = set()
    for f in glob.glob(f"{out}/*_*.json"):
        have |= set(json.load(open(f))["lines"])
    todo = {id: (l, text) for id, l, text in jobs()}
    groups = []
    for id, (l, text) in sorted(todo.items(), key=lambda j: (j[1][0]["who"], j[1][0]["mood"] or "")):
        if id in have:
            continue
        way = (l["who"], l["mood"])
        if not groups or groups[-1][0] != way or sum(len(t) for _, t in groups[-1][1]) > 420:
            groups.append((way, []))
        groups[-1][1].append((id, text))
    size = sum(len(t) + 2 for g in groups for _, t in g[1]) + 30 * len(groups)
    print(len(todo), "lines,", len(groups), "requests to make, about", round(size * 0.45), "credits")
    if most and size * 0.45 < most:
        with cf.ThreadPoolExecutor(4) as pool:
            res = list(pool.map(lambda g: ask(*g[0], g[1], out), groups))
        print("credits", sum(r for r in res if isinstance(r, int)), [r for r in res if isinstance(r, str)][:5])
    json.dump({id: {"who": l["who"], "mood": l["mood"], "parts": l["parts"]} for id, (l, _) in todo.items()}, open(f"{out}/lines.json", "w"), indent=0)
