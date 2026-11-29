extends "res://src/jelly/main_layout.gd"
## 젤리팝 그리기 층.

var state_t := 0.0
var ghosts := []           ## 터지는 중인 젤리 {at: Vector2(칸), c, sp, t, power}
var board_layer: Control   ## 판 밖(위에서 떨어지는 중)을 잘라 내는 레이어
var fx_layer: Node2D
var time_left := D.GAME_T
var shown := 0.0
var combo := 0
var fever := 0.0
var fever_t := 0.0
var hint := PackedInt32Array()
var swap_a := -1
var swap_b := -1
var sel := -1
var new_best := false
var result_stars := 0
var title_sel := 0
var rules := UiRules.new()   ## 규칙서 — 처음 화면의 [규칙] 단추
var guide_page := 0
var guide_title := "장애물 도감"
var guide_list: Array = []   ## 도감에 지금 늘어놓은 것 — 전체이거나, 게임 중이면 이 판의 것만
var guide_open := false      ## 게임 중 장애물 창(판 위에 겹쳐 뜬다)
var guide_fresh := false      ## 장애물 창이 "새 장애물" 안내로 자동으로 떴다
var rank_tab := 0             ## 순위 화면: 0 = 타임 어택, 1 = 모험 별
var name_edit: LineEdit       ## 데스크톱 이름 입력칸(웹은 브라우저 prompt)
var game_t := D.GAME_T
const TITLE_N := 5

# ==================== 그리기 ====================

func _draw() -> void:
	Hub.compact = scr == Scr.GAME   # 판 화면은 아이콘 단추
	_draw_bg()
	if scr != Scr.GAME:
		return
	var b := play.b
	_draw_board_base(b)
	for i in b.w * b.h:
		if b.hole[i]:
			if b.pipe[i] > 0:
				Art.pipe(self, Rect2(origin + shake_off + _cell_xy(i) * cs, Vector2(cs, cs)), b.pipe[i])
			continue
		var at := _cell_xy(i)
		var rect := Rect2(origin + shake_off + at * cs, Vector2(cs, cs))
		Art.cell_bg(self, rect, (int(at.x) + int(at.y)) % 2 == 0)
		if b.sugar[i] > 0:
			Art.sugar(self, rect, b.sugar[i])
		if b.belt[i] > 0 and not Art.belt_tex_ok():
			Art.belt(self, rect, b.belt[i], t)
		if b.field[i]:
			Art.field(self, rect, t)
		if b.csugar[i] > 0:
			Art.csugar(self, rect, b.csugar[i] - 1)
		if b.paint[i] > 0:
			Art.paint(self, rect)
	if Art.belt_tex_ok():
		for loop in _belt_loops():
			Art.belt_loop(self, loop, cs, t)
	for x in b.w:
		if b.rise[x] > 0:
			var col := Rect2(origin + shake_off + Vector2(x * cs, 0), Vector2(cs, b.h * cs))
			Art.rise_col(self, col, t)
			Art.rise_badge(self, Vector2(col.get_center().x, col.position.y - cs * 0.3), cs, t)
	var k := 0
	for ex in b.portal:
		var en: int = b.portal[ex]
		Art.portal_mark(self, Rect2(origin + shake_off + _cell_xy(en) * cs, Vector2(cs, cs)), k, true, t)
		Art.portal_mark(self, Rect2(origin + shake_off + _cell_xy(ex) * cs, Vector2(cs, cs)), k, false, t)
		k += 1
	if _ta() and time_left < D.WARN_T and _playing():
		var pulse := 0.5 + 0.5 * sin(t * TAU * 2.0)
		G2.panel(self, _board_rect().grow(12), Color(0, 0, 0, 0), P.a(P.WARN, 0.4 + pulse * 0.5), 5.0, 26.0)


## 판 바탕 — 열린 칸 밑에 진한 반투명 판을 깔고, 판 바깥(구멍 · 끝)과 맞닿은 변에만 흰 테를 긋는다.
## 바탕이 없으면 젤리가 배경 위 허공에 떠 보인다(사용자 결정 11-04). 구멍은 비워 두어 판 모양이 드러난다.
func _draw_board_base(b: Board) -> void:
	var o := origin + shake_off
	for i in b.w * b.h:
		if not b.hole[i]:
			draw_rect(Rect2(o + _cell_xy(i) * cs, Vector2(cs, cs)), P.BOARD)
	var lw := maxf(3.0, cs * 0.06)
	for i in b.w * b.h:
		if b.hole[i]:
			continue
		var x := i % b.w
		var y := i / b.w
		var p := o + Vector2(x, y) * cs
		if y == 0 or b.hole[i - b.w]:
			draw_line(p, p + Vector2(cs, 0), P.BOARD_EDGE, lw)
		if y == b.h - 1 or b.hole[i + b.w]:
			draw_line(p + Vector2(0, cs), p + Vector2(cs, cs), P.BOARD_EDGE, lw)
		if x == 0 or b.hole[i - 1]:
			draw_line(p, p + Vector2(0, cs), P.BOARD_EDGE, lw)
		if x == b.w - 1 or b.hole[i + 1]:
			draw_line(p + Vector2(cs, 0), p + Vector2(cs, cs), P.BOARD_EDGE, lw)


