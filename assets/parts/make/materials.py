"""Writes assets/parts/materials/*.tres from one table, so every boat shares one paint shop."""
import os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../materials")
def h(s): return tuple(int(s[i:i+2], 16)/255 for i in (0, 2, 4))
# name: colour, rough, metal, normal map, normal strength, size m, pattern, wear, grime, extras
PAINT = dict(n="paint_n.png", ns=.35, size=.42)
S = {
 "cream": dict(c="d2cbb4", r=.38, **PAINT, wear=.24, grime=.62, wetness=.55),
 "cork": dict(c="cbc3aa", r=.52, n="cork_n.png", ns=1.15, size=.30, wear=.0, grime=.60, wetness=.75),
 "white_worn": dict(c="ddd6c2", r=.45, **PAINT, wear=.8, grime=.6),
 "white_used": dict(c="dad4c2", r=.38, **PAINT, wear=.22, grime=.55, wetness=.5),
 "white": dict(c="dedccf", r=.33, **PAINT, wear=.10, grime=.42, wetness=.5),
 "enamel": dict(c="e6e0d0", r=.16, n="paint_n.png", ns=.08, size=.4, wear=.45, grime=.25, worn="1a1c22", wm=0.0, wr=.5),
 "green_enamel": dict(c="1d4a35", r=.16, n="paint_n.png", ns=.08, size=.4, wear=.35, grime=.25, worn="15151a", wm=0.0),
 "black": dict(c="17171a", r=.40, n="paint_n.png", ns=.18, size=.42, wear=.30, grime=.35, worn="6e6a62"),
 "gloss": dict(c="0b0b0d", r=.21, n="paint_n.png", ns=.12, size=.45, wear=.24, grime=.18, worn="77705f", wetness=.35),
 "grey": dict(c="6f7672", r=.45, **PAINT, wear=.5, grime=.5),
 "blue_grey": dict(c="6d7c88", r=.34, **PAINT, wear=.45, grime=.35),
 "dark": dict(c="0a0a0a", r=.8, **PAINT, wear=0, grime=.3),
 "red_paint": dict(c="8e1c14", r=.34, **PAINT, wear=.6, grime=.45), "red": dict(c="a01d14", r=.26, n="paint_n.png", ns=.1, size=.4, wear=.35, grime=.3),
 "green_paint": dict(c="1f4a36", r=.36, **PAINT, wear=.6, grime=.45),
 "steel": dict(c="8b8a85", r=.38, m=.95, n="paint_n.png", ns=.18, size=.25, wear=.5, grime=.60, worn="cfccc4", wr=.22, wm=1.0),
 "bright": dict(c="c9c6bd", r=.23, m=1.0, n="paint_n.png", ns=.07, size=.25, wear=.3, grime=.38, worn="efece4", wr=.14, wm=1.0),
 "tube": dict(c="bfae86", r=.17, m=1.0, n="paint_n.png", ns=.03, size=.6, wear=0, grime=.07, rv=.08),
 "brass": dict(c="b98a3c", r=.27, m=1.0, n="paint_n.png", ns=.10, size=.25, wear=.55, grime=.58, worn="f0cd80", wr=.15, wm=1.0, grime_c="1c1207"),
 "copper": dict(c="a8623c", r=.33, m=1.0, n="paint_n.png", ns=.10, size=.25, wear=.4, grime=.6, worn="e09a70", wr=.2, wm=1.0, grime_c="180f08"),
 "wood": dict(c="54301b", r=.34, n="wood_n.jpg", ns=.5, size=.55, p="wood_d.jpg", ps=1.0, wear=.10, grime=.45, worn="6a4427", wm=0.0, wr=.6),
 "wood_dark": dict(c="321a0d", r=.32, n="wood_n.jpg", ns=.5, size=.55, p="wood_d.jpg", ps=1.0, wear=.13, grime=.4, worn="553519", wm=0.0, wr=.6),
 "orange_wood": dict(c="8d4a1c", r=.40, n="wood_n.jpg", ns=.4, size=.4, p="wood_d.jpg", ps=.7, wear=.15, grime=.4, worn="a87a48", wm=0.0, wr=.6),
 "lino": dict(c="3b2217", r=.36, n="lino_n.jpg", ns=.8, size=.6, p="lino_d.jpg", ps=1.0, wear=.0, grime=.65, wetness=.5, rv=.55),
 "leather": dict(c="15110f", r=.36, n="leather_n.jpg", ns=1.2, size=.5, p="leather_d.jpg", ps=.7, wear=.45, grime=.3, worn="4a3626", wm=0.0, wr=.5),
 "rubber": dict(c="0c0c0c", r=.62, n="leather_n.jpg", ns=.5, size=.15, wear=.0, grime=.25),
 "cable": dict(c="1b1a18", r=.55, n="cloth_n.jpg", ns=.6, size=.10, wear=0, grime=.4),
 "rope": dict(c="8d7a55", r=.9, n="cloth_n.jpg", ns=1.3, size=.08, wear=0, grime=.5),
 "cloth": dict(c="6b6656", r=.95, n="cloth_n.jpg", ns=1.0, size=.22, p="cloth_d.jpg", ps=1.0, wear=0, grime=.35, sheen=.3),
 "duffel": dict(c="77684f", r=.98, n="cloth_n.jpg", ns=1.4, size=.12, p="cloth_d.jpg", ps=.30, wear=0, grime=.12, sheen=.4), "coat_navy": dict(c="1a2131", r=.95, n="cloth_n.jpg", ns=1.0, size=.14, p="cloth_d.jpg", ps=.5, wear=0, grime=.1, sheen=.42),
 "cloth_navy": dict(c="151a26", r=.95, n="cloth_n.jpg", ns=1.0, size=.22, p="cloth_d.jpg", ps=1.0, wear=0, grime=.2, sheen=.35),
 "cloth_oil": dict(c="1d1a14", r=.42, n="leather_n.jpg", ns=.7, size=.4, wear=0, grime=.3), "cloth_green": dict(c="2f3b29", r=.95, n="cloth_n.jpg", ns=1.0, size=.25, p="cloth_d.jpg", ps=1.0, wear=0, grime=.3, sheen=.3),
 "chequer": dict(c="5a5750", r=.40, m=.5, n="chequer_n.png", ns=.9, size=.30, wear=.55, grime=.75, worn="a8a49a", wr=.28, wm=1.0, wetness=.5),
 "deck_steel": dict(c="4b4843", r=.36, m=.45, n="paint_n.png", ns=.3, size=.5, wear=.6, grime=.7, worn="9a968c", wr=.26, wm=1.0, wetness=.65),
 "torpedo": dict(c="67645e", r=.27, m=.72, n="paint_n.png", ns=.06, size=.7, wear=.5, grime=.35, worn="a5a29b", wr=.18, wm=1.0, wetness=.7, rv=.45),
 "warhead": dict(c="3b3d38", r=.30, n="paint_n.png", ns=.10, size=.6, wear=.35, grime=.45, worn="8a7a58", wetness=.5),
 "bronze": dict(c="8a6234", r=.32, m=1.0, n="paint_n.png", ns=.12, size=.3, wear=.6, grime=.6, worn="d9ab66", wr=.18, wm=1.0, grime_c="140d06"),
 "engine": dict(c="949a90", r=.36, **PAINT, wear=.55, grime=.75, wetness=.6), "lagging": dict(c="c9c1ab", r=.9, n="cloth_n.jpg", ns=1.4, size=.35, wear=0, grime=.7),
 "slate": dict(c="20211f", r=.42, n="paint_n.png", ns=.25, size=.5, wear=.25, grime=.35, worn="55554f", wm=0.0), "deckhead": dict(c="d8d2bf", r=.5, n="cork_n.png", ns=.5, size=.35, wear=.0, grime=.4),
 "baize": dict(c="1f3a28", r=.95, n="cloth_n.jpg", ns=.6, size=.15, p="cloth_d.jpg", ps=.6, wear=0, grime=.25, sheen=.3), "canvas": dict(c="a39a80", r=.95, n="cloth_n.jpg", ns=.9, size=.12, wear=0, grime=.4), "blanket": dict(c="3d3a35", r=.98, n="cloth_n.jpg", ns=1.2, size=.3, p="cloth_d.jpg", ps=1.0, wear=0, grime=.2, sheen=.4),
 "sea_paint": dict(c="35414c", r=.56, n="paint_n.png", ns=.2, size=.6, wear=.55, grime=.45, worn="5b4a3c", wm=.2, wetness=.35), "teak": dict(c="6a5d4a", r=.8, n="wood_n.jpg", ns=.9, size=.45, p="wood_d.jpg", ps=.8, wear=.3, grime=.6, worn="7a6d58", wm=0.0, wetness=.5),
 "paper": dict(c="d3c7a4", r=.9, n="cloth_n.jpg", ns=.1, size=.3, wear=0, grime=.25), "tea": dict(c="3a1c0a", r=.08, n="paint_n.png", ns=0, size=1, wear=0, grime=0),
 "needle": dict(c="e8e4d2", r=.5, n="paint_n.png", ns=0, size=1, wear=0, grime=.1), "needle_dark": dict(c="0d0d0f", r=.4, n="paint_n.png", ns=0, size=1, wear=0, grime=0), "needle_red": dict(c="a01810", r=.4, n="paint_n.png", ns=0, size=1, wear=0, grime=0),
}
for k, c in (("red", "5c1a16"), ("blue", "1d2c44"), ("navy", "14161f"), ("green", "22372a")): S["book_"+k] = dict(c=c, r=.7, n="cloth_n.jpg", ns=.6, size=.12, wear=.5, grime=.3, worn="a08c68", wm=0.0, wr=.8)
v3 = lambda s: "Color(%.4f, %.4f, %.4f, 1)" % h(s)
os.makedirs(OUT, exist_ok=True)
for name, m in S.items():
    ex = [("Shader", "res://assets/parts/surface.gdshader", "1"), ("Texture2D", "res://assets/parts/textures/noise.png", "2"), ("Texture2D", "res://assets/parts/textures/"+m["n"], "3")]
    if "p" in m: ex.append(("Texture2D", "res://assets/parts/textures/"+m["p"], "4"))
    p = dict(base_color=v3(m["c"]), roughness=m["r"], metallic=float(m.get("m", 0)), normal_strength=float(m["ns"]), texture_size_m=float(m["size"]), wear=float(m["wear"]), grime=float(m["grime"]), worn_color=v3(m.get("worn", "6a5f4d")), worn_metallic=float(m.get("wm", .75)),
             worn_roughness=m.get("wr", .42), wetness=float(m.get("wetness", 0)), sheen=float(m.get("sheen", 0)), roughness_variation=m.get("rv", .30), noise_tex='ExtResource("2")', normal_tex='ExtResource("3")')
    if "grime_c" in m: p["grime_color"] = v3(m["grime_c"])
    if "p" in m: p.update(use_pattern="true", pattern_tex='ExtResource("4")', pattern_strength=float(m["ps"]))
    with open(f"{OUT}/{name}.tres", "w") as f:
        f.write('[gd_resource type="ShaderMaterial" format=3]\n\n'+"\n".join(f'[ext_resource type="{t}" path="{q}" id="{i}"]' for t, q, i in ex)+'\n\n[resource]\nshader = ExtResource("1")\n'+"".join(f"shader_parameter/{k} = {v}\n" for k, v in p.items()))


