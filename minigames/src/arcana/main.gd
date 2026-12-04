extends Node2D
## 아르카나 컬렉션 — 진입점(허브가 자식으로 연다). 화면 배치 · 입력 · 그리기.
##
## 규칙은 전부 [AcGame], 상대 수는 [AcAi] 에 있고 여기는 **보여 주고 클릭을 행동으로 바꾸기만** 합니다.
## 화면: 처음(TITLE) → 판(PLAY) → 결과 창(END, 판 위에 겹침) · 규칙(RULES).
## **자리 함수(`_*_rect`)를 그리기와 클릭이 같이 봅니다** — 키만 되고 마우스가 안 되는 화면을 만들지 않으려고.
## 가로(1280×720)는 왼쪽 단(위 상대 · 아래 내 수집판) · 가운데 판 · 오른쪽 자원과 행동,
## 세로(720×1280)는 위 상대 한 줄 → 영웅 → 판 → 자원 → 단추 → 맨 아래 내 수집판.
## **내가 모은 것이 보여야 합니다**(사용자 요청 11-08 — "맞고처럼 카드를 모으는 게 부각됐으면"). 산 성물은 판에서 내 수집판의
## 같은 색 더미로 날아가 겹쳐 쌓이고(`cfx`), 찾아온 영웅도 판에서 날아와 수집판 위에 앉습니다(`hfx`). 점수 숫자만 올리지 마세요.
##
## **화면 글자에 `·` `—` `×` `→` 를 쓰지 마세요**(Jua 에 없어 웹에서 네모).

enum Scr { TITLE, PLAY, RULES }

const AI_DELAY := 1.0          ## 상대가 두기 전 뜸(사람이 무엇을 했는지 보게)
const FLY_T := 0.45
const CARD_T := 0.65           ## 성물 · 영웅이 수집판으로 날아가는 시간
const APPEAR_T := 0.3          ## 빈자리에 새 성물이 펼쳐지는 시간(날아가는 동안은 빈자리)
const REVEAL_ME := 2.4         ## 내 영웅 등장 연출 길이(누르면 넘어감)
const REVEAL_AI := 1.5         ## 상대 영웅 등장 연출 길이

var scr := Scr.TITLE
var vs := Vector2(1280, 720)
var t := 0.0
var g: AcGame = null
var opp := 1
var sel_tok: Array = []        ## 고른 자원(가운데 토큰)
var sel := {}                  ## 고른 성물 {src: "row" · "deck" · "res", tier, idx}
var ai_t := 0.0
var fx: Array = []             ## 날아가는 토큰 {a, b, col, t}
var cfx: Array = []            ## 날아가는 성물 {card, a: Rect2, b: Rect2, t} — 도착 전에는 수집판에서 그 카드를 안 그린다
var hfx: Array = []            ## 날아가는 영웅 {hero, a: Rect2, b: Rect2, t}
var appear: Array = []         ## 판에 새로 깔리는 성물 {tier, idx, t}
var reveals: Array = []        ## 영웅 등장(카드 뽑기처럼 큰 화면) {hero, p, t} — 앞의 것부터 하나씩. 떠 있는 동안 판이 멈춘다
var pops: Array = []           ## 떠오르는 글 {p, txt, col, t}
var sparks: Array = []         ## 착지 불꽃 {p, v, t, life, col} — 성물 · 영웅이 수집판에 앉을 때, 토큰이 떨어질 때
var toast := ""
var toast_t := 0.0
var modal := ""                ## "" · "quit"
var end_open := false
var end_t := 0.0
var saved := false
var no_save := false
var mouse := Vector2(-999, -999)

# 확인용 실행
var shot_path := ""
var shot_at: Array = []
var _shot_i := 0
var ac_auto := false
var click_test := false
var _ct := 0.0
var _cs := 0
var ac_seed := -1
var book := UiBook.new()      ## 처음 화면의 도감 · 순위 창
var _pre: Array = []          ## 도감 첫 묶음(둘째와 합쳐 한 창으로 연다)
var rules := UiRules.new()    ## 규칙서 — 처음 화면 · 판의 [규칙] 단추, 저절로 띄우지 않는다(사용자 11-12 — 아는 사람에게 방해)
var ac_reveal := false        ## --ac-reveal: 시작하자마자 첫 영웅 조건을 채워 영웅 등장 연출을 본다(캡처용)

## 그리기 층(11-10 — 웹에서 판이 느렸다: 화면이 그대로여도 카드 장식 수십 겹을 매 프레임 새로 그려 프레임당 20ms).
## 판 화면은 셋으로 나눈다. 처음 · 규칙 화면은 예전처럼 이 노드 하나가 매 프레임 그린다.
##   아래(`_lay_under`, z -1): 배경 · 깜빡이는 강조 테(살 수 있는 카드 · 고른 카드) · 토큰 맥박 — 매 프레임, 가볍다
##   가운데(이 노드): 판 · 카드 · 수집판 · 상대 칸 · 자원 · 봉인 — **`_static_key()` 가 바뀔 때만** 다시 그린다
##   위(`_lay_top`): 숨 쉬는 영웅 · 단추(마우스에 반응) · 안내 글 · 날아가는 것 · 불꽃 · 창 · 규칙서 · 음량 — 매 프레임
## 그리기 함수는 `self` 대신 **`cv`(지금 그리는 층)** 에 그린다. 판에 새로 그리는 것을 넣을 때: 시간(`t`) · 마우스에 따라
## 바뀌면 위나 아래 층, 판 상태로만 정해지면 가운데 층 — 그리고 그 상태가 `_static_key()` 에 들어 있는지 볼 것(안 들어 있으면 안 바뀐다).
var cv: CanvasItem = self
var _lay_under: Node2D
var _lay_top: Node2D
var _skey := 0


func _exit_tree() -> void:
	Hub.set_full_canvas(false)


func _ready() -> void:
	Hub.set_full_canvas(true)   # 높이 720 을 전제로 한 배치 — 폰에서도 720 기준(Hub.full_canvas)
	_lay_under = Node2D.new()
	_lay_under.z_index = -1
	add_child(_lay_under)
	_lay_under.draw.connect(_draw_under)
	_lay_top = Node2D.new()
	add_child(_lay_top)
	_lay_top.draw.connect(_draw_over)
	Bgm.use("arcana")
	AcSnd.init(Hub.host(self))
	AcSv.load_()
	opp = AcSv.opp
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot_path = a.substr(7)
		elif a.begins_with("--shot-at="):
			for s in a.substr(10).split(","):
				shot_at.append(float(s))
		elif a == "--ac-auto":
			ac_auto = true
		elif a == "--ac-click-test":
			click_test = true
		elif a.begins_with("--ac-opp="):
			opp = clampi(int(a.substr(9)), 1, 3)
		elif a.begins_with("--ac-seed="):
			ac_seed = int(a.substr(10))
		elif a == "--ac-rules":   # 확인용 — 규칙서를 바로 연다(찍을 때마다 다음 쪽)
			_open_rules.call_deferred()
		elif a == "--ac-reveal":
			ac_reveal = true
		elif a.begins_with("--menu="):   # 확인용 — 처음 화면 N번 메뉴(도감 · 순위)를 바로 연다
			_menu.call_deferred(int(a.substr(7)))
	no_save = ac_auto or click_test or shot_path != "" or ac_reveal
	if ac_reveal:
		_start.call_deferred()
	if click_test and ac_seed < 0:
		ac_seed = 11
	if ac_auto:
		_start.call_deferred()


func _start() -> void:
	var ai := [ac_auto, true, true, true]
	g = AcGame.new(opp + 1, ac_seed, ai)
	scr = Scr.PLAY
	sel_tok = []
	sel = {}
	fx = []
	pops = []
	cfx = []
	hfx = []
	sparks = []
	appear = []
	end_open = false
	saved = false
	ai_t = 0.0
	toast = "내 차례부터 시작합니다" if not ac_auto else ""
	toast_t = 2.5
	if not no_save:
		AcSv.opp = opp
		AcSv.save_()
	AcSnd.play("chip")
	if ac_reveal:
		# 첫 영웅의 조건만큼 1단계 성물을 더미에서 꺼내 내 것으로 — 그리고 차례를 넘기면 영웅이 온다
		var h: Dictionary = g.heroes[0]
		for c in h.need:
			var left := int(h.need[c])
			for card in g.decks[0].duplicate():
				if left > 0 and int(card.col) == int(c):
					g.decks[0].erase(card)
					g.players[0].cards.append(card)
					left -= 1
		g.pass_turn()
		_after_action()


