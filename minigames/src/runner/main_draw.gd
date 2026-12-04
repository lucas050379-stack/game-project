extends "res://src/runner/main_turn.gd"
## 월드 러너 그리기 층: 바다 · 칸 · 건물 · 화면에 붙는 것 · 창.

const FS_TINY := 19.0
const FS_TITLE := 40.0
const FS_HUGE := 56.0


const LM_HALF := 0.3   ## 그림 랜드마크 받침대의 반폭(판 단위) — 건물 자리가 칸 끝에서 0.36 안쪽이라 이보다 크면 칸 밖으로 나간다
const LABEL_BACK := 0.29  ## 칸 글을 앞쪽으로 비키는 양 — 건물 받침이 이름을 덮지 않게(0.2 이면 랜드마크가 도시명을 가렸다)
var auto_human := false    ## --runner-auto-human: 0번 자리는 사람(단추를 대신 누른다)
var auto_speed := 16.0      ## --runner-speed=N: 자동 주행 배속(검산 tools/runner_check.sh 는 크게 준다)
var peek := -1             ## --peek=N: N번 칸 도시 카드 창을 띄운 채로(캡처용)
var play_now := false      ## --runner-play: 시작 화면 없이 기본 구성(사람 1 + AI 3)으로 바로(캡처용)
func _ready() -> void:
	Bgm.use("runner")
	# 모래 무늬(runner_tile_sand)가 UV 1 을 넘겨 반복된다. 다른 그림은 UV 0~1 이라 영향이 없다
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	for a in OS.get_cmdline_user_args():
		if a == "--runner-auto":
			auto = true
		elif a == "--runner-auto-human":
			auto = true
			auto_human = true
		elif a.begins_with("--runner-speed="):
			auto_speed = maxf(1.0, float(a.substr(15)))
		elif a.begins_with("--shot="):
			shot_path = a.substr(7)
		elif a.begins_with("--shot-at="):
			shot_at = float(a.substr(10))
		elif a.begins_with("--peek="):
			peek = int(a.substr(7))
		elif a.begins_with("--menu="):   # 확인용 — 처음 화면 N번 메뉴(설정 창 · 도감 · 순위)를 바로 연다
			_menu.call_deferred(int(a.substr(7)))
		elif a == "--runner-play":
			play_now = true
		elif a == "--runner-drag-test":
			play_now = true
			drag_test = true
		elif a == "--runner-all-lm":
			play_now = true
			all_lm = true
	_lay()
	_build_setup()
	if auto:
		# 사람 자리도 단추를 대신 눌러 준다(_auto_step) — 사람 쪽 창 , 칸 고르기 경로까지 돈다
		setup_ai = [false, true, true, true] if auto_human else [true, true, true, true]
		speed = auto_speed
		_begin.call_deferred()
	elif play_now:
		_begin.call_deferred()
	elif peek >= 0:
		# 캡처용 — 판을 열고 그 칸의 도시 카드 창을 띄운다(창 배치를 눈으로 보려고)
		_peek_open.call_deferred()


# ==================== 그리기 ====================


func _draw() -> void:
	Hub.compact = scr == Scr.PLAY   # 판 화면은 아이콘 단추
	WrIcons.set_base(self, Transform2D.IDENTITY)
	if scr == Scr.SETUP:
		_draw_bg()
		_layout_setup()
		_draw_setup()
		ui_fx.draw(self)
		Vol.draw(self, vs, time)
		return
	_draw_sea()
	# 판(월드) — 카메라 변환에 화면 흔들림을 앞에 곱한다
	WrIcons.set_base(self, Transform2D(0.0, fx.offset()) * world_xf())
	_draw_island()
	_draw_tiles()
	_draw_plaza()
	_draw_objects()
	fx.draw(self)
	WrIcons.set_base(self, Transform2D.IDENTITY)
	if all_lm:
		return   # 그림 확인 캡처 — 판을 가리는 상태창 · 단추 · 설명 창을 안 그린다
	_draw_hud()
	ui_fx.draw(self)
	_draw_info()
	_draw_banner()
	if modal != null:
		_draw_modal(modal)
	if scr == Scr.OVER:
		_draw_over()
	if quit_ask:
		_draw_quit()
	Vol.draw(self, vs, time)


## 시작 화면 바탕
func _draw_bg() -> void:
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(vs.x, 0), vs, Vector2(0, vs.y)]),
			PackedColorArray([WrD.BG1, WrD.BG1, WrD.BG0, WrD.BG0]))
	# 그림(runner_bg_setup)이 있으면 화면을 덮게 깔고 조금 어둡게 눌러 글 · 단추가 읽히게 한다
	var bg := WrIcons.art("runner_bg_setup")
	if bg != null:
		WrIcons.cover(self, bg, Rect2(Vector2.ZERO, vs), Color(0.62, 0.66, 0.78))
		return
	for i in 2:
		var ph := time * (0.11 + i * 0.07) + i * 2.1
		var c := Vector2(vs.x * (0.3 + 0.4 * sin(ph)), vs.y * (0.3 + 0.4 * cos(ph * 0.8)))
		var col := WrD.ACCENT if i == 0 else Color8(168, 85, 247)
		for k in 4:
			draw_circle(c, vs.y * (0.55 - k * 0.12), WrIcons.a(col, 0.025))

# ---------- 바다 · 섬 ----------

const SEA_TOP := Color8(40, 120, 190)
const SEA_BOT := Color8(18, 70, 140)


func _draw_sea() -> void:
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(vs.x, 0), vs, Vector2(0, vs.y)]),
			PackedColorArray([SEA_TOP, SEA_TOP, SEA_BOT, SEA_BOT]))
	# 바다 그림(runner_tile_sea)이 있으면 판과 같이 움직이는 무늬로 깐다 — 화면에 붙어 있으면 판이 바다 위를
	# 미끄러지는 것처럼 보인다. 칸을 번갈아 뒤집어(UV) 이음매를 숨긴다(스카이 어설트 바닥과 같은 방법).
	var st := WrIcons.art("runner_tile_sea")
	if st != null:
		var o := world_xf() * Vector2.ZERO
		var S := 256.0 * zoom
		var x0 := fposmod(o.x, S * 2.0) - S * 2.0
		var y0 := fposmod(o.y, S * 2.0) - S * 2.0
		var cols := int(ceil((vs.x - x0) / S)) + 1
		var rows := int(ceil((vs.y - y0) / S)) + 1
		var tint := Color(1, 1, 1, 0.55)
		for ry in rows:
			for cx in cols:
				var u0 := 1.0 if cx % 2 == 1 else 0.0
				var v0 := 1.0 if ry % 2 == 1 else 0.0
				var px := x0 + cx * S
				var py := y0 + ry * S
				draw_primitive(PackedVector2Array([Vector2(px, py), Vector2(px + S, py), Vector2(px + S, py + S),
						Vector2(px, py + S)]), PackedColorArray([tint, tint, tint, tint]),
						PackedVector2Array([Vector2(u0, v0), Vector2(1.0 - u0, v0), Vector2(1.0 - u0, 1.0 - v0),
						Vector2(u0, 1.0 - v0)]), st)
	# 잔물결 — 판과 같이 움직여야 판이 바다 위에 놓인 것으로 읽힌다
	var xf := world_xf()
	for k in 26:
		var wx := fposmod(k * 397.0, 2400.0) - 1200.0 + sin(time * 0.6 + k) * 20.0
		var wy := fposmod(k * 233.0, 1400.0) - 300.0
		var p := xf * Vector2(wx, wy)
		var l := 26.0 * zoom
		draw_line(p - Vector2(l, 0), p + Vector2(l, 0), Color(1, 1, 1, 0.12), 3.0 * zoom)


func _diamond(c0: float, r0: float, c1: float, r1: float) -> PackedVector2Array:
	return PackedVector2Array([iso(c0, r0), iso(c1, r0), iso(c1, r1), iso(c0, r1)])


