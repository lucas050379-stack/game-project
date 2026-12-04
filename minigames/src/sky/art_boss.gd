extends "res://src/sky/art_shots.gd"
## 스카이 그림 층: 보스의 움직이는 부분.

static var robot_split := 0.0    ## 강신 3단계 — 팔다리가 떨어져 나간 정도
# ==================== 보스의 움직이는 부분 ====================


## 그 자리에서 바로 셀 셰이딩. 변신 로봇처럼 **모양 자체가 매 프레임 바뀌는** 것에만 쓴다.
static func cel_now(ci: CanvasItem, pts, col: Color, lw: float) -> void:
	var p: PackedVector2Array = pts if pts is PackedVector2Array else SaG2.poly(pts)
	SaG2.fill_fan(ci, p, col)
	for s in SaG2.shade_of(p):
		SaG2.fill_fan(ci, s, SaP.SHADE)
	SaG2.stroke(ci, p, SaP.LINE, lw)


static func tread(ci: CanvasItem, c: Vector2, w: float, h: float, t: float) -> void:
	var box := Rect2(c - Vector2(w, h) * 0.5, Vector2(w, h))
	ci.draw_rect(box, Color8(47, 56, 68), true)
	var step := 14.0
	var off := fposmod(t * 42.0, step)
	var y := box.position.y + off
	while y < box.end.y:
		ci.draw_line(Vector2(box.position.x, y), Vector2(box.end.x, y),
				SaP.a(Color8(158, 174, 190), 0.32), 3.2)
		y += step
	SaG2.stroke(ci, SaG2.poly([[box.position.x, box.position.y], [box.end.x, box.position.y],
			[box.end.x, box.end.y], [box.position.x, box.end.y]]), SaP.LINE, 1.5)
	for q in [box.position.y + 3.0, box.end.y - 3.0]:
		cel_now(ci, [[box.position.x - 2, q - 4], [box.end.x + 2, q - 4],
				[box.end.x + 2, q + 4], [box.position.x - 2, q + 4]], SaP.NAVY_D, 1.0)


## 보스 몸통 **뒤에** 깔리는 것
static func extra_under(ci: CanvasItem, key: String, t: float, pdead: int = 0) -> void:
	if key == "landfort":
		for i in 2:
			var cx := -84.0 if i == 0 else 84.0
			if down(pdead, i):
				# 부서진 궤도 — 주저앉아 납작해진다
				cel_now(ci, [[cx - 17, -74], [cx + 17, -74], [cx + 14, 82], [cx - 14, 82]],
						Color8(34, 30, 26), 1.4)
				SaG2.glow(ci, Vector2(cx, 6), 46.0, Color8(120, 60, 30), 0.2)
				continue
			tread(ci, Vector2(cx, 6), 34.0, 168.0, t)


## 보스 몸통 **위에** 얹히는 것. arg 는 보스가 넘겨주는 값(변신 진행도 등).
static func extra(ci: CanvasItem, key: String, t: float, arg: float, pdead: int = 0) -> void:
	match key:
		"landfort":
			var ma := sin(t * 0.42) * 0.35
			var tf := Transform2D(ma, Vector2(0, -6))
			_xf_cel(ci, [[-26, -26], [26, -26], [22, 26], [-22, 26]], tf, Color8(121, 131, 107), 1.5)
			_xf_cel(ci, [[-8, 10], [8, 10], [7, 104], [-7, 104]], tf, SaP.IRON, 1.4)
			_xf_cel(ci, [[-11, 96], [11, 96], [10, 112], [-10, 112]], tf, SaP.NAVY_D, 1.3)
			ci.draw_circle(tf * Vector2.ZERO, 9.0, SaP.FOE_MARK)
			SaG2.glow(ci, tf * Vector2(0, 112), 26.0, SaP.HOT, 0.28 + 0.18 * sin(t * 3.0))
		"carrier":
			ci.draw_line(Vector2(-120, 8), Vector2(120, 8), SaP.a(SaP.WHITE, 0.26), 3.0)
			for i in 8:
				var x := -112.0 + i * 30.0
				ci.draw_line(Vector2(x, 8), Vector2(x + 16, 8), SaP.a(SaP.VOID, 0.6), 3.4)
			for q in [-34.0, 50.0]:
				ci.draw_line(Vector2(-120, q), Vector2(120, q), SaP.a(SaP.WHITE, 0.14), 2.0)
			for i in 4:
				var bx := -84.0 + i * 66.0
				ci.draw_rect(Rect2(bx - 20, 62, 40, 18), Color(0, 0, 0, 0.24), true)
				if down(pdead, i):
					# 막힌 발진구 — 여기서는 더 안 나온다
					cel_now(ci, [[bx - 21, 60], [bx + 21, 60], [bx + 18, 82], [bx - 18, 82]],
							Color8(28, 26, 30), 1.2)
					continue
				SaG2.glow(ci, Vector2(bx, 76), 22.0, SaP.HOT, 0.18 + 0.14 * sin(t * 2.4 + i))
		"disc":
			_disc(ci, t, pdead)
		"robot":
			_robot(ci, t, arg, pdead)
		"fortress":
			_fortress(ci, t, arg, pdead)


