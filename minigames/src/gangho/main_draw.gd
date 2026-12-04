extends "res://src/gangho/main_layout.gd"
## 강호일생 그리기 층: 처음 · 태어나기 · 일생 · 묘비 · 지난 인생 · 삽화 · 도감.

var paused := false
var choice_t := 0.0            ## 갈림길이 뜬 뒤 흐른 시간(자동 선택)
var scroll := 0.0              ## 연대기 — 맨 아래에서 위로 올린 양(0 이면 따라간다)
var seen_at := {}              ## 연대기 줄 번호 → 처음 보인 시각(나타나는 효과)
var review := false            ## 묘비에서 "연대기 보기" — 시간을 안 흘린다
var peer_i := -1
var birth_t := 0.0
var end_fresh := false
var mouse := Vector2(-999, -999)
var moment_t := 0.0
var rules := UiRules.new()   ## 규칙서 — 처음 화면의 [규칙] 단추
const BIRTH_STEP := 0.75       ## 출생 항목 하나가 드러나는 간격


const SPEEDS_N := 5


## 방침 창 — 탭 일곱(아래 PLAN_TABS). 자리 함수를 그리기와 클릭이 같이 본다.
var plan_tab := 0
const JOBS_PER_PAGE := 10
## 단추 — 다섯 게임 같은 입체 단추(UiKit, 강호일생 한지 · 붉은 낙관 색). 켜진 것(on)은 붉은 낙관.
func _btn(r: Rect2, label: String, on: bool = false, size: float = 24.0, enabled: bool = true) -> void:
	UiKit.plain(self, r, label, GhD.RED if on else GhD.PAPER_D, "gangho", t, enabled, size)


func _bg_art(key: String, dim: float) -> void:
	var r := Rect2(Vector2.ZERO, vs)
	GhArt.picture(self, r, key, t, 7)
	draw_rect(r, Color(0, 0, 0, dim), true)


# ---------- 처음 ----------

func _draw_title() -> void:
	_bg_art("gh_title", 0.35)
	# 왼쪽 제목(다섯 게임 같은 틀)
	# 게임 이름 — 다섯 게임 같은 방식(UiKit.title). 소개 둘째 줄만 이 게임 것
	var cx := vs.x * (0.3 if wide() else 0.5)
	var below := UiKit.title(self, vs, "gangho", "강호일생", "누구로 태어날지는 고를 수 없다", t)
	GhArt.text_mid(self, Vector2(cx, below + 22), "천하 1억 2천만 명 가운데, 한 번뿐인 일생", 20.0, Color(0.13, 0.1, 0.08, 0.8), 0.0)   # 종이 위의 먹색(예전엔 흰 글자 + 테두리)
	UiKit.button(self, vs, "start", "gangho", t, "태어나기")
	# 오른쪽 메뉴 — 다섯 게임 같은 구조(모드 · 도감 · 도감 · 순위)
	var menus := [[1, "지난 인생 %d" % GhSv.lives.size(), Color8(120, 96, 70)], [2, "인생 도감", Color8(70, 110, 100)],
			[5, "칭호 도감", Color8(150, 110, 50)], [6, "순위", Color8(150, 50, 46)]]
	for m in menus:
		UiKit.menu(self, _title_btn(int(m[0])), String(m[1]), m[2], "gangho", t)
	UiKit.button(self, vs, "hub", "gangho", t)
	UiKit.button(self, vs, "vol", "gangho", t)
	UiKit.plain(self, _rules_rect(), "규칙", UiKit.theme("gangho").hub, "gangho", t, true, 24)
	if GhSv.births > 0:
		UiKit.record_line(self, vs, "%d번 태어남   모은 칭호 %d종" % [GhSv.births, GhSv.titles.size()])
	rules.draw(self, vs, t)


# ---------- 태어나기 ----------

func _birth_items() -> Array:
	var me := run.me
	var out := [
		["시대", "천하력 %d년" % me.birth_year, _era_note(me)],
		["땅", me.region_name(), "천하 사람의 %s" % _pct(me.p_reg)],
		["집안", me.house_name() if me.cls == "clan" else me.cls_name(), "이 땅 사람의 %s" % _pct(me.p_cls)],
		["가세", String(GhD.WEALTH[me.wealth].name).trim_suffix("의").trim_suffix("한") + ("" if me.wealth != 1 else "보통"), _wealth_note(me)],
		["차례", me.child_label(), _order_note(me)],
		["이름", me.name, ""],
		["타고난 것", "근골 %d  오성 %d  매력 %d  손재주 %d  수완 %d" % [me.gol, me.wis, me.cha, me.dex, me.wit], "small:"],
	]
	if me.cons != "":
		out.append(["체질", me.cons, "백 명 중 한 명도 안 되는 타고남"])
	out.append(["어울리는 길", ", ".join(me.suited_jobs(3).map(func(j): return String(GhD.JOBS[j].name))), "small:"])
	return out


func _pct(v: float) -> String:
	if v >= 0.1:
		return "%d%%" % roundi(v * 100.0)
	if v >= 0.01:
		return "%.1f%%" % (v * 100.0)
	if v > 0.0 and v < 0.0001:
		return "0.01% 미만"   # 반올림하면 0.00% 로 나와 없는 집안처럼 보였다
	return "%.2f%%" % (v * 100.0)


func _birth_all() -> bool:
	return birth_t >= BIRTH_STEP * (_birth_items().size() + 1)


func _draw_birth() -> void:
	_bg_art(GhArt.birth_scene(run.me.cls), 0.55)
	_btn(_exit_rect(), "뒤로", false, 22.0)
	var items := _birth_items()
	var w := minf(620.0, vs.x - 40)
	var row := 46.0 if wide() else 62.0
	var top := 70.0 if wide() else 150.0
	var box := Rect2(vs.x * 0.5 - w * 0.5, top, w, row * items.size() + 40)
	GhArt.paper(self, box, Color(GhD.PAPER, 0.94))
	for i in items.size():
		var it: Array = items[i]
		var y := box.position.y + 20 + i * row
		var k := clampf((birth_t - BIRTH_STEP * (i + 0.4)) / 0.35, 0.0, 1.0)
		GhArt.text(self, Vector2(box.position.x + 28, y + 8), String(it[0]), 22.0, GhD.DIM)
		if birth_t < BIRTH_STEP * (i + 0.4) and birth_t > BIRTH_STEP * i:
			# 굴러가는 중 — 아무 값이나 빠르게 바뀐다
			var fake := _fake_value(i)
			GhArt.text(self, Vector2(box.position.x + 120, y + 4), fake, 28.0, Color(GhD.INK, 0.35))
			continue
		if k <= 0.0:
			continue
		var col := Color(GhD.INK, k)
		if String(it[2]).begins_with("small"):
			GhArt.text(self, Vector2(box.position.x + 150, y + 8), String(it[1]), 21.0, col)
			var sn := String(it[2]).substr(6)
			if sn != "" and 150 + GhArt.text_w(String(it[1]), 21.0) + GhArt.text_w(sn, 18.0) + 40 < box.size.x:
				GhArt.text(self, Vector2(box.end.x - 28 - GhArt.text_w(sn, 18.0), y + 10), sn, 18.0, Color(GhD.RED, k))
			continue
		if String(it[2]) == "bar":
			var v := int(it[1])
			GhArt.bar(self, Rect2(box.position.x + 120, y + 14, w - 270, 18), v / 100.0, Color(GhD.RED, k))
			var vt := "%d / 100" % v
			GhArt.text(self, Vector2(box.end.x - 28 - GhArt.text_w(vt, 24.0), y + 4), vt, 24.0, col)
		else:
			GhArt.text(self, Vector2(box.position.x + 120, y + 2), String(it[1]), 30.0, col)
			if String(it[2]) != "":
				var nw := GhArt.text_w(String(it[2]), 20.0)
				GhArt.text(self, Vector2(box.end.x - 28 - nw, y + 10), String(it[2]), 20.0, Color(GhD.DIM, k))
	if _birth_all():
		var y2 := box.end.y + 18
		var many := roundi(GhD.POPULATION * run.me.birth_p)
		var line := "이렇게 태어나는 사람은 %s명 중 한 명꼴, 천하에 약 %s명이다." % [_num(run.me.one_in()), _man(many)]
		GhArt.text_mid(self, Vector2(vs.x * 0.5, y2 + 14), line, 24.0, GhD.PAPER, 5.0)
		var peers := "같은 해 태어난 이들:  "
		var names: Array = []
		for p: GhLife in run.peers:
			names.append("%s(%s %s)" % [p.name, p.region_name(), p.cls_name()])
		var pl := GhArt.wrap(peers + ", ".join(names), vs.x - 80, 20.0)
		for i in pl.size():
			GhArt.text_mid(self, Vector2(vs.x * 0.5, y2 + 54 + i * 28), pl[i], 20.0, Color(1, 1, 1, 0.85), 4.0)
		_btn(_birth_go(), "삶을 시작한다", false, 28.0)
	else:
		GhArt.text_mid(self, Vector2(vs.x * 0.5, vs.y - 50), "누르면 한꺼번에 드러난다", 20.0, Color(1, 1, 1, 0.6), 4.0)


