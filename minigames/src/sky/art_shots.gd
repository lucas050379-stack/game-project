extends "res://src/sky/art_pics.gd"
## 스카이 그림 층: 탄 · 이펙트 · 봄 6종.

# ==================== 탄 ====================

## 아군 탄. **판정은 `st`, 생김새는 `vfx`** — 둘을 나눠야 모양을 손볼 때 밸런스가 안 흔들린다.
##
## 여섯 기체가 서로 다른 형태를 가져야 화면에서 무엇을 타고 있는지 읽힌다.
## 색만 다르면 탄이 수십 개 깔린 순간 전부 같은 알갱이로 보인다.
static func bullet_ally(ci: CanvasItem, b: Dictionary) -> void:
	var col: Color = b.col
	match b.st:
		"wave":
			_v_moon(ci, b, col)
		"homing":
			if _neo(ci, "homing", int(b.get("lv", 0)), b.pos, b.vel.normalized(), 30.0, b.pos.x):
				return
			SaG2.glow(ci, b.pos, 10.0, col, 0.5)
			var dir: Vector2 = b.vel.normalized()
			ci.draw_line(b.pos - dir * 5.4, b.pos + dir * 5.4, Color(1, 1, 1), 3.2, true)
		"beam":
			if b.vfx == "cannon":
				_v_cannon(ci, b, col)
			else:
				_v_lance(ci, b, col)
		"missile":
			# 유도탄과 달리 **꼬리를 길게 남긴다.** 버튼으로 낸 것이 화면에서 따로 읽혀야
			# 눌렀는지 안 눌렀는지를 알 수 있다.
			#
			# **`fill_fan` 을 쓰지 않는다.** 스핏파이어 만렙은 미사일이 화면에 마흔 발까지
			# 깔리는데, `fill_fan`(= `canvas_item_add_triangle_array`)은 호출마다 그리기
			# 명령이 따로 생겨 **배칭이 그만큼 끊긴다.** 몸통도 굵은 선 한 줄로 낸다.
			#
			# 지금 이 그림을 쓰는 것은 스킬 「미사일 폭우」 뿐이다. `vfx` 분기는 미사일 층이
			# 있던 시절의 흔적이라 기본값만 탄다.
			var dir: Vector2 = b.vel.normalized()
			if _neo(ci, "missile", int(b.get("lv", 0)), b.pos, dir, 34.0, b.pos.x):
				return
			var mt := _shot_frame("sky_bul_missile", col, b.pos.x)
			if mt != null:
				ci.draw_line(b.pos - dir * 8.0, b.pos - dir * 24.0, SaP.a(col, 0.25), 4.0, true)
				quad(ci, mt, b.pos, 28.0, dir.angle() + PI * 0.5)   # 그림은 머리가 위
				return
			var ln := 7.0
			var wd := 3.4
			var tail := 20.0
			match b.vfx:
				"lance":
					ln = 12.0
					wd = 2.6
					tail = 26.0
				"heavy":
					ln = 6.0
					wd = 6.0
					tail = 14.0
				"split":
					ln = 6.0
					wd = 3.0
					tail = 15.0
				"ring":
					ln = 6.5
					wd = 4.2
					tail = 17.0
			ci.draw_line(b.pos - dir * 4.0, b.pos - dir * tail, SaP.a(col, 0.30), wd * 1.2, true)
			ci.draw_line(b.pos - dir * 4.0, b.pos - dir * (tail * 0.55),
					SaP.a(SaP.HOT, 0.55), wd * 0.7, true)
			SaG2.glow(ci, b.pos, 7.0 + wd * 0.5, col, 0.38)
			ci.draw_line(b.pos - dir * 4.4, b.pos + dir * ln, Color(1, 1, 1), wd, true)
			if b.vfx == "ring":
				# 터지면 고리가 나온다는 것을 미리 알린다.
				ci.draw_arc(b.pos, 6.5, 0.0, TAU, 12, SaP.a(SaP.hdr(col, 1.3), 0.55), 1.4, true)
		"spark":
			# 스킬 탄 — 가늘고 길게. 본 사격과 겹쳐 보이면 스킬을 쓴 티가 안 난다.
			var dir2: Vector2 = b.vel.normalized()
			SaG2.glow(ci, b.pos, 13.0, col, 0.55)
			ci.draw_line(b.pos - dir2 * 13.0, b.pos + dir2 * 7.0, SaP.a(SaP.hdr(col, 1.3), 0.8),
					3.6, true)
			ci.draw_line(b.pos - dir2 * 8.0, b.pos + dir2 * 5.0, Color(1, 1, 1, 0.95), 1.5, true)
		_:
			_v_shot(ci, b, col, b.st == "spread")


## 작은 탄 여섯 종. **둥근 것은 `draw_circle`, 곧은 것은 `draw_line`** 으로 그린다 —
## 화면에 수십 개가 깔리므로 `fill_fan` 은 호출마다 그리기 명령이 생겨 배칭이 끊긴다.
## `sub` 는 서브기체가 쏜 것. 본체 탄보다 한 치수 작게 그려 누가 쏜 것인지 읽히게 한다.
static func _v_shot(ci: CanvasItem, b: Dictionary, col: Color, sub: bool = false) -> void:
	var p: Vector2 = b.pos
	var d: Vector2 = b.vel.normalized() if b.vel != Vector2.ZERO else Vector2.UP
	var n := Vector2(-d.y, d.x)
	var k := 0.74 if sub else 1.0
	var hi := SaP.hdr(col, 1.3)
	# 그림 탄 — 흰 빛 한 장에 기체 색을 입힌다. 번개(bolt)는 꺾인 모양이 곧 정체라 벡터로 둔다.
	var st: Dictionary = SHOT_TEX.get(b.vfx, {})
	if not st.is_empty():
		if _neo(ci, String(b.vfx), int(b.get("lv", 0)) - (1 if sub else 0), p, d, float(st.neo), p.x):
			return
		var tx := _shot_frame(st.tex, col, p.x)
		if tx != null:
			quad(ci, tx, p, float(st.size) * k, d.angle() + PI * 0.5)
			return
	match b.vfx:
		"laser":
			# 가늘고 긴 광선. 흰 심이 들어 있어 굵기가 아니라 길이로 읽힌다.
			SaG2.glow(ci, p, 8.0 * k, col, 0.34)
			ci.draw_line(p - d * 8.0 * k, p + d * 8.0 * k, SaP.a(hi, 0.62), 3.4 * k, true)
			ci.draw_line(p - d * 6.0 * k, p + d * 7.0 * k, Color(1, 1, 1), 1.5 * k, true)
		"bolt":
			# 지그재그 번개 조각. 곧은 선뿐인 화면에서 혼자 꺾여 있어 눈에 갈린다.
			SaG2.glow(ci, p, 8.0 * k, col, 0.4)
			var a := p - d * 7.0 * k
			var m := p + n * 2.8 * k
			var z := p + d * 7.0 * k
			ci.draw_line(a, m, SaP.a(hi, 0.85), 2.4 * k, true)
			ci.draw_line(m, z, Color(1, 1, 1, 0.95), 2.0 * k, true)
		"cannon":
			# 플라즈마 덩어리. 굵고 짧아서 "무겁다" 가 읽힌다.
			SaG2.glow(ci, p, 11.0 * k, SaP.HOT, 0.45)
			ci.draw_circle(p, 3.6 * k, SaP.hdr(col, 1.15))
			ci.draw_circle(p, 1.8 * k, Color(1, 1, 1))
		"dart":
			# 날개 달린 다트. 유도가 축인 기체라 앞이 뾰족한 것이 맞다.
			# **날개는 선 한 줄로 낸다** — 이 기체는 화면에 탄이 제일 많이 깔려서
			# (본 사격 6발 × 짧은 주기 = 예순 발 넘게) 마리당 한 겹이 그대로 배가 된다.
			SaG2.glow(ci, p, 8.5 * k, col, 0.4)
			ci.draw_line(p - d * 5.0 * k, p + d * 7.0 * k, SaP.a(hi, 0.9), 2.4 * k, true)
			ci.draw_line(p - (d * 4.0 + n * 3.0) * k, p - (d * 4.0 - n * 3.0) * k,
					SaP.a(col, 0.7), 1.5 * k, true)
		"star":
			# 네 갈래 반짝임. 편대라 화면에 제일 많이 깔리므로 알갱이가 아니라 무늬로 둔다.
			SaG2.glow(ci, p, 9.0 * k, col, 0.42)
			ci.draw_line(p - d * 7.0 * k, p + d * 7.0 * k, Color(1, 1, 1, 0.95), 1.7 * k, true)
			ci.draw_line(p - n * 4.2 * k, p + n * 4.2 * k, SaP.a(hi, 0.8), 1.7 * k, true)
		"needle":
			# 가늘고 긴 기관포탄. 미사일이 굵으니 본 사격은 반대로 가늘어야 둘이 갈린다.
			SaG2.glow(ci, p, 7.0 * k, col, 0.36)
			ci.draw_line(p - d * 9.0 * k, p + d * 9.0 * k, SaP.a(hi, 0.75), 2.2 * k, true)
			ci.draw_line(p - d * 6.0 * k, p + d * 8.0 * k, Color(1, 1, 1), 1.1 * k, true)
		"moon":
			# 작은 반달. 큰 파동 고리와 결이 같아 한 기체의 것으로 묶여 보인다.
			var ang := d.angle()
			SaG2.glow(ci, p, 8.0 * k, col, 0.38)
			ci.draw_arc(p, 4.4 * k, ang - 1.15, ang + 1.15, 12, SaP.a(hi, 0.9), 2.8 * k, true)
			ci.draw_arc(p, 4.4 * k, ang - 0.7, ang + 0.7, 8, Color(1, 1, 1, 0.9), 1.4 * k, true)
		_:
			SaG2.glow(ci, p, 9.0 * k, col, 0.45)
			ci.draw_circle(p, 2.6 * k, Color(1, 1, 1))