static func _xf_cel(ci: CanvasItem, pts, tf: Transform2D, col: Color, lw: float) -> void:
	cel_now(ci, _xf(SaG2.poly(pts), tf), col, lw)


## 시제 원반기 — 두 겹 고리가 서로 반대로 돈다. 빔 방출구가 고리를 따라 움직여서
## 안전한 자리가 계속 바뀐다.
static func _disc(ci: CanvasItem, t: float, pdead: int = 0) -> void:
	var a1 := t * 0.55
	var a2 := -t * 0.85
	SaG2.glow(ci, Vector2.ZERO, 150.0, Color8(111, 168, 216), 0.16 + 0.06 * sin(t * 1.4))
	var outer := PackedVector2Array()
	for i in 24:
		var th := i * TAU / 24.0
		var rr := 118.0 + (0.0 if i % 2 else 9.0)
		outer.append(Vector2(cos(th), sin(th)) * rr)
	var tf1 := Transform2D(a1, Vector2.ZERO)
	cel_now(ci, _xf(outer, tf1), Color8(90, 101, 119), 1.8)
	for i in 6:
		var tf := Transform2D(a1 + i * TAU / 6.0, Vector2.ZERO) * Transform2D(0.0, Vector2(0, 104))
		var em: Vector2 = tf * Vector2(0, 8)
		if down(pdead, i):
			_xf_cel(ci, [[-13, -16], [13, -16], [10, 18], [-10, 18]], tf, Color8(34, 36, 42), 1.2)
			SaG2.glow(ci, em, 18.0, Color8(120, 60, 40), 0.18)
			continue
		_xf_cel(ci, [[-13, -16], [13, -16], [10, 18], [-10, 18]], tf, Color8(69, 79, 94), 1.2)
		SaG2.glow(ci, em, 22.0, Color8(122, 223, 240), 0.3 + 0.2 * sin(t * 4.0 + i))
		ci.draw_circle(em, 6.4, SaP.hdr(Color8(122, 223, 240), 1.2))
	var mid := PackedVector2Array()
	for i in 16:
		var th := i * TAU / 16.0
		var rr := 78.0 + (0.0 if i % 2 else -7.0)
		mid.append(Vector2(cos(th), sin(th)) * rr)
	cel_now(ci, _xf(mid, Transform2D(a2, Vector2.ZERO)), Color8(105, 116, 138), 1.5)
	var open := 0.5 + 0.5 * sin(t * 0.8)
	cel_now(ci, SaG2.circle_pts(Vector2.ZERO, 44.0, 20), Color8(60, 70, 88), 1.6)
	SaG2.glow(ci, Vector2.ZERO, 60.0 * open + 16.0, SaP.VENOM, 0.5 * open + 0.12)
	ci.draw_circle(Vector2.ZERO, 26.0 * open + 6.0, SaP.hdr(SaP.VENOM, 1.1))
	ci.draw_circle(Vector2.ZERO, 13.0 * open + 3.0, SaP.VENOM_HI)
	for i in 4:
		var tf := Transform2D(i * TAU / 4.0 + PI * 0.25, Vector2.ZERO)
		_xf_cel(ci, [[-15, -46], [15, -46], [11, -(20.0 + open * 22.0)],
				[-11, -(20.0 + open * 22.0)]], tf, Color8(82, 92, 110), 1.3)


## 강신(뼈대) — 사용자 설계(11-04): **비행기 → 껍데기가 갈라져 날아가고 안의 둥근 구체가 드러남 → 구체에서
## 머리 · 팔 · 다리가 펴져 나와 다시 공격.** 체력 절반에서 m 이 0 → 1(2초, 그동안 무적 · 공격 없음).
## 조각마다 그림이 있으면 그림, 없으면 이 벡터:
##   껍데기 sky_gangsin_shell(비행기 한 장 — 가운데에서 좌우로 갈라 반쪽씩 날린다) · 구체 sky_gangsin_sphere ·
##   머리 sky_gangsin_head · 팔 sky_gangsin_arm(한 짝, 포신이 위) · 다리 sky_gangsin_leg(한 짝, 발이 위)
## **구도는 원래 그림(sky_boss_gangsin_jet · _robot)을 따른다**(사용자 요청): 기수 · 머리가 위(-y), 다리 · 엔진이 아래(+y),
## 넓은 어깨에서 팔 대포가 바깥 아래로 뻗는다. 그림 조각도 이 방향 그대로(돌리지 않고) 그린다.
const ROBOT_SHOULDER := 52.0      ## 어깨의 x(로컬) — 구체 옆 어깨 덮개 끝
const ROBOT_SHOULDER_Y := -15.0   ## 어깨의 y
const ROBOT_BALL := 42.0          ## 구체 반지름(로컬)
const ROBOT_LIMB_W := 0.46   ## 팔다리 굵기(길이 대비) — 그림 그대로면 앙상하다
const ROBOT_LEG_W := 0.74    ## 다리 굵기 — 몸통 구체를 받치려면 팔보다 굵어야 한다

