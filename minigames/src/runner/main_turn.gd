extends "res://src/runner/main_layout.gd"
## 월드 러너 턴 층: 시작 화면 · 진행 · 주사위 · 이동 · 돈 · 칸 처리 · 황금열쇠 · 우주여행 · 결과.

const FS_SMALL := 22.0
const FS_BODY := 26.0
const FS_SUB := 30.0
var gen := 0                ## 판 번호 — `_reset` 이 올린다

# 주사위
var die1 := 1
var die2 := 1
var die_rot1 := 0.0
var die_rot2 := 0.0
var die_scale := 1.0
var dice_visible := false
var dice_rolling := false
var dice_rolled := false
var prompt := ""

# 시작 화면
var setup_count := 4
var setup_ai := [false, true, true, true]
var setup_open := false     ## 처음 화면 "플레이어 설정" 창이 떠 있나(인원 · 사람/AI 는 이 창 안)
var book := UiBook.new()    ## (쓰지 않음 — 도감 · 순위 메뉴를 뺐다)
var rules := UiRules.new()  ## 규칙서 — 처음 화면의 [규칙] 단추

var quit_ask := false       ## "그만둘까요?" 창
var all_lm := false        ## --runner-all-lm: 모든 도시에 랜드마크, 주인은 돌아가며(캡처용 — 그림 확인)


# ==================== 시작 화면 ====================


func _build_setup() -> void:
	setup_btns = []
	var start := _btn("게임 시작", "", Color8(34, 197, 94), true, 0, null)
	start.act = _begin
	setup_btns.append(start)
	var minus := _btn("-", "", WrD.PANEL_HI, false, 0, null)
	minus.act = func(): setup_count = maxi(2, setup_count - 1)
	setup_btns.append(minus)
	var plus := _btn("+", "", WrD.PANEL_HI, false, 0, null)
	plus.act = func(): setup_count = mini(4, setup_count + 1)
	setup_btns.append(plus)
	for i in 4:
		var k := i
		var b := _btn("", "", WrD.PANEL_HI, false, 0, null)
		b.act = func(): setup_ai[k] = not setup_ai[k]
		setup_btns.append(b)
	var hub := _btn("게임 선택", "", WrD.PANEL_HI, false, 0, null)
	hub.act = func(): Hub.leave(self)
	setup_btns.append(hub)
	var vol := _btn("설정", "", WrD.PANEL_HI, false, 0, null)
	vol.act = func(): Vol.open = true
	setup_btns.append(vol)
	# 9~12 처음 화면 메뉴(다섯 게임 같은 구조 — 모드 · 도감 · 도감 · 순위), 13 플레이어 설정 창의 "닫기"
	var labels := ["플레이어 설정", "도시 도감", "황금열쇠 도감", "순위"]
	for j in 4:
		var mj := j
		var mb := _btn(labels[j], "", MENU_COL[j], false, 0, null)
		mb.act = func(): _menu(mj)
		setup_btns.append(mb)
	var done := _btn("닫기", "", Color8(34, 197, 94), false, 0, null)
	done.act = func(): setup_open = false
	setup_btns.append(done)


const MENU_COL := [Color8(60, 120, 210), Color8(40, 160, 130), Color8(214, 160, 40), Color8(130, 90, 200)]
## 처음 화면 메뉴 j — 0 플레이어 설정(창) · 1 도시 도감 · 2 황금열쇠 도감 · 3 순위.
func _menu(j: int) -> void:
	book.game = "runner"
	match j:
		0:
			setup_open = true


## 황금열쇠 도감 그림 — 금빛 열쇠.
func _key_icon(ci: CanvasItem, r: Rect2, tt: float) -> void:
	var c := r.get_center()
	var s := minf(r.size.x, r.size.y) * 0.3
	var gold := WrD.GOLD
	ci.draw_arc(c + Vector2(-s * 0.7, 0), s * 0.5, 0, TAU, 24, gold, s * 0.24, true)
	ci.draw_rect(Rect2(c + Vector2(-s * 0.25, -s * 0.12), Vector2(s * 1.5, s * 0.24)), gold)
	ci.draw_rect(Rect2(c + Vector2(s * 0.85, 0), Vector2(s * 0.18, s * 0.4)), gold)
	ci.draw_rect(Rect2(c + Vector2(s * 0.5, 0), Vector2(s * 0.18, s * 0.3)), gold)
	ci.draw_circle(c + Vector2(-s * 0.7, 0), s * 0.18, WrD.RED)
	ci.draw_circle(c + Vector2(-s * 0.95, -s * 0.35), s * 0.08 + sin(tt * 3.0) * s * 0.03, Color(1, 1, 1, 0.8))


## 플레이어 설정 창은 화면 가운데에 겹쳐 뜬다(처음 화면 오른쪽은 메뉴 줄).
func _setup_panel_x() -> float:
	return vs.x * 0.5


func _setup_top() -> float:
	return 170.0 if wide() else vs.y * 0.34


