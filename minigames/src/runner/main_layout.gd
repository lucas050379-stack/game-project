extends Node2D
## 월드 러너 맨 아래 층: 함께 쓰는 변수 · 화면 배치 · 트윈 · 단추 · 루프. 위로 main_turn → main_draw → main.gd 가 이어받는다.

enum Scr { SETUP, PLAY, OVER }

## 트윈 하나. 끝나면 `done` 을 낸다 — `await tw.done` 으로 기다린다.
class Tw:
	extends RefCounted
	signal done
	var t := 0.0
	var dur := 0.0
	var ease: Callable
	var apply: Callable


## 단추 · 창의 선택을 기다리는 것.
class Waiter:
	extends RefCounted
	signal chosen(i: int)


class Modal:
	extends RefCounted
	var title := ""
	var body := ""
	var cell: WrD.Cell = null
	var chance: Array = []
	var accent := WrD.ACCENT
	var buttons: Array = []
	var t := 0.0
	var flip := 1.0
	var vertical := false
	var who: WrGame.Player = null
	var waiter := Waiter.new()


var g: WrGame
var fx := WrFx.new()
var scr := Scr.SETUP
var anims: Array = []
var buttons: Array = []     ## 판 가운데 단추. {label, sub, col, primary, enabled, hover, press, in, rect, idx, waiter}
var modal: Modal = null
var time := 0.0
var speed := 1.0
var mouse := Vector2(-999, -999)
var vs := Vector2(720, 1280)

# 판 배치 — **판은 월드 좌표(비스듬히 내려다본 마름모)에 그리고 카메라가 지금 차례인 말을 따라간다.**
# 세로 화면에 마름모 판을 통째로 넣으면 칸이 손톱만 해져서, 판을 화면보다 크게 두고 움직인다.
# 판 전체가 보여야 할 때(시작 소개 · 우주여행 칸 고르기 · 게임 끝)만 줌을 뺀다.
const HW := 64.0       ## 판 1칸 폭이 화면에서 차지하는 가로 반폭(월드)
const HH := 38.0       ## 세로 반높이 — 2:1 보다 조금 세워 칸 위 글자를 읽기 쉽게
const DEPTH := 9.0     ## 칸 블록 두께 — 납작해야 판에 붙어 있어 보인다. 두꺼우면 칸이 떠 보인다
const CELL_GAP := 0.05 ## 칸 사이 틈(판 단위)
const SEAT_GAP := 0.5    ## 한 칸에 같이 선 말의 좌우 간격(칸 반폭 HW 대비)
## **변의 칸은 판 안쪽으로 길쭉하다**(폭 1 · 깊이 SIDE_D). 모서리 칸은 CORNER × CORNER 정사각형이고
## **변의 칸보다 깊어서 안팎으로 튀어나온다**(사용자 참고 화면 11-05 — 모서리가 판의 네 기둥으로 읽힌다).
## 정사각형 칸이면 이름과 금액을 두 줄로 넣을 자리가 없다 — 길쭉해야 글이 칸을 따라 크게 눕는다.
const CORNER := 1.85
const SIDE_D := 1.32   ## 변의 칸 깊이 — 모서리 띠 한가운데에 놓인다
const BL := CORNER * 2.0 + 7.0   ## 판 한 변의 길이(판 단위)
var cs := 86.0          ## 이펙트 크기 기준(칸 하나 크기쯤)
var view := Rect2()     ## 판이 보이는 화면 영역(위아래 플레이어 패널 사이)
var cam := Vector2(0, 9 * 44.0)
var zoom := 0.5
var zoom_full := true
const ZOOM_MAX := 2.2
var user_zoom := 0.0      ## 휠로 고른 배율(0 = 고른 적 없음)
var free_view := false    ## 끌어서 옮긴 시야를 유지하는 중
var free_pid := -1        ## 시야를 옮길 때의 차례 — 차례가 바뀌면 풀린다
var drag_on := false
var drag_moved := false
var dice_r := Rect2()   ## 화면 좌표
var action_r := Rect2() ## 화면 좌표 — 단추 줄
var ui_fx := WrFx.new() ## 화면에 붙는 이펙트(색종이 · 동전 비 · 단추 반짝임). `fx` 는 판(월드)에 붙는다

