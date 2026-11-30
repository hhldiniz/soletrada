class_name RoomCode
## Codes that friends type to join a room on the same network.
##
## A code holds the host's local IPv4 address plus a checksum, written with
## Crockford's base32 alphabet (no I, L, O or U) as "XXXX-XXXX". Since it
## contains the address, joining needs no discovery on the network.

const ALPHABET := "0123456789ABCDEFGHJKMNPQRSTVWXYZ"
const LENGTH := 8


## Encodes an IPv4 address such as "192.168.0.10".
static func encode(address: String) -> String:
	var value := _address_to_int(address)
	assert(value >= 0, "Not an IPv4 address: %s" % address)
	value = (value << 8) | _checksum(value)
	var code := ""
	for i in LENGTH:
		code = ALPHABET[value & 31] + code
		value >>= 5
	return format(code)


## Returns the address in the code, or "" if the code is not valid.
static func decode(code: String) -> String:
	var clean := normalize(code)
	if clean.length() != LENGTH:
		return ""
	var value := 0
	for character in clean:
		var digit := ALPHABET.find(character)
		if digit < 0:
			return ""
		value = (value << 5) | digit
	var address_value := value >> 8
	if _checksum(address_value) != value & 0xFF:
		return ""
	return "%d.%d.%d.%d" % [
		(address_value >> 24) & 0xFF,
		(address_value >> 16) & 0xFF,
		(address_value >> 8) & 0xFF,
		address_value & 0xFF,
	]


static func is_valid(code: String) -> bool:
	return not decode(code).is_empty()


## Uppercases and removes separators, fixing letters often typed by mistake.
static func normalize(code: String) -> String:
	var clean := code.to_upper().replace("-", "").replace(" ", "")
	return clean.replace("O", "0").replace("I", "1").replace("L", "1")


## Adds the separator in the middle ("ABCD1234" -> "ABCD-1234").
static func format(code: String) -> String:
	var clean := normalize(code)
	if clean.length() != LENGTH:
		return clean
	return "%s-%s" % [clean.left(4), clean.right(4)]


## This device's address on the local network, or "" if it isn't on one.
## Prefers the usual home network ranges.
static func find_local_address() -> String:
	var best := ""
	var best_rank := 0
	for address in IP.get_local_addresses():
		var rank := _private_range_rank(address)
		if rank > best_rank:
			best = address
			best_rank = rank
	return best


static func _private_range_rank(address: String) -> int:
	if _address_to_int(address) < 0:
		return 0
	if address.begins_with("192.168."):
		return 3
	if address.begins_with("10."):
		return 2
	var parts := address.split(".")
	if parts[0] == "172" and int(parts[1]) >= 16 and int(parts[1]) <= 31:
		return 1
	return 0


## -1 if the text isn't an IPv4 address.
static func _address_to_int(address: String) -> int:
	var parts := address.split(".")
	if parts.size() != 4:
		return -1
	var value := 0
	for part in parts:
		if not part.is_valid_int() or int(part) < 0 or int(part) > 255:
			return -1
		value = (value << 8) | int(part)
	return value


static func _checksum(value: int) -> int:
	var sum := 0x5A
	for shift in [24, 16, 8, 0]:
		sum = (sum * 31 + ((value >> shift) & 0xFF)) & 0xFF
	return sum
