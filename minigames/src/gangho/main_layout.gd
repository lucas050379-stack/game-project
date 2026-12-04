extends Node2D
## 강호일생 화면 맨 아래 층: 함께 쓰는 변수 · 자리 · 시대 안내. 위로 main_draw → main.gd 가 이어받는다.

var vs := Vector2(1280, 720)
var t := 0.0
var run: GhRun = null
var speed_i := 1
var auto := false
var modal := ""                ## "" · "quit" · "peer"
var no_save := false

var gh_auto := false
var click_test := false
var tip_text := ""
var tip_t := 0.0
var tour := ""                 ## --gh-tour=폴더 — 창 하나로 여러 화면을 차례로 찍는다(창을 여러 번 띄우지 않으려고)
func _speed() -> float:
	return float(GhD.SPEEDS[speed_i])


func wide() -> bool:
	return vs.x > vs.y


func _top_h() -> float:
	return 60.0 if wide() else 108.0


func _exit_rect() -> Rect2:
	return Rect2(12, 10, 96, 40)


## 일생 화면에서 음량 창을 여는 단추 — 오른쪽 위 끝(다른 게임과 같은 구석). 속도 단추 줄이 그만큼 왼쪽으로 비켰다.
const VOL_W := 84.0


func _vol_life_rect() -> Rect2:
	return Rect2(vs.x - 12.0 - VOL_W, 10, VOL_W, 40)


## 위 막대 오른쪽 단추들 — 0 멈춤 · 1..5 배속 · 6 자동 · 7 건너뛰기
func _ctrl_rect(i: int) -> Rect2:
	var w := [76.0, 52.0, 52.0, 52.0, 52.0, 52.0, 104.0, 104.0]
	var gap := 6.0
	var total := 0.0
	for x in w:
		total += x + gap
	var x0 := vs.x - 12.0 - total + gap - (VOL_W + gap)
	var y := 10.0
	for k in i:
		x0 += w[k] + gap
	return Rect2(x0, y, w[i], 40)


func _info_rect() -> Rect2:
	var top := _top_h() + 8.0
	if wide():
		return Rect2(12, top, 334, vs.y - top - 12)
	return Rect2(12, top, vs.x - 24, 300)


func _log_rect() -> Rect2:
	var top := _top_h() + 8.0
	if wide():
		return Rect2(356, top, vs.x - 356 - 344, vs.y - top - 12)
	var y := _info_rect().end.y + 10.0
	return Rect2(12, y, vs.x - 24, vs.y - y - 290)


func _peers_rect() -> Rect2:
	var top := _top_h() + 8.0
	if wide():
		return Rect2(vs.x - 334, top, 322, vs.y - top - 12)
	return Rect2(12, vs.y - 280, vs.x - 24, 268)


func _peer_card(i: int) -> Rect2:
	var r := _peers_rect()
	var head := 38.0
	var gap := 8.0
	if wide():
		var h := (r.size.y - head - gap * 4) / 4.0
		return Rect2(r.position.x + 8, r.position.y + head + i * (h + gap), r.size.x - 16, h)
	var w := (r.size.x - 16 - gap) / 2.0
	var h2 := (r.size.y - head - gap * 2 - 8) / 2.0
	return Rect2(r.position.x + 8 + (i % 2) * (w + gap), r.position.y + head + (i / 2) * (h2 + gap), w, h2)


func _pic_rect() -> Rect2:
	var r := _info_rect()
	if wide():
		return Rect2(r.position + Vector2(8, 8), Vector2(r.size.x - 16, 176))
	return Rect2(r.position + Vector2(8, 8), Vector2(250, r.size.y - 16))


func _choice_box() -> Rect2:
	var lr := _log_rect()
	var w := minf(lr.size.x - 24, 640.0)
	var lines := GhArt.wrap(String(run.me.pending.title), w - 40, 24).size() if run and run.waiting() else 1
	var n: int = run.me.pending.opts.size() if run and run.waiting() else 2
	var h := 70.0 + lines * 32.0 + n * 58.0 + (14.0 if auto else 0.0)
	return Rect2(lr.position.x + (lr.size.x - w) * 0.5, lr.end.y - h - 12, w, h)