## 본 사격 그림. 크기는 벡터 탄의 길이에 맞췄다(그림은 빛 번짐까지 포함이라 조금 더 크게).
## `turn` 은 그림이 "앞이 위" 를 안 지킨 만큼 — 다트는 화살촉이 아래, 초승달은 볼록한 쪽이 왼쪽 아래였다.
## 커세어 플라즈마(cannon)는 빼고 벡터로 둔다 — "굵은 덩어리" 를 시켰는데 가는 선이 와서 탄으로 안 읽혔다.
const SHOT_TEX := {
	laser = {tex = "sky_bul_laser", size = 30.0, neo = 46.0},
	needle = {tex = "sky_bul_needle", size = 22.0, neo = 30.0},
	cannon = {tex = "sky_bul_cannon", size = 26.0, neo = 40.0},
	dart = {tex = "sky_bul_dart", size = 22.0, neo = 40.0},
	star = {tex = "sky_bul_star", size = 20.0, neo = 34.0},
	moon = {tex = "sky_bul_moon", size = 24.0, neo = 36.0},
}


## 그림 기둥 — 세로로 이어 붙는 기둥 조각 네 칸(<이름>_0..3)을 x 를 가운데로 y_bottom 에서 y_top 까지 깐다. 칸을 초당 열여섯 번 바꾸고 위로 흘려보낸다.
## 폭은 width, 조각 높이는 그림 비율대로. 그림이 없으면 false.
static func _beam_tex(ci: CanvasItem, name: String, x: float, y_bottom: float, y_top: float, width: float) -> bool:
	var ms := Time.get_ticks_msec()
	var tx := img("%s_%d" % [name, (ms / 60) % 4])
	if tx == null:
		return false
	var ts := tx.get_size()
	var th := width * ts.y / ts.x
	var y := y_bottom + th - fposmod(ms * 0.5, th)   # 아래에서 한 조각 여유를 두고 시작해 위로 흐른다
	while y > y_top:
		var y0 := maxf(y - th, y_top)
		var y1 := minf(y, y_bottom)
		if y1 > y0:
			ci.draw_texture_rect_region(tx, Rect2(x - width * 0.5, y0, width, y1 - y0),
					Rect2(0, (y0 - (y - th)) / th * ts.y, ts.x, (y1 - y0) / th * ts.y))
		y -= th
	return true


## 네온 탄(sky_neo_<종류>_<단계 0~5>) — **파워 단계마다 다른 그림**: 작고 약한 것에서 크고 화려한 것으로 자란다(사용자가 고른 본보기, 11-10).
## 그림은 기체 색으로 뽑아 색을 안 돌린다. 가장 큰 단계의 긴 변이 128px 이고 작은 단계는 그 비율대로 작다 — size 는 가장 큰 단계의 화면 크기.
## 살짝 숨 쉰다(크기 ±6%, 탄마다 박자가 다르다). 그림이 없으면 false — 부른 쪽이 예전 그림을 쓴다.
static func _neo(ci: CanvasItem, kind: String, lv: int, p: Vector2, dir: Vector2, size: float, seed_x: float) -> bool:
	var tx := img("sky_neo_%s_%d" % [kind, clampi(lv, 0, 5)])
	if tx == null:
		return false
	var pulse := 1.0 + 0.06 * sin(Time.get_ticks_msec() * 0.018 + seed_x)
	quad(ci, tx, p, size * sqrt(tx.get_width() / 128.0) * pulse, dir.angle() + PI * 0.5)   # 제곱근 — 첫 단계가 너무 작아지지 않게
	return true
static var _hue := {}


## 탄 그림의 지금 칸 — 종류마다 네 칸(<이름>_0..3: 빛이 숨 쉬고 불꽃이 떤다)을 초당 열네 칸으로 돌린다. 탄마다 시작 칸이 달라 한꺼번에 깜빡이지 않는다.
## 네 칸 그림이 없으면 한 장짜리(<이름>)를 쓴다.
static func _shot_frame(name: String, col: Color, seed_x: float) -> Texture2D:
	var tx := _hue_tex("%s_%d" % [name, (Time.get_ticks_msec() / 70 + int(seed_x)) % 4], col)
	return tx if tx != null else _hue_tex(name, col)


## 탄 그림을 기체 색으로 — **색상(hue)만 돌린다.** 그림은 주황 불빛(흰 심 → 노랑 → 주황 빛 번짐)으로 뽑았고, 채도가 있는 칸의 색상을 기체 색 쪽으로 옮긴다.
## 흰 심과 회색 금속은 그대로 남아 옛 오락실 슈팅의 탄처럼 심이 밝고 가장자리가 물든다(흰 그림에 색을 곱하던 때는 한 가지 색 덩어리였다, 11-10).
static func _hue_tex(name: String, col: Color) -> Texture2D:
	var key := name + col.to_html(false)
	if not _hue.has(key):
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
						if c.a <= 0.0 or c.s < 0.18:
							continue
						# 주황(0.07) 이 기체 색이 되게. 노란 심(0.14)은 그만큼 옆 색으로 간다
						var d := Color.from_hsv(fposmod(c.h - 0.07 + col.h, 1.0), minf(1.0, c.s * (0.55 + 0.6 * col.s)), c.v)
						im.set_pixel(x, y, Color(d.r, d.g, d.b, c.a))
				out = ImageTexture.create_from_image(im)
		_hue[key] = out
	return _hue[key]


## 관통 빔 — **레이저.** 흰 심 + 바깥 광채. 하야부사와 「관통 창」이 쓴다.
static func _v_lance(ci: CanvasItem, b: Dictionary, col: Color) -> void:
	# **이어진 광선 기둥**(11-10 사용자: "뚝뚝 끊긴 막대가 어색하다 — 오락실 슈팅의 레이저처럼"). 탄 하나가 길어서 앞뒤 탄과 겹치고,
	# 탄마다 둥근 빛을 두지 않는다(구슬 꿴 것처럼 보였다). 바깥 번짐 · 색 기둥 · 흰 심 세 겹, 폭은 y 에 따라 가늘게 떨린다.
	var p: Vector2 = b.pos
	var w: float = b.wd * (1.0 + 0.12 * sin(p.y * 0.11))
	var top := p + Vector2(0, -40.0)
	var bot := p + Vector2(0, 40.0)
	ci.draw_line(top, bot, SaP.a(col, 0.14), w * 1.9, true)
	ci.draw_line(top, bot, SaP.a(SaP.hdr(col, 1.25), 0.9), w * 0.8, true)
	ci.draw_line(top, bot, Color(1, 1, 1, 0.95), maxf(1.4, w * 0.34), true)