func _fake_value(i: int) -> String:
	var k := int(t * 18.0)
	match i:
		0:
			return "천하력 %d년" % (GhD.YEAR_MIN + (k * 37) % (GhD.YEAR_MAX - GhD.YEAR_MIN))
		1:
			return String(GhD.REGIONS[k % GhD.REGIONS.size()].name)
		2:
			return String(GhD.CLASSES[k % GhD.CLASSES.size()].name)
		3:
			return "아들" if k % 2 == 0 else "딸"
		4:
			return String(GhD.SURNAMES[k % GhD.SURNAMES.size()]) + String(GhD.NAME_M[(k * 7) % GhD.NAME_M.size()])
	return "%d" % (k % 10 + 1)


## 큰 수를 "만" 단위로 — 2600000 → "260만"
func _man(v: int) -> String:
	if v >= 100000000:
		return "%.1f억" % (v / 100000000.0)
	if v >= 10000:
		return "%s만" % _num(roundi(v / 10000.0))
	return _num(v)


func _num(v: int) -> String:
	var s := str(v)
	var out := ""
	var c := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		c += 1
		if c % 3 == 0 and i > 0:
			out = "," + out
	return out


# ---------- 일생 ----------

func _draw_life() -> void:
	if run == null:
		return
	if GhArt.img("gh_board") != null:
		_bg_art("gh_board", 0.62)
	var me := run.me
	# 위 막대
	draw_rect(Rect2(0, 0, vs.x, _top_h()), Color(0, 0, 0, 0.35), true)
	_btn(_exit_rect(), "묘비로" if review else "나가기", false, 22.0)
	var vr := _vol_life_rect()   # 설정 — 다른 게임과 같은 톱니 아이콘
	UiKit.draw(self, vr, "vol", "", GhD.PAPER_D, Color8(40, 30, 24), UiKit.theme("gangho"), vr.has_point(get_local_mouse_position()), t)
	var ytxt := "천하력 %d년   %d세" % [run.year(), me.age]
	if wide():
		GhArt.text_mid(self, Vector2((_exit_rect().end.x + _ctrl_rect(0).position.x) * 0.5, 30), ytxt, 28.0, GhD.PAPER, 5.0)
	else:
		GhArt.text_mid(self, Vector2(vs.x * 0.5, 82), ytxt, 28.0, GhD.PAPER, 5.0)
	if not review:
		_btn(_ctrl_rect(0), "계속" if paused else "멈춤", paused, 20.0)
		for i in SPEEDS_N:
			var sp: float = GhD.SPEEDS[i]
			_btn(_ctrl_rect(i + 1), ("x%.1f" % sp) if sp < 1.0 else ("x%d" % int(sp)), i == speed_i and not paused, 19.0)
		_btn(_ctrl_rect(6), "자동 선택", auto, 20.0)
		_btn(_ctrl_rect(7), "건너뛰기", false, 20.0)
	_draw_info()
	_draw_log()
	_draw_side()
	if run.waiting() and not review:
		_draw_choice()
	if tip_t > 0.0 and modal == "":
		_draw_tip()
	if modal == "quit":
		_draw_quit()
	elif modal == "peer":
		_draw_peer_modal()
	elif modal == "moment":
		_draw_moment()
	elif modal == "plan":
		_draw_plan()
	elif modal == "rels":
		_draw_rels()