func _opt_rect(i: int) -> Rect2:
	var b := _choice_box()
	var n: int = run.me.pending.opts.size()
	var y := b.end.y - 14 - (n - i) * 58.0 - (14.0 if auto else 0.0)
	return Rect2(b.position.x + 20, y, b.size.x - 40, 48)


## 처음 화면 단추 — 0 태어나기(시작) · 3 게임 선택 · 4 음량은 다섯 게임 같은 자리(`Hub.std_rect` — 오른쪽 아래 · 왼쪽 위 · 오른쪽 위),
## 1 지난 인생 · 2 도감은 가운데 세로 줄.
func _title_btn(i: int) -> Rect2:
	match i:
		0:
			return Hub.std_rect("start", vs)
		3:
			return Hub.std_rect("hub", vs)
		4:
			return Hub.std_rect("vol", vs)
	# 오른쪽 메뉴 줄(다섯 게임 같은 구조 — 모드 · 도감 · 도감 · 순위): 1 지난 인생 · 2 인생 도감 · 5 칭호 도감 · 6 순위(명예의 전당)
	return UiKit.menu_rect(vs, {1: 0, 2: 1, 5: 2, 6: 3}.get(i, 0))


func _birth_go() -> Rect2:
	return Rect2(vs.x * 0.5 - 160, vs.y - 92, 320, 64)


func _end_btn(i: int) -> Rect2:
	var labels := 3
	var w := 230.0 if wide() else 210.0
	var gap := 16.0
	var x0 := vs.x * 0.5 - (w * labels + gap * (labels - 1)) * 0.5
	return Rect2(x0 + i * (w + gap), vs.y - 80, w, 58)


func _modal_rect() -> Rect2:
	if modal == "quit":
		return Rect2(vs.x * 0.5 - 260, vs.y * 0.5 - 110, 520, 220)
	var big := modal in ["plan", "rels"]
	var w := minf(1060.0 if big else 760.0, vs.x - 40)
	var h := minf(660.0 if big and wide() else (1200.0 if big else 600.0), vs.y - 40)
	return Rect2(vs.x * 0.5 - w * 0.5, vs.y * 0.5 - h * 0.5, w, h)


func _modal_btn(i: int) -> Rect2:
	var m := _modal_rect()
	if modal == "quit":
		return Rect2(m.position.x + 30 + i * 240, m.end.y - 76, 220, 56)
	return Rect2(m.get_center().x - 110, m.end.y - 70, 220, 54)


## 인물 판 아래 단추 — 0 할 일 · 물건, 1 인연
## 인물 판 아래 단추 — 방침 하나. 인연 단추는 오른쪽 판이 인연을 보여 주게 되면서 뺐다(사용자 요청 11-07).
func _info_btn(_i: int) -> Rect2:
	var r := _info_rect()
	if wide():
		return Rect2(r.position.x + 10, r.end.y - 52, r.size.x - 20, 42)
	var x0 := _pic_rect().end.x + 12
	return Rect2(x0, r.end.y - 50, r.end.x - x0 - 12, 40)


const PLAN_TABS := ["방침", "지금 하기", "배움", "직업", "재산", "탈것", "물건"]
const JOB_LIST := ["", "laborer", "waiter", "cook", "boatman", "musician", "storyteller", "gisaeng", "teacher", "munsa",
		"strategist", "interpreter", "factor", "innkeeper", "gibang", "doctor", "herbalist", "alchemist", "smith", "mechanist",
		"painter", "diviner", "taoist", "monk", "gambler", "informant", "graverobber", "constable", "pokwae", "geumui",
		"dongchang", "officer", "escortman", "bodyguard", "patrol", "bounty", "ronin", "instructor", "poisoner", "pirate", "assassin"]
const PLAN_Y := 108.0
const PLAN_STEP := 54.0


func _plan_tab(i: int) -> Rect2:
	var m := _modal_rect()
	var n := float(PLAN_TABS.size())
	var w := minf(200.0, (m.size.x - 40 - 10 * (n - 1.0) - (220.0 if wide() else 0.0)) / n)
	return Rect2(m.position.x + 20 + i * (w + 10), m.position.y + 14, w, 44)


func _plan_col(col: int, i: int, cols: int, step: float = PLAN_STEP) -> Rect2:
	var m := _modal_rect()
	var cw := (m.size.x - 40 - (cols - 1) * 20) / cols
	return Rect2(m.position.x + 20 + col * (cw + 20), m.position.y + PLAN_Y + i * step, cw, step - 6.0)