## **에너지포** — 커세어의 굵은 기둥. 기둥을 타고 흐르는 고리 두 개가 "쏟아지는 중"을 낸다.
## 그냥 굵은 막대로 두면 폭이 7 → 23px 로 자라도 세진 것이 안 읽힌다.
static func _v_cannon(ci: CanvasItem, b: Dictionary, col: Color) -> void:
	var p: Vector2 = b.pos
	var w: float = b.wd
	# 그림 기둥(sky_beam_plasma) — 마디를 위아래로 넉넉히 늘여 앞뒤 마디와 겹치게 해서 한 줄기로 잇는다(예전엔 흰 막대가 뚝뚝 떨어져 있었다)
	if _beam_tex(ci, "sky_beam_plasma", p.x, p.y + 46.0, p.y - 46.0, maxf(18.0, w * 2.4)):
		return
	SaG2.glow(ci, p, w * 2.6, SaP.HOT, 0.5)
	ci.draw_line(p + Vector2(0, -21.0), p + Vector2(0, 21.0),
			SaP.a(SaP.hdr(col, 1.1), 0.5), w, true)
	ci.draw_line(p + Vector2(0, -18.0), p + Vector2(0, 18.0),
			SaP.a(SaP.hdr(SaP.HOT, 1.15), 0.72), w * 0.58, true)
	ci.draw_line(p + Vector2(0, -15.0), p + Vector2(0, 15.0), Color(1, 1, 1),
			maxf(1.6, w * 0.24), true)
	# 위상은 탄의 y 로 낸다 — 시간을 넘겨받지 않아도 기둥마다 어긋나서 흐르는 것으로 보인다.
	var ph: float = fposmod(p.y * 0.06, 1.0)
	for i in 2:
		var yy: float = p.y - 18.0 + fposmod(ph + i * 0.5, 1.0) * 36.0
		ci.draw_arc(Vector2(p.x, yy), w * 0.62, 0.0, TAU, 14, Color(1, 1, 1, 0.42), 1.6, true)


## **반달 파동** — 신덴. 나아가는 쪽 호만 굵게 그리고 옆으로 갈수록 얇아진다.
##
## 예전에는 원 두 겹이라 "고리"였지 파동으로 안 보였다. 다만 판정은 여전히 `wd` 크기의
## 상자이므로 **옅은 온 고리를 한 겹 남겨** 어디까지 닿는지는 읽히게 둔다 — 안 그러면
## 반달 바깥에서 맞고도 왜 맞았는지 알 수 없다.
static func _v_moon(ci: CanvasItem, b: Dictionary, col: Color) -> void:
	var p: Vector2 = b.pos
	var r: float = maxf(3.0, b.wd * 0.5)
	var d: Vector2 = b.vel.normalized() if b.vel != Vector2.ZERO else Vector2.UP
	var a0 := d.angle()
	var hi := SaP.hdr(col, 1.2)
	# **호의 분할 수가 그대로 그리기 비용이다.** 파동은 화면에 열두 개까지 겹치는데
	# 호 하나가 26분할이면 마디마다 사각형이 하나씩 생긴다 — 신덴이 6라운드 최대 물량에서
	# GPU 14.1ms/프레임이던 원인이 여기였다. 반달은 굽이가 완만해서 절반이면 충분하다.
	var mt := img("sky_neo_moon_5")
	if mt != null:
		# 그림 초승달 — 나아가는 쪽 호 자리에 얹는다(호의 폭 ≈ 2r). 닿는 범위는 옅은 고리 한 겹으로 남긴다
		ci.draw_arc(p, r, 0.0, TAU, 16, SaP.a(col, 0.14), 1.0, true)
		quad(ci, mt, p + d * r * 0.62, r * 2.25, a0 + PI * 0.5)
		return
	SaG2.glow(ci, p, r * 0.9, col, 0.15)
	ci.draw_arc(p, r, 0.0, TAU, 16, SaP.a(col, 0.22), 1.2, true)          # 닿는 범위
	ci.draw_arc(p, r, a0 - 1.40, a0 + 1.40, 16, SaP.a(hi, 0.85), 3.6, true)
	ci.draw_arc(p, r, a0 - 1.00, a0 + 1.00, 11, Color(1, 1, 1, 0.8), 1.8, true)
	ci.draw_arc(p, r * 0.82, a0 - 0.62, a0 + 0.62, 8, SaP.a(hi, 0.45), 2.2, true)


## **전기 기둥**(라이트닝). 기체에서 화면 위까지 곧게 선다.
##
## `off` 는 마디별 좌우 흔들림이고 좌표는 여기서 만든다 — 기체가 움직이면 기둥이
## **통째로 따라와야** 하므로, 좌표를 들고 있으면 매 프레임 밀어 줘야 한다.
##
## 층이 넷이다. 넓은 후광 → 반투명 기둥 → 색 지그재그 → 흰 심.
## **흰 심이 없으면 그냥 번진 띠**로 보이고, 후광이 없으면 종잇장처럼 얇아 보인다.
## 후광은 마디마다 걸지 않고 몇 개 건너 하나만 건다 — 다 걸면 큰 사각형이 열네 장
## 겹쳐서 화면이 통째로 밝아진다.
static func bolt_beam(ci: CanvasItem, off: PackedFloat32Array, root: Vector2,
		top: float, wdt: float, opts: Array, col: Color, t: float) -> void:
	var n := off.size()
	if n < 2 or root.y - top < 6.0:
		return
	var pts := PackedVector2Array()
	pts.resize(n)
	# **짧은 기둥은 거의 곧게.** 흔들림 폭을 길이와 무관하게 두면, 보스에 바짝 붙어
	# 기둥이 한 뼘일 때 심이 구슬 밖으로 삐져나와 흰 가시처럼 보인다.
	var jag: float = clampf((root.y - top) / 260.0, 0.12, 1.0)
	for i in n:
		var y: float = lerpf(root.y, top, float(i) / float(n - 1))
		pts[i] = Vector2(root.x + off[i] * jag, y)
	# **`0—0` 을 한 덩어리로 그린다.** 구슬 — 가는 줄기 — 구슬.
	#
	# 원과 선을 겹쳐 그리는 방식으로는 이음매를 못 없앤다. 겹 비율을 맞춰도 **절대 폭이
	# 다르니** 어느 쪽을 위에 그리든 단이 생긴다 — 줄기를 위에 두면 구슬 심이 가려져
	# 도넛이 되고, 구슬을 위에 두면 금색 고리가 줄기를 가로질러 자르고, 심만 따로 위에
	# 얹으면 열쇠구멍이 된다. 셋 다 같은 원인의 다른 증상이라 순서로는 못 넘는다.
	#
	# 그래서 **겹마다 윤곽선 하나를 폴리곤으로 채운다.** 반지름이 구슬 → 줄기 → 구슬로
	# 이어지는 한 곡선이라 이음매가 존재할 수 없다.
	var pulse := 0.92 + 0.08 * sin(t * 21.0)
	# 그림 기둥(sky_beam_bolt) — 네 칸을 돌리며 위로 흘린다. 끝 구체와 서브기체의 기운 줄기는 그대로
	if img("sky_beam_bolt_0") != null:
		if top > 0.0:
			_orb(ci, Vector2(root.x, top), wdt * 0.42 * pulse, col)
		_beam_tex(ci, "sky_beam_bolt", root.x, root.y + 4.0, top, maxf(30.0, wdt * 2.2) * pulse)
		SaG2.glow(ci, root, wdt * 0.9, col, 0.35)
		for o in opts:
			feed(ci, o.pos, root, col, t)
		return
	var span: float = root.y - top
	var shaft: float = wdt * 0.15
	var r0: float = wdt * 0.34 * pulse
	for i in n:
		if i % 4 == 0:
			SaG2.glow(ci, pts[i], shaft * 4.5, col, 0.13)
	# 윤곽을 뜰 높이. 구슬 근처는 촘촘히(둥글게 보이려면), 줄기는 성기게.
	# **구슬 중심을 안쪽으로 옮기고 폴리곤을 끝 바깥까지 늘린다.** 중심이 뿌리에 딱
	# 걸려 있으면 위쪽 절반만 그려져서 **반원**으로 보인다. 뿌리 구슬은 총구보다 조금
	# 아래까지, 끝 구슬은 막은 자리보다 조금 위까지 나가야 온전한 공이 된다.
	var c0: float = r0 * 0.40
	var d0: float = c0 - r0
	var ds := PackedFloat32Array()
	var d := d0
	var far: float = r0 * 1.3
	while d < span:
		ds.append(d)
		d += 2.5 if (d - d0 < far) else 24.0
	ds.append(span)
	# **끝 구체는 몸통보다 먼저 그린다.** 나중에 그리면 몸통 위로 올라와 앞에 붙은 것처럼
	# 보인다 — 먼저 그려야 줄기가 그 위를 지나가면서 구체가 뒤에 있는 것으로 읽힌다.
	if top > 0.0:
		_orb(ci, pts[n - 1], wdt * 0.42 * pulse, col)
	var cols: Array = [SaP.hdr(col, 1.12), SaP.hdr(SaP.GOLD, 1.15), Color(1, 0.99, 0.94)]
	for lay in 3:
		var k: float = LAYER_K[lay]
		var poly := PackedVector2Array()
		for i in ds.size():
			poly.append(Vector2(root.x - _prof(ds[i], c0, r0, shaft) * k,
					root.y - ds[i]))
		for i in range(ds.size() - 1, -1, -1):
			poly.append(Vector2(root.x + _prof(ds[i], c0, r0, shaft) * k,
					root.y - ds[i]))
		ci.draw_colored_polygon(poly, cols[lay])
	# **지그재그는 몸통이 아니라 얹는 심이다.** 채워진 몸통을 꺾으면 윤곽이 스스로
	# 교차해 삼각분할이 깨진다(그러면 조용히 아무것도 안 그려진다).
	ci.draw_polyline(pts, Color(1, 0.99, 0.94, 0.85), maxf(1.4, shaft * 0.5), true)
	# 서브기체가 뿌리로 보내는 기운. **서브기체 수만큼 줄기가 는다** —
	# 대수가 화면에서 읽히는 자리가 여기다(라이트닝 서브기체는 안 쏘므로).
	for o in opts:
		feed(ci, o.pos, root, col, t)


