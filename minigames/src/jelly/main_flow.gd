extends "res://src/jelly/main_draw.gd"
## 젤리팝 흐름 층: 한 수의 단계를 차례로 부르고 사이에 애니메이션을 끼운다.

var combo_t := 0.0
var idle_t := 0.0
var swap_ok := false
var turn_pending := false  ## 이번에 플레이어가 수를 뒀다 — 다 떨어지면 몬스터 · 초콜릿 차례
var bonus_fired := false
var turn_len := 0.45
var win_left := -1         ## 깼을 때 남은 이동 — 보너스가 다 써 버리기 전에 적어 둔다(기록용)
var shuf_msg := 0.0
var play_t0 := 0.0            ## 이 판을 시작한 시각(t) — 기록에 걸린 시간을 적는다
# 명령줄 (캡처 · 자동 진행 — 확인용)
var auto := false
var moves_override := -1   ## --moves=N: 이동 수를 바꿔 결과 화면을 빨리 본다


# ==================== 흐름 ====================

func _begin(stdef: Dictionary) -> void:
	play = Play.new(stdef)
	_lay()
	_reset_vis()
	# 판 위에서 줄줄이 떨어져 들어온다 — 아래 줄부터. 움직이는 조각만.
	for i in vis.size():
		if play.b.falls(i):
			vis[i].off.y = -float(_bh() + 1) - (_bh() - 1 - i / _bw()) * 0.35 - randf() * 0.3
			vis[i].falling = true
	scr = Scr.GAME
	state_t = 0.0
	shown = 0.0
	combo = 0
	combo_t = 0.0
	fever = 0.0
	fever_t = 0.0
	idle_t = 0.0
	hint = PackedInt32Array()
	sel = -1
	turn_pending = false
	bonus_fired = false
	ghosts.clear()
	fx.clear()
	new_best = false
	play_t0 = t
	win_left = -1
	Snd.play("start")


func _start_ta() -> void:
	stage_n = -1
	_begin(Stages.time_attack())
	time_left = game_t
	st = St.FALL


func _start_stage(n: int) -> void:
	stage_n = clampi(n, 0, Stages.count() - 1)
	map_sel = stage_n
	var stdef := Stages.get_stage(stage_n)
	if moves_override > 0:
		stdef = stdef.duplicate()
		stdef.moves = moves_override
	_begin(stdef)
	st = St.INTRO
	var id := int(play.stage.id)
	Sv.tries[id] = int(Sv.tries.get(id, 0)) + 1
	Net.prefetch_stage(id)   # 깼을 때 결과 창에 바로 띄우려고 미리 받는다
	# 이 판에서 처음 나오는 장애물이면 설명을 먼저 띄운다 — 시작 창 한 줄로는 뭔지 모른다.
	# 한 번 본 장애물은 다시 안 띄운다(다시 하기마다 뜨면 귀찮다).
	var fresh := Guide.in_stage(play.stage).filter(func(e): return Guide.first(e.key) == id and not Sv.seen.has(e.key))
	if not fresh.is_empty() and not auto:
		for e in fresh:
			Sv.seen[e.key] = true
		guide_list = fresh
		guide_page = 0
		guide_open = true
		guide_fresh = true
	Sv.save_()


func _leave() -> void:
	# 판 도중에 나가면 "포기"로 적는다 — 어려워서 그만둔 판을 찾는 데 쓴다. 한 수도 안 뒀으면 안 적는다.
	if scr == Scr.GAME and not _ta() and st != St.WIN and st != St.LOSE and play.swaps > 0:
		_log_stage("quit")
	scr = Scr.MAP if stage_n >= 0 else Scr.TITLE
	fx.clear()
	ghosts.clear()


## 타임 어택은 터질 때마다 콤보 · 피버를 배율로 넣는다. 스테이지 모드는 연쇄 배율만(Play 안).
func _pre_step() -> void:
	if not _ta():
		play.mul = 1.0
		return
	combo += 1
	combo_t = D.COMBO_KEEP
	play.mul = (1.0 + combo * D.COMBO_STEP) * (D.FEVER_MUL if fever_t > 0.0 else 1)


