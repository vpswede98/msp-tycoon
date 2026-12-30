class_name GameDate
extends RefCounted
## The calendar. The game counts whole days from day 0, which data/balance.json places
## on a real date (Monday 28 January 2008). Everything here follows the real calendar:
## leap years, month lengths and weekdays.

const BALANCE_PATH := "res://data/balance.json"
const WEEKDAYS: PackedStringArray = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
const MONTHS: PackedStringArray = ["January", "February", "March", "April", "May", "June", "July", "August",
		"September", "October", "November", "December"]
## Working days are Monday to Friday, weekday numbers 0 to 4, that are not a public holiday.
const WORKING_DAYS_A_WEEK := 5
const DAY_MINUTES := 24 * 60

static var _start_serial: int = -1
static var _holidays: Dictionary = {}
## What has been worked out already. The same day always gives the same, whichever game asks.
static var _civil_of: Dictionary[int, Array] = {}
static var _is_holiday: Dictionary[int, bool] = {}


## {"weekday": 0 (Monday) to 6, "day": 1 to 31, "month": 1 to 12, "year",
##  "weekday_name", "month_name", "text": "Monday 28 January"}
static func of(day: int) -> Dictionary:
	var serial: int = _start() + day
	var civil: Array[int] = _civil(serial)
	var weekday: int = weekday_of(day)
	return {
		"weekday": weekday, "day": civil[2], "month": civil[1], "year": civil[0],
		"weekday_name": WEEKDAYS[weekday], "month_name": MONTHS[civil[1] - 1],
		"text": "%s %d %s" % [WEEKDAYS[weekday], civil[2], MONTHS[civil[1] - 1]],
	}


## "28 January", the way a date is written in the cash book.
static func short_text(day: int) -> String:
	var civil: Array[int] = _civil(_start() + day)
	return "%d %s" % [civil[2], MONTHS[civil[1] - 1]]


## "16:10" for 970 minutes after midnight. What is past midnight is the time next morning.
static func time_text(minutes: int) -> String:
	var at: int = posmod(minutes, DAY_MINUTES)
	@warning_ignore("integer_division")
	return "%02d:%02d" % [at / 60, at % 60]


## 970 for "16:10".
static func minutes_of(time: String) -> int:
	return time.get_slice(":", 0).to_int() * 60 + time.get_slice(":", 1).to_int()


## The day it really is when an evening that began on `day` has gone on past midnight.
static func day_at(day: int, minutes: int) -> int:
	@warning_ignore("integer_division")
	return day + minutes / DAY_MINUTES


## A time on a night that began the evening before, as Firm.clock counts it: 1300 for "21:40" and 1560 for "02:00".
static func in_the_night(time: String) -> int:
	var at: int = minutes_of(time)
	@warning_ignore("integer_division")
	return at if at >= DAY_MINUTES / 2 else at + DAY_MINUTES


## 0 is Monday, 6 is Sunday.
static func weekday_of(day: int) -> int:
	# Serial 0 is 1 January 1970, a Thursday.
	return posmod(_start() + day + 3, 7)


static func is_working_day(day: int) -> bool:
	return weekday_of(day) < WORKING_DAYS_A_WEEK and not is_holiday(day)


## True on the public holidays in data/balance.json: some have a date of their own, and some
## lie a number of days after Easter Sunday.
static func is_holiday(day: int) -> bool:
	if not _is_holiday.has(day):
		_is_holiday[day] = _falls_on_a_holiday(day)
	return _is_holiday[day]


static func _falls_on_a_holiday(day: int) -> bool:
	var civil: Array[int] = _civil(_start() + day)
	if (_holidays["fixed"] as Array).has("%02d-%02d" % [civil[1], civil[2]]):
		return true
	var after: int = day - easter(civil[0])
	return (_holidays["after_easter"] as Array).any(func(days: Variant) -> bool: return int(days) == after)


## The game day of Easter Sunday in a year, by the Gregorian rule: the first Sunday after the
## first full moon of spring.
@warning_ignore("integer_division")
static func easter(year: int) -> int:
	var century: int = year / 100
	var golden: int = year % 19
	var moon: int = (19 * golden + century - century / 4 - (century - (century + 8) / 25 + 1) / 3 + 15) % 30
	var sunday: int = (32 + 2 * (century % 4) + 2 * (year % 100 / 4) - moon - year % 100 % 4) % 7
	var late: int = (golden + 11 * moon + 22 * sunday) / 451
	var place: int = moon + sunday - 7 * late + 114
	return day_of(year, place / 31, place % 31 + 1)


## This day when it is a working day, or else the first one after it.
static func working_day_from(day: int) -> int:
	return day if is_working_day(day) else add_working_days(day, 1)


## The day that lies `count` working days after `day`. The day itself is not counted.
static func add_working_days(day: int, count: int) -> int:
	var at: int = day
	var left: int = count
	while left > 0:
		at += 1
		if is_working_day(at):
			left -= 1
	return at


## The last working day before `day`.
static func working_day_before(day: int) -> int:
	var at: int = day - 1
	while not is_working_day(at):
		at -= 1
	return at


## The game day of a calendar date. Negative for dates before day 0.
static func day_of(year: int, month: int, day_of_month: int) -> int:
	return _serial(year, month, day_of_month) - _start()


static func days_in_month(year: int, month: int) -> int:
	if month == 2:
		return 29 if is_leap_year(year) else 28
	return 30 if month in [4, 6, 9, 11] else 31


static func is_leap_year(year: int) -> bool:
	return (year % 4 == 0 and year % 100 != 0) or year % 400 == 0


static func _start() -> int:
	if _start_serial < 0:
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(BALANCE_PATH))
		var start: Dictionary = {}
		if parsed is Dictionary:
			start = ((parsed as Dictionary).get("calendar", {}) as Dictionary).get("start", {}) as Dictionary
			_holidays = ((parsed as Dictionary).get("calendar", {}) as Dictionary).get("holidays", {}) as Dictionary
		if start.is_empty():
			push_error("GameDate: no calendar start in " + BALANCE_PATH)
		_start_serial = _serial(int(start.get("year", 1970)), int(start.get("month", 1)), int(start.get("day", 1)))
	return _start_serial


## Days since 1 January 1970 for a date in the Gregorian calendar.
static func _serial(year: int, month: int, day_of_month: int) -> int:
	var days: int = 0
	for y: int in range(1970, year):
		days += 366 if is_leap_year(y) else 365
	for m: int in range(1, month):
		days += days_in_month(year, m)
	return days + day_of_month - 1


## [year, month, day of month] for a count of days since 1 January 1970. It is only read.
static func _civil(serial: int) -> Array[int]:
	if not _civil_of.has(serial):
		_civil_of[serial] = Kept.locked(_count_up_to(serial))
	return _civil_of[serial]


static func _count_up_to(serial: int) -> Array[int]:
	var year: int = 1970
	var left: int = serial
	while left >= (366 if is_leap_year(year) else 365):
		left -= 366 if is_leap_year(year) else 365
		year += 1
	var month: int = 1
	while left >= days_in_month(year, month):
		left -= days_in_month(year, month)
		month += 1
	return [year, month, left + 1]
