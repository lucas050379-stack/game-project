extends "res://src/gangho/main_draw.gd"
## 강호일생 — 진입점(허브가 자식으로 연다). 화면 배치 · 입력 · 그리기.
##
## 계산은 전부 [GhRun] · [GhLife] 에 있고 여기는 **시간을 흘리고 보여 주기만** 한다.
## 해마다 `year_t` 가 1 을 넘으면 `run.step()` 한 번 — 갈림길 앞에서는 시간이 멈춘다.
##
## 화면: 처음(TITLE) → 태어나기(BIRTH, 출생을 하나씩 뽑아 보여 줌) → 일생(LIFE) → 묘비(END) · 지난 인생(RECORDS).
## **자리 함수(`*_rect`)를 그리기와 클릭이 같이 본다** — 키만 되고 마우스가 안 되는 화면을 만들지 않으려고.
## 가로(1280×720)는 왼쪽 인물 · 가운데 연대기 · 오른쪽 동년배 세 단, 세로(720×1280)는 위아래로 쌓는다.
##
## **화면 글자에 `·` `—` `×` `→` 와 한자를 쓰지 마세요**(Jua 에 없어 웹에서 네모).

enum Scr { TITLE, BIRTH, LIFE, END, RECORDS, BOOK }

var scr := Scr.TITLE
var year_t := 0.0
var hover := ""
var _drag_acc := 0.0   ## 손가락 끌기 — 쌓인 거리(DRAG_STEP 마다 휠 한 칸, 12-04 폰 대응)
const DRAG_STEP := 36.0
# 확인용 실행
var shot_path := ""
var shot_at := 0.0
var gh_age := -1
var gh_screen := ""
var gh_seed := -1
var gh_modal := ""
var book_tab := 0
var book_page := 0           ## 도감 · 지난 인생 창의 쪽(공통 도감 창처럼 이전 / 다음 · ←/→)
var _bk := UiBook.new()      ## 자리만 빌린다 — 창 · 닫기 · 이전/다음 자리를 다른 네 게임의 도감 창과 같게(docs/adr/0008)
var _tour_i := 0
var _tour_t := 0.0
var _ct := 0.0
var _cs := 0

func _ready() -> void:
	Bgm.use("gangho")
	GhSnd.init(Hub.host(self))
	GhSv.load_()
	auto = GhSv.auto_pick
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot_path = a.substr(7)
		elif a.begins_with("--shot-at="):
			shot_at = float(a.substr(10))
		elif a == "--gh-auto":
			gh_auto = true
		elif a.begins_with("--gh-age="):
			gh_age = int(a.substr(9))
		elif a.begins_with("--gh-screen="):
			gh_screen = a.substr(12)
		elif a.begins_with("--gh-seed="):
			gh_seed = int(a.substr(10))
		elif a.begins_with("--gh-tour="):
			tour = a.substr(10)
		elif a == "--gh-click-test":
			click_test = true
			if gh_seed < 0:
				gh_seed = 3   # 일흔둘까지 사는 씨앗 — 무작위면 아기 때 죽어 묘비로 넘어가 "멈춤" 검사가 엉뚱하게 실패했다
		elif a.begins_with("--gh-modal="):
			gh_modal = a.substr(11)
	if gh_auto or gh_age >= 0 or gh_screen != "" or click_test or tour != "":
		no_save = gh_auto or gh_age >= 0 or gh_screen != "" or tour != ""
	_prepare.call_deferred()


## 확인용 실행이 바로 원하는 화면으로 가게 한다.
func _prepare() -> void:
	vs = get_viewport_rect().size
	if gh_auto:
		_new_life()
		_start_life()
		run.me.ai_plan = true
		auto = true
		speed_i = SPEEDS_N - 1
	elif gh_age >= 0:
		_new_life()
		_start_life()
		run.me.ai_plan = true
		_fast_forward(gh_age)
		modal = gh_modal
	elif gh_screen == "birth":
		_new_life()
		birth_t = 99.0
	elif gh_screen == "end":
		_new_life()
		_start_life()
		_fast_forward(200)
	elif gh_screen == "records":
		scr = Scr.RECORDS


# ==================== 흐름 ====================


func _new_life() -> void:
	var s := gh_seed if gh_seed >= 0 else int(Time.get_ticks_usec() % 2147483647) ^ randi()
	run = GhRun.new(s)
	scr = Scr.BIRTH
	birth_t = 0.0
	review = false
	modal = ""
	seen_at.clear()
	scroll = 0.0
	GhSnd.play("birth")


func _start_life() -> void:
	_tip("start", "한 해가 저절로 흐른다. 갈림길이 오면 골라 주면 되고, 위 단추로 빠르기를 바꾼다.")
	scr = Scr.LIFE
	if click_test:
		run.me.immortal = true
	year_t = 0.0
	paused = false
	choice_t = 0.0


