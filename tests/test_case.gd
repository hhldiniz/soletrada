extends RefCounted
## Base class for unit tests. Test files extend this script and define
## methods whose names start with "test_"; each runs on a fresh instance.

var failures := PackedStringArray()


func assert_true(condition: bool, message := "") -> void:
	if not condition:
		failures.append("expected true%s" % _suffix(message))


func assert_false(condition: bool, message := "") -> void:
	if condition:
		failures.append("expected false%s" % _suffix(message))


func assert_eq(actual: Variant, expected: Variant, message := "") -> void:
	if not _equal(actual, expected):
		failures.append("expected %s, got %s%s" % [var_to_str(expected), var_to_str(actual), _suffix(message)])


## Compares arrays by content, so typed and untyped arrays can be compared.
func _equal(a: Variant, b: Variant) -> bool:
	if a is Array and b is Array:
		if a.size() != b.size():
			return false
		for i in a.size():
			if not _equal(a[i], b[i]):
				return false
		return true
	return typeof(a) == typeof(b) and a == b


func _suffix(message: String) -> String:
	return "" if message.is_empty() else " (%s)" % message
