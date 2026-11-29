extends "res://src/sky/art_boss.gd"
## 스카이 그림 층: 배경 · 지형 · 사막 · 지상 유닛.

# ==================== 배경 ====================

## 바다. 세로 그라데이션은 띠를 겹쳐 만든다 — 반투명을 겹치면 경계가 보인다.
static func sea(ci: CanvasItem, rect: Rect2, scroll: float) -> void:
	var bands := 14
	for i in bands:
		var t0 := float(i) / bands
		ci.draw_rect(Rect2(rect.position.x, rect.position.y + rect.size.y * t0,
				rect.size.x, rect.size.y / bands + 1.0),
				SaP.SEA_TOP.lerp(SaP.SEA_BOT, t0), true)
	var h := rect.size.y
	for i in 34:
		var y := fposmod(i * 31.0 + scroll, h + 60.0) - 30.0
		var x := fposmod(i * 137.0, rect.size.x - 50.0) + 12.0
		var len := 14.0 + fposmod(i * 53.0, 26.0)
		ci.draw_line(rect.position + Vector2(x, y), rect.position + Vector2(x + len, y),
				SaP.a(SaP.FOAM, 0.13), 1.4, true)


## **타일은 촘촘해야 지형으로 보인다.** 32px 로 두면 384 폭에 12칸뿐이라
## 그냥 큰 사각형이 깔린 것처럼 보인다. 12px 면 32칸이라 해안선이 선으로 읽힌다.
## 이 값을 바꾸면 아래 `scale` 도 같은 비율로 바꿔야 덩어리 크기가 유지된다.
const TILE := 12.0

## 라운드마다 타일 네 종. cut 이 값 잡음을 나누는 문턱.
## **배경은 조용해야 한다.** 탄이 흰색·옥색이라 바닥이 밝으면 통째로 묻힌다.
## 그래서 네 종류가 다 어둡고, 서로의 차이도 크지 않다 — 구조만 읽히면 충분하다.
## `scale` 이 작을수록 덩어리가 커진다. 0.3 근처면 자잘해져서 섬이 아니라 잡음으로 보인다.
const LAND := {
	sea = {seed = 11, scale = 0.058, cut = [0.60, 0.705, 0.775],
		col = [Color8(9, 20, 35), Color8(14, 32, 52), Color8(62, 58, 40), Color8(34, 50, 31)]},
	shore = {seed = 23, scale = 0.064, cut = [0.38, 0.58, 0.745],
		col = [Color8(48, 43, 30), Color8(60, 54, 37), Color8(43, 46, 30), Color8(40, 38, 36)]},
	city = {seed = 37, scale = 0.071, cut = [0.40, 0.58, 0.735],
		col = [Color8(15, 16, 24), Color8(20, 22, 32), Color8(23, 32, 28), Color8(31, 34, 47)]},
	steel = {seed = 53, scale = 0.062, cut = [0.40, 0.60, 0.78],
		col = [Color8(23, 25, 31), Color8(30, 33, 40), Color8(37, 41, 50), Color8(48, 41, 30)]},
	desert = {seed = 67, scale = 0.082, cut = [0.40, 0.60, 0.775],
		col = [Color8(45, 40, 28), Color8(56, 50, 34), Color8(49, 48, 31), Color8(40, 37, 33)]},
}

static var _rows := {}


static func _hash2(x: int, y: int, sd: int) -> float:
	var n := x * 374761393 + y * 668265263 + sd * 1274126177
	n = (n ^ (n >> 13)) * 1274126177
	return float((n ^ (n >> 16)) & 0xFFFF) / 65535.0


## 값 잡음. 타일마다 난수를 뽑으면 소금후추가 되어 덩어리가 안 생긴다 —
## 성긴 격자점에 해시를 뿌리고 사이를 부드럽게 이어야 땅처럼 보인다.
static func _noise(fx: float, fy: float, sd: int) -> float:
	var x0 := floori(fx)
	var y0 := floori(fy)
	var tx := fx - x0
	var ty := fy - y0
	tx = tx * tx * (3.0 - 2.0 * tx)
	ty = ty * ty * (3.0 - 2.0 * ty)
	var a := lerpf(_hash2(x0, y0, sd), _hash2(x0 + 1, y0, sd), tx)
	var b := lerpf(_hash2(x0, y0 + 1, sd), _hash2(x0 + 1, y0 + 1, sd), tx)
	return lerpf(a, b, ty)