func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	# 상황 음악(11-09): 누군가 12점을 넘으면(끝이 보이면) 급박 변주
	var hot := false
	if scr == Scr.PLAY and g != null and not g.over:
		for i in g.n:
			hot = hot or g.points(i) >= 12
	Bgm.mood(hot)
	t += dt
	vs = get_viewport_rect().size
	toast_t = maxf(0.0, toast_t - dt)
	for f: Dictionary in fx:
		f.t += dt
		if f.t >= FLY_T:
			_spark(f.b, AcD.COL[int(f.col)], 5, 90.0)
	fx = fx.filter(func(f): return f.t < FLY_T)
	for s: Dictionary in sparks:
		s.t += dt
		s.v = s.v * (1.0 - dt * 3.0) + Vector2(0, 220.0) * dt
		s.p += s.v * dt
	sparks = sparks.filter(func(s): return s.t < s.life)
	for p: Dictionary in pops:
		p.t += dt
	pops = pops.filter(func(p): return p.t < 1.4)
	for arr: Array in [cfx, hfx, appear]:
		for f: Dictionary in arr:
			f.t += dt
	if not reveals.is_empty():
		var rv: Dictionary = reveals[0]
		var before := float(rv.t)
		rv.t += dt
		if before < 0.5 and float(rv.t) >= 0.5:
			AcSnd.play("hero")   # 뒤집히는 순간
		if float(rv.t) >= _reveal_dur(rv):
			_finish_reveal()
	for arr: Array in [cfx, hfx]:
		for f: Dictionary in arr:
			if f.t >= CARD_T:
				_spark(f.b.get_center(), Color8(255, 230, 150), 14, 240.0)
	cfx = cfx.filter(func(f): return f.t < CARD_T)
	hfx = hfx.filter(func(f): return f.t < CARD_T)
	appear = appear.filter(func(f): return f.t < APPEAR_T)
	if scr == Scr.PLAY and g != null:
		if not reveals.is_empty():
			pass   # 영웅 등장이 떠 있는 동안은 판이 멈춘다(상대도 안 둔다)
		elif g.over:
			if not end_open:
				end_t += dt
				if end_t > 1.2:
					_open_end()
		elif _ai_turn() and not rules.open:   # 규칙서를 읽는 동안 상대도 기다린다
			ai_t += dt
			if ai_t >= (0.25 if ac_auto else AI_DELAY):
				ai_t = 0.0
				AcAi.act(g)
				_after_action()
		elif g.cur == 0 and g.pending == "" and not g.can_act():
			# 사람이 할 수 있는 것이 없다 — 넘기기 단추를 보여 준다(그리기 쪽)
			pass
	if click_test:
		_click_test_step(dt)
	if shot_path != "" and _shot_i < shot_at.size() and t >= float(shot_at[_shot_i]):
		var path := shot_path
		if shot_at.size() > 1:
			path = shot_path.get_basename() + "_%d.png" % _shot_i
		get_viewport().get_texture().get_image().save_png(path)
		_shot_i += 1
		if rules.open and OS.get_cmdline_user_args().has("--ac-rules"):   # 확인용 — 찍을 때마다 다음 쪽
			rules.page = mini(rules.page + 1, rules.pages.size() - 1)
		if _shot_i >= shot_at.size() and not click_test:   # 클릭 검사는 자기가 끝낸다
			get_tree().quit()
	# 판 화면의 가운데 층은 판이 바뀔 때만(그리기 층 설명은 맨 위)
	if scr == Scr.PLAY and g != null:
		var k := _static_key()
		if k != _skey:
			_skey = k
			queue_redraw()
	else:
		_skey = 0
		queue_redraw()
	_lay_under.queue_redraw()
	_lay_top.queue_redraw()


## 판 화면의 가운데 층(카드 · 수집판 · 상대 칸 · 자원 · 봉인)을 정하는 것 전부. 이 값이 같으면 다시 그리지 않는다.
## 무엇이 날아가거나 깔리거나 영웅이 등장하는 동안은 매 프레임 다시 그린다(빈자리 · 크기가 바뀌는 카드).
func _static_key() -> int:
	var a := [vs, g.cur, g.over, g.pending, g.pend_n, g.round_no, g.last_round, g.bank]
	for h: Dictionary in g.heroes:
		a.append(h.id)
	for tr in 3:
		a.append(g.decks[tr].size())
		for c in g.rows[tr]:
			a.append(null if c == null else c.id)
	for p: Dictionary in g.players:
		a.append_array([p.tok, p.cards.size(), p.reserved.size(), p.heroes.size()])
	# 날아가는 것은 위 층이 그린다 — 가운데 층은 "무엇이 비어 있나"(날아가는 성물 · 영웅, 아직 다 안 깔린 칸)만 알면 된다
	a.append(_flying_ids().keys())
	for f: Dictionary in appear:
		a.append([f.tier, f.idx, float(f.t) < APPEAR_T])
	return a.hash()


func _ai_turn() -> bool:
	return g != null and not g.over and bool(g.players[g.cur].ai)


func _my_turn() -> bool:
	return g != null and not g.over and g.cur == 0 and not bool(g.players[0].ai) and modal == "" and not end_open \
			and reveals.is_empty()


func _reveal_dur(rv: Dictionary) -> float:
	return REVEAL_ME if int(rv.p) == 0 and not ac_auto else REVEAL_AI


## 영웅 등장 연출의 카드 자리 — 화면 가운데, 처음엔 작게 커지며 나온다.
func _reveal_rect(rv: Dictionary) -> Rect2:
	var h := minf(vs.y * 0.6, 430.0)   # 영웅 카드 비율(성물과 같음)
	var k := G2.out_back(clampf(float(rv.t) / 0.3, 0.0, 1.0))
	var sz := Vector2(h * 106.0 / 150.0, h) * lerpf(0.25, 1.0, k)
	return Rect2(vs * 0.5 + Vector2(0, -10) - sz * 0.5, sz)


## 등장을 마치고 그 사람 수집판으로 날려 보낸다.
func _finish_reveal() -> void:
	var rv: Dictionary = reveals.pop_front()
	var p: int = rv.p
	var j := 0
	var hs: Array = g.players[p].heroes
	for k in hs.size():
		if hs[k].id == rv.hero.id:
			j = k
	var hb := _hchip_rect(p, j)
	var full := rv.duplicate()
	full.t = 99.0
	hfx.append({hero = rv.hero, a = _reveal_rect(full), b = hb, t = 0.0})
	pops.append({p = hb.get_center() + Vector2(60, -10), txt = "%s +3점" % String(rv.hero.name), col = Color8(255, 200, 255), t = -0.3})


## 행동 하나가 끝난 뒤 — 소리 · 날아가는 토큰 · 떠오르는 글.
func _after_action() -> void:
	var l := g.last
	var p: int = l.get("p", 0)
	var pc := _player_rect(p).get_center()
	match String(l.get("kind", "")):
		"take":
			for k in l.cols.size():
				var c: int = l.cols[k]
				fx.append({a = _bank_rect(c).get_center(), b = _ptok_rect(p, c).get_center(), col = c, t = -k * 0.08})
			AcSnd.play("chip", 1.0 + randf() * 0.1)
		"buy":
			var pay: Array = l.pay
			var n := 0
			for c in 6:
				for j in int(pay[c]):
					fx.append({a = _ptok_rect(p, c).get_center(), b = _bank_rect(c).get_center(), col = c, t = -n * 0.05})
					n += 1
			# 성물이 판(또는 봉인 칸)에서 그 사람 수집판의 같은 색 더미로 날아간다
			var card: Dictionary = l.card
			var from := _card_rect(l.tier, l.idx) if l.src == "row" else (_res_rect(l.idx) if p == 0 else _resicon_rect(p))
			var k2 := int(g.bonus(p)[card.col]) - 1
			cfx.append({card = card, a = from, b = _stack_rect(p, card.col, k2), t = 0.0})
			if l.src == "row":
				appear.append({tier = l.tier, idx = l.idx, t = -FLY_T})
			if int(card.pts) > 0:
				pops.append({p = _stack_rect(p, card.col, k2).get_center() if p == 0 else pc, txt = "+%d점" % int(card.pts),
						col = Color8(255, 220, 110), t = -FLY_T * 0.6})
			AcSnd.play("buy")
		"reserve":
			if l.get("gold", false):
				fx.append({a = _bank_rect(AcD.GOLD).get_center(), b = _ptok_rect(p, AcD.GOLD).get_center(), col = AcD.GOLD, t = 0.0})
			var to := _res_rect(g.players[0].reserved.size() - 1) if p == 0 else _resicon_rect(p)
			cfx.append({card = l.card, a = _card_rect(l.tier, l.idx), b = to, t = 0.0, back = l.blind and p != 0})
			if not l.blind:
				appear.append({tier = l.tier, idx = l.idx, t = -FLY_T})
			AcSnd.play("seal")
	if l.has("hero"):
		# 카드 뽑기처럼 — 가운데 큰 화면에서 뒤집혀 나타난 뒤 수집판으로(_finish_reveal)
		reveals.append({hero = l.hero, p = p, t = 0.0})
		AcSnd.play("seal")
	if not g.events.is_empty():
		var e: Dictionary = g.events[-1]
		toast = "%s: %s" % [AcD.PLAYER_NAMES[int(e.p)], String(e.txt)]
		toast_t = 3.0
	sel_tok = []
	sel = {}
	if g.over:
		end_t = 0.0


func _open_end() -> void:
	end_open = true
	if not saved and not no_save and not bool(g.players[0].ai):
		AcSv.add(g)
	saved = true
	AcSnd.play("win" if g.winner == 0 else "lose")

# ==================== 자리 ====================


func wide() -> bool:
	return vs.x > vs.y


## 왼쪽 위 — 처음 화면은 "게임 선택", 판에서는 "나가기"(같은 자리 · `Hub.std_rect`).
func _back_btn() -> Rect2:
	return Hub.std_rect("hub", vs)


## 판에서 음량 창을 여는 단추 — 오른쪽 위 구석(다른 게임과 같은 구석). 바로 아래가 자원 토큰이라 표준 자리보다 조금 작고,
## 그 자리에 있던 "N라운드 · 누구 차례" 는 왼쪽에 두 줄로 비켰다(_draw_top).
func _vol_play_btn() -> Rect2:
	return Hub.std_rect("vol", vs)


func _vol_btn() -> Rect2:
	return Hub.std_rect("vol", vs)


## 규칙서 단추 — 처음 화면은 음량 왼쪽, 판에서는 "나가기" 오른쪽.
func _rules_btn() -> Rect2:
	if scr == Scr.TITLE:
		var v := Hub.std_rect("vol", vs)
		return Rect2(v.position.x - 150, v.position.y, 136, v.size.y)
	var b := _back_btn()
	return Hub.std_rect("rules", vs)


func _open_rules(first: bool = false) -> void:
	rules.show("arcana", "아르카나 컬렉션 규칙", AcRules.pages())
	if first and not no_save:
		AcSv.rules_seen = true
		AcSv.save_()


## 세로 화면에서 위쪽 상대 줄이 끝나는 곳(가로는 0).
func _players_end() -> float:
	return 0.0 if wide() else 196.0


const OPP_H := 64.0    ## 가로 화면의 상대 판 높이 — 두 줄짜리 얇은 띠(4인에서도 내 수집판이 제 크기로 들어가게, 사용자 지적 11-08)