## 강신 전신 그림(`sky_gangsin_full`, 정면 A자세 한 장)을 **그릴 때 마디로 잘라** 관절마다 돌린다(사용자 요청 11-07).
## 파일로 자르지 않는다 — 그림을 다시 뽑으면 아래 다각형 · 관절 자리만 고치면 된다(그림 256 칸 기준 픽셀).
## 왼쪽 한 짝만 적고 오른쪽은 좌우를 뒤집어(x → 256 - x) 그림의 오른쪽 반을 쓴다. 몸통 · 머리는 통째.
## 어깨 관절이 로컬 (∓52, -15) = ROBOT_SHOULDER 에 오도록 원점 · 배율을 잡았다 — 판정 · 탄 · 부위가 그 자리를 본다.
## 그림이 없으면 예전 조각(구체 · 머리 · 팔 · 다리)으로 그린다.
const GS_O := Vector2(128, 112)     ## 그림에서 로컬 원점이 되는 자리
const GS_K := 0.84                  ## 그림 1칸 = 로컬 0.84
const GS_POLY := {
	torso = [Vector2(92, 38), Vector2(40, 38), Vector2(38, 94), Vector2(88, 94), Vector2(94, 160), Vector2(162, 160),
			Vector2(168, 94), Vector2(218, 94), Vector2(216, 38), Vector2(164, 38)],
	head = [Vector2(96, 8), Vector2(160, 8), Vector2(160, 42), Vector2(96, 42)],
	uarm = [Vector2(40, 92), Vector2(90, 92), Vector2(82, 122), Vector2(34, 122)],
	farm = [Vector2(14, 122), Vector2(74, 122), Vector2(64, 140), Vector2(56, 162), Vector2(12, 162)],
	thigh = [Vector2(60, 130), Vector2(92, 122), Vector2(112, 158), Vector2(106, 190), Vector2(52, 190)],
	shin = [Vector2(26, 190), Vector2(106, 190), Vector2(98, 250), Vector2(26, 250)],
}
const GS_SHOULDER := Vector2(66, 94)
const GS_ELBOW := Vector2(54, 122)
const GS_HAND := Vector2(40, 158)   ## 손끝 = 탄이 나오는 곳(SaD.ARM_LEN 은 어깨에서 여기까지의 로컬 길이)
const GS_HIP := Vector2(86, 158)
const GS_KNEE := Vector2(76, 190)


## 그림 픽셀 → 로컬(s > 0 이면 오른쪽 짝 — 좌우를 뒤집은 자리)
static func _gs_l(p: Vector2, s: float) -> Vector2:
	var q := Vector2(256.0 - p.x, p.y) if s > 0.0 else p
	return (q - GS_O) * GS_K


static func _gs_seg(ci: CanvasItem, tx: Texture2D, key: String, s: float, xf: Transform2D, a: float) -> void:
	if a <= 0.0:
		return
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var sz := Vector2(tx.get_width(), tx.get_height()) / 256.0
	for p: Vector2 in GS_POLY[key]:
		var q := Vector2(256.0 - p.x, p.y) if s > 0.0 else p
		pts.append(xf * ((q - GS_O) * GS_K))
		uvs.append(q * sz / Vector2(tx.get_width(), tx.get_height()))
	ci.draw_polygon(pts, PackedColorArray([Color(1, 1, 1, a * fade)]), uvs, tx)


## 관절 p(로컬)를 축으로 r 만큼 돌리고 그 관절을 to 로 옮기는 변환(배율 k)
static func _gs_joint(p: Vector2, to: Vector2, r: float, k: float = 1.0) -> Transform2D:
	return Transform2D(r, to) * Transform2D.IDENTITY.scaled(Vector2(k, k)) * Transform2D(0.0, -p)