func _draw_board() -> void:
	if play == null:
		return
	var ci := board_layer
	var lo := board_layer.position   # 이 레이어는 판 모서리 근처가 원점이다
	var b := play.b
	var r := cs * 0.42
	if sel >= 0:
		ci.draw_arc(_gp(_cell_xy(sel)) - lo, cs * 0.52, 0, TAU, 32, Color(1, 1, 1, 0.8 + 0.2 * sin(t * 10)), 4.0, true)
	for i in b.w * b.h:
		if b.hole[i] or b.col[i] == Board.EMPTY:
			continue
		var v: Dictionary = vis[i]
		var pos: Vector2 = _gp(_cell_xy(i) + v.off) - lo
		match b.col[i]:
			Board.BOX:
				Art.box(ci, pos, r, b.lay[i], v.hurt)
			Board.CHOCO:
				Art.choco(ci, pos, r, t + v.phase)
			Board.MON:
				var m: Dictionary = b.mons[i]
				# 대왕꾸덕이 만든 새끼는 작게 — 같은 그림이라 크기로만 원래 꾸덕이와 갈린다
				var mr := r * (0.82 if int(m.max) <= D.BOSS_MINION_HP else 1.05)
				Art.monster(ci, pos, mr, m.kind, float(m.hp) / m.max, t, v.hurt, not m.target.is_empty())
			Board.FRUIT:
				Art.fruit(ci, pos, r, t + v.phase)
			Board.GEAR:
				Art.gear(ci, pos, r, b.gear_dir[i], t, v.hurt)
			Board.WIND:
				Art.wind(ci, pos, r, t, b.wind_armed.has(i))
			Board.PUSH:
				Art.push(ci, pos, r, b.push_dir[i])
			Board.CAPSULE:
				Art.capsule(ci, pos, r, t + v.phase)
			Board.LASER:
				Art.laser(ci, pos, r, b.dev_dir[i], int(b.charge.get(i, 0)), t, v.hurt)
			Board.ROCKET:
				Art.rocket(ci, pos, r, b.dev_dir[i], int(b.dev_color.get(i, 0)), b.armed.has(i), t)
			Board.LOCK:
				Art.lock(ci, pos, r, int(b.lock_c.get(i, 0)), int(b.lock_n.get(i, 0)), v.hurt)
			Board.GIFT:
				Art.gift(ci, pos, r, t + v.phase, v.hurt)
			Board.STEAM:
				Art.steam(ci, pos, r, t, int(b.steam_cd.get(i, 0)))
			Board.DECOY:
				Art.decoy(ci, pos, r, t + v.phase)
			Board.PLANT:
				Art.plant(ci, pos, r, t + v.phase)
			Board.MOLE:
				Art.mole(ci, pos, r, int(b.mole_hp.get(i, 0)), t + v.phase, v.hurt)
			Board.FIRE:
				Art.campfire(ci, pos, r, int(b.fire_t.get(i, 0)), t + v.phase)
			Board.JAR:
				Art.jar(ci, pos, r, int(b.jar_c.get(i, 0)), int(b.jar_n.get(i, 0)), Play.JAR_N)
			_:
				_draw_jelly(i, r, lo)
				if b.ice[i] > 0:
					Art.ice(ci, pos, r, b.ice[i])
				if b.chain[i] > 0:
					Art.chain(ci, pos, r)
				if b.glass[i] > 0:
					Art.glass(ci, pos, r, t + v.phase)
				if b.dice[i] > 0:
					Art.dice_mark(ci, pos, r)
				if b.steel[i] > 0:
					Art.steel_mark(ci, pos, r)
				if b.web[i] > 0:
					Art.web(ci, pos, r, b.web[i])
	for i in b.w * b.h:
		var cell := Rect2(_gp(_cell_xy(i)) - lo - Vector2(cs, cs) * 0.5, Vector2(cs, cs))
		if b.pipe[i] > 0:
			if Tex.art("fl_pipe") == null:
				Art.pipe(ci, cell, b.pipe[i], 0.55)
		if b.field[i]:
			Art.field_top(ci, cell, t)
		if b.cloud[i] > 0:
			Art.cloud(ci, cell.get_center(), r, t + i)
	# 몬스터가 다음 턴에 노리는 칸 — 행동하기 전에 반드시 보여 준다
	for c in b.mons:
		var m: Dictionary = b.mons[c]
		for tg in m.target:
			Art.target_mark(ci, _gp(_cell_xy(tg)) - lo, r, m.kind, t)
	for g in ghosts:
		var k := clampf(g.t / D.POP_T, 0.0, 1.0)
		var s := 1.0 + 0.3 * G2.out_cubic(k)
		Art.jelly(ci, _gp(g.at) - lo, r, g.c, g.sp, Art.Face.SQUINT, Vector2.ZERO, false,
				Vector2(s, s), 0.0, k, t)


func _draw_jelly(i: int, r: float, lo: Vector2) -> void:
	var b := play.b
	var v: Dictionary = vis[i]
	var at: Vector2 = _cell_xy(i) + v.off
	var pos := _gp(at) - lo
	var face := Art.Face.IDLE
	var look: Vector2 = v.look
	var rot := 0.0
	var br := D.BREATH * sin(t * 3.2 + v.phase)
	var sq := Vector2(1.0 - br, 1.0 + br)

	if v.falling and v.vy > 0.0:
		var st_ := minf(v.vy * D.FALL_STRETCH, 0.18)
		sq *= Vector2(1.0 - st_ * 0.5, 1.0 + st_)
		face = Art.Face.WOW
	if v.land > 0.0:
		# 착지 — 가로로 퍼졌다가 두어 번 튕기며 가라앉는다
		var k: float = 1.0 - v.land
		var amt := D.LAND_SQUASH * exp(-k * 4.0) * cos(k * PI * 3.0)
		sq *= Vector2(1.0 + amt, 1.0 - amt)
	if v.born > 0.0:
		sq *= maxf(0.01, G2.out_back(1.0 - v.born))
		face = Art.Face.HAPPY
	if fever_t > 0.0 or st == St.WIN or st == St.BONUS:
		pos.y -= absf(sin(t * 9.0 + at.x * 0.7)) * cs * 0.07
		face = Art.Face.HAPPY
	if i == sel:
		pos.y -= absf(sin(t * 9.0)) * cs * 0.1
		face = Art.Face.WOW
	if hint.size() == 2 and (i == hint[0] or i == hint[1]):
		var other := hint[1] if i == hint[0] else hint[0]
		look = (_cell_xy(other) - _cell_xy(i))
		if fmod(t, 1.2) < 0.6:
			rot = sin(t * 22.0) * 0.16
	if (st == St.SWAP or st == St.BACK) and (i == swap_a or i == swap_b):
		look = (_cell_xy(swap_b if i == swap_a else swap_a) - _cell_xy(i))
	if b.ice[i] > 0 or b.chain[i] > 0 or st == St.LOSE:
		face = Art.Face.SAD
	if v.sad > 0.0:
		face = Art.Face.SAD
		rot += sin(t * 40.0) * 0.1 * v.sad
	# 찌그러짐은 바닥을 기준으로 — 가운데 기준이면 착지할 때 공중에서 눌린다
	pos.y += r * (1.0 - sq.y)
	var blink: bool = t >= v.blink and t < v.blink + 0.13
	Art.jelly(board_layer, pos, r, b.col[i], b.sp[i], face, look, blink, sq, rot, 0.0, t + v.phase)