## 플레이어 판. 0 = 나(큰 수집판), 1~ = 상대(작은 판).
## "영웅 전당" 이름표 — 상자 **왼쪽 바깥**(내 판과 상자 사이 틈)에 세로쓰기. 위 테두리에 걸치면 화면 꼭대기에서 잘리고(2인)
## 첫 영웅 카드를 덮었고(4인), 상자 안에 두면 영웅 다섯 장에 가려졌다(사용자 지적 11-09 — 셋 다 겪음). 틈이 좁은 세로 화면은 위 테두리.
func _hall_tag(hall: Rect2) -> void:
	var left := _player_rect(0).end.x + 3.0 if wide() else 0.0
	var w := hall.position.x - 3.0 - left
	if wide() and w >= 22.0:
		var tag := Rect2(left, hall.get_center().y - 54.0, w, 108.0)
		AcArt.frame(cv, tag, Color8(150, 40, 60), Color8(240, 200, 100), 1.5, 6)
		var ch := "영웅전당"
		for k in ch.length():
			G2.text_mid(cv, Vector2(tag.get_center().x, tag.position.y + 15.0 + k * 26.0), ch[k], 20, Color(1, 0.95, 0.85), 3)
		return
	var tg := Rect2(hall.position.x + 16, maxf(4.0, hall.position.y - 10), 112, 24)
	AcArt.frame(cv, tg, Color8(150, 40, 60), Color8(240, 200, 100), 1.5, 6)
	G2.text_mid(cv, tg.get_center(), "영웅 전당", 20, Color(1, 0.95, 0.85), 3)


func _player_rect(i: int) -> Rect2:
	var n := g.n if g != null else 2
	if wide():
		if i > 0:
			return Rect2(16, 72 + (i - 1) * (OPP_H + 6.0), 290, OPP_H)
		var y := 72.0 + (n - 1) * (OPP_H + 6.0)
		return Rect2(16, y, 290, vs.y - 12.0 - y)
	if i > 0:
		var w := (vs.x - 32.0 - (n - 2) * 8.0) / (n - 1)
		return Rect2(16 + (i - 1) * (w + 8.0), 70, w, 120)
	var top := _act_area().end.y + 8.0
	return Rect2(16, top, vs.x - 32.0, vs.y - 8.0 - top)


## 내 수집판에서 색 col 묶음의 k 번째 카드(0 = 맨 왼쪽). 상대는 그 색 묶음 표시 하나.
## **같은 색끼리 묶어 옆으로 반씩 겹칩니다**(사용자 요청 11-08 — "맞고처럼 카드의 절반만 보이게 같은 카드끼리 뭉쳐서").
## 묶음 다섯은 두 칸씩 세 줄(화염 · 물 / 숲 · 빛 / 그림자). 묶음이 칸보다 길어지면 겹침을 더 좁힌다.
func _stack_rect(i: int, col: int, k: int) -> Rect2:
	var pr := _player_rect(i)
	if i > 0:
		# 상대 띠 아랫줄 — 색마다 [성물 수 네모][토큰 동그라미]
		var cw := (pr.size.x - 16.0) / 6.0
		return Rect2(pr.position.x + 8.0 + cw * col + 2.0, pr.position.y + 35.0, 20, 22)
	var cell := _group_rect(col)
	var cs := _mini_size()
	var n := maxi(1, int(g.bonus(0)[col])) if g != null else 1
	var step := minf(cs.x * 0.5, (cell.size.x - 8.0 - cs.x) / maxf(1.0, n - 1.0))
	return Rect2(cell.position.x + 4.0 + k * step, cell.position.y + (cell.size.y - cs.y) * 0.5, cs.x, cs.y)


## 수집판 한 줄 높이 — 영웅 줄 하나 + 색 다섯 줄. 넉넉하면 여섯 줄, 모자라면(상대 셋) 영웅 줄 + 두 칸씩 세 줄.
func _row_h() -> float:
	var a := _collect_area()
	return a.size.y / 6.0 if a.size.y / 6.0 >= 56.0 else a.size.y / 4.0


## 수집판 축소 카드 크기 — 성물 · 영웅 같은 크기(판의 카드와 같은 비율 — 진짜 축소판).
func _mini_size() -> Vector2:
	var h := minf(_row_h() - 6.0, 76.0)
	return Vector2(h * 106.0 / 150.0, h)


## 내 수집판에서 영웅 줄 · 성물 줄들이 놓이는 칸 전체.
func _collect_area() -> Rect2:
	var pr := _player_rect(0)
	if wide():
		return Rect2(pr.position.x + 6, pr.position.y + 40, pr.size.x - 12, pr.size.y - 40 - 56)
	return Rect2(pr.position.x + 6, pr.position.y + 38, 320, pr.size.y - 38 - 52)


## 맨 위 영웅 줄 — 특별한 띠(금테)로 성물 줄과 가른다.
func _hero_row() -> Rect2:
	var a := _collect_area()
	return Rect2(a.position, Vector2(a.size.x, _row_h()))


## 색 col 묶음이 차지하는 칸. 여섯 줄 모드면 한 색 한 줄, 아니면 두 칸씩 세 줄.
func _group_rect(col: int) -> Rect2:
	var area := _stack_area()
	var rh := _row_h()
	if _collect_area().size.y / 6.0 >= 56.0:
		return Rect2(area.position.x, area.position.y + col * rh, area.size.x, rh)
	var cw := area.size.x / 2.0
	return Rect2(area.position.x + (col % 2) * cw, area.position.y + (col / 2) * rh, cw, rh)


## 내 수집판에서 색별 묶음이 놓이는 칸(영웅 줄 아래).
func _stack_area() -> Rect2:
	var a := _collect_area()
	var rh := _row_h()
	return Rect2(a.position.x, a.position.y + rh, a.size.x, a.size.y - rh)


## 찾아온 영웅 j 의 자리 — 내 것은 영웅 줄에 성물과 같은 크기로 나란히, 상대는 이름 옆 작은 세로 카드.
func _hchip_rect(i: int, j: int) -> Rect2:
	var pr := _player_rect(i)
	if i > 0:
		return Rect2(pr.position.x + 74 + j * 17.0, pr.position.y + 5, 14, 20)
	var hr := _hero_row()
	var cs := _mini_size()
	return Rect2(hr.position.x + 8 + j * (cs.x + 6.0), hr.position.y + (hr.size.y - cs.y) * 0.5, cs.x, cs.y)


func _center_x() -> Vector2:
	## 가로 화면 가운데 단의 [왼쪽, 폭]
	return Vector2(322, 668) if wide() else Vector2(0, vs.x)


## 성물 크기 — 영웅 카드도 같은 크기(가로 화면: 영웅 전당 한 줄 + 성물 세 줄이 화면 높이에 들어가게).
func _card_size() -> Vector2:
	return Vector2(112, 158) if wide() else Vector2(96, 136)


## 영웅 전당 — 판 상자 위, 따로 떨어진 금테 띠(영웅이 판 상자에 걸쳐 있으면 어색하다 — 사용자 지적 11-08).
func _hall_rect() -> Rect2:
	var t0 := _card_rect(2, -1)
	var x1 := _card_rect(0, 3).end.x
	var cs := _card_size()
	return Rect2(t0.position.x - 14, t0.position.y - 12 - 10 - (cs.y + 12), x1 - t0.position.x + 28, cs.y + 12)


## 판 위 영웅 k(영웅 전당 안, 성물과 같은 크기). `n` 은 그때 판에 있던 영웅 수(날아가는 연출이 빠지기 전 자리) — 생략하면 지금 수.
func _hero_rect(k: int, n: int = -1) -> Rect2:
	if n < 0:
		n = g.heroes.size()
	var cs := _card_size()
	var gap := 12.0
	var hall := _hall_rect()
	var x0 := hall.get_center().x - (n * cs.x + (n - 1) * gap) * 0.5
	return Rect2(x0 + k * (cs.x + gap), hall.position.y + 6, cs.x, cs.y)


## 성물 자리 — idx -1 은 더미. 위 줄이 전설(3단계), 아래 줄이 견습(1단계).
func _card_rect(tier: int, idx: int) -> Rect2:
	var cs := _card_size()
	var gap := 12.0
	var cx := _center_x()
	var x0 := cx.x + (cx.y - (5 * cs.x + 4 * gap)) * 0.5
	var y0 := (14.0 + cs.y + 12.0 + 10.0 + 12.0) if wide() else _players_end() + 6.0 + cs.y + 12.0 + 10.0 + 12.0
	return Rect2(x0 + (idx + 1) * (cs.x + gap), y0 + (2 - tier) * (cs.y + 12.0), cs.x, cs.y)


func _cards_end() -> float:
	return _card_rect(0, 0).end.y


func _bank_rect(c: int) -> Rect2:
	var r := 34.0
	var p: Vector2
	if wide():
		p = Vector2(1044 + (c % 3) * 88, 100 + (c / 3) * 80)
	else:
		p = Vector2(vs.x * 0.5 + (c - 2.5) * 112.0, _cards_end() + 46.0)
	return Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0)


## 행동 칸(고른 것 + 단추).
func _act_area() -> Rect2:
	if wide():
		return Rect2(1000, 222, 264, 156)
	return Rect2(16, _bank_rect(0).end.y + 10.0, vs.x - 32.0, 54)


## 행동 단추 k(가로 = 위에서 아래, 세로 = 왼쪽에서 오른쪽 한 줄).
func _act_btn(k: int) -> Rect2:
	var a := _act_area()
	if wide():
		return Rect2(a.position.x + k * 90.0, a.position.y + 46, 84, 50)
	return Rect2(a.position.x + k * 150.0, a.position.y + 1, 140, 52)


## 내가 봉인한 성물 k.
func _res_rect(k: int) -> Rect2:
	if wide():
		return Rect2(1000 + k * 90, 414, 84, 119)
	var pr := _player_rect(0)
	var h := pr.size.y - 66.0
	var w := minf(100.0, h / 1.42)
	return Rect2(pr.position.x + 344 + k * (w + 10.0), pr.position.y + 58, w, w * 1.42)


## 플레이어 판 안의 토큰 c(0~5) — 버리기 클릭 · 날아가는 토큰의 도착점.
func _ptok_rect(i: int, c: int) -> Rect2:
	var pr := _player_rect(i)
	if i > 0:
		var cw := (pr.size.x - 16.0) / 6.0
		var r := 10.0
		var x := pr.position.x + 8.0 + cw * c + (34.0 if c < AcD.N_COL else 14.0)
		return Rect2(Vector2(x, pr.position.y + 46.0) - Vector2(r, r), Vector2(r, r) * 2.0)
	var x0 := pr.position.x + 8.0
	var cw2 := (pr.size.x - 16.0) / 6.0 if wide() else 54.0
	var r2 := minf(20.0, cw2 * 0.42)
	return Rect2(Vector2(x0 + cw2 * (c + 0.5), pr.end.y - 27.0) - Vector2(r2, r2), Vector2(r2, r2) * 2.0)


