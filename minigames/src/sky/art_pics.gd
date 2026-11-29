extends RefCounted
## 스카이 그림 맨 아래 층: 함께 쓰는 값 · 부품 · 그림 파일(art/sky/*.png) 읽기와 그리기 도우미. 위로 art_shots → art_boss → art_land → art.gd(SaArt) 가 이어받는다.

## 프로펠러 원반의 세로 납작 비율.
##
## 진짜 위에서 내려다보면 프로펠러는 정면이 아니라 **옆면**이 보인다.
## 정원으로 그리면 코에 바퀴를 붙인 것처럼 보인다.
const PROP_K := 0.30


static func draw_parts(ci: CanvasItem, parts: Array) -> void:
	for pt in parts:
		SaG2.fill_fan(ci, pt.fill, pt.col)
		for s in pt.shade:
			SaG2.fill_fan(ci, s, SaP.SHADE)
		SaG2.stroke(ci, pt.fill, SaP.LINE, pt.lw)

# ==================== 부품 ====================

static func canopy(ci: CanvasItem, c: Vector2, rx: float, ry: float) -> void:
	var e := SaG2.ellipse_pts(c, rx, ry, 14)
	SaG2.fill_fan(ci, e, SaP.GLASS)
	SaG2.stroke(ci, e, SaP.LINE, 1.0)
	SaG2.fill_fan(ci, SaG2.ellipse_pts(c + Vector2(-rx * 0.32, -ry * 0.18),
			rx * 0.42, ry * 0.46, 10), SaP.GLASS_HI)


static func prop(ci: CanvasItem, c: Vector2, r: float, t: float, sp: float) -> void:
	var a := t * sp
	var k := PROP_K
	SaG2.fill_fan(ci, SaG2.ellipse_pts(c, r, r * k, 18), SaP.a(SaP.PROP, 0.13))
	for i in 2:
		var b := a + i * PI
		var tip := Vector2(cos(b) * r, sin(b) * r * k)
		var half := tip.length() * 0.5
		if half < 0.6:
			continue
		var dir := tip.normalized()
		var nrm := Vector2(-dir.y, dir.x) * maxf(0.85, r * 0.085)
		var mid := c + tip * 0.5
		SaG2.fill_fan(ci, PackedVector2Array([
			mid - dir * half + nrm, mid + dir * half + nrm,
			mid + dir * half - nrm, mid - dir * half - nrm]), Color(0.09, 0.13, 0.19, 0.9))
	# 원반 가장자리가 제일 촘촘해 보이는 자리. 여기가 밝아야 "돌고 있다"가 산다.
	for s in [-1.0, 1.0]:
		SaG2.fill_fan(ci, SaG2.ellipse_pts(c + Vector2(s * r * 0.86, 0),
				r * 0.16, r * k * 0.9, 8), SaP.a(SaP.PROP_TIP, 0.38))
	SaG2.fill_fan(ci, SaG2.ellipse_pts(c, maxf(1.3, r * 0.13),
			maxf(1.1, r * 0.13 * (k + 0.55)), 8), Color8(70, 88, 108))


## 제트 노즐 불꽃. 프로펠러기에는 쓰지 않는다 — 도는 프로펠러가 이미 엔진 표시이고,
## 동체 옆에 불꽃을 달면 배기가 아니라 "몸에 불이 붙은 것"으로 보인다.
static func jet_flame(ci: CanvasItem, c: Vector2, len: float, wid: float, t: float,
		seed: float, col: Color) -> void:
	var k := 0.8 + 0.2 * sin(t * 34.0 + seed * 2.1) + 0.07 * sin(t * 73.0 + seed)
	var l := len * k
	SaG2.glow(ci, c + Vector2(0, l * 0.45), maxf(wid * 2.8, l * 0.8), col, 0.42)
	SaG2.fill_fan(ci, SaG2.ellipse_pts(c + Vector2(0, l * 0.44), wid * 0.95, l * 0.54, 14),
			SaP.a(col, 0.8))
	SaG2.fill_fan(ci, SaG2.ellipse_pts(c + Vector2(0, l * 0.31), wid * 0.58, l * 0.38, 12),
			SaP.hdr(col, 1.25))
	SaG2.fill_fan(ci, SaG2.ellipse_pts(c + Vector2(0, l * 0.20), wid * 0.30, l * 0.25, 10),
			Color(1, 1, 0.92))