var dice_glow := 0.0

# 배너
var banner_text := ""
var banner_sub := ""
var banner_col := WrD.ACCENT
var banner_t := 0.0

# 칸 고르기(우주여행)
var picking := false
var pick_filter: Callable
var pick_waiter: Waiter = null
var hover_cell := -1
var info_cell := -1         ## 눌러서 띄운 칸 정보(터치에는 마우스 올리기가 없다)

var intro_t := 0.0
var setup_btns: Array = []
var over_t := 0.0
var over_btns: Array = []
var quit_btns: Array = []

# 확인용
var auto := false           ## --runner-auto: 네 명 다 AI, 빠르게 한 판
var auto_cd := 0.0
var shot_path := ""
var shot_at := 0.0
var drag_test := false     ## --runner-drag-test: 끌기 · 휠 · 칸 클릭 검사
var dt_frame := 0
var dt_cam := Vector2.ZERO
var dt_world := Vector2.ZERO
var dt_cell := -1
func _exit_tree() -> void:
	WrIcons.base = Transform2D.IDENTITY

# ==================== 배치 ====================


const PANEL_H := 132.0


## 가로 화면 — 판(마름모)이 화면 높이를 다 쓰고, 상태창은 마름모 바깥의 빈 네 모서리에 세로 화면 크기 그대로 둔다
## (사용자 결정 11-04: 상태창이 위아래 줄을 통째로 막으면 판이 작아진다).
func wide() -> bool:
	return vs.x > vs.y * 1.15


func card_w() -> float:
	return minf((vs.x - 30.0) * 0.5, 360.0)


func _lay() -> void:
	vs = get_viewport_rect().size
	if wide():

		view = Rect2(0, 10, vs.x, vs.y - 20)
		# 단추 · 주사위는 판 한가운데 빈 잔디에 — 아래 끝에 두면 출발 칸을 덮는다
		action_r = Rect2(vs.x * 0.5 - 240, vs.y * 0.5 + 4, 480, 104)
	else:
		var top := PANEL_H + 20.0
		var bottom := vs.y - PANEL_H - 24.0
		view = Rect2(0, top, vs.x, bottom - top)
		action_r = Rect2(30, bottom - 120, vs.x - 60, 104)
	dice_r = Rect2(vs.x * 0.5 - 170, action_r.position.y - 18, 340, 140) if wide() else Rect2(vs.x * 0.5 - 170, action_r.position.y - 150, 340, 140)


## 판 좌표 (u = 열 쪽, v = 행 쪽, 단위는 변의 칸 폭) → 월드. u 가 늘면 오른쪽 아래, v 가 늘면 왼쪽 아래.
## 출발(행 8 · 열 8)이 마름모 맨 아래, 무인도가 왼쪽, 우주여행이 맨 위, 기금 수령이 오른쪽 꼭짓점.
static func iso(c: float, r: float) -> Vector2:
	return Vector2((c - r) * HW, (c + r) * HH)


## 격자 번호(0~8) → 판 좌표 구간. 0 · 8 은 모서리라 CORNER 폭, 나머지는 1.
static func _span(k: int) -> Vector2:
	if k == 0:
		return Vector2(0.0, CORNER)
	if k == WrD.GRID - 1:
		return Vector2(BL - CORNER, BL)
	return Vector2(CORNER + k - 1, CORNER + k)


