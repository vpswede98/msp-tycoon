class_name KeysSlip
extends Slip
## The keys of the sheet, on one slip.


func _init(words: Dictionary) -> void:
	super(str(words["keys_title"]))
	name = "Keys"
	visible = false
	custom_minimum_size.x = 620.0
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 5)
	body.add_child(grid)
	for row: Array in words["keys"]:
		var key := Label.new()
		key.text = str(row[0])
		key.theme_type_variation = "Mono"
		key.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		grid.add_child(key)
		grid.add_child(Slip.words(str(row[1]), "Small"))