static func nav_turret(ci: CanvasItem, c: Vector2, r: float, ang: float, n: int,
		col: Color) -> void:
	# **자리를 직접 계산한다.** draw_set_transform 을 여기서 다시 부르면 바깥에서 걸어 둔
	# 배율·위치를 통째로 덮어써서, 축소된 보스의 포탑만 원래 크기로 튀어나온다.
	var tf := Transform2D(ang, c)
	var base := SaG2.circle_pts(c, r * 1.18, 14)
	SaG2.fill_fan(ci, base, SaP.NAVY_D)
	SaG2.stroke(ci, base, SaP.LINE, 1.2)
	for i in n:
		var bx := (i - (n - 1) * 0.5) * r * 0.66
		var bar := _xf(SaG2.poly([[bx - r * 0.21, 0], [bx + r * 0.21, 0],
				[bx + r * 0.17, r * 2.6], [bx - r * 0.17, r * 2.6]]), tf)
		SaG2.fill_fan(ci, bar, SaP.IRON)
		SaG2.stroke(ci, bar, SaP.LINE, 1.0)
	var house := _xf(SaG2.poly([[-r, -r * 0.95], [r, -r * 0.95], [r * 0.84, r * 0.8],
			[-r * 0.84, r * 0.8]]), tf)
	SaG2.fill_fan(ci, house, col)
	SaG2.stroke(ci, house, SaP.LINE, 1.25)
	SaG2.fill_fan(ci, _xf(SaG2.circle_pts(Vector2(0, -r * 0.3), r * 0.28, 8), tf), SaP.FOE_MARK)

# ==================== 그리기 ====================

static func _xf(p: PackedVector2Array, tf: Transform2D) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(p.size())
	for i in p.size():
		out[i] = tf * p[i]
	return out


static var _img := {}
## i 번 부위가 부서졌나 — `pdead` 는 비트 묶음이다(SaWorld._make_parts). 부위는 맞은 자리로 부서지므로 순서가 없다.
static func down(pdead: int, i: int) -> bool:
	return ((pdead >> i) & 1) == 1


static func img(name: String) -> Texture2D:
	if name == "":
		return null
	if not _img.has(name):
		var p := "res://art/sky/%s.png" % name
		_img[name] = load(p) if ResourceLoader.exists(p) else null
	return _img[name]


## 돌린 사각형 하나 — `draw_primitive` 는 변환을 안 바꿔서 탄 수십 발이 한 묶음으로 그려진다.
## size 는 **여백을 뺀 내용**의 긴 변(post.gd 가 8% 여백을 둔다).
static func quad(ci: CanvasItem, tx: Texture2D, c: Vector2, size: float, rot: float = 0.0,
		mod: Color = Color(1, 1, 1), wk: float = 1.0) -> void:
	if fade < 1.0:
		mod.a *= fade
	var s := size * 1.08 * 0.5
	var ax := Vector2(cos(rot), sin(rot)) * s * wk
	var ay := Vector2(-sin(rot), cos(rot)) * s
	ci.draw_primitive(PackedVector2Array([c - ax - ay, c + ax - ay, c + ax + ay, c - ax + ay]),
			PackedColorArray([mod, mod, mod, mod]),
			PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]), tx)


## 궤도 띠 그림(`sky_cheolgap_tread`)에서 사슬 한 줄만 잘라 세로로 이어 흘린다. 그림은 바닥 타일에 사슬이
## 네 줄 깔린 꼴로 나와서(AI 가 "띠 하나" 를 안 지킴) 통째로 쓰면 궤도 폭에 사슬 넷이 뭉개진다.
## 사슬 줄 자리는 그림 폭의 TREAD_SRC(시작 · 폭 비율)다 — 그림을 다시 뽑으면 여기를 맞추세요.
const TREAD_SRC := Vector2(0.355, 0.1)


static func _tread_strip(ci: CanvasItem, tx: Texture2D, x: float, y0: float, y1: float, w: float, roll: float) -> void:
	var sw := tx.get_width() * TREAD_SRC.y
	var sx := tx.get_width() * TREAD_SRC.x
	var k := w / sw
	var th := tx.get_height() * k          # 화면에서 그림 한 장의 높이(이어 붙이는 주기)
	var mod := Color(1, 1, 1, fade)
	var y := y0 - fposmod(roll, th)
	while y < y1:
		var a := maxf(y, y0)
		var b := minf(y + th, y1)
		if b > a:
			ci.draw_texture_rect_region(tx, Rect2(x - w * 0.5, a, w, b - a), Rect2(sx, (a - y) / k, sw, (b - a) / k), mod)
		y += th


