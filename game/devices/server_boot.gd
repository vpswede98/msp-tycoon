class_name ServerBoot
extends RefCounted
## What the server writes on its little screen while it starts: a maker's name in big
## letters, a memory count, its two disks, its network port and a bar. One clock decides
## what is on it, so the sheet and the screen in the room always show the same moment.

const SECONDS := 9.0
const BANNER_AT := 0.8
const ROW := 0.09
const MEMORY_AT := 2.0
const MEMORY_DONE := 4.3
const DISK1_AT := 4.5
const DISK2_AT := 5.2
const PORT_AT := 6.0
const START_AT := 6.7
const START_DONE := 8.7
const DOTS := 24
const BAR := 40

const LETTERS: Dictionary = {
	"B": ["####.", "#...#", "####.", "#...#", "####."],
	"E": ["#####", "#....", "####.", "#....", "#####"],
	"R": ["####.", "#...#", "####.", "#..#.", "#...#"],
	"G": [".####", "#....", "#..##", "#...#", ".####"],
	"F": ["#####", "#....", "####.", "#....", "#...."],
	"O": [".###.", "#...#", "#...#", "#...#", ".###."],
	"S": [".####", "#....", ".###.", "....#", "####."],
}


## The big screen, `t` seconds after the button. `words` is "boot" in data/server.json.
static func page(t: float, server: Dictionary, words: Dictionary) -> String:
	var lines := PackedStringArray()
	if t >= BANNER_AT:
		for row: int in mini(5, int((t - BANNER_AT) / ROW) + 1):
			var line: String = ""
			for letter: String in "BERGFORS":
				line += (str((LETTERS[letter] as Array)[row]) + ".").replace(".", " ").replace("#", "\u2588")
			lines.append(line)
	if t >= BANNER_AT + ROW * 6.0:
		lines.append("")
		lines.append(str(words["model"]))
		lines.append("")
	if t >= MEMORY_AT:
		lines.append(str(words["memory"]) + "  %d MB%s" % [_counted(t, server), "  " + str(words["ok"]) if t >= MEMORY_DONE else ""])
	if t >= DISK1_AT:
		lines.append(_dotted(str(words["disk_1"]).format({"disk": int((server.get("disk", {}) as Dictionary).get("total", 73))}), str(words["ready"]), t - DISK1_AT))
	if t >= DISK2_AT:
		lines.append(_dotted(str(words["disk_2"]).format({"disk": int((server.get("disk", {}) as Dictionary).get("total", 73))}), str(words["copy"]), t - DISK2_AT))
	if t >= PORT_AT:
		lines.append(_dotted(str(words["port"]), str(words["link" if _linked(server) else "no_link"]), t - PORT_AT))
	if t >= START_AT:
		lines.append("")
		lines.append(str(words["starting"]))
		lines.append("[" + "#".repeat(_bar(t, BAR)) + " ".repeat(BAR - _bar(t, BAR)) + "]")
	var cursor: String = "_" if fmod(t, 0.5) < 0.28 else " "
	lines.append(cursor)
	return "\n".join(lines)


## The same moment in the few words that fit on the screen in the room.
static func small(t: float, server: Dictionary, words: Dictionary) -> String:
	if t < BANNER_AT:
		return "_" if fmod(t, 0.5) < 0.28 else ""
	if t < MEMORY_AT:
		return "BERGFORS"
	if t < DISK1_AT:
		return "BERGFORS\n%s\n%d MB" % [str(words["memory"]), _counted(t, server)]
	if t < START_AT:
		return "BERGFORS\n%s\n%s" % [str(words["disks"]), str(words["ready"]) if t > PORT_AT else "..."]
	return "BERGFORS\n%s\n%s" % [str(words["starting"]), "#".repeat(_bar(t, 14))]


static func _counted(t: float, server: Dictionary) -> int:
	var total: int = int((server.get("memory", {}) as Dictionary).get("total", 1024))
	return mini(total, int(clampf((t - MEMORY_AT) / (MEMORY_DONE - MEMORY_AT), 0.0, 1.0) * float(total) / 16.0) * 16)


static func _dotted(what: String, answer: String, since: float) -> String:
	var dots: int = clampi(int(since / 0.02), 0, DOTS)
	return what.rpad(16) + ".".repeat(dots) + ("  " + answer if dots == DOTS else "")


## It fills in jumps, the way a disk that is looking for something does.
static func _bar(t: float, length: int) -> int:
	var part: float = clampf((t - START_AT) / (START_DONE - START_AT), 0.0, 1.0)
	return int(floorf(part * 9.0) / 9.0 * float(length)) if part < 1.0 else length


static func _linked(server: Dictionary) -> bool:
	return bool((((server.get("ports", {}) as Dictionary).get("eth0", {})) as Dictionary).get("link", false))