## 상대 판의 봉인 표시(색별 더미 줄의 여섯째 칸).
func _resicon_rect(i: int) -> Rect2:
	var pr := _player_rect(i)
	return Rect2(pr.end.x - 78, pr.position.y + 5, 18, 22)


## 처음 화면 단추 — 0 시작(오른쪽 아래, 다섯 게임 같은 자리) · 1 규칙 보기(가운데).
func _title_btn(k: int) -> Rect2:
	if k == 0:
		return Hub.std_rect("start", vs)
	var w := 340.0
	var y0 := 290.0 if wide() else vs.y * 0.5 + 120.0
	return Rect2(_menu_x() - w * 0.5, y0, w, 66)


## 처음 화면 오른쪽 메뉴 줄의 가운데 x(다섯 게임 같은 틀 — 왼쪽 제목, 오른쪽 메뉴, 오른쪽 아래 시작).
func _menu_x() -> float:
	return vs.x * 0.72 if wide() else vs.x * 0.5


func _modal_btn(k: int) -> Rect2:
	var c := vs * 0.5
	return Rect2(c.x - 200 + k * 210, c.y + 30, 190, 60)


func _end_btn(k: int) -> Rect2:
	var c := vs * 0.5
	return Rect2(c.x - 200 + k * 210, c.y + 150, 190, 60)

# ==================== 입력 ====================


func _unhandled_input(ev: InputEvent) -> void:
	if Vol.open:
		Vol.handle(ev, vs)
		return
	if ev is InputEventMouseMotion:
		mouse = ev.position
		return
	var key := ev as InputEventKey
	if key != null and key.pressed and not key.echo:
		if rules.key(key.keycode):
			return
		if book.key(key.keycode):
			return
		match key.keycode:
			KEY_ESCAPE:
				_escape()
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				if scr == Scr.TITLE:
					_start()
				elif _my_turn() and not sel_tok.is_empty():
					_do_take()
		return
	var mb := ev as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		mouse = mb.position
		_click(mb.position)


func _escape() -> void:
	match scr:
		Scr.TITLE:
			Hub.leave(self)
		Scr.RULES:
			scr = Scr.TITLE
		Scr.PLAY:
			if modal != "":
				modal = ""
			elif not sel.is_empty() or not sel_tok.is_empty():
				sel = {}
				sel_tok = []
			else:
				modal = "quit"


## 처음 화면 메뉴(다섯 게임 같은 구조 — 모드 · 도감 · 도감 · 순위). 0 상대 수(누를 때마다 1 → 2 → 3) · 1 성물 도감 · 2 영웅 도감 · 3 순위.
func _menu(j: int) -> void:
	book.game = "arcana"
	match j:
		0:
			opp = opp % 3 + 1
			if not no_save:
				AcSv.opp = opp
				AcSv.save_()
		1:
			var items := []   # 규칙은 규칙서("규칙" 단추)에 있다 — 도감 한 칸에는 다 안 들어갔다
			for c: Dictionary in AcD.deck():
				var cc := c
				var cost := []
				for i in AcD.N_COL:
					if int(c.cost[i]) > 0:
						cost.append("%s %d" % [AcD.NAMES[i], int(c.cost[i])])
				items.append({name = String(c.name), desc = "%d점, %s 할인\n비용: %s" % [int(c.pts), AcD.NAMES[c.col], ", ".join(cost)],
						draw = func(ci, r, tt):
							var h: float = r.size.y * 0.96
							var w: float = h * 106.0 / 150.0
							AcArt.card(ci, Rect2(r.get_center() - Vector2(w, h) * 0.5, Vector2(w, h)), cc, 0, tt)})
			_pre = items   # 도감은 하나 — 둘째 묶음을 이어 붙여 한 창으로
			_menu(2)
		2:
			var items2 := []
			for h: Dictionary in AcD.HEROES:
				var hh := h
				var need := []
				var ks: Array = h.need.keys()
				ks.sort()
				for c in ks:
					need.append("%s %d장" % [AcD.NAMES[c], int(h.need[c])])
				items2.append({name = String(h.name), desc = "3점\n성물 %s" % ", ".join(need),
						draw = func(ci, r, tt):
							var hgt: float = r.size.y * 0.96
							var w2: float = hgt * 106.0 / 150.0
							AcArt.hero(ci, Rect2(r.get_center() - Vector2(w2, hgt) * 0.5, Vector2(w2, hgt)), hh, 0, tt)})
			book.show("도감", _pre + items2, "grid", 5, 2)
			_pre = []


func _click(p: Vector2) -> void:
	if rules.click(p, vs):
		return
	if book.click(p, vs):
		return
	if scr != Scr.RULES and _rules_btn().has_point(p) and modal == "" and not end_open and reveals.is_empty():
		AcSnd.play("tick")
		_open_rules()
		return
	match scr:
		Scr.TITLE:
			if _back_btn().has_point(p):
				Hub.leave(self)
				return
			if _vol_btn().has_point(p):
				Vol.open = true
				return
			for j in 2:
				if UiKit.menu_rect(vs, j).has_point(p):
					AcSnd.play("tick")
					_menu(j)
					return
			if _title_btn(0).has_point(p):
				_start()
		Scr.RULES:
			scr = Scr.TITLE
		Scr.PLAY:
			if _vol_play_btn().has_point(p) and modal == "" and not end_open:
				Vol.open = true
				return
			_click_play(p)


func _click_play(p: Vector2) -> void:
	if not reveals.is_empty():
		# 영웅 등장 — 뒤집힌 뒤에 누르면 바로 수집판으로
		if float(reveals[0].t) > 0.6:
			_finish_reveal()
		return
	if end_open:
		if _end_btn(0).has_point(p):
			_start()
		elif _end_btn(1).has_point(p):
			scr = Scr.TITLE
			g = null
		return
	if modal == "quit":
		if _modal_btn(0).has_point(p):
			modal = ""
			scr = Scr.TITLE
			g = null
		elif _modal_btn(1).has_point(p):
			modal = ""
		return
	if _back_btn().has_point(p):
		modal = "quit"
		return
	if not _my_turn():
		return
	# 넘친 토큰 버리기
	if g.pending == "discard":
		for c in 6:
			if _ptok_rect(0, c).grow(6).has_point(p) and g.discard(c):
				fx.append({a = _player_rect(0).get_center(), b = _bank_rect(c).get_center(), col = c, t = 0.0})
				AcSnd.play("tick")
				if g.pending == "":
					_after_action()
				return
		return
	if g.pending == "hero":
		for k in g.heroes.size():
			if k in g.pend_heroes and _hero_rect(k).has_point(p):
				g.pick_hero(k)
				_after_action()
				return
		return
	# 행동 단추
	for k in 3:
		if _act_btn(k).has_point(p) and _act_enabled(k):
			_act(k)
			return
	# 가운데 토큰
	for c in AcD.N_COL:
		if _bank_rect(c).grow(4).has_point(p):
			_toggle_tok(c)
			return
	# 성물 · 더미
	for tier in 3:
		for idx in range(-1, AcD.ROW_N):
			if _card_rect(tier, idx).has_point(p):
				if idx >= 0 and g.rows[tier][idx] == null:
					return
				sel = {src = "deck" if idx < 0 else "row", tier = tier, idx = idx}
				sel_tok = []
				AcSnd.play("tick")
				return
	for k in g.players[0].reserved.size():
		if _res_rect(k).has_point(p):
			sel = {src = "res", tier = -1, idx = k}
			sel_tok = []
			AcSnd.play("tick")
			return
	sel = {}
	sel_tok = []


func _toggle_tok(c: int) -> void:
	sel = {}
	if g.bank[c] <= 0:
		return
	if sel_tok.size() == 2 and sel_tok[0] == sel_tok[1]:
		sel_tok = [] if sel_tok[0] == c else [c]
	elif sel_tok == [c]:
		# 같은 것을 한 번 더 — 둘 가져오기(넷 이상 남았을 때)
		if int(g.bank[c]) >= AcD.TAKE2_MIN:
			sel_tok = [c, c]
		else:
			sel_tok = []
	elif c in sel_tok:
		sel_tok.erase(c)
	elif sel_tok.size() < 3:
		sel_tok.append(c)
	AcSnd.play("tick")


## 지금 보여 줄 단추들 [글, 할 수 있나].
func _acts() -> Array:
	if not _my_turn() or g.pending != "":
		return []
	if not sel_tok.is_empty():
		return [["가져오기", g.can_take(sel_tok)], ["취소", true]]
	if not sel.is_empty():
		var src: String = sel.src
		var buy_ok := src != "deck" and g.can_buy_at("res" if src == "res" else "row", sel.tier, sel.idx)
		var res_ok := src != "res" and g.can_reserve(sel.tier, sel.idx)
		if src == "res":
			return [["갖추기", buy_ok], ["취소", true]]
		if src == "deck":
			return [["봉인", res_ok], ["취소", true]]
		return [["갖추기", buy_ok], ["봉인", res_ok], ["취소", true]]
	if not g.can_act():
		return [["넘기기", true]]
	return []


func _act_enabled(k: int) -> bool:
	var a := _acts()
	return k < a.size() and bool(a[k][1])


func _act(k: int) -> void:
	var a := _acts()
	var label: String = a[k][0]
	match label:
		"가져오기":
			_do_take()
		"갖추기":
			if g.buy("res" if sel.src == "res" else "row", sel.tier, sel.idx):
				_after_action()
		"봉인":
			if g.reserve(sel.tier, sel.idx):
				_after_action()
		"넘기기":
			g.pass_turn()
			_after_action()
		_:
			sel = {}
			sel_tok = []


func _do_take() -> void:
	if g.take(sel_tok):
		_after_action()

# ==================== 그리기 ====================


func _draw() -> void:
	cv = self
	Hub.compact = scr == Scr.PLAY   # 판 화면은 아이콘 단추
	if scr == Scr.PLAY and g != null:
		_draw_play_static()   # 배경 · 강조 테는 아래 층, 영웅 · 단추 · 창은 위 층
		return
	_draw_bg()
	match scr:
		Scr.TITLE:
			_draw_title()
		Scr.RULES:
			_draw_rules()
	rules.draw(cv, vs, t)
	Vol.draw(cv, vs, t)


## 아래 층 — 판 화면에서만. 배경과 깜빡이는 강조(카드 테 · 버릴 토큰 · 고른 자원).
func _draw_under() -> void:
	if scr != Scr.PLAY or g == null:
		return
	cv = _lay_under
	_draw_bg()
	_draw_play_under()
	cv = self