## 판 밑 섬 — 모래 언덕 + 절벽 두께 + 풀밭. 판이 바다 위에 떠 있지 않게.
func _draw_island() -> void:
	var sand := _diamond(-1.1, -1.1, BL + 1.1, BL + 1.1)
	var cliff := 46.0
	# 절벽(앞쪽 두 면)
	var l := sand[3]
	var b := sand[2]
	var r := sand[1]
	draw_colored_polygon(PackedVector2Array([l, b, b + Vector2(0, cliff), l + Vector2(0, cliff)]), Color8(150, 110, 70))
	draw_colored_polygon(PackedVector2Array([b, r, r + Vector2(0, cliff), b + Vector2(0, cliff)]), Color8(120, 86, 56))
	# 절벽 그림(runner_tile_cliff, 옆에서 본 흙 · 바위 띠)이 있으면 두 면에 감는다 — 오른쪽 면은 조금 어둡게
	var cl := WrIcons.art("runner_tile_cliff")
	if cl != null:
		var run := BL / 3.0
		for fc: Array in [[l, b, Color(1, 1, 1)], [b, r, Color(0.78, 0.78, 0.8)]]:
			var a: Vector2 = fc[0]
			var e: Vector2 = fc[1]
			draw_polygon(PackedVector2Array([a, e, e + Vector2(0, cliff), a + Vector2(0, cliff)]), PackedColorArray([fc[2]]),
					PackedVector2Array([Vector2(0, 0), Vector2(run, 0), Vector2(run, 1), Vector2(0, 1)]), cl)
	draw_colored_polygon(sand, Color8(236, 214, 160))
	# 모래 그림(runner_tile_sand) — 마름모에 판 좌표로 UV 를 걸어 판과 같이 기울고 움직인다.
	# UV 가 1 을 넘으므로 텍스처 반복이 켜져 있어야 한다 — _ready 에서 노드 전체에 켠다(그리기 중간에
	# 켰다 끄면 소용없다: 반복 여부는 그리기 명령마다가 아니라 노드에 한 번 걸린다).
	var sd := WrIcons.art("runner_tile_sand")
	if sd != null:
		var k := 2.2   # 판 한 변에 무늬가 몇 번 반복되나의 역수 — 칸 두셋에 한 장
		var uv := PackedVector2Array([Vector2(-1.1, -1.1), Vector2(BL + 1.1, -1.1),
				Vector2(BL + 1.1, BL + 1.1), Vector2(-1.1, BL + 1.1)])
		for i in uv.size():
			uv[i] /= k
		draw_polygon(sand, PackedColorArray([Color(1, 1, 1, 0.85)]), uv, sd)
	var lawn := _diamond(-0.6, -0.6, BL + 0.6, BL + 0.6)
	draw_colored_polygon(lawn, Color8(120, 196, 110))
	# 잔디 그림(runner_tile_grass) — 모래와 같은 방식으로 판 좌표 UV(칸 셋에 한 장)
	var gr := WrIcons.art("runner_tile_grass")
	if gr != null:
		var guv := PackedVector2Array([Vector2(-0.6, -0.6), Vector2(BL + 0.6, -0.6), Vector2(BL + 0.6, BL + 0.6), Vector2(-0.6, BL + 0.6)])
		for i in guv.size():
			guv[i] /= 3.0
		draw_polygon(lawn, PackedColorArray([Color(0.74, 0.8, 0.66)]), guv, gr)   # 그림 그대로는 형광 연두라 칸 색이 묻힌다 — 눌러 깐다
	# 나무 — 판 바깥 둘레에 해시로 늘 같은 자리
	var spots := [[-0.75, 2.0], [-0.8, 6.5], [2.5, -0.75], [6.0, -0.8], [9.75, 3.0], [9.8, 7.0], [4.0, 9.8], [7.5, 9.75]]
	for s: Array in spots:
		var p := iso(s[0] * BL / 9.0, s[1] * BL / 9.0)
		_tree(p)


func _tree(p: Vector2) -> void:
	if WrIcons.stand_art(self, WrIcons.art("runner_tree"), p.x, p.y, 76.0, 84.0):
		return
	draw_rect(Rect2(p.x - 4, p.y - 24, 8, 24), Color8(120, 80, 50), true)
	draw_circle(p + Vector2(0, -38), 24, Color8(46, 150, 80))
	draw_circle(p + Vector2(-9, -46), 14, Color8(80, 190, 100))

# ---------- 칸 ----------


## 칸은 두께 있는 블록이다. 뒤에서 앞으로(열 + 행이 작은 것부터) 그려야 앞 블록이 뒤 블록을 덮는다.
func _draw_tiles() -> void:
	var order: Array = range(WrD.BOARD_SIZE)
	order.sort_custom(func(x, y):
		var a := WrD.grid_pos(x)
		var b := WrD.grid_pos(y)
		return a.x + a.y < b.x + b.y)
	for i: int in order:
		_draw_tile(g.cells[i])


func _tile_color(c: WrD.Cell) -> Color:
	if c.is_property():
		return WrIcons.mix(c.group_color(), Color.WHITE, 0.1)
	if c.is_corner():
		return Color8(255, 246, 214)
	return Color8(236, 240, 250)


func _draw_tile(c: WrD.Cell) -> void:
	var lift := 0.0
	if c.shake > 0.0:
		lift = sin(time * 40.0) * c.shake * 4.0
	if c.pulse > 0.0:
		lift -= c.pulse * 8.0
	var top := cell_diamond(c.index)
	for k in 4:
		top[k].y += lift
	var owned := c.owner >= 0
	var oc: Color = g.players[c.owner].color if owned else Color.WHITE
	var mine: bool = owned and not g.players[c.owner].ai
	var base := _tile_color(c)
	# 옆면 둘 — **땅을 가지면 옆면이 소유자 색이 된다**(칸 바깥쪽 띠 = 원본의 소유 띠).
	var side_l := WrIcons.darken(oc if owned else base, 0.18 if mine else 0.3)
	var side_r := WrIcons.darken(oc if owned else base, 0.32 if mine else 0.45)
	var d := Vector2(0, DEPTH)
	draw_colored_polygon(PackedVector2Array([top[3], top[2], top[2] + d, top[3] + d]), side_l)
	draw_colored_polygon(PackedVector2Array([top[2], top[1], top[1] + d, top[2] + d]), side_r)
	var col := base
	if owned:
		col = WrIcons.mix(base, oc, 0.22 if mine else 0.12)
	if hover_cell == c.index or info_cell == c.index:
		col = WrIcons.lighten(col, 0.25)
	draw_colored_polygon(top, col)
	# 윗면 앞쪽 가장자리 밝은 선 — 블록 두께가 읽히게
	draw_line(top[3], top[2], Color(1, 1, 1, 0.6), 2.0)
	draw_line(top[2], top[1], Color(1, 1, 1, 0.35), 2.0)
	# 테두리 — 내 땅 > AI 땅 > 빈 땅. 독점 · 랜드마크는 금빛
	var cen := c.index
	var edge := Color(0, 0, 0, 0.25)
	var ew := 1.5
	if owned:
		edge = oc
		ew = 5.0 if mine else 3.0
	if c.own_wave > 0.0:
		ew += c.own_wave * 6.0
	var loop := top.duplicate()
	loop.append(top[0])
	if mine:
		draw_polyline(loop, WrIcons.a(oc, 0.35 + 0.15 * sin(time * 2.2 + cen)), ew + 6.0, true)
	if owned:
		draw_polyline(loop, Color(0.05, 0.05, 0.1, 0.7), ew + 3.0, true)   # 어두운 밑선 — 칸과 소유자 색이 같아도 테두리가 읽힌다
	draw_polyline(loop, edge, ew, true)
	if owned and (c.has_landmark() or g.monopoly_boosted(c)):
		draw_polyline(loop, WrD.GOLD, 1.5, true)   # 독점 · 랜드마크는 소유자 색을 덮지 않고 금빛 실선만 얹는다
	if c.double_toll:
		draw_polyline(loop, WrIcons.a(WrD.RED, 0.55 + 0.35 * sin(time * 3.4 + cen)), 3.0, true)
	if picking and (not pick_filter.is_valid() or pick_filter.call(c)):
		draw_polyline(loop, WrIcons.a(WrD.GOLD, 0.6 + 0.4 * sin(time * 5.0 + cen * 0.4)), 5.0, true)
	var p := cell_center(c.index) + Vector2(0, lift)
	var uv := cell_box(c.index).get_center()
	if c.is_property():
		# 칸 위 글은 이름 · 금액 두 줄이고 **판 바닥에 눕혀** 쓴다(판과 같이 기울어진다).
		# 건물은 칸의 뒤쪽 모서리에 서므로 글은 앞쪽으로 조금 비켜 둔다.
		var tuv := uv - _back_uv(c.index) * LABEL_BACK
		WrIcons.push(self, _floor_xf(iso(tuv.x, tuv.y) + Vector2(0, lift), _is_row(c.index)))
		var gc := c.group_color()
		var oc2 := WrIcons.darken(gc, 0.45)
		# 글 폭은 칸 폭(판 1칸) 안 — 넘치면 줄인다. 넘치게 두면 옆 칸 이름과 붙어 한 단어처럼 읽힌다.
		WrIcons.text(self, c.name, 24, Color.WHITE, Rect2(-31, -30, 62, 30), 1, 10.0, 5, oc2)
		var price := WrD.m(g.toll(c)) if owned else WrD.m(c.price)
		var pc := Color.WHITE   # 금빛은 노랑 · 주황 칸에서 안 읽혔다
		if c.double_toll:
			price += " X2"
		WrIcons.text(self, price, 22, pc, Rect2(-31, 2, 62, 28), 1, 10.0, 5, oc2)
		WrIcons.pop(self)
	else:
		# 특수칸 그림은 랜드마크처럼 세운다(WrIcons.special_art) — 아래 끝을 칸 바닥에 붙여야 안 뜬다. 흔들지도 말 것.
		# 그림이 없으면 예전처럼 벡터 아이콘을 눌러서 바닥에 인쇄한다.
		var big := c.is_corner()
		var back := _back_uv(c.index)
		var buv := uv + back * 0.24
		var print_at := p + Vector2(0, -12.0) if big else iso(buv.x, buv.y) + Vector2(0, lift)
		var wd := 170.0 if big else 72.0
		var stand := _building_at(c.index)
		var stood := WrIcons.special_art(self, c.type, p.x, p.y + 30.0, 150.0, 130.0) if big \
				else WrIcons.special_art(self, c.type, stand.x, stand.y + lift + HH * LM_HALF * 2.0,
					HW * LM_HALF * (3.2 if c.type == WrD.T.CHANCE else 4.0), 62.0 if c.type == WrD.T.CHANCE else 76.0,
					c.type == WrD.T.CHANCE and _is_row(c.index))   # 황금열쇠: 조금 작게, 가로 줄(아래 · 위)에서는 칸 방향에 맞춰 뒤집는다
		if not stood:
			WrIcons.push(self, Transform2D(0.0, Vector2(1.0, HH / HW), 0.0, print_at))
			WrIcons.special(self, c.type, Rect2(-wd * 0.5, -wd * 0.5, wd, wd), time)
			WrIcons.pop(self)
		if big:
			WrIcons.text(self, c.name, 26, Color.WHITE, Rect2(p.x - 90, p.y + 30, 180, 34), 1, 12.0, 6, WrD.INK)
		else:
			var luv := uv - back * 0.34
			WrIcons.push(self, _floor_xf(iso(luv.x, luv.y) + Vector2(0, lift), _is_row(c.index)))
			WrIcons.text(self, c.name, 20, WrD.INK, Rect2(-31, -14, 62, 28), 1, 10.0)
			WrIcons.pop(self)


