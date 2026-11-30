class_name PlayerNames
## Rules for the players of a local match: how many, and their names.

const MIN_PLAYERS := 2
const MAX_PLAYERS := 10
const MAX_NAME_LENGTH := 16


## Name used when the player leaves the field empty (index starts at 0).
static func default_name(index: int) -> String:
	return "Jogador %d" % (index + 1)


## Trims each typed name and replaces empty ones with the default name.
static func resolve(typed_names: Array[String]) -> Array[String]:
	var names: Array[String] = []
	for i in typed_names.size():
		var name := typed_names[i].strip_edges()
		names.append(name if not name.is_empty() else default_name(i))
	return names


## Indices of the names that are repeated, ignoring letter case.
static func duplicate_indices(names: Array[String]) -> Array[int]:
	var indices_by_key := {}
	for i in names.size():
		var key := names[i].to_lower()
		if not indices_by_key.has(key):
			indices_by_key[key] = []
		indices_by_key[key].append(i)

	var duplicates: Array[int] = []
	for indices: Array in indices_by_key.values():
		if indices.size() > 1:
			duplicates.append_array(indices)
	duplicates.sort()
	return duplicates
