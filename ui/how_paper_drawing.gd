class_name HowPaperDrawing
extends SpringDrawing
## The paper with how we do it, as it hangs on the wall in our office: the lines in the player's hand, and at the end of each what is looked up there or left out.


static func of(mm: Vector2, its_words: Dictionary, colour: Color) -> HowPaperDrawing:
	var drawing := HowPaperDrawing.new()
	drawing.what = "how"
	drawing.words = its_words
	drawing.paper = colour
	drawing.size = mm * MM
	return drawing


func _draw_how() -> void:
	for i: int in 31:
		draw_rect(Rect2(_mm(0, 34.0 + 8.4 * float(i)), Vector2(size.x, 0.25 * MM)), Color(0.40, 0.52, 0.64, 0.30))
	_by_hand(str(words["heading"]), 18, 25, 176, 15.0, Pen.INK_BLACK, "player", 15.0)
	var y: float = 50.0
	var number: int = 1
	for line: Dictionary in words["lines"]:
		_by_hand("%d" % number, 9, y, 12, 10.5, Pen.INK_BLUE, "player", 12.6)
		y = _by_hand(str(line["text"]), 20, y, 172, 10.5, Pen.INK_BLUE, "player", 12.6)
		var how: String = str((words["how"] as Dictionary).get(line["how"], ""))
		if how != "":
			y = _by_hand(how, 30, y, 160, 9.5, Color("a8321f"), "player", 12.6)
		y += 6.0
		number += 1
	# Pushed through with a pin that was there from before.
	draw_circle(_mm(105, 7), 2.6 * MM, Color("8a2f24"))
	draw_circle(_mm(104.2, 6.2), 0.8 * MM, Color(1, 1, 1, 0.35))