## 아래 변(행 8 — 하와이 줄)과 위 변(행 0 — 몰디브 줄)의 칸인가. 모서리 칸은 아니다.
func _is_row(i: int) -> bool:
	var gp := WrD.grid_pos(i)
	return (gp.x == 0 or gp.x == WrD.GRID - 1) and gp.y != 0 and gp.y != WrD.GRID - 1


## 판 바닥에 눕힌 글 좌표계. 둘 다 판의 축이라 글이 판 위에 칠해진 것처럼 기울어진다.
## - 왼쪽 · 오른쪽 변(서울 줄): 글이 오른쪽 위로 읽힌다(x = 판의 오른쪽 위 축).
## - 아래 · 위 변(하와이 · 몰디브 줄): **그것을 오른쪽으로 90도 돌린 것** — 글이 오른쪽 아래로 읽힌다.
##   두 변의 칸은 그 방향으로 길쭉하지 않아도, 이렇게 해야 칸 줄을 따라 같은 쪽으로 읽힌다(사용자 지정).
func _floor_xf(at: Vector2, row: bool) -> Transform2D:
	var up_right := Vector2(HW, -HH).normalized()
	var down_right := Vector2(HW, HH).normalized()
	if row:
		return Transform2D(down_right, -up_right, at)
	return Transform2D(up_right, down_right, at)


## 건물이 서는 쪽(판 좌표) — **칸의 뒤쪽 모서리**(화면에서 위). 앞쪽에 세우면 그 뒤의 글을 가린다.
## 아래 · 위 변은 칸의 오른쪽 위(-v), 왼쪽 · 오른쪽 변은 칸의 왼쪽 위(-u).
func _back_uv(i: int) -> Vector2:
	return Vector2(0, -1) if _is_row(i) else Vector2(-1, 0)

# ---------- 판 가운데 ----------


## 판 가운데는 비워 둔다 — 광장 · 이름 · 기금 · 라운드만.
const LOGO_W := 220.0   ## 판 가운데 "월드 러너" 글자 폭 상한(안쪽 원 폭 300 안에 테두리까지 들어가게)

func _draw_plaza() -> void:
	var c := iso(BL * 0.5, BL * 0.5)
	# 광장 그림(runner_plaza, 판과 같은 45° 로 내려다본 둥근 광장)이 있으면 타원 두 겹 대신 그것을 깐다
	var pz := WrIcons.art("runner_plaza")
	if pz != null:
		var pw := 640.0
		var ph := pw * HH / HW
		draw_texture_rect(pz, Rect2(c.x - pw * 0.5, c.y - ph * 0.5, pw, ph), false)
	else:
		WrIcons.fe(self, Color8(150, 210, 130), c.x - 300, c.y - 170, 600, 340)
		WrIcons.estroke(self, Color8(230, 220, 190), 10, c.x - 250, c.y - 142, 500, 284)
		WrIcons.estroke(self, Color8(230, 220, 190), 6, c.x - 150, c.y - 86, 300, 172)
	var f := UiKit.font()
	if dice_visible:
		_draw_center_panel(c)   # 주사위를 굴리는 동안은 로고를 빼서 겹치지 않게
		return
	var logo := "월드 러너"
	# 글자는 안쪽 원(폭 300) 안에 들어가야 한다 — 64 로 고정했더니 테두리 12 까지 더해 원 밖으로 삐져나왔다
	var size := 64.0
	var total := WrIcons.text_w(logo, size)
	if total > LOGO_W:
		size *= LOGO_W / total
		total = WrIcons.text_w(logo, size)
	var x := c.x - total / 2
	for i in logo.length():
		var ch := logo[i]
		var w := WrIcons.text_w(ch, size)
		var bob := sin(time * 2.2 + i * 0.6) * 3.0
		draw_string_outline(f, Vector2(x, c.y + 10 + bob), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size), 8, Color8(70, 50, 30, 200))
		draw_string(f, Vector2(x, c.y + 10 + bob), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size), WrIcons.mix(WrD.GOLD, Color8(255, 245, 210), 0.5 + 0.5 * sin(time * 2.0 + i)))
		x += w
	_draw_center_panel(c)


## 기금 판 — 판 가운데에서 유일하게 큰 숫자
func _draw_center_panel(c: Vector2) -> void:
	var pr := Rect2(c.x - 150, c.y - 128, 300, 70)
	WrIcons.fill_round(self, Color8(40, 34, 20, 230), pr, 14)
	WrIcons.stroke_round(self, WrD.GOLD, 2.5, pr, 14)
	WrIcons.text(self, "라운드 %d / %d   기금" % [g.round_n, WrD.MAX_ROUND], 17, WrIcons.a(WrD.GOLD, 0.85), Rect2(pr.position.x, pr.position.y + 4, pr.size.x, 24))
	WrIcons.text(self, WrD.won(int(roundf(g.fund_shown))), 32, WrD.WHITE, Rect2(pr.position.x, pr.position.y + 26, pr.size.x, 40))

# ---------- 서 있는 것(건물 · 깃발 · 말) ----------


## 건물과 말은 칸과 달리 **똑바로 선다**. 화면 아래에 있을수록 앞이므로 y 순으로 그린다.
func _draw_objects() -> void:
	var items: Array = []   # [y, 종류, 값]
	for c: WrD.Cell in g.cells:
		if c.owner >= 0 and c.is_property():
			items.append([_building_at(c.index).y, 0, c])
	for i in g.players.size():
		var p: WrGame.Player = g.players[i]
		if p.alpha > 0.01:
			items.append([token_point(p).y, 1, p])
	items.sort_custom(func(a, b): return a[0] < b[0])
	for it: Array in items:
		if it[1] == 0:
			_draw_building(it[2])
		else:
			_draw_token(it[2])


## 건물이 서는 자리 — 칸의 바깥쪽 끝(글은 안쪽에).
func _building_at(i: int) -> Vector2:
	# 칸의 바깥쪽 끝에서 조금 안쪽 — 판 가장자리에 걸치듯 선다
	var b := cell_box(i)
	var back := _back_uv(i)
	# 그 쪽 가장자리에서 조금 안쪽 — 칸의 길이가 쪽마다 다르니 판 좌표 크기에서 잰다
	var half := absf(back.x) * b.size.x * 0.5 + absf(back.y) * b.size.y * 0.5
	var uv := b.get_center() + back * (half - 0.36)
	return iso(uv.x, uv.y)