## 기둥의 `d`(뿌리에서의 거리)에서의 반지름. 줄기 굵기에 **양 끝 구슬을 더한다** —
## `shaft + (R - shaft) × 원의 세로 단면` 이라 구슬이 줄기로 매끄럽게 이어진다.
##
## `c0` 는 뿌리 구슬 **중심**이다. 중심을 뿌리에 딱 두면 절반이 잘려 반원으로 보이므로
## 안쪽으로 조금 들여놓고, 폴리곤을 뿌리 바깥까지 뽑아 온전한 공이 되게 한다.
##
## **끝 구슬은 여기 없다** — 줄기가 거기서 끝나 원이 가로지를 일이 없으므로 원 하나로
## 캡을 씌운다(`_orb`). 이음매가 문제였던 것은 **줄기가 원을 통과하는** 뿌리 쪽이다.
##
## 구슬 크기를 비율이 아니라 **px** 로 재는 것이 중요하다. 비율로 재면 기둥이 길수록
## 구슬이 같이 늘어나서 공이 아니라 방추가 된다.
static func _prof(d: float, c0: float, r0: float, shaft: float) -> float:
	if r0 <= shaft:
		return shaft
	var a: float = (d - c0) / r0
	if absf(a) >= 1.0:
		return shaft
	return shaft + (r0 - shaft) * sqrt(1.0 - a * a)


## 구슬과 줄기가 쓰는 **같은** 세 겹 비율. 바깥(기체색) · 금색 · 흰 심.
const LAYER_K := [1.0, 0.62, 0.30]