## 한 줄(절대 행 번호)의 타일 종류. 스크롤이 느려 대부분 다시 쓰이므로 캐시한다.
static func _row(kind: String, gy: int, cols: int) -> PackedByteArray:
	var key := "%s|%d|%d" % [kind, gy, cols]
	if _rows.has(key):
		return _rows[key]
	var L: Dictionary = LAND[kind]
	var out := PackedByteArray()
	out.resize(cols)
	for cx in cols:
		var v := _noise(cx * L.scale, gy * L.scale, L.seed)
		v = v * 0.82 + _noise(cx * L.scale * 2.8, gy * L.scale * 2.8, L.seed + 7) * 0.18
		var ti := 0
		for c in L.cut:
			if v > c:
				ti += 1
		out[cx] = ti
	if _rows.size() > 2400:
		_rows.clear()
	_rows[key] = out
	return out


static func terrain(ci: CanvasItem, kind: String, w: float, h: float, scroll: float,
		t: float) -> void:
	if _terrain_tex(ci, kind, w, h, scroll):
		return
	if kind == "cloud":
		_sky(ci, w, h, scroll, t)
		return
	if kind == "desert":
		_desert(ci, w, h, scroll, t)
		return

	var L: Dictionary = LAND[kind]
	var cols := int(ceil(w / TILE)) + 1
	var row0 := floori(-scroll / TILE)
	var nrows := int(ceil(h / TILE)) + 2
	# **같은 종류가 이어지는 구간은 한 번에 그린다.** 타일 하나씩 그리면 한 프레임에
	# 이천 번을 호출하게 되고, 이 게임에서 프레임을 먹는 건 GDScript→엔진 호출 횟수다.
	var prev := _row(kind, row0 - 1, cols)
	for ry in nrows:
		var gy := row0 + ry
		var py := gy * TILE + scroll
		var cur := _row(kind, gy, cols)
		var cx := 0
		while cx < cols:
			var ti := cur[cx]
			var run := 1
			while cx + run < cols and cur[cx + run] == ti:
				run += 1
			var px := cx * TILE
			var col: Color = L.col[ti]
			ci.draw_rect(Rect2(px, py, TILE * run + 1.0, TILE + 1.0), col, true)
			# **경계에만** 빛과 그늘 — 여기서 두께가 생긴다
			var e := 0
			while e < run:
				var up := prev[cx + e]
				if up != ti:
					var wlen := 1
					while e + wlen < run and prev[cx + e + wlen] == up:
						wlen += 1
					ci.draw_rect(Rect2(px + e * TILE, py, TILE * wlen + 1.0, 1.6),
							col.lightened(0.36) if up < ti else col.darkened(0.48), true)
					e += wlen
				else:
					e += 1
			if cx > 0:
				ci.draw_rect(Rect2(px, py, 1.6, TILE + 1.0),
						col.lightened(0.22) if cur[cx - 1] < ti else col.darkened(0.35), true)
			cx += run
		prev = cur
	_detail(ci, kind, w, h, scroll, t, cols, row0, nrows)


## 그림 바닥. 한 칸이 192(논리 폭 384 에 두 칸)라 화면 전체가 열몇 번 호출로 끝난다.
##
## AI 타일은 "이어지게" 라고 시켜도 가장자리가 안 맞는다. 그래서 **칸마다 좌우 · 상하를 번갈아
## 뒤집는다** — 이웃한 두 칸의 맞닿은 변이 항상 같은 픽셀이라 이음매가 사라진다.
## 바닥은 조용해야 하므로(탄이 묻힌다) 어둡게 눌러 깐다.
const GROUND_CELL := 192.0
const GROUND_DIM := {sea = 0.62, shore = 0.5, cloud = 0.6, desert = 0.44, city = 0.62,
		steel = 0.6}


static func _terrain_tex(ci: CanvasItem, kind: String, w: float, h: float,
		scroll: float) -> bool:
	var tx := img("sky_tile_" + kind)
	if tx == null:
		return false
	var S := GROUND_CELL
	var d: float = GROUND_DIM.get(kind, 0.6)
	var mod := Color(d, d, d * 1.05)
	var row0 := floori(-scroll / S)
	var cols := int(ceil(w / S))
	var rows := int(ceil(h / S)) + 1
	for ry in rows:
		var gy := row0 + ry
		var y := gy * S + scroll
		for cx in cols:
			var fx := cx % 2 == 1
			var fy := posmod(gy, 2) == 1
			# 뒤집기는 UV 로 — 크기가 음수인 사각형은 엔진이 조용히 안 그린다
			var u0 := 1.0 if fx else 0.0
			var v0 := 1.0 if fy else 0.0
			var x := cx * S
			ci.draw_primitive(PackedVector2Array([Vector2(x, y), Vector2(x + S, y),
					Vector2(x + S, y + S), Vector2(x, y + S)]), PackedColorArray([mod, mod, mod, mod]),
					PackedVector2Array([Vector2(u0, v0), Vector2(1.0 - u0, v0),
					Vector2(1.0 - u0, 1.0 - v0), Vector2(u0, 1.0 - v0)]), tx)
	return true