## 건물은 **판과 같은 각도로 기울어진 상자**다(바닥 마름모 + 옆면 둘 + 윗면). 단계마다 높이와 지붕이 다르고
## 색은 소유자 색 — 누구 땅인지가 건물 색으로 읽힌다. 랜드마크만은 금빛 받침 위에 그 도시의 도안을 세운다.
func _draw_building(c: WrD.Cell) -> void:
	var p := _building_at(c.index)
	var oc: Color = g.players[c.owner].color
	var pop := (1.0 - WrIcons._out_bounce(c.build_pop)) if c.build_pop > 0.0 else 0.0
	var grow := 1.0 - pop * 0.6
	# 건물 그림(runner_bld_*) — 랜드마크와 같은 길(원래 색 + 청록 부분만 소유자 색). 없으면 아래 벡터 상자.
	# 크기는 단계마다 키운다(별장 < 빌딩 < 호텔 < 랜드마크) — 한 칸에 서는 높이가 곧 통행료의 크기로 읽힌다.
	if c.level >= 1 and c.level <= 3:
		var bt := WrIcons.art(BLD_ART[c.level - 1])
		if bt != null:
			WrIcons.landmark_art(self, bt, p.x, p.y + HH * LM_HALF * 1.4, HW * LM_HALF * BLD_W[c.level - 1], oc, c.build_pop)
			return
	match c.level:
		0:
			# 땅만 가졌으면 깃발
			draw_line(p, p + Vector2(0, -50), Color8(80, 70, 60), 3.0)
			draw_colored_polygon(PackedVector2Array([p + Vector2(1, -50), p + Vector2(30, -42), p + Vector2(1, -34)]), oc)
		1:
			# 별장 — 낮은 상자 + 박공지붕
			var top := _iso_box(p, 0.24, 18.0 * grow, oc, true)
			var apex := p + Vector2(0, -18.0 * grow - 20.0 * grow)
			draw_colored_polygon(PackedVector2Array([top[3], top[2], apex]), WrIcons.darken(oc, 0.05))
			draw_colored_polygon(PackedVector2Array([top[2], top[1], apex]), WrIcons.darken(oc, 0.3))
			draw_colored_polygon(PackedVector2Array([top[0], top[3], apex]), WrIcons.lighten(oc, 0.2))
		2:
			_iso_box(p, 0.22, 44.0 * grow, oc, false, 3)
		3:
			var top := _iso_box(p, 0.27, 62.0 * grow, oc, false, 4)
			draw_colored_polygon(top, WrD.GOLD)   # 호텔 — 금빛 옥상
			draw_line(p + Vector2(0, -62.0 * grow), p + Vector2(0, -62.0 * grow - 18), WrD.GOLD, 2.0)
			draw_circle(p + Vector2(0, -62.0 * grow - 20), 3.0, Color8(255, 90, 90))
		_:
			# 도안이 없는 도시는 기본 첨탑 그림(runner_lm_generic)
			var tex := WrIcons.art("runner_lm_" + (c.landmark if c.landmark != "" else "generic"))
			if tex != null:
				# 그림은 받침대까지 그려져 있다 — 금빛 받침 · 그림자 없이 받침 앞 꼭짓점을 칸 바닥에 붙인다(사용자 결정:
				# 받침 위에 얹으면 떠 보인다). 받침은 건물 자리 둘레 반폭 LM_HALF 칸 마름모 안에 든다
				WrIcons.landmark_art(self, tex, p.x, p.y + HH * LM_HALF * 2.0, HW * LM_HALF * 4.0, oc, c.build_pop)
			else:
				_iso_box(p, 0.32, 10.0, WrD.GOLD, false)
				WrIcons.building(self, WrD.MAX_LEVEL, p.x, p.y - 10.0, 64.0, 44.0, oc, c.build_pop, c.landmark)


## 건물 그림 이름과 폭(LM_HALF 칸 대비) — 별장 · 빌딩 · 호텔. 랜드마크는 4.0 이다.
const BLD_ART := ["runner_bld_villa", "runner_bld_building", "runner_bld_hotel"]
const BLD_W := [2.4, 2.6, 3.0]

## 바닥 중심 p 에 판과 같은 각도의 상자를 세운다. k = 바닥 크기(칸 대비), h = 높이.
## 윗면 네 점을 돌려준다(지붕을 얹으라고). rows > 0 이면 앞 두 면에 창문 줄.
func _iso_box(p: Vector2, k: float, h: float, col: Color, plain: bool, rows: int = 0) -> PackedVector2Array:
	var hw := HW * k
	var hh := HH * k
	var n := p + Vector2(0, -hh)
	var e := p + Vector2(hw, 0)
	var s := p + Vector2(0, hh)
	var w := p + Vector2(-hw, 0)
	var up := Vector2(0, -h)
	draw_colored_polygon(PackedVector2Array([w, s, s + up, w + up]), WrIcons.darken(col, 0.08))
	draw_colored_polygon(PackedVector2Array([s, e, e + up, s + up]), WrIcons.darken(col, 0.32))
	var top := PackedVector2Array([n + up, e + up, s + up, w + up])
	draw_colored_polygon(top, WrIcons.lighten(col, 0.25))
	var line := WrIcons.darken(col, 0.5)
	draw_polyline(PackedVector2Array([w + up, w, s, e, e + up]), line, 1.5, true)
	draw_line(s, s + up, line, 1.5, true)
	if not plain and rows > 0:
		var glass := Color8(220, 236, 255, 230)
		for r in rows:
			var y := -h * (r + 0.6) / (rows + 0.4)
			for t in [0.3, 0.7]:
				var a := w.lerp(s, t) + Vector2(0, y)
				var b := s.lerp(e, t) + Vector2(0, y)
				draw_line(a + Vector2(-3, 0), a + Vector2(3, 3), glass, 4.0)
				draw_line(b + Vector2(-3, 3), b + Vector2(3, 0), glass, 4.0)
	return top


func _draw_token(p: WrGame.Player) -> void:
	var pt := token_point(p)
	var active := scr == Scr.PLAY and g.current() == p and not g.over
	# 벡터 말은 내 말을 크기로만 구분한다. 그림 말은 넷이 같은 크기 — 옷 색이 이미 갈라 준다(사용자 결정)
	var big := not p.ai and WrIcons.art("runner_char_%d" % p.face) == null
	var r := (29.0 if big else 24.0) * p.scale
	WrIcons.token(self, pt.x, pt.y - r * 1.1, r, p.color, p.squash, active, p.emote_kind, time + p.id, p.alpha, p.face, true)

# ---------- 화면에 붙는 것 ----------


func _rank_of(p: WrGame.Player) -> int:
	var k := 1
	for q: WrGame.Player in g.players:
		if q != p and (q.alive and not p.alive or (q.alive == p.alive and g.net_worth(q) > g.net_worth(p))):
			k += 1
	return k


func _draw_hud() -> void:
	for i in g.players.size():
		_draw_player_card(g.players[i], card_rect(i))
	if wide():
		UiKit.button(self, vs, "hub", "runner", time, "나가기")   # 다른 게임과 같은 자리 · 이름 · 단추(예전엔 상태창 아래 "그만하기")
		UiKit.button(self, vs, "vol", "runner", time)
	else:
		_draw_small_btn(_menu_rect(), "나가기", Color8(20, 40, 80, 200))
		_draw_small_btn(_vol_play_rect(), "설정", Color8(20, 40, 80, 200))
	_draw_small_btn(_speed_rect(), "속도 x%d" % int(speed), Color8(20, 40, 80, 200))
	if picking:
		var hr := Rect2(vs.x * 0.5 - 170, view.position.y + 8, 340, 48)
		WrIcons.fill_round(self, Color8(20, 30, 60, 220), hr, 24)
		WrIcons.stroke_round(self, WrD.GOLD, 2.0, hr, 24)
		WrIcons.text(self, "갈 칸을 고릅니다", FS_BODY, WrD.GOLD, hr)
	if dice_visible and (dice_rolling or dice_glow > 0.0 or dice_rolled and buttons.is_empty()):
		var ds := 96.0
		var dc := dice_r.get_center()
		if dice_glow > 0.0:
			WrIcons.glow_round(self, WrD.GOLD, Rect2(dc.x - ds - 20, dc.y - ds * 0.7, (ds + 20) * 2, ds * 1.4), 24, 22, dice_glow * 1.6)
		WrIcons.dice(self, dc - Vector2(ds * 0.62, 0), ds, die1, die_rot1, die_scale)
		WrIcons.dice(self, dc + Vector2(ds * 0.62, 0), ds, die2, die_rot2, die_scale)
		if not dice_rolling and die1 == die2:
			WrIcons.text(self, "더블", FS_SUB, WrD.GOLD, Rect2(dc.x - 100, dc.y + ds * 0.55, 200, 36), 1, 14.0, 5)
	# 단추 — 굴리기는 가운데 큰 원, 나머지는 한 줄
	var n := buttons.size()
	if n == 1 and buttons[0].get("round", false):
		var c := action_r.get_center()
		buttons[0].rect = Rect2(c - Vector2(86, 86), Vector2(172, 172)).grow(-6)
		_draw_round_button(buttons[0], c)
	elif n > 0:
		var gp := 12.0
		var w := (action_r.size.x - gp * (n - 1)) / n
		for i in n:
			buttons[i].rect = Rect2(action_r.position.x + i * (w + gp), action_r.position.y + 10, w, action_r.size.y - 20)
		for b: Dictionary in buttons:
			_draw_button(b)
	elif prompt != "":
		var pr := Rect2(vs.x * 0.5 - 200, action_r.get_center().y - 26, 400, 52)
		WrIcons.fill_round(self, Color8(20, 30, 60, 200), pr, 26)
		WrIcons.text(self, prompt, FS_BODY, WrD.WHITE, pr.grow(-10), 1, 14.0)


