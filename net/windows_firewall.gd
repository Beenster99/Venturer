class_name WindowsFirewall
extends RefCounted
## Reads whether Windows lets friends reach this program. It only looks: nothing is ever changed.

const RULES := "HKLM\\SYSTEM\\CurrentControlSet\\Services\\SharedAccess\\Parameters\\FirewallPolicy\\FirewallRules"
const FIX := "On the computer that hosts, open the Start menu and type “Allow an app through Windows Firewall”. Press " \
	+ "Change settings, then tick both boxes beside every Venturer in the list."


## "allowed", "private" (only on networks Windows calls private), "blocked", "unasked" (no rule yet) or "" (can't tell).
## Takes a moment, so call it from a thread.
static func look() -> String:
	if OS.get_name() != "Windows":
		return ""
	var program := OS.get_executable_path().replace("/", "\\")
	var said := []
	if OS.execute("reg", ["query", RULES, "/f", program.get_file(), "/d"], said) != 0:
		return "unasked" if not str(said[0] if not said.is_empty() else "").strip_edges().is_empty() else ""
	return read(said[0], program)


static func read(text: String, program: String) -> String:
	var wanted := program.to_lower()
	# The answer can spoil letters outside plain English, so then only the file name is compared.
	if wanted.to_utf8_buffer().size() != wanted.length():
		wanted = wanted.get_file()
	var allowed := ""
	for line in text.split("\n"):
		var fields := {}
		for part in line.strip_edges().split("|"):
			if part.contains("="):
				var key := part.get_slice("=", 0).to_lower()
				fields[key] = str(fields.get(key, "")) + part.substr(part.find("=") + 1).to_lower() + " "
		var on: bool = fields.get("active", "").begins_with("true") and fields.get("dir", "").begins_with("in")
		if not on or not str(fields.get("app", "")).strip_edges().ends_with(wanted) \
				or str(fields.get("protocol", "17")).strip_edges() != "17":
			continue
		if fields.get("action", "").begins_with("block"):
			return "blocked"  # a block wins over any number of permissions
		var everywhere: bool = not fields.has("profile") or "public" in fields.profile
		allowed = "allowed" if everywhere or allowed == "allowed" else "private"
	return allowed if not allowed.is_empty() else "unasked"