## 지형마다 얹히는 것 — 파도 마루, 길, 건물 지붕, 판 이음매.
## 타일만으로는 "무엇이 있는 곳"인지가 안 읽힌다.
##
## **타일이 촘촘해지면 잔무늬 확률도 같이 낮춰야 한다.** 타일당 하나씩 찍으면
## 화면에 수백 개가 깔려서 지형이 아니라 노이즈가 된다.
static func _detail(ci: CanvasItem, kind: String, w: float, h: float, scroll: float,
		t: float, cols: int, row0: int, nrows: int) -> void:
	match kind:
		"sea":
			# 물 타일 위에만 잔물결. 육지 위에 물결이 뜨면 바로 가짜로 보인다.
			for ry in nrows:
				var gy := row0 + ry
				var cur := _row(kind, gy, cols)
				for cx in cols:
					if cur[cx] > 1 or _hash2(cx, gy, 5) < 0.962:
						continue
					var px := cx * TILE
					var py := gy * TILE + scroll + TILE * 0.5
					ci.draw_line(Vector2(px, py), Vector2(px + 13.0, py),
							SaP.a(SaP.FOAM, 0.20), 1.4, true)
		"shore":
			# 세로로 난 길 — 이어져 있어야 길로 읽힌다
			var rx := w * 0.5 + sin(scroll * 0.0016) * w * 0.22
			ci.draw_rect(Rect2(rx - 26, 0, 52, h), Color8(52, 48, 41), true)
			ci.draw_rect(Rect2(rx - 27, 0, 2, h), Color8(88, 82, 68), true)
			ci.draw_rect(Rect2(rx + 25, 0, 2, h), Color8(34, 31, 26), true)
			var dy := fposmod(scroll, 44.0)
			while dy < h:
				ci.draw_rect(Rect2(rx - 1.5, dy, 3, 18), SaP.a(Color8(190, 178, 132), 0.45), true)
				dy += 44.0
		"desert":
			# 사구 능선 — 길게 누운 호가 있어야 모래로 읽힌다
			for i in 14:
				var y := fposmod(i * 82.0 + scroll * 0.9, h + 200.0) - 100.0
				ci.draw_arc(Vector2(fposmod(i * 197.0, w + 120.0) - 60.0, y + 46.0), 96.0,
						PI * 1.14, PI * 1.86, 20, SaP.a(Color8(146, 128, 88), 0.13), 2.6, true)
			for ry in nrows:
				var gy := row0 + ry
				var cur := _row(kind, gy, cols)
				for cx in cols:
					if cur[cx] != 3 or _hash2(cx, gy, 43) < 0.86:
						continue
					var px := cx * TILE + 6.0
					var py := gy * TILE + scroll + 6.0
					cel_now(ci, [[px - 7, py + 4], [px - 4, py - 5], [px + 4, py - 6],
							[px + 7, py + 4]], Color8(58, 53, 45), 1.0)
		"city":
			for ry in nrows:
				var gy := row0 + ry
				var cur := _row(kind, gy, cols)
				var above := _row(kind, gy - 1, cols)
				for cx in cols:
					if cur[cx] != 3:
						continue
					var px := cx * TILE
					var py := gy * TILE + scroll
					if above[cx] != 3:
						# 덩어리의 북쪽 면만 밝게 — 이것만으로 건물에 높이가 생긴다
						ci.draw_rect(Rect2(px, py - 3.0, TILE + 1.0, 4.0),
								Color8(78, 86, 112), true)
					if _hash2(cx, gy, 13) > 0.80:
						ci.draw_rect(Rect2(px + 3.0, py + 4.0, 5, 4),
								SaP.a(SaP.GOLD, 0.22 + 0.5 * _hash2(cx, gy, 17)), true)
		_:
			# 강철 — 넉 줄마다 판 이음매, 드문드문 리벳, 그리고 흐르는 도관
			for ry in nrows:
				var gy := row0 + ry
				if gy % 4 == 0:
					var py := gy * TILE + scroll
					ci.draw_line(Vector2(0, py), Vector2(w, py),
							SaP.a(Color8(14, 16, 21), 0.55), 1.6)
				for cx in cols:
					if _hash2(cx, gy, 29) < 0.965:
						continue
					ci.draw_circle(Vector2(cx * TILE + 4.0, gy * TILE + scroll + 4.0), 1.2,
							SaP.a(Color8(150, 158, 178), 0.35))
			for i in 3:
				var lx := w * (i + 0.5) / 3.0 - 3.0
				ci.draw_rect(Rect2(lx, 0, 6, h), Color8(52, 40, 24), true)
				var gy2 := fposmod(scroll * 1.9 + i * 220.0, h + 220.0) - 110.0
				SaG2.glow(ci, Vector2(lx + 3.0, gy2), 34.0, Color8(255, 140, 70), 0.22)
				ci.draw_rect(Rect2(lx, gy2 - 22, 6, 44), SaP.a(Color8(255, 150, 80), 0.55), true)


