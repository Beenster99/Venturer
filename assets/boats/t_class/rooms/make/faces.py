"""Dials, plates, notices and papers for every T-class compartment outside the control room. Writes ../dials_rooms.png once and hands out the positions."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, "../../../../parts/make"))
import dials as D
from PIL import Image, ImageDraw


def bow_cap(px, n):
    """The round tell-tale beside each tube: a pointer between SHUT and OPEN."""
    s = px*2; c = s/2; im = Image.new("RGB", (s, s), (168, 132, 66)); d = ImageDraw.Draw(im); ink = (22, 16, 8)
    d.ellipse((s*.04, s*.04, s*.96, s*.96), outline=ink, width=8); d.arc((s*.16, s*.16, s*.84, s*.84), 200, 340, fill=ink, width=6)
    for t, x, y, z in (("OPEN", .27, .40, .085), ("SHUT", .73, .40, .085), ("BOW CAP", .5, .72, .09), (f"No. {n} TUBE", .5, .83, .08)): d.text((s*x, s*y), t, font=D.font("Cabin", s*z, 700), fill=ink, anchor="mm")
    return D._age(im, 60+n).resize((px, px), Image.LANCZOS)


def newspaper(w=420, h=560):
    s = 2; W, H = w*s, h*s; im = Image.new("RGB", (W, H), (205, 195, 166)); d = ImageDraw.Draw(im); ink = (40, 36, 32); r = D.np.random.default_rng(9)
    d.text((W/2, H*.055), "THE FLEET GAZETTE", font=D.font("Cabin", W*.085, 700), fill=ink, anchor="mm"); d.line((W*.05, H*.095, W*.95, H*.095), fill=ink, width=5); d.text((W/2, H*.112), "ALEXANDRIA    SEPTEMBER 1942    ONE PENNY", font=D.font("Cabin", W*.026, 500), fill=ink, anchor="mm")
    d.multiline_text((W/2, H*.18), "CONVOY REACHES\nMALTA", font=D.font("Cabin", W*.088, 700), fill=ink, anchor="mm", align="center"); d.rectangle((W*.36, H*.27, W*.95, H*.50), fill=(120, 114, 102)); d.polygon([(W*.42, H*.42), (W*.88, H*.42), (W*.84, H*.455), (W*.47, H*.455)], fill=(52, 50, 46)); d.rectangle((W*.60, H*.36, W*.68, H*.42), fill=(60, 58, 54)); d.line((W*.64, H*.30, W*.64, H*.36), fill=(60, 58, 54), width=6)
    for c in range(3):
        x0 = W*(.05+.31*c); y = H*(.27 if c == 0 else .53)
        while y < H*.96: d.line((x0, y, x0+W*(.27 if r.random() < .85 else .16), y), fill=(92, 86, 76), width=4); y += H*.0125
    return D._age(im, 77, 1.5).resize((w, h), Image.LANCZOS)


def switch_scale(w, h, labels):
    s = 2; im = Image.new("RGB", (w*s, h*s), (18, 18, 17)); d = ImageDraw.Draw(im)
    for i in range(61):
        x = w*s*(.05+.9*i/60); d.line((x, h*s*.12, x, h*s*(.46 if i % 10 == 0 else .34 if i % 5 == 0 else .26)), fill=(222, 214, 190), width=3)
    for i, t in enumerate(labels): d.text((w*s*(.05+.9*i/(len(labels)-1)), h*s*.70), t, font=D.font("Cabin", h*s*.27, 700), fill=(222, 214, 190), anchor="mm")
    return D._age(im, 5).resize((w, h), Image.LANCZOS)


def make():
    A = D.Atlas(); dl = D.dial
    for i, (t, u, hi, mj, mn, ink) in enumerate((("H.P. AIR", "LB PER SQ IN", 4000, 1000, 200, "white"), ("TORPEDO AIR", "LB PER SQ IN", 3000, 500, 100, "white"), ("W.R.T. TANK", "GALLONS", 1200, 200, 50, "white"), ("L.P. AIR", "LB PER SQ IN", 100, 20, 5, "white"), ("LUB. OIL", "LB PER SQ IN", 60, 10, 2, "white"), ("CIRC. WATER", "DEG FAHR", 200, 40, 10, "white"),
                                             ("FUEL", "LB PER SQ IN", 40, 10, 2, "white"), ("EXHAUST", "DEG FAHR", 900, 100, 50, "black"), ("VACUUM", "INCHES", 30, 5, 1, "white"), ("AMPERES", "X 10", 500, 100, 20, "white"), ("VOLTS", "", 250, 50, 10, "white"), ("RUDDER OIL", "LB PER SQ IN", 1500, 300, 100, "white"))):
        A.add(f"g{i}", dl(360, 0, hi, mj, mn, ink=ink, title=t, unit=u, num=.115 if hi > 900 else .135, seed=60+i))
    A.add("revs", dl(620, 0, 400, 50, 10, ink="white", title="ENGINE", unit="REVS PER MIN", num=.115, seed=81)); A.add("motor_revs", dl(520, 0, 400, 50, 10, ink="white", title="SHAFT", unit="REVS PER MIN", num=.12, seed=82)); A.add("battery", dl(520, 0, 100, 10, 2, ink="white", title="MAIN BATTERY", unit="PER CENT CHARGE", num=.115, seed=83, reds=[(0, 20, (168, 40, 26))]))
    A.add("depth", dl(420, 0, 350, 50, 10, ink="blue", title="", unit="FEET", num=.12, seed=84)); A.add("hpair", dl(420, 0, 4000, 1000, 200, ink="white", title="H.P. AIR", unit="LB PER SQ IN", num=.13, seed=85, reds=[(0, 800, (168, 40, 26))])); A.add("rudder", dl(420, -30, 30, 10, 2, a0=-120, a1=120, ink="white", fmt=lambda v: f"{abs(v):g}", title="RUDDER", mid=[("PORT             STBD", .12, .1)], num=.15, seed=86)); A.add("planes", dl(420, -25, 25, 5, 1, a0=-120, a1=120, ink="white", fmt=lambda v: f"{abs(v):g}", title="AFTER PLANES", mid=[("RISE               DIVE", .12, .1)], num=.13, seed=88)); A.add("glass", dl(420, 28, 31, .5, .1, ink="white", title="ANEROID", unit="INCHES", num=.12, seed=87, a0=-140, a1=140))
    A.add("tgp", D.telegraph(620, "PORT", 31)); A.add("tgs", D.telegraph(620, "STARBOARD", 32)); A.add("clock", D.clock(480)); A.add("compass", D.compass(480, 33))
    for i in range(1, 7): A.add(f"cap{i}", bow_cap(260, i)); A.add(f"n{i}", D.plate(f"{i}", 110, 110, "brass", .6, border=False, seed=i))
    A.add("chart", D.chart(840, 600)); A.add("paper", newspaper()); A.add("scale_a", switch_scale(420, 90, ["15", "20", "30", "50", "100", "200"])); A.add("scale_b", switch_scale(420, 90, ["0", "20", "40", "60", "80", "100"]))
    for k, t, ink in (("f25", "25", "white"), ("f41", "41", "white"), ("f60", "60", "white"), ("f89", "89", "white"), ("f117", "117", "white"), ("f136", "136", "white"), ("maker", "SCOTTS OF GREENOCK\n1938", "brass"), ("inner", "INNER DOOR INTERLOCK", "brass"), ("drain", "TUBE DRAIN", "black"), ("flood", "FLOOD FROM W.R.T.", "black"), ("fire", "FIRING AIR", "red"), ("hoist", "MAX LOAD 2 TONS", "red"),
                      ("escape", "ESCAPE CHAMBER", "red"), ("dsea", "D.S.E.A.\nBREATHING SETS", "red"), ("wardroom", "WARDROOM", "brass"), ("mess", "SEAMEN'S MESS", "brass"), ("wt", "W/T OFFICE", "brass"), ("galley", "GALLEY", "brass"), ("era", "E.R.A.s MESS", "brass"), ("heads", "HEADS", "brass"), ("quiet", "QUIET PLEASE\nWATCH BELOW", "white"), ("hv", "DANGER\n220 VOLTS", "red"),
                      ("engp", "PORT ENGINE", "brass"), ("engs", "STARBOARD ENGINE", "brass"), ("snort", "ENGINE AIR INDUCTION", "black"), ("exh", "EXHAUST VALVE\nSHUT BEFORE DIVING", "red"), ("clutch", "ENGINE CLUTCH\nIN          OUT", "black"), ("tail", "TAIL CLUTCH\nIN          OUT", "black"), ("mp", "PORT MAIN MOTOR", "brass"), ("ms", "STARBOARD MAIN MOTOR", "brass"),
                      ("grp", "BATTERIES\nSERIES      PARALLEL", "black"), ("fld", "FIELD REGULATOR", "black"), ("steer", "STEERING\nHAND       POWER", "black"), ("aplanes", "AFTER PLANES GEAR", "brass"), ("lathe", "SHIP'S LATHE", "brass"), ("comp", "H.P. AIR COMPRESSOR", "brass"), ("fire2", "FIRE", "red"), ("watch", "SHUT THIS DOOR", "red")):
        long = max(len(q) for q in t.split("\n")); A.add("p_"+k, D.plate(t, 128 if ink == "white" and long < 4 else 200 if long < 9 else 320 if long < 20 else 420, 96, ink, .5 if ink == "white" and long < 4 else .27 if "\n" in t else .36, seed=len(k)+long, border=not (ink == "white" and long < 4)))
    for i, t in enumerate(("DRAIN", "VENT", "BLOW", "FLOOD", "FUEL", "LUB. OIL", "CIRC. WATER", "AIR START", "BILGE", "FRESH WATER", "HYDRAULIC", "H.P. AIR")): A.add(f"v{i}", D.plate(t, 180, 56, "brass" if i % 3 == 1 else "black", .42, seed=i, border=False))
    for i, t in enumerate(("PORT LIGHTING", "STBD LIGHTING", "GALLEY RANGE", "FANS", "BALLAST PUMP", "TRIM PUMP", "PERISCOPES", "STEERING", "HEATERS", "GYRO", "W/T SUPPLY", "COMPRESSOR")): A.add(f"s{i}", D.plate(t, 220, 56, "black", .42, seed=i+20, border=False))
    A.add("n_load", D.notice("LOADING DRILL", ["1. Rig loading rails.", "2. Drain and vent tube.", "3. Prove bow cap shut.", "4. Open rear door.", "5. Ship the tackle.", "6. Haul in handsomely.", "7. Withdraw stop.", "8. Shut and clip door.", "", "Keep hands clear of", "the propellers."], seed=91))
    A.add("n_rounds", D.notice("MESS ROUNDS", ["Cooks of the mess:", "  Mon   port watch", "  Tue   starboard", "  Wed   port watch", "", "Rounds at 2100.", "Water is short:", "one basin per man."], 384, 440, 92)); A.add("n_menu", D.notice("BILL OF FARE", ["Breakfast", "  Porridge. Bacon.", "", "Dinner", "  Pea soup", "  Tinned steak pie", "  Potatoes. Cabbage.", "", "Supper", "  Cheese oosh. Cocoa.", "", "Cook's word is final."], 384, 512, 93))
    A.add("n_wt", D.notice("W/T ROUTINE", ["Rugby GBR  16 kc/s", "Read every routine", "at 0000 0400 0800", "   1200 1600 2000", "", "DO NOT TRANSMIT", "without the Captain's", "order."], 384, 440, 94)); A.add("n_eng", D.notice("STARTING ENGINES", ["1. Induction open.", "2. Exhaust valves open.", "3. Circulating water on.", "4. Prime lub. oil.", "5. Test cocks open.", "6. Turn on air.", "7. Shut test cocks.", "8. Fuel on.", "", "STOP: shut induction", "and exhaust at once."], seed=95))
    A.add("n_signal", D.notice("NAVAL MESSAGE", ["TO    SUBMARINE", "FROM  S.10", "", "ENEMY CONVOY REPORTED", "TWO MERCHANT ONE", "ESCORT COURSE SOUTH", "SPEED NINE. PROCEED", "AS YOU SEE FIT."], 420, 320, 96)); A.add("n_letter", D.notice("", ["My dear Tom,", "", "All well here. The", "allotment is doing", "nicely and Dad says", "the beans are up.", "The cat has taken", "your chair again.", "", "Come home safe.", "      Mother"], 320, 420, 97))
    return A


def finish(A, path):
    """Pack the faces into one picture, save it, and hand out the positions."""
    uv.update(A.pack()); A.im.save(path); return uv


uv = {}
ATLAS = make(); finish(ATLAS, os.path.join(HERE, "../dials_rooms.png"))