static func _robot(ci: CanvasItem, t: float, m: float, pdead: int = 0) -> void:
	m = clampf(m, 0.0, 1.0)
	var shell_k := smoothstep(0.05, 0.42, m)     # 껍데기가 갈라져 날아간 정도
	var spin_k := smoothstep(0.25, 0.45, m) * (1.0 - smoothstep(0.55, 0.7, m))   # 구체만 남아 도는 구간
	var sp := robot_split
	var fall := sp * sp                          # 팔다리가 떨어져 나간 정도(3단계)
	spin_k = maxf(spin_k, sp * 0.6)
	var open_k := smoothstep(0.5, 0.95, m)       # 머리 · 팔 · 다리가 펴진 정도
	var crim := Color8(168, 44, 56)
	var gun := Color8(74, 84, 104)
	var R := ROBOT_BALL
	var full := img("sky_gangsin_full")
	var bs := 0.35 + 0.65 * open_k               # 전신 그림 — 구체에서 펴져 나오며 커진다
	var limb_a := open_k * (1.0 - fall)
	# 다리 — 구체 아래(+y)로 뻗는다
	if open_k > 0.0 and full != null:
		for s in [-1.0, 1.0]:
			if fall >= 1.0:
				continue
			var hp0 := _gs_l(GS_HIP, s)
			# 접혀 안쪽으로 모였다가 펴지고, 펴진 뒤에는 천천히 흔들린다(허공에 뜬 거체). 3단계에서는 떨어져 나간다
			var r1: float = -s * 0.8 * (1.0 - open_k) + 0.06 * sin(t * 2.2 + s) + s * 2.6 * fall
			var xf := _gs_joint(hp0, hp0 * bs + Vector2(s * 130.0, 230.0) * fall, r1, bs)
			var kn := _gs_l(GS_KNEE, s)
			_gs_seg(ci, full, "shin", s, xf * _gs_joint(kn, kn, 0.08 * sin(t * 2.2 + s + 0.9) - s * 0.5 * (1.0 - open_k)), limb_a)
			_gs_seg(ci, full, "thigh", s, xf, limb_a)
	elif open_k > 0.0:
		var leg := img("sky_gangsin_leg")
		for s in [-1.0, 1.0]:
			if fall >= 1.0:
				continue
			var hip := Vector2(s * R * 0.45, R * 0.7) + Vector2(s * 130.0, 230.0) * fall
			var len := 74.0 * open_k
			var ang: float = PI * 0.5 - s * 0.16 * open_k + s * 2.6 * fall
			var dir := Vector2(cos(ang), sin(ang))
			if leg != null:
				quad_box(ci, leg, hip + dir * len * 0.5, Vector2(len * ROBOT_LEG_W, len), ang + PI * 0.5, Color(1, 1, 1, 1.0 - fall), s < 0.0)
				_leg_armor(ci, hip, dir, len, s, 1.0 - fall)
			else:
				var tf := Transform2D(ang - PI * 0.5, hip)
				_xf_cel(ci, [[-10, 0], [10, 0], [9, len * 0.7], [-9, len * 0.7]], tf, gun, 1.3)
				_xf_cel(ci, [[-14, len * 0.65], [14, len * 0.65], [16, len], [-16, len]], tf, Color8(58, 66, 82), 1.2)
	# 팔 — 어깨에서 위로 접혀 구체를 감싸고 있다가, 바깥으로 돌며 펴져 바깥 아래(탄이 나가는 방향)를 가리킨다
	var arm := img("sky_gangsin_arm")
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		if fall >= 1.0:
			continue
		var sh := Vector2(s * ROBOT_SHOULDER, ROBOT_SHOULDER_Y) * (bs if full != null else 1.0) + Vector2(s * 200.0, 90.0) * fall
		if down(pdead, i):
			_scorch(ci, sh + Vector2(s * 8.0, 10.0), 16.0, t, i)
			continue
		if open_k <= 0.0:
			continue
		var folded: float = -PI * 0.5 + s * 0.4            # 접힌 자세: 위로, 구체 옆에 붙어
		var ang: float = lerp_angle(folded, SaRig.arm_angle(s, t), open_k) + s * 3.0 * fall
		var dir := Vector2(cos(ang), sin(ang))
		var len := SaD.ARM_LEN * (0.3 + 0.7 * open_k)
		if open_k >= 1.0 and sp <= 0.0:
			# 양팔이 번갈아(0.12초 차) 반동으로 어깨 쪽으로 밀린다 · 쏘기 직전 포구에 힘이 모인다
			var ki := clampf(1.0 - (fire_age - i * 0.12) / 0.22, 0.0, 1.0) if fire_age >= i * 0.12 else 0.0
			sh -= dir * len * 0.18 * ki
			var tip := sh + dir * len
			if SaRig.move == "arms" and SaRig.tell > 0.2:
				SaG2.glow(ci, tip, 12.0 + 14.0 * SaRig.tell, SaP.HOT, 0.5 * SaRig.tell)
			if ki > 0.0:
				SaG2.glow(ci, tip + dir * 6.0, 22.0 * ki, SaP.HOT, 0.75 * ki)
				ci.draw_circle(tip + dir * 4.0, 3.0 * ki + 1.0, Color(1, 0.95, 0.8, ki))
		if full != null:
			# 어깨를 축으로 팔 전체가 탄이 나가는 방향(ang)을 가리키고, 팔꿈치가 조금씩 따로 꺾인다
			var sp0 := _gs_l(GS_SHOULDER, s)
			var rest := (_gs_l(GS_HAND, s) - sp0).angle()
			var xa := _gs_joint(sp0, sh, ang - rest, bs)
			var el := _gs_l(GS_ELBOW, s)
			_gs_seg(ci, full, "farm", s, xa * _gs_joint(el, el, 0.1 * s * sin(t * 1.6 + i)), limb_a)
			_gs_seg(ci, full, "uarm", s, xa, limb_a)
		elif arm != null:
			quad_box(ci, arm, sh + dir * len * 0.5, Vector2(len * ROBOT_LIMB_W, len), ang + PI * 0.5, Color(1, 1, 1, open_k * (1.0 - fall)), s < 0.0)
		else:
			var tf := Transform2D(ang - PI * 0.5, sh)
			_xf_cel(ci, [[-11, 0], [11, 0], [10, len * 0.55], [-10, len * 0.55]], tf, gun, 1.4)
			_xf_cel(ci, [[-13, len * 0.5], [13, len * 0.5], [9, len], [-9, len]], tf, crim, 1.3)
			SaG2.glow(ci, sh + dir * len, 10.0 * open_k, SaP.HOT, 0.35 * open_k)
	# 구체 — 비행 형태에서는 껍데기 안에 숨어 있고, 드러나면 돌며 이음매가 빛난다
	if shell_k > 0.0:
		var ball := img("sky_gangsin_sphere")
		var spin := t * 5.0 * spin_k
		# 전신 그림이 있으면 구체는 펴지기 전(돌 때)과 팔다리를 버린 뒤(3단계)에만 — 그 사이는 가슴의 구체가 대신한다
		var ball_a := maxf(1.0 - open_k, sp) if full != null else 1.0
		if full != null and ball != null:
			quad(ci, ball, Vector2.ZERO, R * 2.2, spin, Color(1, 1, 1, ball_a))
		elif ball != null:
			quad(ci, ball, Vector2.ZERO, R * 2.2, spin)
		else:
			ci.draw_circle(Vector2.ZERO, R, gun)
			ci.draw_arc(Vector2.ZERO, R, 0.0, TAU, 40, SaP.LINE, 1.8, true)
			ci.draw_circle(Vector2(-R * 0.3, -R * 0.3), R * 0.45, SaP.a(Color(1, 1, 1), 0.12))
			for k in 3:   # 이음매 — 펴질 머리 · 팔 · 다리가 접혀 있는 금
				var a := spin + k * TAU / 3.0
				ci.draw_line(Vector2(cos(a), sin(a)) * R * 0.25, Vector2(cos(a), sin(a)) * R,
						SaP.a(crim, 0.9), 2.4, true)
		# 어깨 — 역삼각형 장갑판(사용자 요청). 위가 넓고 팔 쪽으로 뾰족해진다. 3단계에서는 팔과 같이 날아간다
		if open_k > 0.0 and fall < 1.0 and full == null:
			for s in [-1.0, 1.0]:
				var sc := Vector2(s * ROBOT_SHOULDER, ROBOT_SHOULDER_Y) * (0.6 + 0.4 * open_k) + Vector2(s * 200.0, 90.0) * fall
				_shoulder(ci, sc, s, open_k, 1.0 - fall)
		var seam := 0.25 + 0.5 * spin_k + 0.15 * sin(t * 6.0)
		SaG2.glow(ci, Vector2.ZERO, R * 1.3, SaP.FOE_MARK, seam * 0.5 * ball_a)
		if ball_a > 0.0:
			ci.draw_circle(Vector2.ZERO, R * 0.22, SaP.a(SaP.hdr(SaP.FOE_MARK, 1.15), ball_a))
		if full != null and open_k > 0.0:
			# 몸통(어깨 장갑 · 가슴 구체 · 허리) — 팔 · 다리 뿌리를 덮는다. 가슴의 붉은 렌즈가 맥동한다
			var body_a := open_k * (1.0 - sp)
			_gs_seg(ci, full, "torso", -1.0, Transform2D.IDENTITY.scaled(Vector2(bs, bs)), body_a)
			var lens := _gs_l(Vector2(128, 82), -1.0) * bs
			SaG2.glow(ci, lens, 18.0 * bs, SaP.FOE_MARK, (0.3 + 0.2 * sin(t * 4.0)) * body_a)
			var nk := _gs_l(Vector2(128, 40), -1.0)
			_gs_seg(ci, full, "head", -1.0, _gs_joint(nk, nk * bs + Vector2(0, -1.5 * sin(t * 1.3)), 0.05 * sin(t * 0.9), bs), body_a)
	# 머리 — 구체 위(-y)에서 솟는다
	if open_k > 0.0 and sp < 1.0 and full == null:
		var head := img("sky_gangsin_head")
		var hp := Vector2(0, -(R * 0.6 + 22.0 * open_k * (1.0 - sp)))
		if head != null:
			quad(ci, head, hp + Vector2(0, 8.0 * open_k), 84.0 * (0.4 + 0.6 * open_k) * (1.0 - sp))
		else:
			var hs := 0.4 + 0.6 * open_k
			cel_now(ci, [[-11 * hs, hp.y - 14 * hs], [11 * hs, hp.y - 14 * hs], [14 * hs, hp.y + 12 * hs],
					[-14 * hs, hp.y + 12 * hs]], Color8(96, 106, 128), 1.3)
			ci.draw_rect(Rect2(-9 * hs, hp.y - 6 * hs, 18 * hs, 5 * hs), SaP.hdr(Color8(255, 220, 60), 1.2))
	# 껍데기(비행기, 기수가 위) — 갈라지기 전에는 구체를 덮고 있다. 가운데에서 좌우 반쪽으로 갈라져 바깥으로 돌며 날아간다
	if shell_k < 1.0:
		var shell := img("sky_gangsin_shell")
		var al := 1.0 - shell_k
		for s in [-1.0, 1.0]:
			var fly := Vector2(s * 160.0, -70.0) * shell_k * shell_k + Vector2(s * 6.0, 0) * shell_k
			var rot: float = s * 1.4 * shell_k
			var tf := Transform2D(rot, fly)
			if shell != null:
				_half_quad(ci, shell, tf, Vector2(260, 190), s, al)
			else:
				# 동체 반쪽 + 날개 한 짝(기수가 위 · -y, 엔진이 아래)
				_xf_cel(ci, [[0, -96], [s * 18, -60], [s * 30, 60], [0, 76]], tf, Color(gun.r, gun.g, gun.b, al), 1.6)
				_xf_cel(ci, [[s * 26, -20], [s * 128, 20], [s * 130, 44], [s * 28, 36]], tf,
						Color(crim.r, crim.g, crim.b, al), 1.5)
				if shell_k == 0.0:
					SaG2.glow(ci, tf * Vector2(s * 16, 82), 16.0, SaP.HOT, 0.5)   # 엔진(아래)
			# 날개 포 — 비행 형태의 사격(jet) 직전 달아오르고 쏘는 순간 번쩍인다
			if shell_k == 0.0:
				var gp := Vector2(s * 70.0, 30.0)
				var ch := SaRig.tell if SaRig.move == "jet" else 0.0
				if ch > 0.2 or kick > 0.0:
					SaG2.glow(ci, gp, 10.0 + 12.0 * ch + 16.0 * kick, SaP.HOT, 0.4 * ch + 0.6 * kick)
		# 갈라지는 이음매의 불꽃
		if shell_k > 0.0 and shell_k < 0.7:
			var f := 1.0 - shell_k / 0.7
			for k in 5:
				var y := -70.0 + k * 38.0
				var h := fposmod(k * 2.1 + floorf(t * 12.0) * 0.7, 1.0)
				SaG2.glow(ci, Vector2((h - 0.5) * 20.0, y), 18.0 * f, SaP.HOT, 0.55 * f)
				ci.draw_circle(Vector2((h - 0.5) * 20.0, y), 2.2, Color(1.0, 0.85, 0.5, f))