## 위 층 — 판 화면에서만. 시간 · 마우스에 따라 바뀌는 것 전부와 창.
func _draw_over() -> void:
	if scr != Scr.PLAY or g == null:
		return
	cv = _lay_top
	Hub.compact = true
	_draw_play_over()
	rules.draw(cv, vs, t)
	Vol.draw(cv, vs, t)
	cv = self


func _draw_bg() -> void:
	# AI 배경 — 판은 위에서 본 보라 천 테이블(ac_bg_table), 처음 · 규칙 화면은 달빛 서고(ac_bg_title).
	# 정사각 그림을 화면을 덮게 가운데로 자르고, 카드 · 글이 묻히지 않게 어둡게 덮는다. 그림이 없으면 아래 그러데이션.
	var bg := AcArt.img("ac_bg_table" if scr == Scr.PLAY else "ac_bg_title")
	if bg != null:
		var ts := bg.get_size()
		var k := maxf(vs.x / ts.x, vs.y / ts.y)
		var src := Rect2((ts - vs / k) * 0.5, vs / k)
		cv.draw_texture_rect_region(bg, Rect2(Vector2.ZERO, vs), src)
		cv.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.03, 0.0, 0.08, 0.5 if scr == Scr.PLAY else 0.3))
		return
	var top := Color8(34, 20, 58)
	var bot := Color8(18, 30, 62)
	cv.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(vs.x, 0), vs, Vector2(0, vs.y)]),
			PackedColorArray([top, top, bot, bot]))
	for k in 40:
		var p := Vector2(fposmod(k * 197.3, vs.x), fposmod(k * 131.7 + k * k * 3.1, vs.y))
		var a := 0.15 + 0.15 * sin(t * (0.8 + (k % 5) * 0.3) + k)
		cv.draw_circle(p, 1.2 + (k % 3) * 0.6, Color(1, 1, 0.9, a))


## 단추 — 다섯 게임 같은 입체 단추(UiKit). 판의 행동 단추 · 결과 창 · 나가기 창 전부.
func _btn(r: Rect2, label: String, fill: Color, size: float = 28.0, on: bool = true) -> void:
	UiKit.plain(cv, r, label, fill, "arcana", t, on, size)


func _draw_title() -> void:
	# 왼쪽 — 제목 · 소개 · 자원 여섯 · 성물 세 장(다섯 게임 같은 틀)
	var lx := vs.x * 0.3 if wide() else vs.x * 0.5
	# 게임 이름 — 다섯 게임 같은 방식(UiKit.title). 자원 여섯은 소개 아래 한 줄
	var below := UiKit.title(cv, vs, "arcana", "아르카나 컬렉션", "자원으로 성물을 갖추고 영웅을 맞이합니다", t)
	for k in 6:
		AcArt.token(cv, Vector2(lx + (k - 2.5) * 66.0, below + 40.0), 22, k)   # 들썩이는 견본 카드 세 장은 뺐다(#26)
	# 오른쪽 메뉴 — 설정 하나 · 도감 하나(11-10 — 숫자를 맞추려 넣었던 둘째 도감 · 순위를 뺌)
	var labels := ["상대 수: %d명" % opp, "도감"]
	var fills := [Color8(214, 160, 60), Color8(80, 130, 190), Color8(150, 60, 90), Color8(110, 80, 170)]
	for j in 2:
		UiKit.menu(cv, UiKit.menu_rect(vs, j), labels[j], fills[j], "arcana", t)
	var key := str(opp)
	var rec := "상대 %d명: %d판 %d승" % [opp, int(AcSv.plays.get(key, 0)), int(AcSv.wins.get(key, 0))]
	if int(AcSv.plays.get(key, 0)) > 0:   # 한 판도 안 했으면 "0판 0승" 을 보이지 않는다(#37)
		UiKit.record_line(cv, vs, rec)
	UiKit.button(cv, vs, "start", "arcana", t)
	UiKit.button(cv, vs, "hub", "arcana", t)
	UiKit.button(cv, vs, "vol", "arcana", t)
	UiKit.plain(cv, _rules_btn(), "규칙", UiKit.theme("arcana").hub, "arcana", t, true, 24)
	book.draw(cv, vs, t)


const RULES := [
	"차례마다 셋 중 하나를 합니다.",
	"1. 자원 가져오기: 서로 다른 자원 셋, 또는 같은 자원 둘",
	"    (같은 자원 둘은 그 자원이 넷 이상 남았을 때만)",
	"2. 성물 갖추기: 비용을 내고 성물을 삽니다.",
	"    가진 성물은 그 자원을 하나씩 영원히 깎아 줍니다.",
	"3. 봉인: 성물 하나를 맡아 두고 별가루(만능 자원)를 받습니다.",
	"    셋까지 맡을 수 있고, 더미 맨 위의 것도 봉인할 수 있습니다.",
	"토큰은 열 개까지만 들 수 있고, 넘치면 돌려놓습니다.",
	"성물만으로 영웅의 조건을 채우면 영웅이 찾아옵니다(3점).",
	"누가 15점에 닿으면 그 라운드를 끝까지 돌고,",
	"점수가 가장 높은 사람이 이깁니다. 같으면 성물이 적은 쪽이 이깁니다.",
]


func _draw_rules() -> void:
	var w := minf(vs.x - 40.0, 1000.0)
	var h := 560.0 if wide() else 760.0
	var r := Rect2(vs.x * 0.5 - w * 0.5, vs.y * 0.5 - h * 0.5, w, h)
	AcArt.frame(cv, r, Color8(44, 32, 72), Color8(255, 220, 140), 4.0, 26)
	G2.text_mid(cv, Vector2(r.get_center().x, r.position.y + 46), "규칙", 44, Color8(255, 226, 150), 10)
	var size := 24.0 if wide() else 21.0
	var step := 40.0 if wide() else 52.0
	for k in RULES.size():
		var s: String = RULES[k]
		cv.draw_string(UiKit.font(), Vector2(r.position.x + 40, r.position.y + 110 + k * step), s,
				HORIZONTAL_ALIGNMENT_LEFT, w - 60, int(size), Color(1, 1, 1, 0.92))
	G2.text_mid(cv, Vector2(r.get_center().x, r.end.y - 30), "아무 데나 누르면 돌아갑니다", 22, Color(1, 1, 1, 0.55), 0)


## 판에 깔린 성물 한 장의 자리(새로 깔리는 중이면 커지는 크기) — 없거나 날아가는 중이면 빈 Rect2.
func _row_card_rect(tier: int, idx: int) -> Rect2:
	if g.rows[tier][idx] == null:
		return Rect2()
	var cr := _card_rect(tier, idx)
	var ap := _appear_k(tier, idx)
	if ap < 0.0:
		return Rect2()   # 산 성물이 날아가는 동안은 빈자리
	if ap < 1.0:
		var s := G2.out_back(ap)
		if s < 0.1:
			return Rect2()   # 막 깔리기 시작한 몇 프레임 — 몇 px 짜리 카드는 안 보이고, 모서리 도형이 찌그러져 삼각분할이 실패했다
		cr = Rect2(cr.get_center() - cr.size * s * 0.5, cr.size * s)
	return cr


## 판의 성물 강조 — 0 없음 · 1 살 수 있음 · 2 고른 것.
func _row_card_hl(tier: int, idx: int) -> int:
	if sel.get("src", "") == "row" and int(sel.tier) == tier and int(sel.idx) == idx:
		return 2
	if _my_turn() and g.can_buy(0, g.rows[tier][idx]):
		return 1
	return 0


## 가운데 층 — 판 상태로만 정해지는 것(`_static_key()` 가 바뀔 때만 불린다). 시간 `t` 를 쓰지 않는다.
func _draw_play_static() -> void:
	# 판 바탕
	var cs := _card_rect(2, -1)
	var table := Rect2(cs.position - Vector2(14, 12), Vector2(_card_rect(0, 3).end.x - cs.position.x + 28,
			_cards_end() - cs.position.y + 24))
	AcArt.frame(cv, table, Color(0, 0, 0, 0.25), Color(1, 1, 1, 0.12), 2.0, 22)
	# 영웅 전당 — 판 상자와 떨어진 금테 띠, 깊은 남보라 바탕(은은한 빛과 영웅은 위 층)
	var hall := _hall_rect()
	AcArt.frame(cv, hall, Color8(34, 22, 60, 235), Color8(240, 200, 100), 2.5, 20)
	AcArt.frame(cv, hall.grow(-5), Color(0, 0, 0, 0), Color(1, 0.86, 0.5, 0.35), 1.2, 16)
	_draw_me()
	for i in range(1, g.n):
		_draw_opp(i)
	_draw_heroes(1)   # 영웅 카드의 틀 · 조건(초상은 위 층)
	_hall_tag(hall)
	for tier in 3:
		AcArt.card_back(cv, _card_rect(tier, -1), tier, g.decks[tier].size(), 0, 0.0)
		for idx in AcD.ROW_N:
			if g.rows[tier][idx] != null and _appear_k(tier, idx) >= 1.0:   # 깔리는 중인 것은 위 층
				AcArt.card(cv, _card_rect(tier, idx), g.rows[tier][idx], 0, 0.0)
	_draw_bank()
	_draw_reserved()


## 판 위의 영웅 전부 — 전당의 영웅과 수집판 · 상대 칸의 영웅 조각(날아가는 중인 것은 빼고). part 는 `AcArt.hero` 와 같다.
func _draw_heroes(part: int) -> void:
	var me_b := g.bonus(0)
	for k in g.heroes.size():
		AcArt.hero(cv, _hero_rect(k), g.heroes[k], 0, t, me_b, part)
	var flying := _flying_ids()
	for i in g.n:
		var hs: Array = g.players[i].heroes
		for j in hs.size():
			if not flying.has("h_" + String(hs[j].id)):
				AcArt.hero(cv, _hchip_rect(i, j), hs[j], 0, t, [], part)