func _draw_round_button(b: Dictionary, c: Vector2) -> void:
	var r: float = 80.0 * (1.0 - b.press * 0.08) * (0.9 + 0.1 * e_out_back(b.inn))
	var pulse := 0.5 + 0.5 * sin(time * 4.0)
	draw_circle(c + Vector2(0, 8), r, Color(0, 0, 0, 0.3))
	draw_circle(c, r + 10 + pulse * 6, WrIcons.a(WrD.GOLD, 0.25))
	draw_circle(c, r, Color8(200, 40, 60))
	draw_circle(c + Vector2(0, -6), r - 8, Color8(240, 80, 90))
	WrIcons.fe(self, Color(1, 1, 1, 0.35), c.x - r * 0.55, c.y - r * 0.8, r * 1.1, r * 0.5)
	draw_arc(c, r, 0, TAU, 48, Color8(120, 20, 40), 4.0, true)
	WrIcons.text(self, "굴리기", 38, Color.WHITE, Rect2(c.x - r, c.y - 30, r * 2, 50), 1, 20.0, 6, Color8(120, 20, 40))
	WrIcons.text(self, "Space", 16, Color(1, 1, 1, 0.7), Rect2(c.x - r, c.y + 20, r * 2, 24))


## 판 위 작은 단추(그만하기 · 속도) — 다섯 게임 같은 입체 단추(UiKit).
func _draw_small_btn(r: Rect2, label: String, col: Color) -> void:
	UiKit.plain(self, r, label, Color(col.r, col.g, col.b).lightened(0.25), "runner", time, true, FS_SMALL)


## 플레이어 패널(사용자가 보내 준 모바일 보드게임 상태창 모양 — 11-08):
##   왼쪽 큰 원형 순위 배지 · 가운데 두 줄(금색 보유 현금 + "현금" 꼬리표 / 분홍 총자산 + "총자산" 꼬리표) · 아랫줄 상태 ·
##   오른쪽 위로 튀어나온 초상 액자(이름 꼬리표 · 오른쪽 아래 동그라미 = 가진 도시 수). 어느 모서리든 같은 방향으로 그린다.
func _draw_player_card(p: WrGame.Player, r: Rect2) -> void:
	var active := g.current() == p and not g.over and scr == Scr.PLAY
	var al := 1.0 if p.alive else 0.45
	var pw := 98.0                                   # 초상 액자 폭
	var body := Rect2(r.position.x + 44, r.position.y + 30, r.size.x - 44 - pw * 0.55, r.size.y - 36)
	if active:
		WrIcons.glow_round(self, p.color, body, 12, 8 + (0.5 + 0.5 * sin(time * 3.0)) * 8, 1.2)
	# 몸통 띠 — 어두운 바탕에 플레이어 색이 살짝, 위에 밝은 선
	WrIcons.fill_round_grad(self, WrIcons.a(WrIcons.mix(Color8(34, 38, 66), p.color, 0.3 if active else 0.16), 0.95 * al),
			WrIcons.a(Color8(16, 18, 36), 0.95 * al), body, 12)
	WrIcons.stroke_round(self, WrIcons.a(WrIcons.mix(p.color, Color.WHITE, 0.3), (1.0 if active else 0.55) * al), 2.4 if active else 1.4, body, 12)
	draw_line(body.position + Vector2(14, 2), Vector2(body.end.x - 14, body.position.y + 2), WrIcons.a(Color.WHITE, 0.35 * al), 2.0)
	# 초상 액자 — 몸통 위로 튀어나온다
	var pc := Rect2(r.end.x - pw - 4, r.position.y + 4, pw, r.size.y - 12)
	WrIcons.fill_round_grad(self, WrIcons.a(WrIcons.mix(p.color, Color.WHITE, 0.5), al), WrIcons.a(WrIcons.mix(p.color, Color.BLACK, 0.2), al), pc, 12)
	WrIcons.stroke_round(self, WrIcons.a(Color8(255, 226, 150), al), 3.0, pc, 12)
	WrIcons.token(self, pc.get_center().x, pc.get_center().y + 14, 34, p.color, 0.0, false, p.emote_kind, time + p.id, al, p.face)
	# 이름 꼬리표 — 액자 왼쪽 위
	var nt := Rect2(pc.position.x - 6, pc.position.y - 2, pc.size.x * 0.78, 26)
	WrIcons.fill_round(self, WrIcons.a(Color8(20, 20, 40), 0.85 * al), nt, 8)
	WrIcons.text(self, p.name, 18, WrIcons.a(WrD.WHITE, al), nt.grow(-3), 1, 11.0)
	# 가진 도시 수 — 액자 오른쪽 아래 동그라미
	var oc := Vector2(pc.end.x - 10, pc.end.y - 10)
	draw_circle(oc, 18, WrIcons.a(Color8(36, 40, 80), al))
	draw_arc(oc, 18, 0, TAU, 24, WrIcons.a(Color8(255, 226, 150), al), 2.0, true)
	WrIcons.text(self, str(g.owned(p.id).size()), 18, WrIcons.a(WrD.WHITE, al), Rect2(oc - Vector2(16, 12), Vector2(32, 24)), 1, 10.0)
	# 순위 배지 — 왼쪽 큰 원(살아 있으면 순위, 아니면 상태)
	var bc := Vector2(r.position.x + 46, body.get_center().y + 4)
	var rad := 42.0
	var rank_c := Color8(214, 52, 52) if _rank_of(p) == 1 else Color8(170, 40, 50)
	draw_circle(bc + Vector2(0, 3), rad, Color(0, 0, 0, 0.35 * al))
	draw_circle(bc, rad, WrIcons.a(rank_c.darkened(0.25), al))
	draw_circle(bc, rad * 0.82, WrIcons.a(rank_c, al))
	draw_circle(bc + Vector2(-rad * 0.25, -rad * 0.3), rad * 0.35, Color(1, 1, 1, 0.12 * al))
	draw_arc(bc, rad, 0, TAU, 40, WrIcons.a(Color8(255, 226, 150), al), 3.0, true)
	var st := "%d위" % _rank_of(p)
	var sc := Color.WHITE
	if not p.alive:
		st = "파산"
	WrIcons.text(self, st, 30 if p.alive else 22, WrIcons.a(sc, al), Rect2(bc - Vector2(rad, 20), Vector2(rad * 2, 40)), 1, 14.0, 4)
	# 두 줄 — 보유 현금 · 총자산, 오른쪽에 꼬리표
	var tx := bc.x + rad + 8
	var tw := pc.position.x - 8 - tx
	var lw := 54.0
	var row1 := Rect2(tx, body.position.y + 4, tw - lw - 4, 32)
	var row2 := Rect2(tx, body.position.y + 38, tw - lw - 4, 28)
	WrIcons.text(self, WrD.won(int(roundf(p.shown_cash))), FS_SUB, WrIcons.a(WrD.BAD if p.cash <= 20 else WrD.GOLD, al), row1, 2, 14.0, 4)
	WrIcons.text(self, WrD.m(g.net_worth(p)), FS_SMALL + 2, WrIcons.a(Color8(255, 120, 140), al), row2, 2, 12.0, 3)
	for k in 2:
		var lr := Rect2(row1.end.x + 4, (row1 if k == 0 else row2).position.y + 4, lw, 24)
		WrIcons.fill_round(self, WrIcons.a(Color8(70, 74, 110), 0.9 * al), lr, 6)
		WrIcons.text(self, "현금" if k == 0 else "총자산", 15, WrIcons.a(Color8(230, 234, 255), al), lr, 1, 10.0)
	# 아랫줄 — 상태(무인도 · 우주여행 · 탈출권)
	var sub := ""
	var subc := WrD.DIM
	if p.alive and p.jail > 0:
		sub = "무인도 %d턴" % p.jail
		subc = WrD.SEA
	elif p.alive and p.pending_space:
		sub = "우주여행 준비"
		subc = WrD.ACCENT
	elif p.alive and p.escapes > 0:
		sub = "탈출권 %d장" % p.escapes
		subc = WrD.GOLD
	if sub != "":
		WrIcons.text(self, sub, 16, WrIcons.a(subc, al), Rect2(tx, body.end.y - 26, tw, 22), 0, 10.0)