## 그림 한 장의 왼쪽 반(s = -1) 또는 오른쪽 반(s = 1)만 그린다 — 껍데기가 가운데에서 갈라지는 것.
## 그림은 기수가 위이고 원래 구도대로 돌리지 않고 그린다.
## 강신 몸에 덧대는 장갑판 — **날개 그림의 크림슨 패널을 그대로 잘라 입힌다.** 단색 도형을 얹으면 그림 사이에서 혼자 벡터로 튄다.
## 왼쪽 장갑은 왼쪽 날개, 오른쪽은 오른쪽 날개라 무늬까지 좌우 대칭이 된다. `uv` 는 왼쪽 날개 기준 픽셀(512 칸)이다.
const PLATE_TINT := Color(0.80, 0.62, 0.66)


static func _plate(ci: CanvasItem, pts: PackedVector2Array, uv_px: Array, s: float, tone: float, al: float, line: float) -> void:
	var shell := img("sky_gangsin_shell")
	var col := Color(PLATE_TINT.r * tone, PLATE_TINT.g * tone, PLATE_TINT.b * tone, al)
	if shell == null:
		ci.draw_colored_polygon(pts, col)
	else:
		var uv := PackedVector2Array()
		for q: Vector2 in uv_px:
			uv.append(Vector2((512.0 - q.x if s > 0.0 else q.x) / 512.0, q.y / 512.0))
		ci.draw_polygon(pts, PackedColorArray([col]), uv, shell)
	var edge := pts.duplicate()
	edge.append(pts[0])
	ci.draw_polyline(edge, Color(SaP.LINE.r, SaP.LINE.g, SaP.LINE.b, al), line, true)