func _draw_info() -> void:
	var me := run.me
	var r := _info_rect()
	GhArt.paper(self, r)
	var war := run.world.has(run.year(), "war") or run.world.has(run.year(), "war_start")
	GhArt.picture(self, _pic_rect(), GhArt.scene_of(me, war), t, me.rng.seed % 1000)
	var x := r.position.x + 16
	var y := _pic_rect().end.y + 10
	var w := r.size.x - 32
	if not wide():
		x = _pic_rect().end.x + 16
		y = r.position.y + 10
		w = r.end.x - x - 14
	if me.alias != "":
		GhArt.text(self, Vector2(x, y - 4), me.alias, 17.0, GhD.RED)
		y += 14
	GhArt.text(self, Vector2(x, y), me.name, 32.0, GhD.INK)
	var sub := "%s %s의 %s" % [me.region_name(), me.house_name(), me.child_label()]
	if me.work_key() != "" and (not me.martial or me.job != "" or me.flags.has("quit")):
		sub = "%s %s, %s" % [me.region_name(), me.cls_name(), me.work_title()]
	elif me.job_name() != "":
		sub += ", " + me.job_name()
	if me.course != "":
		sub += ", " + String(GhD.course(me.course).name) + " 중"
	GhArt.text(self, Vector2(x, y + 40), sub, 18.0, GhD.DIM)
	y += 68
	var realm := me.realm_name() if me.martial else "무공 없음"
	if me.martial and me.sect_name() != "" and not me.flags.has("quit"):
		realm += "   " + me.sect_name()
	elif me.martial and me.side == "독학":
		realm += "   홀로 익힘"
	GhArt.text(self, Vector2(x, y), realm, 22.0, GhD.RED if me.realm >= 3 else GhD.INK)
	y += 30
	if not me.arts_known.is_empty():
		var al := GhArt.wrap("무공  " + ", ".join(me.arts_known), w, 16.0)
		for i in mini(al.size(), 2):
			GhArt.text(self, Vector2(x, y), al[i], 16.0, Color8(130, 60, 40))
			y += 21
	y += 4
	# 타고난 것 다섯 + 운 · 건강 — 두 줄 격자(칸 하나에 이름 · 막대 · 숫자)
	var cells := [["근골", me.gol / 100.0, me.gol], ["오성", me.wis / 100.0, me.wis], ["매력", me.cha / 100.0, me.cha],
			["손재주", me.dex / 100.0, me.dex], ["수완", me.wit / 100.0, me.wit], ["운", me.luck / 10.0, me.luck * 10],
			["건강", me.hp / 100.0, int(me.hp)]]
	var cw := (w - 12) * 0.5
	for i in cells.size():
		var c: Array = cells[i]
		var cx := x + (i % 2) * (cw + 12)
		var cy := y + (i / 2) * 24
		GhArt.text(self, Vector2(cx, cy), String(c[0]), 15.0, GhD.DIM)
		GhArt.bar(self, Rect2(cx + 46, cy + 6, cw - 80, 11), float(c[1]), GhD.JADE if c[0] == "건강" else GhD.GOLD)
		GhArt.text(self, Vector2(cx + cw - 28, cy), "%d" % int(c[2]), 15.0, GhD.INK)
	# 심성 — 가운데가 0 인 막대(격자 마지막 칸)
	var sx := x + cw + 12
	var sy := y + 3 * 24
	GhArt.text(self, Vector2(sx, sy), "심성", 15.0, GhD.DIM)
	var br := Rect2(sx + 46, sy + 6, cw - 80, 11)
	draw_rect(br, Color(0, 0, 0, 0.12), true)
	var mid := br.position.x + br.size.x * 0.5
	var gv := me.good / 100.0 * br.size.x * 0.5
	draw_rect(Rect2(minf(mid, mid + gv), br.position.y, absf(gv), br.size.y), GhD.SIDE_COL["정"] if gv >= 0 else GhD.RED, true)
	draw_line(Vector2(mid, br.position.y - 2), Vector2(mid, br.end.y + 2), GhD.INK, 1.5)
	GhArt.text(self, Vector2(sx + cw - 28, sy), "정" if me.good > 20 else ("사" if me.good < -20 else "중"), 15.0, GhD.INK)
	y += 4 * 24 + 6
	if me.cons != "":
		GhArt.text(self, Vector2(x, y), "체질  " + me.cons, 16.0, Color8(130, 60, 40))
		y += 22
	var facts: Array = []
	if me.martial:
		facts.append("내공 %d년" % int(me.neigong))
	facts.append("명성 %d" % me.fame)
	if me.infamy > 0:
		facts.append("악명 %d" % me.infamy)
	if me.gov > 0:
		facts.append("관부 신망 %d" % me.gov)
	facts.append("재물 %s냥" % _num(me.gold))
	if me.debt > 0:
		facts.append("빚 %s냥" % _num(me.debt))
	var fl0 := GhArt.wrap("   ".join(facts), w, 17.0)
	for line in fl0:
		GhArt.text(self, Vector2(x, y), line, 17.0, GhD.INK)
		y += 22
	y -= 22
	y += 28
	var fam: Array = []
	if me.flags.has("married"):
		fam.append("배우자 " + me.spouse)
	elif me.flags.has("widowed"):
		fam.append("사별")
	if me.kids > 0:
		fam.append("자식 %d" % me.kids)
	if me.martial and me.master != "" and not me.flags.has("quit"):
		fam.append("사부 " + me.master)
	if me.flags.has("enemy"):
		fam.append("원수 " + me.foe)
	if me.office > 0:
		fam.append(GhLife.OFFICE[me.office])
	var fl := GhArt.wrap("   ".join(fam), w, 18.0)
	for i in mini(fl.size(), 3):
		if y + 24 > _info_btn(0).position.y - 4:
			break
		GhArt.text(self, Vector2(x, y), fl[i], 18.0, GhD.INK)
		y += 24
	if not review and me.alive:
		_btn(_info_btn(0), "방침: " + String(GhD.focus(me.focus).name), false, 17.0)
	else:
		_btn(_info_btn(0), "방침", false, 17.0, false)


## 지금 진로가 어느 쪽으로 기울어 있나 — 꼬리표별 배수. 1 이 보통.
func _lean_lines(width: float, size: float) -> PackedStringArray:
	var parts: Array = []
	for k in ["entry", "civil", "trade", "luck", "meet", "danger", "vice"]:
		var m := run.me.mul(k)
		parts.append("%s x%.1f" % [GhD.TAGS[k], m])
	return GhArt.wrap("   ".join(parts), width, size)


func _draw_lean(m: Rect2, y: float) -> float:
	GhArt.text(self, Vector2(m.position.x + 24, y), "지금 진로의 기운 (보통이 x1.0)", 19.0, GhD.RED)
	var ll := _lean_lines(m.size.x - 48, 18.0)
	for i in ll.size():
		GhArt.text(self, Vector2(m.position.x + 24, y + 28 + i * 24), ll[i], 18.0, GhD.INK)
	return y + 28 + ll.size() * 24


## 창 안의 한 줄 — state: 0 보통 · 1 켜짐(붉음) · 2 못 함(흐림) · 3 가졌음(초록)
var _row_max := 0.0             ## 그린 줄 중 가장 아래(기운 글이 그 밑에 온다)


func _row(r: Rect2, title: String, desc: String, right: String, state: int) -> void:
	if r.size.x <= 0.0:
		return
	_row_max = maxf(_row_max, r.end.y)
	var fill := GhD.PAPER_D
	match state:
		1:
			fill = GhD.RED
		2:
			fill = Color(GhD.PAPER_D, 0.4)
		3:
			fill = Color8(200, 220, 190)
		_:
			if r.has_point(mouse):
				fill = GhD.PAPER
	G2.panel(self, r, fill, GhD.INK, 1.5, 8)
	var tc := Color(1, 1, 1) if state == 1 else Color(GhD.INK, 0.42 if state == 2 else 1.0)
	# 줄이 낮으면(_fit_step) 글자도 같이 줄인다
	var small := r.size.y < 44.0
	var ts := 18.0 if small else 20.0
	var ds := 13.0 if small else 14.0
	var rs := 16.0 if small else 17.0
	GhArt.text(self, r.position + Vector2(12, 2 if small else 3), title, ts, tc)
	# 오른쪽 글(값 · 못 하는 이유)은 **제목 줄**에 둔다 — 설명 줄 가운데에 두면 설명을 덮거나 설명 폭을 깎아
	# 문장이 중간에서 잘렸다(사용자 지적 11-07). 설명은 줄 폭을 다 쓰고, 그래도 넘치면 ".." 로 끝낸다.
	if right != "":
		var rw := GhArt.text_w(right, rs)
		var room := r.size.x - 24 - GhArt.text_w(title, ts) - 16
		if rw > room:
			right = _clip(right, room, rs)
			rw = GhArt.text_w(right, rs)
		GhArt.text(self, Vector2(r.end.x - 12 - rw, r.position.y + (3 if small else 5)), right, rs, tc)
	if desc != "":
		GhArt.text(self, r.position + Vector2(12, 22 if small else 26), _clip(desc, r.size.x - 24, ds), ds, Color(tc, 0.85))


## 폭에 안 들어가는 글은 뒤를 잘라 ".." 로 끝낸다(Jua 에 "…" 가 없다)
func _clip(s: String, w: float, size: float) -> String:
	if GhArt.text_w(s, size) <= w:
		return s
	var t := s
	while t.length() > 1 and GhArt.text_w(t + "..", size) > w:
		t = t.substr(0, t.length() - 1)
	return t.strip_edges().trim_suffix(",").trim_suffix(".") + ".."