# ---------- 단추 ----------


func _draw_button(b: Dictionary) -> void:
	var r: Rect2 = b.rect
	if r.size.x <= 1.0:
		return
	var in_t := e_out_back(b.inn)
	var lift: float = b.hover * 3.0 - b.press * 4.0
	var sc := 0.92 + 0.08 * in_t
	var rr := Rect2(r.position.x + r.size.x * (1 - sc) / 2, r.position.y - lift + r.size.y * (1 - sc) / 2, r.size.x * sc, r.size.y * sc)
	var rad := 14.0
	var al := minf(1.0, b.inn * 1.4)
	var c: Color = b.col if b.enabled else Color8(60, 66, 88)
	if b.primary and b.enabled:
		WrIcons.glow_round(self, c, rr, rad, 7 + b.hover * 8 + sin(time * 3.0) * 2, 1.0)
	# 몸통은 다섯 게임 같은 입체 단추(UiKit) — 글(위 큰 글 · 아래 작은 글)은 이 게임이 얹는다
	if al > 0.05:
		UiKit.draw(self, rr, "menu", "", c, Color(1, 1, 1), UiKit.theme("runner"), b.hover > 0.5 and b.enabled, time)
	var has_sub := String(b.sub) != ""
	var lab_r := Rect2(rr.position.x + 6, rr.position.y + rr.size.y * 0.06, rr.size.x - 12, rr.size.y * 0.56) if has_sub else rr.grow(-6)
	WrIcons.text(self, b.label, minf(FS_SUB, rr.size.y * 0.42), WrIcons.a(Color.WHITE if b.enabled else WrD.DIM, al), lab_r, 1, 12.0)
	if has_sub:
		WrIcons.text(self, b.sub, FS_TINY, WrIcons.a(Color8(235, 240, 255), al * 0.75),
				Rect2(rr.position.x + 6, rr.position.y + rr.size.y * 0.56, rr.size.x - 12, rr.size.y * 0.34), 1, 10.0)

# ---------- 배너 ----------


func _draw_banner() -> void:
	if banner_t <= 0.0 or banner_text == "":
		return
	var t := banner_t
	var in_t := minf(1.0, (1.0 - maxf(0.0, t - 0.25)) * 4.0)
	var appear := e_out_quint(minf(1.0, in_t))
	var fade := t / 0.25 if t < 0.25 else 1.0
	var h := maxf(110.0, vs.y * 0.1)
	var w := minf(vs.x * 0.86, vs.x - (card_w() + 30.0) * 2.0) if wide() else vs.x * 0.86   # 가로 화면은 위 상태창 사이 — 판을 덮지 않게
	var x := vs.x / 2 - w / 2 + (1.0 - appear) * vs.x * 0.35
	var r := Rect2(x, 16.0 if wide() else view.position.y + view.size.y * 0.3, w, h)
	var pts := WrIcons.rr_pts(r, 16)
	var cols := PackedColorArray()
	for p in pts:
		var k := (p.x - r.position.x) / r.size.x
		cols.append(WrIcons.a(WrIcons.darken(banner_col, lerpf(0.55, 0.2, k)), fade * 0.92))
	draw_polygon(pts, cols)
	WrIcons.stroke_round(self, WrIcons.a(WrIcons.lighten(banner_col, 0.4), fade), 2.0, r, 16)
	WrIcons.glow_round(self, banner_col, r, 16, 12, fade)
	var has_sub := banner_sub != ""
	WrIcons.text(self, banner_text, FS_HUGE, WrIcons.a(Color.WHITE, fade),
			Rect2(r.position.x + 10, r.position.y + h * 0.06, r.size.x - 20, h * 0.55) if has_sub else r, 1, 20.0, 5, Color(0, 0, 0, 0.4 * fade))
	if has_sub:
		WrIcons.text(self, banner_sub, FS_SUB, WrIcons.a(Color8(240, 245, 255), fade * 0.9),
				Rect2(r.position.x + 10, r.position.y + h * 0.6, r.size.x - 20, h * 0.32), 1, 12.0)

# ---------- 창 ----------


func _modal_rect(m: Modal) -> Rect2:
	var w := minf(620.0, vs.x - 40.0)
	var h := 360.0
	if m.cell != null:
		h = 670.0
	if not m.chance.is_empty():
		h = 540.0
	if m.buttons.is_empty():
		h -= 80.0
	if m.vertical:
		h = 220.0 + m.buttons.size() * 82.0
	h = minf(h, vs.y - 40.0)
	return Rect2(vs.x / 2 - w / 2, vs.y / 2 - h / 2, w, h)


func _layout_modal_buttons(m: Modal) -> void:
	var n := m.buttons.size()
	if n == 0:
		return
	var mr := _modal_rect(m)
	if m.vertical:
		var bh := 72.0
		var gp := 10.0
		var y0 := mr.end.y - 20 - (n * bh + (n - 1) * gp)
		for i in n:
			m.buttons[i].rect = Rect2(mr.position.x + 22, y0 + i * (bh + gp), mr.size.x - 44, bh)
		return
	var gp := 12.0
	var w := (mr.size.x - 40 - gp * (n - 1)) / n
	var h := 76.0
	for i in n:
		m.buttons[i].rect = Rect2(mr.position.x + 20 + i * (w + gp), mr.end.y - h - 20, w, h)


func _draw_modal(m: Modal) -> void:
	_layout_modal_buttons(m)
	var t := e_out_back(minf(1.0, m.t))
	draw_rect(Rect2(Vector2.ZERO, vs), Color8(6, 8, 18, int(150 * minf(1.0, m.t * 1.4))), true)
	var r := _modal_rect(m)
	var k := 0.86 + 0.14 * t
	var c := r.get_center()
	WrIcons.push(self, Transform2D(0.0, Vector2(k, k), 0.0, c - c * k))
	WrIcons.shadow(self, r, 20, 10, 1.2)
	WrIcons.fill_round_grad(self, Color8(44, 52, 92, 248), Color8(26, 32, 60, 248), r, 20)
	WrIcons.stroke_round(self, WrIcons.a(m.accent, 0.86), 2.0, r, 20)
	WrIcons.glow_round(self, m.accent, r, 20, 14, 0.9)
	var y := r.position.y + 18
	if m.title != "":
		WrIcons.text(self, m.title, FS_TITLE, WrD.WHITE, Rect2(r.position.x + 20, y, r.size.x - 40, 44))
		y += 52
	if not m.chance.is_empty():
		_draw_chance_card(m, Rect2(r.position.x + 40, y, r.size.x - 80, 280))
		y += 292
	elif m.cell != null:
		var cw := 360.0
		_draw_city_card(m.cell, Rect2(r.get_center().x - cw / 2, y, cw, 400))
		y += 412
	if m.body != "":
		WrIcons.text_wrap(self, m.body, FS_BODY, WrIcons.a(WrD.WHITE, 0.88), Rect2(r.position.x + 24, y, r.size.x - 48, 84))
	if m.who != null and m.buttons.is_empty():
		WrIcons.text(self, m.who.name + " 의 선택", FS_SMALL, WrIcons.a(m.who.color, 0.94),
				Rect2(r.position.x, r.end.y - 40, r.size.x, 28))
	WrIcons.pop(self)
	for b: Dictionary in m.buttons:
		_draw_button(b)