## 어깨 — 역삼각형 장갑(위가 넓고 팔 쪽으로 뾰족하다). 밑판 한 겹 + 날개 패널 + 금테 + 리벳으로 두께를 낸다.
static func _shoulder(ci: CanvasItem, c: Vector2, s: float, k: float, al: float) -> void:
	var o := (0.5 + 0.5 * k) * 0.82
	var P := func(x: float, y: float) -> Vector2: return c + Vector2(s * x, y) * o
	var uv := [Vector2(172, 178), Vector2(45, 130), Vector2(32, 195), Vector2(110, 275), Vector2(170, 250)]
	# 밑판 — 아래로 조금 비껴 두 겹으로 읽히게
	_plate(ci, PackedVector2Array([P.call(-16, -14), P.call(42, -22), P.call(40, -2), P.call(8, 40), P.call(-18, 8)]),
			uv, s, 0.48, al, 2.0)
	var top := PackedVector2Array([P.call(-22, -26), P.call(38, -32), P.call(36, -13), P.call(6, 28), P.call(-22, -6)])
	_plate(ci, top, uv, s, 1.0, al, 2.2)
	var gold := Color(0.91, 0.74, 0.34, al)
	ci.draw_line(P.call(-18, -21.5), P.call(34, -27), gold, 2.6, true)
	ci.draw_line(P.call(-17, -18.5), P.call(33, -24), Color(1, 1, 1, 0.28 * al), 1.2, true)
	for q in [Vector2(-14, -13), Vector2(27, -18), Vector2(7, 15)]:
		ci.draw_circle(P.call(q.x, q.y), 2.3 * o, Color(SaP.LINE.r, SaP.LINE.g, SaP.LINE.b, al))
		ci.draw_circle(P.call(q.x, q.y) + Vector2(-0.4, -0.4), 1.3 * o, gold)


