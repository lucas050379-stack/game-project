#!/bin/sh
# 고른 후보로 sound/bgm_<곡>.ogg 끊김 없는 고리 + 급박 빠른 판(_t1 · _t2)을 만든다.
#   sh tools/bgm_make.sh <곡> <후보 파일 이름(확장자 없이)> [급박 배 [더 급박 배]]
#   예: sh tools/bgm_make.sh sky k03 1.2      sh tools/bgm_make.sh bubble 02 1.35 1.6
# 원본은 C:/dev/_source/game-project/sound/<곡>/ (tools/bgm_fetch.py · bgm_pool.py). 앞 150초만 쓴다(웹 용량).
# 고리는 casino/tools/make_loop.py, 빠른 판은 ffmpeg atempo(음높이 그대로) — 고리 시작도 같은 배로 줄여 적는다.
# 출처는 bgm.gd 의 CREDITS 에 손으로 적는다.
set -e
cd "$(dirname "$0")/.."
D="C:/dev/_source/game-project/sound/$1"
SRC=$(ls "$D"/"$2".* | grep -v -E "\.wav$" | head -1)
DST="sound/bgm_$1.ogg"
TMP="$D/_cut_$2.wav"
PY="C:/dev/_tools/earshot/.venv/Scripts/python.exe"
GD="C:/dev/_tools/godot/Godot_v4.7.1-stable_win64_console.exe"
imp() { "$GD" --headless --path . --import >/dev/null 2>&1 || true; }
ffmpeg -y -v error -i "$SRC" -t 150 -ac 2 -ar 44100 "$TMP"
[ -f "$DST.import" ] || { ffmpeg -y -v error -i "$TMP" -t 5 -c:a libvorbis "$DST"; imp; }
"$PY" C:/dev/casino/tools/make_loop.py "$TMP" "$DST"
OFF=$(grep "^loop_offset=" "$DST.import" | cut -d= -f2)
n=1
shift 2
for k in "$@"; do
	T="sound/bgm_$(basename "$D")_t$n.ogg"
	ffmpeg -y -v error -i "$DST" -filter:a "atempo=$k" -c:a libvorbis -q:a 3 "$T"
	[ -f "$T.import" ] || imp
	o=$(awk "BEGIN{printf \"%.4f\", $OFF / $k}")
	sed -i -e "s/^loop=.*/loop=true/" -e "s/^loop_offset=.*/loop_offset=$o/" "$T.import"
	echo "$T: x$k, 고리 시작 $o"
	n=$((n + 1))
done
imp
