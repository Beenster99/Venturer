extends RefCounted


func test_codes() -> String:
	var code := RoomCode.generate()
	if RoomCode.from_text(" " + code.display().to_lower() + " ").topic != code.topic:
		return "typing a code differently changes it"
	for bad: String in ["", "ABC", "ABCDE-2345O", "ABCDE-234567"]:
		if RoomCode.from_text(bad) != null:
			return "accepted " + bad
	return ""


func test_sealing() -> String:
	var code := RoomCode.generate()
	var sealed := code.seal({"a": "10.0.0.1", "p": 5})
	if code.unseal(sealed).get("a") != "10.0.0.1":
		return "cannot open its own message"
	if not RoomCode.generate().unseal(sealed).is_empty():
		return "another code opens it"
	var raw := Marshalls.base64_to_raw(sealed)
	raw[20] ^= 1
	for junk: String in [Marshalls.raw_to_base64(raw), "", "hello", "A".repeat(100), "*".repeat(100)]:
		if not code.unseal(junk).is_empty():
			return "accepted a damaged message"
	return ""


func test_deltas() -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var state := {}
	for i in 400:
		var before := state.duplicate(true)
		var next := state.duplicate(true)
		for j in 3:
			var key: Variant = ["a", "b", 7, "d"][rng.randi() % 4]
			match rng.randi() % 5:
				0: next.erase(key)
				1: next[key] = rng.randf()
				2: next[key] = {"x": rng.randi() % 3, "y": {"z": rng.randi() % 3}}
				3: next[key] = [rng.randi() % 3, {"q": null}]
				4: next[key] = null
		var got := StateDelta.apply(state, StateDelta.unpack(StateDelta.pack(StateDelta.diff(state, next))))
		if got != next:
			return "lost a change: %s to %s gave %s" % [before, next, got]
		if state != before:
			return "changed the state it started from"
		state = next
	for junk: PackedByteArray in [PackedByteArray(), PackedByteArray([1, 2, 3]), PackedByteArray([9, 0, 0, 0, 1, 2, 3])]:
		if StateDelta.unpack(junk) != null:
			return "accepted a damaged packet"
	return ""


func test_voice_quality() -> String:
	var codec := VoiceCodec.new()
	var signal_power := 0.0
	var error_power := 0.0
	for frame in 100:
		var samples := PackedFloat32Array()
		samples.resize(VoiceCodec.FRAME)
		for i in VoiceCodec.FRAME:
			var t := float(frame * VoiceCodec.FRAME + i) / VoiceCodec.RATE
			samples[i] = 0.3 * sin(TAU * 180.0 * t) + 0.15 * sin(TAU * 900.0 * t) + 0.05 * sin(TAU * 2400.0 * t)
		var heard := VoiceCodec.decode(codec.encode(samples))
		for i in VoiceCodec.FRAME:
			signal_power += samples[i] ** 2
			error_power += (samples[i] - heard[i]) ** 2
	var snr := 10.0 * log(signal_power / error_power) / log(10.0)
	return "" if snr > 20.0 else "only %.1f dB" % snr


func test_targets() -> String:
	var net := load("res://net/net_session.gd")
	var good := {"192.168.1.5": ["192.168.1.5", 24642], "10.0.0.2:99": ["10.0.0.2", 99], "[2001:db8::1]:77": ["2001:db8::1", 77],
		"ABCDE-23456@1.2.3.4": ["1.2.3.4", 24642], "abcde23456": ["", 24642]}
	for text: String in good:
		var got: Dictionary = net.parse_target(text)
		if got.is_empty() or got.address != good[text][0] or got.port != good[text][1]:
			return "%s gave %s" % [text, got]
	for text: String in ["", "hello there", "1.2.3.4:99999", "XX@1.2.3.4", "no spaces. here"]:
		if not net.parse_target(text).is_empty():
			return "accepted " + text
	return ""


