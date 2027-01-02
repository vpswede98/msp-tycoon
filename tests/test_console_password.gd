extends "res://tests/case_console.gd"
## The password of the switch from the auction. It asks for one every time somebody comes from the outside, for as long as one stands in its settings:
## that of the old firm, or one of our own.

const OUR_WORD := "Nora 5"
const REMEMBERED := "copy running-config startup-config"


## The line about it among the settings, or "".
func line_in(h: GameHost, which: String = "show running-config") -> String:
	for line: String in type(h, [which]):
		if line.begins_with("enable secret"):
			return line
	return ""


## The black window beside the switch, with nobody in it yet.
func at_the_window(h: GameHost) -> GameHost:
	sits_down(h)
	return h


func test_it_is_mixed_up_like_on_a_real_one() -> void:
	# Made with openssl passwd -1 -salt.
	for one: Array in [["mERr", "cisco", "$1$mERr$hx5rVt7rPNoS4wqbXKX7m0"], ["a", "Siv1998", "$1$a$tqGFr2dqbm8FPjoo.g0/j."],
			["12345678", "two words and 25 letters.", "$1$12345678$1exILtpDMW0GrWsxCPhOa."], ["xY./", "x", "$1$xY./$NzFsVWGJ671/pH37kgYew1"]]:
		check(SecretWord.is_one(one[2]) and SecretWord.fits(one[1], one[2]), "'%s' opens it" % one[1])
		check(not SecretWord.fits(str(one[1]) + " ", one[2]) and not SecretWord.fits(str(one[1]).to_upper(), one[2]), "and nothing else does")
	var ours: String = SecretWord.scramble(OUR_WORD)
	check(SecretWord.is_one(ours) and SecretWord.fits(OUR_WORD, ours) and not ours.contains("Nora"), "one of our own: " + ours)
	equal(SecretWord.scramble(OUR_WORD), ours, "always the same way, so that a game can be played again")
	for text: String in ["", OUR_WORD, "$1$", "$1$abc$short", "$1$123456789$" + "a".repeat(22), "$5$abcd$" + "a".repeat(22), ours + "x", " " + ours, "$1$a:c$" + "a".repeat(22)]:
		check(not SecretWord.is_one(text) and not SecretWord.fits(OUR_WORD, text), "'%s' is none" % text)


## From > it asks each time. The line stands in what it uses and in what it starts with, until somebody takes it away.
func test_it_asks_every_time() -> void:
	var h: GameHost = at_the_window(connected())
	for time: String in ["the first time", "after disable", "after exit"]:
		equal(prompt(h), "DYGNET>", time)
		type(h, ["enable"])
		equal(prompt(h), "Password: ", time + " it asks")
		type(h, ["siv1998"])
		equal(prompt(h), "DYGNET>", time + ": a wrong one is no way in")
		type(h, ["enable", WORD])
		equal(prompt(h), "DYGNET#", time + ": in")
		type(h, ["disable" if time == "the first time" else "exit"])
		equal(box(h)["console"], "asks", "whoever has left it is out")
		if time != "the first time":
			sits_down(h)
	type(h, ["enable", WORD, REMEMBERED])
	var stands: String = line_in(h)
	check(stands.begins_with("enable secret 5 $1$") and not stands.contains(WORD), "it stands there, and not as it is typed: " + stands)
	equal(line_in(h, "show startup-config"), stands, "also in what is saved")
	type(h, ["configure terminal", "no enable secret", "end"])
	equal([line_in(h), line_in(h, "show startup-config"), box(h)["unsaved"]], ["", stands, true], "taken away here, and not there yet")
	type(h, ["disable", "enable"])
	equal(prompt(h), "DYGNET#", "it asks for nothing")
	replug(h)
	type(h, ["enable"])
	equal(prompt(h), "Password: ", "nobody saved that, so it asks again")
	type(h, [WORD, "configure terminal", "no enable secret", "no enable secret", "end", "wr"])
	replug(h)
	type(h, ["enable"])
	equal([prompt(h), line_in(h, "show startup-config"), box(h)["unsaved"]], ["DYGNET#", "", false], "and saved it is gone for good")
	refused(h.submit(OpenConsoleCommand.new(K24, WORD)), "ALREADY_SO", "there is nothing to give a password to")


func test_one_of_our_own() -> void:
	var h: GameHost = at_the_window(connected())
	type(h, ["enable", WORD, "configure terminal"])
	equal(type(h, ["enable secret " + OUR_WORD]), [] as Array[String], "taken")
	equal(prompt(h), "DYGNET(config)#", "and nobody is thrown out")
	type(h, ["end"])
	equal([line_in(h), box(h)["unsaved"]], ["enable secret 5 " + SecretWord.scramble(OUR_WORD), true], "ours stands there")
	check(not JSON.stringify(h.get_state()["devices"]).contains(OUR_WORD) and not JSON.stringify(h.to_save()["devices"]).contains(OUR_WORD), "it can be read nowhere")
	type(h, ["disable", "enable", WORD])
	equal(prompt(h), "DYGNET>", "theirs is no good now")
	type(h, ["enable", OUR_WORD])
	equal(prompt(h), "DYGNET#", "ours is")
	replug(h)
	type(h, ["enable", OUR_WORD])
	equal(prompt(h), "DYGNET>", "it was not saved, so theirs is back")
	type(h, ["enable", WORD, "conf t", "enable secret " + OUR_WORD, "do wr"])
	replug(h)
	type(h, ["enable", WORD])
	equal(prompt(h), "DYGNET>", "saved")
	type(h, ["enable", OUR_WORD])
	equal(prompt(h), "DYGNET#", "and there it is")
	# In a new game of the same save as well, whoever was in or out.
	for is_in: bool in [true, false]:
		if not is_in:
			type(h, ["disable"])
		var later: GameHost = reloaded(h)
		equal([box(later)["console"], box(later)["secret"]], ["" if is_in else "asks", SecretWord.scramble(OUR_WORD)], "loaded, in: %s" % is_in)


