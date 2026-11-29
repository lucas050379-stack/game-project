extends Node2D
## 젤리팝 맨 아래 층: 함께 쓰는 변수 · 레이아웃 · 칸 그림 상태. 위로 main_draw → main_flow → main.gd 가 이어받는다.

enum Scr { TITLE, MAP, GAME, GUIDE, RANK, NAME }
enum St { INTRO, IDLE, SWAP, BACK, POP, FALL, TURN, SHUF, BONUS, WIN, LOSE, OVER }

const MAP_COLS := 5

var scr := Scr.TITLE
var st := St.IDLE
var play: Play
var stage_n := -1          ## 스테이지 번호(0부터). -1 = 타임 어택
var vis := []
var fx := Fx.new()
var t := 0.0
var shake_off := Vector2.ZERO
var map_sel := 0
var wipe_armed := 0.0         ## 테스트 빌드 "기록 지우기"를 한 번 눌렀다 — 이 시간 안에 한 번 더 누르면 지운다

# 레이아웃 — 매 프레임 `_lay()` 가 창 크기에서 다시 잡는다
var vs := Vector2(720, 1280)
var cs := 90.0
var origin := Vector2.ZERO

# ==================== 레이아웃 ====================

func _bw() -> int:
	return play.b.w if play != null else D.W


func _bh() -> int:
	return play.b.h if play != null else D.H


## 가로 화면 — 판을 가운데 높이 가득, 정보(이동 · 미션 · 점수 · 별)는 좌우 SIDE 폭 정보창으로(사용자 결정 11-04).
func wide() -> bool:
	return vs.x > vs.y


const SIDE := 300.0

func _lay() -> void:
	vs = get_viewport_rect().size
	if wide():
		cs = minf((vs.x - SIDE * 2.0) / _bw(), (vs.y - 90.0) / _bh())
		origin = Vector2((vs.x - cs * _bw()) * 0.5, (vs.y - cs * _bh()) * 0.5 + 10.0)
		return
	cs = minf((vs.x - 36.0) / _bw(), vs.y * 0.56 / _bh())
	origin = Vector2((vs.x - cs * _bw()) * 0.5, maxf(vs.y * 0.25, 240.0))


## 가로 화면 좌우 정보창. 0 왼쪽 · 1 오른쪽.
func _side_rect(k: int) -> Rect2:
	var x := 16.0 if k == 0 else vs.x - SIDE + 16.0
	return Rect2(x, 84, SIDE - 32.0, vs.y - 104)


func _board_rect() -> Rect2:
	return Rect2(origin, Vector2(_bw(), _bh()) * cs)