## 칸이 차지하는 판 좌표 사각형(x = u, y = v).
func cell_box(i: int) -> Rect2:
	var gp := WrD.grid_pos(i)
	var su := _span(gp.y)
	var sv := _span(gp.x)
	if not g.cells[i].is_corner():
		var inset := (CORNER - SIDE_D) * 0.5
		if gp.y == 0 or gp.y == WrD.GRID - 1:
			su = Vector2(su.x + inset, su.y - inset)
		else:
			sv = Vector2(sv.x + inset, sv.y - inset)
	return Rect2(su.x, sv.x, su.y - su.x, sv.y - sv.x)


func cell_center(i: int) -> Vector2:
	var b := cell_box(i).get_center()
	return iso(b.x, b.y)


## 칸 둘레의 월드 사각형 — 이펙트 자리 · 크기용(칸 모양은 마름모지만 이펙트는 이걸로 충분하다).
func cell_rect(i: int) -> Rect2:
	var c := cell_center(i)
	return Rect2(c - Vector2(cs, cs) * 0.5, Vector2(cs, cs))


## 칸 윗면(월드) — 판 좌표 사각형을 틈만큼 줄여 기울인 평행사변형. [위, 오른쪽, 아래, 왼쪽] 꼭짓점 순.
func cell_diamond(i: int) -> PackedVector2Array:
	var b := cell_box(i)
	# 모서리 칸은 다른 칸보다 5% 크게 그린다(사용자 결정) — 판 좌표 · 클릭 판정은 그대로
	b = b.grow(b.size.x * 0.025 - CELL_GAP) if g.cells[i].is_corner() else b.grow(-CELL_GAP)
	return PackedVector2Array([iso(b.position.x, b.position.y), iso(b.end.x, b.position.y), iso(b.end.x, b.end.y),
			iso(b.position.x, b.end.y)])


func world_xf() -> Transform2D:
	return Transform2D(0.0, Vector2(zoom, zoom), 0.0, view.get_center() - cam * zoom)


func to_screen(w: Vector2) -> Vector2:
	return world_xf() * w


## 화면 점 → 칸 번호(-1 = 판 밖). 그리기와 같은 `world_xf` 를 거꾸로 쓴다.
func _cell_at(p: Vector2) -> int:
	var w := world_xf().affine_inverse() * p
	var uv := Vector2((w.x / HW + w.y / HH) * 0.5, (w.y / HH - w.x / HW) * 0.5)
	for i in WrD.BOARD_SIZE:
		if cell_box(i).has_point(uv):
			return i
	return -1


## 플레이어 패널 — 화면 네 모서리. **0(사람 · 빨강)은 오른쪽 아래**(사용자 요청 11-08), 나머지는 시계 방향으로
## 1 왼쪽 아래 · 2 왼쪽 위 · 3 오른쪽 위.
func card_rect(i: int, _n: int = 4) -> Rect2:
	var w := card_w()
	match i:
		0:
			return Rect2(vs.x - w - 10, vs.y - PANEL_H - 12, w, PANEL_H)
		1:
			return Rect2(10, vs.y - PANEL_H - 12, w, PANEL_H)
		2:
			return Rect2(10, _card_top(), w, PANEL_H)
	return Rect2(vs.x - w - 10, _card_top(), w, PANEL_H)


## 위쪽 상태창 둘의 윗변 — 가로 화면은 맨 위 줄을 "나가기"(왼쪽 위) · "음량"(오른쪽 위) 단추에 내주고 그 아래로 내려온다(다른 게임과 같은 단추 자리).
func _card_top() -> float:
	return 76.0 if wide() else 10.0


## 말이 서 있는 자리(월드, 발밑). 이동 중의 포물선 포함. 한 칸에 넷이 서도 안 겹치게 앞뒤좌우로 벌린다.
## 말이 한 칸에 같이 서면 나란히 벌린다. 몸이 커서 조금 비키는 것으로는 넷 중 둘이 가려졌다. 자리는 부드럽게 옮긴다.
func _step_seats(dt: float) -> void:
	for p: WrGame.Player in g.players:
		var same: Array = g.players.filter(func(o): return o.alive and o.pos == p.pos)
		var i := same.find(p)
		var want := Vector2((i - (same.size() - 1) * 0.5) * HW * SEAT_GAP, HH * 0.14 * (i % 2)) if i >= 0 else Vector2.ZERO
		p.seat = p.seat.lerp(want, minf(1.0, dt * 10.0))