## 기둥 양 끝의 둥근 구슬. 바깥에서 안으로 기체색 → 금색 → 흰 심 세 겹.
## **줄기보다 먼저** 그린다 — 줄기 심이 구슬을 통과해 이어지게 하려는 것이다.
static func _orb(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	SaG2.glow(ci, c, r * 1.7, col, 0.30)
	for lay in 3:
		ci.draw_circle(c, r * LAYER_K[lay],
				[SaP.hdr(col, 1.12), SaP.hdr(SaP.GOLD, 1.18), Color(1, 0.99, 0.94)][lay])


## **기둥을 감는 꼬인 밧줄**(라이트닝). 굵은 두 가닥이 서로 감긴다.
##
## 두 가닥은 반 바퀴 어긋난 사인 곡선이라 주기마다 교차한다 —
## `xA = 축 + R·sin(θ)`, `xB = 축 - R·sin(θ)`.
##
## **핵심은 앞뒤다.** 두 가닥을 그냥 겹쳐 그리면 감긴 게 아니라 물결 두 개로 보인다.
## `cos(θ)` 를 깊이로 써서 **뒤에 있는 토막을 먼저, 앞에 있는 토막을 나중에** 그리면
## 교차점마다 앞뒤가 바뀌어 실제로 꼬인 것으로 읽힌다.
##
## 토막은 `draw_multiline` 로 **한 번에** 그린다 — 하나씩 그리면 백 번을 넘는다.
static func coil(ci: CanvasItem, axis: float, y0: float, top: float, col: Color,
		t: float) -> void:
	var span := y0 - top
	if span < 20.0:
		return
	# 그림 밧줄(sky_beam_rope) — 꼬인 금빛 줄기 네 칸을 돌리며 위로 흘린다. 끝에는 빛 뭉치
	if _beam_tex(ci, "sky_beam_rope", axis, y0, top, 84.0):
		# 잘린 끝(자라는 끝 · 뿌리)은 불꽃 고리 그림으로 덮는다
		var fl := _hue_tex("sky_charge_5", col)
		if fl != null:
			quad(ci, fl, Vector2(axis, top), 92.0, t * 6.0)
			quad(ci, fl, Vector2(axis, y0), 64.0, -t * 6.0)
		return
	var turns: float = span / SaD.COIL_PITCH
	var steps := int(turns * SaD.COIL_SEG)
	if steps < 3:
		return
	var back := PackedVector2Array()
	var front := PackedVector2Array()
	var pa := Vector2.ZERO
	var pb := Vector2.ZERO
	for i in steps + 1:
		var u: float = float(i) / float(SaD.COIL_SEG)
		# **시간 항은 위상만 돌린다** — 높이는 안 건드리므로 올라가는 게 아니라
		# 제자리에서 빙글빙글 도는 것으로 보인다.
		var th: float = u * TAU + t * SaD.COIL_W
		var y: float = y0 - u * SaD.COIL_PITCH
		var dx: float = SaD.COIL_R * sin(th)
		var depth: float = cos(th)          # + 면 A 가 앞
		var ca := Vector2(axis + dx, y)
		var cb := Vector2(axis - dx, y)
		if i > 0:
			if depth >= 0.0:
				front.append(pa); front.append(ca)
				back.append(pb); back.append(cb)
			else:
				back.append(pa); back.append(ca)
				front.append(pb); front.append(cb)
		pa = ca
		pb = cb
	if back.size() > 1:
		ci.draw_multiline(back, SaP.a(col, 0.5), SaD.COIL_WIDE * 0.72)
	if front.size() > 1:
		ci.draw_multiline(front, SaP.a(SaP.hdr(col, 1.25), 0.95), SaD.COIL_WIDE)
		ci.draw_multiline(front, SaP.a(SaP.hdr(SaP.GOLD, 1.2), 0.85), SaD.COIL_WIDE * 0.38)


## 서브기체에서 기둥 뿌리로 흐르는 기운. **보조기체가 쏘는 게 아니라 보태는 것**이라
## 화면에서도 "흘려보내는" 그림이라야 읽힌다.
static func feed(ci: CanvasItem, from: Vector2, to: Vector2, col: Color, t: float) -> void:
	var k := 0.55 + 0.45 * sin(t * 12.0 + from.x * 0.09)
	ci.draw_line(from, to, SaP.a(SaP.hdr(col, 1.2), 0.30 + 0.25 * k), 2.4, true)
	# 흘러가는 알갱이 하나 — 방향이 보여야 "보내는 중" 이 읽힌다.
	SaG2.glow(ci, from.lerp(to, fposmod(t * 1.6 + from.x * 0.01, 1.0)), 9.0, col, 0.5)


## 총구 섬광. `k` 는 1 에서 0 으로 빠르게 준다.
##
## **기체마다 모양이 다르다** — 탄 모양과 같은 결이라야 "저 기체가 저걸 쏜다"로 묶여 보인다.
## 굵은 기체(커세어)는 반원 불꽃, 가는 기체(하야부사)는 세로 섬광, 나머지는 짧은 갈래.
static func muzzle(ci: CanvasItem, idx: int, pos: Vector2, opts: Array, k: float,
		col: Color) -> void:
	var f: float = k * k
	var hi := SaP.hdr(col, 1.4)
	var mz := pos + Vector2(0, -18.0)
	match idx:
		2:
			SaG2.glow(ci, mz, 26.0 * f, SaP.HOT, 0.6 * f)
			ci.draw_arc(mz, 9.0 + 7.0 * f, PI, TAU, 14, SaP.a(SaP.hdr(SaP.HOT, 1.2), f), 3.4, true)
		0:
			SaG2.glow(ci, mz, 18.0 * f, col, 0.55 * f)
			ci.draw_line(mz, mz + Vector2(0, -16.0 * f), SaP.a(Color(1, 1, 1), f), 3.0, true)
		_:
			SaG2.glow(ci, mz, 16.0 * f, col, 0.5 * f)
			for i in 3:
				var a := -PI * 0.5 + (i - 1.0) * 0.42
				ci.draw_line(mz, mz + Vector2(cos(a), sin(a)) * 13.0 * f, SaP.a(hi, f),
						2.2, true)
	# 서브기체도 같이 번쩍여야 편대가 한 몸으로 보인다. 여기는 한 겹만 — 대수가 늘면
	# 그만큼 호출이 곱해진다.
	for o in opts:
		SaG2.glow(ci, o.pos + Vector2(0, -9.0), 10.0 * f, col, 0.45 * f)


## 스킬을 채우는 동안 기체 둘레에 도는 고리. **다 차면 형태가 바뀐다** — 밝기만 올리면
## 탄이 깔린 화면에서 찼는지 안 찼는지가 안 읽힌다.
static func charge_ring(ci: CanvasItem, pos: Vector2, opts: Array, k: float,
		col: Color, t: float) -> void:
	# 그림 기운(sky_charge_0..5, 주황으로 뽑아 기체 색으로 색상을 돌린다) — 찰수록 짙은 칸으로 바뀌고 천천히 돈다. 다 차면 마지막 칸이 숨 쉬며 빠르게 돈다.
	# 예전엔 선으로 그린 원호가 차오르는 것이었다("너무 AI 틱하다", 사용자 지적 11-10).
	var ct := _hue_tex("sky_charge_%d" % (5 if k >= 1.0 else mini(4, int(k * 5.0))), col)
	if ct != null:
		var full := k >= 1.0
		var sz := (96.0 - 14.0 * k) * (1.0 + (0.07 * sin(t * 14.0) if full else 0.0))
		quad(ci, ct, pos, sz, -t * (5.0 if full else 2.2))
		for o in opts:   # 서브기체가 같이 빨려 들어오는 것처럼
			ci.draw_line(o.pos, o.pos.lerp(pos, 0.35 * k), SaP.a(SaP.hdr(col, 1.2), 0.25 + 0.3 * k), 1.4, true)
		return
	var r := 34.0 - 12.0 * k
	SaG2.glow(ci, pos, r * 1.5, col, 0.10 + 0.22 * k)
	ci.draw_arc(pos, r, -PI * 0.5, -PI * 0.5 + TAU * k, 34, SaP.hdr(col, 1.25), 2.2, true)
	# 서브기체가 같이 빨려 들어오는 것처럼 — 스킬을 내는 주체가 서브기체임을 알린다.
	for o in opts:
		ci.draw_line(o.pos, o.pos.lerp(pos, 0.35 * k), SaP.a(SaP.hdr(col, 1.2), 0.35 + 0.4 * k),
				1.6, true)
	if k >= 1.0:
		var pk := 0.75 + 0.25 * sin(t * 14.0)
		for i in 6:
			var a := i * TAU / 6.0 - t * 2.4
			var d := Vector2(cos(a), sin(a))
			ci.draw_line(pos + d * (r + 5.0), pos + d * (r + 11.0 * pk),
					SaP.a(Color(1, 1, 1), 0.85), 2.0, true)


## 스킬이 나가는 동안의 섬광. 기체마다 모양이 달라야 무엇을 썼는지 읽힌다.
static func skill_burst(ci: CanvasItem, idx: int, pos: Vector2, opts: Array, p: float,
		col: Color, t: float) -> void:
	var fade: float = 1.0 - p
	var src: Array = []
	for o in opts:
		src.append(o.pos)
	if src.is_empty():
		src.append(pos + Vector2(0, -12))
	match idx:
		1:
			# 전격망 — 서브기체 사이를 잇는 지그재그
			var pts := PackedVector2Array()
			for j in 9:
				pts.append(Vector2(pos.x + (j - 4.0) * 15.0,
						pos.y - 20.0 + (6.0 if j % 2 == 0 else -6.0)))
			for j in pts.size() - 1:
				ci.draw_line(pts[j], pts[j + 1], SaP.a(SaP.hdr(col, 1.4), fade * 0.9), 2.2, true)
		2:
			# 집속 화염 — 서브기체에서 본체로 모이는 줄기
			for s in src:
				ci.draw_line(s, pos + Vector2(0, -14), SaP.a(SaP.hdr(SaP.HOT, 1.3), fade * 0.8),
						3.0 + 2.0 * fade, true)
			SaG2.glow(ci, pos + Vector2(0, -20), 34.0 * (0.6 + fade), SaP.HOT, fade * 0.6)
		5:
			# 공명 파동 — 서브기체마다 퍼지는 얇은 고리
			for s in src:
				ci.draw_arc(s, 12.0 + 40.0 * p, 0.0, TAU, 26, SaP.a(SaP.hdr(col, 1.3),
						fade * 0.7), 2.0, true)
		_:
			for s in src:
				SaG2.glow(ci, s + Vector2(0, -10), 22.0, col, fade * 0.55)
				ci.draw_line(s + Vector2(0, -6), s + Vector2(0, -26 - 14.0 * fade),
						SaP.a(Color(1, 1, 1), fade * 0.8), 2.4, true)


## 적 탄은 색만으로는 부족하다. 검은 테두리 + 맥동하는 경고 고리로 **형태**까지 다르게 한다.
##
## 크기 셋은 **모양도 다르다** — 작은 것은 꼬리를 단 화살, 굵은 것은 고리 두 겹.
## 크기만 바꾸면 화면이 붐빌 때 어느 쪽이 빠른지 못 읽는다.
## 적 미사일 — 분홍 + 검은 테는 그대로, 모양만 뾰족하게 해서 "쫓아온다" 가 읽히게 한다.
static func missile_foe(ci: CanvasItem, pos: Vector2, vel: Vector2, t: float) -> void:
	var d := vel.normalized()
	var n := d.orthogonal()
	var body := PackedVector2Array([pos + d * 9.0, pos + n * 4.2 - d * 2.0, pos + n * 3.4 - d * 8.0,
			pos - n * 3.4 - d * 8.0, pos - n * 4.2 - d * 2.0])
	var edge := body.duplicate()
	edge.append(body[0])
	SaG2.glow(ci, pos - d * 11.0, 9.0 + 2.0 * sin(t * 30.0), SaP.HOT, 0.6)
	ci.draw_colored_polygon(body, SaP.hdr(SaP.VENOM, 1.2))
	ci.draw_polyline(edge, Color(0.03, 0.02, 0.05, 0.95), 1.7, true)
	ci.draw_circle(pos + d * 3.0, 1.6, SaP.VENOM_HI)


static func bullet_foe(ci: CanvasItem, pos: Vector2, t: float, sz: int = 1,
		vel: Vector2 = Vector2.ZERO) -> void:
	var k := 0.8 + 0.2 * sin(t * 14.0 + pos.x * 0.3)
	var r: float = SaD.EB[sz].r
	if sz == 0 and vel != Vector2.ZERO:
		var back := -vel.normalized() * 9.0
		ci.draw_line(pos, pos + back, SaP.a(SaP.VENOM, 0.35), 2.4, true)
	# **검은 테두리는 그림이 있어도 남긴다** — 분홍 + 검은 테 = "피한다" 가 이 게임의 약속이다.
	ci.draw_circle(pos, r + 1.7, Color(0.03, 0.02, 0.05, 0.9))
	var tx := img("sky_shot_foe")
	if tx != null:
		quad(ci, tx, pos, r * 3.4 * k, 0.0, SaP.VENOM)
	else:
		SaG2.glow(ci, pos, r * 2.5 * k, SaP.VENOM, 0.5)
	ci.draw_circle(pos, r, SaP.hdr(SaP.VENOM, 1.2))
	ci.draw_circle(pos, r * 0.42, SaP.VENOM_HI)
	if sz >= 1:
		ci.draw_arc(pos, r + 2.6 + 1.8 * k, 0.0, TAU, 18, SaP.a(SaP.VENOM, 0.45), 1.0, true)
	if sz == 2:
		ci.draw_arc(pos, r + 7.0 + 2.6 * k, 0.0, TAU, 22, SaP.a(SaP.VENOM, 0.28), 1.4, true)
		for i in 4:
			var a := i * TAU / 4.0 + t * 1.6
			ci.draw_line(pos + Vector2(cos(a), sin(a)) * r * 0.5,
					pos + Vector2(cos(a), sin(a)) * (r + 3.0), SaP.a(SaP.VENOM_HI, 0.5), 1.4, true)

# ==================== 이펙트 ====================

## 폭발과 **피격 불꽃은 달라야 한다.** 맞히는 것은 초당 수십 번이고 죽는 것은 가끔인데,
## 둘이 같은 주황 불덩이면 화면이 늘 폭발 중이라 정작 뭘 죽였는지가 안 읽힌다.
##
## 피격 쪽은 **때린 탄의 색**으로 튀는 잔불이고 그리기 호출도 세 번뿐이다 —
## 여기가 제일 자주 불리므로 한 겹만 늘려도 비용이 그대로 배가 된다.
static func boom(ci: CanvasItem, pos: Vector2, p: float, size: float,
		kind: String = "kill", col: Color = SaP.GOLD) -> void:
	var f := 1.0 - p
	# 피격 불꽃은 벡터로 둔다 — 그림(sky_fx_spark)은 후처리 뒤 거의 비어서 보스를 때려도 아무것도 안 보였다.
	var fx := img("sky_fx_explosion")
	if kind != "hit" and img("sky_fx_boom_0") != null:
		_boom_frames(ci, pos, p, size)
		return
	if kind != "hit" and fx != null:
		_boom_tex(ci, fx, pos, p, size)
		return
	if kind == "hit":
		var rr := size * (0.30 + p * 0.85)
		SaG2.glow(ci, pos, rr * 1.2, col, 0.42 * f)
		ci.draw_arc(pos, rr, 0.0, TAU, 12, SaP.a(SaP.hdr(col, 1.35), f * 0.9), 1.8 * f, true)
		ci.draw_circle(pos, 1.6 * f + 0.4, Color(1, 1, 1, f))
		return
	var r := size * (0.22 + p * 1.05)
	SaG2.glow(ci, pos, r * 1.35, SaP.HOT, 0.55 * f)
	ci.draw_arc(pos, r, 0.0, TAU, 20, SaP.a(SaP.GOLD, f), 2.6 * f, true)
	for i in 7:
		var a := i * TAU / 7.0 + size
		var d := r * (0.55 + 0.75 * p)
		ci.draw_circle(pos + Vector2(cos(a), sin(a)) * d, 2.4 * f + 0.5,
				SaP.a(Color8(255, 219, 147), f * 0.9))


## 다섯 칸 폭발(sky_fx_boom_0~4 — 섬광 · 불덩이 · 큰 불 · 연기 · 흩어짐, 색이 든 그림이라 물들이지 않는다, 11-10).
## 예전 것은 128px 흰 얼룩 한 장을 주황으로 물들여 키운 것이라 "직접 만든 티"가 났다. 칸 사이는 겹쳐 넘기고, 밑에 빛을 한 겹 깐다.
static func _boom_frames(ci: CanvasItem, pos: Vector2, p: float, size: float) -> void:
	var spin := size * 1.7
	var x := clampf(p, 0.0, 0.999) * 5.0
	var i := int(x)
	var k := x - i
	var grow := size * (1.3 + p * 2.2)
	SaG2.glow(ci, pos, grow * 0.6, SaP.HOT, 0.5 * (1.0 - p) * (1.0 - p))
	quad(ci, img("sky_fx_boom_%d" % i), pos, grow, spin, Color(1, 1, 1, 1.0 if i < 4 else 1.0 - k))
	if i < 4 and k > 0.5:   # 다음 칸이 겹쳐 들어온다
		quad(ci, img("sky_fx_boom_%d" % (i + 1)), pos, grow, spin, Color(1, 1, 1, (k - 0.5) * 2.0))


## 그림 폭발. **한 장을 한 색으로 물들이면 납작한 얼룩**이 된다(흰 물감 튄 자국 그림이라 더 그렇다).
## 겹으로 쌓는다 — 붉은 바깥 불 → 노란 속불(먼저 꺼짐) → 흩어지는 파편 → 끝에 남는 연기.
## 회전은 크기에서 뽑아 폭발마다 모양이 달라 보이게 한다(난수를 쓰면 프레임마다 떨린다).
static func _boom_tex(ci: CanvasItem, fx: Texture2D, pos: Vector2, p: float, size: float) -> void:
	var f := 1.0 - p
	var spin := size * 1.7
	var smoke := img("sky_fx_smoke")
	if smoke != null and p > 0.25:
		var q := (p - 0.25) / 0.75
		quad(ci, smoke, pos + Vector2(0, -q * size * 0.5), size * (1.2 + q * 1.4), spin,
				Color(0.42, 0.40, 0.44, 0.55 * (1.0 - q)))
	quad(ci, fx, pos, size * (0.8 + p * 2.0), spin + p * 0.5, Color(1.0, 0.42, 0.16, f * f))
	var core := clampf(1.0 - p * 1.8, 0.0, 1.0)
	if core > 0.0:
		quad(ci, fx, pos, size * (0.5 + p * 1.3), -spin, Color(1.0, 0.93, 0.62, core))
	var deb := img("sky_fx_debris")
	if deb != null:
		quad(ci, deb, pos, size * (0.6 + p * 2.6), spin * 2.0, Color(0.9, 0.7, 0.5, f * 0.8))


static func item_power(ci: CanvasItem, pos: Vector2, t: float) -> void:
	var k := absf(sin(t * 2.2))
	SaG2.glow(ci, pos, 15.0, SaP.POWER, 0.32 + 0.22 * k)
	var tx := img("sky_item_power")
	if tx != null:
		# 글자 P 는 안 얹는다 — 캡슐 그림 위에 겹쳐 지저분했다. 캡슐(세로) · 봄(둥근 폭탄)으로 실루엣이 갈린다.
		quad(ci, tx, pos, 24.0 + 2.0 * k, sin(t * 2.0) * 0.15)
		return
	var box := SaG2.poly([[-8, -8], [8, -8], [8, 8], [-8, 8]])
	var moved := _xf(box, Transform2D(0.0, pos))
	SaG2.fill_fan(ci, moved, Color8(47, 110, 87))
	SaG2.stroke(ci, moved, SaP.LINE, 1.2)
	SaG2.text_mid(ci, pos, "P", 13.0, SaP.hdr(Color8(196, 255, 226), 1.2))


## 봄 아이템. **P 는 네모, 봄은 고리** — 색만 다르면 화면이 붐빌 때 통째로 묻힌다.
static func item_bomb(ci: CanvasItem, pos: Vector2, t: float) -> void:
	var k := absf(sin(t * 2.6))
	SaG2.glow(ci, pos, 17.0, SaP.GOLD, 0.34 + 0.24 * k)
	var tx := img("sky_item_bomb")
	if tx != null:
		quad(ci, tx, pos, 25.0 + 2.0 * k)
		return
	ci.draw_circle(pos, 9.0, Color8(58, 44, 20))
	ci.draw_arc(pos, 9.0, 0.0, TAU, 20, SaP.LINE, 1.6, true)
	ci.draw_arc(pos, 6.2, 0.0, TAU, 20, SaP.hdr(SaP.GOLD, 1.2), 2.4, true)
	ci.draw_circle(pos, 2.2, Color(1, 1, 1))
	SaG2.text_mid(ci, pos + Vector2(0, 0.5), "B", 10.0, SaP.hdr(SaP.GOLD, 1.1))


## 폭격 편대 — 아군 폭격기 다섯이 아래에서 위로 화면을 가로지르며 폭탄을 줄지어 떨군다(예전 융단폭격은 붉은 폭발만 줄지어 올라갔다, 11-10).
static func bomb_carpet(ci: CanvasItem, p: float, org: Vector2, w: float) -> void:
	var tx := img("sky3_ally_bomber")
	var top := -80.0
	for i in 5:
		var lp := clampf((p - absf(i - 2) * 0.05) / 0.75, 0.0, 1.2)
		if lp <= 0.0:
			continue
		var x := w * (0.5 + (i - 2) * 0.19)
		var y := lerpf(org.y + 140.0, top, lp)
		# 지나간 자리에 폭탄이 터진다 — 비행기 뒤(아래)로 줄지어
		for j in 6:
			var by := org.y + 60.0 - j * ((org.y + 60.0) / 6.0)
			if by > y + 40.0:
				var bp := clampf((by - y - 40.0) / 220.0, 0.0, 1.0)
				if bp < 1.0:
					boom(ci, Vector2(x + (_h(i * 7.0 + j) - 0.5) * 30.0, by), bp, 26.0 + _h(i + j * 3.0) * 12.0)
		if lp < 1.15:
			if tx != null:
				quad(ci, tx, Vector2(x + 8.0, y + 16.0), 96.0, 0.0, Color(0, 0, 0, 0.3))   # 그림자
				quad(ci, tx, Vector2(x, y), 96.0, 0.0)
			else:
				SaG2.glow(ci, Vector2(x, y), 30.0, SaP.POWER, 0.6)

# ==================== 봄 6종 ====================

static func _h(i: float) -> float:
	return fposmod(sin(i * 127.1) * 43758.5453, 1.0)


## 핵폭탄 — 섬광 · 충격파 · 버섯구름. 유일하게 화면 끝까지 닿는다.
static func bomb_nuke(ci: CanvasItem, p: float, org: Vector2, w: float, h: float) -> void:
	# 원자 폭탄 — 커세어 편대의 폭격기가 뒤에서 올라와 나를 지나치며 폭탄을 놓고, 폭탄은 **화면의 3분의 1만큼 앞**까지 나아가 터진다(사용자 요청 11-10).
	# 앞 35% 가 폭격기 · 폭탄의 시간, 나머지가 폭발. 폭격기는 그대로 위로 빠져나간다.
	var fall := 0.35
	var c := Vector2(org.x, maxf(40.0, org.y - h / 3.0))   # 터지는 자리
	var plane := img("sky_nuke_bomber")
	if plane != null:
		var pq := p / 0.6
		if pq < 1.0:
			var py := lerpf(org.y + 150.0, -120.0, pq)
			quad(ci, plane, Vector2(org.x + 8.0, py + 18.0), 150.0, 0.0, Color(0, 0, 0, 0.3))   # 그림자
			quad(ci, plane, Vector2(org.x, py), 150.0)
	if p < fall:
		var q := p / fall
		var drop := 0.35   # 폭격기가 내 위를 지날 때 놓는다
		if q > drop:
			var bq := (q - drop) / (1.0 - drop)
			var at := Vector2(org.x, lerpf(org.y - 30.0, c.y, bq))
			var nb := img("sky_nuke_bomb")
			if nb == null:
				nb = img("sky2_nuke_bomb")
			if nb != null:
				quad(ci, nb, at, 58.0 * (1.0 - bq * 0.55), sin(bq * 9.0) * 0.08)   # 떨어지며 작아진다
			else:
				ci.draw_circle(at, 12.0 * (1.0 - bq * 0.6), Color8(230, 200, 60))
		return
	p = (p - fall) / (1.0 - fall)
	if p < 0.16:
		ci.draw_rect(Rect2(0, 0, w, h), Color(1.0, 0.97, 0.89, (1.0 - p / 0.16) * 0.9), true)
	var big := sqrt(w * w + h * h)
	var f := 1.0 - p
	if img("sky_nuke_0") != null:
		# 폭발 그림 네 단계(섬광 → 불덩이 → 충격파 낀 큰 불덩이 → 흩어지는 고리) — 커지면서 다음 단계로 녹아 넘어간다
		var sp := p * 3.0
		for j in 2:
			var idx := mini(3, int(sp) + j)
			var al := (1.0 - fposmod(sp, 1.0)) if j == 0 else fposmod(sp, 1.0)
			if int(sp) + j > 3:
				continue
			quad(ci, img("sky_nuke_%d" % idx), c, big * (0.25 + p * 1.5), 0.0, Color(1, 1, 1, al * minf(1.0, f * 2.5)))
		SaG2.glow(ci, c, big * 0.4 * minf(1.0, p * 2.4), Color8(255, 217, 138), 0.3 * f)
		return
	var ring := img("sky_bomb_nuke")
	if ring != null:
		quad(ci, ring, c, p * big * 2.3, p * 1.2, Color(1, 1, 1, f * 0.95))
	SaG2.glow(ci, c, big * 0.5 * minf(1.0, p * 2.4), Color8(255, 217, 138), 0.42 * f)
	ci.draw_arc(c, p * big * 1.05, 0.0, TAU, 44, SaP.a(Color8(255, 233, 184), f * 0.9), 12.0 * f + 1.0, true)


## 화염 방사 — 전방 원뿔로 뿜고 잠시 남는다. 즉발이 아니라 지속형.
static func bomb_napalm(ci: CanvasItem, p: float, org: Vector2) -> void:
	var ln := minf(1.0, p * 2.3) * (org.y + 40.0)
	var f := 1.0 if p <= 0.62 else 1.0 - (p - 0.62) / 0.38
	var tw := tan(0.42) * ln
	# 불줄기 네 칸(sky_flame_0..3, 아래 노즐에서 위로 퍼진다)을 초당 열두 칸으로 돌리되 **앞 칸과 겹쳐 녹인다** — 한 장을 세워 두면 멈춘 그림이라
	# 판과 따로 놀고 뚝뚝 끊겨 보였다(사용자 지적 11-10). 그림이 있으면 손으로 그린 부채꼴 · 불덩이는 안 그린다.
	if img("sky_flame_0") != null:
		var ft := p * 22.0
		var sway := sin(p * 16.0) * 8.0
		for j in 2:
			var fr := img("sky_flame_%d" % ((int(ft) + j) % 4))
			var al := (1.0 - fposmod(ft, 1.0)) if j == 0 else fposmod(ft, 1.0)
			var fh := ln + 12.0   # 기체에서 화면 위 끝까지 닿는다(사용자 요청 11-10)
			var fw := fh * fr.get_width() / fr.get_height() * 0.8   # 뒤집지 않는다 — 폭을 음수로 주면 그림이 엉뚱한 자리(오른쪽)에 하나 더 나왔다
			ci.draw_texture_rect(fr, Rect2(org.x + sway * (1.0 - j * 0.5) - fw * 0.5, org.y - fh + 4.0, fw, fh), false, Color(1, 1, 1, f * (0.55 + 0.45 * al)))
		SaG2.glow(ci, org + Vector2(0, -10), 26.0, SaP.HOT, 0.3 * f)
		return
	var flame := img("sky_bomb_napalm")
	if flame != null:
		quad_box(ci, flame, org + Vector2(0, -ln * 0.5), Vector2(ln, tw * 2.0), -PI * 0.5, Color(1, 1, 1, 0.95 * f))   # 그림은 왼쪽 → 오른쪽으로 뿜는다 — 위로 세운다
	SaG2.fill_fan(ci, PackedVector2Array([org + Vector2(-6, 0), org + Vector2(6, 0),
			org + Vector2(tw, -ln), org + Vector2(-tw, -ln)]), Color(1.0, 0.62, 0.24, 0.10 * f))
	for i in 10:   # 과하다는 지적(11-10) — 불덩이 26 → 10, 빛을 반으로
		var q := _h(i)
		var d := fposmod(q + p * 0.9, 1.0) * ln
		var sx := org.x + (_h(i + 31) - 0.5) * 2.0 * tan(0.42) * d
		var rr := 5.0 + q * 11.0 + d * 0.045
		var at := Vector2(sx, org.y - d)
		SaG2.glow(ci, at, rr * 1.5, SaP.HOT if i % 3 != 0 else Color8(255, 233, 168), 0.16 * f)
		ci.draw_circle(at, rr * 0.5, SaP.hdr(Color8(255, 193, 99), 1.15))


## 낙뢰 — 갈라지며 내리꽂힌다. 범위는 넓지만 떨어질 자리를 못 고른다.
static func bomb_storm(ci: CanvasItem, p: float, w: float, h: float) -> void:
	if img("sky_bolt_0") != null:
		# 번개 네 장(sky_bolt_0..3)을 줄기마다 초당 스무 번 바꿔 **떨게** 하고, 줄기 일곱이 겹쳐 가며 이어 친다 — 한 장이 서서히 사라지기만 하면 멈춘 그림이라
		# 끊겨 보였다(사용자 지적 11-10).
		for i in 7:
			var lp2 := (p - i * 0.085) / 0.34
			if lp2 <= 0.0 or lp2 >= 1.0:
				continue
			var f2 := minf(1.0, (1.0 - lp2) * 2.2)
			var bx := w * (0.12 + _h(i) * 0.76)
			var by := h * (0.34 + _h(i + 5) * 0.42)
			var fi := int(p * 34.0 + i * 1.7)
			if lp2 < 0.75 or fi % 2 == 0:   # 끝에는 깜빡이며 꺼진다
				var bt := img("sky_bolt_%d" % (fi % 4))
				var bw := (by + 12.0) * bt.get_width() / bt.get_height() * 0.8
				ci.draw_texture_rect(bt, Rect2(bx - bw * 0.5, -12.0, bw, by + 12.0), false, Color(1, 1, 1, f2))
			SaG2.glow(ci, Vector2(bx, by), 26.0, Color8(159, 221, 245), 0.3 * f2)
			boom(ci, Vector2(bx, by), minf(1.0, lp2 * 1.5), 18.0)
		return
	for i in 5:
		var lp := (p - i * 0.1) / 0.42
		if lp <= 0.0 or lp >= 1.0:
			continue
		var f := 1.0 - lp
		var tx := w * (0.14 + _h(i) * 0.72)
		var ty := h * (0.30 + _h(i + 5) * 0.45)
		var bolt := img("sky_bomb_storm")
		if bolt != null:
			quad_box(ci, bolt, Vector2(tx, ty * 0.5), Vector2(ty * 0.45, ty + 20.0), 0.0, Color(1, 1, 1, f))
			SaG2.glow(ci, Vector2(tx, ty), 30.0, Color8(159, 221, 245), 0.28 * f)   # 과하다는 지적(11-10) — 빛을 반으로
			boom(ci, Vector2(tx, ty), minf(1.0, lp * 1.6), 20.0)
			continue
		var pts := PackedVector2Array([Vector2(tx, -10.0)])
		var x := tx
		var y := 0.0
		while y < ty:
			y += 16.0 + _h(i * 13.0 + y) * 14.0
			x += (_h(i * 7.0 + y) - 0.5) * 34.0
			pts.append(Vector2(x, minf(y, ty)))
		ci.draw_polyline(pts, SaP.a(Color8(143, 212, 240), f * 0.3), 8.0, true)
		ci.draw_polyline(pts, SaP.a(SaP.hdr(Color8(207, 230, 255), 1.2), f), 3.4, true)
		var last := pts[pts.size() - 1]
		SaG2.glow(ci, last, 46.0, Color8(159, 221, 245), 0.55 * f)
		boom(ci, last, minf(1.0, lp * 1.6), 26.0)


## 다탄두 — 미사일 하나가 올라가다 공중에서 갈라져 부채꼴로 흩어져 터진다. 함포 사격(떨어지는 것)과 방향이 반대다.
static func bomb_cluster(ci: CanvasItem, p: float, org: Vector2, h: float) -> void:
	var split := 0.3
	var top := Vector2(org.x, h * 0.32)
	if p < split:
		var q := p / split
		var at := org.lerp(top, q * q)
		var body := _xf(SaG2.poly([[0, -14], [4.5, -6], [4.5, 10], [0, 13], [-4.5, 10], [-4.5, -6]]), Transform2D(0.0, at))
		SaG2.glow(ci, at + Vector2(0, 18), 24.0, SaP.HOT, 0.7)
		SaG2.fill_fan(ci, body, Color8(170, 178, 190))
		SaG2.stroke(ci, body, SaP.LINE, 1.0)
		return
	var k := (p - split) / (1.0 - split)
	var burst := img("sky_bomb_cluster")
	if burst != null and k < 0.5:
		quad(ci, burst, top, 150.0 + k * 420.0, 0.0, Color(1, 1, 1, 1.0 - k * 2.0))
	for i in 12:
		var a := -PI * (0.08 + 0.84 * (i + 0.5) / 12.0) + (_h(i) - 0.5) * 0.14
		var dist := (150.0 + _h(i + 5) * 110.0) * minf(1.0, k * 2.4)
		var at2 := top + Vector2(cos(a), sin(a)) * dist + Vector2(0, k * 60.0)
		var bp := (k - 0.3 - _h(i + 9) * 0.2) / 0.5
		if bp <= 0.0:
			SaG2.glow(ci, at2, 12.0, SaP.HOT, 0.8)
		elif bp < 1.0:
			boom(ci, at2, bp, 34.0)


## 함포 사격 — 표적 고리가 먼저 뜨고 나중에 착탄한다. 늦게 터지는 대신 한 발이 제일 크다.
static func bomb_barrage(ci: CanvasItem, p: float, w: float, h: float) -> void:
	for i in 8:
		var lp := (p - i * 0.05) / 0.72
		if lp <= 0.0 or lp >= 1.0:
			continue
		var at := Vector2(w * (0.12 + _h(i) * 0.76), h * (0.16 + _h(i + 17) * 0.5))
		if lp < 0.5:
			var q := lp / 0.5
			var rr := 52.0 * (1.0 - q) + 12.0
			ci.draw_arc(at, rr, 0.0, TAU, 28, SaP.a(Color8(232, 123, 107), 0.35 + 0.45 * q),
					1.8, true)
			var shell_tx := img("sky_bomb_barrage")   # 떨어지는 포탄 — 없으면 벡터 포탄
			if shell_tx != null:
				quad(ci, shell_tx, Vector2(at.x, at.y - (1.0 - q) * 150.0), 72.0, PI)   # 그림은 머리가 위라 뒤집는다
				continue
			var shell := _xf(SaG2.poly([[0, -10], [3.4, -3], [3.4, 7], [0, 11], [-3.4, 7],
					[-3.4, -3]]), Transform2D(0.0, Vector2(at.x, at.y - (1.0 - q) * 150.0)))
			SaG2.fill_fan(ci, shell, Color8(126, 136, 148))
			SaG2.stroke(ci, shell, SaP.LINE, 1.0)
		else:
			var q2 := (lp - 0.5) / 0.5
			SaG2.glow(ci, at, 54.0 * (1.0 - q2 * 0.3), SaP.HOT, 0.6 * (1.0 - q2))
			boom(ci, at, q2, 52.0)
			ci.draw_arc(at, 20.0 + q2 * 62.0, 0.0, TAU, 32,
					SaP.a(Color8(232, 123, 107), (1.0 - q2) * 0.5), 2.4, true)