func _try_swap(a: int, c: int) -> void:
	if st != St.IDLE or a < 0 or c < 0 or not play.b.adjacent(a, c):
		return
	if _ta() and time_left <= 0.0:
		return
	if not play.b.movable(a) or not play.b.movable(c):
		for k in [a, c]:
			if play.b.is_jelly(k):
				vis[k].sad = 1.0
		Snd.play("bad")
		return
	swap_a = a
	swap_b = c
	swap_ok = play.can_swap(a, c)
	st = St.SWAP
	state_t = 0.0
	sel = -1
	hint = PackedInt32Array()
	idle_t = 0.0
	Snd.play("swap")


func _after_swap() -> void:
	if not swap_ok:
		# 안 맞으면 되돌아간다 — 같은 애니메이션을 한 번 더
		st = St.BACK
		state_t = 0.0
		vis[swap_a].sad = 1.0
		vis[swap_b].sad = 1.0
		Snd.play("bad")
		return
	_pre_step()
	turn_pending = not _ta()
	# 무지개를 바꿨으면 터지기 전에 그 색 칸을 기억해 둔다(광선을 이을 자리)
	var b := play.b
	var color := -1
	var rb := -1
	if b.sp[swap_a] == D.SP_RAINBOW or b.sp[swap_b] == D.SP_RAINBOW:
		rb = swap_a if b.sp[swap_a] == D.SP_RAINBOW else swap_b
		var o := swap_b if rb == swap_a else swap_a
		color = b.col[o] if b.sp[o] != D.SP_RAINBOW else -1
	var targets := []
	if color >= 0:
		for i in b.cells_of(color):
			targets.append(_gp(_cell_xy(i)))
	# vis 는 이미 바꿔 놓았다. 판은 Play.begin 이 바꾼다 — 바뀐 뒤 무지개는 반대쪽 칸에 있다
	var r := play.begin(swap_a, swap_b)
	if rb >= 0:
		var at := swap_b if rb == swap_a else swap_a
		fx.links(_gp(_cell_xy(at)), targets, P.jelly(color) if color >= 0 and color < D.COLORS else Color(1, 1, 1), cs)
		Snd.play("rainbow")
	_show(r)