## 철갑 궤도의 위아래 반 길이(판정 표의 궤도 자리 기준). 그림 속 궤도 띠에 맞췄다.
const TREAD_HALF := 54.0

static var _asp := {}


## 그림 **내용**의 가로 ÷ 세로(투명한 여백 뺀 것). 그림을 바꿔도 따라오게 처음 한 번 잰다.
static func aspect(tx: Texture2D) -> float:
	var k := tx.get_rid()
	if not _asp.has(k):
		var im := tx.get_image()
		var a := 1.0
		if im != null:
			var u := im.get_used_rect()
			if u.size.y > 0:
				a = float(u.size.x) / u.size.y
		_asp[k] = a
	return _asp[k]


## 그림 내용을 `box`(가로 × 세로, 회전 전)에 맞춰 늘려 그린다.
## **원래 비율에서 1.4배 넘게 늘리지 말 것** — 그 이상은 찌그러진 게 보인다.
## 그보다 길거나 넓은 보스가 필요하면 그림을 그 비율로 다시 뽑는다(prompts.txt).
static func quad_box(ci: CanvasItem, tx: Texture2D, c: Vector2, box: Vector2, rot: float = 0.0,
		mod: Color = Color(1, 1, 1), mirror: bool = false) -> void:
	var a := aspect(tx)
	# post.gd 는 내용의 긴 변을 정사각 한 변(여백 8% 뺀)에 맞춘다
	var size := box.y / minf(1.0, 1.0 / a)
	var wk := box.x / (size * minf(1.0, a))
	quad(ci, tx, c, size, rot, mod, -wk if mirror else wk)   # 폭이 음수면 그림이 좌우로 뒤집힌다(한 짝 그림으로 양쪽을 만들 때)


static var boss_age := 0.0          ## 보스가 자리 잡은 뒤 흐른 시간(= world 의 t - t0)
static var kick := 0.0              ## 방금 쐈으면 1 → 0.25초에 걸쳐 0
static var fade := 1.0              ## 환월이 사라지는 중 — [method quad] 가 알파에 곱한다
static var tread_roll := 0.0        ## 철갑이 굴러간 거리 — 움직일 때만 궤도가 돈다


static var fire_age := 9.0           ## 마지막 발사에서 흐른 초 — 해룡 주포가 차례로 밀리는 데 쓴다


## 보스 몸통의 자리 · 배율. **몸통은 공격에 반응하지 않는다** — 쏠 때마다 몸 전체가 부풀고 떨리고 밀리게 했더니
## "둠칫둠칫" 해서 거대한 기체의 무게감이 통째로 사라졌다(사용자 지적 11-04). 공격 모션은 **부품**이 맡는다:
## 포신 반동 · 포구 충전(_gun) · 해치와 미사일(SaRig) · 발진구 문 · 방출구 충전 순서 · 반응로 달아오름 · 강신 팔 반동.
## 몸통을 다시 움직이고 싶어지면 그건 공격 모션이 아니라 이동(SaWorld._boss_act)으로 하세요.
static func _body_xf(_key: String, pos: Vector2, sc: float, _t: float) -> Transform2D:
	return Transform2D(0.0, Vector2(sc, sc), 0.0, pos)


## 부서진 부위. **그 부위 자기 그림을 그을린 색으로 남긴다**(`part` · `rot`) — 잔해 그림 한 장을 다 같이 쓰면
## 주포가 부서졌는지 발진구가 부서졌는지 화면에서 구분이 안 됐다. 각도를 꺾어(포신이 처지고 팔이 늘어짐)
## 멈춘 것으로 읽히게 하고, 그 위에 연기 · 불씨를 얹는다. 자기 그림이 없는 부위(철갑 궤도)만 잔해 그림을 쓴다.
const WRECK_TINT := Color(0.30, 0.25, 0.22)


## 몸통 그림 속 부위가 부서졌을 때 — 그 자리를 검게 그을린다(덧붙인 부위 그림이 없는 보스: 운룡 · 강신).
## 원 하나로 덮으면 구멍처럼 보여서 크기가 다른 원 셋을 비껴 겹친다(자리는 번호 해시 — 안 떨린다).
static func _scorch(ci: CanvasItem, c: Vector2, rad: float, t: float, i: int) -> void:
	for k in 3:
		var h := fposmod(i * 1.7 + k * 2.3, TAU)
		ci.draw_circle(c + Vector2(cos(h), sin(h)) * rad * 0.35, rad * (0.75 - k * 0.15),
				Color(0.06, 0.05, 0.05, 0.62))
	_wreck(ci, c, rad * 2.2, t, i, null, 0.0, true)