func _draw_city_card(c: WrD.Cell, r: Rect2) -> void:
	WrIcons.fill_round_grad(self, Color8(250, 252, 255), Color8(222, 228, 244), r, 16)
	WrIcons.paper(self, r)
	var band_h := r.size.y * 0.24
	var pts := WrIcons.rr_pts(r, 16)
	var cols := PackedColorArray()
	var gc := c.group_color()
	for i in pts.size():
		pts[i].y = minf(pts[i].y, r.position.y + band_h)
		cols.append(WrIcons.lighten(gc, 0.25).lerp(gc, (pts[i].y - r.position.y) / band_h))
	draw_polygon(pts, cols)
	WrIcons.stroke_round(self, gc, 2.4, r, 16)
	WrIcons.flag(self, c.flag, Rect2(r.position.x + 16, r.position.y + band_h * 0.2, 84, 56))
	WrIcons.text(self, c.name, FS_TITLE, Color.WHITE, Rect2(r.position.x + 112, r.position.y + 10, r.size.x - 124, 44), 0, 18.0,
			4, Color(0, 0, 0, 0.3))
	var sub: String = c.country if c.group == "" else (WrD.GROUPS[c.group][0] if c.country == c.name else c.country + ", " + WrD.GROUPS[c.group][0])
	WrIcons.text(self, sub, FS_SMALL, Color(1, 1, 1, 0.9), Rect2(r.position.x + 112, r.position.y + 56, r.size.x - 124, 24), 0, 11.0)
	var y := r.position.y + band_h + 10
	if c.double_toll:
		var chip := Rect2(r.end.x - 130, y, 116, 28)
		WrIcons.fill_round(self, Color8(238, 68, 68), chip, 14)
		WrIcons.text(self, "통행료 2배", FS_SMALL, Color.WHITE, chip)
	WrIcons.text(self, "매입가  " + WrD.won(c.price), FS_SUB, WrD.INK, Rect2(r.position.x + 18, y, r.size.x - 160, 30), 0)
	y += 40
	if c.type == WrD.T.SPOT:
		WrIcons.text(self, "관광지, 건물 건설 불가", FS_BODY, WrD.INK_SOFT, Rect2(r.position.x + 18, y, r.size.x - 36, 28), 0)
		y += 34
		WrIcons.text(self, "통행료 = %s x 보유 관광지 수" % WrD.m(c.tolls[0]), FS_BODY, WrD.INK, Rect2(r.position.x + 18, y, r.size.x - 36, 28), 0)
	else:
		for i in WrD.MAX_LEVEL + 1:
			var cur := c.owner >= 0 and c.level == i
			var lm := i == WrD.MAX_LEVEL
			var row := Rect2(r.position.x + 12, y, r.size.x - 24, 34)
			if cur:
				WrIcons.fill_round(self, WrIcons.a(WrD.GOLD if lm else gc, 0.37 if lm else 0.22), row, 8)
			var col := WrD.INK if cur else (WrD.GOLD_DEEP if lm else WrD.INK_SOFT)
			var label: String = WrD.landmark_name(c.landmark) if lm and c.landmark != "" else WrD.LEVEL_NAMES[i]
			WrIcons.text(self, label, FS_BODY, col, Rect2(row.position.x + 10, row.position.y, 150, row.size.y), 0, 12.0)
			WrIcons.text(self, WrD.m(c.tolls[i]), FS_BODY, col, Rect2(row.position.x, row.position.y, row.size.x - 112, row.size.y), 2)
			if i > 0:
				WrIcons.text(self, "건설 " + WrD.m(c.build_cost[i - 1]), FS_TINY, WrD.GOLD_DEEP if lm else WrD.INK_SOFT,
						Rect2(row.position.x, row.position.y, row.size.x - 10, row.size.y), 2)
			y += 36
	if c.owner >= 0:
		var op: WrGame.Player = g.players[c.owner]
		var orr := Rect2(r.position.x + 12, r.end.y - 46, r.size.x - 24, 34)
		WrIcons.fill_round(self, WrIcons.a(op.color, 0.24), orr, 8)
		WrIcons.text(self, "소유: %s   지금 통행료 %s" % [op.name, WrD.m(g.toll(c))], FS_SMALL, WrD.INK, orr, 1, 11.0)
	elif c.group != "":
		WrIcons.text(self, "독점하면 통행료 2배, 랜드마크는 재방문이나 출발 칸에서", FS_TINY - 1, WrD.INK_SOFT,
				Rect2(r.position.x + 8, r.end.y - 36, r.size.x - 16, 26), 1, 10.0)


func _draw_chance_card(m: Modal, r: Rect2) -> void:
	var f := m.flip
	# 0 → 0.5 : 뒷면이 납작해지고, 0.5 → 1 : 앞면이 펼쳐진다
	var sx := maxf(0.03, 1.0 - f * 2.0 if f < 0.5 else (f - 0.5) * 2.0)
	var c := r.get_center()
	WrIcons.push(self, Transform2D(0.0, Vector2(sx, 1.0), 0.0, Vector2(c.x - c.x * sx, 0.0)))
	if f < 0.5:
		WrIcons.fill_round_grad(self, Color8(214, 152, 20), Color8(150, 100, 10), r, 16)
		WrIcons.stroke_round(self, WrD.GOLD, 2.4, r, 16)
		WrIcons.special(self, WrD.T.CHANCE, Rect2(c.x - 60, c.y - 70, 120, 130), time)
		WrIcons.text(self, "황금열쇠", FS_TITLE, Color8(255, 250, 220), Rect2(r.position.x, r.end.y - 60, r.size.x, 40))
	else:
		WrIcons.fill_round_grad(self, Color8(252, 250, 240), Color8(232, 226, 206), r, 16)
		WrIcons.stroke_round(self, WrD.GOLD_DEEP, 2.4, r, 16)
		WrIcons.special(self, WrD.T.CHANCE, Rect2(c.x - 40, r.position.y + 10, 80, 84), time)
		WrIcons.text_wrap(self, String(m.chance[2]), FS_SUB, Color8(40, 36, 30), Rect2(r.position.x + 22, r.position.y + 100, r.size.x - 44, r.size.y - 120))
	WrIcons.pop(self)

# ---------- 칸 정보 ----------


func _draw_info() -> void:
	var i := hover_cell if hover_cell >= 0 else info_cell
	if i < 0 or modal != null:
		return
	var c: WrD.Cell = g.cells[i]
	if not c.is_property():
		return
	var l1 := "%s  (%s)%s" % [c.name, c.country, "   통행료 2배 지역" if c.double_toll else ""]
	var l2 := ("소유 %s, %s, 통행료 %s" % [g.players[c.owner].name, WrD.LEVEL_NAMES[c.level], WrD.won(g.toll(c))]) if c.owner >= 0 \
			else ("빈 땅, 매입가 " + WrD.won(c.price))
	var l3: String
	if c.type != WrD.T.CITY:
		l3 = "관광지 통행료 %s x 보유 수" % WrD.won(c.tolls[0])
	elif c.level < WrD.HOTEL_LEVEL:
		l3 = "다음 건설 %s %s" % [WrD.LEVEL_NAMES[c.level + 1], WrD.won(c.build_cost[c.level])]
	elif c.level == WrD.HOTEL_LEVEL:
		l3 = "다시 오면 랜드마크 " + WrD.won(c.build_cost[WrD.HOTEL_LEVEL])
	else:
		l3 = "랜드마크 완성, 인수 불가"
	var w := minf(600.0, vs.x - 16.0)
	var h := 140.0
	var sp := to_screen(cell_center(i))   # 칸은 월드에 있으니 화면 자리로 바꿔서 그 옆에 띄운다
	var x := clampf(sp.x - w / 2, 8, vs.x - w - 8)
	var y := sp.y + 50 if sp.y < view.get_center().y else sp.y - h - 50
	y = clampf(y, view.position.y, view.end.y - h)
	var r := Rect2(x, y, w, h)
	WrIcons.fill_round(self, Color8(18, 22, 44, 240), r, 12)
	WrIcons.stroke_round(self, c.group_color(), 2.0, r, 12)
	WrIcons.text(self, l1, FS_BODY, WrD.WHITE, Rect2(r.position.x + 16, r.position.y + 10, r.size.x - 32, 36), 0, 14.0)
	WrIcons.text(self, l2, FS_SMALL, WrD.DIM, Rect2(r.position.x + 16, r.position.y + 54, r.size.x - 32, 32), 0, 13.0)
	WrIcons.text(self, l3, FS_SMALL, WrIcons.a(WrD.DIM, 0.8), Rect2(r.position.x + 16, r.position.y + 94, r.size.x - 32, 32), 0, 13.0)

# ---------- 시작 · 결과 · 그만두기 ----------


