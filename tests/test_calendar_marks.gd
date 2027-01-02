extends "res://tests/case_office.gd"
## What somebody has said the date of stands in its square on the wall, and the sentence under the month can be read out.


func _day(year: int, month: int, day: int) -> int:
	return CalendarSheet.day_number(year, month, day) - CalendarSheet.first_day_number()


func test_a_date_is_written_in_its_square() -> void:
	var at: int = _day(2009, 1, 13)
	var notes: Dictionary = CalendarSheet.notes_of({"day": at - 3, "rest": {"marks": [{"day": at, "mark": "Sippbacken"}]}})
	check((notes.get(at, PackedStringArray()) as PackedStringArray).has("Sippbacken"), str(notes))


func test_the_sentence_needs_no_verb() -> void:
	var said: String = CalendarSheet._going_home({"day": 20, "text": "Tuesday 13 January", "known": true, "why": "those who have read the note in the window"}, 10)
	equal(said.strip_edges(), "Tuesday 13 January: those who have read the note in the window.", "the sentence")


func test_a_mail_from_last_autumn_is_left_alone() -> void:
	var mails: Array = [{"id": "a", "day": 200, "unread": false}, {"id": "b", "day": 254, "unread": true}]
	equal(str(FirmMail.waiting(mails, 260).get("id", "")), "b", "six days old")
	equal(FirmMail.waiting(mails, 345), {}, "three months old")


func test_a_step_that_was_just_done_has_no_mark() -> void:
	equal(GuideSpring.targets({"place": {"at": OutWork.OFFICE}, "firm": {"spring": {"letters": {"homes": {"read": true, "answer": ""}, "shop": {"read": true, "answer": ""}}, "stage": "letters"}}}, "spring_read"), {"kind": "none"}, "no mark")