## 갈림길은 성향대로 고르며 그 나이까지(캡처 · 확인용).
func _fast_forward(target: int) -> void:
	var guard := 0
	while not run.done() and run.me.age < target and guard < 400:
		run.step()
		while run.waiting():
			run.me.choose(run.me.auto_index())
		guard += 1
	for i in run.me.lines.size():
		seen_at[i] = -9.0
	run.me.moments.clear()
	if run.done():
		_finish()


func _finish() -> void:
	run.finish_peers()
	end_fresh = false
	if not no_save:
		end_fresh = GhSv.add(run.me)
	scr = Scr.END
	GhSnd.play("bell")


func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	Bgm.mood(scr == Scr.LIFE and run != null and run.me != null and run.me.alive and run.me.hp < 30.0)   # 상황 음악(11-09): 건강이 위태로우면
	t += dt
	vs = get_viewport_rect().size
	match scr:
		Scr.BIRTH:
			birth_t += dt
		Scr.LIFE:
			_life_tick(dt)
	if click_test:
		_click_test_step(dt)
	if tour != "":
		_tour_step(dt)
	if gh_auto and scr == Scr.END and t > 1.0:
		print("GANGHO AUTO OK  %s  %d세  %s" % [run.me.name, run.me.age, run.me.title()])
		get_tree().quit(0)
	if shot_path != "" and t >= shot_at and shot_at > 0.0:
		get_viewport().get_texture().get_image().save_png(shot_path)
		get_tree().quit()
	queue_redraw()


func _life_tick(dt: float) -> void:
	# 전환점 삽화 — 떠 있는 동안 시간이 멈춘다. 자동이면 잠깐 보여 주고 넘긴다
	if not review and run != null and modal == "" and not run.me.moments.is_empty():
		modal = "moment"
		moment_t = 0.0
		GhSnd.play("gong", 0.8)
	tip_t = maxf(0.0, tip_t - dt)
	if modal == "moment":
		moment_t += dt
		if gh_auto or (auto and moment_t > 3.5):
			_next_moment()
		return
	if review or modal != "" or run == null:
		return
	if run.done():
		_finish()
		return
	if run.waiting():
		choice_t += dt
		var wait := GhD.CHOICE_AUTO_SEC / maxf(1.0, _speed() * 0.5)
		if gh_auto:
			wait = 0.05
		if auto and choice_t >= wait:
			_choose(run.me.auto_index())
		return
	if paused:
		return
	var sec := GhD.YEAR_SEC * (GhD.CHILD_K if run.me.age < 5 else 1.0)
	var sp := _speed() * (20.0 if gh_auto else 1.0)
	year_t += dt * sp / sec
	var guard := 0
	while year_t >= 1.0 and not run.waiting() and not run.done() and guard < 20:
		year_t -= 1.0
		_step_year()
		guard += 1


func _step_year() -> void:
	var n0 := run.me.lines.size()
	run.step()
	_on_new_lines(n0)


func _on_new_lines(n0: int) -> void:
	_tips_check()
	var lines: Array = run.me.lines
	var played := false
	for i in range(n0, lines.size()):
		seen_at[i] = t
		if played:
			continue
		match String(lines[i].kind):
			"death":
				played = true   # 묘비 화면이 종을 친다
			"realm":
				GhSnd.play("gong")
				played = true
			"big":
				GhSnd.play("pluck")
				played = true
			"choice":
				GhSnd.play("pick")
				played = true
			"world":
				if String(lines[i].txt).find("정마대전이 시작") >= 0 or String(lines[i].txt).find("난리") >= 0:
					GhSnd.play("drum")
					played = true
	if run.waiting():
		choice_t = 0.0
	if scroll > 0.0:
		pass   # 위로 올려 읽는 중이면 그 자리를 지킨다


func _choose(i: int) -> void:
	if run == null or not run.waiting():
		return
	var n0 := run.me.lines.size()
	run.me.choose(i)
	_on_new_lines(n0)
	GhSnd.play("pick", 1.3)
	choice_t = 0.0


## 다음 "일" 까지 건너뛴다 — 아무 일 없는 해(한 줄 · 세상 소식뿐)는 넘긴다. 갈림길이면 멈춘다.
func _skip() -> void:
	if run == null or run.done():
		return
	var guard := 0
	while guard < 40 and not run.waiting() and not run.done():
		var n0 := run.me.lines.size()
		_step_year()
		guard += 1
		var notable := false
		for i in range(n0, run.me.lines.size()):
			if not (String(run.me.lines[i].kind) in ["flavor", "world"]):
				notable = true
		if notable:
			break
	year_t = 0.0


# ==================== 자리 ====================
# 그리기와 클릭이 같은 함수를 본다.


const BOOK_TITLES := ["인생 도감", "칭호 도감", "명예의 전당"]
const LIVES_PER_PAGE := 6


