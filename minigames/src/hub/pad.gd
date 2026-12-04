class_name UiPad
extends RefCounted
## 손가락 화면 단추(12-04 사용자: 폰 대응) — 키보드로만 하던 게임(물거품 등)을 폰에서도 하게.
## 손가락 기기(DisplayServer.is_touchscreen_available)에서만 보이고 먹는다. 여러 손가락을 따로 센다(왼손 이동 + 오른손 점프).
## 쓰는 법: buttons = [{id, label, at = Vector2(x, 화면 비율 y), r = 720 기준 반지름}] — x 는 0~1 이면 화면 비율, 1 보다 크면 왼쪽 끝에서,
## -1 보다 작으면 오른쪽 끝에서의 거리(720 기준) — 좌우 정보창 안에 두려면 거리로 → _unhandled_input 맨 앞에서
## `if pad.handle(ev, vs): return`, 그리기 끝에서 pad.draw(self, vs), 상태는 pad.held(id).
## 터치는 마우스 클릭으로도 흉내 내지므로(project.godot emulate_mouse_from_touch) 단추 위의 그 클릭도 여기서 먹는다.

var buttons: Array = []
var on := DisplayServer.is_touchscreen_available()
var _touch := {}   ## 손가락 번호 → 단추 id


func _center(b: Dictionary, vs: Vector2) -> Vector2:
	var a := b.at as Vector2
	var k := minf(vs.x, vs.y) / 720.0
	var x := a.x * k if a.x > 1.0 else (vs.x + a.x * k if a.x < -1.0 else a.x * vs.x)
	return Vector2(x, a.y * vs.y)


func _radius(b: Dictionary, vs: Vector2) -> float:
	return float(b.r) * minf(vs.x, vs.y) / 720.0


func hit(p: Vector2, vs: Vector2) -> String:
	for b: Dictionary in buttons:
		if p.distance_to(_center(b, vs)) <= _radius(b, vs) * 1.2:   # 손가락은 크니 조금 넉넉히
			return String(b.id)
	return ""


func handle(ev: InputEvent, vs: Vector2) -> bool:
	if not on:
		return false
	var st := ev as InputEventScreenTouch
	if st != null:
		if st.pressed:
			var id := hit(st.position, vs)
			if id != "":
				_touch[st.index] = id
				return true
			return false
		if _touch.has(st.index):
			_touch.erase(st.index)
			return true
		return false
	var sd := ev as InputEventScreenDrag
	if sd != null and _touch.has(sd.index):
		var id2 := hit(sd.position, vs)   # 손가락을 밀어 옆 단추로(◀ ▶ 오가기)
		if id2 != "":
			_touch[sd.index] = id2
		return true
	var mb := ev as InputEventMouseButton
	if mb != null and hit(mb.position, vs) != "":
		return true
	return false


func held(id: String) -> bool:
	return on and _touch.values().has(id)


func clear() -> void:
	_touch.clear()


func draw(cv: CanvasItem, vs: Vector2) -> void:
	if not on:
		return
	var f := UiKit.font()
	for b: Dictionary in buttons:
		var c := _center(b, vs)
		var r := _radius(b, vs)
		var down := held(String(b.id))
		cv.draw_circle(c, r, Color(1, 1, 1, 0.34 if down else 0.18))
		cv.draw_arc(c, r, 0.0, TAU, 48, Color(1, 1, 1, 0.75), 3.0, true)
		var fs := int(r * 0.62)
		var w := f.get_string_size(String(b.label), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		cv.draw_string(f, c + Vector2(-w * 0.5, fs * 0.36), String(b.label), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.92))
