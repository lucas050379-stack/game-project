extends "res://src/jelly/main_flow.gd"

## 진입점 — 화면 · 입력 · 움직임.
##
## 규칙은 전부 [Play](판 · 미션)와 [Board](칸)에 있다. 여기서는 그것을 **한 단계씩 불러
## 사이사이에 애니메이션을 끼운다**. 부르는 순서는 `Play.play_move()` 와 같아야 한다 —
## check.bat 의 봇이 그 함수로 난이도를 재기 때문이다.
##
## 레이어는 넷이다. 이 노드(바탕 · 칸 · 설탕막) → `board_layer`(젤리 · 장애물, 판 밖을 자른다)
## → `fx_layer`(가산 혼합 이펙트) → `top_layer`(HUD · 글자 · 창).
##
## **판은 언제나 논리상 최종 상태다.** 움직임은 칸마다 붙은 그림 상태(`vis`)가 "제자리에서
## 얼마나 벗어나 있나(`off`)"로 따라간다. 판에서 조각이 옮겨 가면 `vis` 도 같이 옮긴다.

var top_layer: Node2D

var press_cell := -1
var press_pos := Vector2.ZERO
var pressing := false
var twinkle_t := 0.0
var info_at_start := false   ## --info: 시작하자마자 장애물 창(캡처용)
var guide_from := Scr.TITLE   ## 도감을 닫으면 돌아갈 화면
var force_name := false       ## --name: 이름 화면부터(캡처용)
var force_net := false        ## --net: 확인용 실행에서도 순위 서버를 쓴다(캡처용 · 기록은 -dev 로 남는다)
var shot_path := ""
var shot_at := 0.0
var input_test := false
var ui_test := false
var _it_step := 0
func _ready() -> void:
	Sv.all_open = OS.has_feature("testbuild") or OS.get_cmdline_user_args().has("--unlock")
	Sv.no_save = not OS.get_cmdline_user_args().is_empty()
	Sv.load_()
	# 소리 · 순위 노드는 허브에 붙인다 — 이 화면은 게임을 고를 때마다 새로 만들어지고 지워진다.
	Snd.init(Hub.host(self))
	Bgm.init(Hub.host(self))
	Bgm.use("jelly")
	Sv.ensure_uid()
	# _draw() 에는 클리핑이 없다. 위에서 떨어져 들어오는 젤리가 HUD 위로 그려지지 않게
	# clip_contents 를 켠 Control 안에서 그린다. 마우스는 통과시켜야 한다 —
	# 기본값(STOP)이면 판 위 클릭을 이 노드가 삼켜 _unhandled_input 까지 안 온다.
	board_layer = Control.new()
	board_layer.clip_contents = true
	board_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(board_layer)
	board_layer.draw.connect(_draw_board)
	fx_layer = Node2D.new()
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	fx_layer.material = m
	add_child(fx_layer)
	fx_layer.draw.connect(_draw_fx)
	top_layer = Node2D.new()
	add_child(top_layer)
	top_layer.draw.connect(_draw_top)
	Art.bake_faces(Hub.host(self))   # 젤리 얼굴 아틀라스(웹 성능 — art.gd 맨 위 설명)

	var start := ""
	for a in OS.get_cmdline_user_args():
		if a == "--auto":
			auto = true
			if start == "":
				start = "ta"
		elif a == "--play" or a == "--sp-demo":
			start = "ta"
		elif a == "--input-test":
			input_test = true
			start = "ta"
		elif a == "--ui-test":
			ui_test = true
		elif a == "--map":
			scr = Scr.MAP
		elif a == "--name":
			force_name = true
		elif a == "--net":
			force_net = true
		elif a == "--info":
			info_at_start = true
		elif a.begins_with("--good="):
			_open_specials()
			guide_page = int(a.substr(7)) - 1
		elif a.begins_with("--guide="):
			scr = Scr.GUIDE
			guide_list = Guide.entries()
			guide_page = int(a.substr(8)) - 1
		elif a.begins_with("--stage="):
			start = a.substr(8)
		elif a.begins_with("--shot="):
			shot_path = a.substr(7)
		elif a.begins_with("--moves="):
			moves_override = int(a.substr(8))
		elif a.begins_with("--time="):
			game_t = float(a.substr(7))
		elif a.begins_with("--shot-at="):
			shot_at = float(a.substr(10))
	# 확인용 실행 · 테스트 빌드의 기록은 순위 · 난이도 통계를 더럽히므로 보내지 않는다
	var checking := auto or input_test or ui_test or shot_path != "" or moves_override > 0
	Net.init(Hub.host(self), force_net or (not Sv.all_open and not checking))
	# 처음 켰으면 이름부터 — 확인용 실행 · 바로 시작하는 인자가 있으면 건너뛴다
	if force_name or (not Sv.named and not checking and start == "" and scr == Scr.TITLE):
		scr = Scr.NAME
		if not OS.has_feature("web"):
			_ask_name.call_deferred()   # 웹은 단추를 누를 때 — 첫 화면이 뜨기도 전에 입력창부터 막아서면 어색하다
	if start == "ta":
		_start_ta()
	elif start != "":
		_start_stage(int(start) - 1)
		if info_at_start:
			_open_info()
		if auto:
			st = St.FALL
	if OS.get_cmdline_user_args().has("--sp-demo"):
		# 확인용 — 특수 젤리 다섯 종을 판에 깔아 둔다
		for k in 5:
			play.b.sp[15 + k] = D.SP_LINE_H + k
		play.b.col[18] = Board.RAINBOW_C