static func _wreck(ci: CanvasItem, c: Vector2, size: float, t: float, i: int,
		part: Texture2D = null, rot: float = 0.0, bare: bool = false) -> void:
	SaG2.glow(ci, c, size * 0.9, Color8(200, 90, 50), 0.16 + 0.1 * sin(t * 7.0 + i * 1.3))
	if bare:
		pass    # 그을린 바탕은 부르는 쪽이 이미 칠했다(철갑 궤도) — 잔해 그림이 몸통 밖으로 삐져나왔다
	elif part != null:
		quad(ci, part, c + Vector2(size * 0.04, size * 0.06), size * 0.92, rot, WRECK_TINT)
	else:
		var w := img("sky_part_wreck")
		if w != null:
			quad(ci, w, c, size, i * 1.9)
		else:
			ci.draw_circle(c, size * 0.4, Color8(28, 26, 30))
	# 불씨 — 깜빡이며 튄다(자리는 번호 해시라 제자리에서 안 떨린다)
	for k in 3:
		var h := fposmod(i * 2.7 + k * 1.9, TAU)
		var ep := c + Vector2(cos(h), sin(h)) * size * 0.22
		var f := 0.5 + 0.5 * sin(t * (9.0 + k * 3.0) + h)
		ci.draw_circle(ep, 1.6 + 1.4 * f, Color(1.0, 0.55 + 0.3 * f, 0.2, 0.55 + 0.4 * f))
	# 연기 — 위로 피어오른다(그림이 있으면 연기 그림, 없으면 둥근 빛)
	var sm := img("sky_fx_smoke")
	for k in 2:
		var q := fposmod(t * 0.45 + k * 0.5 + i * 0.37, 1.0)
		var sp := c + Vector2(sin(q * 5.0 + i) * size * 0.12, -q * size * 0.9)
		if sm != null:
			quad(ci, sm, sp, size * (0.4 + q * 0.6), q * 2.0 + i, Color(0.35, 0.33, 0.34, 0.5 * (1.0 - q)))
		else:
			SaG2.glow(ci, sp, size * (0.3 + q * 0.4), Color8(70, 66, 68), 0.3 * (1.0 - q))


## 포 하나 — 표적을 향해 돌고(그림은 포신이 위), 쏘면 포신 반대쪽으로 밀렸다 돌아온다.
## `lim` 은 몸통 정면(아래)에서 좌우로 돌 수 있는 한계 — 함포가 제 갑판을 겨누면 이상하다.
static func _gun(ci: CanvasItem, tx: Texture2D, c: Vector2, size: float, tgt: Vector2,
		lim: float, mod: Color = Color(1, 1, 1), k: float = -1.0) -> void:
	if k < 0.0:
		k = kick
	var d := tgt - c
	var ang := clampf(wrapf(d.angle() - PI * 0.5, -PI, PI), -lim, lim) + PI * 0.5
	var dir := Vector2(cos(ang), sin(ang))
	var back := dir * (-size * 0.16 * k)
	quad(ci, tx, c + back, size, ang + PI * 0.5, mod)
	# 힘 모으기 — 쏘기 직전 포구가 달아오른다
	if SaRig.tell > 0.3:
		SaG2.glow(ci, c + dir * size * 0.55, size * 0.3 * SaRig.tell, SaP.HOT, 0.35 * SaRig.tell)
	if k > 0.0:
		# 포구 섬광 — 어디서 쐈는지가 보여야 다음 탄을 읽는다
		SaG2.glow(ci, c + dir * size * 0.55, size * 0.6 * k, SaP.HOT, 0.7 * k)
		ci.draw_circle(c + dir * size * 0.6, size * 0.08 * k + 1.0, Color(1, 0.95, 0.8, k))


