class_name Kept
extends RefCounted
## What is worked out once and then handed out again for as long as it would come out the same.
##
## Everybody gets the same one, so nobody may change it. It is locked all the way in: whoever tries gets an error at once, instead of a wrong
## answer in somebody else's hands later. Whoever wants to change it takes a copy, and duplicate(true) gives one without a lock.


static func locked(value: Variant) -> Variant:
	if value is Dictionary and not (value as Dictionary).is_read_only():
		for inside: Variant in (value as Dictionary).values():
			locked(inside)
		(value as Dictionary).make_read_only()
	elif value is Array and not (value as Array).is_read_only():
		for inside: Variant in value as Array:
			locked(inside)
		(value as Array).make_read_only()
	return value