# ==================== 매 프레임 ====================

func _process(dt: float) -> void:
	dt = minf(dt, 0.05)   # 탭을 오래 비웠다 돌아오면 dt 가 몇 초가 된다
	# 상황 음악(11-09): 모험은 남은 이동 5 이하, 타임 어택은 남은 15초부터 급박 변주
	Bgm.mood(scr == Scr.GAME and play != null and ((not _ta() and play.moves_left <= 5) or (_ta() and time_left <= 15.0)))
	t += dt
	_lay()
	fx.step(dt)   # 배경 음악 굽기(Bgm.step)는 허브가 프레임마다 한다
	wipe_armed = maxf(0.0, wipe_armed - dt)
	var sh := fx.shake
	shake_off = Vector2(randf_range(-sh, sh), randf_range(-sh, sh))
	if scr == Scr.GAME:
		_step_game(dt)
	if shot_path != "" and t >= shot_at and shot_at > 0.0:
		get_viewport().get_texture().get_image().save_png(shot_path)
		get_tree().quit()
	if input_test:
		_input_test_step()
	if ui_test:
		_ui_test_step()
	var clip := _board_rect().grow(12)
	board_layer.position = clip.position
	board_layer.size = clip.size
	board_layer.visible = scr == Scr.GAME
	queue_redraw()
	board_layer.queue_redraw()
	fx_layer.queue_redraw()
	top_layer.queue_redraw()


