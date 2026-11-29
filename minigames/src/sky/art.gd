extends "res://src/sky/art_land.gd"
class_name SaArt

## 스프라이트. art/sky/*.png 가 있으면 그림, 없으면 코드로 그린다(아래 "그림" 절).
##
## 조각(폴리곤 + 그늘 + 외곽선)은 **로컬 좌표에서 한 번만** 만들어 캐시한다.
## 그늘을 매 프레임 [Geometry2D] 로 깎으면 그것만으로 프레임을 먹는다.
## 그릴 때는 draw_set_transform 으로 자리·각도·배율만 건다.

static var _cache := {}

static func _part(pts, col: Color, lw: float) -> Dictionary:
	var p: PackedVector2Array = pts if pts is PackedVector2Array else SaG2.poly(pts)
	p = _flip(p)
	return {fill = p, col = col, lw = lw, shade = SaG2.shade_of(p)}


static func _pair(out: Array, pts, col: Color, lw: float) -> void:
	var p := SaG2.poly(pts)
	out.append(_part(p, col, lw))
	out.append(_part(SaG2.mirror(p), col, lw))


## 수직 미익 — 위에서 보면 얇은 널빤지
static func _fin(out: Array, x: float, y0: float, y1: float, w: float, col: Color) -> void:
	out.append(_part([[x - w, y0], [x + w, y0 + 0.6], [x + w * 0.8, y1], [x - w * 0.8, y1]],
			col, 0.9))


static func shape(key: String) -> Dictionary:
	if not _cache.has(key):
		_cache[key] = _build(key)
	return _cache[key]


# ==================== 조각 만들기 ====================

## 적기는 아래(+y)를 보고 난다. 도형은 아군과 같은 자세(코가 -y)로 적어 두고
## 이 깃발로 y 를 뒤집는다. **회전으로 뒤집으면 그늘이 반대쪽에서 든다** —
## 그늘은 로컬 x>0 을 깎아 만들기 때문이다.
static var _fy := false


static func _v(x: float, y: float) -> Vector2:
	return Vector2(x, -y if _fy else y)


static func _flip(p: PackedVector2Array) -> PackedVector2Array:
	if not _fy:
		return p
	var out := PackedVector2Array()
	out.resize(p.size())
	for i in p.size():
		out[i] = Vector2(p[i].x, -p[i].y)
	return out