## 줄 수에 맞춘 줄 간격 — 닫기 단추 위까지 들어가게 줄인다(40~54). "지금 하기" 는 스물두 줄이라
## 54 로 깔면 마지막 줄이 닫기 단추에 가리고 기운 글이 창 밖으로 나갔다(사용자 지적 11-07).
func _fit_step(rows: int) -> float:
	var room := _modal_btn(0).position.y - 8.0 - (_modal_rect().position.y + PLAN_Y)
	return clampf(floorf(room / maxf(1.0, float(rows))), 40.0, PLAN_STEP)


## 보이는 줄 수
func _vcount(kind: String, n: int) -> int:
	var c := 0
	for i in n:
		if _visible(kind, i):
			c += 1
	return c


## 두 단으로 깔 때 — 보이는 줄을 반씩 나누고 간격을 맞춘다
func _plan_split(kind: String, i: int, n: int) -> Rect2:
	var k := _vpos(kind, i)
	if k < 0:
		return Rect2()
	if not wide():
		return _plan_col(0, k, 1)
	var half := (_vcount(kind, n) + 1) / 2
	return _plan_col(k / half, k % half, 2, _fit_step(half))


## **정식판은 지금 할 수 있는 것만 보인다**(사용자 결정 11-07). 이미 켠 것 · 가진 것 · 배운 것 · 지금 하는 일은
## 상태 표시로 남긴다. 테스트 빌드는 전부 보이고 못 하는 줄은 흐리게 · 이유와 함께 — 조건을 손볼 때 보려고.
## 자리 함수가 "보이는 줄 중 몇 번째" 로 자리를 잡고, 안 보이는 줄은 빈 사각형(눌리지도 그려지지도 않음)을 돌려준다.
var show_all := OS.has_feature("testbuild")


func _visible(kind: String, i: int) -> bool:
	if show_all:
		return true
	var me := run.me
	match kind:
		"focus":
			return me.focus == GhD.FOCUS[i].id or me.focus_ok(GhD.FOCUS[i].id)
		"habit":
			var id: String = GhD.HABITS[i].id
			return me.habits.has(id) or me.habit_ok(id)
		"act":
			return me.act_block(GhD.ACTIONS[i].id) == ""
		"course":
			var id2: String = GhD.COURSES[i].id
			return me.course == id2 or me.quals.has(id2) or me.course_block(id2) == ""
		"job":
			return me.job == JOB_LIST[i] or me.job_block(JOB_LIST[i]) == ""
		"house":
			return me.houses.has(GhD.HOUSES[i].id) or me.house_block(GhD.HOUSES[i].id) == ""
		"inv":
			return me.holdings.has(GhD.INVEST[i].id) or (me.age >= 16 and me.gold >= 100)
		"item":
			return me.items.has(GhD.ITEMS[i].id) or me.can_buy(GhD.ITEMS[i].id)
		"ride":
			return me.rides.has(GhD.RIDES[i].id) or me.ride_block(GhD.RIDES[i].id) == ""
	return true


## i 번 줄이 보이는 줄 가운데 몇 번째인가(안 보이면 -1)
func _vpos(kind: String, i: int) -> int:
	if not _visible(kind, i):
		return -1
	var k := 0
	for j in i:
		if _visible(kind, j):
			k += 1
	return k


func _plan_focus(i: int) -> Rect2:
	var k := _vpos("focus", i)
	return Rect2() if k < 0 else _plan_col(0, k, 2 if wide() else 1)


func _plan_habit(i: int) -> Rect2:
	var k := _vpos("habit", i)
	if k < 0:
		return Rect2()
	if wide():
		return _plan_col(1, k, 2)
	var r := _plan_col(0, k, 1)
	r.position.y += GhD.FOCUS.size() * PLAN_STEP + 44
	return r


## 매년 하는 일 머리글 자리(보이는 줄이 없어도 머리글은 같은 자리)
func _habit_head() -> Vector2:
	var r := _plan_col(1, 0, 2) if wide() else _plan_col(0, 0, 1)
	if not wide():
		r.position.y += GhD.FOCUS.size() * PLAN_STEP + 44
	return Vector2(r.position.x, r.position.y - 32)


func _plan_act(i: int) -> Rect2:
	return _plan_split("act", i, GhD.ACTIONS.size())