func _step_game(dt: float) -> void:
	for v in vis:
		v.land = maxf(0.0, v.land - dt / D.LAND_T)
		v.born = maxf(0.0, v.born - dt * 3.0)
		v.sad = maxf(0.0, v.sad - dt * 1.6)
		v.hurt = maxf(0.0, v.hurt - dt * 3.0)
		if t > v.blink + 0.13:
			v.blink = t + randf_range(D.BLINK_GAP.x, D.BLINK_GAP.y)
			var a := randf() * TAU
			v.look = Vector2(cos(a), sin(a)) * randf()

	# 떨어지기 — 상태와 상관없이 늘 돈다(시작 창 뒤에서도 판이 채워진다).
	# 대각선으로 미끄러진 것도 있으므로 off 를 벡터째로 0 을 향해 줄인다.
	var falling := false
	for v in vis:
		if not v.falling:
			continue
		v.vy = minf(v.vy + D.FALL_G * dt, D.FALL_VMAX)
		var d: float = v.off.length()
		var step: float = v.vy * dt
		if step >= d:
			v.off = Vector2.ZERO
			v.vy = 0.0
			v.falling = false
			v.land = 1.0
		else:
			v.off -= v.off / d * step
			falling = true

	for i in range(ghosts.size() - 1, -1, -1):
		var g: Dictionary = ghosts[i]
		g.t += dt
		if g.t >= D.POP_T:
			var c: Color = P.jelly(g.c) if g.sp != D.SP_RAINBOW else Color(1, 1, 1)
			fx.pop(_gp(g.at), c, cs, g.power)
			ghosts.remove_at(i)

	state_t += dt
	match st:
		St.IDLE:
			idle_t += dt
			if idle_t > D.HINT_T and hint.is_empty():
				hint = play.b.find_move()
			if auto and idle_t > 0.35:
				var m := play.b.find_move()
				if not m.is_empty():
					_try_swap(m[0], m[1])
		St.SWAP, St.BACK:
			var k := G2.smooth(state_t / D.SWAP_T)
			var d := _cell_xy(swap_b) - _cell_xy(swap_a)
			vis[swap_a].off = d * k
			vis[swap_b].off = -d * k
			if state_t >= D.SWAP_T:
				vis[swap_a].off = Vector2.ZERO
				vis[swap_b].off = Vector2.ZERO
				_swap_vis(swap_a, swap_b)
				if st == St.SWAP:
					_after_swap()
				else:
					st = St.IDLE
		St.POP:
			# 날개가 아직 날고 있으면 기다린다
			var waiting := false
			for g in ghosts:
				if g.t < 0.0:
					waiting = true
			if state_t >= D.POP_T and not waiting:
				_do_fall()
		St.FALL:
			if not falling:
				_after_fall()
		St.TURN:
			var k := G2.smooth(state_t / maxf(0.01, turn_len))
			for v in vis:
				if v.fly != Vector2.ZERO:
					v.off = v.fly * (1.0 - k)
			if state_t >= turn_len:
				for v in vis:
					if v.fly != Vector2.ZERO:
						v.fly = Vector2.ZERO
						v.off = Vector2.ZERO
				_after_turn()
		St.SHUF:
			var k := G2.smooth(state_t / 0.45)
			for v in vis:
				v.off = v.fly * (1.0 - k)
			if k >= 1.0:
				for v in vis:
					v.fly = Vector2.ZERO
				st = St.IDLE
		St.BONUS:
			if state_t >= D.BONUS_STEP_T:
				state_t = 0.0
				var i := play.bonus_pick()
				if i >= 0:
					vis[i].born = 1.0
					fx.merge(_gp(_cell_xy(i)), [], P.jelly(play.b.col[i]), cs)
					fx.text(_gp(_cell_xy(i)), "+%d" % D.BONUS_MOVE_PTS, 28, P.GOLD, 50, 0.6)
					Snd.play("make", 1.0 + (10 - mini(play.moves_left, 10)) * 0.05)
				else:
					bonus_fired = true
					var r := play.bonus_fire()
					if r.is_empty():
						_finish(true)
					else:
						_show(r)

	if _ta() and _playing():
		var before := time_left
		time_left = maxf(0.0, time_left - dt)
		if time_left < D.WARN_T and ceilf(time_left) != ceilf(before):
			Snd.play("tick")
		if time_left <= 0.0 and st == St.IDLE:
			_game_over()
		if combo_t > 0.0:
			combo_t -= dt
			if combo_t <= 0.0:
				combo = 0
		if fever_t > 0.0:
			fever_t -= dt
			fever = maxf(0.0, fever_t / D.FEVER_T)
		else:
			fever = maxf(0.0, fever - D.FEVER_DECAY * dt)
	if _playing():
		twinkle_t -= dt
		if twinkle_t <= 0.0:
			twinkle_t = 0.18
			var i := randi() % play.b.sp.size()
			if play.b.is_jelly(i) and play.b.sp[i] != D.SP_NONE:
				fx.twinkle(_gp(_cell_xy(i)), cs)
	shown = lerpf(shown, play.score, minf(1.0, dt * 10.0))
	shuf_msg = maxf(0.0, shuf_msg - dt)