def std(name, **k):
    with open(f"{OUT}/{name}.tres", "w") as f: f.write('[gd_resource type="StandardMaterial3D" format=3]\n\n[resource]\n'+"".join(f"{a} = {b}\n" for a, b in k.items()))


std("glass", transparency=1, albedo_color="Color(0.75, 0.82, 0.80, 0.045)", roughness=.10, metallic_specular=.75, cull_mode=2)
std("lens", albedo_color="Color(0.02, 0.03, 0.05, 1)", roughness=.10, metallic_specular=1.0, clearcoat_enabled="true")
std("lamp_white", albedo_color="Color(1, 0.93, 0.80, 1)", roughness=.35, emission_enabled="true", emission="Color(1, 0.74, 0.44, 1)", emission_energy_multiplier=6.0)
std("lamp_red", albedo_color="Color(0.55, 0.03, 0.02, 1)", roughness=.25, emission_enabled="true", emission="Color(1, 0.06, 0.02, 1)", emission_energy_multiplier=5.0)
std("lamp_dial", albedo_color="Color(1, 0.90, 0.74, 1)", roughness=.4, emission_enabled="true", emission="Color(1, 0.72, 0.42, 1)", emission_energy_multiplier=3.0)
std("lens_red", albedo_color="Color(0.35, 0.02, 0.01, 1)", roughness=.12, emission_enabled="true", emission="Color(0.9, 0.05, 0.02, 1)", emission_energy_multiplier=.35)
std("lens_green", albedo_color="Color(0.02, 0.22, 0.08, 1)", roughness=.12, emission_enabled="true", emission="Color(0.1, 0.8, 0.3, 1)", emission_energy_multiplier=.8)
std("shade", albedo_color="Color(0.95, 0.88, 0.72, 1)", roughness=.9, emission_enabled="true", emission="Color(1, 0.72, 0.42, 1)", emission_energy_multiplier=1.6, cull_mode=2)