## 판이 Play 에서 한 번 터졌다 — 그 결과로 그림 · 이펙트 · 소리를 낸다.
func _show(r: Dictionary) -> void:
	var power := 1.0 + minf(play.chain - 1 + combo * 0.2, 6.0) * 0.12
	var n: int = r.cleared.size()

	# 날개가 친 칸은 날개가 도착한 뒤에 터진다
	var late := {}
	for f in r.fired:
		if int(f.sp) == D.SP_FLY:
			for k in f.hit:
				late[k] = true
	var mid := Vector2.ZERO
	for e in r.cleared:
		var at := _cell_xy(e.i)
		mid += at
		ghosts.append({"at": at, "c": e.c, "sp": e.sp, "t": -0.25 if late.has(e.i) else 0.0, "power": power})
	if n > 0:
		mid /= n
	else:
		mid = Vector2(_bw() - 1, _bh() - 1) * 0.5
	for c in r.get("painted", PackedInt32Array()):
		fx.sugar(_gp(_cell_xy(c)), cs)
	if int(r.get("gift_moves", 0)) > 0:
		fx.text(Vector2(78, origin.y - 160), "+%d" % int(r.gift_moves), 40, P.GOLD, 40, 1.0)
	if int(r.points) > 0:
		fx.text(_gp(mid), "+" + P.n(r.points), 30 + minf(n, 20) * 1.2, Color(1, 1, 1))
	if _ta() and combo >= 2:
		fx.text(_gp(Vector2((_bw() - 1) * 0.5, 0.6)), "콤보 %d" % combo, 40 + minf(combo, 15) * 1.5, P.GOLD, 30, 0.7)
	elif not _ta() and play.chain >= 2:
		fx.text(_gp(Vector2((_bw() - 1) * 0.5, 0.6)), "연쇄 %d" % play.chain, 40 + minf(play.chain, 10) * 2.0,
				P.GOLD, 30, 0.7)
	if n > 0:
		Snd.play("pop", 1.0 + minf(maxi(combo, play.chain), 14) * 0.055)

	var cb: String = r.get("combo", "")
	if cb != "":
		_combo_fx(cb, int(r.at))
	for f in r.fired:
		var p := _gp(_cell_xy(f.i))
		var c: Color = P.jelly(f.c)
		match int(f.sp):
			D.SP_LINE_H:
				var y := float(f.i / _bw())
				fx.beam(_gp(Vector2(0, y)), _gp(Vector2(_bw() - 1, y)), c, cs)
				Snd.play("line")
			D.SP_LINE_V:
				var x := float(f.i % _bw())
				fx.beam(_gp(Vector2(x, 0)), _gp(Vector2(x, _bh() - 1)), c, cs)
				Snd.play("line")
			D.SP_AREA:
				fx.shock(p, c, cs, cs * (D.AREA_R + 0.5))
				Snd.play("boom")
			D.SP_RAINBOW:
				var targets := []
				for k in f.hit:
					targets.append(_gp(_cell_xy(k)))
				fx.links(p, targets, Color(1, 1, 1), cs)
				Snd.play("rainbow")
			D.SP_FLY:
				fx.fly(p, _gp(_cell_xy(f.to)), cs)
				Snd.play("fly")

	for mk in r.made:
		var to := _gp(_cell_xy(mk.i))
		var froms := []
		for e in r.cleared:
			if e.c == mk.c or mk.sp == D.SP_RAINBOW:
				var at := _cell_xy(e.i)
				if at.distance_to(_cell_xy(mk.i)) <= 4.0:
					froms.append(_gp(at))
		vis[mk.i] = _new_vis()
		vis[mk.i].born = 1.0
		fx.merge(to, froms, P.jelly(mk.c), cs)
		Snd.play("make")

	for ev in r.events:
		var i: int = ev.i
		var p := _gp(_cell_xy(i))
		match String(ev.type):
			"box":
				fx.crumbs(p, D.COOKIE[clampi(int(ev.left), 0, 2)], cs, int(ev.left) <= 0)
				vis[i].hurt = 1.0
				Snd.play("box")
			"choco":
				fx.crumbs(p, D.CHOCO_C, cs, true)
				Snd.play("box", 0.8)
			"ice":
				fx.crumbs(p, D.ICE_C, cs, int(ev.left) <= 0)
				Snd.play("ice")
			"chain":
				fx.crumbs(p, D.CHAIN_C, cs, true)
				Snd.play("chain")
			"sugar":
				fx.sugar(p, cs)
			"capsule":
				fx.crumbs(p, D.CAPSULE_C, cs, true)
				Snd.play("ice", 0.8)
			"cloud":
				fx.crumbs(p, D.CLOUD_C, cs, true)
			"glass":
				fx.crumbs(p, Color8(220, 240, 255), cs, true)
				Snd.play("ice", 1.3)
			"decoy":
				fx.crumbs(p, Color8(110, 80, 150), cs, true)
			"web":
				fx.crumbs(p, D.WEB_C, cs, int(ev.left) <= 0)
				Snd.play("chain", 0.7)
			"plant":
				fx.shock(p, Color8(150, 210, 90), cs, cs * 1.5)
				for c in ev.cells:
					fx.curse(p, _gp(_cell_xy(c)), D.WEB_C, cs)
			"mole":
				vis[i].hurt = 1.0
				fx.text(p, "앗!", 32, P.WARN, 40, 0.6)
			"mole_dead":
				fx.shock(p, Color8(150, 105, 75), cs, cs)
				fx.text(p, "잡았다!", 36, P.GOLD, 50, 0.9)
				Snd.play("collect")
			"fire":
				fx.pop(p, D.FIRE_C, cs, 0.8)
				Snd.play("make", 0.8)
			"jar":
				vis[i].hurt = 0.6
			"jar_full":
				fx.shock(p, D.LOCK_C, cs, cs)
				fx.text(p, "가득!", 36, P.GOLD, 50, 0.9)
				Snd.play("collect")
			"lock":
				vis[i].hurt = 1.0
			"lock_open":
				fx.shock(p, D.LOCK_C, cs, cs)
				fx.text(p, "열렸다!", 36, P.GOLD, 50, 0.9)
				Snd.play("collect")
			"gift":
				fx.shock(p, D.GIFT_C, cs, cs)
				var what: String = ev.what
				var label: String = {"special": "특수 젤리!", "moves": "이동 +1", "box": "꽝!"}[what]
				fx.text(p, label, 36, P.WARN if what == "box" else P.GOLD, 60, 1.0)
				Snd.play("bad" if what == "box" else "collect")
			"charge":
				vis[i].hurt = 0.6
				fx.text(p - Vector2(0, cs * 0.45), "%d/%d" % [int(ev.n), Board.LASER_FULL], 28, Color8(255, 120, 150), 40, 0.6)
			"mon":
				vis[i].hurt = 1.0
				fx.text(p - Vector2(0, cs * 0.4), "-%d" % int(ev.dmg), 34, P.WARN, 50, 0.7)
				Snd.play("mon")
			"mon_dead":
				fx.shock(p, Color8(255, 200, 120), cs, cs * 1.2)
				fx.text(p, "쓰러뜨렸다!", 40, P.GOLD, 60, 1.0)
				Snd.play("boom", 1.3)

	if _ta() and fever_t <= 0.0:
		fever = minf(1.0, fever + n * D.FEVER_PER_BLOCK)
		if fever >= 1.0:
			fever_t = D.FEVER_T
			fx.confetti(vs, 50)
			fx.text(Vector2(vs.x * 0.5, vs.y * 0.45), "피버!", 96, P.FEVER, 40, 1.2)
			Snd.play("fever")
	st = St.POP
	state_t = 0.0
	hint = PackedInt32Array()
	idle_t = 0.0