## 다리 장갑 — 그림의 가는 정강이를 허벅지 ~ 무릎까지 굵게 덮는다. 위가 조금 넓고 가운데에 금줄이 지난다.
static func _leg_armor(ci: CanvasItem, hip: Vector2, dir: Vector2, len: float, s: float, al: float) -> void:
	var n := dir.orthogonal()
	var P := func(t: float, w: float) -> Vector2: return hip + dir * len * t + n * len * w
	# 왼쪽 날개의 무늬 없는 판 — 사선 줄이 적어야 다리 방향으로 읽힌다
	var uv := [Vector2(62, 150), Vector2(112, 160), Vector2(108, 215), Vector2(58, 205)]
	var uv2 := [Vector2(112, 160), Vector2(150, 170), Vector2(146, 222), Vector2(108, 215)]
	var line := Color(SaP.LINE.r, SaP.LINE.g, SaP.LINE.b, al)
	# 종아리 — 무릎에서 발목으로 벌어진다(그림의 무릎 블록은 가리지 않는다). 허벅지보다 먼저 그려 밑으로 들어가게
	_plate(ci, PackedVector2Array([P.call(0.27, -0.2), P.call(0.27, 0.2), P.call(0.52, 0.27), P.call(0.52, -0.27)]),
			uv2, s, 0.82, al, 2.0)
	# 허벅지 — 엉덩이가 넓고 무릎 쪽으로 좁아진다
	_plate(ci, PackedVector2Array([P.call(0.0, -0.3), P.call(0.0, 0.3), P.call(0.25, 0.23), P.call(0.25, -0.23)]),
			uv, s, 1.0, al, 2.0)
	# 무릎 관절
	var kn: Vector2 = P.call(0.27, 0.0)
	ci.draw_circle(kn, len * 0.115, line)
	ci.draw_circle(kn, len * 0.09, Color(0.29, 0.33, 0.41, al))
	ci.draw_circle(kn, len * 0.04, Color(0.91, 0.74, 0.34, al))


static func _half_quad(ci: CanvasItem, tx: Texture2D, tf: Transform2D, box: Vector2, s: float, al: float) -> void:
	var hx := box.x * 0.5
	var hy := box.y * 0.5
	var x0 := 0.0 if s > 0.0 else -hx
	var x1 := hx if s > 0.0 else 0.0
	var pts := PackedVector2Array([tf * Vector2(x0, -hy), tf * Vector2(x1, -hy), tf * Vector2(x1, hy), tf * Vector2(x0, hy)])
	var uv := PackedVector2Array()
	for p in [Vector2(x0, -hy), Vector2(x1, -hy), Vector2(x1, hy), Vector2(x0, hy)]:
		uv.append(Vector2(0.5 + p.x / box.x, 0.5 + p.y / box.y))
	var c := Color(1, 1, 1, al)
	ci.draw_primitive(pts, PackedColorArray([c, c, c, c]), uv, tx)

## 아치 성벽 한 단 — 위는 평평하고 아래가 종 모양으로 오목하다(사용자 스케치). 바깥 단일수록 넓고 낮다.
## 아래 곡선은 SaWorld._bottom_local 과 같은 식이라 그림 가장자리 = 탄이 막히는 곳이다.
static func _arch_tier(ci: CanvasItem, half: float, top: float, lift: float, col: Color) -> void:
	var pts := PackedVector2Array([Vector2(-half, top), Vector2(half, top)])
	var n := 24
	for i in n + 1:
		var x := half - 2.0 * half * i / n
		pts.append(Vector2(x, SaD.arch_y(x, lift)))
	if Geometry2D.triangulate_polygon(pts).is_empty():
		return
	ci.draw_colored_polygon(pts, col)
	# 오른쪽 아래 그늘 한 겹 — 셀 셰이딩 결을 맞춘다
	var sh := PackedVector2Array()
	for p in pts:
		sh.append(p)
	ci.draw_polyline(sh + PackedVector2Array([pts[0]]), SaP.LINE, 1.8, true)
	ci.draw_line(Vector2(-half + 3, top + 3), Vector2(half - 3, top + 3), SaP.a(Color(1, 1, 1), 0.18), 2.0)