## 구름 위 — 두 층으로 흘려 깊이를 낸다. 아래층은 크고 느리고 어둡다.
static func _sky(ci: CanvasItem, w: float, h: float, scroll: float, t: float) -> void:
	_band(ci, w, h, Color8(38, 62, 102), Color8(14, 26, 44))
	for layer in 2:
		var k := 1.0 if layer == 0 else 1.9
		var rr := 74.0 if layer == 0 else 44.0
		var col := Color8(52, 74, 112) if layer == 0 else Color8(120, 146, 184)
		for i in 9:
			var gy := fposmod(i * 118.0 + scroll * k * 0.55 + layer * 61.0, h + 320.0) - 160.0
			var gx := fposmod(i * 173.0 + layer * 89.0, w + 120.0) - 60.0
			for b in 5:
				var a := b * TAU / 5.0 + i
				var c := Vector2(gx + cos(a) * rr * 0.62, gy + sin(a) * rr * 0.34)
				ci.draw_circle(c, rr * (0.52 + 0.18 * sin(a * 2.0 + i)), col)
			# 위쪽 가장자리만 밝게 — 구름에 부피가 생긴다
			ci.draw_circle(Vector2(gx, gy - rr * 0.24), rr * 0.5, col.lightened(0.22))


static func _band(ci: CanvasItem, w: float, h: float, top: Color, bot: Color) -> void:
	var bands := 14
	for i in bands:
		var q := float(i) / bands
		ci.draw_rect(Rect2(0, h * q, w, h / bands + 1.0), top.lerp(bot, q), true)


# ==================== 지상 유닛 ====================

## 스스로 날지 않고 지형에 붙어 흘러가는 것들. **포신이 실제로 플레이어를 겨눈다** —
## 겨누는 게 보여야 "지나가기 전에 처리할지 피할지"를 고를 수 있다.
## 거치 유닛이 **무엇 위에 얹혀 있는가.** 전차가 성층권에 떠 있으면 바로 가짜로 보인다 —
## 그렇다고 그 웨이브를 통째로 빼면 하늘 라운드 둘만 조용해져서 난이도 검산이 깨진다.
## 그래서 **받침만 지형에 맞게 바꾼다** — 바다는 부선, 하늘은 부유 포대.
static func _mount(ci: CanvasItem, c: Vector2, base: String, t: float) -> void:
	match base:
		"land":
			# **접지 그림자.** 속도가 맞아도 그림자가 없으면 배경 위에 떠 보인다.
			# 빛은 셀 셰이딩과 같은 왼쪽 위에서 오므로 그림자는 오른쪽 아래로 눕는다.
			SaG2.fill_fan(ci, SaG2.ellipse_pts(c + Vector2(6.0, 7.0), 21.0, 13.0, 14),
					Color(0.02, 0.015, 0.01, 0.34))
		"sea":
			# 배. 아래로 흘러가므로 **뱃머리가 +y**, 물살은 뒤(-y)로 남는다.
			for i in 3:
				var q := fposmod(t * 0.7 + i * 0.33, 1.0)
				ci.draw_arc(c + Vector2(0, -24.0 - q * 22.0), 15.0 + q * 16.0,
						PI * 1.18, PI * 1.82, 14, SaP.a(SaP.FOAM, 0.26 * (1.0 - q)), 2.0, true)
			cel_now(ci, [[c.x - 13, c.y - 22], [c.x + 13, c.y - 22], [c.x + 15, c.y + 6],
					[c.x + 9, c.y + 22], [c.x, c.y + 28], [c.x - 9, c.y + 22],
					[c.x - 15, c.y + 6]], Color8(56, 60, 68), 1.5)
			cel_now(ci, [[c.x - 9, c.y - 18], [c.x + 9, c.y - 18], [c.x + 10, c.y + 4],
					[c.x - 10, c.y + 4]], Color8(72, 78, 88), 1.1)
			cel_now(ci, [[c.x - 5, c.y - 16], [c.x + 5, c.y - 16], [c.x + 4, c.y - 6],
					[c.x - 4, c.y - 6]], Color8(96, 104, 116), 1.0)
			ci.draw_line(Vector2(c.x, c.y - 22), Vector2(c.x, c.y - 34),
					SaP.a(Color8(120, 128, 142), 0.8), 1.6, true)
			ci.draw_line(Vector2(c.x - 15, c.y + 4), Vector2(c.x + 15, c.y + 4),
					SaP.a(SaP.FOAM, 0.22), 1.4, true)
		"air":
			cel_now(ci, SaG2.circle_pts(c, 20.0, 12), Color8(50, 55, 66), 1.4)
			cel_now(ci, SaG2.circle_pts(c, 13.0, 10), Color8(64, 70, 84), 1.1)
			for i in 4:
				var a := i * TAU / 4.0 + PI * 0.25
				var q := c + Vector2(cos(a), sin(a)) * 19.0
				SaG2.glow(ci, q, 13.0, Color8(120, 200, 255), 0.30 + 0.16 * sin(t * 7.0 + i))
				ci.draw_circle(q, 3.4, SaP.hdr(Color8(150, 215, 255), 1.15))