func token_point(p: WrGame.Player) -> Vector2:
	var bp: Vector2
	if p.hop_t >= 0.0:
		var a := cell_center(p.hop_from)
		var b := cell_center(p.hop_to)
		var t := p.hop_t
		bp = a.lerp(b, t) - Vector2(0, sin(t * PI) * cs * 0.7)
	else:
		bp = cell_center(p.pos)
	if p.jump_pt != Vector2.INF:
		bp = p.jump_pt
	var bob := sin(p.bob) * 2.0
	return bp + p.seat + Vector2(0, bob)


func _corner_y() -> float:
	return view.position.y + 6


## 가로 화면: 나가기 = 왼쪽 위 · 음량 = 오른쪽 위(Hub.std_rect — 다른 게임과 같은 자리), 속도는 음량 왼쪽.
func _speed_rect() -> Rect2:
	return Rect2(vs.x - 316, 18, 120, 52) if wide() else Rect2(vs.x - 134, _corner_y(), 120, 50)


func _menu_rect() -> Rect2:
	return Hub.std_rect("hub", vs) if wide() else Rect2(14, _corner_y(), 120, 50)


func _vol_play_rect() -> Rect2:
	return Hub.std_rect("vol", vs) if wide() else Rect2(vs.x - 264, _corner_y(), 120, 50)


## 판 전체가 화면에 드는 배율.
func _fit_zoom() -> float:
	var board_w := 2.0 * BL * HW + 80.0
	var board_h := 2.0 * BL * HH + DEPTH + 120.0
	return minf(view.size.x / board_w, view.size.y / board_h)


## 카메라 — 지금 차례인 말을 부드럽게 따라간다. 판 밖이 너무 많이 비치지 않게 묶는다.
## 사람이 끌어서 옮긴 시야(free_view)는 말이 움직이거나 차례가 바뀌면 풀린다. 휠로 고른 배율(user_zoom)은 판 끝까지 남는다.
func _step_camera(dt: float) -> void:
	var fit := _fit_zoom()
	var tz := 1.1   # 따라갈 때 배율 — 1 이면 칸이 크지만 앞뒤 칸이 화면 밖으로 나가 다음 칸을 못 본다
	var target := Vector2(0, BL * HH)
	if g == null or zoom_full or picking or scr == Scr.OVER or (wide() and user_zoom <= 0.0):
		tz = fit
	else:
		target = token_point(g.current()) + Vector2(0, -30)
	if g != null and scr == Scr.PLAY and not picking:
		if user_zoom > 0.0:
			tz = clampf(user_zoom, fit, ZOOM_MAX)
		if free_view and (g.current().id != free_pid or g.current().hop_t >= 0.0):
			free_view = false
		if free_view:
			target = cam
	var k := 1.0 - exp(-dt * 4.0)
	zoom = lerpf(zoom, tz, k)
	var half := view.size * 0.5 / zoom
	var lim_x := maxf(0.0, BL * HW + 60.0 - half.x)
	target.x = clampf(target.x, -lim_x, lim_x)
	var top := -60.0 + half.y
	# 아래쪽은 굴리기 단추 몫만큼 더 내려갈 수 있게 — 안 그러면 출발 칸 근처 말이 단추 뒤에 숨는다
	var bot := 2.0 * BL * HH + 80.0 + (view.end.y - action_r.position.y) / zoom - half.y
	target.y = clampf(target.y, minf(top, BL * HH), maxf(bot, BL * HH))
	cam = cam.lerp(target, k)

# ==================== 트윈 ====================


static func e_lin(t: float) -> float:
	return t


static func e_in_quad(t: float) -> float:
	return t * t