func _layout_setup() -> void:
	var cw := minf(600.0, vs.x - 60.0)
	if wide():
		cw = minf(560.0, vs.x * 0.5 - 60.0)
	var cx := _setup_panel_x()
	var top := _setup_top()
	var on := setup_open
	setup_btns[1].rect = Rect2(cx + cw / 2 - 150, top - 66, 60, 50) if on else Rect2()
	setup_btns[2].rect = Rect2(cx + cw / 2 - 80, top - 66, 60, 50) if on else Rect2()
	for i in 4:
		var b: Dictionary = setup_btns[3 + i]
		b.enabled = i < setup_count
		b.label = "AI" if setup_ai[i] else "사람"
		b.col = Color8(99, 102, 241) if setup_ai[i] else Color8(34, 197, 94)
		b.rect = Rect2(cx + cw / 2 - 140, top + i * 92 + 14, 120, 58) if on else Rect2()
	# 시작 · 게임 선택 · 음량 — 다섯 게임 같은 자리(오른쪽 아래 · 왼쪽 위 · 오른쪽 위, `Hub.std_rect`). 설정 창이 떠 있으면 막는다
	setup_btns[0].rect = Hub.std_rect("start", vs) if not on else Rect2()
	setup_btns[7].rect = Hub.std_rect("hub", vs) if not on else Rect2()
	setup_btns[8].rect = Hub.std_rect("vol", vs) if not on else Rect2()
	for j in 4:
		setup_btns[9 + j].rect = UiKit.menu_rect(vs, j) if not on and not book.open and not rules.open and j == 0 else Rect2()   # 메뉴는 플레이어 설정 하나(도감 둘 · 순위를 뺌, 11-10)
	setup_btns[13].rect = Rect2(cx - 90, top + 4 * 92 + 22, 180, 54) if on else Rect2()

func _reset() -> void:
	gen += 1
	anims.clear()
	buttons = []
	modal = null
	picking = false
	pick_waiter = null
	quit_ask = false
	fx.clear()
	banner_t = 0.0
	dice_visible = false
	dice_rolled = false
	prompt = ""
	info_cell = -1
	zoom_full = true
	user_zoom = 0.0
	free_view = false
	drag_on = false
	ui_fx.clear()


func _begin() -> void:
	_reset()
	var ps: Array = []
	for i in setup_count:
		ps.append(WrGame.Player.new(i, WrD.PLAYER_NAMES[i] + (" (AI)" if setup_ai[i] else ""),
				WrD.PLAYER_COLORS[i], setup_ai[i]))
	g = WrGame.new(ps)
	scr = Scr.PLAY
	if all_lm:
		var k := 0
		for c in g.cells:
			if c.type == WrD.T.CITY:
				c.owner = k % ps.size()
				c.level = WrD.MAX_LEVEL
				k += 1
	over_btns = []
	g.add_log("게임 시작. 각자 %s 으로 출발합니다." % WrD.won(WrD.START_CASH), WrD.GOLD)
	var dbl := g.double_toll_cells()
	if not dbl.is_empty():
		g.add_log("이번 게임의 통행료 2배 지역: " + ", ".join(PackedStringArray(dbl.map(func(c): return c.name))), WrD.BAD)
	_run_game()


func _to_setup() -> void:
	_reset()
	g = null
	scr = Scr.SETUP
	intro_t = 0.0
	_build_setup()

# ==================== 진행 ====================


func _run_game() -> void:
	var my := gen
	ui_fx.confetti(vs.x, vs.y, 40)
	await _banner("월드 러너", "게임 시작", WrD.GOLD, 1.4)
	await delay(0.2)
	# 통행료 2배 지역 소개
	var dbl := g.double_toll_cells()
	if not dbl.is_empty():
		await _banner("통행료 2배 지역", "  ".join(PackedStringArray(dbl.map(func(c): return c.name))), WrD.RED, 1.6)
		for c: WrD.Cell in dbl:
			var rr := cell_rect(c.index)
			c.pulse = 1.0
			tween_ff(1.0, e_out_quad, func(t): c.pulse = 1.0 - t)
			fx.ring(rr.get_center().x, rr.get_center().y, WrD.RED, rr.size.x, 0.8)
			fx.burst(rr.get_center().x, rr.get_center().y, 18, WrD.BAD, 220, 5, 2)
			fx.float_text("x2", rr.get_center().x, rr.get_center().y - rr.size.y * 0.4, WrD.BAD, 44, 26, 1.4)
		fx.kick(10)
		await delay(1.1)
	zoom_full = all_lm   # 소개가 끝나면 말을 따라 들어간다(그림 확인 캡처는 판 전체 그대로)
	while not g.over:
		if my != gen:
			return
		var p := g.current()
		if not p.alive:
			g.next_turn()
			continue
		await _take_turn(p)
		if my != gen:
			return
		if _check_over():
			break
		g.next_turn()
		await delay(0.12)
		if g.round_n > WrD.MAX_ROUND:
			g.add_log("%d라운드 종료. 총자산으로 승자를 정합니다" % WrD.MAX_ROUND, WrD.GOLD)
			var best: WrGame.Player = null
			var bv := -1
			for q: WrGame.Player in g.players:
				if q.alive and g.net_worth(q) > bv:
					bv = g.net_worth(q)
					best = q
			g.winner = best
			g.over = true
	if my == gen:
		await _game_over()


func _check_over() -> bool:
	if g.alive_players() > 1:
		return false
	for p: WrGame.Player in g.players:
		if p.alive:
			g.winner = p
	g.over = true
	return true