## 그림 속 반응로 둘이 맥동하고, 일제 사격 직전 하얗게 달아오른다(몸통은 안 움직인다).
const FORT_CORE := [Vector2(0, -55), Vector2(0, 0), Vector2(0, 8)]
static func _fort_heat(ci: CanvasItem, t: float) -> void:
	var heat := SaRig.tell
	for i in 2:
		var c: Vector2 = FORT_CORE[i]
		SaG2.glow(ci, c, 34.0 + 40.0 * heat, Color8(255, 90, 50).lerp(Color(1, 1, 1), heat * 0.6),
				0.22 + 0.1 * sin(t * 2.2 + i) + 0.45 * heat)
		if kick > 0.0:
			SaG2.glow(ci, c, 60.0 * kick, Color(1, 1, 1), 0.5 * kick)


static func _fortress(ci: CanvasItem, t: float, open: float, pdead: int = 0) -> void:
	# 성채 뼈대 — 아치 성벽 3단 · 전각 · 모서리 탑 · 반응로 · 닫힌 성문 · 발전기.
	# 성문이 열리는 것 · 솟는 포대는 SaRig 가 위에 얹는다.
	open = clampf(open, 0.0, 1.0)
	_arch_tier(ci, 214.0, -36.0, 0.0, Color8(70, 76, 92))
	_arch_tier(ci, 168.0, -52.0, 18.0, Color8(84, 92, 110))
	_arch_tier(ci, 112.0, -68.0, 34.0, Color8(98, 106, 126))
	# 기와 지붕 전각 둘(맨 안쪽 단, 반응로 양옆)
	for q in [-62.0, 62.0]:
		cel_now(ci, [[q - 28, -62], [q + 28, -62], [q + 22, -48], [q - 22, -48]], Color8(48, 58, 82), 1.2)
	# 모서리 탑(발전기 자리)
	var at: Array = SaD.BOSS.fortress.parts
	for q in at:
		cel_now(ci, [[q.x - 18, q.y - 18], [q.x + 18, q.y - 18], [q.x + 18, q.y + 18], [q.x - 18, q.y + 18]],
				Color8(62, 70, 86), 1.5)
	# 반응로(성문 뒤 안마당) — 맥동한다
	var core := Vector2(0, -48)
	# 일제 사격 직전 반응로가 달아오른다 — 청록에서 하얗게, 크게(성채 전체의 떨림은 _body_xf 가 맡는다)
	var heat := SaRig.tell
	SaG2.glow(ci, core, 40.0 + 46.0 * heat, Color8(80, 220, 235).lerp(Color(1, 1, 1), heat * 0.6),
			0.3 + 0.12 * sin(t * 2.2) + 0.45 * heat)
	ci.draw_circle(core, 15.0, Color8(40, 70, 90))
	ci.draw_circle(core, 10.0 + 5.0 * heat, SaP.hdr(Color8(110, 235, 250).lerp(Color(1, 1, 1), heat * 0.7), 1.1))
	if kick > 0.0:
		SaG2.glow(ci, core, 70.0 * kick, Color(1, 1, 1), 0.5 * kick)
	# 닫힌 성문(아치 꼭대기) — 열리는 만큼 SaRig 의 성문 문짝이 위에서 밀려난다
	var gate: Dictionary = SaD.BOSS_RIG.fortress[0]
	var gp: Vector2 = gate.at[0]
	var gs: Vector2 = gate.size
	if open < 0.02:
		for sgn in [-1.0, 1.0]:
			var x0: float = gp.x + (0.0 if sgn > 0.0 else -gs.x * 0.5)
			cel_now(ci, [[x0, gp.y - gs.y * 0.5], [x0 + gs.x * 0.5, gp.y - gs.y * 0.5],
					[x0 + gs.x * 0.5, gp.y + gs.y * 0.5], [x0, gp.y + gs.y * 0.5]],
					Color8(150, 122, 60) if sgn > 0.0 else Color8(170, 140, 70), 1.4)
	# 발전기 — 부서지면 꺼지고 그을린다
	for i in at.size():
		var q: Vector2 = at[i]
		var alive := not down(pdead, i)
		var k := 0.6 + 0.4 * sin(t * 2.6 + i * 1.7)
		var col := Color8(99, 231, 200) if alive else Color8(70, 78, 92)
		SaG2.glow(ci, q, 34.0, col, (0.38 if alive else 0.1) * k)
		ci.draw_circle(q, 11.0, SaP.hdr(col, 1.2) if alive else col)
		ci.draw_circle(q, 5.0, Color8(223, 255, 246) if alive else col)
		if not alive:
			_scorch(ci, q, 14.0, t, i)

# ==================== 지형 ====================
#
# **타일로 짠다.** 그라데이션 위에 선 몇 개를 흘리면 구조가 없어서 어디를 봐도 같아 보인다.
# 땅을 값 잡음으로 **덩어리지게** 만들고, 종류가 바뀌는 경계에만 빛과 그늘을 넣으면
# 블록에 두께가 생기고 해안선이 생긴다. 격자 전체에 테두리를 두르면 그냥 모눈종이가 된다.