# ==================== 입력 ====================

## 클릭이 레이어에 먹히면 키보드는 멀쩡한데 마우스만 안 된다 — 화면을 봐서는 모른다.
## 진짜 이벤트를 흘려 넣고, 입력은 다음 프레임에 처리되므로 몇 프레임 뒤에 본다.
func _input_test_step() -> void:
	_it_step += 1
	if _it_step < 400 and st == St.SWAP:
		print("INPUT TEST OK — 끌기로 바꾸기가 시작됨")
		get_tree().quit(0)
		return
	if _it_step < 400 and st == St.IDLE and _it_step % 30 == 0:
		var m := play.b.find_move()
		# 창 좌표로 넣어야 한다 — 창(450×800)이 캔버스(720×1280)보다 작게 늘려져 있다
		var xf := get_viewport().get_final_transform()
		var a := xf * (_gp(_cell_xy(m[0])) - shake_off)
		var c := xf * (_gp(_cell_xy(m[1])) - shake_off)
		for e in [_mb(a, true), _mm(a.lerp(c, 0.5)), _mm(c), _mb(c, false)]:
			Input.parse_input_event(e)
		return
	if _it_step >= 400:
		print("INPUT TEST FAILED — 끌어도 안 바뀜")
		get_tree().quit(1)


## --ui-test: 처음 → 모험 → 1번 → 시작 창 → 바꾸기 → Esc 를 진짜 클릭 · 키로 지나간다.
## 화면마다 클릭이 다른 길로 새지 않는지 본다. 실패하면 종료 코드 1.
var _ui_step := 0
var _ui_wait := 0
var _ui_vol := 1.0


func _ui_test_step() -> void:
	_ui_wait += 1
	if _ui_wait < 20:
		return
	_ui_wait = 0
	var xf := get_viewport().get_final_transform()
	var ok := true
	var what := ""
	match _ui_step:
		0:
			_click_at(xf * _title_btn(0).get_center())
		1:
			ok = scr == Scr.MAP
			what = "처음 → 모험"
			_click_at(xf * _map_rect(0).get_center())
		2:
			ok = scr == Scr.GAME and st == St.INTRO and stage_n == 0
			what = "모험 → 1번 스테이지"
			if guide_open:
				# 처음 보는 장애물 안내가 떴다 — 누르면 닫히고 시작 창이 남아야 한다
				ok = ok and guide_fresh
				what = "새 장애물 안내"
				_click_at(xf * (vs * 0.5))
				_ui_step -= 1
			else:
				_click_at(xf * (vs * 0.5))
		3:
			ok = st != St.INTRO
			what = "시작 창 닫기"
		4:
			if st != St.IDLE:
				_ui_step -= 1   # 다 떨어질 때까지 기다린다
			else:
				var m := play.b.find_move()
				var a := xf * (_gp(_cell_xy(m[0])) - shake_off)
				var c := xf * (_gp(_cell_xy(m[1])) - shake_off)
				for e in [_mb(a, true), _mm(c), _mb(c, false)]:
					Input.parse_input_event(e)
		5:
			ok = st != St.IDLE or play.moves_left < int(play.stage.moves)
			what = "끌어서 바꾸기"
			_press_key(KEY_ESCAPE)
		6:
			ok = scr == Scr.MAP
			what = "Esc → 목록"
			_click_at(xf * _guide_btn().get_center())
		7:
			ok = scr == Scr.GUIDE and guide_from == Scr.MAP
			what = "목록 → 도감"
			_click_at(xf * _guide_nav(1).get_center())
		8:
			ok = guide_page == 1
			what = "도감 다음 쪽"
			_press_key(KEY_ESCAPE)
		9:
			ok = scr == Scr.MAP
			what = "도감 Esc → 목록"
			_click_at(xf * _back_rect().get_center())
		10:
			ok = scr == Scr.TITLE
			what = "목록 → 처음"
			_click_at(xf * _title_btn(2).get_center())
		11:
			ok = scr == Scr.GUIDE
			what = "처음 → 도감"
			_click_at(xf * _close_rect().get_center())
		12:
			ok = scr == Scr.TITLE
			what = "도감 → 처음"
			_click_at(xf * _title_btn(3).get_center())
		13:
			ok = scr == Scr.GUIDE and guide_list == Guide.SPECIALS
			what = "처음 → 좋은 젤리 도감"
			_press_key(KEY_ESCAPE)
		14:
			ok = scr == Scr.TITLE
			what = "좋은 젤리 도감 Esc → 처음"
			_click_at(xf * _title_btn(4).get_center())
		15:
			ok = scr == Scr.RANK
			what = "처음 → 순위"
			_press_key(KEY_ESCAPE)
		16:
			ok = scr == Scr.TITLE
			what = "순위 Esc → 처음"
			_ui_vol = Sv.vol_sfx
			_click_at(xf * _sound_btn(0).get_center())
		17:
			ok = Vol.open
			what = "음량 단추 → 음량 창"
			_click_at(xf * Vol.minus_rect(vs, 1).get_center())   # 효과음 한 칸 내리기
		18:
			ok = Vol.open and absf(Sv.vol_sfx - maxf(0.0, _ui_vol - Vol.STEP)) < 0.02
			what = "음량 창 - 단추"
			Vol.set_v(1, _ui_vol)   # 되돌려 둔다
			_click_at(xf * Vol.close_rect(vs).get_center())
		19:
			ok = not Vol.open
			what = "음량 창 닫기"
		20:
			print("UI TEST OK")
			get_tree().quit(0)
			return
	if not ok:
		print("UI TEST FAILED at: ", what)
		get_tree().quit(1)
		return
	_ui_step += 1