func _take_turn(p: WrGame.Player) -> void:
	prompt = ""
	await _banner(p.name + "의 차례", "라운드 %d" % g.round_n, p.color, 0.95)
	if p.pending_space:
		p.pending_space = false
		await _space_travel(p)
		return
	if p.jail > 0:
		var escaped: bool = await _jail_phase(p)
		if not escaped:
			return
	var doubles := 0
	while true:
		var dbl: bool = await _roll(p)
		if dbl:
			doubles += 1
			if doubles >= 3:
				g.add_log(p.name + " 3연속 더블! 무인도로 갑니다.", WrD.BAD)
				await _banner("3연속 더블!", "무인도로 추방", WrD.BAD, 1.0)
				await _send_to_jail(p)
				return
		await _move(p, die1 + die2)
		await _resolve(p)
		if not p.alive or g.over:
			return
		# 우주여행 대기 · 무인도 수감이면 더블이어도 이번 턴은 여기서 끝
		if p.pending_space or p.jail > 0:
			if dbl:
				g.add_log(p.name + " 더블이지만 " + ("우주여행 준비로" if p.pending_space else "무인도 수감으로")
						+ " 턴을 마칩니다.", WrD.DIM)
			return
		if not dbl:
			break
		await _banner("더블", "한 번 더 굴립니다", WrD.GOLD, 0.8)


func _jail_phase(p: WrGame.Player) -> bool:
	var pt := token_point(p)
	fx.float_text("무인도 %d턴" % p.jail, pt.x, pt.y - cs * 0.5, WrD.BAD, FS_SUB, 30, 1.0)
	if p.escapes > 0:
		var use := true
		if not p.ai:
			use = await _ask("무인도 탈출권", "탈출권을 써서 바로 빠져나갈까요?", null, [], p.color,
					[["사용", "탈출권 1장", WrD.GOOD, true], ["보관", "주사위로 더블 도전", WrD.PANEL_HI, false]]) == 0
		if use:
			p.escapes -= 1
			p.jail = 0
			g.add_log(p.name + " 탈출권 사용. 무인도를 벗어납니다.", WrD.GOOD)
			await _splash(p, WrD.GOOD, "탈출")
			return true
	prompt = "무인도 탈출 시도 - 더블이 나오면 바로 탈출"
	var dbl: bool = await _roll(p)
	if dbl:
		p.jail = 0
		g.add_log(p.name + " 더블 성공, 무인도 탈출", WrD.GOOD)
		await _banner("탈출 성공", "더블", WrD.GOOD, 0.9)
		await _move(p, die1 + die2)
		await _resolve(p)
		return false
	p.jail -= 1
	if p.jail <= 0:
		g.add_log(p.name + " 구조되었습니다. 무인도를 벗어납니다.", WrD.ACCENT)
		await _banner("구조됨", "무인도 탈출", WrD.ACCENT, 0.9)
		await _move(p, die1 + die2)
		await _resolve(p)
	else:
		p.emit(2, 1.0)
		g.add_log("%s 탈출 실패. %d턴 더 기다립니다." % [p.name, p.jail], WrD.DIM)
		await delay(0.55)
	return false

# ==================== 주사위 ====================


func _roll(p: WrGame.Player) -> bool:
	dice_visible = true
	if not p.ai:
		prompt = "주사위를 굴릴 차례입니다"
		await _wait_buttons([["굴리기", "Space", WrD.GOLD, true, true]])
	else:
		prompt = p.name + " 생각 중..."
		await delay(0.4)
	prompt = ""
	dice_rolling = true
	var t1 := randi_range(1, 6)
	var t2 := randi_range(1, 6)
	Snd.play("swap")
	await tween(0.62, e_lin, func(t):
		die_rot1 = t * 26.0
		die_rot2 = -t * 22.0
		die_scale = 1.0 + sin(t * PI) * 0.35
		die1 = randi_range(1, 6)
		die2 = randi_range(1, 6))
	die1 = t1
	die2 = t2
	dice_rolling = false
	dice_rolled = true
	fx.kick(6)
	ui_fx.burst(dice_r.get_center().x, dice_r.get_center().y, 14, WrD.WHITE, 260, 4, 0)
	Snd.play("box")
	await tween(0.34, e_out_back, func(t):
		die_rot1 = (1.0 - t) * 1.2
		die_rot2 = -(1.0 - t)
		die_scale = 1.0 + (1.0 - t) * 0.45)
	die_rot1 = 0.0
	die_rot2 = 0.0
	die_scale = 1.0
	var dbl := die1 == die2
	g.add_log("%s 주사위 %d + %d = %d%s" % [p.name, die1, die2, die1 + die2, "  (더블)" if dbl else ""],
			WrD.GOLD if dbl else WrD.DIM)
	if dbl:
		dice_glow = 1.0
		ui_fx.burst(dice_r.get_center().x, dice_r.get_center().y, 22, WrD.GOLD, 320, 5, 2)
		ui_fx.ring(dice_r.get_center().x, dice_r.get_center().y, WrD.GOLD, 70, 0.55)
		fx.kick(9)
		Snd.play("make")
		await delay(0.28)
	else:
		await delay(0.12)
	return dbl

# ==================== 이동 ====================


## 진행 방향으로 steps 칸. 출발 칸을 지나면 급여를 받는다.
func _move(p: WrGame.Player, steps: int, trail: bool = false, trail_col: Color = WrD.GOLD) -> void:
	for i in steps:
		var from := p.pos
		var to := (from + 1) % WrD.BOARD_SIZE
		p.hop_from = from
		p.hop_to = to
		var dur := maxf(0.085, 0.20 - steps * 0.008)
		await tween(dur, e_lin, func(t): p.hop_t = t)
		p.hop_t = -1.0
		p.pos = to
		_land(p)
		if trail:
			var tp := token_point(p)
			fx.sparkle(tp.x, tp.y, 4, trail_col, cs * 0.18)
		if to == 0 and i < steps - 1:
			await _gain(p, WrD.SALARY, "출발 통과 급여")
	await delay(0.1)