static func ground_unit(ci: CanvasItem, art: String, c: Vector2, aim: float, t: float,
		base: String = "land") -> void:
	if _ground_tex(ci, art, c, aim, t, base):
		return
	_mount(ci, c, base, t)
	match art:
		"turret":
			var oct := PackedVector2Array()
			for i in 8:
				var th := i * TAU / 8.0 + PI / 8.0
				oct.append(c + Vector2(cos(th), sin(th)) * 13.5)
			cel_now(ci, oct, SaP.IRON_D, 1.2)
			var tf := Transform2D(aim - PI * 0.5, c)
			_xf_cel(ci, [[-3.6, -2], [3.6, -2], [3.0, 19], [-3.0, 19]], tf, SaP.IRON, 1.05)
			_xf_cel(ci, [[-4.6, 19], [4.6, 19], [4.2, 22.5], [-4.2, 22.5]], tf, SaP.IRON_D, 1.0)
			cel_now(ci, SaG2.circle_pts(c, 8.4, 14), SaP.IRON, 1.2)
			ci.draw_circle(c, 3.4, SaP.hdr(SaP.FOE_MARK, 1.1))
		"tank":
			for s in [-1.0, 1.0]:
				var bx: float = c.x + s * 14.0
				if base == "air":
					# 하늘에는 궤도가 없다. 같은 실루엣에 부양 포드를 단다.
					cel_now(ci, [[bx - 5.0, c.y - 13], [bx + 5.0, c.y - 13],
							[bx + 6.0, c.y + 13], [bx - 6.0, c.y + 13]], Color8(62, 68, 82), 1.2)
					SaG2.glow(ci, Vector2(bx, c.y + 12), 12.0, Color8(120, 200, 255), 0.28)
					continue
				ci.draw_rect(Rect2(bx - 5.5, c.y - 17, 11, 34), Color8(44, 50, 40), true)
				for k in 6:
					var yy := c.y - 17.0 + fposmod(k * 6.0 + t * 26.0, 34.0)
					ci.draw_line(Vector2(bx - 5.5, yy), Vector2(bx + 5.5, yy),
							SaP.a(Color8(150, 160, 130), 0.3), 2.0)
				SaG2.stroke(ci, SaG2.poly([[bx - 5.5, c.y - 17], [bx + 5.5, c.y - 17],
						[bx + 5.5, c.y + 17], [bx - 5.5, c.y + 17]]), SaP.LINE, 1.2)
			cel_now(ci, [[c.x - 12, c.y - 15], [c.x + 12, c.y - 15], [c.x + 14, c.y + 12],
					[c.x - 14, c.y + 12]], Color8(104, 114, 88), 1.4)
			var tf2 := Transform2D(aim - PI * 0.5, c)
			_xf_cel(ci, [[-8, -8], [8, -8], [7, 8], [-7, 8]], tf2, Color8(122, 132, 102), 1.3)
			_xf_cel(ci, [[-2.6, 6], [2.6, 6], [2.2, 26], [-2.2, 26]], tf2, SaP.IRON, 1.1)
			ci.draw_circle(c, 3.0, SaP.hdr(SaP.FOE_MARK, 1.1))
		_:
			# 미사일탑 — 세로로 길어 실루엣이 전차와 안 겹친다
			cel_now(ci, [[c.x - 15, c.y + 6], [c.x + 15, c.y + 6], [c.x + 12, c.y + 17],
					[c.x - 12, c.y + 17]], SaP.IRON_D, 1.3)
			cel_now(ci, [[c.x - 7, c.y - 14], [c.x + 7, c.y - 14], [c.x + 9, c.y + 8],
					[c.x - 9, c.y + 8]], Color8(96, 106, 122), 1.3)
			var tf3 := Transform2D((aim - PI * 0.5) * 0.45, c + Vector2(0, -14))
			_xf_cel(ci, [[-11, -6], [11, -6], [9, 7], [-9, 7]], tf3, Color8(120, 130, 148), 1.2)
			for s in [-1.0, 1.0]:
				_xf_cel(ci, [[s * 3.0, -6], [s * 8.0, -6], [s * 6.5, -15], [s * 4.5, -15]],
						tf3, SaP.FOE_MARK, 1.0)
			SaG2.glow(ci, c + Vector2(0, -14), 16.0, SaP.FOE_MARK, 0.2 + 0.16 * sin(t * 3.4))