func _draw_plan() -> void:
	var me := run.me
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.5), true)
	var m := _modal_rect()
	GhArt.paper(self, m)
	for i in PLAN_TABS.size():
		_btn(_plan_tab(i), String(PLAN_TABS[i]), plan_tab == i, 19.0)
	var money := "재물 %s냥" % _num(me.gold) + ("   빚 %s냥" % _num(me.debt) if me.debt > 0 else "") + "   신용 %s" % _num(me.credit())
	GhArt.text(self, Vector2(m.end.x - 24 - GhArt.text_w(money, 20.0), m.position.y + 24), money, 20.0,
			GhD.RED if me.debt > 0 else GhD.INK)
	var hy := m.position.y + PLAN_Y - 32
	_row_max = 0.0
	var lean_y := 0.0
	match plan_tab:
		0:
			GhArt.text(self, Vector2(_plan_focus(0).position.x, hy), "방침 (하나)", 20.0, GhD.RED)
			GhArt.text(self, _habit_head(), "매년 하는 일 (여럿, 해마다 돈이 든다)", 20.0, GhD.RED)
			for i in GhD.FOCUS.size():
				var f: Dictionary = GhD.FOCUS[i]
				var ok := me.focus_ok(f.id)
				_row(_plan_focus(i), String(f.name), String(f.desc), "", 1 if me.focus == f.id else (0 if ok else 2))
			var focus_end := _row_max
			for i in GhD.HABITS.size():
				var h: Dictionary = GhD.HABITS[i]
				var on: bool = me.habits.has(h.id)
				var ok := me.habit_ok(h.id)
				var cost := "해마다 %d냥" % me.habit_cost(h.id)
				_row(_plan_habit(i), String(h.name), String(h.desc), ("켬  " if on else "") + cost, 1 if on else (0 if ok else 2))
			if wide():
				# 가로 — 매년 하는 일이 길어 오른쪽 아래가 닫기 단추와 닿는다. 기운 글은 왼쪽 방침 밑에
				_draw_lean(Rect2(m.position, Vector2(m.size.x * 0.5, m.size.y)), maxf(focus_end, m.position.y + PLAN_Y) + 12)
				lean_y = -1.0
			else:
				lean_y = _row_max + 12
		1:
			GhArt.text(self, Vector2(m.position.x + 20, hy), "지금 하기 (각각 한 해에 한 번)", 20.0, GhD.RED)
			for i in GhD.ACTIONS.size():
				var a: Dictionary = GhD.ACTIONS[i]
				var why := me.act_block(a.id)
				var right := why if why != "" else ("%d냥" % int(a.cost) if int(a.cost) > 0 else "")
				if why == "재물 부족":
					right = "재물 부족, 빌릴 수 있다"
				var bk := me.my_biz_key()
				if a.id in ["ownbiz", "growbiz"] and why == "":
					right = "%s  %d냥" % [GhD.biz(bk).name, me.biz_cost(bk)]
				if a.id == "closebiz" and why == "":
					right = "%s %d단" % [GhD.biz(me._biggest_biz()).name, int(me.biz[me._biggest_biz()])]
				if a.id == "exam" and why == "":
					right = "%s  붙을 확률 %d%%  %d냥" % [GhD.EXAMS[me.degree].name, roundi(me.exam_chance(me.degree) * 100), int(a.cost)]
				if a.id == "loan" and why == "":
					right = "%d냥 빌릴 수 있다" % me.loan_size()
				if a.id == "repay" and why == "":
					right = "빚 %d냥" % me.debt
				_row(_plan_act(i), String(a.name), String(a.desc), right, 0 if why == "" else 2)
			lean_y = _row_max + 12
		2:
			var head := "배움 (갈래마다 한 단계씩, 마치면 다음 단계가 열린다, 한 번에 하나)"
			if me.degree > 0:
				head += "   " + String(GhD.DEGREES[me.degree])
			GhArt.text(self, Vector2(m.position.x + 20, hy), _clip(head, m.size.x - 40, 20.0), 20.0, GhD.RED)
			for t in GhD.TRACKS.size():
				var tr: Dictionary = GhD.TRACKS[t]
				var ids: Array = tr.ids
				var s := _track_stage(t)
				var rr := _track_rect(t)
				if s < 0:
					_row(rr, "%s  다 배웠다" % String(tr.name), "%d단계를 모두 마쳤다" % ids.size(), "", 3)
					continue
				var c: Dictionary = GhD.course(String(ids[s]))
				var why := me.course_block(c.id)
				var on: bool = me.course == c.id
				var right := "%d해, 해마다 %d냥" % [int(c.years), int(c.cost)]
				var st := 0
				if on:
					right = "배우는 중 %.1f / %d" % [me.course_prog, int(c.years)]
					st = 1
				elif why != "":
					right = why
					st = 2
				var nm := String(c.name).trim_suffix(" 진학").trim_suffix(" 유학")
				if tr.has("tags"):
					nm += " (%s)" % String(tr.tags[s])
				var title := "%s  %s" % [String(tr.name), nm] if ids.size() == 1 else "%s  %d/%d단계  %s" % [String(tr.name), s + 1, ids.size(), nm]
				_row(rr, title, String(c.desc), right, st)
			lean_y = _row_max + 12
		3:
			GhArt.text(self, Vector2(m.position.x + 20, hy), "직업 (조건이 맞으면 바로 바꾼다, 한 해에 한 번)", 20.0, GhD.RED)
			for i in JOB_LIST.size():
				var j: String = JOB_LIST[i]
				var why := me.job_block(j)
				var nm := (("문파의 일 (%s)" % me.sect_name()) if me.work_key().begins_with("sect:") else ("집안의 일 (%s)" % me.cls_name())) if j == "" else String(GhD.JOBS[j].name)
				var apt := me.aptitude(j)
				var inc := ("" if j == "" else "해마다 %d냥   " % int(GhD.JOBS[j].inc)) + "적성 " + ("높음" if apt >= 0.62 else ("보통" if apt >= 0.42 else "낮음"))
				var on := me.job == j
				_row(_plan_job(i), nm, inc, ("%s %d/%d단" % [me.work_title(), me.work_rank_now() + 1, me.work_max() + 1]) if on and me.work_key() != "" else ("지금 하는 일" if on else why), 1 if on else (0 if why == "" else 2))
			lean_y = -1.0
		4:
			GhArt.text(self, Vector2(m.position.x + 20, hy), "집 (땅값 x%.2f, 누르면 사고 다시 누르면 판다)" % me.land, 20.0, GhD.RED)
			for i in GhD.HOUSES.size():
				var h: Dictionary = GhD.HOUSES[i]
				var own: bool = me.houses.has(h.id)
				var why := me.house_block(h.id)
				var right := ("가졌다, 팔면 %d냥" % int(me.house_cost(h.id) * 0.8)) if own else (why if why != "" else "%d냥" % me.house_cost(h.id))
				_row(_plan_house(i), String(h.name), String(h.desc), right, 3 if own else (0 if why == "" else 2))
			GhArt.text(self, _inv_head(), "투자 (누르면 100냥 넣기)", 20.0, GhD.RED)
			for i in GhD.INVEST.size():
				var v: Dictionary = GhD.INVEST[i]
				var r := _plan_inv(i)
				var have := int(me.holdings.get(v.id, 0.0))
				_row(r, String(v.name), String(v.desc), ("%d냥   " % have) if have > 0 else "", 0 if me.gold >= 100 and me.age >= 16 else 2)
				if have > 0:
					_btn(_sub_btn(r), "팔기", false, 17.0)
			# 사업은 여기서 안 차린다 — 지금 하는 일에서 자라나므로 "지금 하기" 에 있다(사용자 요청 11-07)
			lean_y = -1.0
			var tot := "재산 %s냥  (집 · 투자 · 사업을 판 값)" % _num(me.assets_value())
			var bk := me._biggest_biz()
			if bk != "":
				tot += "   내 사업 %s %d단" % [GhD.biz(bk).name, int(me.biz[bk])]
			if me.biz_profit != 0:
				tot += "   지난해 사업 벌이 %s냥" % _num(me.biz_profit)
			GhArt.text(self, Vector2(m.position.x + 24, _modal_btn(0).position.y - 34), tot, 19.0, GhD.INK)
		5:
			GhArt.text(self, Vector2(m.position.x + 20, hy), "탈것 (누르면 사고 다시 누르면 판다, 해마다 값이 깎이고 유지비가 든다)", 20.0, GhD.RED)
			for i in GhD.RIDES.size():
				var rd: Dictionary = GhD.RIDES[i]
				var own: bool = me.rides.has(rd.id)
				var why := me.ride_block(rd.id)
				var right := ("팔면 %d냥" % me.ride_value(rd.id)) if own else (why if why != "" else "%d냥" % int(rd.cost))
				right += "  해마다 %d냥" % int(rd.keep) if why == "" or own else ""
				_row(_plan_ride(i), String(rd.name), _ride_desc(rd), right, 3 if own else (0 if why == "" else 2))
			lean_y = _row_max + 12
		6:
			GhArt.text(self, Vector2(m.position.x + 20, hy), "물건 (한쪽 길에 가까워지면 다른 길과 멀어진다, 가진 것을 누르면 버린다)", 20.0, GhD.RED)
			for i in GhD.ITEMS.size():
				var it: Dictionary = GhD.ITEMS[i]
				var own: bool = me.items.has(it.id)
				var ok := me.can_buy(it.id)
				_row(_plan_item(i), String(it.name), GhD.effect_text(it.mul) + ". " + String(it.desc),
						"가졌다" if own else "%d냥" % int(it.cost), 3 if own else (0 if ok else 2))
			lean_y = _row_max + 12
	if _row_max <= 0.0 and plan_tab != 4:
		GhArt.text_mid(self, m.get_center(), "지금 할 수 있는 것이 없다", 24.0, GhD.DIM)
		lean_y = -1.0
	# 기운 글은 닫기 단추 위에 들어갈 때만 — 줄이 많은 탭에서 창 밖으로 나갔다. 방침 탭에는 늘 있다
	if lean_y > 0.0 and lean_y + 28 + _lean_lines(m.size.x - 48, 18.0).size() * 24 <= _modal_btn(0).position.y - 4:
		_draw_lean(m, lean_y)
	_btn(_modal_btn(0), "닫기", false, 22.0)