func _press_key(k: int) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.pressed = true
	Input.parse_input_event(e)


func _click_at(p: Vector2) -> void:
	Input.parse_input_event(_mb(p, true))
	Input.parse_input_event(_mb(p, false))


func _mb(p: Vector2, down: bool) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = p
	e.global_position = p
	return e


func _mm(p: Vector2) -> InputEventMouseMotion:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	return e


func _unhandled_input(ev: InputEvent) -> void:
	var key := ev as InputEventKey
	if key != null:
		if name_edit != null:
			# 이름 입력 중 — Esc 로 취소, 나머지 키는 입력칸 것이다
			if key.pressed and key.keycode == KEY_ESCAPE:
				name_edit.queue_free()
				name_edit = null
			return
		if key.pressed and not key.echo:
			_key(key.keycode)
		return
	var mb := ev as InputEventMouseButton
	if Vol.open:
		if mb != null and mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			Vol.release()
		elif ev is InputEventMouseMotion:
			Vol.motion(ev.position, vs)
		if mb == null or not mb.pressed:
			return
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			_click(mb.position)
		elif pressing:
			# 끌지 않고 뗐다 — 탭 두 번으로 바꾸기
			pressing = false
			var c := press_cell
			if sel >= 0 and sel != c and play.b.adjacent(sel, c):
				_try_swap(sel, c)
			elif sel == c:
				sel = -1
			else:
				sel = c
		return
	var mm := ev as InputEventMouseMotion
	if mm != null and pressing:
		var d := mm.position - press_pos
		if d.length() > cs * 0.35:
			pressing = false
			var x := press_cell % _bw()
			var y := press_cell / _bw()
			if absf(d.x) > absf(d.y):
				x += 1 if d.x > 0 else -1
			else:
				y += 1 if d.y > 0 else -1
			if x >= 0 and x < _bw() and y >= 0 and y < _bh():
				_try_swap(press_cell, y * _bw() + x)


