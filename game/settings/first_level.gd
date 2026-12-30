class_name FirstLevel
extends RefCounted
## Which graphics level a new player starts on, by the graphics card. It is a guess, and only for somebody
## without a settings file: what the player chooses always wins. A card nobody has heard of gets Medium.
## Nobody is started on Ultra.
##
## The names are the ones the drivers report, such as "NVIDIA GeForce GTX 1050 Ti" or "AMD Radeon(TM) Graphics".

const LOW := "Low"
const MEDIUM := "Medium"
const HIGH := "High"

## Longer than this for one picture on the card, in milliseconds, and the level was too much for it.
const TOO_LONG := 20.0


## `type` is what RenderingServer.get_video_adapter_type() says, `api` what get_video_adapter_api_version() says.
static func for_card(name: String, type: int = RenderingDevice.DEVICE_TYPE_OTHER, api: String = "") -> String:
	# "Radeon(TM) RX Vega 11 Graphics" becomes " RADEON RX VEGA 11 GRAPHICS ".
	var card: String = " %s " % name.to_upper().replace("(TM)", " ").replace("(R)", " ").replace("(C)", " ").replace("-", " ")
	while card.contains("  "):
		card = card.replace("  ", " ")
	if type == RenderingDevice.DEVICE_TYPE_CPU or _has(card, ["LLVMPIPE", "SWIFTSHADER", "BASIC RENDER", "SOFTPIPE", "WARP"]):
		return LOW
	if _has(card, ["NVIDIA", "GEFORCE", "QUADRO", "TITAN"]):
		return _nvidia(card)
	if _has(card, ["AMD", "ATI ", "RADEON"]):
		return _amd(card, type)
	if _has(card, ["INTEL"]):
		return _intel(card, type)
	if _has(card, ["ADRENO", "MALI", "POWERVR"]):
		return LOW
	return _unknown(type, api)


## One level down, for a card that took `card_ms` for a picture on `level`.
static func after_measuring(level: String, card_ms: float) -> String:
	var at: int = GraphicsPresets.NAMES.find(level)
	return level if card_ms <= TOO_LONG or at <= 0 else GraphicsPresets.NAMES[at - 1]


static func _unknown(type: int, api: String) -> String:
	# What shares the computer's own memory is slow, and so is a card from before 2015.
	if type in [RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, RenderingDevice.DEVICE_TYPE_VIRTUAL_GPU]:
		return LOW
	return LOW if api.begins_with("11") or api.begins_with("1.0") else MEDIUM


static func _has(card: String, words: Array[String]) -> bool:
	return words.any(func(word: String) -> bool: return card.contains(word))


## The groups of `pattern` in the name, or nothing.
static func _find(card: String, pattern: String) -> PackedStringArray:
	var found: RegExMatch = RegEx.create_from_string(pattern).search(card)
	return found.strings if found != null else PackedStringArray()


static func _nvidia(card: String) -> String:
	var laptop: bool = _has(card, ["LAPTOP", "MAX Q", "NOTEBOOK"])
	# The workshop's cards: "RTX A2000", "RTX 4000 Ada", "RTX PRO 2000", "T1000", "Quadro P620".
	var pro: PackedStringArray = _find(card, " (?:RTX A|RTX PRO |T|QUADRO [KMPT]|QUADRO RTX |QUADRO )(\\d{3,4})M? ")
	if not pro.is_empty():
		var size: int = int(pro[1])
		if card.contains("RTX"):
			return HIGH if size >= 2000 else MEDIUM
		return LOW if size < 1200 or _has(card, ["QUADRO K", "QUADRO M"]) else MEDIUM
	var rtx: PackedStringArray = _find(card, " RTX ?(\\d{4})")
	if not rtx.is_empty():
		var number: int = int(rtx[1])
		# From the first two series the 50 is a small card: 2050 and 3050.
		return MEDIUM if number % 100 <= 50 and number < 4000 and number % 1000 != 0 else HIGH
	var gtx: PackedStringArray = _find(card, " (?:GTX|GTS|GT|MX|G)? ?(\\d{3,4})(M|MX|A)? (TI|SUPER)?")
	if card.contains("TITAN"):
		return HIGH if _has(card, [" TITAN X", " TITAN V", " TITAN RTX"]) else MEDIUM
	if gtx.is_empty():
		return MEDIUM
	if not card.contains(" GTX"):
		return LOW  # GT, MX and 940M: the ones in cheap laptops
	var n: int = int(gtx[1])
	var better: bool = gtx[3] != ""
	if n >= 1600:
		return HIGH if n >= 1660 and not laptop else MEDIUM
	if n >= 1000:
		return HIGH if n >= 1070 else (MEDIUM if n >= 1060 else LOW)
	if gtx[2] != "":
		return MEDIUM if n >= 980 and n < 1000 else LOW
	if n >= 900:
		return HIGH if n == 980 and better else (MEDIUM if n >= 970 else LOW)
	return MEDIUM if n in [780, 690] else LOW


static func _amd(card: String, type: int) -> String:
	var rx: PackedStringArray = _find(card, " RX ?(\\d{3,4})(M|S)? ?(XTX|XT|GRE|LE|X|M|S)? ")
	if not rx.is_empty():
		var n: int = int(rx[1])
		if n < 1000:
			return MEDIUM if n in [470, 480, 570, 580, 590] else LOW
		# 5300 to 5500, 6300 to 6500: small cards.
		var place: int = n % 1000
		if n < 7000:
			return HIGH if place >= 600 else MEDIUM
		return HIGH
	if _has(card, ["VII"]) or (card.contains("VEGA") and _has(card, [" 56 ", " 64 ", "FRONTIER"])):
		return HIGH
	# In the newest big processors: 8060S, 8050S.
	if not _find(card, " 80[56]0S ").is_empty():
		return MEDIUM
	if type == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU or card.contains("GRAPHICS") or not _find(card, " \\d{3}M ").is_empty():
		return LOW  # beside the processor: "Radeon Graphics", "Vega 8 Graphics", "780M"
	if _has(card, [" R9 290", " R9 295", " R9 390", " R9 FURY", " R9 NANO", " PRO DUO"]):
		return MEDIUM
	if _has(card, [" R9 ", " R7 ", " R5 ", " R4 ", " R3 ", " R2 ", " HD ", " M2", " M3", " M4", " M5", " 5"]):
		return LOW
	return MEDIUM


static func _intel(card: String, type: int) -> String:
	var arc: PackedStringArray = _find(card, " ARC (?:PRO )?([AB])(\\d{2,3})(M)? ")
	if not arc.is_empty():
		var n: int = int(arc[2])
		if n < 100:
			return MEDIUM  # the workshop's: A40, B50, B60
		return HIGH if n >= 570 and arc[3] == "" else (MEDIUM if n >= 350 else LOW)
	if _has(card, ["ARC", "HD GRAPHICS", "IRIS", "GRAPHICS"]) or type == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU:
		return LOW
	return MEDIUM
