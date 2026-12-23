"""Makes the recorded-style effects with ElevenLabs text to sound effects.

    python3 generate.py <output folder>

Each entry: name, seconds, loops, prompt influence, prompt. Existing files are kept, so only new
entries cost credits (about 11 a second). master.py then trims, cleans and levels them.
"""
import json,os,sys,subprocess,concurrent.futures as cf
OUT=os.path.join(sys.argv[1],'')
R="Close interior recording inside a 1940s submarine, "
S=[ # name, seconds, loop, influence, prompt
("motors",12,1,.6,"Large 1940s electric propulsion motors running steadily, deep smooth electrical hum with soft rotating bearings, heard through a steel bulkhead, no music"),
("diesel",12,1,.6,"Large slow marine diesel engine from the 1940s running steadily, heavy rhythmic valve clatter and deep thump, heard inside a steel engine room, no music"),
("vent_fan",8,1,.6,"Old ventilation fan blowing air through metal ducting, steady, no voices"),
("ballast_pump",8,1,.6,"Old electric water pump running steadily, whirring motor and gurgling water in steel pipes"),
("compressor",8,1,.6,"1940s high pressure piston air compressor running steadily, fast mechanical chugging in a steel room"),
("air_blow",8,1,.6,"High pressure compressed air roaring steadily through steel pipes into a water tank, continuous powerful hiss and rumble"),
("tank_flood",8,1,.6,"Sea water rushing and gurgling into large steel ballast tanks, continuous deep underwater flooding, heard from inside a submarine"),
("leak_spray",8,1,.6,"High pressure water jet spraying continuously from a burst pipe seam onto steel plates, indoors"),
("bilge_water",8,1,.6,"Water sloshing gently around in a steel bilge indoors, small splashes, dripping"),
("waves_hull",16,1,.6,"Open sea waves washing along a steel ship hull at night, steady swell and spray, no birds"),
("periscope_hoist",6,1,.6,"Hydraulic periscope hoist raising a heavy greased steel tube, smooth hydraulic hiss and low mechanical hum, continuous"),
("creak_small_1",3,0,.6,"Single short steel submarine hull creak under water pressure, tight metallic tick and squeak, dry interior"),
("creak_small_2",3,0,.6,"Steel plates popping and ticking softly under water pressure inside a submarine, a few isolated pops"),
("creak_small_3",3,0,.6,"Riveted steel hull creaking once, short strained metal squeal, interior of a submarine"),
("creak_big_1",5,0,.6,"Deep long metallic groan of a submarine hull under great water pressure, low resonant moaning steel"),
("creak_big_2",5,0,.6,"Huge steel hull straining and groaning at crushing depth, low bending metal, ending with a loud pop"),
("creak_big_3",5,0,.6,"Low ominous steel bulkhead moan with shuddering stress, submarine at great depth, no music"),
("wheel_turn_1",1.5,0,.7,"Turning a small brass valve handwheel half a turn, smooth greased metal, close"),
("wheel_turn_2",1.5,0,.7,"Heavy iron valve handwheel turned with a slight metallic squeak, close"),
("lever_heavy",1,0,.7,"Heavy steel lever thrown over and locking with a solid clunk"),
("switch_1",.6,0,.7,"Single old brass toggle switch click, bakelite panel, close"),
("switch_2",.6,0,.7,"Single heavy 1940s electrical knife switch closing with a solid snap"),
("dial_ratchet",1,0,.7,"Small precision mechanical dial turned with fine ratchet clicks, brass instrument"),
("telegraph",1.8,0,.7,"Ship's engine order telegraph lever moved with one clear brass double bell ring"),
("bell_small",1.2,0,.7,"Single clear ding of a small brass mechanical bell on a ship's instrument"),
("hatch_close",2,0,.7,"Heavy steel submarine hatch slammed shut and handwheel clips spun tight, interior"),
("headphones_on",1,0,.7,"Putting on old heavy headphones, soft leather and metal band rustle, close"),
("spanner_1",1.5,0,.6,"Metal spanner tightening a large steel nut, two ratcheting knocks, engine room"),
("spanner_2",1.5,0,.6,"Hammer striking a wooden wedge into a steel frame, two blows, engine room"),
("step_plate_1",.6,0,.7,"Single leather boot footstep on a steel deck plate, indoors"),
("step_plate_2",.6,0,.7,"One boot footstep on chequered metal floor plating, dull, indoors"),
("step_plate_3",.6,0,.7,"Single soft footstep on worn linoleum over a steel deck, indoors"),
("step_ladder",.7,0,.7,"Single boot step on a vertical steel ladder rung"),
("paper_chart",1.2,0,.7,"Large paper nautical chart unfolded and smoothed on a wooden table"),
("page_turn",.8,0,.7,"Single page turned in an old printed manual, close"),
("pencil_mark",.8,0,.7,"Pencil drawing one short line along a ruler on paper, close"),
("torpedo_fire_1",3,0,.6,R+"torpedo tube fired, sudden heavy compressed air thump, pressure whoosh and water surge, steel shudders"),
("torpedo_fire_2",3,0,.6,"Torpedo launched from a submarine tube heard from inside the boat, deep dull boom of air followed by rushing water in the tube"),
("tube_load",4,0,.6,"Heavy torpedo hauled on chains and sliding along greased steel rails into a tube, then a bronze door clangs shut"),
("tube_door",1.5,0,.7,"Heavy bronze torpedo tube door swinging shut and locking with a clang"),
("charge_splash_1",1.6,0,.6,"Heavy steel drum splashing into the sea, heard muffled from deep underwater"),
("charge_splash_2",1.6,0,.6,"Large object plunging into water, muffled underwater perspective, bubbles"),
("charge_near_1",5,0,.6,"Violent depth charge explosion very close to a submarine, heard inside the hull, sharp metallic crack, massive bass boom, rattling steel and water rush"),
("charge_near_2",5,0,.6,"Extremely close underwater explosion hitting a steel hull, hammer blow, ringing metal and deep rumble, interior perspective"),
("charge_near_3",5,0,.6,"Depth charge detonating beside a submarine, click then thunderous boom, hull whipping, loose fittings rattling"),
("charge_mid_1",5,0,.6,"Depth charge explosion a few hundred metres away heard through a submarine hull, deep heavy boom with long underwater rumble"),
("charge_mid_2",5,0,.6,"Underwater explosion at medium distance, muffled powerful thud, hull resonates, long low reverberation"),
("charge_far_1",5,0,.6,"Distant underwater explosion, low muffled rumble rolling away, heard inside a submarine"),
("charge_far_2",5,0,.6,"Very distant depth charges, soft deep double thud with long echo underwater"),
("rattle_1",2,0,.6,"Loose tools, crockery and metal fittings shaken violently for a moment inside a steel room"),
("rattle_2",2,0,.6,"Metal lockers and hanging lamps rattling and settling after a jolt"),
("glass_1",1.2,0,.7,"Glass gauge face and light bulb shattering, small pieces falling on steel plate"),
("leak_burst",2,0,.6,"Pipe joint bursting with a sharp crack followed by a hard jet of water"),
("spark",1,0,.6,"Electrical short circuit arcing and buzzing in an old switchboard"),
("gun_fire_1",3,0,.6,"Single shot of a 4 inch naval deck gun, very loud sharp crack and echo over open sea"),
("gun_far_1",3,0,.6,"Distant single naval gun shot across open sea, dull thud and echo"),
("shell_splash",2,0,.6,"Artillery shell landing in the sea, tall water column erupting and falling back"),
("torpedo_hit_1",7,0,.6,"Distant torpedo explosion against a ship heard underwater from inside a submarine, deep double boom then long rumble"),
("breaking_up_1",12,1,.6,"Sinking steel ship breaking up underwater, eerie groaning bulkheads collapsing, tearing metal and escaping air, muffled deep sea, no music"),
("surface_break",5,0,.6,"Submarine breaking the surface, water cascading off the hull and draining from the deck, heard from inside"),
]
def one(s):
    n,d,l,i,p=s; f=OUT+n+'.mp3'
    if os.path.exists(f): return n,'have'
    r=subprocess.run(['curl','-sS','-m','120','-D','-','-o',f+'.t','-H','content-type: application/json','-H','xi-api-key: x','-d',json.dumps(dict(text=p,duration_seconds=d,prompt_influence=i,loop=bool(l),model_id="eleven_text_to_sound_v2")),'https://api.elevenlabs.io/v1/sound-generation?output_format=mp3_44100_192'],capture_output=True,text=True)
    if 'audio/mpeg' in r.stdout.lower():
        os.rename(f+'.t',f); c=[x.split(':')[1].strip() for x in r.stdout.lower().splitlines() if x.startswith('character-cost')]; return n,int(c[0]) if c else 0
    return n,'ERR '+(open(f+'.t',errors='replace').read()[:300] if os.path.exists(f+'.t') else r.stderr[:200])
if __name__=='__main__':
    print(len(S),sum(s[1] for s in S),'s')
    with cf.ThreadPoolExecutor(4) as ex: res=list(ex.map(one,S))
    print([r for r in res if isinstance(r[1],str) and r[1]!='have']); print('credits',sum(r[1] for r in res if isinstance(r[1],int)))
    json.dump([dict(name=s[0],seconds=s[1],loop=s[2],prompt=s[4]) for s in S],open(OUT+'prompts.json','w'),indent=1)