## tab -1 = 지난 인생, 0 인생 도감 · 1 칭호 도감 · 2 명예의 전당
func _book_open(tab: int) -> void:
	scr = Scr.RECORDS if tab < 0 else Scr.BOOK
	book_tab = maxi(0, tab)
	book_page = 0


func _book_pages() -> int:
	if scr == Scr.RECORDS:
		return maxi(1, ceili(GhSv.lives.size() / float(LIVES_PER_PAGE)))
	if book_tab == 0:
		return 1 + ceili((JOB_LIST.size() - 1) / float(JOBS_PER_PAGE))
	return 1


func _book_click(p: Vector2) -> void:
	var n := _book_pages()
	if _bk.close_rect(vs).has_point(p):
		scr = Scr.TITLE
	elif n > 1 and _bk.nav_rect(vs, 0).has_point(p):
		book_page = maxi(0, book_page - 1)   # 끝에서 돌지 않는다(공통 도감 창과 같게)
	elif n > 1 and _bk.nav_rect(vs, 1).has_point(p):
		book_page = mini(n - 1, book_page + 1)


func _book_key(k: Key) -> void:
	var n := _book_pages()
	match k:
		KEY_ESCAPE, KEY_BACKSPACE:
			scr = Scr.TITLE
		KEY_LEFT, KEY_A:
			book_page = (book_page + n - 1) % n
		KEY_RIGHT, KEY_D:
			book_page = (book_page + 1) % n


## 처음 화면 위에 창 틀(한지)을 그리고 안쪽 내용 칸을 돌려준다.
func _book_frame(title: String) -> Rect2:
	_draw_title()
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.02, 0.01, 0.0, 0.6), true)
	var p := _bk.panel(vs)
	GhArt.paper(self, p)
	GhArt.text_mid(self, Vector2(p.get_center().x, p.position.y + 42), title, 40.0, GhD.INK)
	_btn(_bk.close_rect(vs), "닫기", false, 24.0)
	var n := _book_pages()
	if n > 1:
		for k in 2:
			_btn(_bk.nav_rect(vs, k), "이전" if k == 0 else "다음", false, 24.0)
		GhArt.text_mid(self, Vector2(p.get_center().x, _bk.nav_rect(vs, 0).get_center().y), "%d / %d" % [book_page + 1, n], 24.0, GhD.INK)
	return Rect2(p.position.x + 4, p.position.y + 72, p.size.x - 8, p.size.y - 148)


# ==================== 입력 ====================


