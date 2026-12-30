extends RefCounted




static func ident() -> PackedFloat64Array:
	var r: = PackedFloat64Array()
	r.resize(16)
	r[0] = 1.0
	r[5] = 1.0
	r[10] = 1.0
	r[15] = 1.0
	return r

static func zero() -> PackedFloat64Array:
	var r: = PackedFloat64Array()
	r.resize(16)
	return r

static func mul(a: PackedFloat64Array, b: PackedFloat64Array) -> PackedFloat64Array:
	var r: = PackedFloat64Array()
	r.resize(16)
	for i in 4:
		var i4: = i * 4
		var a0: = a[i4]
		var a1: = a[i4 + 1]
		var a2: = a[i4 + 2]
		var a3: = a[i4 + 3]
		r[i4] = a0 * b[0] + a1 * b[4] + a2 * b[8] + a3 * b[12]
		r[i4 + 1] = a0 * b[1] + a1 * b[5] + a2 * b[9] + a3 * b[13]
		r[i4 + 2] = a0 * b[2] + a1 * b[6] + a2 * b[10] + a3 * b[14]
		r[i4 + 3] = a0 * b[3] + a1 * b[7] + a2 * b[11] + a3 * b[15]
	return r


static func xf(v: Vector3, m: PackedFloat64Array) -> Vector3:
	return Vector3(v.x * m[0] + v.y * m[4] + v.z * m[8] + m[12], 
		v.x * m[1] + v.y * m[5] + v.z * m[9] + m[13], 
		v.x * m[2] + v.y * m[6] + v.z * m[10] + m[14])


static func xf3(v: Vector3, m: PackedFloat64Array) -> Vector3:
	return Vector3(v.x * m[0] + v.y * m[4] + v.z * m[8], 
		v.x * m[1] + v.y * m[5] + v.z * m[9], 
		v.x * m[2] + v.y * m[6] + v.z * m[10])


static func inverse(a: PackedFloat64Array) -> PackedFloat64Array:
	var t: = PackedFloat64Array()
	t.resize(32)
	for i in 4:
		for j in 8:
			t[i * 8 + j] = a[i * 4 + j] if j < 4 else (1.0 if j - 4 == i else 0.0)
	for c in 4:
		var p: = c
		for r in range(c + 1, 4):
			if absf(t[r * 8 + c]) > absf(t[p * 8 + c]):
				p = r
		if absf(t[p * 8 + c]) < 1e-300:
			return ident()
		if p != c:
			for j in 8:
				var x: = t[c * 8 + j]
				t[c * 8 + j] = t[p * 8 + j]
				t[p * 8 + j] = x
		var d: = t[c * 8 + c]
		for j in 8:
			t[c * 8 + j] /= d
		for r in 4:
			if r != c and t[r * 8 + c] != 0.0:
				var f: = t[r * 8 + c]
				for j in 8:
					t[r * 8 + j] -= f * t[c * 8 + j]
	var out: = PackedFloat64Array()
	out.resize(16)
	for i in 4:
		for j in 4:
			out[i * 4 + j] = t[i * 8 + j + 4]
	return out

static func rot_z(a: float) -> PackedFloat64Array:
	var m: = ident()
	var c: = cos(a)
	var s: = sin(a)
	m[0] = c
	m[1] = s
	m[4] = - s
	m[5] = c
	return m

static func rot_y(a: float) -> PackedFloat64Array:
	var m: = ident()
	var c: = cos(a)
	var s: = sin(a)
	m[0] = c
	m[2] = - s
	m[8] = s
	m[10] = c
	return m

static func row(m: PackedFloat64Array, i: int) -> Vector3:
	return Vector3(m[i * 4], m[i * 4 + 1], m[i * 4 + 2])

static func set_row(m: PackedFloat64Array, i: int, v: Vector3) -> void :
	m[i * 4] = v.x
	m[i * 4 + 1] = v.y
	m[i * 4 + 2] = v.z

static func from_floats(f: PackedFloat32Array) -> PackedFloat64Array:
	var r: = PackedFloat64Array()
	r.resize(16)
	for i in 16:
		r[i] = f[i]
	return r