func _draw_bg() -> void:
	var top := P.BG_TOP
	var bot := P.BG_BOT
	if fever_t > 0.0 and scr == Scr.GAME:
		top = Color.from_hsv(fposmod(t * 0.25, 1.0), 0.35, 1.0)
		bot = Color.from_hsv(fposmod(t * 0.25 + 0.4, 1.0), 0.45, 0.95)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(vs.x, 0), vs, Vector2(0, vs.y)]),
			PackedColorArray([top, top, bot, bot]))
	var tex := Tex.art("bg")
	if tex != null:
		# 화면을 덮도록 (비율 유지, 넘치는 쪽을 자른다)
		var ts := tex.get_size()
		var k := maxf(vs.x / ts.x, vs.y / ts.y)
		var sz := ts * k
		draw_texture_rect(tex, Rect2((vs - sz) * 0.5, sz), false, Color(1, 1, 1, 0.9))
	for k in 9:
		var p := Vector2(fposmod(k * 173.0 + t * (8 + k * 3), vs.x + 200) - 100,
				fposmod(k * 311.0 - t * (14 + k * 2), vs.y + 200) - 100)
		draw_circle(p, 30 + k * 9, Color(1, 1, 1, 0.07))


func _draw_fx() -> void:
	fx.draw(fx_layer)
	if scr != Scr.GAME:
		return
	var glow := Tex.fx("fx_glow")
	if fever_t > 0.0:
		var a := 0.35 + 0.15 * sin(t * 8.0)
		for k in 4:
			var c := Vector2(vs.x * float(k % 2), vs.y * float(k / 2))
			var s := vs.x * 0.9
			fx_layer.draw_texture_rect(glow, Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), false,
					P.a(P.RAINBOW[(k + int(t * 4)) % 6], a))
	var warn := _ta() and time_left < D.WARN_T
	if not _ta() and play.moves_left <= 3:
		warn = true
	if _playing() and warn:
		var a := (0.5 + 0.5 * sin(t * TAU * 2.0)) * 0.45
		for k in 4:
			var c := Vector2(vs.x * float(k % 2), vs.y * float(k / 2))
			var s := vs.x * 0.8
			fx_layer.draw_texture_rect(glow, Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), false,
					P.a(P.WARN, a))


## 단추. 밝은 바탕이면 글자를 진하게, 어두운 바탕이면 흰 글자에 테두리.
## 단추 — 다섯 게임 같은 입체 단추(UiKit). 처음 화면 다음 화면들도 같은 모양이어야 한다(사용자 지적 11-08).
func _btn(ci: CanvasItem, r: Rect2, label: String, fill: Color, size: float = 40.0) -> void:
	UiKit.plain(ci, r, label, fill, "jelly", t, true, size)


func _side_panel(ci: CanvasItem, k: int) -> Rect2:
	# 화면 높이를 다 채운 반투명 보라 상자를 뺐다 — 글자는 테두리로 읽힌다(docs/ai-look-overhaul.md #5 · #32)
	return _side_rect(k)


## 가로 화면 타임 어택 — 왼쪽 점수 · 최고 · 남은 시간, 오른쪽 피버 · 콤보.
const SIDE_INK := Color8(96, 48, 122)   ## 옆 칸 글자 — 상자 없이 밝은 배경 위에 바로 쓴다


func _draw_hud_ta_wide(ci: CanvasItem) -> void:
	var l := _side_panel(ci, 0)
	var cx := l.get_center().x
	G2.text_mid(ci, Vector2(cx, l.position.y + 40), "점수", 24, SIDE_INK)
	G2.text_mid(ci, Vector2(cx, l.position.y + 96), P.n(int(roundf(shown))), 56, SIDE_INK)
	G2.text_mid(ci, Vector2(cx, l.position.y + 150), "최고 " + P.n(Sv.best), 24, SIDE_INK)
	var bar := Rect2(l.position.x + 20, l.position.y + 200, l.size.x - 40, 30)
	G2.panel(ci, bar, Color(0, 0, 0, 0.25), Color(1, 1, 1, 0.7), 2.5, 15)
	var k := time_left / game_t
	if k > 0.0:
		var fc := Color8(110, 220, 120).lerp(Color8(255, 210, 60), smoothstep(0.6, 0.3, k))
		fc = fc.lerp(P.WARN, smoothstep(0.25, 0.1, k))
		G2.panel(ci, Rect2(bar.position + Vector2(3, 3), Vector2((bar.size.x - 6) * k, bar.size.y - 6)), fc,
				Color(), 0.0, 12)
	G2.text_mid(ci, bar.get_center(), "%d" % ceili(time_left), 24, SIDE_INK)
	var r := _side_panel(ci, 1)
	var rx := r.get_center().x
	var fb := Rect2(r.position.x + 20, r.position.y + 60, r.size.x - 40, 30)
	G2.panel(ci, fb, Color(0, 0, 0, 0.25), Color(1, 1, 1, 0.7), 2.5, 15)
	if fever > 0.0:
		var fcol := P.FEVER if fever_t <= 0.0 else Color.from_hsv(fposmod(t * 1.5, 1.0), 0.55, 1.0)
		G2.panel(ci, Rect2(fb.position + Vector2(3, 3), Vector2((fb.size.x - 6) * fever, fb.size.y - 6)),
				fcol, Color(), 0.0, 12)
	G2.text_mid(ci, fb.get_center(), "피버  x%d" % D.FEVER_MUL if fever_t > 0.0 else "피버", 24, SIDE_INK)
	if combo >= 2:
		G2.text_mid(ci, Vector2(rx, fb.end.y + 60), "콤보 %d" % combo, 40, P.GOLD, 10)