func _unhandled_input(e: InputEvent) -> void:
	if Vol.open:
		Vol.handle(e, vs)   # 처음 화면 오른쪽 위 "음량" 창
		return
	if e is InputEventScreenTouch and e.pressed:
		_drag_acc = 0.0
	if e is InputEventScreenDrag:   # 손가락을 위로 밀면 휠 아래(목록이 위로 올라감)
		mouse = e.position
		_drag_acc += e.relative.y
		while absf(_drag_acc) >= DRAG_STEP:
			_wheel(-signf(_drag_acc))
			_drag_acc -= signf(_drag_acc) * DRAG_STEP
		return
	if e is InputEventMouseMotion:
		mouse = e.position
		return
	var mb := e as InputEventMouseButton
	if mb != null and mb.pressed:
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_wheel(-1.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_wheel(1.0)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			mouse = mb.position
			_click(mb.position)
		return
	var k := e as InputEventKey
	if k != null and k.pressed and not k.echo:
		_key(k.keycode)


func _wheel(d: float) -> void:
	if scr == Scr.LIFE and modal == "":
		scroll = maxf(0.0, scroll - d * 60.0)


func _click(p: Vector2) -> void:
	if rules.click(p, vs):
		return
	if scr == Scr.TITLE and _rules_rect().has_point(p):
		_open_rules()
		return
	match scr:
		Scr.TITLE:
			if _title_btn(0).has_point(p):
				_new_life()
			elif _title_btn(1).has_point(p):
				_book_open(-1)   # 지난 인생
			elif _title_btn(2).has_point(p):
				_book_open(0)    # 인생 도감
			elif _title_btn(3).has_point(p):
				Hub.leave(self)
			elif _title_btn(4).has_point(p):
				Vol.open = true
			elif _title_btn(5).has_point(p):
				_book_open(1)    # 칭호 도감
			elif _title_btn(6).has_point(p):
				_book_open(2)    # 명예의 전당
		Scr.BIRTH:
			if _birth_all() and _birth_go().has_point(p):
				_start_life()
			elif _exit_rect().has_point(p):
				scr = Scr.TITLE
			else:
				birth_t = 99.0   # 아무 데나 누르면 다 드러낸다
		Scr.LIFE:
			_click_life(p)
		Scr.END:
			if _end_btn(0).has_point(p):
				_new_life()
			elif _end_btn(1).has_point(p):
				review = true
				scr = Scr.LIFE
				scroll = 0.0
			elif _end_btn(2).has_point(p):
				scr = Scr.TITLE
		Scr.RECORDS, Scr.BOOK:
			_book_click(p)


func _click_life(p: Vector2) -> void:
	if tip_t > 0.0 and _tip_rect().has_point(p):
		tip_t = 0.0
		return
	if modal == "moment":
		if moment_t > 0.4:
			_next_moment()
		return
	if modal == "quit":
		if _modal_btn(0).has_point(p):
			modal = ""
			scr = Scr.TITLE
			run = null
		elif _modal_btn(1).has_point(p) or not _modal_rect().has_point(p):
			modal = ""
		return
	if modal == "peer" or modal == "rels":
		if _modal_btn(0).has_point(p) or not _modal_rect().has_point(p):
			modal = ""
		return
	if modal == "plan":
		if _modal_btn(0).has_point(p) or not _modal_rect().has_point(p):
			modal = ""
			return
		for i in PLAN_TABS.size():
			if _plan_tab(i).has_point(p):
				plan_tab = i
				return
		var me := run.me
		var n0 := me.lines.size()
		match plan_tab:
			0:
				for i in GhD.FOCUS.size():
					if _plan_focus(i).has_point(p) and me.focus_ok(GhD.FOCUS[i].id):
						me.set_focus(GhD.FOCUS[i].id)
						GhSnd.play("pick")
				for i in GhD.HABITS.size():
					var id: String = GhD.HABITS[i].id
					if _plan_habit(i).has_point(p) and (me.habits.has(id) or me.habit_ok(id)):
						me.toggle_habit(id)
						GhSnd.play("pick", 1.15)
			1:
				for i in GhD.ACTIONS.size():
					var id: String = GhD.ACTIONS[i].id
					if _plan_act(i).has_point(p) and me.act_block(id) == "":
						me.act(id)
						GhSnd.play("pluck", 1.1)
			2:
				for i in GhD.COURSES.size():
					var id: String = GhD.COURSES[i].id
					if _plan_course(i).has_point(p) and me.course_block(id) == "":
						me.start_course(id)
						GhSnd.play("pick", 1.1)
			3:
				for i in JOB_LIST.size():
					if _plan_job(i).has_point(p) and me.job_block(JOB_LIST[i]) == "":
						me.set_job(JOB_LIST[i])
						GhSnd.play("pick", 1.1)
			4:
				for i in GhD.HOUSES.size():
					if _plan_house(i).has_point(p):
						me.house_click(GhD.HOUSES[i].id)
				for i in GhD.INVEST.size():
					var r := _plan_inv(i)
					var id: String = GhD.INVEST[i].id
					if _sub_btn(r).has_point(p):
						me.divest(id)
					elif r.has_point(p):
						me.invest(id, 100)
			5:
				for i in GhD.RIDES.size():
					var id: String = GhD.RIDES[i].id
					if _plan_ride(i).has_point(p) and (me.rides.has(id) or me.ride_block(id) == ""):
						me.ride_click(id)
						GhSnd.play("pluck", 1.1)
			6:
				for i in GhD.ITEMS.size():
					var id: String = GhD.ITEMS[i].id
					if _plan_item(i).has_point(p) and (me.items.has(id) or me.can_buy(id)):
						me.item_click(id)
						GhSnd.play("pluck", 1.2)
		_on_new_lines(n0)
		if run.done():
			modal = ""
		return
	if not review and run.me.alive:
		if _info_btn(0).has_point(p):
			modal = "plan"
			return
	if _vol_life_rect().has_point(p):
		Vol.open = true
		return
	if _exit_rect().has_point(p):
		if review:
			review = false
			scr = Scr.END
		else:
			modal = "quit"
		return
	if not review:
		for i in 8:
			if _ctrl_rect(i).has_point(p):
				_ctrl(i)
				return
		if run.waiting():
			for i in run.me.pending.opts.size():
				if _opt_rect(i).has_point(p):
					_choose(i)
					return
	for t in 2:
		if _side_tab(t).has_point(p):
			side_mode = t
			return
	if side_mode == 1:
		for i in run.peers.size():
			if _peer_card(i).has_point(p):
				peer_i = i
				modal = "peer"
				return
		return
	# 인연 — 같은 해 태어난 사람이면 그 사람의 삶을, 아니면 인연 창을 연다
	var rows := _rel_rows()
	for k in rows.size():
		if _rel_card(k).has_point(p):
			var pi := _peer_index(String(run.me.rels[rows[k]].name))
			if pi >= 0:
				peer_i = pi
				modal = "peer"
			else:
				modal = "rels"
			return
	if _rel_more().has_point(p):
		modal = "rels"


## 자동 선택 켜고 끄기 — 다음 판에도 남는다. 검사 · 캡처 실행은 저장하지 않는다(사람의 설정을 덮지 않게).
func _toggle_auto() -> void:
	auto = not auto
	choice_t = 0.0
	if not (click_test or gh_auto or tour != ""):
		GhSv.auto_pick = auto
		GhSv.save_()


func _ctrl(i: int) -> void:
	match i:
		0:
			paused = not paused
		6:
			_toggle_auto()
		7:
			_skip()
		_:
			speed_i = i - 1
			paused = false


func _key(k: Key) -> void:
	if rules.key(k):
		return
	match scr:
		Scr.TITLE:
			match k:
				KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
					_new_life()
				KEY_R:
					_book_open(-1)
				KEY_B:
					_book_open(0)
				KEY_ESCAPE:
					Hub.leave(self)
		Scr.BIRTH:
			match k:
				KEY_ESCAPE:
					scr = Scr.TITLE
				KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
					if _birth_all():
						_start_life()
					else:
						birth_t = 99.0
		Scr.LIFE:
			if modal != "":
				if modal == "moment":
					if k in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE]:
						_next_moment()
					return
				if k == KEY_ESCAPE:
					modal = ""
				elif modal == "quit" and (k == KEY_ENTER or k == KEY_KP_ENTER):
					modal = ""
					scr = Scr.TITLE
					run = null
				return
			match k:
				KEY_ESCAPE:
					if review:
						review = false
						scr = Scr.END
					else:
						modal = "quit"
				KEY_SPACE:
					paused = not paused
				KEY_LEFT:
					speed_i = maxi(0, speed_i - 1)
				KEY_RIGHT:
					speed_i = mini(SPEEDS_N - 1, speed_i + 1)
				KEY_A:
					_toggle_auto()
				KEY_N:
					_skip()
				KEY_P:
					if not review:
						modal = "plan"
				KEY_R:
					modal = "rels"
				KEY_1, KEY_2, KEY_3:
					if run.waiting() and k - KEY_1 < run.me.pending.opts.size():
						_choose(k - KEY_1)
		Scr.END:
			match k:
				KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
					_new_life()
				KEY_ESCAPE:
					scr = Scr.TITLE
		Scr.RECORDS, Scr.BOOK:
			_book_key(k)