static func e_out_quad(t: float) -> float:
	return 1.0 - (1.0 - t) * (1.0 - t)


static func e_out_cubic(t: float) -> float:
	var u := 1.0 - t
	return 1.0 - u * u * u


static func e_in_out_cubic(t: float) -> float:
	if t < 0.5:
		return 4.0 * t * t * t
	var u := -2.0 * t + 2.0
	return 1.0 - u * u * u / 2.0


static func e_out_quint(t: float) -> float:
	var u := 1.0 - t
	return 1.0 - u * u * u * u * u


static func e_out_back(t: float) -> float:
	var c1 := 1.70158
	var c3 := c1 + 1.0
	var u := t - 1.0
	return 1.0 + c3 * u * u * u + c1 * u * u


func tween(dur: float, ease: Callable, apply: Callable) -> Signal:
	var a := Tw.new()
	a.dur = dur
	a.ease = ease
	a.apply = apply
	anims.append(a)
	return a.done


func tween_ff(dur: float, ease: Callable, apply: Callable) -> void:
	tween(dur, ease, apply)


func delay(sec: float) -> Signal:
	return tween(sec, e_lin, Callable())


func _step_anims(dt: float) -> void:
	var fin: Array = []
	for a: Tw in anims.duplicate():
		a.t += dt
		var k := 1.0 if a.dur <= 0.0 else minf(1.0, a.t / a.dur)
		if a.apply.is_valid():
			a.apply.call(a.ease.call(k))
		if k >= 1.0:
			fin.append(a)
	for a: Tw in fin:
		anims.erase(a)
	for a: Tw in fin:
		a.done.emit()

# ==================== 루프 ====================


func _process(dt_real: float) -> void:
	dt_real = minf(dt_real, 0.1)
	# 상황 음악(11-09): 마지막 다섯 라운드이거나 내 현금이 바닥(50 아래)이면 급박 변주
	Bgm.mood(scr == Scr.PLAY and g != null and (g.round_n > WrD.MAX_ROUND - 5 or g.players[0].cash < 50))
	var dt := dt_real * speed
	_lay()
	time += dt_real
	intro_t += dt_real
	if scr == Scr.OVER:
		over_t += dt_real
	_step_anims(dt)
	fx.step(dt)
	if banner_t > 0.0:
		banner_t -= dt_real * minf(speed, 2.0)
	for list in [buttons, setup_btns, over_btns, quit_btns]:
		_step_btns(list, dt_real)
	if modal != null:
		_step_btns(modal.buttons, dt_real)
		modal.t = minf(1.0, modal.t + dt_real * 5.5)
	if g != null:
		for p: WrGame.Player in g.players:
			p.bob += dt_real * 3.2
			if p.emote > 0.0:
				p.emote -= dt_real
			else:
				p.emote_kind = 0
			p.shown_cash += (p.cash - p.shown_cash) * minf(1.0, dt_real * 7.0)
			if absf(p.shown_cash - p.cash) < 0.4:
				p.shown_cash = p.cash
		g.fund_shown += (g.fund - g.fund_shown) * minf(1.0, dt_real * 6.0)
		for c: WrD.Cell in g.cells:
			c.own_wave = maxf(0.0, c.own_wave - dt_real * 1.6)
			c.shake = maxf(0.0, c.shake - dt_real * 4.0)
		dice_glow = maxf(0.0, dice_glow - dt_real * 1.2)
	hover_cell = -1
	if scr == Scr.PLAY and modal == null and view.has_point(mouse) and not (drag_on and drag_moved):
		hover_cell = _cell_at(mouse)
	if g != null:
		_step_seats(dt_real)
	_step_camera(dt_real)
	ui_fx.step(dt)
	if auto:
		_auto_step(dt_real)
	if drag_test:
		_drag_test_step()
	if shot_path != "" and shot_at > 0.0 and time >= shot_at:
		get_viewport().get_texture().get_image().save_png(shot_path)
		get_tree().quit()
	queue_redraw()