func _draw_rels() -> void:
	var me := run.me
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.5), true)
	var m := _modal_rect()
	GhArt.paper(self, m)
	GhArt.text(self, m.position + Vector2(24, 16), "인연", 26.0, GhD.INK)
	GhArt.text(self, m.position + Vector2(100, 24), "정이 깊을수록 그 사람의 성향 쪽으로 삶이 기운다", 17.0, GhD.DIM)
	var cols := 2 if wide() else 1
	var cw := (m.size.x - 48 - (cols - 1) * 16) / cols
	var rh := 50.0
	var per := int((m.size.y - 300) / rh) if wide() else int((m.size.y - 320) / rh)
	var shown := 0
	for i in me.rels.size():
		var r: Dictionary = me.rels[i]
		var col := shown / per
		var row := shown % per
		if col >= cols:
			break
		shown += 1
		var rr := Rect2(m.position.x + 24 + col * (cw + 16), m.position.y + 62 + row * rh, cw, rh - 6)
		var dead: bool = not r.alive
		draw_line(Vector2(rr.position.x, rr.end.y), Vector2(rr.end.x, rr.end.y), Color(GhD.INK, 0.22), 1.0)   # 칸 대신 밑줄
		var tc := Color(GhD.INK, 0.45 if dead else 1.0)
		GhArt.text(self, rr.position + Vector2(10, 2), "%s  %s" % [r.kind, r.name], 19.0, tc)
		var tr := String(GhD.trait_of(r.tt).name) + ("   (세상을 떠남)" if dead and r.kind != "헤어진 배우자" else "")
		GhArt.text(self, rr.position + Vector2(10, 24), tr, 14.0, Color(tc, 0.8))
		GhArt.text(self, Vector2(rr.end.x - 150, rr.position.y + 4), "정", 15.0, GhD.DIM)
		GhArt.bar(self, Rect2(rr.end.x - 128, rr.position.y + 9, 110, 10), float(r.bond) / 100.0, GhD.RED if not dead else GhD.DIM)
	if me.rels.is_empty():
		GhArt.text(self, m.position + Vector2(24, 70), "아직 아무도 없다.", 20.0, GhD.DIM)
	_draw_lean(m, m.position.y + 62 + per * rh + 10)
	_btn(_modal_btn(0), "닫기", false, 22.0)


## 연대기 — 아래에서 위로 쌓는다(맨 아래가 올해). 위로 올려 지난 일을 읽을 수 있다.
func _draw_log() -> void:
	var r := _log_rect()
	GhArt.paper(self, r)
	var size := 21.0 if wide() else 24.0
	var lh := size * 1.42
	var gutter := 62.0
	var tw := r.size.x - gutter - 28
	var lines: Array = run.me.lines
	# 아래에서부터 높이를 쌓으며 그린다
	var y := r.end.y - 14 + scroll
	var top := r.position.y + 10
	var i := lines.size() - 1
	while i >= 0:
		var e: Dictionary = lines[i]
		var kind := String(e.kind)
		var s := String(e.txt)
		var sz := size + (2.0 if kind in ["death", "realm"] else 0.0)
		var prefix := "천하  " if kind == "world" else ""
		var wl := GhArt.wrap(prefix + s, tw, sz)
		var h := wl.size() * lh + 6
		y -= h
		if y + h < top:
			break
		var a := clampf((t - float(seen_at.get(i, -9.0))) / 0.4, 0.0, 1.0)
		var col := _kind_col(kind)
		col.a *= a
		for j in wl.size():
			var ly := y + j * lh
			if ly >= top and ly + lh <= r.end.y - 4:
				GhArt.text(self, Vector2(r.position.x + gutter, ly), wl[j], sz, col)
		# 나이 — 그 해의 첫 줄에만
		var first := i == 0 or int(lines[i - 1].age) != int(e.age)
		if first and y >= top and y + lh <= r.end.y:
			GhArt.text(self, Vector2(r.position.x + 12, y + 2), "%d세" % int(e.age), 18.0, Color(GhD.DIM, a))
			draw_line(Vector2(r.position.x + 10, y - 2), Vector2(r.end.x - 10, y - 2), Color(GhD.INK, 0.08), 1.0)
		i -= 1
	if scroll > 0.0:
		var hint := Rect2(r.end.x - 170, r.end.y - 40, 160, 32)
		G2.panel(self, hint, Color(GhD.INK, 0.75), Color(), 0.0, 8)
		GhArt.text_mid(self, hint.get_center(), "아래로 내리면 올해", 16.0, GhD.PAPER)


func _kind_col(k: String) -> Color:
	match k:
		"world":
			return Color8(60, 110, 100)
		"big", "birth":
			return Color8(150, 90, 20)
		"realm":
			return GhD.RED
		"death":
			return GhD.RED
		"peer":
			return Color8(110, 70, 150)
		"pick":
			return Color8(40, 90, 150)
		"flavor":
			return Color(GhD.INK, 0.62)
		"choice":
			return GhD.INK
	return GhD.INK