# ==================== 그리기 ====================


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, vs), GhD.BG, true)
	match scr:
		Scr.TITLE:
			_draw_title()
		Scr.BIRTH:
			_draw_birth()
		Scr.LIFE:
			_draw_life()
		Scr.END:
			_draw_end()
		Scr.RECORDS:
			_draw_records()
		Scr.BOOK:
			_draw_book()
	Vol.draw(self, vs, t)


# ---------- 지난 인생 ----------

func _draw_records() -> void:
	var r := _book_frame("지난 인생")
	if GhSv.lives.is_empty():
		GhArt.text_mid(self, r.get_center(), "아직 살아 본 인생이 없다.", 26.0, GhD.DIM)
		return
	GhArt.text(self, r.position + Vector2(20, 4), "%d번 태어남   모은 칭호 %d종   가장 높은 경지 %s" % [GhSv.births, GhSv.titles.size(),
			GhD.REALMS[GhSv.best_realm]], 22.0, GhD.RED)
	var row := 66.0
	var first := book_page * LIVES_PER_PAGE
	for i in range(first, mini(GhSv.lives.size(), first + LIVES_PER_PAGE)):
		var l: Dictionary = GhSv.lives[i]
		var y := r.position.y + 40 + (i - first) * row
		draw_line(Vector2(r.position.x + 14, y), Vector2(r.end.x - 14, y), Color(GhD.INK, 0.12), 1.0)
		GhArt.text(self, Vector2(r.position.x + 20, y + 6), String(l.name), 24.0, GhD.INK)
		GhArt.text(self, Vector2(r.position.x + 20, y + 36), "%s %s의 %s,  향년 %d세" % [l.region, l.cls, String(l.get("label", "아들" if l.sex == "m" else "딸")), int(l.age)],
				20.0, GhD.DIM)
		var tt := String(l.title)
		GhArt.text(self, Vector2(r.position.x + r.size.x * 0.45, y + 18), tt, 22.0, GhD.RED)
		var rr := String(GhD.REALMS[int(l.realm)])
		GhArt.text(self, Vector2(r.end.x - 20 - GhArt.text_w(rr, 22.0), y + 18), rr, 22.0, GhD.INK)


# ==================== 확인용 ====================