static func _build(key: String) -> Dictionary:
	_fy = false
	var s := {parts = [], canopies = [], props = [], flames = [], turrets = [], glows = [],
			smokes = []}
	match key:
		"craft0":
			var b := SaP.craft(0, 0)
			var d := SaP.craft(0, 1)
			var l := SaP.craft(0, 2)
			var tr := SaP.craft(0, 3)
			_pair(s.parts, [[3.2, -7], [16.5, -2.2], [20, 1.2], [19.4, 4.6], [3.4, 7.6]], b, 1.15)
			_pair(s.parts, [[2.3, 11.5], [8.8, 13.6], [9.2, 16.2], [2.1, 17.4]], d, 1.0)
			s.parts.append(_part([[0, -23], [3.4, -14], [4.2, -2], [3.0, 10], [1.6, 18], [0, 20],
					[-1.6, 18], [-3.0, 10], [-4.2, -2], [-3.4, -14]], b, 1.2))
			s.parts.append(_part([[0, -19], [1.7, -11], [2.1, 2], [1.4, 13], [0, 16],
					[-1.4, 13], [-2.1, 2], [-1.7, -11]], l, 0.85))
			_fin(s.parts, 0, 9, 19, 1.5, d)
			_pair(s.parts, [[1.4, -6], [3.9, -4.4], [3.6, 1.6], [1.4, 2.2]], tr, 0.8)
			s.canopies.append([Vector2(0, -5.2), 2.4, 5.2])
			s.props.append([Vector2(0, -21), 13.0, 17.0])

		"craft1":
			var b1 := SaP.craft(1, 0)
			var d1 := SaP.craft(1, 1)
			s.parts.append(_part([[-21, -1.5], [-13, -4.5], [13, -4.5], [21, -1.5], [21, 2.6],
					[13, 6.8], [-13, 6.8], [-21, 2.6]], b1, 1.15))
			_pair(s.parts, [[7.2, -16], [8.4, -20.4], [10.5, -21.6], [12.6, -20.4], [13.8, -16],
					[13.5, 9], [12.6, 17], [8.4, 17], [7.5, 9]], d1, 1.1)
			s.parts.append(_part([[-12, 12.8], [12, 12.8], [12, 17], [-12, 17]], b1, 1.05))
			s.parts.append(_part([[0, -15], [3.2, -9], [3.4, 2], [2.0, 8], [0, 10.5], [-2.0, 8],
					[-3.4, 2], [-3.2, -9]], b1, 1.2))
			s.parts.append(_part([[0, -12], [1.5, -7], [1.7, 1], [1.1, 6], [0, 8.4], [-1.1, 6],
					[-1.7, 1], [-1.5, -7]], SaP.craft(1, 2), 0.85))
			_pair(s.parts, [[8.6, -2], [13.2, -2], [13.2, 3.4], [8.6, 3.4]], SaP.craft(1, 3), 0.8)
			s.canopies.append([Vector2(0, -6.2), 2.2, 4.6])
			s.props.append([Vector2(10.5, -20.4), 9.0, 19.0])
			s.props.append([Vector2(-10.5, -20.4), 9.0, 19.0])

		"craft2":
			var b2 := SaP.craft(2, 0)
			var d2 := SaP.craft(2, 1)
			_pair(s.parts, [[3.6, -7], [9.6, 1.6], [18, -2.6], [21.6, -1], [21.4, 2.6],
					[10, 7.6], [3.8, 7.6]], b2, 1.15)
			_pair(s.parts, [[2.5, 10.8], [9.8, 13], [10.2, 15.6], [2.3, 16.8]], d2, 1.0)
			s.parts.append(_part([[0, -24], [3.6, -15], [4.4, -3], [3.2, 9], [1.8, 17], [0, 20],
					[-1.8, 17], [-3.2, 9], [-4.4, -3], [-3.6, -15]], b2, 1.2))
			s.parts.append(_part([[0, -20], [1.8, -12], [2.2, 1], [1.5, 12], [0, 16], [-1.5, 12],
					[-2.2, 1], [-1.8, -12]], SaP.craft(2, 2), 0.85))
			_fin(s.parts, 0, 8, 19.5, 1.6, d2)
			_pair(s.parts, [[6.4, -1.2], [10.4, -3.6], [10.8, -0.6], [6.8, 1.8]], SaP.craft(2, 3), 0.8)
			s.canopies.append([Vector2(0, -6), 2.5, 5.4])
			s.props.append([Vector2(0, -22), 15.0, 15.0])

		"craft3":
			var b3 := SaP.craft(3, 0)
			var d3 := SaP.craft(3, 1)
			_pair(s.parts, [[3.2, -6.6], [9, -5.8], [15, -3.8], [19.4, -0.8], [20.4, 1.6],
					[18, 4.6], [12, 6.8], [3.4, 7.6]], b3, 1.15)
			_pair(s.parts, [[2.3, 11], [6.6, 10.4], [9.4, 12.4], [9.6, 14.6], [6.4, 16.4],
					[2.1, 16.8]], d3, 1.0)
			s.parts.append(_part([[0, -22], [3.2, -14], [4.0, -2], [3.0, 9], [1.6, 17], [0, 19.5],
					[-1.6, 17], [-3.0, 9], [-4.0, -2], [-3.2, -14]], b3, 1.2))
			s.parts.append(_part([[0, -18], [1.6, -11], [2.0, 1], [1.4, 12], [0, 15], [-1.4, 12],
					[-2.0, 1], [-1.6, -11]], SaP.craft(3, 2), 0.85))
			_fin(s.parts, 0, 9, 18.5, 1.5, d3)
			_pair(s.parts, [[6, -3.6], [12, -2], [12.2, 0.6], [6.2, -0.8]], SaP.craft(3, 3), 0.8)
			s.canopies.append([Vector2(0, -5), 2.4, 5.0])
			s.props.append([Vector2(0, -20), 12.5, 18.0])

		"craft4":
			var b4 := SaP.craft(4, 0)
			var d4 := SaP.craft(4, 1)
			_pair(s.parts, [[3.2, -3.4], [18.2, -2.2], [19.4, -1.6], [19.4, 5.2], [18.2, 5.8],
					[3.4, 7.4]], b4, 1.15)
			_pair(s.parts, [[19.0, -4.2], [22.2, -3.2], [22.6, 1.4], [21.4, 6.6], [19.2, 7.2],
					[18.4, 1.6]], d4, 1.0)
			_pair(s.parts, [[2.4, 12.4], [10.2, 12.0], [10.6, 16.2], [2.2, 16.8]], d4, 1.0)
			s.parts.append(_part([[0, -25], [3.0, -19], [4.3, -7], [4.3, 5], [3.4, 15], [2.8, 20],
					[0, 21], [-2.8, 20], [-3.4, 15], [-4.3, 5], [-4.3, -7], [-3.0, -19]], b4, 1.2))
			s.parts.append(_part([[0, -19], [1.7, -13], [2.2, -3], [2.2, 6], [1.6, 15], [0, 18],
					[-1.6, 15], [-2.2, 6], [-2.2, -3], [-1.7, -13]], SaP.craft(4, 2), 0.85))
			_fin(s.parts, 0, 10, 21.5, 1.7, d4)
			_pair(s.parts, [[8, -2], [16, -1.4], [16, 1.6], [8, 1]], SaP.craft(4, 3), 0.8)
			s.parts.append(_part(SaG2.ellipse_pts(Vector2(0, -22.2), 2.7, 2.1, 12),
					Color8(27, 38, 52), 0.9))
			s.canopies.append([Vector2(0, -10), 2.4, 5.4])
			s.flames.append([Vector2(0, 21), 16.0, 4.4, 3.0, SaP.FLAME_O])

		"craft5":
			var b5 := SaP.craft(5, 0)
			var d5 := SaP.craft(5, 1)
			_pair(s.parts, [[4.6, -8], [10.2, -2], [19.4, 9], [23.2, 17.6], [16.8, 19.4],
					[10.6, 12.6], [5.6, 8]], b5, 1.25)
			_pair(s.parts, [[19.4, 9.4], [24.2, 15.6], [22.6, 20.6], [18.2, 16.6]], d5, 1.0)
			_pair(s.parts, [[2.9, -15], [5.4, -14], [7.6, -27.5], [5.2, -29.5], [3.4, -20]], d5, 1.0)
			_pair(s.parts, [[4.8, 0], [9.8, 3.2], [10.2, 15], [8.8, 22], [5.0, 22]], d5, 1.15)
			s.parts.append(_part([[0, -29], [3.0, -17], [4.8, -3], [5.4, 10], [4.4, 20], [0, 23],
					[-4.4, 20], [-5.4, 10], [-4.8, -3], [-3.0, -17]], b5, 1.35))
			s.parts.append(_part([[0, -25], [1.9, -14], [2.5, 4], [1.7, 16], [0, 19], [-1.7, 16],
					[-2.5, 4], [-1.9, -14]], SaP.craft(5, 2), 0.9))
			_pair(s.parts, [[6.2, 4], [9.2, 5.4], [9.2, 12], [6.2, 11]], SaP.craft(5, 3), 0.8)
			s.canopies.append([Vector2(0, -10), 2.4, 5.2])
			s.flames.append([Vector2(-7.3, 21), 16.0, 4.2, 7.0, SaP.FLAME_G])
			s.flames.append([Vector2(7.3, 21), 16.0, 4.2, 11.0, SaP.FLAME_G])

		"craft6":
			# 붉은 제트기. 삼각날개 + 쌍수직미익이라 앞의 여섯과 실루엣이 안 겹친다.
			# **프로펠러기와 달리 배기 불꽃이 있고 프로펠러가 없다**(제트기 규칙).
			var b6 := SaP.craft(6, 0)
			var d6 := SaP.craft(6, 1)
			# 삼각날개 — 뒤로 크게 젖혀진 한 장
			_pair(s.parts, [[3.6, -4], [22.0, 14.0], [24.6, 21.0], [16.0, 21.0],
					[4.6, 10.0]], b6, 1.3)
			_pair(s.parts, [[16.6, 15.0], [23.4, 20.0], [22.0, 22.6], [15.0, 19.0]], d6, 1.0)
			# 쌍수직미익 — 바깥으로 벌어져 선다
			_pair(s.parts, [[4.2, 12.0], [9.6, 8.0], [12.6, 20.0], [6.6, 22.0]], d6, 1.05)
			# 카나드 — 코 옆의 작은 날개
			_pair(s.parts, [[2.8, -16.0], [8.6, -11.0], [9.4, -7.6], [3.4, -9.0]], d6, 0.95)
			# 동체
			s.parts.append(_part([[0, -30], [2.8, -20], [4.6, -6], [5.2, 12], [4.2, 22],
					[0, 24], [-4.2, 22], [-5.2, 12], [-4.6, -6], [-2.8, -20]], b6, 1.35))
			s.parts.append(_part([[0, -26], [1.8, -15], [2.4, 6], [1.6, 18], [0, 21],
					[-1.6, 18], [-2.4, 6], [-1.8, -15]], SaP.craft(6, 2), 0.9))
			# 날개 밑 미사일 — 이 기체의 축이 무엇인지 그림으로 알린다
			_pair(s.parts, [[10.4, 4.0], [12.8, 5.0], [12.8, 15.0], [10.4, 14.0]],
					SaP.craft(6, 3), 0.8)
			s.canopies.append([Vector2(0, -12), 2.5, 5.6])
			s.flames.append([Vector2(-2.9, 22), 15.0, 4.0, 5.0, SaP.FLAME_G])
			s.flames.append([Vector2(2.9, 22), 15.0, 4.0, 9.0, SaP.FLAME_G])

		"grunt":
			_fy = true
			_pair(s.parts, [[2.6, -5], [11.6, -2.2], [14, 0], [13.4, 3], [2.8, 5.6]], SaP.OLIVE, 1.0)
			_pair(s.parts, [[1.9, 8], [6.4, 9.8], [6.7, 11.8], [1.7, 12.6]], SaP.OLIVE_D, 0.9)
			s.parts.append(_part([[0, -16], [2.8, -9], [3.4, 0], [2.4, 9], [0, 13],
					[-2.4, 9], [-3.4, 0], [-2.8, -9]], SaP.OLIVE, 1.1))
			_fin(s.parts, 0, 5, 12.6, 1.2, SaP.OLIVE_D)
			s.canopies.append([_v(0, -4), 2.0, 3.6])
			s.props.append([_v(0, -14), 9.0, 21.0])

		"bomber":
			_fy = true
			s.parts.append(_part([[-24, -2.4], [-6, -8.4], [6, -8.4], [24, -2.4], [24, 2.6],
					[6, 8.2], [-6, 8.2], [-24, 2.6]], SaP.RUST, 1.2))
			_pair(s.parts, [[9, -13], [15, -13], [15.6, 2], [14, 8.4], [10, 8.4], [8.4, 2]],
					SaP.RUST_D, 1.05)
			s.parts.append(_part([[-12.5, 16.6], [12.5, 16.6], [12.5, 21], [-12.5, 21]],
					SaP.RUST, 1.1))
			s.parts.append(_part([[0, -24], [4.2, -16], [5.2, -2], [4.4, 12], [2.4, 21], [0, 24],
					[-2.4, 21], [-4.4, 12], [-5.2, -2], [-4.2, -16]], SaP.RUST, 1.25))
			_fin(s.parts, 10.6, 15.5, 22, 1.5, SaP.RUST_D)
			_fin(s.parts, -10.6, 15.5, 22, 1.5, SaP.RUST_D)
			_pair(s.parts, [[17, -1.6], [23, -1.6], [23, 2], [17, 2]], SaP.FOE_MARK, 0.8)
			s.canopies.append([_v(0, -17.5), 3.0, 4.2])
			s.canopies.append([_v(0, -2), 2.6, 4.0])
			s.props.append([_v(12, -14), 8.4, 18.0])
			s.props.append([_v(-12, -14), 8.4, 18.0])

		"inter":
			_fy = true
			s.parts.append(_part([[0, -15], [13.4, 7], [9, 10.4], [0, 7], [-9, 10.4], [-13.4, 7]],
					SaP.IRON, 1.15))
			s.parts.append(_part([[0, -17.5], [2.6, -6], [2.9, 6], [0, 10.5], [-2.9, 6],
					[-2.6, -6]], SaP.IRON_D, 1.1))
			_pair(s.parts, [[3, -1], [9, 4.6], [7.4, 6.4], [2.9, 2.4]], SaP.FOE_MARK, 0.8)
			_fin(s.parts, 0, -2, 9.5, 1.5, SaP.IRON_D)
			s.canopies.append([_v(0, -7.5), 1.9, 3.6])
			s.glows.append([_v(0, 12), 8.0])
		"escort":
			_fy = true
			# 호위기 — **전진익.** 날개 끝이 뿌리보다 앞에 있어 잡졸기와 한눈에 갈린다.
			_pair(s.parts, [[2.6, -4], [12.4, -8.5], [14.6, -6.5], [13.4, -2.4],
					[2.8, 4.6]], SaP.IRON, 1.0)
			_pair(s.parts, [[1.8, 7], [6.2, 8.6], [6.6, 10.8], [1.6, 11.6]], SaP.IRON_D, 0.9)
			s.parts.append(_part([[0, -15], [2.6, -8], [3.2, 0], [2.2, 8], [0, 12],
					[-2.2, 8], [-3.2, 0], [-2.6, -8]], SaP.IRON, 1.1))
			_fin(s.parts, 0, 4, 11.6, 1.2, SaP.IRON_D)
			_pair(s.parts, [[3.4, -3], [8.2, -5], [8.4, -3], [3.6, -1]], SaP.FOE_MARK, 0.8)
			s.canopies.append([_v(0, -4), 2.0, 3.4])
			s.props.append([_v(0, -13), 9.5, 20.0])

		"gunship":
			_fy = true
			# 중무장기 — 옆구리 무장 포드와 쌍수직미익. 폭격기보다 넓적하고 낮다.
			s.parts.append(_part([[-26, -3.4], [-8, -9.4], [8, -9.4], [26, -3.4], [26, 3.4],
					[8, 9.6], [-8, 9.6], [-26, 3.4]], SaP.RUST, 1.25))
			_pair(s.parts, [[15.5, -9], [24.5, -9], [25.5, 5], [23, 10], [16.5, 10],
					[14.5, 5]], SaP.RUST_D, 1.1)
			s.parts.append(_part([[-11, 15.5], [11, 15.5], [11, 19.5], [-11, 19.5]],
					SaP.RUST, 1.05))
			s.parts.append(_part([[0, -22], [4.6, -14], [5.8, 0], [4.8, 11], [2.6, 18],
					[0, 21], [-2.6, 18], [-4.8, 11], [-5.8, 0], [-4.6, -14]], SaP.RUST, 1.25))
			_fin(s.parts, 9.4, 14.5, 20.5, 1.4, SaP.RUST_D)
			_fin(s.parts, -9.4, 14.5, 20.5, 1.4, SaP.RUST_D)
			_pair(s.parts, [[17, 0], [24, 0], [24, 3.4], [17, 3.4]], SaP.FOE_MARK, 0.8)
			s.canopies.append([_v(0, -15), 2.8, 4.0])
			s.props.append([_v(11, -10), 9.0, 17.0])
			s.props.append([_v(-11, -10), 9.0, 17.0])

		"midboss":
			_fy = true
			s.parts.append(_part([[-55, -7], [-17, -21], [17, -21], [55, -7], [55, 4.5],
					[17, 17], [-17, 17], [-55, 4.5]], SaP.NAVY, 1.5))
			_pair(s.parts, [[43, -10.5], [53, -6.5], [53, 3.7], [43, 7.6]], SaP.HULL_R, 1.0)
			for nx in [18.0, 34.0]:
				_pair(s.parts, [[nx - 5.2, -31], [nx + 5.2, -31], [nx + 5.8, -6],
						[nx + 3.6, 7], [nx - 3.6, 7], [nx - 5.8, -6]], SaP.NAVY_D, 1.2)
			s.parts.append(_part([[-27, 37], [27, 37], [27, 46], [-27, 46]], SaP.NAVY, 1.3))
			s.parts.append(_part([[0, -58], [8.4, -44], [10.4, -10], [9.2, 20], [5.4, 44], [0, 53],
					[-5.4, 44], [-9.2, 20], [-10.4, -10], [-8.4, -44]], SaP.NAVY, 1.5))
			_fin(s.parts, 22, 35, 50, 2.4, SaP.NAVY_D)
			_fin(s.parts, -22, 35, 50, 2.4, SaP.NAVY_D)
			s.canopies.append([_v(0, -46), 4.6, 6.4])
			for q in [[0.0, -26.0, 0.0], [13.5, 8.0, 1.2], [-13.5, 8.0, 2.4], [0.0, 32.0, 3.6]]:
				s.turrets.append([_v(q[0], q[1]), 6.4, 1, q[2], SaP.IRON])
			for nx in [18.0, -18.0, 34.0, -34.0]:
				s.props.append([_v(nx, -32.5), 11.5, 13.0])

		"landfort":
			s.parts.append(_part([[-72, -64], [72, -64], [88, -20], [88, 44], [66, 78],
					[-66, 78], [-88, 44], [-88, -20]], Color8(93, 102, 84), 1.7))
			s.parts.append(_part([[-58, -52], [58, -52], [70, -16], [70, 36], [54, 62],
					[-54, 62], [-70, 36], [-70, -16]], Color8(110, 120, 98), 1.4))
			_pair(s.parts, [[46, -44], [64, -30], [64, -4], [46, -10]], Color8(78, 86, 70), 1.1)
			s.turrets.append([Vector2(-46, 30), 11.0, 2, 0.0, Color8(102, 112, 90)])
			s.turrets.append([Vector2(46, 30), 11.0, 2, 1.6, Color8(102, 112, 90)])

		"carrier":
			s.parts.append(_part([[-132, -72], [132, -72], [146, -40], [146, 58], [126, 86],
					[-126, 86], [-146, 58], [-146, -40]], SaP.DECK, 1.8))
			s.parts.append(_part([[62, -64], [104, -64], [104, -16], [62, -16]], SaP.NAVY_D, 1.4))
			s.parts.append(_part([[70, -58], [96, -58], [96, -30], [70, -30]], SaP.IRON, 1.1))
			s.parts.append(_part([[80, -64], [86, -64], [85, -92], [81, -92]], SaP.NAVY_D, 1.0))
			for nx in [-70.0, 0.0, 70.0]:
				s.parts.append(_part([[nx-16, -94], [nx+16, -94], [nx+19, -72], [nx-19, -72]],
						SaP.NAVY_D, 1.2))
				s.props.append([Vector2(nx, -96), 22.0, 11.0])
			s.smokes.append([Vector2(112, -48), 1.1])
			s.parts.append(_part([[105, -55], [119, -55], [118, -41], [106, -41]], SaP.NAVY_D, 1.1))
			s.turrets.append([Vector2(-108, 40), 10.0, 2, 0.0, SaP.NAVY])
			s.turrets.append([Vector2(108, 40), 10.0, 2, 2.0, SaP.NAVY])
			s.turrets.append([Vector2(-108, -46), 10.0, 2, 4.0, SaP.NAVY])

		"fortress":
			# 산을 등진 성채(뼈대) — 새 그림(sky_boss_cheonseong_citadel)이 오기 전까지 이 벡터로 그린다.
			# 좌표는 화면 방향 그대로다(-y = 뒤 · 산, +y = 앞 · 성문 · 플레이어). 자리는 SaD 의 표와 맞춘다.
			# 산 — 뾰족한 능선 두 겹(먼 것은 어둡게)
			s.parts.append(_part([[-214, -8], [-214, -70], [-176, -96], [-128, -92], [-98, -70], [-60, -122],
					[-28, -96], [8, -140], [44, -104], [82, -130], [118, -86], [150, -108], [190, -84],
					[214, -60], [214, -8]], Color8(52, 50, 60), 1.8))
			s.parts.append(_part([[-214, -6], [-214, -36], [-186, -52], [-150, -40], [-118, -58], [-84, -38], [-46, -76],
					[-12, -52], [24, -88], [62, -60], [100, -78], [140, -46], [176, -60], [214, -30], [214, -6]],
					Color8(70, 67, 78), 1.4))
			# 눈 덮인 봉우리 끝
			for q in [[-60.0, -122.0], [8.0, -140.0], [82.0, -130.0], [-128.0, -92.0], [150.0, -108.0]]:
				s.parts.append(_part([[q[0], q[1]], [q[0] + 13, q[1] + 18], [q[0] + 4, q[1] + 14],
						[q[0] - 4, q[1] + 20], [q[0] - 12, q[1] + 16]], Color8(214, 220, 232), 0.9))
			# 성벽(아치 3단) · 전각 · 모서리 탑은 _fortress 가 그린다 — 아래가 오목해서 부채꼴 칠하기(fill_fan)로는 깨진다

		"battleship":
			s.parts.append(_part([[0, 168], [22, 132], [36, 54], [38, -72], [30, -142], [0, -160],
					[-30, -142], [-38, -72], [-36, 54], [-22, 132]], SaP.NAVY, 1.8))
			s.parts.append(_part([[0, 150], [24, 116], [28, 40], [28, -118], [0, -140],
					[-28, -118], [-28, 40], [-24, 116]], SaP.DECK, 1.2))
			s.parts.append(_part([[-19, -96], [19, -96], [16, -30], [-16, -30]], SaP.NAVY_D, 1.3))
			s.parts.append(_part([[-13, -88], [13, -88], [11, -52], [-11, -52]], SaP.IRON, 1.1))
			s.parts.append(_part([[-2.4, -96], [2.4, -96], [2, -124], [-2, -124]], SaP.NAVY_D, 1.0))
			s.parts.append(_part([[-9, -118], [9, -118], [9, -114], [-9, -114]], SaP.NAVY_D, 0.9))
			for sy in [-38.0, -12.0]:
				s.parts.append(_part([[-5, sy - 7], [5, sy - 7], [4.2, sy + 7], [-4.2, sy + 7]],
						SaP.NAVY_D, 1.1))
				s.smokes.append([Vector2(0, sy - 8), sy * 0.06])
			s.parts.append(_part([[-11, 142], [11, 142], [7, 158], [-7, 158]], SaP.HULL_R, 1.1))
			s.turrets.append([Vector2(0, 96), 15.0, 3, 0.0, SaP.NAVY])
			s.turrets.append([Vector2(0, 42), 15.0, 3, 1.0, SaP.NAVY])
			s.turrets.append([Vector2(0, 12), 12.0, 2, 2.0, SaP.NAVY])
	_fy = false
	return s

