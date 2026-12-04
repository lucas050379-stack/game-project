extends "res://src/runner/main_draw.gd"

## 월드 러너 — 진입점. 화면 배치 · 트윈 · 턴 진행 · 입력 · 그리기.
##
## 원본 세계마뷸(C# WinForms)의 `GameForm` 은 `async/await` 로 턴을 흘렸다. GDScript 도 `await` 가
## 있어서 **흐름을 거의 줄 단위로 옮겼다** — `await tween(...)` 은 트윈이 끝날 때까지,
## `await _ask(...)` 은 단추를 누를 때까지 그 자리에서 기다린다.
##
## **게임을 도중에 버릴 때(다시 하기 · 게임 선택)는 `_reset()` 하나만 부르세요.** 기다리던 트윈 ·
## 단추 · 창을 전부 비우면 거기 매달려 있던 진행 함수가 다시 깨어나지 않고 조용히 사라집니다.
## 하나라도 남기면 옛 판의 턴이 새 판 위에서 계속 돕니다.
##
## 세로 화면(720×1280)에 맞춰 원본의 "왼쪽 판 + 오른쪽 플레이어 패널"을
## **위 판 + 아래 플레이어 카드 2×2** 로 바꿨다. 판 가운데(로고 · 기금 · 주사위 · 단추 · 기록)는 원본 그대로다.
##
## **화면 글자에 `·` `—` `×` `→` `₩` 를 쓰지 마세요**(Jua 글꼴에 없음). `WrIcons.clean` 이 바꿔 주긴 합니다.

# 사람이 움직이는 시야 — 끌기(시야) · 휠(배율)
const DRAG_SLOP := 12.0   ## 이만큼 안 움직이고 떼면 칸 클릭
const ZOOM_STEP := 1.12   ## 휠 한 칸의 배율
var drag_from := Vector2.ZERO
var drag_last := Vector2.ZERO
const KEY_KIND := {"goto": "이동", "jail": "무인도", "gain": "받기", "lose": "내기", "birthday": "생일", "donate": "기부",
		"fundget": "기금", "escape": "탈출권", "back": "뒤로", "repair": "유지비", "rent": "수익"}


# ==================== 입력 ====================


var _fingers := {}      ## 손가락 번호 → 자리(두 손가락 확대, 12-04 폰 대응)
var _pinch := 0.0       ## 지난번 두 손가락 사이 거리


func _unhandled_input(e: InputEvent) -> void:
	if Vol.open:
		Vol.handle(e, vs)   # 시작 화면 오른쪽 위 "음량" 창
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			_fingers[e.index] = e.position
		else:
			_fingers.erase(e.index)
		_pinch = 0.0
	elif e is InputEventScreenDrag and _fingers.has(e.index):
		_fingers[e.index] = e.position
		if _fingers.size() >= 2:
			var ps: Array = _fingers.values()
			var d := (ps[0] as Vector2).distance_to(ps[1])
			var mid := ((ps[0] as Vector2) + (ps[1] as Vector2)) * 0.5
			drag_on = false
			if _pinch <= 0.0:
				_pinch = d
			elif d > _pinch * 1.12 or d < _pinch / 1.12:   # 한 칸만큼 벌어지거나 오므라들면 휠 한 번
				_wheel(mid, 1.0 if d > _pinch else -1.0)
				_pinch = d
			return
	if e is InputEventMouseMotion:
		mouse = e.position
		if drag_on:
			_drag_to(e.position)
		return
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			mouse = mb.position
			if mb.pressed:
				_click(mb.position)
			else:
				_drag_end(mb.position)
			return
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_wheel(mb.position, 1.0)
			return
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_wheel(mb.position, -1.0)
			return
	if e is InputEventKey and e.pressed and not e.echo:
		_key(e.keycode)


## 판을 누른 채 움직이면 시야를 옮긴다. DRAG_SLOP 안에서 떼면 칸 클릭이다(_drag_end).
func _drag_to(p: Vector2) -> void:
	if modal != null or quit_ask or scr != Scr.PLAY:
		drag_on = false
		return
	if not drag_moved and p.distance_to(drag_from) < DRAG_SLOP:
		return
	drag_moved = true
	cam -= (p - drag_last) / zoom
	drag_last = p
	_hold_view()


func _drag_end(p: Vector2) -> void:
	if not drag_on:
		return
	drag_on = false
	if not drag_moved and modal == null and not quit_ask and scr == Scr.PLAY:
		_board_tap(p)