## 아래 층 — 카드 밑에 깔리는 깜빡이는 강조 테 · 토큰 맥박(가운데 층의 카드 · 토큰이 그 위에 덮인다).
func _draw_play_under() -> void:
	if g.pending == "hero" and g.cur == 0:   # 맞이할 영웅 고르기
		for k in g.heroes.size():
			if k in g.pend_heroes:
				AcArt.hl_frame(cv, _hero_rect(k), 2, t)
	for tier in 3:
		if sel.get("src", "") == "deck" and int(sel.get("tier", -9)) == tier and g.decks[tier].size() > 0:
			AcArt.hl_frame(cv, _card_rect(tier, -1), 2, t)
		for idx in AcD.ROW_N:
			var cr := _row_card_rect(tier, idx)
			if cr.has_area():
				AcArt.hl_frame(cv, cr, _row_card_hl(tier, idx), t)
	var res: Array = g.players[0].reserved
	for k in res.size():
		AcArt.hl_frame(cv, _res_rect(k), _res_hl(k), t)
	if g.pending == "discard" and g.cur == 0:   # 넘친 토큰 — 버릴 수 있는 것이 맥박친다
		for c in 6:
			if int(g.players[0].tok[c]) > 0:
				var tr := _ptok_rect(0, c)
				cv.draw_circle(tr.get_center(), tr.size.x * 0.5 + 6, Color(1, 0.4, 0.4, 0.5 + 0.3 * sin(t * 6.0)))
	for c in 6:   # 고른 자원
		if sel_tok.count(c) > 0:
			var r := _bank_rect(c)
			cv.draw_circle(r.get_center(), r.size.x * 0.5 + 7, Color(1, 0.85, 0.3, 0.7 + 0.3 * sin(t * 6.0)))


## 위 층 — 숨 쉬는 영웅 · 고른 자원 수 · 행동 칸 · 윗줄 · 날아가는 것 · 불꽃 · 글 · 창.
func _draw_play_over() -> void:
	var hall := _hall_rect()
	cv.draw_circle(hall.get_center(), hall.size.y * 0.55, Color(1, 0.85, 0.5, 0.05 + 0.02 * sin(t * 1.5)))
	_draw_heroes(2)   # 초상(숨쉬기) · 리본 · 점수 — 틀은 가운데 층
	for tier in 3:   # 살 수 있는 카드 — 카드 위에 테 · "구매" 꼬리표
		for idx in AcD.ROW_N:
			var cr := _row_card_rect(tier, idx)
			if cr.has_area() and _row_card_hl(tier, idx) == 1:
				AcArt.buy_mark(cv, cr, t)
	for k in g.players[0].reserved.size():
		if _res_hl(k) == 1:
			AcArt.buy_mark(cv, _res_rect(k), t)
	for c in 6:   # 고른 자원 수
		var picked := sel_tok.count(c)
		if picked > 0:
			var r := _bank_rect(c)
			G2.text_mid(cv, r.get_center() + Vector2(0, -r.size.y * 0.62), "+%d" % picked, 22, Color8(255, 230, 140), 5)
	for f: Dictionary in appear:   # 판에 새로 깔리며 커지는 성물
		var tier := int(f.tier)
		var idx := int(f.idx)
		var ap := _appear_k(tier, idx)
		if ap >= 0.0 and ap < 1.0 and g.rows[tier][idx] != null:
			var cr := _row_card_rect(tier, idx)
			if cr.has_area():
				AcArt.card(cv, cr, g.rows[tier][idx], 0, 0.0)
	_draw_actions()
	_draw_top()
	for f: Dictionary in fx:
		if f.t < 0.0:
			continue
		var k := G2.out_cubic(clampf(f.t / FLY_T, 0.0, 1.0))
		var p: Vector2 = f.a.lerp(f.b, k) + Vector2(0, -sin(k * PI) * 60.0)
		AcArt.token(cv, p, 18, f.col)
	# 날아가는 성물 · 영웅 — 판에서 수집판으로, 크기도 같이 줄며 살짝 위로 휜다
	for f: Dictionary in cfx:
		var r := _fly_rect(f)
		if f.get("back", false):
			AcArt.card_back(cv, r, int(f.card.tier), 1, 0, t)
		else:
			AcArt.card(cv, r, f.card, 0, t)
	for f: Dictionary in hfx:
		AcArt.hero(cv, _fly_rect(f), f.hero, 0, t)
	for s: Dictionary in sparks:
		var a := 1.0 - float(s.t) / float(s.life)
		cv.draw_circle(s.p, 2.0 + 1.5 * a, Color(s.col, a))
	for pp: Dictionary in pops:
		if pp.t < 0.0:
			continue
		var a := clampf(1.4 - pp.t, 0.0, 1.0)
		var at: Vector2 = pp.p + Vector2(0, -pp.t * 50.0)
		at.x = clampf(at.x, 130.0, vs.x - 130.0)   # 화면 가장자리에서 글이 잘리지 않게
		G2.text_mid(cv, at, pp.txt, 34, Color(pp.col, a), 8)
	if not reveals.is_empty():
		_draw_reveal(reveals[0])
	if modal == "quit":
		_draw_modal("그만두고 처음 화면으로 갈까요?", ["그만두기", "계속하기"])
	if end_open:
		_draw_end()


func _draw_top() -> void:
	UiKit.button(cv, vs, "hub", "arcana", t, "나가기")
	UiKit.button(cv, vs, "rules", "arcana", t)
	UiKit.button(cv, vs, "vol", "arcana", t)
	var who: String = AcD.PLAYER_NAMES[g.cur]
	var line := "%d라운드   %s 차례" % [g.round_no, "내" if g.cur == 0 else who]
	if g.last_round:
		line += "   마지막 라운드"
	var tx := _back_btn().end.x + 20.0
	if wide():
		# 두 줄 — 오른쪽 위 구석은 "음량" 단추가 쓴다
		cv.draw_string(UiKit.font(), Vector2(1000, 32), "마지막 라운드" if g.last_round else "%d라운드" % g.round_no, HORIZONTAL_ALIGNMENT_LEFT, 136, 20,
				Color8(255, 190, 140) if g.last_round else Color(1, 1, 1, 0.9))
		cv.draw_string(UiKit.font(), Vector2(1000, 56), "%s 차례" % ("내" if g.cur == 0 else who), HORIZONTAL_ALIGNMENT_LEFT, 136, 20, Color(1, 1, 1, 0.9))
		# 알림 줄 — 오른쪽 단 맨 아래(봉인 칸 밑). 판 아래에 두었다가 판을 키우려고 옮겼다
		var y := _res_rect(0).end.y + 34.0
		var nl := int((vs.y - y) / 26.0) + 1
		var lines := g.events.slice(maxi(0, g.events.size() - nl))
		for k in lines.size():
			var e: Dictionary = lines[k]
			var a := 0.4 + 0.6 * float(k + 1) / lines.size()
			var s := "%s: %s" % [AcD.PLAYER_NAMES[int(e.p)], String(e.txt)]
			cv.draw_string(UiKit.font(), Vector2(1002, y + k * 26.0), s, HORIZONTAL_ALIGNMENT_LEFT, 262, 20,
					Color(AcD.PLAYER_COL[int(e.p)], a))
	else:
		# 세로 — 윗줄 라운드 · 차례, 아랫줄 방금 일어난 일
		cv.draw_string(UiKit.font(), Vector2(tx, 32), line, HORIZONTAL_ALIGNMENT_LEFT, vs.x - tx - 16, 22, Color(1, 1, 1, 0.9))
		if toast_t > 0.0:
			cv.draw_string(UiKit.font(), Vector2(tx, 58), toast, HORIZONTAL_ALIGNMENT_LEFT, vs.x - tx - 16, 20,
					Color(1, 1, 1, minf(1.0, toast_t) * 0.8))
	# 지금 할 일 안내(내 차례)
	var hint := ""
	if _my_turn():
		match g.pending:
			"discard":
				hint = "토큰이 넘쳤습니다. %d개를 돌려놓습니다" % g.pend_n
			"hero":
				hint = "맞이할 영웅을 고릅니다"
			_:
				if sel.is_empty() and sel_tok.is_empty():
					var near := _near_hero()
					if near != "" and not wide():
						hint = near
	elif _ai_turn():
		hint = "%s 생각하는 중" % AcD.josa(String(AcD.PLAYER_NAMES[g.cur]), "이")
	if hint != "" and (wide() or _acts().is_empty()):
		# 가로 = 행동 칸 맨 위 줄, 세로 = 단추 줄(단추가 없을 때)
		var hp := Vector2(_act_area().get_center().x, _act_area().position.y + 20.0) if wide() \
				else _act_area().get_center()
		G2.text_mid(cv, hp, hint, 18 if wide() else 21, Color8(255, 230, 160), 5)


## 내게 가장 가까운 영웅 한 줄 — "도적까지 성물 2장"(모자란 성물 수가 가장 적은 영웅).
func _near_hero() -> String:
	var b := g.bonus(0)
	var best := ""
	var best_n := 99
	for h: Dictionary in g.heroes:
		var miss := 0
		for c in h.need:
			miss += maxi(0, int(h.need[c]) - int(b[c]))
		if miss < best_n:
			best_n = miss
			best = String(h.name)
	if best == "" or best_n > 6:
		return ""
	return "%s까지 성물 %d장" % [best, best_n]