func _click(p: Vector2) -> void:
	if Vol.press(p, vs):   # 음량 창이 떠 있으면 그 창이 먼저 받는다
		return
	if name_edit != null:
		# 입력칸 밖을 누르면 적은 대로 정한다(입력칸 안 클릭은 GUI 가 먼저 받아 여기 안 온다)
		_set_name(name_edit.text)
		name_edit.queue_free()
		name_edit = null
		return
	if rules.click(p, vs):
		return
	if scr == Scr.TITLE and _rules_rect().has_point(p):
		_open_rules()
		return
	match scr:
		Scr.TITLE:
			for k in TITLE_N:
				if _title_btn(k).has_point(p):
					_title_go(k)
			for k in 2:
				if _sound_btn(k).has_point(p):
					_toggle_sound(k)
			if _wipe_btn().has_point(p):
				_wipe_press()
			if _hub_btn().has_point(p):
				Hub.leave(self)
		Scr.NAME:
			if _name_btn().has_point(p):
				_ask_name()
		Scr.RANK:
			if _close_rect().has_point(p):
				scr = Scr.TITLE
				return
			for k in 2:
				if _rank_btn(k).has_point(p):
					rank_tab = k
			if _rank_btn(2).has_point(p):
				_ask_name()
		Scr.MAP:
			if _back_rect().has_point(p):
				scr = Scr.TITLE
				return
			if _guide_btn().has_point(p):
				_open_guide()
				return
			for k in 2:
				if _page_btn(k).has_point(p):
					var pg := clampi(_map_page() + (1 if k == 1 else -1), 0, _pages() - 1)
					map_sel = mini(pg * MAP_PAGE, Stages.count() - 1)
					return
			for n in Stages.count():
				if _map_rect(n).has_point(p) and n < Sv.unlocked():
					_start_stage(n)
					return
		Scr.GUIDE:
			if _close_rect().has_point(p):
				scr = guide_from
				return
			_guide_click(p)
		Scr.GAME:
			# 덮고 있는 것부터 — 장애물 창이 떠 있으면 판을 누르지 않는다
			if guide_open:
				if _close_rect().has_point(p) or not _guide_click(p):
					guide_open = false
					guide_fresh = false
				return
			if _vol_play_btn().has_point(p):
				Vol.open = true
				return
			if _info_btn().has_point(p):
				_open_info()
				return
			if st == St.WIN or st == St.LOSE or st == St.OVER:
				for k in 3:
					if _panel_btn(k).has_point(p) and _panel_has(k):
						_panel_go(k)
				return
			if Hub.std_rect("hub", vs).has_point(p):   # 판의 "나가기" 는 왼쪽 위 표준 자리 · 크기
				_leave()
				return
			if st == St.INTRO:
				st = St.FALL
				return
			press_cell = _cell_at(p)
			press_pos = p
			pressing = press_cell >= 0
			if pressing and st == St.IDLE and play.b.col[press_cell] == Board.GEAR:
				# 톱니는 눌러서 방향만 바꾼다 — 이동을 쓰지 않는다
				play.b.gear_dir[press_cell] *= -1
				vis[press_cell].hurt = 1.0
				Snd.play("chain", 0.8)
				pressing = false