func _step_btns(list: Array, dt: float) -> void:
	for b: Dictionary in list:
		var br: Rect2 = b.rect
		var hot: bool = b.enabled and br.has_point(mouse)
		b.hover += ((1.0 if hot else 0.0) - b.hover) * minf(1.0, dt * 12.0)
		b.press = maxf(0.0, b.press - dt * 4.0)
		b.inn = minf(1.0, b.inn + dt * 6.0)


## --runner-auto: 사람 쪽 단추도 대신 누른다(으뜸 단추, 없으면 첫째). 창 · 칸 고르기 경로까지 같이 돈다.
## --runner-drag-test: 진짜 마우스 이벤트로 끌기 · 휠 · 칸 클릭(입력은 다음 프레임에 처리되므로 단계마다 몇 프레임 쉰다).
func _drag_test_step() -> void:
	user_zoom = maxf(user_zoom, 1.1)   # 가로 화면 기본은 판 전체라 끌 곳이 없다 — 확대한 상태에서 잰다
	if g == null or buttons.is_empty() or modal != null or zoom_full or zoom < 1.0:
		return
	dt_frame += 1
	if dt_frame % 6 != 0:
		return
	var xf := get_viewport().get_final_transform()
	var a := view.get_center() + Vector2(0, -60)
	match dt_frame / 6:
		1:
			dt_cam = cam
			_send_btn(xf * a, true, MOUSE_BUTTON_LEFT)
		2:
			var mv := InputEventMouseMotion.new()
			mv.position = xf * (a + Vector2(160, 70))
			Input.parse_input_event(mv)
		3:
			_send_btn(xf * (a + Vector2(160, 70)), false, MOUSE_BUTTON_LEFT)
		4:
			_drag_check((cam - dt_cam).length() > 50.0 and free_view and info_cell == -1, "끌기")
			dt_world = world_xf().affine_inverse() * a
			dt_cam.x = zoom
			_send_btn(xf * a, true, MOUSE_BUTTON_WHEEL_UP)
		5:
			_drag_check(zoom > dt_cam.x and (world_xf().affine_inverse() * a).distance_to(dt_world) < 2.0, "휠")
			for i in WrD.BOARD_SIZE:
				var p := to_screen(cell_center(i))
				if view.grow(-160).has_point(p) and _cell_at(p) == i:
					dt_cell = i
					_send_btn(xf * p, true, MOUSE_BUTTON_LEFT)
					_send_btn(xf * p, false, MOUSE_BUTTON_LEFT)
					break
		6:
			_drag_check(dt_cell >= 0 and info_cell == dt_cell, "칸 클릭")
			print("DRAG TEST OK")
			get_tree().quit(0)


func _send_btn(p: Vector2, down: bool, which: int) -> void:
	var b := InputEventMouseButton.new()
	b.position = p
	b.button_index = which
	b.pressed = down
	Input.parse_input_event(b)


func _drag_check(ok: bool, what: String) -> void:
	if not ok:
		print("DRAG TEST FAIL — ", what)
		get_tree().quit(1)


func _auto_step(dt: float) -> void:
	auto_cd -= dt * speed
	if auto_cd > 0.0:
		return
	auto_cd = 0.15
	if picking and pick_waiter != null:
		var ok: Array = []
		for c: WrD.Cell in g.cells:
			if not pick_filter.is_valid() or pick_filter.call(c):
				ok.append(c.index)
		var w := pick_waiter
		picking = false
		pick_waiter = null
		w.chosen.emit(ok[randi() % ok.size()])
		return
	var list: Array = modal.buttons if modal != null else buttons
	if scr == Scr.OVER and not over_btns.is_empty():
		var win := g.winner
		# tools/runner_check.sh 가 이 줄을 읽는다 — 꼴을 바꾸면 거기도 같이
		print("RUNNER AUTO OK — %s 승리, 라운드 %d, 자리 %d" % [win.name if win != null else "없음", g.round_n,
				g.players.find(win) if win != null else -1])
		get_tree().quit(0)
		return
	for b: Dictionary in list:
		if b.enabled and b.primary:
			_press(b)
			return
	for b: Dictionary in list:
		if b.enabled:
			_press(b)
			return

