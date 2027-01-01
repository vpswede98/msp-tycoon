class_name StartSettingsSheet
extends "res://ui/sheets/sheet.gd"
## The settings on the start screen, the same as in the pause menu.

var settings: SettingsPart


func _init() -> void:
	super()
	sheet_size = Vector2(700, 540)
	set_title("Settings")
	settings = SettingsPart.new(self)
	content.add_child(settings)


func open_sheet() -> void:
	settings.fill()
	super()