## 지상 적 그림 — **몸은 가만히 있고 포만 겨눈다**(몸째 돌리면 전차 · 배가 나를 따라 도는 것처럼 보였다, 사용자 지적 11-10).
## 몸은 포를 뺀 그림(같은 구도로 다시 뽑은 것), 포는 둥근 몸통의 중심이 그림 한가운데 오게 맞춘 그림 — 그 점이 도는 축이다.
## `front` 는 그림의 앞(+1 = 아래, -1 = 위). `gun_at` 은 포 자리(몸 크기에 대한 비율, 가운데가 0).
const GROUND_TEX := {
	turret = {tex = "sky_gnd_turret_base", size = 36.0, front = 1.0, gun = "sky_gnd_cannon", gun_size = 34.0, gun_at = Vector2.ZERO},
	tank = {tex = "sky_gnd_tank_bare", size = 40.0, front = 1.0, gun = "sky_gnd_tank_gun", gun_size = 46.0, gun_at = Vector2(0, -0.03)},
	missile = {tex = "sky_gnd_missile_rack", size = 36.0, front = -1.0},
}
## 바다에서는 무엇이든 함정 한 장 — 포가 달린 배라 그대로 적이 된다.
const BOAT_TEX := {tex = "sky_gnd_boat_bare", size = 54.0, front = 1.0, gun = "sky_gnd_boat_gun", gun_size = 26.0, gun_at = Vector2(0, -0.27)}


static func _ground_tex(ci: CanvasItem, art: String, c: Vector2, aim: float, t: float,
		base: String) -> bool:
	var g: Dictionary = BOAT_TEX if base == "sea" else GROUND_TEX.get(art, GROUND_TEX.missile)
	var tx := img(g.tex)
	if tx == null:
		return false
	match base:
		"sea":
			for i in 3:
				var q := fposmod(t * 0.7 + i * 0.33, 1.0)
				ci.draw_arc(c + Vector2(0, -24.0 - q * 22.0), 15.0 + q * 16.0,
						PI * 1.18, PI * 1.82, 14, SaP.a(SaP.FOAM, 0.26 * (1.0 - q)), 2.0, true)
		"air":
			_mount(ci, c, base, t)
	quad(ci, tx, c, g.size, 0.0 if g.front > 0.0 else PI)
	var gun := img(String(g.get("gun", "")))
	if gun != null:
		quad(ci, gun, c + (g.gun_at as Vector2) * float(g.size), g.gun_size, aim - PI * 0.5)
	return true

# ==================== 사막 ====================
#
# **표면 무늬가 없으면 색면이지 지형이 아니다.** 모래는 지그재그 물결로 전체를 덮고,
# 돌 포장은 벽돌 줄눈으로 덮는다. 타일마다 무늬를 그리면 프레임당 천 번을 호출하게 되므로
# **작은 무늬 텍스처를 만들어 한 번에 깐다**(draw_texture_rect 의 tile=true).
#
# 그 위에 지물(피라미드 · 야자수 · 기둥 · 바위)을 성긴 격자에 해시로 놓는다.
# 무늬만 있고 지물이 없으면 여전히 "어디를 봐도 같은 곳"이 된다.