## 가로 화면 스테이지 — 왼쪽 스테이지 번호 · 이동 수 · 미션, 오른쪽 점수 · 별.
func _draw_hud_stage_wide(ci: CanvasItem) -> void:
	var l := _side_panel(ci, 0)
	var cx := l.get_center().x
	G2.text_mid(ci, Vector2(cx, l.position.y + 36), "스테이지 %d" % play.stage.id, 32, SIDE_INK)
	var mc := Vector2(cx, l.position.y + 130)
	var low := play.moves_left <= 5
	ci.draw_circle(mc, 54, P.INK)
	ci.draw_circle(mc, 48, P.WARN if low and fmod(t, 0.8) < 0.4 else Color8(255, 255, 255, 235))
	G2.text_mid(ci, mc + Vector2(0, -6), str(play.moves_left), 46, P.INK)
	G2.text_mid(ci, mc + Vector2(0, 30), "이동", 20, P.INK)
	G2.text_mid(ci, Vector2(cx, l.position.y + 220), "미션", 24, SIDE_INK)
	var n := play.goals.size()
	var gh := minf(84.0, (l.end.y - l.position.y - 270.0) / maxf(1, n))
	for k in n:
		var g: Dictionary = play.goals[k]
		var p := Vector2(l.position.x + 70, l.position.y + 280 + k * gh)
		Art.goal_icon(ci, p, 28, g, t)
		var left := play.left(g)
		var q := Vector2(l.end.x - 70, p.y)
		if left <= 0:
			ci.draw_circle(q, 18, Color8(90, 200, 100))
			ci.draw_polyline(PackedVector2Array([q + Vector2(-9, 0), q + Vector2(-2, 7), q + Vector2(9, -7)]),
					Color(1, 1, 1), 5.0, true)
		else:
			G2.text_mid(ci, q, P.n(left), 34, SIDE_INK)
	var r := _side_panel(ci, 1)
	var rx := r.get_center().x
	G2.text_mid(ci, Vector2(rx, r.position.y + 40), "점수", 24, SIDE_INK)
	G2.text_mid(ci, Vector2(rx, r.position.y + 96), P.n(int(roundf(shown))), 48, SIDE_INK)
	var marks := play.star_marks()
	var top := float(marks[1]) * 1.15
	var bar := Rect2(r.position.x + 24, r.position.y + 150, r.size.x - 48, 20)
	G2.panel(ci, bar, Color(0, 0, 0, 0.3), Color(1, 1, 1, 0.7), 2.0, 10)
	G2.panel(ci, Rect2(bar.position, Vector2(bar.size.x * clampf(shown / top, 0, 1), bar.size.y)), P.GOLD,
			Color(), 0.0, 10)
	for k in 2:
		var mx := bar.position.x + bar.size.x * float(marks[k]) / top
		Art.star(ci, Vector2(mx, bar.end.y + 22), 15, shown >= float(marks[k]))


func _draw_hud_ta(ci: CanvasItem) -> void:
	if wide():
		_draw_hud_ta_wide(ci)
		return
	var cx := vs.x * 0.5
	var y0 := origin.y - 200
	G2.text_mid(ci, Vector2(cx, y0 + 50), P.n(int(roundf(shown))), 66, P.SCORE, 16)
	G2.text_mid(ci, Vector2(cx, y0 + 100), "최고 " + P.n(Sv.best), 26, Color(1, 1, 1, 0.9), 8)
	var bar := Rect2(40, y0 + 130, vs.x - 80, 26)
	G2.panel(ci, bar, Color(0, 0, 0, 0.25), Color(1, 1, 1, 0.7), 2.5, 13)
	var k := time_left / game_t
	if k > 0.0:
		var fc := Color8(110, 220, 120).lerp(Color8(255, 210, 60), smoothstep(0.6, 0.3, k))
		fc = fc.lerp(P.WARN, smoothstep(0.25, 0.1, k))
		G2.panel(ci, Rect2(bar.position + Vector2(3, 3), Vector2((bar.size.x - 6) * k, bar.size.y - 6)), fc,
				Color(), 0.0, 10)
	G2.text_mid(ci, bar.get_center(), "%d" % ceili(time_left), 24, Color(1, 1, 1), 7)
	var br := _board_rect()
	var fb := Rect2(br.position.x, br.end.y + 34, br.size.x, 30)
	G2.panel(ci, fb, Color(0, 0, 0, 0.25), Color(1, 1, 1, 0.7), 2.5, 15)
	if fever > 0.0:
		var fcol := P.FEVER if fever_t <= 0.0 else Color.from_hsv(fposmod(t * 1.5, 1.0), 0.55, 1.0)
		G2.panel(ci, Rect2(fb.position + Vector2(3, 3), Vector2((fb.size.x - 6) * fever, fb.size.y - 6)),
				fcol, Color(), 0.0, 12)
	G2.text_mid(ci, fb.get_center(), "피버  x%d" % D.FEVER_MUL if fever_t > 0.0 else "피버", 24, Color(1, 1, 1), 7)
	if combo >= 2:
		G2.text_mid(ci, Vector2(br.end.x - 60, fb.end.y + 40), "콤보 %d" % combo, 30, P.GOLD, 9)


## 스테이지 HUD — 왼쪽 이동 수, 가운데 미션, 오른쪽 점수와 별.
func _draw_hud_stage(ci: CanvasItem) -> void:
	if wide():
		_draw_hud_stage_wide(ci)
		return
	var y := origin.y - 120
	G2.text_mid(ci, Vector2(vs.x * 0.5, 44), "스테이지 %d" % play.stage.id, 34, Color(1, 1, 1), 9)
	var mc := Vector2(78, y)
	var low := play.moves_left <= 5
	ci.draw_circle(mc, 54, P.INK)
	ci.draw_circle(mc, 48, P.WARN if low and fmod(t, 0.8) < 0.4 else Color8(255, 255, 255, 235))
	G2.text_mid(ci, mc + Vector2(0, -6), str(play.moves_left), 46, P.INK)
	G2.text_mid(ci, mc + Vector2(0, 30), "이동", 20, P.INK)
	var n := play.goals.size()
	var gw := minf(120.0, (vs.x - 330) / maxf(1, n))
	for k in n:
		var g: Dictionary = play.goals[k]
		var p := Vector2(vs.x * 0.5 + (k - (n - 1) * 0.5) * gw, y - 14)
		Art.goal_icon(ci, p, 30, g, t)
		var left := play.left(g)
		if left <= 0:
			ci.draw_circle(p + Vector2(22, 26), 17, Color8(90, 200, 100))
			ci.draw_polyline(PackedVector2Array([p + Vector2(13, 26), p + Vector2(20, 33), p + Vector2(31, 19)]),
					Color(1, 1, 1), 5.0, true)
		else:
			G2.text_mid(ci, p + Vector2(0, 50), P.n(left), 30, Color(1, 1, 1), 8)
	var sx := vs.x - 150
	G2.text_mid(ci, Vector2(sx + 60, y - 30), P.n(int(roundf(shown))), 34, Color(1, 1, 1), 9)
	var marks := play.star_marks()
	var top := float(marks[1]) * 1.15
	var bar := Rect2(sx, y + 4, 120, 16)
	G2.panel(ci, bar, Color(0, 0, 0, 0.3), Color(1, 1, 1, 0.7), 2.0, 8)
	G2.panel(ci, Rect2(bar.position, Vector2(bar.size.x * clampf(shown / top, 0, 1), bar.size.y)), P.GOLD,
			Color(), 0.0, 8)
	for k in 2:
		var mx := bar.position.x + bar.size.x * float(marks[k]) / top
		Art.star(ci, Vector2(mx, bar.end.y + 16), 12, shown >= float(marks[k]))