func test_stun() -> String:
	var answer := PackedByteArray([1, 1, 0, 12, 0x21, 0x12, 0xA4, 0x42, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
		0, 0x20, 0, 8, 0, 1, 0x60 ^ 0x21, 0x42 ^ 0x12, 203 ^ 0x21, 0 ^ 0x12, 113 ^ 0xA4, 9 ^ 0x42])
	var got := AddressFinder.read_stun(answer)
	if got.get("address") != "203.0.113.9" or got.get("port") != 0x6042:
		return str(got)
	for n in answer.size():
		AddressFinder.read_stun(answer.slice(0, n))
	return ""


func test_windows_firewall() -> String:
	var rule := "    UDP Query User{1}C:\\games\\venturer-v0.5.0.exe    REG_SZ    v2.32|Action=%s|Active=%s|Dir=In|Protocol=%d|%sApp=C:\\games\\venturer-v0.5.0.exe|Name=Venturer|Desc=Venturer|Defer=User|\r\n"
	var program := "C:\\Games\\Venturer-v0.5.0.exe"
	var cases := [["", "unasked"],
		[rule % ["Allow", "TRUE", 17, ""], "allowed"],
		[rule % ["Allow", "TRUE", 17, "Profile=Private|"], "private"],
		[rule % ["Allow", "TRUE", 17, "Profile=Private|Profile=Public|"], "allowed"],
		[rule % ["Allow", "TRUE", 6, ""], "unasked"],
		[rule % ["Block", "FALSE", 17, ""] + rule % ["Allow", "TRUE", 17, ""], "allowed"],
		[rule % ["Allow", "TRUE", 17, ""] + rule % ["Block", "TRUE", 17, "Profile=Public|"], "blocked"],
		[(rule % ["Block", "TRUE", 17, ""]).replace("0.5.0", "0.4.0"), "unasked"]]
	for case: Array in cases:
		var got := WindowsFirewall.read(case[0], program)
		if got != case[1]:
			return "%s was read as %s" % [case, got]
	if WindowsFirewall.read((rule % ["Block", "TRUE", 17, ""]).replace("games", "J?rg"), "C:\\Jörg\\Venturer-v0.5.0.exe") != "blocked":
		return "a folder with an unusual letter hides the rule"
	return ""


func test_words_for_versions() -> String:
	var net := load("res://net/net_session.gd")
	for case: Array in [["0.5.0", "0.4.1", "you should get 0.5.0"], ["0.4.1", "0.5.0", "the host should get 0.5.0"],
			["0.10.0", "0.9.2", "you should get 0.10.0"], ["", "0.5.0", "The host has an older"]]:
		var said: String = net._version_words(case[0], case[1])
		if not said.contains(case[2]):
			return "%s: %s" % [case, said]
	return ""


func test_voice_path() -> String:
	var sent := []
	var chat := VoiceChat.new()
	var listen := func(sound: PackedVector2Array, channel: int) -> int:
		var before: int = chat._sequence
		chat.hear(sound, 48000.0, channel)
		return chat._sequence - before
	var quiet := PackedVector2Array()
	quiet.resize(4800)
	var frames: int = 0
	for i in 10:
		frames += listen.call(quiet, 1)
	if absi(frames - 50) > 1:
		return "a second of sound made %d frames, not 50" % frames
	if listen.call(quiet, 0) != 0:
		return "kept listening with the channel shut"
	# Late, lost and shuffled packets still make an unbroken voice.
	var speaker := VoiceChat.Speaker.new()
	var order := [2, 0, 1, 4, 3, 6, 7, 9, 8, 10]  # 5 is lost
	var heard := 0
	for n: int in order:
		var frame := PackedFloat32Array()
		frame.resize(VoiceCodec.FRAME)
		frame.fill(0.5)
		speaker.frames[n] = frame
		if n > 2 or n == 1:
			var got := VoiceChat.next_frame(speaker)
			if got.size() != VoiceCodec.FRAME:
				return "a gap after packet %d" % n
			heard += 1
	chat.free()
	return "" if speaker.next == heard and sent.is_empty() else "lost its place"