func _land(p: WrGame.Player) -> void:
	p.squash = 1.0
	tween_ff(0.22, e_out_quad, func(t): p.squash = 1.0 - t)
	var pt := token_point(p)
	fx.dust(pt.x, pt.y + cs * 0.16, Color8(220, 230, 250))
	fx.kick(1.6)
	Snd.play("tick", 1.2)


## 포물선 점프 — 강제 이송(무인도)에만 쓴다. 급여 없음.
func _jump_to(p: WrGame.Player, to: int, trail_col: Color) -> void:
	var from := p.pos
	if from == to:
		return
	var a := cell_center(from)
	var b := cell_center(to)
	# 람다는 지역 변수를 값으로 잡으므로 바뀌는 값은 배열에 담아 둔다
	var last := [a]
	await tween(0.72, e_in_out_cubic, func(t):
		var pt := a.lerp(b, t) - Vector2(0, sin(t * PI) * cs * 2.2)
		p.jump_pt = pt
		if pt.distance_to(last[0]) > 14.0:
			fx.trail(pt.x, pt.y, trail_col)
			last[0] = pt
		p.scale = 1.0 + sin(t * PI) * 0.35)
	p.jump_pt = Vector2.INF
	p.scale = 1.0
	p.pos = to
	_land(p)


func _move_back(p: WrGame.Player, steps: int) -> void:
	for i in steps:
		var from := p.pos
		var to := (from - 1 + WrD.BOARD_SIZE) % WrD.BOARD_SIZE
		p.hop_from = from
		p.hop_to = to
		await tween(0.17, e_lin, func(t): p.hop_t = t)
		p.hop_t = -1.0
		p.pos = to
		_land(p)


func _send_to_jail(p: WrGame.Player) -> void:
	p.emit(2, 1.6)
	await _jump_to(p, WrD.CELL_JAIL, WrD.BAD)
	p.jail = WrD.JAIL_TURNS
	var pt := cell_center(WrD.CELL_JAIL)
	fx.burst(pt.x, pt.y, 26, WrD.SEA, 300, 6, 0)
	fx.ring(pt.x, pt.y, WrD.SEA, cs, 0.7)
	fx.kick(12)
	Snd.play("curse")
	fx.float_text("무인도 %d턴" % WrD.JAIL_TURNS, pt.x, pt.y - cs * 0.6, WrD.BAD, FS_SUB, 34, 1.3)
	await delay(0.55)


func _splash(p: WrGame.Player, c: Color, text: String) -> void:
	var pt := token_point(p)
	fx.ring(pt.x, pt.y, c, cs * 0.8, 0.55)
	fx.burst(pt.x, pt.y, 16, c, 240, 5, 2)
	fx.float_text(text, pt.x, pt.y - cs * 0.45, c, FS_SUB, 30, 1.0)
	await delay(0.35)

# ==================== 돈 ====================


func _gain(p: WrGame.Player, amount: int, reason: String) -> void:
	if amount <= 0:
		return
	p.cash += amount
	p.emit(1, 0.9)
	var pt := token_point(p)
	fx.float_text(WrD.signed(amount), pt.x, pt.y - cs * 0.42, WrD.GOOD, FS_SUB, 34, 1.0)
	fx.coin_fountain(pt.x, pt.y, 9)
	Snd.play("collect")
	g.add_log("%s  %s  %s" % [p.name, reason, WrD.signed(amount)], WrD.GOOD)
	await delay(0.32)


## 돈을 잃는다. 모자라면 매각 → 그래도 모자라면 파산(false).
func _lose(p: WrGame.Player, amount: int, reason: String, to: WrGame.Player) -> bool:
	if amount <= 0:
		return true
	var ok: bool = await _ensure_cash(p, amount)
	if not ok:
		await _bankrupt(p, to, reason)
		return false
	p.cash -= amount
	p.emit(2, 0.9)
	var pt := token_point(p)
	fx.float_text("-" + WrD.m(amount), pt.x, pt.y - cs * 0.42, WrD.BAD, FS_SUB, 34, 1.0)
	fx.kick(5)
	Snd.play("bad")
	g.add_log("%s  %s  -%s" % [p.name, reason, WrD.m(amount)], WrD.BAD)
	if to != null:
		to.cash += amount
		to.emit(1, 0.9)
		var dst := token_point(to)   # 받는 사람의 말에게로(판 위 = 월드 좌표)
		var n := mini(9, 3 + amount / 8)
		for i in n:
			fx.fly_coin(pt.x, pt.y, dst.x, dst.y, 0.5, i * 0.055, func(): fx.sparkle(dst.x, dst.y, 4, WrD.GOLD, 10))
		fx.float_text("+" + WrD.m(amount), dst.x, dst.y - 18, WrD.GOOD, FS_SUB, 26, 1.1)
	else:
		g.fund += amount
	await delay(0.45)
	return true