func _goal_text(g: Dictionary) -> String:
	match g.type:
		"score":
			return "%s점을 내세요" % P.n(g.need)
		"collect":
			return "%s 젤리 %d개 모으기" % [D.NAMES[g.color], g.need]
		"sugar":
			return "설탕막을 모두 깨세요"
		"box":
			return "쿠키 상자를 모두 부수세요"
		"choco":
			return "초콜릿을 모두 치우세요"
		"ice":
			return "얼음을 모두 깨세요"
		"chain":
			return "사슬을 모두 푸세요"
		"fruit":
			return "열매 %d개를 맨 아래로" % g.need
		"monster":
			return "몬스터를 모두 쓰러뜨리세요"
		"capsule":
			return "캡슐을 모두 깨세요"
		"lock":
			return "자물쇠를 모두 여세요"
		"web":
			return "거미줄을 모두 걷으세요"
		"mole":
			return "두더지를 모두 잡으세요"
		"fire":
			return "모닥불을 한꺼번에 모두 켜세요"
		"paint":
			return "판을 모두 칠하세요"
		"jar":
			return "색 그릇을 모두 채우세요"
		"cloud":
			return "구름을 모두 걷으세요"
	return ""


func _draw_intro(ci: CanvasItem) -> void:
	ci.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.1, 0.03, 0.2, 0.4))
	var n := play.goals.size()
	# 이 판에서 처음 나오는 장애물 — 이름을 적고 어디서 설명을 보는지 알려 준다
	var fresh := []
	for e in Guide.in_stage(play.stage):
		if Guide.first(e.key) == play.stage.id:
			fresh.append(e.name)
	# 가로 화면이면 판 순위를 창 오른쪽에 — 아래로 붙이면 창이 화면 높이를 넘는다
	var side := wide() and Net.enabled
	var h := 310.0 + n * 84.0 + (70.0 if not fresh.is_empty() else 0.0) + (196.0 if Net.enabled and not side else 0.0)
	var pw := 580.0 + (480.0 if side else 0.0)
	var pr := Rect2(vs.x * 0.5 - pw * 0.5, vs.y * 0.5 - h * 0.5, pw, h)
	var cx := pr.position.x + 290.0
	G2.panel(ci, pr, Color(1, 1, 1, 0.95), P.INK, 4.0, 36)
	G2.text_mid(ci, Vector2(cx, pr.position.y + 60), "스테이지 %d" % play.stage.id, 52, P.FEVER, 10)
	for k in n:
		var g: Dictionary = play.goals[k]
		var y := pr.position.y + 140 + k * 84
		Art.goal_icon(ci, Vector2(pr.position.x + 80, y), 30, g, t)
		G2.text_mid(ci, Vector2(pr.position.x + 330, y), _goal_text(g), 32, P.INK)
	if side:
		_draw_stage_rank(ci, Rect2(pr.position.x + 590, pr.position.y + 40, 430, 180), 3)
	elif Net.enabled:
		# 깨기 전에도 이 판 순위를 본다 — 판을 열 때 받아 둔 것(Net.prefetch_stage)
		_draw_stage_rank(ci, Rect2(pr.position.x + 40, pr.position.y + 100 + n * 84, pr.size.x - 80, 180), 3)
	if not fresh.is_empty():
		G2.text_mid(ci, Vector2(cx, pr.end.y - 212), "새 장애물: " + ", ".join(fresh), 30, P.FEVER, 0.0)
		G2.text_mid(ci, Vector2(cx, pr.end.y - 176), "설명은 오른쪽 위 [장애물] 단추", 22, P.a(P.INK, 0.7))
	G2.text_mid(ci, Vector2(cx, pr.end.y - 142), "이동 %d번" % play.moves_left, 36, P.INK)
	var marks := play.star_marks()
	Art.star(ci, Vector2(pr.position.x + 92, pr.end.y - 92), 14, true)
	G2.text_mid(ci, Vector2(cx + 10, pr.end.y - 92),
			"셋 %s점,  남은 이동 하나당 +%d" % [P.n(int(marks[1])), D.BONUS_MOVE_PTS], 26, P.INK)
	var a := 0.55 + 0.45 * sin(t * 4.0)
	G2.text_mid(ci, Vector2(cx, pr.end.y - 40), "눌러서 시작", 34, P.a(P.FEVER, a))