func _draw_setup() -> void:
	# 게임 이름 — 다섯 게임 같은 방식(UiKit.title)
	UiKit.title(self, vs, "runner", "월드 러너", "세계 도시를 사고 지어 상대를 파산시킵니다", time)
	var rth := UiKit.theme("runner")
	# 왼쪽 — 이번 판에 나올 말들(사람 · AI)
	var humans := 0
	for i in setup_count:
		var sx := (vs.x * 0.3 if wide() else vs.x * 0.5) + (i - (setup_count - 1) * 0.5) * 110.0
		WrIcons.token(self, sx, 420.0, 34, WrD.PLAYER_COLORS[i], 0.0, false, 1, time + i, 1.0, WrGame.face_for(setup_ai, i), true)
		WrIcons.text(self, "AI" if setup_ai[i] else "나", FS_SMALL, WrD.WHITE, Rect2(sx - 50, 470, 100, 30), 1, 10.0, 4)
		if not setup_ai[i]:
			humans += 1
	# 오른쪽 메뉴 — 다섯 게임 같은 구조(모드 · 도감 · 도감 · 순위)
	if not setup_open:
		for j in 1:
			var mb: Dictionary = setup_btns[9 + j]
			var mr: Rect2 = UiKit.menu_rect(vs, j)
			var label := "플레이어 %d명 (사람 %d)" % [setup_count, humans] if j == 0 else String(mb.label)
			UiKit.menu(self, mr, label, mb.col, "runner", time)
		UiKit.button(self, vs, "start", "runner", time, "게임 시작")
		UiKit.button(self, vs, "hub", "runner", time)
		UiKit.button(self, vs, "vol", "runner", time)
		WrRec.load_()
		if WrRec.plays > 0:
			UiKit.record_line(self, vs, "%d판 %d승" % [WrRec.plays, WrRec.wins])
		UiKit.key_hint(self, vs, "Space 시작   Tab 속도   Esc 게임 선택")
		UiKit.plain(self, _rules_rect(), "규칙", UiKit.theme("runner").hub, "runner", time, true, 24)
		book.draw(self, vs, time)
		rules.draw(self, vs, time)
		return
	# 플레이어 설정 창 — 가운데에 겹쳐 뜬다
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.55))
	var cw := minf(560.0, vs.x * 0.5 - 60.0) if wide() else minf(600.0, vs.x - 60.0)
	var pcx := _setup_panel_x()
	var top := _setup_top()
	var panel := Rect2(pcx - cw / 2, top - 86, cw, 4 * 92 + 190)
	WrIcons.fill_round_grad(self, Color8(40, 48, 86, 236), Color8(24, 30, 58, 236), panel, 20)
	WrIcons.stroke_round(self, Color(1, 1, 1, 0.35), 1.4, panel, 20)
	WrIcons.text(self, "플레이어 %d명" % setup_count, FS_TITLE, WrD.WHITE, Rect2(panel.position.x + 26, top - 66, 300, 50), 0)
	for i in 4:
		var on := i < setup_count
		var rr := Rect2(panel.position.x + 20, top + i * 92 + 6, cw - 40, 74)
		WrIcons.fill_round(self, WrIcons.a(WrIcons.mix(WrD.PANEL, WrD.PLAYER_COLORS[i], 0.2) if on else WrD.PANEL, 0.92 if on else 0.35), rr, 14)
		WrIcons.stroke_round(self, WrIcons.a(WrD.PLAYER_COLORS[i], 0.78 if on else 0.24), 1.4, rr, 14)
		# WrGame.assign_faces 와 같은 규칙 — 사람은 0번, AI 는 1~3번을 차례로
		WrIcons.token(self, rr.position.x + 46, rr.get_center().y + 4, 24, WrD.PLAYER_COLORS[i], 0.0, false, 1 if on else 0,
				time + i, 1.0 if on else 0.35, WrGame.face_for(setup_ai, i))
		WrIcons.text(self, WrD.PLAYER_NAMES[i], FS_SUB, WrIcons.a(WrD.WHITE, 1.0 if on else 0.43),
				Rect2(rr.position.x + 90, rr.position.y, 200, rr.size.y), 0)
		if not on:
			WrIcons.text(self, "빠짐", FS_SMALL, WrIcons.a(WrD.DIM, 0.6), Rect2(rr.position.x, rr.position.y, rr.size.x - 170, rr.size.y), 2)
	# 창 안 단추(인원 -/+ · 사람/AI · 닫기) — 다섯 게임 같은 모양(UiKit 메뉴형)
	for i in [1, 2, 3, 4, 5, 6, 13]:
		var b: Dictionary = setup_btns[i]
		var br: Rect2 = b.rect
		if br.size.x <= 1.0:
			continue
		var fc: Color = b.col if b.enabled else Color8(60, 66, 88)
		UiKit.draw(self, br, "menu", String(b.label), fc, Color(1, 1, 1) if b.enabled else WrD.DIM, rth,
				b.enabled and br.has_point(mouse), time)


func _draw_over() -> void:
	var t := minf(1.0, over_t * 1.2)
	draw_rect(Rect2(Vector2.ZERO, vs), Color8(6, 8, 18, int(180 * t)), true)
	var cx := vs.x / 2
	var w := minf(600.0, vs.x - 40)
	var r := Rect2(cx - w / 2, vs.y * 0.18, w, 520)
	var pop_k := e_out_back(minf(1.0, over_t * 1.6))
	var k := 0.8 + 0.2 * pop_k
	WrIcons.push(self, Transform2D(0.0, Vector2(k, k), 0.0, r.get_center() - r.get_center() * k))
	WrIcons.shadow(self, r, 22, 12, 1.2)
	WrIcons.fill_round_grad(self, Color8(48, 42, 20, 250), Color8(26, 24, 44, 250), r, 22)
	WrIcons.stroke_round(self, WrD.GOLD, 2.4, r, 22)
	WrIcons.glow_round(self, WrD.GOLD, r, 22, 18, 1.0 + 0.4 * sin(time * 2.0))
	WrIcons.text(self, "게임 끝", FS_SUB, WrIcons.a(WrD.DIM, 0.9), Rect2(r.position.x, r.position.y + 18, r.size.x, 34))
	if g != null and g.winner != null:
		var ty := r.position.y + 128
		var bob := sin(time * 3.0) * 6.0
		WrIcons.token(self, cx, ty + bob, 44, g.winner.color, 0.0, false, 4, time, 1.0, g.winner.face)
		for i in 6:
			var ang := time * 1.4 + i * PI / 3.0
			WrIcons.star(self, WrIcons.a(WrD.GOLD, 0.6), cx + cos(ang) * 90, ty + sin(ang) * 54, 9, 5, ang)
		WrIcons.text(self, g.winner.name + " 승리", FS_HUGE, WrD.GOLD, Rect2(r.position.x, ty + 60, r.size.x, 60), 1, 20.0, 5)
		var list := g.players.duplicate()
		list.sort_custom(func(x, y): return g.net_worth(x) > g.net_worth(y))
		var y := ty + 136
		for i in list.size():
			var p: WrGame.Player = list[i]
			var rr := Rect2(r.position.x + 40, y, r.size.x - 80, 40)
			WrIcons.fill_round(self, WrIcons.a(p.color, 0.27 if p.alive else 0.12), rr, 8)
			WrIcons.text(self, "%d.  %s%s" % [i + 1, p.name, "" if p.alive else " (파산)"], FS_BODY,
					WrIcons.a(WrD.WHITE, 0.96 if p.alive else 0.6), Rect2(rr.position.x + 14, rr.position.y, rr.size.x - 28, rr.size.y), 0)
			WrIcons.text(self, WrD.won(g.net_worth(p)), FS_BODY, WrIcons.a(WrD.GOLD, 0.96 if p.alive else 0.55),
					Rect2(rr.position.x, rr.position.y, rr.size.x - 14, rr.size.y), 2)
			y += 46
	WrIcons.pop(self)
	for i in over_btns.size():
		over_btns[i].rect = Rect2(cx - 270 + i * 280, r.end.y + 40, 260, 84)
	for b: Dictionary in over_btns:
		_draw_button(b)


func _draw_quit() -> void:
	draw_rect(Rect2(Vector2.ZERO, vs), Color8(6, 8, 18, 170), true)
	var w := minf(560.0, vs.x - 40)
	var r := Rect2(vs.x / 2 - w / 2, vs.y * 0.36, w, 300)
	WrIcons.fill_round_grad(self, Color8(44, 52, 92), Color8(26, 32, 60), r, 20)
	WrIcons.stroke_round(self, WrD.BAD, 2.0, r, 20)
	WrIcons.text(self, "이 판을 그만둘까요?", FS_TITLE, WrD.WHITE, Rect2(r.position.x, r.position.y + 30, r.size.x, 50))
	WrIcons.text(self, "처음 화면으로 가면 지금 판은 사라집니다", FS_BODY, WrD.DIM, Rect2(r.position.x, r.position.y + 90, r.size.x, 30))
	for i in quit_btns.size():
		quit_btns[i].rect = Rect2(r.position.x + 24 + i * ((w - 60) / 2 + 12), r.end.y - 110, (w - 60) / 2, 84)
	for b: Dictionary in quit_btns:
		_draw_button(b)


func _peek_open() -> void:
	_begin()
	await delay(0.05)
	var c: WrD.Cell = g.cells[clampi(peek, 0, WrD.BOARD_SIZE - 1)]
	c.owner = 0
	c.level = 2
	_ask("건설", "호텔을 지으면 통행료가 %s 이 됩니다." % WrD.won(c.tolls[3]), c, [], g.players[0].color,
			[["호텔 건설", WrD.won(c.build_cost[2]), WrD.GOOD, true], ["건설 끝", "", WrD.PANEL_HI, false]])


## 처음 화면의 [규칙] 단추 — 음량 왼쪽(아홉 게임 같은 자리).
func _rules_rect() -> Rect2:
	return Rect2(Hub.std_rect("vol", vs).position.x - 150, Hub.std_rect("vol", vs).position.y, 136, Hub.std_rect("vol", vs).size.y)


func _open_rules() -> void:
	rules.show("runner", "월드 러너 규칙", WrRules.pages())