## 배움 탭 — **갈래마다 지금 할 단계 하나만** 보인다(GhD.TRACKS · 사용자 요청 11-07: "1단계를 클리어하면 다음 단계가 보이고
## 1단계는 안 보이게"). 다 마친 갈래는 "다 배웠다" 한 줄로 남는다. 단계 수는 갈래마다 달라도 되지만 **총 배움 해수는
## 비슷하게**(지금 모두 12해 — 학업 3+3+3+3, 나머지 3+4+5) 맞춘다 — 갈래마다 단계 수가 다르면 "불공평하다" 는 말을 들었다.
## 갈래 카드는 정식판에서도 다 보인다(못 하는 단계면 흐리게 · 이유와 함께) — 어떤 길이 있는지가 보여야 고를 수 있다.


## 갈래 t 의 지금 단계 — 배우는 중이면 그것, 아니면 아직 안 마친 첫 단계. 다 마쳤으면 -1.
## 학업은 과거로 급(수재 · 거인 · 진사)을 먼저 땄으면 그 단계를 지난 것으로 센다.
func _track_stage(t: int) -> int:
	var me := run.me
	var ids: Array = GhD.TRACKS[t].ids
	for s in ids.size():
		if me.course == String(ids[s]):
			return s
	for s in ids.size():
		var done: bool = me.quals.has(String(ids[s]))
		if String(GhD.TRACKS[t].name) == "학업" and s >= 1 and me.degree >= s:
			done = true
		if not done:
			return s
	return -1


func _track_of(id: String) -> Vector2i:
	for t in GhD.TRACKS.size():
		var s: int = (GhD.TRACKS[t].ids as Array).find(id)
		if s >= 0:
			return Vector2i(t, s)
	return Vector2i(-1, -1)


## 갈래 카드 자리 — 가로면 두 단(앞 절반 · 뒤 절반), 세로면 한 단
func _track_rect(t: int) -> Rect2:
	var n := GhD.TRACKS.size()
	if wide():
		var half := (n + 1) / 2
		return _plan_col(t / half, t % half, 2)
	return _plan_col(0, t, 1, _fit_step(n))


## 배움 i 의 자리 — 그 갈래의 지금 단계일 때만 카드 자리, 아니면 빈 사각형(안 그리고 안 눌린다)
func _plan_course(i: int) -> Rect2:
	var ts := _track_of(String(GhD.COURSES[i].id))
	if ts.x < 0 or _track_stage(ts.x) != ts.y:
		return Rect2()
	return _track_rect(ts.x)


func _plan_job(i: int) -> Rect2:
	# 직업이 스물여섯이라 가로는 세 줄 · 세로는 두 줄로 깐다. 한 칸 높이를 줄여 창 안에 다 들게
	var k := _vpos("job", i)
	if k < 0:
		return Rect2()
	var cols := 4 if wide() else 2
	var rows := ceili(JOB_LIST.size() / float(cols))
	var step := minf(44.0, _fit_step(rows))
	var r := _plan_col(k / rows, k % rows, cols)
	r.position.y = _modal_rect().position.y + PLAN_Y + (k % rows) * step
	r.size.y = step - 4.0
	return r


func _plan_house(i: int) -> Rect2:
	var k := _vpos("house", i)
	return Rect2() if k < 0 else _plan_col(0, k, 2 if wide() else 1)


## 투자 — 가로면 오른쪽 단(집과 나란히), 세로면 집 아래. 한 단에 쌓으면 오른쪽 절반이 통째로 비었다
func _plan_inv(i: int) -> Rect2:
	var k := _vpos("inv", i)
	if k < 0:
		return Rect2()
	if wide():
		return _plan_col(1, k, 2)
	var r := _plan_col(0, k + GhD.HOUSES.size(), 1)
	r.position.y += 40
	return r


## 투자 머리글 자리
func _inv_head() -> Vector2:
	if wide():
		var r0 := _plan_col(1, 0, 2)
		return Vector2(r0.position.x, r0.position.y - 32)
	var r := _plan_col(0, GhD.HOUSES.size(), 1)
	return Vector2(r.position.x, r.position.y + 40 - 32)




## 줄 안의 작은 단추(팔기 · 접기)
func _sub_btn(r: Rect2) -> Rect2:
	return Rect2(r.end.x - 74, r.position.y + 7, 64, 34)