# ==================== 단추 ====================


func _btn(label: String, sub: String, col: Color, primary: bool, idx: int, waiter: Waiter,
		enabled: bool = true) -> Dictionary:
	return {"label": label, "sub": sub, "col": col, "primary": primary, "enabled": enabled, "hover": 0.0,
			"press": 0.0, "inn": 0.0, "rect": Rect2(), "idx": idx, "waiter": waiter, "act": Callable()}


func _press(b: Dictionary) -> void:
	b.press = 1.0
	var r: Rect2 = b.rect
	ui_fx.sparkle(r.get_center().x, r.get_center().y, 6, b.col, 12)
	Snd.play("pop")
	var act: Callable = b.act
	if act.is_valid():
		act.call()
	elif b.waiter != null:
		(b.waiter as Waiter).chosen.emit(b.idx)


## [라벨, 아래 글, 색, 으뜸] 목록으로 판 가운데 단추를 띄우고 누를 때까지 기다린다.
func _wait_buttons(specs: Array) -> int:
	var w := Waiter.new()
	buttons = []
	for i in specs.size():
		var s: Array = specs[i]
		var b := _btn(s[0], s[1], s[2], s[3], i, w)
		b.round = s.size() > 4 and s[4]   # 다섯째 칸 = 큰 원 단추(굴리기)
		buttons.append(b)
	var r: int = await w.chosen
	buttons = []
	return r


func _ask(title: String, body: String, cell: WrD.Cell, chance: Array, accent: Color, specs: Array,
		vertical: bool = false) -> int:
	var m := Modal.new()
	m.title = title
	m.body = body
	m.cell = cell
	m.chance = chance
	m.accent = accent
	m.vertical = vertical
	if not chance.is_empty():
		m.flip = 0.0
	for i in specs.size():
		var s: Array = specs[i]
		m.buttons.append(_btn(s[0], s[1], s[2], s[3], i, m.waiter))
	modal = m
	if not chance.is_empty():
		await delay(0.15)
		await tween(0.55, e_out_cubic, func(t): m.flip = t)
		ui_fx.sparkle(vs.x / 2, vs.y / 2, 14, WrD.GOLD, 60)
	var r: int = await m.waiter.chosen
	await _close_modal(m)
	return r


func _close_modal(m: Modal) -> void:
	await tween(0.18, e_in_quad, func(t): m.t = 1.0 - t)
	if modal == m:
		modal = null


## AI 판단을 잠깐 보여 주는 카드
func _peek(c: WrD.Cell, p: WrGame.Player, decision: String, col: Color) -> void:
	var m := Modal.new()
	m.title = c.name
	m.body = decision
	m.cell = c
	m.accent = col
	m.who = p
	modal = m
	await delay(0.85)
	await _close_modal(m)


func _show_chance(card: Array, p: WrGame.Player, dur: float) -> void:
	var m := Modal.new()
	m.title = "황금열쇠"
	m.chance = card
	m.accent = WrD.GOLD
	m.flip = 0.0
	m.who = p
	modal = m
	await delay(0.12)
	await tween(0.5, e_out_cubic, func(t): m.flip = t)
	ui_fx.sparkle(vs.x / 2, vs.y / 2, 14, WrD.GOLD, 60)
	await delay(dur)
	await _close_modal(m)


func _banner(text: String, sub: String, c: Color, dur: float) -> Signal:
	banner_text = text
	banner_sub = sub
	banner_col = c
	banner_t = dur
	return delay(minf(dur, 0.55))


func _pick_cell(filter: Callable) -> int:
	picking = true
	pick_filter = filter
	pick_waiter = Waiter.new()
	var r: int = await pick_waiter.chosen
	return r