func _draw_result(ci: CanvasItem) -> void:
	ci.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.1, 0.03, 0.2, 0.45))
	var pr := _result_rect()
	G2.panel(ci, pr, Color(1, 1, 1, 0.94), P.INK, 4.0, 36)
	var cx := _res_cx()
	if _rank_box():
		if wide():
			_draw_stage_rank(ci, Rect2(pr.position.x + 570, pr.position.y + 60, pr.size.x - 600, 262))
		else:
			_draw_stage_rank(ci, Rect2(pr.position.x + 30, pr.position.y + 430, pr.size.x - 60, 262))
	if st == St.WIN:
		G2.text_mid(ci, Vector2(cx, pr.position.y + 66), "성공!", 66, P.FEVER, 12)
		for k in 3:
			var pop := G2.out_back(clampf((state_t - 0.3 - k * 0.25) * 3.0, 0.0, 1.0))
			var big := 1.25 if k == 1 else 1.0
			Art.star(ci, Vector2(cx + (k - 1) * 120, pr.position.y + 170 - (14 if k == 1 else 0)),
					46 * big * maxf(pop, 0.6), k < result_stars and pop > 0.0)
		G2.text_mid(ci, Vector2(cx, pr.position.y + 290), P.n(play.score), 76, P.GOLD, 14)
		if new_best:
			G2.text_mid(ci, Vector2(cx, pr.position.y + 360), "최고 기록!", 36, P.FEVER, 8)
		if result_stars < 3:
			var next := int(play.star_marks()[result_stars - 1])
			G2.text_mid(ci, Vector2(cx, pr.position.y + 400),
					"별 %d개까지 %s점, 이동을 더 남기고 깨 보세요" % [result_stars + 1, P.n(maxi(0, next - play.score))], 24, P.INK)
	else:
		G2.text_mid(ci, Vector2(cx, pr.position.y + 66), "아쉬워요", 62, P.INK)
		var n := play.goals.size()
		for k in n:
			var g: Dictionary = play.goals[k]
			var p := Vector2(cx + (k - (n - 1) * 0.5) * 140, pr.position.y + 200)
			Art.goal_icon(ci, p, 40, g, t)
			var left := play.left(g)
			G2.text_mid(ci, p + Vector2(0, 66), "남음 %s" % P.n(left) if left > 0 else "완료", 30,
					P.WARN if left > 0 else Color8(70, 170, 80))
		G2.text_mid(ci, Vector2(cx, pr.position.y + 340), "이동을 다 썼어요", 34, P.INK)
	var last := stage_n + 1 >= Stages.count()
	_btn(ci, _panel_btn(0), ("목록" if last else "다음") if st == St.WIN else "다시 하기", Color8(110, 214, 92))
	if st == St.WIN:
		_btn(ci, _panel_btn(1), "다시", Color8(255, 180, 70), 32)
	_btn(ci, _panel_btn(2), "목록", Color8(150, 150, 220), 32)


func _draw_over(ci: CanvasItem) -> void:
	ci.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.1, 0.03, 0.2, 0.45))
	var pr := Rect2(vs.x * 0.5 - 280, vs.y * 0.5 - 260, 560, 620)
	G2.panel(ci, pr, Color(1, 1, 1, 0.92), P.INK, 4.0, 36)
	var cx := vs.x * 0.5
	G2.text_mid(ci, Vector2(cx, pr.position.y + 70), "끝!", 64, P.FEVER, 12)
	G2.text_mid(ci, Vector2(cx, pr.position.y + 190), P.n(play.score), 92, P.GOLD, 16)
	if new_best:
		var s := 1.0 + 0.08 * sin(t * 8.0)
		G2.text_mid(ci, Vector2(cx, pr.position.y + 280), "최고 기록!", 46 * s, P.FEVER, 12)
	else:
		G2.text_mid(ci, Vector2(cx, pr.position.y + 280), "최고 " + P.n(Sv.best), 34, P.INK)
	_btn(ci, _panel_btn(0), "다시 하기", Color8(110, 214, 92))
	_btn(ci, _panel_btn(2), "처음", Color8(150, 150, 220), 32)


func _draw_title(ci: CanvasItem) -> void:
	# 게임 이름 — 다섯 게임 같은 방식(UiKit.title)
	var below := UiKit.title(ci, vs, "jelly", "젤리팝", "같은 젤리 셋을 이어 터뜨리세요", t)
	# 여섯 종을 한 줄로 — 무엇을 맞추는 게임인지 첫 화면에서 보인다
	var r := minf(vs.x / 16.0, 46.0)
	for k in 6:
		var p := Vector2(_title_x() + (k - 2.5) * r * 2.4, below + 130.0 if wide() else vs.y * 0.44)
		var hop := absf(sin(t * 3.4 + k * 0.7))
		var sq := Vector2(1.0 + (1.0 - hop) * 0.12, 1.0 - (1.0 - hop) * 0.12)
		Art.jelly(ci, p - Vector2(0, hop * r * 0.9), r, k, D.SP_NONE, Art.Face.HAPPY, Vector2.ZERO,
				false, sq, 0.0, 0.0, t + k)
	var labels := ["모험  %d / %d" % [mini(Sv.unlocked(), Stages.count()), Stages.count()], "타임 어택", "장애물 도감",
			"좋은 젤리 도감", "순위"]
	var fills := [Color8(110, 214, 92), Color8(255, 130, 190), Color8(120, 170, 255), Color8(255, 190, 80),
			Color8(190, 140, 255)]
	for k in TITLE_N:
		var rr := _title_btn(k)
		if k == title_sel:
			G2.panel(ci, rr.grow(8), Color(1, 1, 1, 0.35 + 0.15 * sin(t * 5.0)), Color(), 0.0, 36)
		if k == 0:
			UiKit.button(ci, vs, "start", "jelly", t, labels[0])   # 모험 = 시작(다섯 게임 같은 단추)
		else:
			UiKit.menu(ci, rr, labels[k], fills[k], "jelly", t)    # 메뉴 — 다섯 게임 같은 단추, 색만 젤리팝 것
	if Sv.total_stars() > 0 or Sv.best > 0:   # 아직 아무것도 안 했으면 "별 0 / 600" 을 보이지 않는다(#37)
		UiKit.record_line(ci, vs, "별 %d / %d%s" % [Sv.total_stars(), Stages.count() * 3, ("   타임 어택 최고 " + P.n(Sv.best)) if Sv.best > 0 else ""])
	UiKit.button(ci, vs, "vol", "jelly", t)
	UiKit.button(ci, vs, "hub", "jelly", t)
	UiKit.plain(ci, _rules_rect(), "규칙", UiKit.theme("jelly").vol, "jelly", t, true, 24)
	if Sv.all_open:
		G2.text_mid(ci, Vector2(vs.x * 0.5, 100), "테스트 빌드: 모든 스테이지 열림", 26, P.WARN, 7)
		_btn(ci, _wipe_btn(), "한 번 더 누르면 지워요" if wipe_armed > 0.0 else "기록 지우기",
				P.WARN if wipe_armed > 0.0 else Color8(150, 150, 170), 26)
	rules.draw(ci, vs, t)