func _ensure_cash(p: WrGame.Player, need: int) -> bool:
	while p.cash < need:
		var opts := g.sell_options(p)
		if opts.is_empty():
			return false
		var choice: int
		if p.ai:
			choice = WrAi.choose_sell(g, p, opts)
			await delay(0.25)
		else:
			opts.sort_custom(func(x, y): return x.amount > y.amount)
			var show := mini(5, opts.size())
			var specs: Array = []
			for i in show:
				specs.append([opts[i].label, "+%s 회수" % WrD.m(opts[i].amount), WrD.GOLD if i == 0 else WrD.PANEL_HI, i == 0])
			choice = await _ask("현금이 부족합니다", "필요 %s, 보유 %s\n매각할 자산을 고릅니다." % [WrD.won(need), WrD.won(p.cash)],
					null, [], WrD.BAD, specs, true)
		await _apply_sell(p, opts[choice])
	return true


func _apply_sell(p: WrGame.Player, o: Dictionary) -> void:
	p.cash += o.amount
	var c: WrD.Cell = o.cell
	var r := cell_rect(c.index)
	var levels := c.level
	c.owner = -1
	c.level = 0
	c.build_pop = 0.0
	c.own_wave = 0.0
	c.shake = 1.0
	g.add_log("%s  %s %s  +%s" % [p.name, c.name, "건물과 토지 매각" if levels > 0 else "토지 매각", WrD.m(o.amount)], WrD.GOLD)
	fx.burst(r.get_center().x, r.get_center().y, 24 if levels > 0 else 14, Color8(180, 180, 190), 220, 5, 1)
	fx.dust(r.get_center().x, r.position.y + r.size.y * 0.42, Color8(200, 200, 210))
	fx.float_text("+" + WrD.m(o.amount), r.get_center().x, r.get_center().y - 14, WrD.GOLD, FS_SUB, 28, 1.0)
	fx.kick(9 if levels > 0 else 6)
	Snd.play("box")
	await delay(0.5)


func _bankrupt(p: WrGame.Player, creditor: WrGame.Player, reason: String) -> void:
	g.add_log("%s 파산! (%s)" % [p.name, reason], WrD.BAD)
	var pt := token_point(p)
	fx.burst(pt.x, pt.y, 30, WrD.BAD, 260, 6, 1)
	fx.kick(16)
	Snd.play("lose")
	p.emit(3, 6.0)   # 파산 — 주저앉아 우는 그림
	await _banner(p.name + " 파산", ("자산이 %s에게 넘어갑니다" % creditor.name) if creditor != null else "자산이 은행으로 돌아갑니다",
			WrD.BAD, 1.3)
	g.bankrupt(p, creditor)
	await tween(0.6, e_out_quad, func(t): p.alpha = 1.0 - t)
	p.alpha = 0.0

# ==================== 칸 처리 ====================


func _resolve(p: WrGame.Player) -> void:
	var c: WrD.Cell = g.cells[p.pos]
	c.pulse = 1.0
	tween_ff(0.6, e_out_quad, func(t): c.pulse = 1.0 - t)
	match c.type:
		WrD.T.START:
			await _gain(p, WrD.START_BONUS, "출발 칸 정확히 도착")
			fx.coin_fountain(cell_center(0).x, cell_center(0).y, 16)
			await _start_landmark(p)
		WrD.T.CITY, WrD.T.SPOT:
			await _resolve_property(p, c)
		WrD.T.CHANCE:
			await _resolve_chance(p)
		WrD.T.FUND_PAY:
			await _banner("사회복지기금", WrD.won(WrD.FUND_PAY) + " 납부", WrD.ACCENT, 0.9)
			if not await _lose(p, WrD.FUND_PAY, "사회복지기금 납부", null):
				return
			fx.sparkle(0.0, BL * HH, 10, WrD.GOLD, 30)   # 판 가운데의 기금
		WrD.T.FUND_GET:
			if g.fund <= 0:
				g.add_log("기금이 비어 있습니다.", WrD.DIM)
				await delay(0.4)
			else:
				var amt := g.fund
				g.fund = 0
				await _banner("기금 수령", WrD.won(amt) + " 획득", WrD.GOLD, 1.1)
				ui_fx.coin_rain(vs.x, vs.y, 46)
				await _gain(p, amt, "사회복지기금 수령")
		WrD.T.TAX:
			var tax := maxi(5, int(p.cash * WrD.TAX_RATE))
			await _banner("국세청", "재산세 " + WrD.won(tax), WrD.BAD, 1.0)
			if not await _lose(p, tax, "재산세 납부", null):
				return
		WrD.T.JAIL:
			g.add_log(p.name + " 무인도에 도착", WrD.BAD)
			await _banner("무인도", "%d턴 동안 갇힙니다" % WrD.JAIL_TURNS, WrD.BAD, 1.1)
			p.jail = WrD.JAIL_TURNS
			p.emit(2, 1.4)
			await _splash(p, WrD.SEA, "갇힘")
		WrD.T.SPACE:
			p.pending_space = true
			var sp := cell_center(WrD.CELL_SPACE)
			fx.rocket(sp.x, sp.y)
			fx.ring(sp.x, sp.y, WrD.ACCENT, cs, 0.7)
			fx.kick(8)
			Snd.play("fly")
			g.add_log(p.name + " 우주여행. 다음 턴에 원하는 칸으로 갑니다.", WrD.ACCENT)
			await _banner("우주여행", "다음 턴에 원하는 칸으로", WrD.ACCENT, 1.2)


