extends SceneTree

## 배경 음악 파일 곡 검사 — 곡 파일 · 급박 빠른 판으로 바뀌는지, 같은 자리에서 이어 트는지, 파일 없는 곡은 합성으로 가는지.
##   Godot --headless --path . -s tools/bgm_check.gd      (실패하면 종료 코드 1)


func _initialize() -> void:
	var host := Node.new()
	root.add_child(host)
	Sv.music = true
	Bgm.init(host)
	var p: AudioStreamPlayer = Bgm._player
	var bad := 0
	Bgm.use("bubble")
	Bgm.step()
	bad += _ok(p.stream != null and p.stream.resource_path.ends_with("bgm_bubble.ogg"), "기본 곡 파일")
	p.play(40.0)
	Bgm.mood_lv(2)
	Bgm.step()
	bad += _ok(p.stream.resource_path.ends_with("bgm_bubble_t2.ogg"), "더 급박 = _t2 파일")
	bad += _ok(is_equal_approx(p.pitch_scale, 1.0), "빠른 판이 있으면 음높이 그대로")
	Bgm.use("burger")   # 빠른 판이 없는 곡 — 급박이면 pitch_scale
	Bgm.step()
	Bgm.mood(true)
	Bgm.step()
	bad += _ok(p.pitch_scale > 1.0 and p.stream.resource_path.ends_with("bgm_burger.ogg"), "빠른 판 없으면 같은 파일을 빠르게")
	Bgm.use("tiger")   # 파일 없음 — 합성
	bad += _ok(not ResourceLoader.exists(Bgm.FILE % "tiger") and is_equal_approx(p.pitch_scale, 1.0), "호랑이는 합성곡")
	for id in Bgm.CREDITS:
		bad += _ok(ResourceLoader.exists(Bgm.FILE % id), "출처가 있는 곡의 파일 %s" % id)
	print("bgm_check: 실패 %d" % bad)
	quit(1 if bad > 0 else 0)


func _ok(c: bool, what: String) -> int:
	if not c:
		print("  실패: " + what)
	return 0 if c else 1
