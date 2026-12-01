extends "res://tests/test_case.gd"

const SDP := "v=0\r\no=- 123 2 IN IP4 127.0.0.1\r\ns=-\r\nt=0 0\r\na=group:BUNDLE 0\r\nm=application 9 UDP/DTLS/SCTP webrtc-datachannel\r\n"
const CANDIDATES := [["0", 0, "candidate:1 1 UDP 2122317823 192.168.0.10 50000 typ host"]]


func test_round_trip() -> void:
	var code := SignalingCode.encode(SignalingCode.Kind.INVITE, 3, SDP, CANDIDATES)
	assert_true(code.begins_with("SLT1C."))
	var data := SignalingCode.decode(SignalingCode.Kind.INVITE, code)
	assert_eq(data.id, 3)
	assert_eq(data.sdp, SDP)
	assert_eq(data.candidates, CANDIDATES)


func test_kind_must_match() -> void:
	var reply := SignalingCode.encode(SignalingCode.Kind.REPLY, 2, SDP, [])
	assert_true(SignalingCode.decode(SignalingCode.Kind.INVITE, reply).is_empty())
	assert_false(SignalingCode.decode(SignalingCode.Kind.REPLY, reply).is_empty())
	assert_eq(SignalingCode.kind_of(reply), SignalingCode.Kind.REPLY)
	assert_eq(SignalingCode.kind_of("hello"), -1)


func test_tolerates_spaces_and_line_breaks() -> void:
	var code := SignalingCode.encode(SignalingCode.Kind.REPLY, 2, SDP, CANDIDATES)
	var mangled := "  %s \n%s\r\n" % [code.substr(0, 20), code.substr(20)]
	assert_eq(SignalingCode.decode(SignalingCode.Kind.REPLY, mangled).sdp, SDP)


func test_rejects_garbage() -> void:
	for text in ["", "SLT1C.", "SLT1C.!!!notbase64", "SLT1C." + Marshalls.raw_to_base64("hello".to_utf8_buffer()), "SLT1C." + Marshalls.raw_to_base64(JSON.stringify({"id": 2}).to_utf8_buffer().compress(FileAccess.COMPRESSION_DEFLATE))]:
		assert_true(SignalingCode.decode(SignalingCode.Kind.INVITE, text).is_empty(), "rejects '%s'" % text.left(20))


func test_truncated_code_is_rejected() -> void:
	var code := SignalingCode.encode(SignalingCode.Kind.INVITE, 2, SDP, CANDIDATES)
	assert_true(SignalingCode.decode(SignalingCode.Kind.INVITE, code.left(code.length() - 10)).is_empty())


func test_code_inside_a_shared_message() -> void:
	var code := SignalingCode.encode(SignalingCode.Kind.INVITE, 4, SDP, CANDIDATES)
	var message := Share.invite_message(code)
	assert_eq(SignalingCode.kind_of(message), SignalingCode.Kind.INVITE)
	assert_eq(SignalingCode.decode(SignalingCode.Kind.INVITE, message).id, 4)
	var reply := SignalingCode.encode(SignalingCode.Kind.REPLY, 4, SDP, CANDIDATES)
	assert_eq(SignalingCode.decode(SignalingCode.Kind.REPLY, Share.reply_message(reply)).sdp, SDP)