## 영웅 등장(카드 뽑기) — 어둡게 깔고, 뒷면 카드가 커지며 나와(0~0.3초) 휙 뒤집히고(0.3~0.6초),
## 뒤로 빛살이 돌고 반짝이가 퍼지는 가운데 영웅이 숨 쉰다. 끝나면 `_finish_reveal` 이 수집판으로 날린다.
func _draw_reveal(rv: Dictionary) -> void:
	var rt := float(rv.t)
	var dur := _reveal_dur(rv)
	var fade := clampf(rt / 0.2, 0.0, 1.0) * clampf((dur - rt) / 0.25, 0.0, 1.0)
	cv.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.02, 0.0, 0.06, 0.62 * fade))
	var h: Dictionary = rv.hero
	var keys: Array = h.need.keys()
	keys.sort()
	var hc: Color = AcD.COL[keys[0]]
	var r := _reveal_rect(rv)
	var c := r.get_center()
	var shown := clampf((rt - 0.3) / 0.3, 0.0, 1.0)   # 뒤집힘 진행
	# 빛살 — 뒤집힌 뒤부터 천천히 돈다
	if shown > 0.0:
		var rays := 14
		var rad := r.size.x * 1.25
		for i in rays:
			var a0 := t * 0.35 + TAU * i / rays
			var a1 := a0 + TAU / rays * 0.5
			var col := Color(hc.lightened(0.4), 0.18 * shown * fade)
			cv.draw_colored_polygon(PackedVector2Array([c, c + Vector2(cos(a0), sin(a0)) * rad, c + Vector2(cos(a1), sin(a1)) * rad]), col)
		for k in 3:
			cv.draw_circle(c, r.size.x * (0.62 + k * 0.1), Color(hc.lightened(0.5), 0.07 * shown * fade))
		# 반짝이 — 가운데에서 바깥으로
		for i in 18:
			var a := TAU * i / 18.0 + i * 0.37
			var d := r.size.x * (0.35 + fposmod((rt - 0.3) * 0.6 + i * 0.13, 1.0) * 0.8)
			var p := c + Vector2(cos(a), sin(a)) * d
			var s := 3.0 + (i % 3) * 2.0
			var al := (1.0 - fposmod((rt - 0.3) * 0.6 + i * 0.13, 1.0)) * shown * fade
			cv.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s * 2), p + Vector2(s * 0.5, 0), p + Vector2(0, s * 2),
					p + Vector2(-s * 0.5, 0)]), Color(1, 0.95, 0.75, al))
	# 카드 — 0.3~0.6초 사이에 가로로 접혔다 펴지며 뒤집힌다(앞 절반은 뒷면, 뒤 절반은 앞면)
	var flip := absf(cos(shown * PI))
	var cr := Rect2(c.x - r.size.x * flip * 0.5, r.position.y, r.size.x * flip, r.size.y)
	if shown < 0.5:
		AcArt.frame(cv, cr, Color8(70, 52, 120), Color8(255, 220, 140), 4.0, 18)
		if cr.size.x > 20:
			AcArt.frame(cv, cr.grow(-12), Color8(100, 76, 160), Color(1, 1, 1, 0.4), 2.0, 12)
			var dc := cr.get_center()
			cv.draw_colored_polygon(PackedVector2Array([dc + Vector2(0, -40), dc + Vector2(28 * flip, 0), dc + Vector2(0, 40),
					dc + Vector2(-28 * flip, 0)]), Color(1, 0.9, 0.6, 0.85))
	elif cr.size.x > 4:
		AcArt.hero(cv, cr, h, 0, t)
	# 글 — 뒤집힌 뒤
	if shown >= 1.0:
		var who := int(rv.p)
		var head := "영웅이 찾아왔습니다" if who == 0 else "%s에게 영웅이 찾아갔습니다" % AcD.PLAYER_NAMES[who]
		var ta := fade
		G2.text_mid(cv, Vector2(c.x, r.position.y - 34), head, 40, Color(1, 0.9, 0.6, ta), 10)
		G2.text_mid(cv, Vector2(c.x, r.end.y + 34), "%s   +3점" % String(h.name), 34, Color(1, 1, 1, ta), 8)
		if who == 0:
			G2.text_mid(cv, Vector2(c.x, r.end.y + 72), "누르면 넘어갑니다", 20, Color(1, 1, 1, 0.5 * ta), 0)


## 날아가는 것의 지금 자리 — a 에서 b 로, 크기도 같이 바뀌며 가운데가 살짝 위로 휜다. t < 0 이면 아직 a.
func _fly_rect(f: Dictionary) -> Rect2:
	var k := G2.out_cubic(clampf(float(f.t) / CARD_T, 0.0, 1.0))
	var a: Rect2 = f.a
	var b: Rect2 = f.b
	var c := a.get_center().lerp(b.get_center(), k) + Vector2(0, -sin(k * PI) * 50.0)
	var s := a.size.lerp(b.size, k)
	return Rect2(c - s * 0.5, s)


func _spark(at: Vector2, col: Color, n: int, speed: float) -> void:
	for k in n:
		var a := randf() * TAU
		sparks.append({p = at, v = Vector2(cos(a), sin(a)) * speed * randf_range(0.4, 1.0) + Vector2(0, -speed * 0.4), t = 0.0,
				life = randf_range(0.35, 0.6), col = col.lerp(Color(1, 1, 1), randf() * 0.5)})


## 판의 (tier, idx) 자리에 새 성물이 펼쳐지는 정도 — 1 이상이면 다 펼쳐짐, 0 미만이면 아직 빈자리.
func _appear_k(tier: int, idx: int) -> float:
	for f: Dictionary in appear:
		if int(f.tier) == tier and int(f.idx) == idx:
			return float(f.t) / APPEAR_T
	return 1.0


## 날아가는 중이라 아직 수집판에 안 그릴 성물 · 영웅.
func _flying_ids() -> Dictionary:
	var d := {}
	for f: Dictionary in cfx:
		d[f.card.id] = true
	for f: Dictionary in hfx:
		d["h_" + String(f.hero.id)] = true
	for f: Dictionary in reveals:
		d["h_" + String(f.hero.id)] = true
	return d


## 내 수집판 — 이름 · 점수 · 찾아온 영웅 · **색별로 겹쳐 쌓은 성물** · 토큰.
func _draw_me() -> void:
	var pr := _player_rect(0)
	var pl: Dictionary = g.players[0]
	var pc: Color = AcD.PLAYER_COL[0]
	var on := g.cur == 0 and not g.over
	if on:
		AcArt.frame(cv, pr.grow(5), Color(pc, 0.55), Color(), 0.0, 20)
	AcArt.frame(cv, pr, Color8(40, 30, 66), pc.darkened(0.2) if on else Color(1, 1, 1, 0.2), 3.0, 18)
	cv.draw_string(UiKit.font(), pr.position + Vector2(14, 30), "나의 수집", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, pc)
	var px := pr.end.x - 40.0 if wide() else pr.position.x + 250.0
	# 점수 숫자 뒤에 "점"(앞에 두면 20px 로 키운 "토큰 n/10" 과 겹친다)
	G2.text_mid(cv, Vector2(px - 10, pr.position.y + 21), str(g.points(0)), 34, Color8(255, 220, 110), 7)
	cv.draw_string(UiKit.font(), Vector2(px + 12, pr.position.y + 30), "점", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.5))
	var flying := _flying_ids()
	# 영웅 줄 — 성물 줄과 갈리게 금테 띠(판의 영웅 전당과 같은 모양)
	var hr := _hero_row()
	var heroes: Array = pl.heroes
	if not heroes.is_empty():   # 영웅이 없으면 빈 띠와 "아직 없어요" 문구를 그리지 않는다(#10 · #19)
		AcArt.frame(cv, hr, Color8(34, 22, 60, 220), Color8(240, 200, 100, 200), 1.8, 10)
	# 영웅 조각(숨 쉰다)은 위 층(_draw_play_over)
	# 색별 묶음 — 옆으로 반씩 겹친다. 빈 색은 자리만(그 색 상징을 흐리게)
	var by := [[], [], [], [], []]
	for c: Dictionary in pl.cards:
		by[c.col].append(c)
	for col in AcD.N_COL:
		var cards: Array = by[col]
		var shown := []
		for c: Dictionary in cards:
			if not flying.has(c.id):
				shown.append(c)
		if shown.is_empty():
			var r0 := _stack_rect(0, col, 0)
			AcArt.gem(cv, r0.get_center(), r0.size.x * 0.24, col, 0.3)   # 빈 색은 상징만 흐리게(빈 상자 줄을 뺐다, #10)
			continue
		for k in shown.size():
			AcArt.card(cv, _stack_rect(0, col, k), shown[k], 0, 0.0)
		# 장수 배지 — 묶음 오른쪽 **바깥**, 세로 가운데. 카드 위(오른쪽 위)에 두면 그 카드의 자원 보석 홈을 가려 헷갈렸다(사용자 지적 11-09)
		var last := _stack_rect(0, col, shown.size() - 1)
		var bp := Vector2(last.end.x + 16, last.get_center().y)
		cv.draw_circle(bp, 13, P.INK)
		cv.draw_arc(bp, 13, 0, TAU, 24, Color8(240, 196, 96), 1.5, true)
		G2.text_mid(cv, bp, str(shown.size()), 20, Color(1, 1, 1), 0.0)
	# 토큰(버릴 것의 맥박은 아래 층)
	for c in 6:
		var tr := _ptok_rect(0, c)
		AcArt.token_num(cv, tr.get_center(), tr.size.x * 0.5, c, int(pl.tok[c]))
	var tl := "토큰 %d/10" % g.tokens(0)
	if wide():
		# 머리줄 가운데(이름과 점수 사이)
		cv.draw_string(UiKit.font(), Vector2(pr.position.x + 128, pr.position.y + 29), tl, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.5))
	else:
		cv.draw_string(UiKit.font(), Vector2(_ptok_rect(0, 5).end.x + 10, pr.end.y - 20), tl, HORIZONTAL_ALIGNMENT_LEFT, -1, 20,
				Color(1, 1, 1, 0.5))


## 상대 띠(두 줄) — 윗줄: 이름 · 찾아온 영웅 · 봉인 수 · 점수 / 아랫줄: 색마다 [성물 수 네모][토큰 수 동그라미] + 별가루.
func _draw_opp(i: int) -> void:
	var pr := _player_rect(i)
	var pl: Dictionary = g.players[i]
	var pc: Color = AcD.PLAYER_COL[i]
	var on := g.cur == i and not g.over
	if on:
		AcArt.frame(cv, pr.grow(3), Color(pc, 0.55), Color(), 0.0, 14)
	AcArt.frame(cv, pr, Color8(40, 30, 66), pc.darkened(0.2) if on else Color(1, 1, 1, 0.2), 2.0, 12)
	cv.draw_string(UiKit.font(), pr.position + Vector2(10, 24), String(AcD.PLAYER_NAMES[i]), HORIZONTAL_ALIGNMENT_LEFT, 80, 20, pc)
	G2.text_mid(cv, Vector2(pr.end.x - 24, pr.position.y + 17), str(g.points(i)), 26, Color8(255, 220, 110), 6)
	var b := g.bonus(i)   # 영웅 조각은 위 층
	for col in AcD.N_COL:
		var n := int(b[col])
		for f: Dictionary in cfx:
			if f.card.col == col and f.b == _stack_rect(i, col, 0):
				n -= 1   # 날아오는 중인 것은 도착하면 센다
		var sr := _stack_rect(i, col, 0)
		AcArt.frame(cv, sr, AcD.COL[col] if n > 0 else Color(AcD.COL[col], 0.18), AcD.edge(col), 1.5, 4)
		if n > 0:
			G2.text_mid(cv, sr.get_center(), str(n), 16, AcD.INK_ON[col], 0.0)
	# 봉인 수 — 카드 뒷면 하나 + 숫자(없으면 그리지 않음)
	var rr := _resicon_rect(i)
	var nres: int = pl.reserved.size()
	if nres > 0:
		AcArt.frame(cv, rr, Color8(110, 90, 170), Color(1, 1, 1, 0.6), 1.5, 4)
		G2.text_mid(cv, rr.get_center(), str(nres), 15, Color(1, 1, 1), 3)
	for c in 6:
		var tr := _ptok_rect(i, c)
		AcArt.token_num(cv, tr.get_center(), tr.size.x * 0.5, c, int(pl.tok[c]))


