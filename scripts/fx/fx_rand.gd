class_name FxRand
extends RefCounted




const N: = 5000
const SEED: = 3749729837
static var _t: = PackedFloat32Array()
static var _i: = 0

static func next() -> float:
	if _t.is_empty():
		_t.resize(N)
		var x: = SEED if FxMat.rules_new else 1
		for k in N:
			x = (x * 214013 + 2531011) & 4294967295
			_t[k] = float((x >> 16) & 32767) / 32767.0
	_i += 1
	if _i >= N:
		_i = 0
	return _t[_i]

static func reset_table() -> void :
	_t = PackedFloat32Array()
	_i = 0

static func reset() -> void :
	_i = 0