const CELL := 128.0
static var _tex := {}


static func _pattern(key: String) -> ImageTexture:
	if _tex.has(key):
		return _tex[key]
	var size := 24 if key == "ripple" else 12
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var wht := Color(1, 1, 1, 1)
	match key:
		"ripple":
			# 모래 물결 — 지그재그 두 줄이 엇갈려 눕는다
			for x in 24:
				var d := absi(((x + 6) % 12) - 6)
				img.set_pixel(x, 4 + d, wht)
				img.set_pixel(x, 16 + d, wht)
		_:
			# 돌 줄눈. **타일 크기(12)의 약수여야** 어느 칸에서 깔아도 줄이 맞는다.
			for x in 12:
				img.set_pixel(x, 0, wht)
			for y in 12:
				img.set_pixel(0, y, wht)
	var tex := ImageTexture.create_from_image(img)
	_tex[key] = tex
	return tex


static func _desert(ci: CanvasItem, w: float, h: float, scroll: float, t: float) -> void:
	var off := fposmod(scroll, 24.0)
	var full := Rect2(0, off - 24.0, w, h + 24.0)
	var cols := int(ceil(w / TILE)) + 1
	var row0 := floori(-scroll / TILE)
	var nrows := int(ceil(h / TILE)) + 2

	# 1) 모래 바탕과 그늘진 모래를 먼저 깔고
	ci.draw_rect(Rect2(0, 0, w, h), Color8(124, 97, 55), true)
	for ry in nrows:
		var gy := row0 + ry
		var py := gy * TILE + scroll
		var cur := _row("desert", gy, cols)
		var cx := 0
		while cx < cols:
			var ti := cur[cx]
			var run := 1
			while cx + run < cols and cur[cx + run] == ti:
				run += 1
			if ti == 1:
				ci.draw_rect(Rect2(cx * TILE, py, TILE * run + 1.0, TILE + 1.0),
						Color8(104, 80, 45), true)
			cx += run
	# 2) **물결은 모래 전체에 한 번에** — 그늘진 데만 판판하면 얼룩으로 보인다
	ci.draw_texture_rect(_pattern("ripple"), full, true, Color(1, 1, 1, 0.17))

	# 3) 그 위에 돌 포장과 바위
	for ry in nrows:
		var gy := row0 + ry
		var py := gy * TILE + scroll
		var cur := _row("desert", gy, cols)
		var above := _row("desert", gy - 1, cols)
		var cx := 0
		while cx < cols:
			var ti := cur[cx]
			var run := 1
			while cx + run < cols and cur[cx + run] == ti:
				run += 1
			if ti > 1:
				var col := Color8(146, 126, 90) if ti == 2 else Color8(112, 96, 68)
				var box := Rect2(cx * TILE, py, TILE * run + 1.0, TILE + 1.0)
				ci.draw_rect(box, col, true)
				if ti == 2:
					# **줄눈은 포장 구간에만.** 한 덩어리로 덮으면 모래 위까지 격자가 깔린다.
					ci.draw_texture_rect(_pattern("brick"), box, true, Color(0, 0, 0, 0.20))
				if above[cx] != ti:
					ci.draw_rect(Rect2(cx * TILE, py, TILE * run + 1.0, 1.6),
							col.lightened(0.30), true)
			cx += run
	_props(ci, w, h, scroll, t)


## 지물 — 성긴 격자에 해시로 놓는다. 같은 자리에는 늘 같은 것이 있어야 한다.
static func _props(ci: CanvasItem, w: float, h: float, scroll: float, t: float) -> void:
	var r0 := floori((-scroll - CELL) / CELL)
	var rn := int(ceil(h / CELL)) + 2
	var ccols := int(ceil(w / CELL)) + 1
	for ry in rn:
		var gy := r0 + ry
		for cx in ccols:
			var pick := _hash2(cx, gy, 71)
			if pick < 0.42:
				continue
			var c := Vector2(cx * CELL + _hash2(cx, gy, 73) * (CELL - 40.0) + 20.0,
					gy * CELL + scroll + _hash2(cx, gy, 79) * (CELL - 40.0) + 20.0)
			if c.y < -110.0 or c.y > h + 110.0:
				continue
			if pick > 0.965:
				_pyramid(ci, c)
			elif pick > 0.86:
				_ruin(ci, c)
			elif pick > 0.66:
				_palm(ci, c, _hash2(cx, gy, 83))
			else:
				_rocks(ci, c, _hash2(cx, gy, 89))