func _draw_map(ci: CanvasItem) -> void:
	G2.text_mid(ci, Vector2(vs.x * 0.5, 110), "모험", 64, Color(1, 1, 1), 14)
	_btn(ci, _back_rect(), "뒤로", Color(1, 1, 1, 0.85), 26)
	_btn(ci, _guide_btn(), "도감", Color8(120, 170, 255), 26)
	var open := Sv.unlocked()
	var pg := _map_page()
	G2.text_mid(ci, Vector2(vs.x * 0.5, 165), "%d ~ %d  %s" % [pg * MAP_PAGE + 1, mini((pg + 1) * MAP_PAGE, Stages.count()),
			_page_name(pg)], 30, Color(1, 1, 1), 8)
	var page_col: Array = [Color8(90, 180, 255), Color8(255, 130, 190), Color8(120, 210, 140), Color8(255, 170, 90)]
	for n in range(pg * MAP_PAGE, mini((pg + 1) * MAP_PAGE, Stages.count())):
		var r := _map_rect(n)
		var id := n + 1
		var locked := n >= open
		var fill: Color = Color8(150, 150, 170) if locked else page_col[pg % page_col.size()]
		if n == map_sel:
			G2.panel(ci, r.grow(7), Color(1, 1, 1, 0.4 + 0.2 * sin(t * 6.0)), Color(), 0.0, 24)
		G2.panel(ci, r, fill, P.INK, 3.0, 20)
		G2.text_mid(ci, r.get_center() - Vector2(0, r.size.y * 0.1), str(id), r.size.y * 0.42,
				Color(1, 1, 1, 0.6) if locked else Color(1, 1, 1), 0.0 if locked else 6.0)
		if not locked:
			var s := int(Sv.stars.get(id, 0))
			for k in 3:
				Art.star(ci, r.position + Vector2(r.size.x * (0.25 + 0.25 * k), r.size.y * 0.84), r.size.x * 0.1,
						k < s)
		# 블록 첫 판 — 여기서 처음 나오는 장애물을 귀퉁이에 작게
		if n % StageGen.BLOCK == 0 and StageGen.intro_of(id) != "":
			Guide.icon(ci, StageGen.intro_of(id), r.position + Vector2(r.size.x * 0.06, r.size.y * 0.08), r.size.x * 0.17, t)
	# 쪽 넘김 — 글꼴에 화살표가 없어서 세모를 직접 그린다
	for k in 2:
		var on := (k == 0 and pg > 0) or (k == 1 and pg < _pages() - 1)
		var br := _page_btn(k)
		G2.panel(ci, br, Color(1, 1, 1, 0.85 if on else 0.3), P.INK, 3.0, 24)
		var c := br.get_center()
		var s := 1.0 if k == 1 else -1.0
		ci.draw_colored_polygon(PackedVector2Array([c + Vector2(s * 18, 0), c + Vector2(-s * 12, -18), c + Vector2(-s * 12, 18)]),
				P.INK if on else Color(0, 0, 0, 0.25))
	G2.text_mid(ci, Vector2(vs.x * 0.5, vs.y - 90), "%d / %d" % [pg + 1, _pages()], 30, Color(1, 1, 1), 8)


## 장애물 도감 — 처음 만나는 순서대로, 한 쪽에 PER_PAGE 개.
func _draw_guide(ci: CanvasItem) -> void:
	var head := guide_title
	if guide_open:
		head = "새 장애물!" if guide_fresh else "이 판의 장애물"
	G2.text_mid(ci, Vector2(vs.x * 0.5, 110), head, 60, Color(1, 1, 1), 14)
	_btn(ci, _close_rect(), "닫기", Color(1, 1, 1, 0.85), 26)
	var list := guide_list
	var f := P.font()
	for k in Guide.PER_PAGE:
		var n := guide_page * Guide.PER_PAGE + k
		if n >= list.size():
			break
		var e: Dictionary = list[n]
		var row := _guide_row(k)
		G2.panel(ci, row, Color(1, 1, 1, 0.88), P.INK, 3.0, 22)
		var r := row.size.y * 0.3
		Guide.icon_entry(ci, e, Vector2(row.position.x + row.size.y * 0.55, row.get_center().y), r, t + n)
		var x := row.position.x + row.size.y * 1.1
		var y := row.position.y
		# 글자 자리 · 크기는 줄 높이(세로 화면 기준 114)에 비례 — 가로 화면은 두 단이라 줄이 낮다
		var sc := minf(1.0, row.size.y / 114.0)
		ci.draw_string(f, Vector2(x, y + 38 * sc), e.name, HORIZONTAL_ALIGNMENT_LEFT, -1, int(30 * sc), P.INK)
		var first := Guide.first(e.key)
		if first > 0:
			var tag := "%d번부터" % first
			ci.draw_string(f, Vector2(row.end.x - 16 - f.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, int(22 * sc)).x, y + 36 * sc),
					tag, HORIZONTAL_ALIGNMENT_LEFT, -1, int(22 * sc), P.FEVER)
		for j in e.lines.size():
			ci.draw_string(f, Vector2(x, y + (62 + j * 24) * sc), e.lines[j], HORIZONTAL_ALIGNMENT_LEFT, -1, int(22 * sc),
					P.a(P.INK, 0.85))
	# 쪽 넘김 — 공통 도감 창과 같은 자리 · 같은 이름(이전 / 다음), 더 넘길 쪽이 없으면 안 그린다
	var np := Guide.pages(list)
	for k in 2:
		if (k == 0 and guide_page > 0) or (k == 1 and guide_page < np - 1):
			_btn(ci, _guide_nav(k), "이전" if k == 0 else "다음", Color(1, 1, 1, 0.85), 26)
	if np > 1:
		G2.text_mid(ci, Vector2(vs.x * 0.5, _guide_nav(0).get_center().y), "%d / %d" % [guide_page + 1, np], 24, Color(1, 1, 1), 7)