## 벨트 고리마다 칸 중심 좌표를 흐르는 순서대로(닫힌 고리 — 첫 점으로 돌아오지 않음).
## 칸마다 따로 그리면 칸 사이가 끊기고 꺾이는 칸에서 그림이 90° 툭 돌아서, 고리 하나를 이어진 띠로 그린다.
func _belt_loops() -> Array:
	var b := play.b
	var seen := {}
	var loops := []
	var step := [Vector2i.ZERO, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
	for s in b.w * b.h:
		if b.belt[s] <= 0 or b.hole[s] or seen.has(s):
			continue
		var pts := PackedVector2Array()
		var i := s
		while not seen.has(i) and b.belt[i] > 0:
			seen[i] = true
			pts.append(origin + shake_off + (_cell_xy(i) + Vector2(0.5, 0.5)) * cs)
			var d: Vector2i = step[b.belt[i]]
			var nx := i % b.w + d.x
			var ny := i / b.w + d.y
			if nx < 0 or ny < 0 or nx >= b.w or ny >= b.h:
				break
			i = ny * b.w + nx
		if pts.size() >= 3:
			loops.append(pts)
	return loops


## 칸 좌표(실수) → 화면 중심. 흔들림이 섞여 있다 — 클릭 판정에는 `_cell_at` 을 쓴다.
func _gp(at: Vector2) -> Vector2:
	return origin + shake_off + (at + Vector2(0.5, 0.5)) * cs


func _cell_xy(i: int) -> Vector2:
	return Vector2(i % _bw(), i / _bw())


func _cell_at(p: Vector2) -> int:
	var l := (p - origin) / cs
	if l.x < 0 or l.y < 0 or l.x >= _bw() or l.y >= _bh():
		return -1
	var i := int(l.y) * _bw() + int(l.x)
	return -1 if play.b.hole[i] else i


## 결과 창 단추. 0 = 주 단추(다음 · 다시), 1 = 다시(이겼을 때만), 2 = 목록.
func _panel_btn(k: int) -> Rect2:
	var y := vs.y * 0.5 + 150
	if _rank_box():
		y = _result_rect().position.y + (450 if wide() else 710)
	var cx := _res_cx()
	match k:
		0:
			return Rect2(cx - 150, y, 300, 80)
		1:
			return Rect2(cx - 150, y + 96, 140, 64)
	# "다시"가 없으면(졌을 때 · 타임 어택) 목록이 가운데로 온다
	if st != St.WIN:
		return Rect2(cx - 70, y + 96, 140, 64)
	return Rect2(cx + 10, y + 96, 140, 64)


## 결과 창 글 · 단추의 가운데 x — 가로 화면에서 순위가 오른쪽에 붙으면 왼쪽 몫의 가운데.
func _res_cx() -> float:
	if _rank_box() and wide():
		return _result_rect().position.x + 280
	return vs.x * 0.5


## 스테이지를 깼고 순위 서버가 있으면 결과 창 안에 그 판 순위를 넣는다(창이 길어진다).
func _rank_box() -> bool:
	return st == St.WIN and not _ta() and Net.enabled


## 결과 창. 그리기와 단추 자리(_panel_btn)가 같이 본다.
func _result_rect() -> Rect2:
	if _rank_box():
		if wide():
			# 가로 화면 — 높이가 모자라서 순위를 아래가 아니라 오른쪽에 둔다
			return Rect2(vs.x * 0.5 - 520, vs.y * 0.5 - 330, 1040, 660)
		return Rect2(vs.x * 0.5 - 280, vs.y * 0.5 - 470, 560, 940)
	return Rect2(vs.x * 0.5 - 280, vs.y * 0.5 - 300 if wide() else vs.y * 0.5 - 280, 560, 640)


func _back_rect() -> Rect2:
	return Rect2(18, 18, 112, 52)


## 도감 · 순위 화면의 "닫기" 와 쪽 넘김 — 다른 게임의 공통 도감 창(UiBook)과 같은 자리(오른쪽 위 · 아래 가운데).
## 예전에는 젤리팝만 닫기가 왼쪽 위, 쪽 넘김이 세모 단추였다.
var _bk := UiBook.new()


func _close_rect() -> Rect2:
	return _bk.close_rect(vs)


func _guide_nav(k: int) -> Rect2:
	return _bk.nav_rect(vs, k)


## 판에서 음량 창을 여는 단추 — 오른쪽 위 표준 자리(다른 게임과 같은 자리). "장애물" 단추가 그 왼쪽으로 비켰다.
func _vol_play_btn() -> Rect2:
	return Hub.std_rect("vol", vs)


## 처음 화면 단추. 0(모험 = 시작)은 다섯 게임 같은 자리(오른쪽 아래 · `Hub.std_rect`), 나머지는 세로 줄.
func _title_btn(k: int) -> Rect2:
	if k == 0:
		return Hub.std_rect("start", vs)
	# 나머지는 오른쪽 메뉴 줄 — 다섯 게임 같은 크기 · 간격(UiKit.menu_rect)
	return UiKit.menu_rect(vs, k - 1)


## 처음 화면 제목 · 젤리 줄의 가운데 x.
func _title_x() -> float:
	return vs.x * 0.3 if wide() else vs.x * 0.5


## 처음 화면 위쪽 소리 단추. 0 = 음악, 1 = 효과음.
## 테스트 빌드 처음 화면 맨 아래 — 점수 기록 지우기. 정식판에는 없다.
func _wipe_btn() -> Rect2:
	if not Sv.all_open:
		return Rect2()
	return Rect2(vs.x * 0.5 - 150, vs.y - 86, 300, 60)


## 기록 지우기 — 되돌릴 수 없으니 한 번 더 눌러야 지운다(3초 안에).
func _wipe_press() -> void:
	if wipe_armed > 0.0:
		wipe_armed = 0.0
		Sv.wipe_records()
		Snd.play("bad")
		fx.text(Vector2(vs.x * 0.5, vs.y * 0.45), "기록을 지웠어요", 50, P.WARN, 12, 1.4)
	else:
		wipe_armed = 3.0


## 0 = "음량" 단추(전체 · 효과음 · 배경음 창을 연다 — `Vol`). 1 은 예전 효과음 단추 자리로, 지금은 없다.
func _sound_btn(k: int) -> Rect2:
	return Hub.std_rect("vol", vs) if k == 0 else Rect2()


## 처음 화면 왼쪽 위 — 미니게임 고르는 화면으로(다섯 게임 같은 자리).
func _hub_btn() -> Rect2:
	return Hub.std_rect("hub", vs)


## 순위 화면: 0 · 1 = 탭, 2 = 이름 바꾸기
func _rank_btn(k: int) -> Rect2:
	if k < 2:
		return Rect2(vs.x * 0.5 - 250 + k * 255, 170, 245, 64)
	return Rect2(vs.x * 0.5 - 130, vs.y - 120, 260, 64)


func _rank_row(k: int) -> Rect2:
	if wide():
		# 가로 화면 — 두 단, 한 단에 RANK_COL 줄
		var cw := (vs.x - 120.0) * 0.5
		return Rect2(40 + (k / RANK_COL) * (cw + 40), 252 + (k % RANK_COL) * 42, cw, 38)
	return Rect2(40, 260 + k * 42, vs.x - 80, 38)


const RANK_COL := 7


## 순위 화면에 보이는 줄 수.
func _rank_rows() -> int:
	return RANK_COL * 2 if wide() else 18


## 모험 목록 오른쪽 위의 도감 단추 — 장애물을 처음 만나는 곳이 여기라서 시작 화면 말고도 둔다.
func _guide_btn() -> Rect2:
	return Rect2(vs.x - 130, 18, 112, 52)


## 도감 한 줄의 자리. 그리기와 (나중의) 클릭이 같이 본다.
func _guide_row(k: int) -> Rect2:
	if wide():
		# 가로 화면 — 두 단으로(한 단에 일곱 줄을 다 넣으면 줄마다 설명이 안 들어간다)
		var per := ceili(Guide.PER_PAGE / 2.0)
		var hw := minf(124.0, (vs.y - 190.0 - 140.0) / per)
		var cw := (vs.x - 72.0) * 0.5
		return Rect2(24 + (k / per) * (cw + 24), 190 + (k % per) * hw, cw, hw - 8)
	var h := minf(124.0, (vs.y - 380) / Guide.PER_PAGE)
	return Rect2(24, 200 + k * h, vs.x - 48, h - 10)


## 스테이지 목록은 쪽마다 MAP_PAGE 개 — 다섯 줄 × 다섯 칸, **한 줄이 장애물 하나의 5판 블록**(StageGen.BLOCK).
## MAP_COLS 와 BLOCK 이 같아야 줄과 블록이 맞는다.
const MAP_PAGE := 25


## 쪽 제목 — 그 쪽에서 처음 나오는 장애물의 첫 이름 ~ 끝 이름
func _page_name(pg: int) -> String:
	var names := []
	for n in range(pg * MAP_PAGE, mini((pg + 1) * MAP_PAGE, Stages.count()), StageGen.BLOCK):
		var key := StageGen.intro_of(n + 1)
		if key == "":
			names.append("마무리")
		else:
			for e in Guide.ENTRIES:
				if e.key == key:
					names.append(e.name)
	if names.is_empty():
		return ""
	return names[0] if names.size() == 1 else "%s ~ %s" % [names[0], names[-1]]


func _map_page() -> int:
	return map_sel / MAP_PAGE


## n 번 스테이지 단추 자리. 지금 쪽에 없는 번호는 빈 사각형.
func _map_rect(n: int) -> Rect2:
	if n / MAP_PAGE != _map_page():
		return Rect2()
	var k := n % MAP_PAGE
	var rows := ceilf(MAP_PAGE / float(MAP_COLS))
	if wide():
		# 가로 화면 — 높이가 모자라서 칸 크기를 줄 높이에서 거꾸로 낸다(가로로 넓게 벌리면 줄끼리 겹친다)
		var rh := (vs.y - 210.0 - 150.0) / rows
		var h := rh - 10.0
		var w := h / 0.82
		var gx := w * 0.6
		var x0 := (vs.x - (w * MAP_COLS + gx * (MAP_COLS - 1))) * 0.5
		return Rect2(x0 + (k % MAP_COLS) * (w + gx), 210 + (k / MAP_COLS) * rh, w, h)
	var sz := minf(vs.x / (MAP_COLS + 1.2), 108.0)
	var gap := (vs.x - sz * MAP_COLS) / (MAP_COLS + 1)
	var row_h := minf(sz * 1.3, (vs.y - 380) / rows)
	return Rect2(gap + (k % MAP_COLS) * (sz + gap), 210 + (k / MAP_COLS) * row_h, sz, sz * 0.82)


## 쪽 넘김 단추 — 0 앞쪽, 1 뒤쪽.
func _page_btn(k: int) -> Rect2:
	return Rect2(vs.x * 0.5 + (-230 if k == 0 else 130), vs.y - 130, 100, 80)


func _pages() -> int:
	return int(ceil(Stages.count() / float(MAP_PAGE)))

# ==================== 칸 그림 상태 ====================

func _new_vis() -> Dictionary:
	var a := randf() * TAU
	return {"off": Vector2.ZERO, "vy": 0.0, "falling": false, "land": 0.0, "born": 0.0, "sad": 0.0,
			"hurt": 0.0, "fly": Vector2.ZERO, "phase": randf() * TAU,
			"blink": t + randf_range(D.BLINK_GAP.x, D.BLINK_GAP.y), "look": Vector2(cos(a), sin(a)) * randf()}


func _reset_vis() -> void:
	vis.resize(_bw() * _bh())
	for i in vis.size():
		vis[i] = _new_vis()


func _move_vis(from: int, to: int) -> void:
	vis[to] = vis[from]
	vis[from] = _new_vis()


func _swap_vis(a: int, c: int) -> void:
	var tmp = vis[a]
	vis[a] = vis[c]
	vis[c] = tmp

func _playing() -> bool:
	return scr == Scr.GAME and st != St.INTRO and st != St.WIN and st != St.LOSE and st != St.OVER


func _ta() -> bool:
	return stage_n < 0
