extends "res://tests/test_case.gd"


func test_round_trip() -> void:
	for address in ["192.168.0.10", "10.0.0.1", "172.16.5.200", "0.0.0.0", "255.255.255.255"]:
		var code := RoomCode.encode(address)
		assert_eq(code.length(), 9, "formatted length for %s" % address)
		assert_eq(RoomCode.decode(code), address)


func test_accepts_lowercase_and_missing_separator() -> void:
	var code := RoomCode.encode("192.168.1.37")
	assert_eq(RoomCode.decode(code.to_lower().replace("-", "")), "192.168.1.37")
	assert_eq(RoomCode.decode(" %s " % code.insert(2, " ")), "192.168.1.37")


func test_fixes_ambiguous_letters() -> void:
	assert_eq(RoomCode.normalize("o1-il"), "0111")


func test_rejects_typos() -> void:
	var code := RoomCode.normalize(RoomCode.encode("192.168.1.37"))
	var rejected := 0
	for i in code.length():
		var digit := RoomCode.ALPHABET.find(code[i])
		var typo := code.substr(0, i) + RoomCode.ALPHABET[(digit + 1) % 32] + code.substr(i + 1)
		if not RoomCode.is_valid(typo):
			rejected += 1
	assert_eq(rejected, code.length(), "every single-character typo is detected")


func test_rejects_wrong_length_and_characters() -> void:
	assert_false(RoomCode.is_valid(""))
	assert_false(RoomCode.is_valid("ABCD-123"))
	assert_false(RoomCode.is_valid("ABCD-12345"))
	assert_false(RoomCode.is_valid("ABCD-12U4"))


func test_private_range_preference() -> void:
	assert_eq(RoomCode._private_range_rank("192.168.0.2"), 3)
	assert_eq(RoomCode._private_range_rank("10.1.2.3"), 2)
	assert_eq(RoomCode._private_range_rank("172.20.0.1"), 1)
	assert_eq(RoomCode._private_range_rank("172.32.0.1"), 0)
	assert_eq(RoomCode._private_range_rank("127.0.0.1"), 0)
	assert_eq(RoomCode._private_range_rank("fe80::1"), 0)