## 순위 — 구글 시트에서 받아 온 위 30명. 내 줄은 금색.
func _draw_rank(ci: CanvasItem) -> void:
	G2.text_mid(ci, Vector2(vs.x * 0.5, 110), "순위", 64, Color(1, 1, 1), 14)
	_btn(ci, _close_rect(), "닫기", Color(1, 1, 1, 0.85), 26)
	var tabs := ["타임 어택", "모험 점수"]
	for k in 2:
		_btn(ci, _rank_btn(k), tabs[k], Color8(255, 130, 190) if k == rank_tab else Color(1, 1, 1, 0.5), 30)
	var msg := ""
	if not Net.enabled:
		msg = "순위 서버가 연결되지 않은 판이에요"
	elif Net.board_state == "loading" or Net.board_state == "":
		msg = "불러오는 중..."
	elif Net.board_state == "fail":
		msg = "순위를 못 불러왔어요 (인터넷 확인)"
	if msg != "":
		G2.text_mid(ci, Vector2(vs.x * 0.5, vs.y * 0.45), msg, 32, Color(1, 1, 1), 8)
	else:
		var b: Dictionary = Net.board.get("ta" if rank_tab == 0 else "adv", {})
		var top: Array = b.get("top", [])
		if top.is_empty():
			G2.text_mid(ci, Vector2(vs.x * 0.5, vs.y * 0.45), "아직 기록이 없어요", 32, Color(1, 1, 1), 8)
		var f := P.font()
		for k in mini(top.size(), _rank_rows()):
			var row: Array = top[k]
			var r := _rank_row(k)
			var me := bool(row[2]) if row.size() > 2 else false
			G2.panel(ci, r, P.GOLD if me else Color(1, 1, 1, 0.85), P.INK, 2.0, 12)
			var y := r.position.y + 29
			ci.draw_string(f, Vector2(r.position.x + 14, y), "%d" % (k + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, P.FEVER)
			ci.draw_string(f, Vector2(r.position.x + 74, y), String(row[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, P.INK)
			var v := P.n(int(row[1]))
			ci.draw_string(f, Vector2(r.end.x - 14 - f.get_string_size(v, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x, y), v,
					HORIZONTAL_ALIGNMENT_LEFT, -1, 26, P.INK)
		var mine := "내 순위 %d / %d" % [int(b.get("me", 0)), int(b.get("total", 0))] if int(b.get("me", 0)) > 0 \
				else "아직 순위에 없어요"
		G2.text_mid(ci, Vector2(vs.x * 0.5, vs.y - 160), mine, 28, Color(1, 1, 1), 8)
	_btn(ci, _rank_btn(2), "이름: " + Sv.name, Color8(120, 170, 255), 26)
	G2.text_mid(ci, Vector2(vs.x * 0.5, vs.y - 30), "판 결과와 이름이 개발자의 기록표로 보내져요", 20, Color(1, 1, 1, 0.8), 5)


## 그 판 순위 — 위 max_rows 줄. 내가 그 밖이면 마지막 줄 자리에 내 줄을 넣는다. 결과 창(5줄)과 시작 창(3줄)이 같이 쓴다.
func _draw_stage_rank(ci: CanvasItem, box: Rect2, max_rows: int = 5) -> void:
	G2.panel(ci, box, Color8(245, 235, 255), P.a(P.INK, 0.5), 2.0, 18)
	var f := P.font()
	var b := Net.stage_board
	var me := int(b.get("me", 0))
	var head := "이 판 순위"
	if Net.stage_state == "ok" and me > 0:
		head += "   내 순위 %d / %d" % [me, int(b.get("total", 0))]
	G2.text_mid(ci, Vector2(box.get_center().x, box.position.y + 26), head, 26, P.FEVER)
	var msg := ""
	if Net.stage_state == "loading":
		msg = "불러오는 중..."
	elif Net.stage_state != "ok":
		msg = "순위를 못 불러왔어요"
	elif (b.get("top", []) as Array).is_empty():
		msg = "아직 기록이 없어요"
	if msg != "":
		G2.text_mid(ci, box.get_center() + Vector2(0, 16), msg, 26, P.a(P.INK, 0.7))
		return
	var top: Array = b.top
	var rows := []
	for k in mini(max_rows, top.size()):
		rows.append([k + 1, top[k]])
	if me > max_rows and me <= top.size():
		rows[max_rows - 1] = [me, top[me - 1]]
	for k in rows.size():
		var r := Rect2(box.position.x + 12, box.position.y + 50 + k * 41, box.size.x - 24, 37)
		var row: Array = rows[k][1]
		var mine := bool(row[2]) if row.size() > 2 else false
		G2.panel(ci, r, P.GOLD if mine else Color(1, 1, 1), P.a(P.INK, 0.4), 1.5, 10)
		var y := r.position.y + 28
		ci.draw_string(f, Vector2(r.position.x + 12, y), str(rows[k][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, P.FEVER)
		ci.draw_string(f, Vector2(r.position.x + 64, y), String(row[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, P.INK)
		var v := P.n(int(row[1]))
		ci.draw_string(f, Vector2(r.end.x - 12 - f.get_string_size(v, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x, y), v,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 24, P.INK)


## 처음 켰을 때 — 이름부터 정한다. 순위 · 결과 창에 나오는 이름이다.
func _name_btn() -> Rect2:
	return Rect2(vs.x * 0.5 - 170, vs.y * 0.62, 340, 84)


func _draw_name(ci: CanvasItem) -> void:
	G2.text_mid(ci, Vector2(vs.x * 0.5, vs.y * 0.3), "어서 오세요!", 72, Color(1, 1, 1), 16)
	G2.text_mid(ci, Vector2(vs.x * 0.5, vs.y * 0.3 + 90), "순위에 쓸 이름을 정해 주세요", 34, Color(1, 1, 1), 9)
	G2.text_mid(ci, Vector2(vs.x * 0.5, vs.y * 0.3 + 140), "10자까지, 나중에 순위 화면에서 바꿀 수 있어요", 24,
			Color(1, 1, 1, 0.9), 7)
	if name_edit == null:
		_btn(ci, _name_btn(), "이름 입력", Color8(110, 214, 92), 40)
	else:
		_btn(ci, _name_btn(), "확인", Color8(110, 214, 92), 40)
		G2.text_mid(ci, Vector2(vs.x * 0.5, _name_btn().end.y + 40), "입력하고 Enter", 24, Color(1, 1, 1, 0.9), 7)


## 처음 화면의 [규칙] 단추 — 음량 왼쪽(아홉 게임 같은 자리).
func _rules_rect() -> Rect2:
	return Rect2(Hub.std_rect("vol", vs).position.x - 150, Hub.std_rect("vol", vs).position.y, 136, Hub.std_rect("vol", vs).size.y)


func _open_rules() -> void:
	rules.show("jelly", "젤리팝 규칙", JellyRules.pages())