## 오른쪽 판 — 기본은 **나와 관계있는 사람들**(사용자 요청 11-07: "같이 태어난 사람의 상태는 별로 의미 없다,
## 나랑 관계있는 사람들이 나오게"). 같은 해 태어난 이들은 머리의 "동년배" 탭으로 남겨 둔다.
var side_mode := 0              ## 0 인연 · 1 동년배
const REL_ORDER := ["배우자", "정인", "자식", "아버지", "어머니", "사부", "제자", "의형제", "친구",
		"형", "오빠", "누나", "언니", "남동생", "여동생", "숙적", "옛 정인", "헤어진 배우자"]


func _side_tab(i: int) -> Rect2:
	var r := _peers_rect()
	return Rect2(r.position.x + 8 + i * 82, r.position.y + 6, 76, 30)


## 보일 인연 — 살아 있는 사람 먼저, 그다음 가까운 사이(REL_ORDER) · 정이 깊은 순
func _rel_rows() -> Array:
	var me := run.me
	var idx: Array = range(me.rels.size())
	idx.sort_custom(func(a, b):
		var ra: Dictionary = me.rels[a]
		var rb: Dictionary = me.rels[b]
		if bool(ra.alive) != bool(rb.alive):
			return bool(ra.alive)
		var oa := REL_ORDER.find(String(ra.kind))
		var ob := REL_ORDER.find(String(rb.kind))
		oa = 99 if oa < 0 else oa
		ob = 99 if ob < 0 else ob
		if oa != ob:
			return oa < ob
		return int(ra.bond) > int(rb.bond))
	return idx.slice(0, _rel_cap())


func _rel_cap() -> int:
	var r := _peers_rect()
	if wide():
		return maxi(1, int((r.size.y - 44 - 40) / 62.0))
	return 6


func _rel_card(k: int) -> Rect2:
	var r := _peers_rect()
	if wide():
		return Rect2(r.position.x + 8, r.position.y + 44 + k * 62, r.size.x - 16, 56)
	var w := (r.size.x - 24) / 2.0
	return Rect2(r.position.x + 8 + (k % 2) * (w + 8), r.position.y + 44 + (k / 2) * 62, w, 56)


## "인연 전부 보기" — 판에 다 안 들어가는 사람들은 인연 창에서
func _rel_more() -> Rect2:
	var r := _peers_rect()
	return Rect2(r.position.x + 8, r.end.y - 38, r.size.x - 16, 32)


func _peer_index(nm: String) -> int:
	for i in run.peers.size():
		if run.peers[i].name == nm:
			return i
	return -1


func _draw_side() -> void:
	var r := _peers_rect()
	GhArt.paper(self, r, GhD.PAPER_D)
	_btn(_side_tab(0), "인연", side_mode == 0, 17.0)
	_btn(_side_tab(1), "동년배", side_mode == 1, 17.0)
	if side_mode == 1:
		_draw_peers()
		return
	var me := run.me
	var rows := _rel_rows()
	if rows.is_empty():
		GhArt.text(self, r.position + Vector2(16, 56), "아직 이어진 사람이 없다", 17.0, GhD.DIM)
	for k in rows.size():
		var rel: Dictionary = me.rels[rows[k]]
		var c := _rel_card(k)
		var dead := not bool(rel.alive)
		if c.has_point(mouse):
			draw_rect(c, Color(GhD.PAPER, 0.8))
		draw_line(Vector2(c.position.x, c.end.y), Vector2(c.end.x, c.end.y), Color(GhD.INK, 0.25), 1.0)   # 칸 대신 밑줄
		var tc := Color(GhD.INK, 0.5 if dead else 1.0)
		var kind := String(rel.kind)
		var kc := Color8(110, 70, 150) if kind in ["배우자", "정인"] else (GhD.RED if kind == "숙적" else Color8(150, 90, 20))
		GhArt.text(self, c.position + Vector2(10, 4), kind, 15.0, Color(kc, 0.55 if dead else 1.0))
		GhArt.text(self, c.position + Vector2(14 + GhArt.text_w(kind, 15.0), 2), _clip(String(rel.name), c.size.x - 150, 19.0), 19.0, tc)
		# 정 — 막대
		GhArt.bar(self, Rect2(c.end.x - 74, c.position.y + 10, 62, 8), float(rel.bond) / 100.0, GhD.RED if not dead else GhD.DIM)
		# 둘째 줄 — 동년배면 그 사람의 지금(나이 · 경지 · 일), 아니면 성향
		var st := String(GhD.trait_of(rel.tt).name)
		var pi := _peer_index(String(rel.name))
		if pi >= 0:
			var p: GhLife = run.peers[pi]
			st = ("향년 %d세, %s" % [p.age, p.cause]) if not p.alive else ("%d세, %s" % [p.age, p.realm_name() if p.martial else _peer_doing(p)])
		elif dead:
			st = "세상을 떠남"
		GhArt.text(self, c.position + Vector2(10, 30), _clip(st, c.size.x - 20, 15.0), 15.0, Color(tc, 0.8))
	var alive_n := 0
	for rel in me.rels:
		if rel.alive:
			alive_n += 1
	_btn(_rel_more(), "인연 전부 보기 (%d명)" % alive_n, false, 16.0)


func _draw_peers() -> void:
	var r := _peers_rect()
	for i in run.peers.size():
		var p: GhLife = run.peers[i]
		var c := _peer_card(i)
		var dead := not p.alive
		if c.has_point(mouse):
			draw_rect(c, Color(GhD.PAPER, 0.8))
		draw_line(Vector2(c.position.x, c.end.y), Vector2(c.end.x, c.end.y), Color(GhD.INK, 0.25), 1.0)
		var sc: Color = GhD.SIDE_COL.get(p.side if p.martial else "", GhD.SIDE_COL[""])
		draw_rect(Rect2(c.position + Vector2(0, 6), Vector2(6, c.size.y - 12)), sc, true)
		var x := c.position.x + 16
		var y := c.position.y + 8
		GhArt.text(self, Vector2(x, y), p.display_name(), 22.0, Color(GhD.INK, 0.55 if dead else 1.0))
		if run.me.met.has(p.name) or run.me.spouse == p.name:
			var tag := "배우자" if run.me.spouse == p.name else "아는 사이"
			var tw := GhArt.text_w(tag, 15.0)
			G2.panel(self, Rect2(c.end.x - tw - 22, y + 2, tw + 14, 22), Color8(110, 70, 150), Color(), 0.0, 6)
			GhArt.text(self, Vector2(c.end.x - tw - 15, y + 3), tag, 15.0, Color(1, 1, 1))
		GhArt.text(self, Vector2(x, y + 30), "%s %s의 %s" % [p.region_name(), p.house_name(), p.child_label()],
				15.0, GhD.DIM)
		var st := ""
		if dead:
			st = "향년 %d세, %s" % [p.age, p.cause]
		else:
			st = "%d세, %s" % [p.age, p.realm_name() if p.martial else _peer_doing(p)]
		if c.size.y > 84:
			GhArt.text(self, Vector2(x, y + 52), st, 17.0, GhD.RED if dead else GhD.INK)
		# 가장 최근 한 줄
		if c.size.y > 112 and not p.lines.is_empty():
			var last := String(p.lines.back().txt)
			var wl := GhArt.wrap(last, c.size.x - 30, 15.0)
			GhArt.text(self, Vector2(x, y + 76), wl[0] + ("..." if wl.size() > 1 else ""), 15.0, Color(GhD.INK, 0.6))


