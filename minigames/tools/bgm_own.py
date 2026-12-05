"""우리가 작곡한 곡(말포이 _tools/orch · 이세계 파티 합성곡)을 미니게임 곡마다 분위기 설명에 맞춰 줄 세운다.

  C:\dev\_tools\earshot\.venv\Scripts\python.exe tools/bgm_own.py
결과: C:/dev/_source/game-project/sound/_own/rank.json (곡마다 상위 6)
"""
import glob
import json
import os
import subprocess

from earshot import search
from bgm_pick import WANT

OUT = r"C:\dev\_source\game-project\sound\_own"
SRC = []
VM = r"C:\dev\villainess-malfoy\sound\bgm"
for f in glob.glob(VM + r"\*.mp3"):
    SRC.append(("말포이 게임 곡 " + os.path.basename(f)[:-4], f))
ORCH = r"C:\dev\_source\villainess-malfoy\sound\orch"
for n in ["iron_v2", "kpop_demo_v2", "metal_demo_v2", "moonlight_concerto_v1", "dream_v2", "letters", "draconia_waltz_v1",
          "recess", "garden", "battle_v1"]:
    SRC.append(("말포이 시험곡 " + n, os.path.join(ORCH, n + ".mp3")))
for f in glob.glob(r"C:\dev\isekai-party\sound\bgm\*.ogg"):
    SRC.append(("이세계 " + os.path.basename(f)[:-4], f))


def dur(p: str) -> float:
    r = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", p],
                       capture_output=True, text=True)
    return float(r.stdout.strip() or 0)


def main() -> None:
    cd = os.path.join(OUT, "_clip")
    os.makedirs(cd, exist_ok=True)
    clips, label = [], {}
    for i, (lab, p) in enumerate(SRC):
        if not os.path.exists(p):
            continue
        c = os.path.join(cd, f"{i:03d}.wav")
        if not os.path.exists(c):
            ss = 30 if dur(p) >= 75 else 0
            subprocess.run(["ffmpeg", "-y", "-v", "error", "-ss", str(ss), "-t", "40", "-i", p, "-ac", "1", "-ar", "48000", c],
                           check=True)
        clips.append(c)
        label[os.path.basename(c)] = (lab, p)
    res = {}
    for g, (q, _) in WANT.items():
        rk = search.rank(clips, q)["results"][:6]
        res[g] = [{"label": label[r["name"]][0], "path": label[r["name"]][1], "z": r["z"], "verdict": r["verdict"],
                   "like": r["sounds_most_like"]} for r in rk]
        print(f"== {g}: {q}")
        for r in res[g]:
            print(f'  z{r["z"]:+.1f} {r["verdict"]:<9} {r["label"]}  ~ {r["like"]}')
    json.dump(res, open(os.path.join(OUT, "rank.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()
