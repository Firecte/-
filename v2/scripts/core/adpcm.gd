class_name Adpcm
extends RefCounted
## 2.17 음성 대화용 IMA ADPCM(4비트). 16kHz 한 소리 줄을 64kbps 남짓으로 줄인다.
## 묶음 하나: [예측값 하위, 예측값 상위, 단계 번호, 0] + 표본 두 개당 1바이트(아래 4비트가 먼저).
## 묶음마다 처음 상태를 담으므로 하나를 잃어도 다음 묶음은 바로 풀린다.

const STEPS := [
	7, 8, 9, 10, 11, 12, 13, 14, 16, 17, 19, 21, 23, 25, 28, 31, 34, 37, 41, 45, 50, 55, 60, 66, 73, 80, 88, 97,
	107, 118, 130, 143, 157, 173, 190, 209, 230, 253, 279, 307, 337, 371, 408, 449, 494, 544, 598, 658, 724, 796,
	876, 963, 1060, 1166, 1282, 1411, 1552, 1707, 1878, 2066, 2272, 2499, 2749, 3024, 3327, 3660, 4026, 4428, 4871,
	5358, 5894, 6484, 7132, 7845, 8630, 9493, 10442, 11487, 12635, 13899, 15289, 16818, 18500, 20350, 22385, 24623,
	27086, 29794, 32767]
const INDEX := [-1, -1, -1, -1, 2, 4, 6, 8, -1, -1, -1, -1, 2, 4, 6, 8]
const HEADER := 4


## 부호 있는 16비트 표본들(-32768 ~ 32767)을 묶음 하나로. state = [예측값, 단계 번호] (이어서 쓴다)
static func encode(samples: PackedInt32Array, state: Array) -> PackedByteArray:
	var pred: int = state[0]
	var idx: int = state[1]
	var n := samples.size()
	var out := PackedByteArray()
	out.resize(HEADER + (n + 1) / 2)
	var p16 := pred & 0xFFFF
	out[0] = p16 & 0xFF
	out[1] = (p16 >> 8) & 0xFF
	out[2] = idx
	out[3] = 0
	var byte := 0
	for i in n:
		var step: int = STEPS[idx]
		var diff: int = samples[i] - pred
		var code := 0
		if diff < 0:
			code = 8
			diff = -diff
		var delta := step >> 3
		if diff >= step:
			code |= 4
			diff -= step
			delta += step
		step >>= 1
		if diff >= step:
			code |= 2
			diff -= step
			delta += step
		step >>= 1
		if diff >= step:
			code |= 1
			delta += step
		if code & 8:
			pred -= delta
		else:
			pred += delta
		pred = clampi(pred, -32768, 32767)
		idx = clampi(idx + INDEX[code], 0, 88)
		if i % 2 == 0:
			byte = code
		else:
			out[HEADER + i / 2] = byte | (code << 4)
	if n % 2 == 1:
		out[HEADER + n / 2] = byte
	state[0] = pred
	state[1] = idx
	return out


## 묶음 하나를 표본들로(count: 표본 수. 홀수 개였으면 마지막 반 바이트를 버린다)
static func decode(data: PackedByteArray, count: int = -1) -> PackedInt32Array:
	var out := PackedInt32Array()
	if data.size() < HEADER:
		return out
	var pred := data[0] | (data[1] << 8)
	if pred >= 32768:
		pred -= 65536
	var idx := clampi(data[2], 0, 88)
	var n := (data.size() - HEADER) * 2
	if count >= 0:
		n = mini(n, count)
	out.resize(n)
	for i in n:
		var b: int = data[HEADER + i / 2]
		var code := (b & 0x0F) if i % 2 == 0 else (b >> 4)
		var step: int = STEPS[idx]
		var delta := step >> 3
		if code & 4:
			delta += step
		if code & 2:
			delta += step >> 1
		if code & 1:
			delta += step >> 2
		if code & 8:
			pred -= delta
		else:
			pred += delta
		pred = clampi(pred, -32768, 32767)
		idx = clampi(idx + INDEX[code], 0, 88)
		out[i] = pred
	return out
