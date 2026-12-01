class_name SignalingCode
## Text codes that two devices exchange by hand (e.g. through a chat app) to
## open a WebRTC connection: the host's invite carries its offer and the
## guest's reply carries the answer, each with its network candidates.
##
## The data is JSON, compressed (deflate), preceded by a short checksum and
## base64-encoded, behind a prefix that tells invites and replies apart:
## "SLT1C." and "SLT1R.". The checksum rejects mistyped or cut-off codes
## before they reach the decompressor.

enum Kind { INVITE, REPLY }

const PREFIXES := { Kind.INVITE: "SLT1C.", Kind.REPLY: "SLT1R." }
## Generous limit for the decompressed data, to reject garbage quickly.
const MAX_DATA_SIZE := 64 * 1024
const CHECKSUM_SIZE := 4


## peer_id: the guest's id in the room. candidates: [[media, index, name], ...]
static func encode(kind: Kind, peer_id: int, sdp: String, candidates: Array) -> String:
	var data := JSON.stringify({ "id": peer_id, "sdp": sdp, "candidates": candidates })
	var compressed := data.to_utf8_buffer().compress(FileAccess.COMPRESSION_DEFLATE)
	return PREFIXES[kind] + Marshalls.raw_to_base64(_checksum(compressed) + compressed)


## Returns { "id", "sdp", "candidates" }, or an empty Dictionary if the text
## doesn't contain a valid code of that kind. The code may come after other
## text (e.g. a whole shared message pasted at once), and spaces and line
## breaks are ignored, since chat apps sometimes add them to long text.
static func decode(kind: Kind, code: String) -> Dictionary:
	var clean := _without_whitespace(code)
	var start := clean.find(PREFIXES[kind])
	if start < 0:
		return {}
	var text := clean.substr(start + PREFIXES[kind].length())
	if not _is_base64(text):
		return {}
	var bytes := Marshalls.base64_to_raw(text)
	if bytes.size() <= CHECKSUM_SIZE:
		return {}
	var compressed := bytes.slice(CHECKSUM_SIZE)
	if bytes.slice(0, CHECKSUM_SIZE) != _checksum(compressed):
		return {}
	var raw := compressed.decompress_dynamic(MAX_DATA_SIZE, FileAccess.COMPRESSION_DEFLATE)
	var data: Variant = JSON.parse_string(raw.get_string_from_utf8()) if not raw.is_empty() else null
	if not (data is Dictionary and data.get("id") is float and data.get("sdp") is String and data.get("candidates") is Array):
		return {}
	var candidates := []
	for candidate: Variant in data.candidates:
		if not (candidate is Array and candidate.size() == 3):
			return {}
		# JSON numbers come back as floats.
		candidates.append([str(candidate[0]), int(candidate[1]), str(candidate[2])])
	return { "id": int(data.id), "sdp": data.sdp, "candidates": candidates }


## Which kind of code the text looks like, or -1. Used to explain mistakes,
## like pasting an invite where a reply is expected.
static func kind_of(code: String) -> int:
	var clean := _without_whitespace(code)
	for kind: Kind in PREFIXES:
		if clean.contains(PREFIXES[kind]):
			return kind
	return -1


static func _without_whitespace(text: String) -> String:
	return "".join(text.split(" ", false)).replace("\n", "").replace("\r", "").replace("\t", "")


static func _checksum(bytes: PackedByteArray) -> PackedByteArray:
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(bytes)
	return hashing.finish().slice(0, CHECKSUM_SIZE)


static func _is_base64(text: String) -> bool:
	if text.is_empty() or text.length() % 4 != 0:
		return false
	var regex := RegEx.create_from_string("^[A-Za-z0-9+/]+={0,2}$")
	return regex.search(text) != null