func _plan_item(i: int) -> Rect2:
	return _plan_two("item", i, GhD.ITEMS.size())


## 탈것 줄의 설명 — 배수 다음에 벌이 · 명성 · 가족을 붙인다(값에서 만들어 손으로 적은 글과 어긋나지 않게)
func _ride_desc(rd: Dictionary) -> String:
	var s := GhD.effect_text(rd.mul)
	if rd.has("inc"):
		s += ", 벌이 %d냥 안팎" % int(rd.inc)
	if rd.has("fame"):
		s += ", 명성 +%d" % int(rd.fame)
	if rd.has("fam"):
		s += ", 가족의 정 %+d" % int(rd.fam)
	return s + ". " + String(rd.desc)


func _plan_ride(i: int) -> Rect2:
	return _plan_two("ride", i, GhD.RIDES.size())


## 가로면 두 단(앞 절반 · 뒤 절반), 세로면 한 단
func _plan_two(kind: String, i: int, n: int) -> Rect2:
	return _plan_split(kind, i, n)

# ==================== 도감 · 지난 인생 창 ====================
# 다른 네 게임의 공통 도감 창(UiBook)과 **쓰는 법이 같다**(사용자 결정 11-09 — 내용 · 한지 화풍은 강호 것, 손잡이는 통일):
# 처음 화면 위에 겹쳐 뜨는 같은 자리의 창 · 위 가운데 제목 · 오른쪽 위 "닫기" · 아래 "이전 / 다음" + 쪽 번호 · Esc 닫기 · ←/→ 쪽.
# 메뉴 하나에 창 하나(탭 없음): 지난 인생 / 인생 도감(출생 + 직업 쪽) / 칭호 도감 / 순위(명예의 전당).

# ---------- 시대 · 안내 ----------

func _era_note(me: GhLife) -> String:
	var e := me.world.era(me.birth_year + 8)
	if e == "난세":
		return "난세에 태어났다 (위험 · 무공의 길이 잦다)"
	if e == "태평성대":
		return "태평성대에 태어났다 (장사 · 글의 길이 넓다)"
	return ""


## 처음 하는 사람 안내 — 한 번 본 것은 다시 안 뜬다(GhSv.tips). 시간을 멈추지 않는다. 확인용 실행에서는 안 띄운다.
func _tip(id: String, text: String) -> void:
	if no_save or click_test or tour != "" or gh_auto:
		return
	if GhSv.tip(id):
		tip_text = text
		tip_t = 8.0


func _tips_check() -> void:
	if run == null:
		return
	var a := run.me.age
	if run.waiting():
		_tip("choice", "갈림길: 고른 쪽으로 심성과 진로가 기운다. 위의 '자동' 을 켜면 성향대로 대신 고른다.")
	elif a >= 6:
		_tip("plan", "여섯 살부터 왼쪽 아래 '방침' 으로 삶을 기울일 수 있다. 방침, 매년 하는 일, 지금 하기.")
	if a >= 10:
		_tip("peers", "오른쪽은 나와 이어진 사람들이다. 정이 깊을수록 그 사람 쪽으로 삶이 기운다. 동년배 탭에서 같은 해 태어난 이들도 볼 수 있다.")
	if a >= 13:
		_tip("study", "'방침' 창의 배움 탭에서 여러 해 공부해 자격을 따고 직업을 바꿀 수 있다.")
	if a >= 16:
		_tip("money", "돈이 모자라면 '지금 하기' 에서 전장에 신용으로 빌릴 수 있다. 이자는 해마다 1할이다.")


func _tip_rect() -> Rect2:
	var lr := _log_rect()
	var tl := GhArt.wrap(tip_text, lr.size.x - 60, 20.0)
	return Rect2(lr.position.x + 10, lr.position.y + 10, lr.size.x - 20, 30 + tl.size() * 28)


func _draw_tip() -> void:
	var r := _tip_rect()
	var a := clampf(tip_t, 0.0, 1.0)
	G2.panel(self, r, Color(GhD.INK, 0.9 * a), Color(GhD.GOLD, a), 2.0, 10)
	var tl := GhArt.wrap(tip_text, r.size.x - 40, 20.0)
	for i in tl.size():
		GhArt.text(self, r.position + Vector2(20, 14 + i * 28), tl[i], 20.0, Color(GhD.PAPER, a))
