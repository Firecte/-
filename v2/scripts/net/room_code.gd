class_name RoomCode
extends RefCounted
## 2.15 온라인 방 코드.
##
## 코드는 헷갈리는 글자(0/O, 1/I/L, 2/Z, 5/S, 8/B, 6/G)를 뺀 8글자이고, 보여 줄 때는 HK4M-7TRW처럼 4-4로 나눈다.
## 코드에서 공개 중계의 주제(topic)와 암호 키를 만든다. 중계에는 암호문만 오가므로
## 코드를 모르는 사람은 방의 주소를 읽거나 가짜 말을 끼워 넣을 수 없다(AES-256-CBC + HMAC-SHA256).

const ALPHABET := "ACDEFHJKMNPRTUVWXY3479"
const LENGTH := 8
const MAGIC := [0x45, 0x47, 2]  # "EG", 형식 2
const MAX_SEALED := 4096


static func generate() -> String:
	var bytes := Crypto.new().generate_random_bytes(LENGTH)
	var out := ""
	for b in bytes:
		out += ALPHABET[b % ALPHABET.length()]
	return out


## 사람이 적은 코드(소문자, 빈칸, 하이픈 가능)를 정리한다. 올바르지 않으면 ""
static func parse(text: String) -> String:
	var out := ""
	for ch in text.to_upper():
		if ch == " " or ch == "-" or ch == "\t":
			continue
		if ALPHABET.find(ch) < 0:
			return ""
		out += ch
	return out if out.length() == LENGTH else ""


static func display(code: String) -> String:
	if code.length() != LENGTH:
		return code
	return code.substr(0, 4) + "-" + code.substr(4)


static func _sha256(text: String) -> PackedByteArray:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(text.to_utf8_buffer())
	return h.finish()


## 중계에서 이 방의 말이 오가는 주제. 코드 자체는 드러나지 않는다.
static func topic(code: String) -> String:
	return "embergrove/r2/" + _sha256("ember-grove room|" + code).hex_encode().substr(0, 32)


static func _enc_key(code: String) -> PackedByteArray:
	return _sha256("ember-grove enc|" + code)


static func _mac_key(code: String) -> PackedByteArray:
	return _sha256("ember-grove mac|" + code)


## 사전을 코드로 잠근다: MAGIC | iv(16) | 암호문 | mac(32)
static func seal(code: String, data: Dictionary) -> PackedByteArray:
	var plain := JSON.stringify(data).to_utf8_buffer()
	var pad := 16 - plain.size() % 16
	for i in pad:
		plain.append(pad)
	var iv := Crypto.new().generate_random_bytes(16)
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_ENCRYPT, _enc_key(code), iv)
	var ct := aes.update(plain)
	aes.finish()
	var body := iv + ct
	var mac := Crypto.new().hmac_digest(HashingContext.HASH_SHA256, _mac_key(code), body)
	var out := PackedByteArray(MAGIC)
	out.append_array(body)
	out.append_array(mac)
	return out


## 잠긴 말을 연다. 코드가 다르거나 망가졌으면 null
static func open(code: String, sealed: PackedByteArray) -> Variant:
	var n := sealed.size()
	if n > MAX_SEALED or n < 3 + 16 + 16 + 32 or (n - 3 - 16 - 32) % 16 != 0:
		return null
	for i in 3:
		if sealed[i] != MAGIC[i]:
			return null
	var body := sealed.slice(3, n - 32)
	var mac := sealed.slice(n - 32)
	var want := Crypto.new().hmac_digest(HashingContext.HASH_SHA256, _mac_key(code), body)
	if not Crypto.new().constant_time_compare(mac, want):
		return null
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_DECRYPT, _enc_key(code), body.slice(0, 16))
	var plain := aes.update(body.slice(16))
	aes.finish()
	if plain.is_empty():
		return null
	var pad := plain[plain.size() - 1]
	if pad < 1 or pad > 16 or pad > plain.size():
		return null
	var parsed = JSON.parse_string(plain.slice(0, plain.size() - pad).get_string_from_utf8())
	return parsed if parsed is Dictionary else null