func _peer_doing(p: GhLife) -> String:
	if p.work_key() != "" and p.work_rank_now() >= 1:
		return p.work_title()
	if p.flags.has("official"):
		return GhLife.OFFICE[p.office]
	if p.flags.has("married"):
		return "가정을 꾸림" if p.kids > 0 else "혼인함"
	return p.cls_name()


func _draw_choice() -> void:
	var b := _choice_box()
	draw_rect(Rect2(_log_rect().position, _log_rect().size), Color(0, 0, 0, 0.18), true)
	G2.panel(self, b.grow(4), Color(GhD.RED, 0.85), Color(), 0.0, 14)
	G2.panel(self, b, GhD.PAPER, GhD.INK, 2.5, 12)
	GhArt.text(self, b.position + Vector2(20, 12), "갈림길", 20.0, GhD.RED)
	var wl := GhArt.wrap(String(run.me.pending.title), b.size.x - 40, 24.0)
	for i in wl.size():
		GhArt.text(self, b.position + Vector2(20, 44 + i * 32), wl[i], 24.0, GhD.INK)
	var opts: Array = run.me.pending.opts
	for i in opts.size():
		_btn(_opt_rect(i), "%d.  %s" % [i + 1, opts[i]], false, 22.0)
	if auto:
		var wait := GhD.CHOICE_AUTO_SEC / maxf(1.0, _speed() * 0.5)
		GhArt.bar(self, Rect2(b.position.x + 20, b.end.y - 18, b.size.x - 40, 8), 1.0 - choice_t / wait, GhD.RED)
	# 혼처 상대의 초상 — 갈림길 상자 위에 액자로(상자 자리 · 단추 자리는 그대로). 그림이 없으면 안 그린다.
	var por := String(run.me.pending.ev.get("por", ""))
	if por != "" and GhArt.img(por) != null:
		var lr := _log_rect()
		var py := maxf(lr.position.y + 8.0, b.position.y - 272.0)
		var ph := b.position.y - 12.0 - py
		if ph > 80.0:
			var pr := Rect2(b.position.x + (b.size.x - ph * 0.8) * 0.5, py, ph * 0.8, ph)
			G2.panel(self, pr.grow(6), GhD.PAPER, GhD.INK, 2.0, 8)
			GhArt.portrait(self, pr, por)


func _draw_quit() -> void:
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.5), true)
	var m := _modal_rect()
	GhArt.paper(self, m)
	GhArt.text_mid(self, m.position + Vector2(m.size.x * 0.5, 50), "이 삶을 여기서 버리고 나갈 것인가", 26.0, GhD.INK)
	GhArt.text_mid(self, m.position + Vector2(m.size.x * 0.5, 90), "기록에 남지 않는다.", 20.0, GhD.DIM)
	_btn(_modal_btn(0), "나간다", false, 22.0)
	_btn(_modal_btn(1), "계속 산다", false, 22.0)


func _draw_peer_modal() -> void:
	if peer_i < 0 or peer_i >= run.peers.size():
		modal = ""
		return
	var p: GhLife = run.peers[peer_i]
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.5), true)
	var m := _modal_rect()
	GhArt.paper(self, m)
	GhArt.text(self, m.position + Vector2(24, 18), p.name, 32.0, GhD.INK)
	GhArt.text(self, m.position + Vector2(24, 60), "%s %s의 %s,  %s" % [p.region_name(), p.cls_name(), "아들" if p.sex == "m" else "딸",
			("향년 %d세" % p.age) if not p.alive else ("%d세" % p.age)], 18.0, GhD.DIM)
	# 그 사람의 최근 일들(아래가 최근)
	var size := 19.0
	var lh := size * 1.4
	var area := Rect2(m.position.x + 24, m.position.y + 96, m.size.x - 48, m.size.y - 180)
	var y := area.end.y
	var i := p.lines.size() - 1
	while i >= 0:
		var e: Dictionary = p.lines[i]
		if String(e.kind) == "flavor":
			i -= 1
			continue
		var wl := GhArt.wrap("%d세  %s" % [int(e.age), String(e.txt)], area.size.x, size)
		y -= wl.size() * lh + 4
		if y < area.position.y:
			break
		for j in wl.size():
			GhArt.text(self, Vector2(area.position.x, y + j * lh), wl[j], size, _kind_col(String(e.kind)))
		i -= 1
	_btn(_modal_btn(0), "닫기", false, 22.0)


# ---------- 묘비 ----------

func _draw_end() -> void:
	var me := run.me
	_bg_art("gh_grave", 0.5)
	var tw := 330.0
	var tr := Rect2(vs.x * 0.5 - tw * 0.5, 40, tw, 440 if wide() else 470)
	GhArt.tomb(self, tr)
	var cx := tr.get_center().x
	var y := tr.position.y + 110
	if me.alias != "":
		GhArt.text_mid(self, Vector2(cx, y - 40), me.alias, 24.0, GhD.RED)
	GhArt.text_mid(self, Vector2(cx, y), me.name, 44.0, GhD.INK)
	GhArt.text_mid(self, Vector2(cx, y + 54), "천하력 %d년 ~ %d년" % [me.birth_year, me.birth_year + me.age], 20.0, GhD.INK)
	GhArt.text_mid(self, Vector2(cx, y + 84), "향년 %d세" % me.age, 24.0, GhD.INK)
	var tl := GhArt.wrap(me.title(), tw - 60, 26.0)
	for i in tl.size():
		GhArt.text_mid(self, Vector2(cx, y + 132 + i * 34), tl[i], 26.0, GhD.RED)
	GhArt.text_mid(self, Vector2(cx, y + 132 + tl.size() * 34 + 10), "%s %s의 %s" % [me.region_name(), me.house_name(), me.child_label()],
			18.0, Color8(60, 56, 52))
	if end_fresh:
		var badge := Rect2(tr.end.x - 40, tr.position.y + 40, 110, 36)
		G2.panel(self, badge, GhD.RED, GhD.INK, 2.0, 8)
		GhArt.text_mid(self, badge.get_center(), "새 칭호", 20.0, Color(1, 1, 1))
	# 일생 큰일 · 동년배의 마지막
	var lw := 380.0 if wide() else vs.x - 40
	var lr := Rect2(30, 60, lw, 400) if wide() else Rect2(20, tr.end.y + 16, lw, 300)
	var pr := Rect2(vs.x - 30 - lw, 60, lw, 400) if wide() else Rect2(20, lr.end.y + 12, lw, 250)
	var life: Array = me.big.duplicate()
	if life.is_empty():
		life.append("큰일 없이 조용히 살다 갔다.")
	var sum: Array = []
	if me.kids + me.kids_lost > 0:
		sum.append("자식 %d명을 두었다" % (me.kids + me.kids_lost) + ("" if me.kids_lost == 0 else " (%d명을 먼저 보냄)" % me.kids_lost))
	if me.martial:
		sum.append("경지 %s, 내공 %d년" % [me.realm_name(), int(me.neigong)])
		if not me.arts_known.is_empty():
			life.append("익힌 무공: " + ", ".join(me.arts_known))
	if me.work_key() != "" and me.work_rank_now() >= 1:
		sum.append("%s (%d단)" % [me.work_title(), me.work_rank_now() + 1])
	sum.append("재물 %s냥, 명성 %d" % [_num(me.gold), me.fame])
	if me.debt > 0:
		sum.append("빚 %s냥을 남김" % _num(me.debt))
	life.append("  ".join(sum))
	_end_list(lr, "일생", life)
	var pf: Array = []
	for p: GhLife in run.peers:
		pf.append("%s  향년 %d세, %s" % [p.display_name(), p.age, p.title()])
	_end_list(pr, "같은 해 태어난 이들의 마지막", pf)
	_btn(_end_btn(0), "다시 태어나기", false, 24.0)
	_btn(_end_btn(1), "연대기 보기", false, 22.0)
	_btn(_end_btn(2), "처음으로", false, 22.0)