## 특수끼리 합쳤을 때 — 각자 터지는 대신 한 번에 크게.
func _combo_fx(kind: String, at: int) -> void:
	var p := _gp(_cell_xy(at))
	var xy := _cell_xy(at)
	match kind:
		"cross":
			fx.beam(_gp(Vector2(0, xy.y)), _gp(Vector2(_bw() - 1, xy.y)), Color(1, 1, 1), cs)
			fx.beam(_gp(Vector2(xy.x, 0)), _gp(Vector2(xy.x, _bh() - 1)), Color(1, 1, 1), cs)
			Snd.play("line", 0.8)
		"bigcross":
			for d in [-1, 0, 1]:
				fx.beam(_gp(Vector2(0, xy.y + d)), _gp(Vector2(_bw() - 1, xy.y + d)), P.GOLD, cs)
				fx.beam(_gp(Vector2(xy.x + d, 0)), _gp(Vector2(xy.x + d, _bh() - 1)), P.GOLD, cs)
			fx.shock(p, P.GOLD, cs, cs * 1.5)
			Snd.play("boom")
		"big":
			fx.shock(p, Color8(255, 180, 90), cs, cs * (D.BIG_R + 0.5))
			fx.shake_add(D.SHAKE_RAINBOW)
			Snd.play("boom", 0.8)
		"rainbow2":
			fx.confetti(vs, 40)
			fx.shake_add(D.SHAKE_RAINBOW * 1.4)
			Snd.play("rainbow", 0.8)
	var names := {"cross": "십자!", "bigcross": "대십자!", "big": "대폭발!", "rainbow2": "전부!",
			"rainbow_sp": "변신!", "fly2": "날개 셋!", "fly_carry": "배달!"}
	fx.text(p, names.get(kind, ""), 44, P.GOLD, 50, 0.9)