static func _tex_parts(ci: CanvasItem, key: String, t: float, arg: float, pdead: int,
		tgt: Vector2) -> void:
	# 부위 자리는 **판정 표(SaD.BOSS.parts) 하나**를 그림과 판정이 같이 본다 — 보스 모양을 바꿀 때 한 곳만 고친다.
	var at: Array = SaD.BOSS[key].parts
	match key:
		"battleship":
			var gun := img("sky_part_main_gun")
			for i in at.size():
				if down(pdead, i):
					# 포신이 옆으로 꺾여 처진다
					_wreck(ci, at[i], 54.0, t, i, gun, PI + (0.6 if i % 2 == 0 else -0.6))
				elif gun != null:
					# 주포 셋이 앞에서 뒤로 차례로 쏜다 — 하나씩 밀리며 포구가 번쩍인다(한꺼번에 밀리면 한 덩어리로 보였다)
					var ki := clampf(1.0 - (fire_age - i * 0.09) / 0.22, 0.0, 1.0) if fire_age >= i * 0.09 else 0.0
					_gun(ci, gun, at[i], 56.0, tgt, 1.25, Color(1, 1, 1), ki)
		"landfort":
			# 궤도는 **그림 속 궤도**를 그대로 쓴다(양옆 바깥 띠 — 판정 표의 두 자리, 위아래로 TREAD_HALF).
			# 따로 궤도 그림을 옆에 붙였더니 "몸통 옆에 네모를 붙인" 것처럼 보였다 — 탱크로 안 읽혔다.
			# 그 위에 어두운 바퀴살 줄만 흘려 굴러가는 것처럼 보이게 한다. 부서지면 그 자리가 탄다.
			for i in 2:
				var c: Vector2 = at[i]
				var y0 := c.y - TREAD_HALF
				var y1 := c.y + TREAD_HALF
				if down(pdead, i):
					ci.draw_rect(Rect2(c.x - 11, y0, 22, y1 - y0), Color(0.05, 0.04, 0.04, 0.72), true)
					_wreck(ci, c + Vector2(0, -TREAD_HALF * 0.45), 62.0, t, i, null, 0.0, true)
					_wreck(ci, c + Vector2(0, TREAD_HALF * 0.45), 46.0, t, i + 2, null, 0.0, true)
					continue
				var tt := img("sky_cheolgap_tread")
				if tt != null:
					_tread_strip(ci, tt, c.x, y0, y1, 24.0, tread_roll * 0.6)
					continue
				var y := y0 + fposmod(tread_roll * 0.6, 11.0)
				while y < y1:
					ci.draw_line(Vector2(c.x - 10, y), Vector2(c.x + 10, y), Color(0, 0, 0, 0.32), 2.4)
					y += 11.0
			# 주포는 SaRig 의 turret(sky_cheolgap_turret — 포탑만 있는 그림)이 얹고 겨눈다. 예전 포탑 그림(sky_gnd_tank_turret)은 탱크 한 대라
			# "탱크 위에 탱크" 가 됐다.
		"carrier":
			# 발진구는 **그림 속 자리**(날개의 주황 창 · 날개 밑 포드)다 — 해치 그림을 따로 붙였더니
			# 동체 아래 허공에 떠 있었다. 살아 있으면 그 창이 맥동하고 쏠 때 번쩍, 부서지면 그 자리가 탄다.
			for i in at.size():
				var c: Vector2 = at[i]
				if down(pdead, i):
					_scorch(ci, c, 20.0, t, i)
					continue
				var pulse := 0.5 + 0.5 * sin(t * 2.4 + i * 1.3)
				SaG2.glow(ci, c, 18.0 + 12.0 * kick, SaP.HOT, 0.22 + 0.16 * pulse + 0.45 * kick)
		"disc":
			# 판정([method SaWorld._part_pos])과 **같은 식**: a = 나이 × 0.55 + i × 60°,
			# 자리 = (sin a, -cos a) × 반지름 0.85. 바깥을 보게 돌린다.
			var em := img("sky_part_emitter")
			var rr: float = SaD.BOSS.disc.r.x * 0.85
			for i in 6:
				var a := boss_age * 0.55 + i * TAU / 6.0
				var c := Vector2(sin(a), -cos(a)) * rr
				if down(pdead, i):
					# 꺼진 방출구 — 고리를 따라 돌지만 바깥을 못 보고 틀어진다
					_wreck(ci, c, 38.0, t, i, em, a + 0.7)
					continue
				# 충전 — 쏘기 전 빛이 고리를 따라 방출구를 하나씩 돌며 켜진다(0번 → 5번), 다 켜지면 일제히 쏜다
				var chase := clampf(SaRig.tell * 7.0 - i, 0.0, 1.0)
				var k := 0.25 + 0.15 * sin(t * 4.0 + i) + 0.55 * chase + 0.4 * kick
				SaG2.glow(ci, c, 22.0 + 14.0 * chase + 10.0 * kick, Color8(122, 223, 240), k)
				if chase > 0.0:
					ci.draw_circle(c, 5.0 * chase + 1.0, SaP.hdr(Color8(170, 240, 255), 1.15))
				if em != null:
					quad(ci, em, c, 38.0 * (1.0 + 0.08 * chase + 0.1 * kick), a)
			# 가운데 눈은 SaRig 의 조리개(iris)가 맡는다 — 레이저 직전에 열린다
		"robot":
			# 팔 대포는 **그림 속 팔**이다 — 팔 그림을 또 붙였더니 줄에 매단 망치처럼 몸통 아래로 늘어졌다.
			# 인간형일 때 쏘면 포구(바깥 아래)가 번쩍이고, 부서지면 어깨 아래가 탄다.
			var m := smoothstep(0.35, 0.65, clampf(arg, 0.0, 1.0))
			for i in 2:
				var c: Vector2 = at[i]
				var s := -1.0 if c.x < 0.0 else 1.0
				if down(pdead, i):
					_scorch(ci, c, 30.0, t, i)
				elif m > 0.0:
					var tip := c + Vector2(s * 24.0, 30.0)
					SaG2.glow(ci, tip, 16.0 + 18.0 * kick, SaP.HOT, (0.2 + 0.5 * kick) * m)
			SaG2.glow(ci, Vector2(0, -6), 30.0, SaP.FOE_MARK, 0.3 + 0.2 * sin(t * 3.0) + 0.3 * kick)
		"fortress":
			var gen := img("sky_part_generator")
			for i in 4:
				var c: Vector2 = at[i]
				if down(pdead, i):
					# 멈춘 발전기 — 더 안 돌고 빛이 꺼진다
					_wreck(ci, c, 46.0, t, i, gen, i * 0.7)
					continue
				# 발전기는 천천히 돌며 맥동한다 — 왼쪽 둘과 오른쪽 둘이 반대로 돈다
				var k := 0.6 + 0.4 * sin(t * 2.6 + i * 1.7)
				SaG2.glow(ci, c, 34.0, Color8(99, 231, 200), 0.38 * k)
				if gen != null:
					var dirn := -1.0 if c.x < 0.0 else 1.0
					quad(ci, gen, c, 50.0 * (0.96 + 0.06 * k), t * 0.6 * dirn)
			# 핵은 SaRig 의 성문(gate)이 맡는다 — 체력이 깎일수록 성문이 열려 드러난다


