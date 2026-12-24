class_name VoiceBank
extends Resource
## Every piece of speech the crew have, and how to put a line together from them.
## Made by source/voices.py, source/voice_bank.py and source/pack_voices.gd.

const WHERE := "res://audio/licensed/crew_voices_2.res"
const PAUSE_WORD_S := 0.0
const PAUSE_COMMA_S := 0.09
const PAUSE_STOP_S := 0.24
const LONGEST := 20          ## Words in the longest piece.
const FIGURES_AFTER: Array[String] = ["bearing", "course", "about", "on", "head", "steering", "bears"]

@export var index := {}      ## who: {key: [[offset, length], ...]}
@export var sound := PackedByteArray()  ## The pieces, each an Ogg Vorbis file, one after another.
static var _shared: VoiceBank
var _known := {}             ## offset: AudioStreamOggVorbis


## The bank, or null where it has not been fetched.
static func shared() -> VoiceBank:
	if _shared == null and ResourceLoader.exists(WHERE):
		_shared = load(WHERE)
	return _shared


## The words of a line as the bank's keys have them: [word, pause after it, urgent].
static func words(text: String) -> Array:
	var out := []
	var urgent := false
	for raw: String in RegEx.create_from_string("\\([^)]*\\)").sub(text, "", true).split(" ", false):
		var word := raw.to_lower()
		for mark in ".,!?:;\"":
			word = word.replace(mark, "")
		var last := raw.right(1)
		if word != "":
			out.append([word, PAUSE_STOP_S if last in [".", "!", "?"] else (PAUSE_COMMA_S if last in [",", ":", ";"] else PAUSE_WORD_S)])
		urgent = urgent or "!" in raw
	for w: Array in out:
		w.append(urgent)
	return out


## The pieces that say this, as [[offset, length, pause], ...]. Empty when there is any part he has no words for.
## Hushed, he whispers it if he has all of it in a whisper.
func compose(who: String, text: String, hushed := false) -> Array:
	var have: Dictionary = index.get(who, {})
	var line := words(text)
	if hushed and not line.is_empty() and not line[0][2]:
		var whispered := _join(have, line, ["~"])
		if not whispered.is_empty():
			return whispered
	return _join(have, line, ["!", ""] if not line.is_empty() and line[0][2] else ["", "!"])


func _join(have: Dictionary, line: Array, moods: Array) -> Array:
	var out := []
	var at := 0
	while at < line.size():
		var took := false
		for n in range(mini(LONGEST, line.size() - at), 0, -1):
			var key := " ".join(line.slice(at, at + n).map(func(w: Array) -> String: return w[0]))
			var found := _find(have, key, moods, at + n == line.size())
			if not found.is_empty():
				out.append([found[0], found[1], line[at + n - 1][1]])
				at += n
				took = true
				break
		if took:
			continue
		var number := _number(have, line, at, moods)
		if number.is_empty():
			return []
		number[-1][2] = line[at][1]
		out.append_array(number)
		at += 1
	return out


func _find(have: Dictionary, key: String, moods: Array, at_end: bool) -> Array:
	for choice: String in ([key + " $", key] if at_end else [key]):
		for mood: String in moods:
			if have.has(choice + mood):
				return have[choice + mood].pick_random()
	return []


## Three figures for a bearing or course, one by one. Any other number as it is counted.
func _number(have: Dictionary, line: Array, at: int, moods: Array) -> Array:
	var word: String = line[at][0]
	if not word.is_valid_int():
		return []
	var keys: Array[String] = []
	if word.length() == 3 and at > 0 and line[at - 1][0] in FIGURES_AFTER:
		for i in 3:
			keys.append("%s@%d" % [word[i], i + 1])
	else:
		keys = _count(word.to_int(), have)
	var out := []
	for key in keys:
		var found := _find(have, key, moods, false)
		if found.is_empty():
			return []
		out.append([found[0], found[1], 0.0])
	return out


static func _count(n: int, have: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if n >= 1000:
		out.append("#%d" % (n / 1000))
		out.append("thousand")
		n %= 1000
	if n >= 100:
		out.append(("#%d00&" if n % 100 else "#%d00") % (n / 100))
		n %= 100
	if n >= 20 and n % 10 and not have.has("#%d" % n):
		out.append("#%d+" % (n / 10 * 10))
		n %= 10
	if n > 0 or out.is_empty():
		out.append("#%d" % n)
	return out


## The whole line as one stream, or null.
func speak(who: String, text: String, hushed := false) -> AudioStream:
	var pieces := compose(who, text, hushed)
	if pieces.is_empty():
		return null
	var list := AudioStreamPlaylist.new()
	list.loop = false
	list.fade_time = 0.0
	var i := 0
	for piece: Array in pieces:
		list.set_list_stream(i, _piece(piece[0], piece[1]))
		i += 1
		if piece[2] > 0.0 and i < pieces.size() * 2 - 1:
			list.set_list_stream(i, _silence(piece[2]))
			i += 1
	list.stream_count = i
	return list


## One line of the talk in crew_chatter.json, or null.
func talk(who: String, text: String) -> AudioStream:
	var found: Array = index.get(who, {}).get(" ".join(words(text).map(func(w: Array) -> String: return w[0])) + "|c", [])
	return _piece(found[0][0], found[0][1]) if not found.is_empty() else null


func _piece(offset: int, length: int) -> AudioStream:
	if not _known.has(offset):
		_known[offset] = AudioStreamOggVorbis.load_from_buffer(sound.slice(offset, offset + length))
	return _known[offset]


static func _silence(seconds: float) -> AudioStream:
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = 44100
	var data := PackedByteArray()
	data.resize(int(seconds * 44100.0) * 2)
	s.data = data
	return s