func _do_fall() -> void:
	var b := play.b
	var f := play.fall()
	for mv in f.moves:
		var from: int = mv.from
		var to: int = mv.to
		var was: Vector2 = _cell_xy(from) + vis[from].off
		_move_vis(from, to)
		vis[to].off = was - _cell_xy(to)
		if vis[to].off.length() > 1.6:
			vis[to].off = Vector2(0, -1)   # 포탈을 지났다 — 출구 위에서 나온다
		vis[to].falling = true
	for s in f.spawns:
		var to: int = s.to
		vis[to] = _new_vis()
		vis[to].off = Vector2(0, float(b.top_row(to % _bw()) - int(s.n) - to / _bw()))
		vis[to].falling = true
	st = St.FALL
	state_t = 0.0


func _after_fall() -> void:
	var got := play.collect()
	if not got.is_empty():
		for i in got:
			var p := _gp(_cell_xy(i))
			fx.pop(p, D.FRUIT_C, cs, 1.4)
			fx.text(p, "열매!", 40, P.GOLD, 70, 1.0)
		Snd.play("collect")
		_do_fall()
		return
	if not play.b.find_groups().is_empty():
		_pre_step()
		_show(play.cascade())
		return
	_settled()


## 더 터질 것이 없다. 이겼나 · 졌나 · 아니면 몬스터 · 초콜릿 차례.
func _settled() -> void:
	if _ta():
		if not play.b.has_move():
			_shuffle()
			return
		st = St.IDLE
		if time_left <= 0.0:
			_game_over()
		return
	if bonus_fired:
		_finish(true)
		return
	if play.won():
		turn_pending = false
		if win_left < 0:
			win_left = play.moves_left
		if play.moves_left > 0:
			st = St.BONUS
			state_t = 0.0
			fx.text(Vector2(vs.x * 0.5, vs.y * 0.45), "보너스!", 90, P.GOLD, 40, 1.2)
			Snd.play("fever")
		else:
			_finish(true)
		return
	if play.lost():
		_finish(false)
		return
	if turn_pending:
		turn_pending = false
		var res := play.turn_end()
		var ev: Array = res.events
		_apply_perm(res.moves)
		for s in res.shots:
			_shot_fx(s)
		for i in res.dice:
			vis[i].born = 0.6
		for pf in res.puffs:
			fx.curse(_gp(_cell_xy(pf.i)), _gp(_cell_xy(pf.to)), D.CLOUD_C, cs)
		for e in ev:
			if e.type == "web_grow":
				fx.crumbs(_gp(_cell_xy(e.i)), D.WEB_C, cs)
				continue
			if e.type == "fire_out":
				fx.crumbs(_gp(_cell_xy(e.i)), Color8(120, 120, 130), cs)
				continue
			if e.type == "eat":
				fx.curse(_gp(_cell_xy(e.to)), _gp(_cell_xy(e.i)), Color8(255, 170, 90), cs)
				fx.text(_gp(_cell_xy(e.i)), "윽!" if e.bad else "냠!", 34, P.WARN if e.bad else P.GOLD, 50, 0.8)
				continue
			if e.type == "steal":
				var p := _gp(_cell_xy(e.i))
				fx.text(p, "이동 -1", 36, P.WARN, 60, 1.0)
				fx.curse(p, Vector2(78, origin.y - 120), Color8(160, 170, 255), cs)
				Snd.play("curse", 1.3)
				continue
			if e.type == "choco_grow":
				fx.crumbs(_gp(_cell_xy(e.i)), D.CHOCO_C, cs)
				vis[e.i].hurt = 1.0
			elif e.type == "mon_act":
				var from := _gp(_cell_xy(e.i))
				vis[e.i].hurt = 0.6
				for c in e.cells:
					fx.curse(from, _gp(_cell_xy(c)), Color8(255, 120, 120), cs)
					vis[c].hurt = 1.0
				if not e.cells.is_empty():
					Snd.play("curse")
		st = St.TURN
		state_t = 0.0
		turn_len = 0.45 if not ev.is_empty() or not res.moves.is_empty() else 0.0
		return
	_after_turn()