static func _smoke(ci: CanvasItem, c: Vector2, t: float, seed: float) -> void:
	for i in 5:
		var q := fposmod(t * 0.34 + i * 0.2 + seed, 1.0)
		SaG2.glow(ci, c + Vector2(sin(q * 4.0 + seed) * 11.0, -q * 54.0),
				(7.0 + q * 17.0) * 1.7, Color8(150, 162, 176), 0.2 * (1.0 - q))


## 서브기체 — **본체를 작게, 채도를 낮춰서.** 전용 드론 그림(sky_option) 한 장을 쓰면 일곱 기체의
## 서브기체가 전부 똑같아서 "내 편대" 로 안 읽혔다. 본체와 같은 채도면 본체가 다섯 대처럼 보여서
## 어느 것이 나인지 순간 헷갈린다 — 그래서 색을 뺀다(OPT_SAT).
const OPT_SAT := 0.35       ## 서브기체에 남기는 채도(1 = 본체 그대로)
const OPT_VAL := 0.88       ## 밝기도 조금 누른다
static var _dull := {}


## 채도를 뺀 사본 — 처음 한 번만 만든다. 색을 어둡게 곱하기만 하면(modulate) 채도는 그대로라 탁해 보이기만 한다.
static func _dull_tex(name: String) -> Texture2D:
	if name == "":
		return null
	if not _dull.has(name):
		var src := img(name)
		var out: Texture2D = null
		if src != null:
			var im := src.get_image()
			if im != null:
				im = im.duplicate()
				if im.is_compressed():
					im.decompress()
				im.convert(Image.FORMAT_RGBA8)
				for y in im.get_height():
					for x in im.get_width():
						var c := im.get_pixel(x, y)
						if c.a <= 0.0:
							continue
						var g := c.r * 0.3 + c.g * 0.59 + c.b * 0.11
						var d := Color(g, g, g).lerp(c, OPT_SAT) * OPT_VAL
						im.set_pixel(x, y, Color(d.r, d.g, d.b, c.a))
				out = ImageTexture.create_from_image(im)
		_dull[name] = out
	return _dull[name]