## 휠 — 마우스가 가리키는 월드 지점이 그 자리에 남게 카메라를 같이 옮긴다.
func _wheel(p: Vector2, dir: float) -> void:
	if scr != Scr.PLAY or modal != null or quit_ask or g == null:
		return
	var nz := clampf(zoom * pow(ZOOM_STEP, dir), _fit_zoom(), ZOOM_MAX)
	if is_equal_approx(nz, zoom):
		return
	cam += (p - view.get_center()) * (1.0 / zoom - 1.0 / nz)
	zoom = nz
	user_zoom = nz
	_hold_view()


func _hold_view() -> void:
	if g != null:
		free_view = true
		free_pid = g.current().id


func _active_list() -> Array:
	if quit_ask:
		return quit_btns
	match scr:
		Scr.SETUP:
			return setup_btns
		Scr.OVER:
			return over_btns
	return modal.buttons if modal != null else buttons


func _hit(list: Array, p: Vector2) -> Dictionary:
	for i in range(list.size() - 1, -1, -1):
		var b: Dictionary = list[i]
		var br: Rect2 = b.rect
		if b.enabled and br.has_point(p):
			return b
	return {}


func _click(p: Vector2) -> void:
	if scr == Scr.SETUP and rules.click(p, vs):
		return
	if scr == Scr.SETUP and book.click(p, vs):
		return
	if scr == Scr.SETUP and not setup_open and _rules_rect().has_point(p):
		_open_rules()
		return
	if quit_ask or scr == Scr.SETUP or scr == Scr.OVER:
		var b := _hit(_active_list(), p)
		if not b.is_empty():
			_press(b)
		return
	if _speed_rect().has_point(p):
		_cycle_speed()
		return
	if _menu_rect().has_point(p):
		_open_quit()
		return
	if _vol_play_rect().has_point(p):
		Vol.open = true
		return
	var b := _hit(_active_list(), p)
	if not b.is_empty():
		_press(b)
		return
	if modal != null:
		return
	# 칸 클릭은 뗄 때 정한다 — 누른 채 움직이면 시야 옮기기다(_drag_to · _drag_end)
	drag_on = true
	drag_moved = false
	drag_from = p
	drag_last = p


func _board_tap(p: Vector2) -> void:
	var i := _cell_at(p) if view.has_point(p) else -1
	if i >= 0:
		if picking:
			if pick_filter.is_valid() and not pick_filter.call(g.cells[i]):
				return
			var r := cell_rect(i)
			fx.ring(r.get_center().x, r.get_center().y, WrD.GOLD, r.size.x * 0.7, 0.5)
			picking = false
			var w := pick_waiter
			pick_waiter = null
			if w != null:
				w.chosen.emit(i)
			return
		# 터치에는 마우스 올리기가 없으므로 눌러서 정보를 띄운다
		info_cell = -1 if info_cell == i else i
		return
	info_cell = -1


func _key(k: int) -> void:
	if scr == Scr.SETUP and rules.key(k):
		return
	if scr == Scr.SETUP and book.key(k):
		return
	if scr == Scr.SETUP and setup_open and k == KEY_ESCAPE:
		setup_open = false
		return
	if k == KEY_ESCAPE:
		if quit_ask:
			quit_ask = false
		elif scr == Scr.PLAY:
			_open_quit()
		else:
			Hub.leave(self)
		return
	if k == KEY_TAB:
		_cycle_speed()
		return
	var list := _active_list()
	if k == KEY_SPACE or k == KEY_ENTER or k == KEY_KP_ENTER:
		for b: Dictionary in list:
			if b.enabled and b.primary:
				_press(b)
				return
		if not list.is_empty() and list[0].enabled:
			_press(list[0])
		return
	if k >= KEY_1 and k <= KEY_9:
		var idx := k - KEY_1
		if idx < list.size() and list[idx].enabled:
			_press(list[idx])


func _cycle_speed() -> void:
	speed = 2.0 if speed < 1.5 else (4.0 if speed < 3.0 else 1.0)
	var r := _speed_rect()
	ui_fx.sparkle(r.get_center().x, r.get_center().y, 6, WrD.ACCENT, 10)


func _open_quit() -> void:
	quit_ask = true
	var yes := _btn("그만두기", "이 판은 사라집니다", WrD.BAD, false, 0, null)
	yes.act = _to_setup
	var no := _btn("계속하기", "", Color8(34, 197, 94), true, 1, null)
	no.act = func(): quit_ask = false
	quit_btns = [yes, no]