## 피라미드 — 계단식 단과 어두운 입구. 사막에서 제일 큰 지물이다.
## 지형 장식 그림(sky_deco_*) — 바닥과 같이 어둡게 눌러 얹는다(밝으면 탄이 묻힌다). 자리마다 해시로 돌린다
static func _deco(ci: CanvasItem, name: String, c: Vector2, size: float, k: float) -> bool:
	var tx := img(name)
	if tx == null:
		return false
	quad(ci, tx, c, size, k * TAU, Color(0.62, 0.6, 0.58))
	return true


static func _pyramid(ci: CanvasItem, c: Vector2) -> void:
	if _deco(ci, "sky_deco_pyramid", c, 96.0, 0.0):
		return
	var wd := 78.0
	for i in 7:
		var k := 1.0 - i / 7.0
		var y := c.y + 40.0 - i * 11.0
		var hw := wd * k
		ci.draw_rect(Rect2(c.x - hw, y - 11.0, hw * 2.0, 11.5), Color8(150, 106, 58), true)
		ci.draw_rect(Rect2(c.x - hw, y - 11.0, hw * 2.0, 2.0), Color8(178, 132, 76), true)
		ci.draw_rect(Rect2(c.x - hw, y - 1.5, hw * 2.0, 1.5), Color8(104, 70, 36), true)
	ci.draw_rect(Rect2(c.x - 10.0, c.y + 26.0, 20.0, 16.0), Color8(38, 26, 18), true)
	ci.draw_rect(Rect2(c.x - 3.0, c.y - 44.0, 6.0, 84.0), SaP.a(Color8(196, 150, 92), 0.25), true)


static func _ruin(ci: CanvasItem, c: Vector2) -> void:
	if _deco(ci, "sky_deco_ruin", c, 70.0, _hash2(int(c.x), int(c.y), 91)):
		return
	for i in 3:
		var x := c.x + (i - 1) * 17.0
		var hgt := 20.0 + _hash2(int(x), int(c.y), 97) * 12.0
		ci.draw_rect(Rect2(x - 6.0, c.y - hgt * 0.5, 12.0, hgt), Color8(132, 116, 84), true)
		ci.draw_rect(Rect2(x - 8.0, c.y - hgt * 0.5 - 4.0, 16.0, 5.0), Color8(158, 140, 102), true)
		ci.draw_rect(Rect2(x - 8.0, c.y + hgt * 0.5 - 1.0, 16.0, 4.0), Color8(96, 82, 58), true)


static func _palm(ci: CanvasItem, c: Vector2, k: float) -> void:
	if _deco(ci, "sky_deco_palm", c, 52.0, k):
		return
	var n := 2 if k > 0.55 else 1
	for i in n:
		var p := c + Vector2((i - (n - 1) * 0.5) * 26.0, (i % 2) * 12.0)
		ci.draw_rect(Rect2(p.x - 2.5, p.y - 4.0, 5.0, 14.0), Color8(96, 70, 40), true)
		for b in 6:
			var a := b * TAU / 6.0 + k * 2.0
			var tip := p + Vector2(cos(a) * 15.0, sin(a) * 9.0 - 6.0)
			SaG2.fill_fan(ci, PackedVector2Array([p + Vector2(-3, -6), p + Vector2(3, -6),
					tip + Vector2(0, 3), tip]), Color8(58, 104, 52))
		ci.draw_circle(p + Vector2(0, -6), 4.0, Color8(76, 128, 62))


static func _rocks(ci: CanvasItem, c: Vector2, k: float) -> void:
	if _deco(ci, "sky_deco_rocks", c, 48.0, k):
		return
	var n := 2 + int(k * 3.0)
	for i in n:
		var q := c + Vector2((_hash2(i, int(c.y), 101) - 0.5) * 44.0,
				(_hash2(i, int(c.x), 103) - 0.5) * 30.0)
		var rr := 4.0 + _hash2(i, int(c.x + c.y), 107) * 5.0
		SaG2.fill_fan(ci, PackedVector2Array([q + Vector2(-rr, rr * 0.4),
				q + Vector2(-rr * 0.5, -rr), q + Vector2(rr * 0.6, -rr * 0.8),
				q + Vector2(rr, rr * 0.5)]), Color8(120, 100, 70))
		ci.draw_rect(Rect2(q.x - rr, q.y + rr * 0.2, rr * 2.0, 2.0),
				SaP.a(Color8(70, 58, 40), 0.5), true)