## `--gh-click-test` — 진짜 마우스 이벤트로 처음 → 태어나기 → 삶 시작 → 배속 → 갈림길 → 나가기 → 지난 인생 → 처음.
## 화면마다 상태가 바뀌었는지 보고, 실패하면 종료 코드 1.
func _click_test_step(dt: float) -> void:
	_ct += dt
	if _ct < 0.35:
		return
	_ct = 0.0
	var steps := [
		[func(): _press(_title_btn(0).get_center()), func(): return scr == Scr.BIRTH, "태어나기"],
		[func(): _press(Vector2(vs.x * 0.5, vs.y * 0.4)), func(): return _birth_all(), "출생 한꺼번에"],
		[func(): _press(_birth_go().get_center()), func(): return scr == Scr.LIFE, "삶 시작"],
		[func(): _press(_ctrl_rect(5).get_center()), func(): return speed_i == 4, "배속 x8"],
		[func(): _press(_ctrl_rect(6).get_center()), func(): return auto, "자동 켜기"],
		[func(): _press(_ctrl_rect(6).get_center()), func(): return not auto, "자동 끄기"],
		[func(): _press(_ctrl_rect(0).get_center()), func(): return paused, "멈춤"],
		[func(): _press(_ctrl_rect(0).get_center()), func(): return not paused, "계속"],
		[func(): _force_choice(), func(): return run.waiting(), "갈림길 띄우기"],
		[func(): _press(_opt_rect(0).get_center()), func(): return not run.waiting(), "갈림길 고르기"],
		[func(): _press(_rel_more().get_center()), func(): return modal == "rels", "오른쪽 인연 전부 보기"],
		[func(): _press(_modal_btn(0).get_center()), func(): return modal == "", "인연 닫기"],
		[func(): _press(_side_tab(1).get_center()), func(): return side_mode == 1, "동년배 탭"],
		[func(): _press(_peer_card(0).get_center()), func(): return modal == "peer", "동년배 보기"],
		[func(): _press(_modal_btn(0).get_center()), func(): return modal == "", "동년배 닫기"],
		[func(): _press(_side_tab(0).get_center()), func(): return side_mode == 0, "인연 탭"],
			[func(): _press(_info_btn(0).get_center()), func(): return modal == "plan", "방침 창"],
		[func(): _press(_plan_focus(1).get_center()), func(): return run.me.focus == "rest", "방침 고르기"],
		[func(): _press(_plan_tab(1).get_center()), func(): return plan_tab == 1, "지금 하기 탭"],
		[func(): _test_gold(); _press(_plan_act(4).get_center()), func(): return run.me.acted.has("doctor"), "의원 찾아가기"],
		[func(): _press(_plan_tab(2).get_center()), func(): return plan_tab == 2, "배움 탭"],
		[func(): _press_r(_plan_course(_course_i("divine"))), func(): return run.me.course == "divine" or run.me.course_block("divine") != "", "배움 시작"],
		[func(): _press(_plan_tab(3).get_center()), func(): return plan_tab == 3, "직업 탭"],
		[func(): _press_r(_plan_job(1)), func(): return true, "직업 줄 누르기"],
		[func(): _press(_plan_tab(4).get_center()), func(): return plan_tab == 4, "재산 탭"],
		[func(): _press(_plan_tab(5).get_center()), func(): return plan_tab == 5, "탈것 탭"],
		[func(): run.me.age = maxi(run.me.age, 14); run.me.gold = maxi(run.me.gold, 200); _press_r(_plan_ride(0)),
				func(): return run.me.rides.has("donkey"), "나귀 사기"],
		[func(): _press_r(_plan_ride(0)), func(): return not run.me.rides.has("donkey"), "나귀 팔기"],
		[func(): _test_gold(); _press(_plan_tab(6).get_center()), func(): return plan_tab == 6, "물건 탭"],
		[func(): _press_r(_plan_item(0)), func(): return run.me.items.has("sword"), "목검 사기"],
		[func(): _press_r(_plan_item(0)), func(): return not run.me.items.has("sword"), "목검 버리기"],
		[func(): _press(_modal_btn(0).get_center()), func(): return modal == "", "방침 창 닫기"],
	[func(): _press(_exit_rect().get_center()), func(): return modal == "quit", "나가기 창"],
		[func(): _press(_modal_btn(0).get_center()), func(): return scr == Scr.TITLE, "나가기"],
		[func(): _press(_title_btn(1).get_center()), func(): return scr == Scr.RECORDS, "지난 인생"],
		[func(): _press(_bk.close_rect(vs).get_center()), func(): return scr == Scr.TITLE, "지난 인생 닫기"],
		[func(): _press(_title_btn(2).get_center()), func(): return scr == Scr.BOOK and book_tab == 0, "인생 도감"],
		[func(): _press(_bk.nav_rect(vs, 1).get_center()), func(): return book_page == 1, "다음 쪽(직업)"],
		[func(): _press(_bk.close_rect(vs).get_center()), func(): return scr == Scr.TITLE, "인생 도감 닫기"],
		[func(): _press(_title_btn(5).get_center()), func(): return scr == Scr.BOOK and book_tab == 1, "칭호 도감"],
		[func(): _press(_bk.close_rect(vs).get_center()), func(): return scr == Scr.TITLE, "칭호 도감 닫기"],
		[func(): _press(_title_btn(6).get_center()), func(): return scr == Scr.BOOK and book_tab == 2, "명예의 전당"],
		[func(): _press(_bk.close_rect(vs).get_center()), func(): return scr == Scr.TITLE, "명예의 전당 닫기"],
	]
	if _cs >= steps.size() * 2:
		print("GANGHO CLICK TEST OK")
		get_tree().quit(0)
		return
	var s: Array = steps[_cs / 2]
	if _cs % 2 == 0:
		(s[0] as Callable).call()
	elif not (s[1] as Callable).call():
		printerr("GANGHO CLICK TEST FAIL: " + String(s[2]))
		get_tree().quit(1)
		return
	_cs += 1