static func draw_shape(ci: CanvasItem, key: String, pos: Vector2, t: float,
		sc: float = 1.0, arg: float = 0.0, pdead: int = 0) -> void:
	var tx := img(String(TEX_OF.get(key, "")))
	if tx != null:
		_tex_shape(ci, key, tx, pos, t, sc, arg, pdead)
		return
	var s := shape(key)
	ci.draw_set_transform_matrix(_body_xf(key, pos, sc, t))
	extra_under(ci, key, t, pdead)
	draw_parts(ci, s.parts)
	extra(ci, key, t, arg, pdead)
	# 모션 조각(SaRig) — 그림이 없는 벡터 보스(천성 뼈대)에도 같이 얹는다
	if SaD.BOSS_RIG.has(key):
		SaRig.parts(ci, key, t, arg, (aim_at - pos) / sc)
	for i in s.turrets.size():
		# 함선은 주포가 곧 부위다 — 부서진 것은 그리지 않고 그을음만 남긴다
		var q: Array = s.turrets[i]
		if key == "battleship" and down(pdead, i):
			SaG2.fill_fan(ci, SaG2.circle_pts(q[0], q[1] * 1.15, 12), Color8(24, 26, 32))
			SaG2.glow(ci, q[0], q[1] * 2.2, Color8(90, 50, 30), 0.22)
			continue
		nav_turret(ci, q[0], q[1], sin(t * 0.7 + q[3]) * 0.7, q[2], q[4])
	for q in s.smokes:
		_smoke(ci, q[0], t, q[1])
	for q in s.canopies:
		canopy(ci, q[0], q[1], q[2])
	for q in s.glows:
		SaG2.glow(ci, q[0], q[1], SaP.FLAME_O, 0.5 + 0.2 * sin(t * 26.0))
	for q in s.props:
		prop(ci, q[0], q[1], t, q[2])
	for q in s.flames:
		jet_flame(ci, q[0], q[1], q[2], t, q[3], q[4])
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ==================== 그림 (art/sky/*.png) ====================
#
# **그림이 있으면 그림, 없으면 위의 벡터.** `art/sky/` 를 비워도 게임이 돌아야 한다.
# 그림은 전부 "앞이 위(-y)" 로 뽑았다 — 아군은 그대로, 적 · 보스는 반 바퀴 돌려 아래를 보게 한다.
# 보스의 **부위**(주포 · 궤도 · 발진구 · 방출구 · 팔 · 발전기)는 몸통과 따로 얹는다.
# 부서진 것이 화면에 남아야 하고(부위 점수의 보상), 몸통 한 장으로는 그걸 못 보여 준다.

const TEX_OF := {
	craft0 = "sky_craft_0", craft1 = "sky_craft_1", craft2 = "sky_craft_2",
	craft3 = "sky_craft_3", craft4 = "sky_craft_4", craft5 = "sky_craft_5",
	craft6 = "sky_craft_6",
	grunt = "sky_foe_grunt", bomber = "sky_foe_bomber", inter = "sky_foe_inter",
	escort = "sky_foe_escort", gunship = "sky_foe_gunship", midboss = "sky_midboss",
	battleship = "sky_boss_haeryong", landfort = "sky_boss_cheolgap",
	carrier = "sky_boss_unryong", disc = "sky_boss_hwanwol",
	robot = "", fortress = "sky_boss_cheonseong_citadel",
}

## 그림이 "앞이 위" 를 안 지키고 나온 것 — 반 바퀴 더 돌린다(커세어 · 강신).
const TEX_TURN := {fortress = PI, robot = PI}

## 몸통 그림만 줄이는 배율(판정은 그대로). 지금은 비어 있다 — 그림이 판정 상자와 맞게 뽑혔다.
const TEX_SIZE := {}

## 벡터 도형 크기에 곱하는 값. 그림은 날개 끝까지 꽉 차 있지 않아서 같은 크기로 두면 작아 보인다.
const TEX_GROW := 1.22

static var _ext := {}


## 보스 그림을 판정 상자보다 이만큼 크게 — 그림 가장자리는 날개 끝 · 포신처럼 얇아서
## 상자와 꼭 같으면 몸통이 상자보다 작아 보인다.
const BOSS_FIT := 1.08

## 벡터 도형의 긴 변 — 그림을 같은 자리 · 같은 크기에 앉히는 자.
static func _extent(key: String) -> float:
	if not _ext.has(key):
		var m := 0.0
		if SaD.BOSS.has(key):
			var r: Vector2 = SaD.BOSS[key].r
			m = maxf(r.x, r.y) * 2.0
		else:
			for pt in shape(key).parts:
				for v in pt.fill:
					m = maxf(m, maxf(absf(v.x), absf(v.y)) * 2.0)
			m *= TEX_GROW
		_ext[key] = m
	return _ext[key]


## 그리기 직전에 [SaWorld] 가 채운다 — 부위가 **플레이어를 겨누고**, 쏠 때 움찔하고,
## 도는 방출구가 판정과 같은 자리에 있으려면 그림 쪽도 이 값들을 알아야 한다.
static var aim_at := Vector2.ZERO   ## 플레이어 자리(월드 좌표)
static func _tex_shape(ci: CanvasItem, key: String, tx: Texture2D, pos: Vector2, t: float,
		sc: float, arg: float, pdead: int) -> void:
	ci.draw_set_transform_matrix(_body_xf(key, pos, sc, t))
	var size := _extent(key)
	size *= TEX_SIZE.get(key, 1.0)
	var rot := 0.0 if key.begins_with("craft") else PI
	rot += TEX_TURN.get(key, 0.0)
	# 보스는 **판정 상자 모양 그대로** 그린다(세로로 긴 해룡 · 가로로 넓은 철갑 · 강신).
	# 정사각 틀에 넣으면 여섯이 다 비슷한 덩어리로 보인다. 일반 기체는 정사각 그대로.
	var box := Vector2.ZERO
	if SaD.BOSS.has(key):
		box = SaD.BOSS[key].r * 2.0 * BOSS_FIT
	match key:
		"disc":
			# 몸통도 방출구와 같은 속도로 돈다 — 그림 속 고리가 부위와 따로 놀지 않게
			quad(ci, tx, Vector2.ZERO, size, rot + boss_age * 0.55)
		"robot":
			# 강신은 이 길로 안 온다(TEX_OF.robot = "") — 조각(껍데기 · 구체 · 머리 · 팔 · 다리)을 _robot 이
			# 따로 그리고 움직인다. 통짜 그림 한 장을 다시 넣는다면 그 한 장만 그린다.
			quad_box(ci, tx, Vector2.ZERO, box, rot)
		_:
			if box != Vector2.ZERO:
				quad_box(ci, tx, Vector2.ZERO, box, rot)
			else:
				quad(ci, tx, Vector2.ZERO, size, rot)
	if key == "fortress":
		_fort_heat(ci, t)
	var tgt := (aim_at - pos) / sc
	# 모션 조각(SaRig) — 부위보다 먼저. 부서진 부위의 그을음이 그 위에 남아야 한다
	if not key.begins_with("craft"):
		SaRig.parts(ci, key, t, arg, tgt)
	if SaD.BOSS.has(key):
		_tex_parts(ci, key, t, arg, pdead, tgt)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func craft(ci: CanvasItem, idx: int, pos: Vector2, t: float, sc: float = 1.0) -> void:
	draw_shape(ci, "craft%d" % idx, pos, t, sc)


const OPT_SCALE := 0.5
static func option(ci: CanvasItem, idx: int, pos: Vector2, t: float) -> void:
	var key := "craft%d" % idx
	var p := pos + Vector2(0, sin(t * 3.0 + pos.x * 0.05) * 1.5)
	# 기체별 전용 드론 그림(sky_option_N)이 있으면 그것을, 없으면 본체 그림을 쓴다. 어느 쪽이든 채도를 뺀다.
	var own := _dull_tex("sky_option_%d" % idx)
	if own != null:
		quad(ci, own, p, _extent(key) * OPT_SCALE)
		return
	var tx := _dull_tex(String(TEX_OF.get(key, "")))
	if tx == null:
		craft(ci, idx, p, t, OPT_SCALE)
		return
	quad(ci, tx, p, _extent(key) * OPT_SCALE, TEX_TURN.get(key, 0.0))


static func enemy(ci: CanvasItem, art: String, pos: Vector2, t: float) -> void:
	draw_shape(ci, art, pos, t, 1.0)

static func bomb(ci: CanvasItem, idx: int, p: float, org: Vector2, w: float, h: float) -> void:
	match idx:
		0: bomb_carpet(ci, p, org, w)
		1: bomb_storm(ci, p, w, h)    # 라이트닝 — 낙뢰(이름값, 사용자 요청 11-10)
		2: bomb_nuke(ci, p, org, w, h)
		3: bomb_napalm(ci, p, org)    # 스핏파이어 — 화염 방사
		4: bomb_squadron(ci, p, org, 4)
		5: bomb_barrage(ci, p, w, h)
		_: bomb_cluster(ci, p, org, h)


## 지원기 소환 — 대형 아군기가 아래에서 올라와 **내 앞을 막고** 미사일을 계속 쏘다가 위로 떠난다(예전엔 옵션기들이 지나가며 붉은 폭발만 냈다, 11-10).
static func bomb_squadron(ci: CanvasItem, p: float, org: Vector2, idx: int) -> void:
	var tx := img("sky3_ally_big")
	var hold := Vector2(org.x, org.y - 96.0)
	var at := hold
	if p < 0.15:
		at = Vector2(org.x, lerpf(org.y + 260.0, hold.y, SaG2.out_cubic(p / 0.15)))
	elif p > 0.82:
		at = Vector2(org.x, lerpf(hold.y, -160.0, (p - 0.82) / 0.18))
	if tx != null:
		quad(ci, tx, at + Vector2(10.0, 22.0), 230.0, 0.0, Color(0, 0, 0, 0.3))
		quad(ci, tx, at, 230.0, 0.0)
	else:
		craft(ci, idx, at, p * 40.0, 2.4)
	# 방패 — 앞쪽 반원이 깜빡인다(적 탄을 막는다)
	var sh := img("sky_shield_%d" % (int(p * 40.0) % 4))
	if sh != null:   # 그림 방벽 — 네 칸을 돌린다(선으로 그린 반원은 "AI 틱하다"는 지적, 11-10)
		var sw := 300.0
		var shh := sw * sh.get_height() / sh.get_width()
		ci.draw_texture_rect(sh, Rect2(at.x - sw * 0.5, at.y - 96.0 - shh * 0.5, sw, shh), false, Color(1, 1, 1, 0.75 + 0.2 * sin(p * 60.0)))
	else:
		ci.draw_arc(at + Vector2(0, 10), 130.0, PI * 1.08, PI * 1.92, 30, SaP.a(SaP.POWER, 0.35 + 0.2 * sin(p * 60.0)), 3.0, true)
	# 미사일 — 날개에서 줄지어 위로
	if p >= 0.12 and p <= 0.85:
		for i in 10:
			var q := fposmod(p * 9.0 + i * 0.1, 1.0)
			var mx := at.x + (i - 4.5) * 22.0
			var my := at.y - 20.0 - q * (at.y + 40.0)
			var nm := img("sky_neo_missile_3")
			if nm != null:   # 그림 미사일
				quad(ci, nm, Vector2(mx, my + 8.0), 30.0)
			else:
				ci.draw_line(Vector2(mx, my + 16.0), Vector2(mx, my + 34.0 + q * 20.0), SaP.a(Color(1, 1, 1), 0.35), 2.0, true)
				ci.draw_line(Vector2(mx, my), Vector2(mx, my + 14.0), Color8(230, 236, 244), 3.0, true)
				SaG2.glow(ci, Vector2(mx, my + 16.0), 6.0, SaP.HOT, 0.6)
			if q > 0.9:
				boom(ci, Vector2(mx, my), (q - 0.9) / 0.1, 16.0)


const BAND_TURN := -0.68   ## sky_bomb_carpet 는 왼쪽 아래 → 오른쪽 위로 뽑혔다 — 세우는 각도