## What it does not take, and what it takes in a way of its own.
func test_what_can_stand_after_enable_secret() -> void:
	var h: GameHost = at_the_window(emptied())
	type(h, ["enable", "configure terminal"])
	for one: Array in [["enable secret", "% Incomplete command."], ["enable secret 5", "% Incomplete command."], ["enable secret " + "a".repeat(26), "% A password here has 1 to 25"], ["enable secret skål", "% A password here has 1 to 25"],
			["enable secret 5 cisco", "% After the 5 comes"], ["enable secret 5 $1$abcd$short", "% After the 5 comes"], ["enable secret 7 cisco", "              "], ["enable secret level 15 cisco", "% This model does not know \"level 15\" here."],
			["enable password cisco", "% This model does not know \"password\" here. Type enable secret."], ["no enable secret cisco", "              "], ["enable secret ?", "  LINE"]]:
		var said: Array[String] = type(h, [one[0]])
		check(" ".join(said).begins_with(str(one[1])) and not " ".join(said).contains("{"), "'%s': %s" % [one[0], said])
		check(not box(h).has("secret"), "'%s' gives it none" % one[0])
	for one: Array in [["enable secret cisco", "cisco"], ["enable secret 5cisco", "5cisco"], ["enable secret  two  words  ", "two  words"], ["enable secret 0 cisco", "cisco"], ["enable secret " + "a".repeat(25), "a".repeat(25)], ["enable secret 1998", "1998"],
			["enable secret 5 $1$mERr$hx5rVt7rPNoS4wqbXKX7m0", "cisco"], ["enable secret level", "level"], ["enable secret Why?", "Why?"]]:
		equal(type(h, [one[0]]), [] as Array[String], "'%s' is taken" % one[0])
		check(SecretWord.fits(one[1], str(box(h).get("secret", ""))), "'%s' makes it '%s'" % [one[0], one[1]])
		type(h, ["end", "disable", "enable", one[1]])
		equal(prompt(h), "K24#", "'%s' opens it" % one[1])
		type(h, ["configure terminal"])
	for word: String in ["", " x", "x ", "a\tb", "a\nb"]:
		check(not Console.is_password(word), "'%s' is none" % word)
	refused(h.submit(SetSecretCommand.new(K24, " x")), "BAD_SECRET", "a blank before it", "word")
	refused(h.submit(SetSecretCommand.new(K24, "cisco", true)), "BAD_SECRET", "scrambled, and it is not", "word")


## The button takes away any password. It is the only way for somebody who has forgotten their own, and the switch says so.
func test_the_button_empties_it() -> void:
	var h: GameHost = at_the_window(connected())
	var closed: String = str(h.submit(SetNameCommand.new(K24, GIVEN))["text"])
	check(not closed.contains("you've forgotten"), "nobody has forgotten theirs: " + closed)
	type(h, ["enable", WORD, "configure terminal", "enable secret " + OUR_WORD, "do write", "end", "exit"])
	closed = str(h.submit(SetNameCommand.new(K24, GIVEN))["text"])
	check(closed.contains("forgotten") and closed.contains("button"), "ours can be: " + closed)
	does(h, EmptyDeviceCommand.new(K24))
	equal([box(h)["console"], box(h).has("secret"), box(h)["startup"]], ["", false, {}], "nothing is left of it")
	sits_down(h)
	type(h, ["enable"])
	equal([prompt(h), line_in(h)], ["K24#", ""], "in")


## A game from when a password that had been given once was never asked for again.
func test_a_save_from_before() -> void:
	var was_in: Dictionary = _without_words(opened_up())
	var h: GameHost = host()
	check(h.load_save(was_in), "somebody who was in")
	equal([box(h)["console"], box(h).has("secret"), box(h)["unsaved"], box(h)["called"]], ["", false, false, "DYGNET"], "stays in, and there is no password")
	replug(at_the_window(h))
	type(h, ["enable"])
	equal(prompt(h), "DYGNET#", "nor after the plug has been out")
	equal(box(reloaded(h))["console"], "", "nor in the next save")
	h = host()
	check(h.load_save(_without_words(connected())), "somebody who was not")
	equal([box(h)["console"], box(h).has("secret")], ["locked", false], "is not, and nothing is told")
	sits_down(h)
	type(h, ["enable", WORD])
	equal(prompt(h), "DYGNET#", "with their password one comes in")
	type(h, ["disable", "enable"])
	equal(prompt(h), "Password: ", "and is asked again")
	check(not JSON.stringify(emptied().to_save()["devices"]).contains("secret"), "and one that has none writes nothing of it")


func _without_words(h: GameHost) -> Dictionary:
	var data: Dictionary = JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary
	for its: Dictionary in [data["devices"][K24], data["devices"][K24]["kept"]]:
		its.erase("secret")
		its.erase("let_in")
	return data