func _resolve_property(p: WrGame.Player, c: WrD.Cell) -> void:
	if c.owner < 0:
		if p.cash < c.price:
			g.add_log("%s 현금이 모자라 %s 를 못 삽니다" % [p.name, c.name], WrD.DIM)
			await delay(0.5)
			return
		var buy: bool
		if p.ai:
			buy = WrAi.want_buy(g, p, c)
			await _peek(c, p, "구매" if buy else "보류", WrD.GOOD if buy else WrD.DIM)
		else:
			buy = await _ask(c.name + " 매입", "이 도시를 살까요?", c, [], c.group_color(),
					[["구매", WrD.won(c.price), WrD.GOOD, true], ["보류", "사지 않음", WrD.PANEL_HI, false]]) == 0
		if buy:
			await _buy(p, c)
		else:
			g.add_log("%s %s 구매 보류" % [p.name, c.name], WrD.DIM)
			await delay(0.2)
		return
	if c.owner == p.id:
		if g.can_build_landmark(c):
			await _landmark_phase(p, c)
		elif g.can_build_hotel_tier(c):
			await _build_phase(p, c, WrD.HOTEL_LEVEL)
		else:
			g.add_log("%s 내 도시 %s (%s)" % [p.name, c.name, WrD.LEVEL_NAMES[c.level]], WrD.DIM)
			await delay(0.35)
		return
	# 남의 도시 → 통행료
	var owner: WrGame.Player = g.players[c.owner]
	var toll := g.toll(c)
	var mono := g.monopoly_boosted(c)
	await _banner("통행료 지불", "%s  %s%s" % [c.name, WrD.won(toll), "  (독점 2배)" if mono else ""], owner.color, 1.0)
	c.shake = 1.0
	if not await _lose(p, toll, c.name + " 통행료", owner):
		return
	# 인수 제안 — 랜드마크가 선 도시는 인수 불가(소유자가 매각하는 것만 된다)
	if not c.has_landmark():
		var price := g.takeover_price(c)
		if p.cash >= price:
			var want: bool
			if p.ai:
				want = WrAi.want_takeover(g, p, c)
			else:
				want = await _ask(c.name + " 인수", "이 도시를 %s에게서 인수할 수 있습니다.\n인수가 = 투자액 x %d" % [owner.name, WrD.TAKEOVER_MUL],
						c, [], WrD.GOLD, [["인수", WrD.won(price), WrD.GOLD, true], ["넘어가기", "", WrD.PANEL_HI, false]]) == 0
			if want:
				if not await _lose(p, price, c.name + " 인수", owner):
					return
				c.owner = p.id
				c.own_wave = 1.0
				var r := cell_rect(c.index)
				fx.ring(r.get_center().x, r.get_center().y, p.color, r.size.x, 0.6)
				fx.burst(r.get_center().x, r.get_center().y, 20, p.color, 220, 5, 2)
				g.add_log("%s %s 인수 성공" % [p.name, c.name], WrD.GOLD)
				Snd.play("win", 1.2)
				await _banner("인수 성공", c.name, p.color, 1.0)
				if g.can_build_hotel_tier(c):
					await _build_phase(p, c, WrD.HOTEL_LEVEL)
	else:
		g.add_log(c.name + " 에는 랜드마크가 서 있어 인수할 수 없습니다.", WrD.GOLD)
		await delay(0.35)


func _buy(p: WrGame.Player, c: WrD.Cell) -> void:
	p.cash -= c.price
	c.owner = p.id
	c.own_wave = 1.0
	p.emit(1, 1.0)
	var r := cell_rect(c.index)
	var cp := r.get_center()
	fx.ring(cp.x, cp.y, p.color, r.size.x * 0.9, 0.6)
	fx.burst(cp.x, cp.y, 22, p.color, 240, 5, 2)
	fx.float_text("-" + WrD.m(c.price), cp.x, cp.y - r.size.y * 0.4, WrD.BAD, FS_BODY, 30, 1.0)
	fx.kick(6)
	Snd.play("make")
	g.add_log("%s %s 매입 -%s" % [p.name, c.name, WrD.m(c.price)], p.color)
	var mono := g.has_monopoly(p.id, c.group)
	await delay(0.45)
	if mono and c.group != "":
		await _banner("대륙 독점!", WrD.GROUPS[c.group][0] + " 통행료 2배", WrD.GOLD, 1.2)
		for x: WrD.Cell in g.cells:
			if x.group == c.group:
				var rr := cell_rect(x.index)
				fx.sparkle(rr.get_center().x, rr.get_center().y, 10, WrD.GOLD, 18)
				x.own_wave = 1.0
		fx.kick(8)
		Snd.play("rainbow")
		await delay(0.3)
	if g.can_build_hotel_tier(c):
		await _build_phase(p, c, WrD.HOTEL_LEVEL)


## 이번 방문에 max_level 까지 연달아 짓는다(호텔까지는 그 자리에서 된다).
func _build_phase(p: WrGame.Player, c: WrD.Cell, max_level: int) -> void:
	if p.ai:
		var n := WrAi.want_build_count(g, p, c, max_level)
		for i in n:
			if c.level >= max_level:
				break
			await _do_build(p, c)
		return
	while c.level < max_level and g.can_build(c):
		var cost := g.next_build_cost(c)
		if p.cash < cost:
			return
		var next: String = WrD.LEVEL_NAMES[c.level + 1]
		var body := "%s 을(를) 지으면 통행료가 %s 이 됩니다." % [next, WrD.won(c.tolls[c.level + 1])]
		if c.level + 1 >= max_level:
			body += "\n랜드마크는 이 칸에 다시 오거나 출발 칸에 도착했을 때 짓습니다."
		var choice: int = await _ask("건설", body, c, [], p.color,
				[[next + " 건설", WrD.won(cost), WrD.GOOD, true], ["건설 끝", "", WrD.PANEL_HI, false]])
		if choice != 0:
			return
		await _do_build(p, c)