## 안 보이는 줄(빈 사각형)은 누르지 않는다 — 그 가운데 (0, 0) 을 누르면 창 밖이라 창이 닫혀 버린다
## ("직업 탭" 검사가 그렇게 실패했다: 어린 나이라 배움 줄이 숨어 있었다).
func _press_r(r: Rect2) -> void:
	if r.has_area():
		_press(r.get_center())


func _course_i(id: String) -> int:
	for i in GhD.COURSES.size():
		if GhD.COURSES[i].id == id:
			return i
	return 0


func _press(p: Vector2) -> void:
	# 캔버스 좌표 → 창 좌표(창이 캔버스와 크기가 다를 수 있다)
	var xf := get_viewport().get_final_transform()
	var wp := xf * p
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = wp
		e.global_position = wp
		Input.parse_input_event(e)


func _force_choice() -> void:
	if not run.waiting():
		run.me._offer(GhEv.EVENTS.filter(func(ev): return ev.id == "gamble")[0])
		_on_new_lines(run.me.lines.size() - 1)


## `--gh-tour=폴더` — 창 하나로 일생(34세) · 방침 탭 셋 · 인연 · 전환점 삽화 · 묘비를 차례로 찍는다.
func _tour_step(dt: float) -> void:
	_tour_t += dt
	if _tour_t < 0.6:
		return
	_tour_t = 0.0
	var shots := ["life", "plan0", "plan1", "plan2", "plan3", "plan4", "plan5", "plan6", "rels", "mate", "moment", "end", "book0", "book1", "book2", "book3"]
	if _tour_i > 0:
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [tour, shots[_tour_i - 1]])
	if _tour_i >= shots.size():
		print("GANGHO TOUR OK")
		get_tree().quit(0)
		return
	match String(shots[_tour_i]):
		"life":
			gh_seed = 21 if gh_seed < 0 else gh_seed
			_new_life()
			_start_life()
			run.me.ai_plan = true
			_fast_forward(34)
			paused = true
			run.me.gold = 3000
			run.me.house_click("tile")
			run.me.invest("caravan", 100)
			run.me.biz_click(run.me.my_biz_key())
			run.me.ride_click("cart")
			run.me.item_click("abacus")
			run.me.moments.clear()
			modal = ""
		"plan0", "plan1", "plan2", "plan3", "plan4", "plan5", "plan6":
			modal = "plan"
			plan_tab = int(String(shots[_tour_i]).substr(4))
		"rels":
			modal = "rels"
		"mate":
			# 혼처 초상 — 중매 갈림길 위에 상대 초상 액자가 뜨는지 본다
			modal = ""
			run.me._offer({id = "match_meet", por = "gh_mate_f_2", txt = "중매쟁이가 이웃 고을 규수를 소개했다. 밝은 사람이라 한다.",
					ch = [{l = "만나 본다", txt = ""}, {l = "사양한다", txt = ""}]})
		"moment":
			run.me._moment("gh_m_marry", "혼인", "같은 해 태어난 이와 혼례를 올렸다.")
			modal = "moment"
			moment_t = 1.0
		"end":
			modal = ""
			_fast_forward(200)
		"book0", "book1", "book2", "book3":
			if shots[_tour_i] == "book0":
				GhSv.add(run.me, false)   # 캡처용 — 파일에는 안 쓴다
			var bn := int(String(shots[_tour_i]).substr(4))   # book3 = 인생 도감 둘째 쪽(직업)
			_book_open(0 if bn == 3 else bn)
			book_page = 1 if bn == 3 else 0
	_tour_i += 1


## 칭호 도감에 자물쇠로 보여 줄 특별 칭호(지역 · 집안 이름이 들어가는 칭호는 셀 수 없어서 뺀다)
const SPECIAL_TITLES := ["천하제일인", "이름 없는 절대고수", "피에 물든 마두", "주화입마에 쓰러진 무인", "비무대회의 우승자",
		"조정의 대신", "고을의 목민관", "정마대전에 스러진 무인", "원수를 갚은 복수귀", "절정에 이른 고수", "칼을 내려놓은 승려",
		"이름난 협객", "강호를 떠돈 무인", "이름 없는 삼류 무사", "이름도 다 불리지 못한 아이"]