func _key(k: int) -> void:
	var enter := k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_SPACE
	if Vol.open:
		if k == KEY_ESCAPE or enter:
			Vol.close()
		return
	if rules.key(k):
		return
	match scr:
		Scr.TITLE:
			if k == KEY_UP:
				title_sel = (title_sel + TITLE_N - 1) % TITLE_N
			elif k == KEY_DOWN:
				title_sel = (title_sel + 1) % TITLE_N
			elif k >= KEY_1 and k < KEY_1 + TITLE_N:
				_title_go(k - KEY_1)
			elif k == KEY_M:
				_toggle_sound(0)
			elif k == KEY_S:
				_toggle_sound(1)
			elif k == KEY_DELETE and Sv.all_open:
				_wipe_press()
			elif k == KEY_ESCAPE:
				Hub.leave(self)
			elif enter:
				_title_go(title_sel)
		Scr.NAME:
			if enter:
				_ask_name()
		Scr.RANK:
			match k:
				KEY_LEFT, KEY_RIGHT, KEY_TAB:
					rank_tab = 1 - rank_tab
				KEY_N:
					_ask_name()
				KEY_ESCAPE:
					scr = Scr.TITLE
		Scr.MAP:
			var n := Stages.count()
			match k:
				KEY_LEFT:
					map_sel = maxi(0, map_sel - 1)
				KEY_RIGHT:
					map_sel = mini(n - 1, map_sel + 1)
				KEY_UP:
					map_sel = maxi(0, map_sel - MAP_COLS)
				KEY_DOWN:
					map_sel = mini(n - 1, map_sel + MAP_COLS)
				KEY_PAGEUP:
					map_sel = maxi(0, map_sel - MAP_PAGE)
				KEY_PAGEDOWN:
					map_sel = mini(n - 1, map_sel + MAP_PAGE)
				KEY_ESCAPE:
					scr = Scr.TITLE
				KEY_G:
					_open_guide()
			if enter and map_sel < Sv.unlocked():
				_start_stage(map_sel)
		Scr.GUIDE:
			match k:
				KEY_LEFT, KEY_PAGEUP, KEY_UP:
					guide_page = maxi(0, guide_page - 1)
				KEY_RIGHT, KEY_PAGEDOWN, KEY_DOWN:
					guide_page = mini(Guide.pages(guide_list) - 1, guide_page + 1)
				KEY_ESCAPE, KEY_G:
					scr = guide_from
		Scr.GAME:
			if guide_open:
				match k:
					KEY_LEFT, KEY_PAGEUP, KEY_UP:
						guide_page = maxi(0, guide_page - 1)
					KEY_RIGHT, KEY_PAGEDOWN, KEY_DOWN:
						guide_page = mini(Guide.pages(guide_list) - 1, guide_page + 1)
					_:
						guide_open = false
						guide_fresh = false
				return
			if k == KEY_G and _info_btn().has_area():
				_open_info()
				return
			match st:
				St.INTRO:
					if enter:
						st = St.FALL
					elif k == KEY_ESCAPE:
						_leave()
				St.WIN, St.LOSE, St.OVER:
					if enter:
						_panel_go(0)
					elif k == KEY_R:
						_panel_go(1 if st == St.WIN else 0)
					elif k == KEY_ESCAPE:
						_panel_go(2)
				_:
					if k == KEY_ESCAPE:
						_leave()


func _title_go(k: int) -> void:
	if k == 0:
		scr = Scr.MAP
		map_sel = mini(Sv.unlocked(), Stages.count()) - 1
	elif k == 1:
		_start_ta()
	elif k == 2:
		_open_guide()
	elif k == 3:
		_open_specials()
	else:
		scr = Scr.RANK
		Net.open_board()   # 이름 · 최고 기록을 먼저 올리고, 그다음 순위를 받는다


## 음량 창을 연다(예전에는 0 = 음악, 1 = 효과음 켬/끔이었다 — 지금은 막대 셋이 있는 창 하나).
func _toggle_sound(_k: int) -> void:
	Vol.open = true


## 이름 바꾸기. 웹은 브라우저 입력창(prompt) — 폰 키보드 · 한글 입력이 그대로 된다.
## 데스크톱은 LineEdit 를 잠깐 띄운다(이 게임에서 유일한 GUI 노드).
func _ask_name() -> void:
	if OS.has_feature("web"):
		var r = JavaScriptBridge.eval("prompt('순위에 쓸 이름 (10자까지)', %s)" % JSON.stringify(Sv.name))
		if r is String:
			_set_name(r)
		return
	if name_edit != null:
		return
	name_edit = LineEdit.new()
	name_edit.text = Sv.name
	name_edit.max_length = 10
	name_edit.add_theme_font_override("font", P.font())
	name_edit.add_theme_font_size_override("font_size", 40)
	name_edit.position = Vector2(vs.x * 0.5 - 220, vs.y * 0.5 - 40)
	name_edit.size = Vector2(440, 80)
	add_child(name_edit)
	name_edit.grab_focus()
	name_edit.select_all()
	name_edit.text_submitted.connect(func(s: String):
		_set_name(s)
		name_edit.queue_free()
		name_edit = null)