## 출발 칸에 정확히 도착 → 호텔이 선 내 도시 하나를 골라 랜드마크로. **목록에서 고른다** —
## 칸을 누르는 방식(우주여행)은 마우스 · 터치 전용이라, 키보드만으로도 끝까지 가야 하기 때문.
func _start_landmark(p: WrGame.Player) -> void:
	var cand: Array = []
	for c: WrD.Cell in g.cells:
		if c.owner == p.id and c.level == WrD.HOTEL_LEVEL and p.cash >= g.next_build_cost(c):
			cand.append(c)
	if cand.is_empty():
		return
	# 통행료가 가장 많이 오르는 곳부터
	cand.sort_custom(func(x, y): return (x.tolls[4] - x.tolls[3]) > (y.tolls[4] - y.tolls[3]))
	var pick: WrD.Cell = null
	if p.ai:
		for c: WrD.Cell in cand:
			if WrAi.want_landmark(g, p, c):
				pick = c
				break
		if pick == null:
			await delay(0.25)
			return
		await _banner("출발 보너스", "%s, %s 랜드마크" % [p.name, pick.name], WrD.GOLD, 1.1)
	else:
		var show := mini(4, cand.size())
		var specs: Array = []
		for i in show:
			var c: WrD.Cell = cand[i]
			specs.append([c.name + "  " + WrD.landmark_name(c.landmark),
					"건설 %s, 통행료 %s" % [WrD.m(g.next_build_cost(c)), WrD.m(c.tolls[WrD.MAX_LEVEL])],
					WrD.GOLD if i == 0 else WrD.PANEL_HI, i == 0])
		specs.append(["나중에", "", WrD.PANEL_HI, false])
		var choice: int = await _ask("출발 보너스 - 랜드마크",
				"호텔이 선 내 도시 하나를 랜드마크로 올릴 수 있습니다." + (("\n(통행료가 가장 많이 오르는 %d곳)" % show) if cand.size() > show else ""),
				null, [], WrD.GOLD, specs, true)
		if choice >= show:
			return
		pick = cand[choice]
	await _do_build(p, pick)


## 호텔이 선 도시에 다시 왔다 → 랜드마크
func _landmark_phase(p: WrGame.Player, c: WrD.Cell) -> void:
	var cost := g.next_build_cost(c)
	if p.cash < cost:
		g.add_log("%s %s 랜드마크 건설 자금 부족 (%s)" % [p.name, c.name, WrD.won(cost)], WrD.DIM)
		await delay(0.5)
		return
	var go: bool
	if p.ai:
		go = WrAi.want_landmark(g, p, c)
		if go:
			await _banner("랜드마크 건설", "%s, %s" % [p.name, c.name], WrD.GOLD, 1.0)
		else:
			await delay(0.3)
	else:
		go = await _ask(c.name + " 랜드마크", "%s 을(를) 세우면 통행료가 %s 이 됩니다." % [WrD.landmark_name(c.landmark), WrD.won(c.tolls[WrD.MAX_LEVEL])],
				c, [], WrD.GOLD, [["랜드마크 건설", WrD.won(cost), WrD.GOLD, true], ["나중에", "", WrD.PANEL_HI, false]]) == 0
	if go:
		await _do_build(p, c)


func _do_build(p: WrGame.Player, c: WrD.Cell) -> void:
	var cost := g.next_build_cost(c)
	if p.cash < cost:
		return
	p.cash -= cost
	c.level += 1
	c.build_pop = 0.001
	c.shake = 1.0
	var r := cell_rect(c.index)
	var cp := r.get_center()
	fx.float_text("-" + WrD.m(cost), cp.x, cp.y - r.size.y * 0.35, WrD.BAD, FS_SMALL, 24, 0.9)
	g.add_log("%s %s %s 건설 -%s" % [p.name, c.name, WrD.LEVEL_NAMES[c.level], WrD.m(cost)], p.color)
	var lm := c.level >= WrD.MAX_LEVEL
	tween_ff(0.85 if lm else 0.62, e_lin, func(t): c.build_pop = maxf(0.001, t))
	await delay(0.36 if lm else 0.26)
	fx.kick(18 if lm else 9)
	fx.dust(cp.x, r.position.y + r.size.y * 0.42, Color8(210, 220, 240))
	fx.burst(cp.x, r.position.y + r.size.y * 0.4, 26 if lm else 12, WrD.GOLD if lm else WrIcons.lighten(p.color, 0.3),
			260 if lm else 160, 6 if lm else 4, 2 if lm else 1)
	fx.ring(cp.x, r.position.y + r.size.y * 0.42, WrD.GOLD if lm else p.color, r.size.x * (1.1 if lm else 0.5), 0.7 if lm else 0.4)
	Snd.play("box")
	if lm:
		c.own_wave = 1.0
		fx.sparkle(cp.x, r.position.y + r.size.y * 0.35, 16, WrD.GOLD, r.size.x * 0.5)
		fx.coin_fountain(cp.x, cp.y, 10)
		Snd.play("win")
		await _banner("랜드마크 완성!", "%s  통행료 %s" % [c.name, WrD.won(g.toll(c))], WrD.GOLD, 1.4)
	await delay(0.42)
	c.build_pop = 0.0