func _end_list(r: Rect2, head: String, items: Array) -> void:
	var size := 18.0
	var lh := 25.0
	var rows: Array = []
	for s in items:
		for l in GhArt.wrap(String(s), r.size.x - 30, size):
			rows.append(l)
	var h := minf(r.size.y, 50.0 + rows.size() * lh)
	var box := Rect2(r.position, Vector2(r.size.x, h))
	GhArt.paper(self, box, Color(GhD.PAPER, 0.92))
	GhArt.text(self, box.position + Vector2(14, 10), head, 20.0, GhD.RED)
	for i in rows.size():
		var y := box.position.y + 42 + i * lh
		if y + lh > box.end.y:
			break
		GhArt.text(self, Vector2(box.position.x + 16, y), rows[i], size, GhD.INK)


# ---------- 전환점 삽화 ----------

func _next_moment() -> void:
	if not run.me.moments.is_empty():
		run.me.moments.pop_front()
	modal = ""
	if not run.me.moments.is_empty():
		modal = "moment"
		moment_t = 0.0


## 인생의 전환점(입문 · 대성 · 기연 · 혼인 · 첫아이 · 급제 · 장문인 · 우승 · 복수 · 참전 · 주화입마) — 삽화를 크게 띄운다.
## 그림은 `art/gangho/gh_m_*.png`, 없으면 수묵 산수.
func _draw_moment() -> void:
	var mo: Dictionary = run.me.moments[0]
	var k := clampf(moment_t / 0.45, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.72 * k), true)
	var w := minf(vs.x - 80, 860.0)
	var h := w * 0.5625
	var top := (vs.y - h - 150) * 0.5
	var pic := Rect2(vs.x * 0.5 - w * 0.5, top + (1.0 - k) * 30.0, w, h)
	draw_rect(pic.grow(10), Color(GhD.PAPER, k), true)
	GhArt.picture(self, pic, String(mo.key), t, int(mo.age))
	draw_rect(pic, Color(0, 0, 0, 1.0 - k), true)
	var seal := Rect2(pic.position.x - 16, pic.position.y - 20, 0, 52)
	var tw := GhArt.text_w(String(mo.title), 34.0) + 40
	seal.size.x = tw
	G2.panel(self, seal, Color(GhD.RED, k), GhD.INK, 2.0, 6)
	GhArt.text_mid(self, seal.get_center(), String(mo.title), 34.0, Color(1, 0.95, 0.9, k))
	var tl := GhArt.wrap("%d세, %s" % [int(mo.age), String(mo.txt)], w, 26.0)
	for i in tl.size():
		GhArt.text_mid(self, Vector2(vs.x * 0.5, pic.end.y + 40 + i * 36), tl[i], 26.0, Color(GhD.PAPER, k), 5.0)
	if moment_t > 0.6:
		GhArt.text_mid(self, Vector2(vs.x * 0.5, minf(vs.y - 30, pic.end.y + 40 + tl.size() * 36 + 30)), "누르면 계속", 18.0,
				Color(1, 1, 1, 0.55), 3.0)


## 검사용 — 그때까지의 일생에서 재물을 잃었으면(홍수 등) 행동이 막혀 검사가 엉뚱하게 실패한다.
func _test_gold() -> void:
	run.me.gold = maxi(run.me.gold, 100)


func _wealth_note(me: GhLife) -> String:
	var tw := 0.0
	for w in GhD.WEALTH:
		tw += float(w.w)
	if me.cls in ["beggar", "temple", "tenant"]:
		return "가산 %s냥" % _num(me.estate)
	return "%s, 가산 %s냥" % [_pct(float(GhD.WEALTH[me.wealth].w) / tw), _num(me.estate)]


func _order_note(me: GhLife) -> String:
	if me.heir:
		return "가산을 이을 자리" + (", 후계 사건이 있다" if me.cls in ["clan", "sectfam"] else "")
	return "가산은 맏이에게, 대신 떠날 자유"


# ---------- 도감 · 명예의 전당 ----------

## 출생 도감의 줄 — 세가는 다섯으로 나눈다
func _book_kinds() -> Array:
	var out: Array = []
	for c in GhD.CLASSES:
		if c.id == "clan":
			for k in GhD.CLAN_NAME:
				out.append({key = k, name = String(GhD.CLAN_NAME[k]), w = float(c.w) / 5.0})
		else:
			out.append({key = String(c.id), name = String(c.name), w = float(c.w)})
	return out


## 직업 도감(인생 도감의 둘째 쪽부터) — 직업마다 조건(GhD.job_need_text) · 벌이 · 단 · 차릴 수 있는 사업. 한 쪽에 JOBS_PER_PAGE 개.
## 조건 글은 표(JOB_NEED)에서 만든다.
func _draw_job_book(r: Rect2, pg: int) -> void:
	GhArt.text(self, r.position + Vector2(20, 4), "직업은 열넷부터, 한 해에 한 번 바꾼다. 관직에는 사업이 없다.", 22.0, GhD.RED)
	var jobs: Array = JOB_LIST.slice(1)
	var cols := 2 if wide() else 1
	var cw := (r.size.x - 40 - (cols - 1) * 14) / cols
	var top := r.position.y + 40
	var rh := (r.end.y - top) / ceili(JOBS_PER_PAGE / float(cols))
	var first := pg * JOBS_PER_PAGE
	for i in range(first, mini(jobs.size(), first + JOBS_PER_PAGE)):
		var j: String = jobs[i]
		var k := i - first
		var cr := Rect2(r.position.x + 20 + (k % cols) * (cw + 14), top + (k / cols) * rh, cw, rh - 8)
		G2.panel(self, cr, GhD.PAPER_D, Color(GhD.INK, 0.4), 1.0, 6)
		var info: Dictionary = GhD.JOBS[j]
		var head := "%s   해마다 %d냥" % [info.name, int(info.inc)]
		if GhD.JOB_BIZ.has(j):
			head += "   사업: " + String(GhD.JOB_BIZ[j].name)
		GhArt.text(self, cr.position + Vector2(10, 3), head, 22.0, GhD.INK)
		GhArt.text(self, cr.position + Vector2(10, 30), "조건: " + GhD.job_need_text(j), 20.0, Color8(150, 60, 40))
		if GhD.JOB_RANKS.has(j):
			GhArt.text(self, cr.position + Vector2(10, 52), "단: " + " > ".join(GhD.JOB_RANKS[j].ranks), 20.0, GhD.DIM)


func _wealth_word(i: int) -> String:
	return ["빈한", "보통", "넉넉", "부유", "거부"][clampi(i, 0, 4)]


## 처음 화면의 [규칙] 단추 — 음량 왼쪽(아홉 게임 같은 자리).
func _rules_rect() -> Rect2:
	return Rect2(Hub.std_rect("vol", vs).position.x - 150, Hub.std_rect("vol", vs).position.y, 136, Hub.std_rect("vol", vs).size.y)


func _open_rules() -> void:
	rules.show("gangho", "강호일생 규칙", GhRules.pages())
