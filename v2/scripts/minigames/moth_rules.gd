class_name MothRules
extends RefCounted
## 불티나비 잡기. 해 질 녘부터 불꽃풀 주변을 나는 나비를 잠자리채로 잡는다.
## 달려서 다가가면 나비가 놀라 잘 잡히지 않는다.

const BASE_REACH := 2.4
const CONE_DEG := 28.0
const GOLDEN_CHANCE := 0.07


static func reach(net_level: int) -> float:
	return BASE_REACH * (1.4 if net_level > 0 else 1.0)


static func chance(dist: float, angle_deg: float, running: bool, net_level: int) -> float:
	var r := reach(net_level)
	if dist > r or angle_deg > CONE_DEG:
		return 0.0
	var c := 0.92 if net_level > 0 else 0.82
	c -= 0.3 * dist / r
	if running:
		c *= 0.4
	return clampf(c, 0.05, 0.95)


static func rewards(golden: bool) -> Dictionary:
	return {"spark": 1, "stone": 1} if golden else {"spark": 1}