func _draw_book() -> void:
	var r := _book_frame(String(BOOK_TITLES[book_tab]))
	if book_tab == 0 and book_page > 0:
		_draw_job_book(r, book_page - 1)   # 인생 도감 둘째 쪽부터는 직업
		return
	match book_tab:
		0:
			var kinds := _book_kinds()
			var seen := kinds.filter(func(k): return GhSv.born.has(k.key)).size()
			GhArt.text(self, r.position + Vector2(20, 4), "태어나 본 집안 %d / %d   (다음 쪽: 직업)" % [seen, kinds.size()], 22.0, GhD.RED)
			var cols := 4 if wide() else 2
			var cw := (r.size.x - 40 - (cols - 1) * 12) / cols
			var rows := ceili(kinds.size() / float(cols))
			var rh := minf(62.0, (r.size.y - 40) / rows)
			for i in kinds.size():
				var k: Dictionary = kinds[i]
				var cr := Rect2(r.position.x + 20 + (i / rows) * (cw + 12), r.position.y + 40 + (i % rows) * rh, cw, rh - 6)
				var e: Dictionary = GhSv.born.get(k.key, {})
				var got := not e.is_empty()
				G2.panel(self, cr, GhD.PAPER_D if got else Color(GhD.PAPER_D, 0.35), Color(GhD.INK, 0.4), 1.0, 6)
				GhArt.text(self, cr.position + Vector2(10, 2), String(k.name) if got else "? ? ?", 22.0, Color(GhD.INK, 1.0 if got else 0.45))
				var sub := "%d번, 가장 좋은 가세 %s%s" % [int(e.n), _wealth_word(int(e.best)), ", 장자로 남" if e.get("heir", false) else ""] if got \
						else "천하 사람의 %s" % _pct(float(k.w) / 100.0)
				if rh > 46:
					GhArt.text(self, cr.position + Vector2(10, 28), sub, 20.0, Color(GhD.DIM, 1.0 if got else 0.6))
		1:
			var got_sp := SPECIAL_TITLES.filter(func(s): return GhSv.titles.has(s)).size()
			GhArt.text(self, r.position + Vector2(20, 4), "모은 칭호 %d종   특별 칭호 %d / %d" % [GhSv.titles.size(), got_sp, SPECIAL_TITLES.size()], 22.0, GhD.RED)
			var y := r.position.y + 42
			var x := r.position.x + 20
			for s in SPECIAL_TITLES:
				var has := GhSv.titles.has(s)
				var txt: String = String(s) if has else "? ? ?"
				var tw := GhArt.text_w(txt, 20.0) + 28
				if x + tw > r.end.x - 20:
					x = r.position.x + 20
					y += 42
				G2.panel(self, Rect2(x, y, tw, 36), GhD.RED if has else Color(GhD.PAPER_D, 0.5), Color(GhD.INK, 0.4), 1.0, 6)
				GhArt.text(self, Vector2(x + 14, y + 5), txt, 20.0, Color(1, 1, 1) if has else Color(GhD.INK, 0.4))
				x += tw + 8
			y += 54
			GhArt.text(self, Vector2(r.position.x + 20, y), "받은 칭호 (드문 것부터)", 20.0, GhD.DIM)
			y += 30
			var ts := GhSv.titles.keys()
			ts.sort_custom(func(a, b): return int(GhSv.titles[a]) < int(GhSv.titles[b]))
			var cols2 := 3 if wide() else 2
			var cw2 := (r.size.x - 40) / cols2
			var per := int((r.end.y - y - 6) / 28.0)
			for i in ts.size():
				var col := i / maxi(1, per)
				if col >= cols2:
					break
				GhArt.text(self, Vector2(r.position.x + 20 + col * cw2, y + (i % maxi(1, per)) * 28), "%s  x%d" % [ts[i], int(GhSv.titles[ts[i]])], 20.0, GhD.INK)
		2:
			var cats := [["realm", "가장 높은 경지"], ["wealth", "가장 큰 재산"], ["age", "가장 오래 산 이"], ["fame", "가장 이름난 이"]]
			var cols3 := 4 if wide() else 2
			var cw3 := (r.size.x - 40 - (cols3 - 1) * 12) / cols3
			for ci in cats.size():
				var cx := r.position.x + 20 + (ci % cols3) * (cw3 + 12)
				var cy := r.position.y + 4 + (ci / cols3) * ((r.size.y - 8) / (4 / cols3))
				GhArt.text(self, Vector2(cx, cy), String(cats[ci][1]), 22.0, GhD.RED)
				var arr: Array = GhSv.hall.get(cats[ci][0], [])
				if arr.is_empty():
					GhArt.text(self, Vector2(cx, cy + 36), "아직 없다", 20.0, GhD.DIM)
				for j in arr.size():
					var e: Dictionary = arr[j]
					var ey := cy + 36 + j * 84
					GhArt.text(self, Vector2(cx, ey), "%d. %s  %s" % [j + 1, e.name, e.label], 21.0, GhD.INK)
					GhArt.text(self, Vector2(cx + 18, ey + 27), String(e.house), 20.0, GhD.DIM)
					GhArt.text(self, Vector2(cx + 18, ey + 51), String(e.title), 20.0, Color8(150, 90, 20))