## 턴 끝 장치가 옮긴 조각 — 출발 칸에서 미끄러져 온다(TURN 동안 fly 를 0 으로 줄인다).
func _apply_perm(moves: Array) -> void:
	var old := vis.duplicate()
	for mv in moves:
		var from: int = mv.from
		var to: int = mv.to
		vis[to] = old[from]
		vis[to].fly = _cell_xy(from) - _cell_xy(to)
		if vis[to].fly.length() > 1.5:
			vis[to].fly = vis[to].fly.normalized()   # 고리 끝에서 반대편으로 넘어가는 것은 한 칸만
	if not moves.is_empty():
		Snd.play("swap", 0.7)


## 레이저 · 로켓 — 쏜 자리에서 광선이 꺾이는 데까지 마디마다 이어 그린다.
func _shot_fx(s: Dictionary) -> void:
	var from := _gp(_cell_xy(s.i))
	var col := Color8(255, 110, 140) if s.kind == "laser" else Color8(255, 200, 90)
	var cells: PackedInt32Array = s.cells
	var prev := from
	for k in cells.size():
		var p := _gp(_cell_xy(cells[k]))
		fx.beam(prev, p, col, cs * 0.7)
		prev = p
	Snd.play("line", 1.2 if s.kind == "laser" else 0.9)


func _after_turn() -> void:
	# 턴 끝에 쏜 레이저 · 로켓이 맞힌 칸부터 터뜨린다
	var fr := play.fire_pending()
	if not fr.is_empty():
		_pre_step()
		_show(fr)
		return
	# 먹보가 젤리를 먹어 빈 칸이 생겼다
	if play.holes_made:
		play.holes_made = false
		_do_fall()
		return
	# 장치가 옮긴 조각끼리 맞았으면 이어서 터뜨린다(이 연쇄는 몬스터 차례를 또 부르지 않는다)
	if not play.b.find_groups().is_empty():
		_pre_step()
		_show(play.cascade())
		return
	if play.won() or play.lost():
		_settled()
		return
	if not play.b.has_move():
		_shuffle()
		return
	st = St.IDLE


func _shuffle() -> void:
	var moves := play.b.shuffle()
	var old := vis.duplicate()
	for mv in moves:
		var from: int = mv.from
		var to: int = mv.to
		vis[to] = old[from]
		vis[to].fly = _cell_xy(from) - _cell_xy(to)
	shuf_msg = 1.2
	st = St.SHUF
	state_t = 0.0


func _finish(win: bool) -> void:
	sel = -1
	st = St.WIN if win else St.LOSE
	state_t = 0.0
	if win:
		result_stars = play.stars()
		var id := int(play.stage.id)
		new_best = play.score > int(Sv.scores.get(id, 0))
		Sv.record(id, result_stars, play.score)
		fx.confetti(vs, 40 + result_stars * 20)
		Snd.play("win")
	else:
		Snd.play("lose")
	_log_stage("win" if win else "lose")
	if win:
		Net.open_stage(int(play.stage.id), int(Sv.scores.get(int(play.stage.id), play.score)))


func _log_stage(r: String) -> void:
	var id := int(play.stage.id)
	Net.event({"k": "st", "s": id, "r": r, "sc": play.score, "st": result_stars if r == "win" else 0,
			"ml": win_left if r == "win" and win_left >= 0 else play.moves_left, "mv": int(play.stage.moves), "tr": int(Sv.tries.get(id, 0)),
			"sec": int(t - play_t0)})


func _game_over() -> void:
	st = St.OVER
	sel = -1
	Sv.plays += 1
	if play.score > Sv.best:
		Sv.best = play.score
		new_best = true
	Sv.save_()
	fx.confetti(vs, 70 if new_best else 30)
	Snd.play("end")
	Net.event({"k": "ta", "sc": play.score})