# ==================== 황금열쇠 ====================


func _resolve_chance(p: WrGame.Player) -> void:
	var card := g.draw_card()
	Snd.play("fly")
	if p.ai:
		await _show_chance(card, p, 1.25)
	else:
		await _ask("황금열쇠", "", null, card, WrD.GOLD, [["확인", "Space", WrD.GOLD, true]])
	g.add_log("황금열쇠: " + String(card[2]), WrD.GOLD)
	await _apply_card(p, card)


func _apply_card(p: WrGame.Player, card: Array) -> void:
	var amount: int = card[1]
	match String(card[0]):
		"goto":
			# 순간이동이 아니라 진행 방향으로 간다 — 도중에 출발 칸을 지나면 급여.
			var steps := (amount - p.pos + WrD.BOARD_SIZE) % WrD.BOARD_SIZE
			if steps == 0:
				steps = WrD.BOARD_SIZE
			g.add_log("%s  %s까지 %d칸 이동" % [p.name, g.cells[amount].name, steps], WrD.GOLD)
			await _move(p, steps, true, WrD.GOLD)
			await _resolve(p)
		"jail":
			await _send_to_jail(p)
		"gain":
			await _gain(p, amount, "황금열쇠")
		"lose":
			await _lose(p, amount, "황금열쇠", null)
		"birthday":
			for q: WrGame.Player in g.players:
				if q == p or not q.alive:
					continue
				await _lose(q, amount, "생일 축하금", p)
		"donate":
			for q: WrGame.Player in g.players:
				if q == p or not q.alive:
					continue
				if not await _lose(p, amount, "기부금", q):
					return
		"fundget":
			if g.fund > 0:
				var amt := g.fund
				g.fund = 0
				ui_fx.coin_rain(vs.x, vs.y, 40)
				await _gain(p, amt, "기금 지원")
			else:
				g.add_log("기금이 비어 있습니다.", WrD.DIM)
				await delay(0.3)
		"escape":
			p.escapes += 1
			await _splash(p, WrD.GOLD, "탈출권 +1")
		"back":
			await _move_back(p, amount)
			await _resolve(p)
		"repair":
			var n := g.owned(p.id).size()
			if n == 0:
				g.add_log("가진 도시가 없습니다.", WrD.DIM)
				await delay(0.3)
			else:
				await _lose(p, n * amount, "도시 %d곳 유지비" % n, null)
		"rent":
			var n := g.count_buildings(p.id)
			if n == 0:
				g.add_log("가진 건물이 없습니다.", WrD.DIM)
				await delay(0.3)
			else:
				await _gain(p, n * amount, "건물 %d채 수익" % n)

# ==================== 우주여행 ====================


func _space_travel(p: WrGame.Player) -> void:
	var dest: int
	if p.ai:
		prompt = p.name + " 목적지 고르는 중..."
		await delay(0.7)
		dest = WrAi.choose_space(g, p)
	else:
		await _banner("우주여행", "갈 칸을 고릅니다", WrD.ACCENT, 1.0)
		prompt = "갈 칸을 고릅니다"
		var from := p.pos
		dest = await _pick_cell(func(c): return c.index != from)
	prompt = ""
	var sp := cell_center(p.pos)
	fx.rocket(sp.x, sp.y)
	fx.kick(10)
	Snd.play("fly", 0.8)
	var steps := (dest - p.pos + WrD.BOARD_SIZE) % WrD.BOARD_SIZE
	if steps == 0:
		steps = WrD.BOARD_SIZE
	g.add_log("%s 우주여행 > %s (%d칸 이동)" % [p.name, g.cells[dest].name, steps], WrD.ACCENT)
	await _move(p, steps, true, Color8(147, 197, 253))
	var dp := cell_center(dest)
	fx.burst(dp.x, dp.y, 24, Color8(147, 197, 253), 260, 5, 2)
	fx.ring(dp.x, dp.y, Color8(147, 197, 253), cs * 0.9, 0.6)
	await _resolve(p)

# ==================== 결과 ====================


func _game_over() -> void:
	scr = Scr.OVER
	over_t = 0.0
	buttons = []
	ui_fx.confetti(vs.x, vs.y, 140)
	ui_fx.coin_rain(vs.x, vs.y, 60)
	# 순위 기록 — 사람이 낀 판만, 확인용 실행(명령줄 인자)은 빼고
	if OS.get_cmdline_user_args().is_empty():
		for p: WrGame.Player in g.players:
			if not p.ai:
				WrRec.add(g.winner == p, g.net_worth(p), g.round_n)
				break
	if g.winner != null:
		g.add_log("승자: %s" % g.winner.name, WrD.GOLD)
		g.winner.emit(4, 999.0)   # 승리 — 트로피를 든 그림
	Snd.play("win")
	await delay(0.6)
	var again := _btn("다시 하기", "", Color8(34, 197, 94), true, 0, null)
	again.act = _to_setup
	var hub := _btn("게임 선택", "", WrD.PANEL_HI, false, 1, null)
	hub.act = func(): Hub.leave(self)
	over_btns = [again, hub]