func _draw_bank() -> void:
	for c in 6:
		var r := _bank_rect(c)
		var n: int = g.bank[c]
		AcArt.token(cv, r.get_center(), r.size.x * 0.5, c, n, n == 0)   # 고른 것의 맥박은 아래 층, "+n" 은 위 층


func _draw_actions() -> void:
	var a := _act_area()
	var acts := _acts()
	if wide():
		# 작은 행동 칸 — 윗줄 안내(또는 고른 것에 대한 한 줄) · 단추 한 줄 · 아랫줄 가까운 영웅.
		# 예전엔 고른 성물 미리 보기와 사용법 세 줄로 칸이 컸는데 "이 칸을 줄이고 다른 칸을 늘리고 싶다"(11-08) — 고른 성물은 판에서 금테로 보인다.
		AcArt.frame(cv, a, Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.12), 2.0, 14)
		if not sel.is_empty():
			_sel_note(Vector2(a.get_center().x, a.position.y + 22))
		elif not sel_tok.is_empty():
			var names := []
			for c in sel_tok:
				names.append(AcD.NAMES[c])
			G2.text_mid(cv, Vector2(a.get_center().x, a.position.y + 22), "가져올 자원: %s" % " ".join(names), 20,
					Color8(255, 230, 160), 4)
		if _my_turn() and g.pending == "":
			var near := _near_hero()
			if near != "":
				G2.text_mid(cv, Vector2(a.get_center().x, a.end.y - 22), "가까운 영웅: %s" % near, 20, Color8(255, 200, 255), 4)
	elif not sel.is_empty():
		# 세로 — 단추 줄 오른쪽 남는 칸
		var bx := a.position.x + acts.size() * 150.0
		_sel_note(Vector2((bx + a.end.x) * 0.5, a.get_center().y))
	for k in acts.size():
		# 강조는 하나(첫 단추) — 초록 · 파랑 · 보라 · 회색으로 갈랐던 것을 줄였다(#28)
		var col: Color = UiKit.theme("arcana").start if k == 0 and String(acts[k][0]) != "취소" else Color8(58, 44, 92)
		_btn(_act_btn(k), String(acts[k][0]), col, 21 if wide() else 26, bool(acts[k][1]))


## 고른 성물에 대한 한 줄(못 사면 왜인지).
func _sel_note(p: Vector2) -> void:
	var c = _sel_card()
	var s := ""
	if sel.src == "deck":
		s = "더미 맨 위를 봉인" if g.can_reserve(sel.tier, -1) else "봉인은 셋까지"
	elif c != null:
		if g.can_buy(0, c):
			var pay := g.pay_for(0, c)
			var sum := 0
			for v in pay:
				sum += int(v)
			s = "토큰 %d개로 갖춥니다" % sum if sum > 0 else "값 없이 갖춥니다"
		else:
			var sh := g.short(0, c)
			var miss := 0
			for v in sh:
				miss += int(v)
			s = "자원 %d개가 모자랍니다" % maxi(1, miss - int(g.players[0].tok[AcD.GOLD]))
	G2.text_mid(cv, p, s, 20, Color8(255, 230, 160), 4)


func _sel_card():
	if sel.is_empty():
		return null
	if sel.src == "res":
		var res: Array = g.players[0].reserved
		return res[sel.idx] if int(sel.idx) < res.size() else null
	if sel.src == "row":
		return g.rows[sel.tier][sel.idx]
	return null


func _draw_reserved() -> void:
	var res: Array = g.players[0].reserved
	if wide() and not res.is_empty():
		cv.draw_string(UiKit.font(), Vector2(1002, 404), "봉인한 성물", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.6))
	for k in mini(AcD.RESERVE_MAX, res.size()):
		AcArt.card(cv, _res_rect(k), res[k], 0, 0.0)   # 강조 테는 아래 층(_res_hl)
		# 빈 봉인 칸 셋을 줄지어 그리지 않는다(#10) — 봉인하면 그 자리에 놓인다


## 봉인한 성물의 강조 — 0 없음 · 1 살 수 있음 · 2 고른 것.
func _res_hl(k: int) -> int:
	if sel.get("src", "") == "res" and int(sel.idx) == k:
		return 2
	if _my_turn() and g.can_buy(0, g.players[0].reserved[k]):
		return 1
	return 0


func _draw_modal(q: String, labels: Array) -> void:
	cv.draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.55))
	var c := vs * 0.5
	var r := Rect2(c.x - 250, c.y - 90, 500, 200)
	AcArt.frame(cv, r, Color8(44, 32, 72), Color8(255, 220, 140), 4.0, 22)
	G2.text_mid(cv, Vector2(c.x, c.y - 30), q, 26, Color(1, 1, 1), 5)
	for k in labels.size():
		_btn(_modal_btn(k), String(labels[k]), Color8(58, 44, 92) if k == 0 else UiKit.theme("arcana").start, 26)


func _draw_end() -> void:
	cv.draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.6))
	var c := vs * 0.5
	var w := minf(vs.x - 40.0, 620.0)
	var r := Rect2(c.x - w * 0.5, c.y - 250, w, 480)
	AcArt.frame(cv, r, Color8(44, 32, 72), Color8(255, 220, 140), 4.0, 26)
	var win := g.winner == 0 and not bool(g.players[0].ai)
	var title := "승리" if win else "%s 이겼습니다" % AcD.josa(String(AcD.PLAYER_NAMES[g.winner]), "이")
	G2.text_mid(cv, Vector2(c.x, r.position.y + 54), title, 52, Color8(255, 226, 150) if win else Color(1, 1, 1), 12)
	G2.text_mid(cv, Vector2(c.x, r.position.y + 104), "%d라운드" % g.round_no, 22, Color(1, 1, 1, 0.6), 0)
	var order := g.rank()
	for k in order.size():
		var i: int = order[k]
		var y := r.position.y + 160 + k * 60
		var row := Rect2(r.position.x + 30, y - 24, w - 60, 50)
		AcArt.frame(cv, row, Color(AcD.PLAYER_COL[i], 0.18), Color(), 0.0, 12)
		cv.draw_string(UiKit.font(), Vector2(row.position.x + 16, y + 9), "%d위  %s" % [k + 1, AcD.PLAYER_NAMES[i]],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 26, AcD.PLAYER_COL[i])
		var info := "%d점   성물 %d   영웅 %d" % [g.points(i), g.players[i].cards.size(), g.players[i].heroes.size()]
		# 오른쪽 맞춤 — 위치는 상자의 왼쪽 끝(상자 폭 bw)
		var bw := w - 260.0
		cv.draw_string(UiKit.font(), Vector2(row.end.x - 16 - bw, y + 9), info, HORIZONTAL_ALIGNMENT_RIGHT, bw, 22, Color(1, 1, 1, 0.85))
	_btn(_end_btn(0), "다시 하기", UiKit.theme("arcana").start, 26)
	_btn(_end_btn(1), "처음으로", Color8(58, 44, 92), 26)

# ==================== 확인용 ====================


## `--ac-click-test` — 처음 → 시작 → 자원 셋 고르기 → 가져오기 → (상대 차례) → 성물 고르기 → 봉인 → 나가기 를
## **진짜 마우스 이벤트**로. 실패하면 종료 코드 1.
func _click_test_step(dt: float) -> void:
	_ct += dt
	if _ct < 0.3:
		return
	_ct = 0.0
	var steps := [
		[func(): _press(_title_btn(0).get_center()), func(): return scr == Scr.PLAY, "시작"],
		[func(): _press(_bank_rect(0).get_center()), func(): return sel_tok == [0], "자원 하나 고르기"],
		[func(): _press(_bank_rect(1).get_center()), func(): return sel_tok.size() == 2, "자원 둘"],
		[func(): _press(_bank_rect(2).get_center()), func(): return sel_tok.size() == 3, "자원 셋"],
		[func(): _press(_act_btn(0).get_center()), func(): return g.tokens(0) == 3, "가져오기"],
		[func(): pass, func(): return _my_turn(), "상대 차례 지나가기"],
		[func(): _press(_card_rect(1, 0).get_center()), func(): return sel.get("src", "") == "row", "성물 고르기"],
		[func(): _press(_act_btn(1).get_center()), func(): return g.players[0].reserved.size() == 1, "봉인"],
		[func(): pass, func(): return _my_turn(), "상대 차례 지나가기 2"],
		[func(): _press(_res_rect(0).get_center()), func(): return sel.get("src", "") == "res", "봉인한 성물 고르기"],
		[func(): _press(_back_btn().get_center()), func(): return modal == "quit", "나가기 창"],
		[func(): _press(_modal_btn(0).get_center()), func(): return scr == Scr.TITLE, "그만두기"],
	]
	var i := _cs / 2
	if i >= steps.size():
		print("AC CLICK TEST OK")
		get_tree().quit(0)
		return
	if _cs % 2 == 0:
		steps[i][0].call()
		_cs += 1
		_wait = 0.0
		return
	if steps[i][1].call():
		_cs += 1
		return
	# 조건이 바로 안 맞으면 조금 기다린다 — 상대 차례는 길게(상대마다 AI_DELAY)
	_wait += 0.3
	if _wait < (12.0 if String(steps[i][2]).begins_with("상대") else 1.2):
		return
	printerr("AC CLICK TEST FAIL: %s" % steps[i][2])
	get_tree().quit(1)


var _wait := 0.0


func _press(p: Vector2) -> void:
	var xf := get_viewport().get_final_transform()
	var wp := xf * p
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = wp
		e.global_position = wp
		Input.parse_input_event(e)