func _set_name(s: String) -> void:
	s = s.strip_edges().left(10)
	if s == "":
		return
	var changed := s != Sv.name or not Sv.named
	Sv.name = s
	Sv.named = true   # 미리 채워 둔 이름을 그대로 확인해도 정한 것으로 본다
	Sv.save_()
	if scr == Scr.NAME:
		scr = Scr.TITLE
		Net.flush(true)
	elif changed:
		Net.open_board()


func _open_guide() -> void:
	guide_from = scr
	guide_page = 0
	guide_list = Guide.entries()
	guide_title = "장애물 도감"
	scr = Scr.GUIDE


## 좋은 젤리 도감 — 특수 젤리와 조합. 장애물 도감과 같은 화면에 목록만 바꿔 띄운다.
func _open_specials() -> void:
	guide_from = scr
	guide_page = 0
	guide_list = Guide.SPECIALS
	guide_title = "좋은 젤리 도감"
	scr = Scr.GUIDE


## 게임 중 장애물 창 — 화면을 바꾸지 않고 겹쳐 띄운다(판 상태를 그대로 둔다).
func _open_info() -> void:
	guide_list = Guide.in_stage(play.stage)
	guide_page = 0
	guide_open = true


## 오른쪽 위 "장애물" 단추. 타임 어택이거나 장애물이 없는 판엔 없다.
func _info_btn() -> Rect2:
	if play == null or _ta() or Guide.in_stage(play.stage).is_empty():
		return Rect2()
	return Rect2(vs.x - 328, 18, 132, 52)   # 음량(오른쪽 위 표준 자리) 왼쪽


## 도감 쪽 넘기기 — 도감 화면과 게임 중 창이 같이 쓴다.
func _guide_click(p: Vector2) -> bool:
	for k in 2:
		if _guide_nav(k).has_point(p):
			guide_page = clampi(guide_page + (1 if k == 1 else -1), 0, Guide.pages(guide_list) - 1)
			return true
	return false


## 이겼을 때만 "다시"가 따로 있다(주 단추가 "다음"이라서). 졌을 때 · 타임 어택은 주 단추가 "다시".
func _panel_has(k: int) -> bool:
	return k != 1 or st == St.WIN


func _panel_go(k: int) -> void:
	match k:
		0:
			if st == St.WIN and stage_n + 1 < Stages.count():
				_start_stage(stage_n + 1)
			elif st == St.WIN:
				_leave()
			elif _ta():
				_start_ta()
			else:
				_start_stage(stage_n)
		1:
			_start_stage(stage_n)
		2:
			_leave()

func _draw_top() -> void:
	var ci := top_layer
	match scr:
		Scr.TITLE:
			_draw_title(ci)
		Scr.MAP:
			_draw_map(ci)
		Scr.GUIDE:
			_draw_guide(ci)
		Scr.RANK:
			_draw_rank(ci)
		Scr.NAME:
			_draw_name(ci)
		Scr.GAME:
			if _ta():
				_draw_hud_ta(ci)
			else:
				_draw_hud_stage(ci)
			UiKit.button(ci, vs, "hub", "jelly", t, "나가기")   # 다른 게임과 같은 자리 · 이름 · 단추(예전엔 작은 "목록" · "처음")
			UiKit.button(ci, vs, "vol", "jelly", t)
	fx.draw_texts(ci)
	if shuf_msg > 0.0:
		G2.text_mid(ci, Vector2(vs.x * 0.5, _board_rect().get_center().y), "섞는 중!", 64,
				Color(1, 1, 1, minf(1.0, shuf_msg * 2.0)), 14)
	if scr == Scr.GAME and guide_open:
		# 시작 창 · 결과 창은 접어 둔다 — 같이 그리면 비쳐서 둘 다 안 읽힌다
		ci.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.1, 0.03, 0.2, 0.75))
		_draw_guide(ci)
	elif scr == Scr.GAME:
		match st:
			St.INTRO:
				_draw_intro(ci)
			St.WIN, St.LOSE:
				_draw_result(ci)
			St.OVER:
				_draw_over(ci)
		if _info_btn().has_area():
			_btn(ci, _info_btn(), "장애물", Color8(120, 170, 255), 26)
	Vol.draw(ci, vs, t)   # 음량 창은 맨 위
