"""받은 배경 음악 후보(tools/bgm_fetch.py)를 게임 분위기 설명에 맞는 순서로 줄 세운다 — earshot rank + 빠르기.

  C:\\dev\\_tools\\earshot\\.venv\\Scripts\\python.exe tools/bgm_pick.py            모든 곡
  C:\\dev\\_tools\\earshot\\.venv\\Scripts\\python.exe tools/bgm_pick.py sky       한 곡만

곡마다 30~70초를 잘라(_clip/NN.wav) 비교하고, 결과는 <곡>/rank.json 과 화면에. 들어 보고 고르는 것은 사람 몫 —
고른 것은 tools/bgm_make.sh <곡> <NN> 으로 sound/bgm_<곡>.ogg 고리를 만든다.
"""
import json
import os
import subprocess
import sys

from earshot import features, search

ROOT = r"C:\dev\_source\game-project\sound"
# 곡: (분위기 설명, 바라는 BPM 범위)
WANT = {
    "hub": ("cheerful upbeat video game menu music, bright and catchy", (110, 150)),
    "jelly": ("cute bouncy cheerful puzzle game music with bells and marimba", (105, 140)),
    "sky": ("fast energetic electronic rock action music for a shooting game", (140, 180)),
    "runner": ("happy upbeat travel adventure music, festive and light", (110, 140)),
    "gangho": ("calm traditional chinese music with guzheng and bamboo flute", (60, 100)),
    "arcana": ("mysterious dark fantasy music with harp and strings, calm", (70, 110)),
    "bubble": ("dreamy gentle underwater music, soft and floating", (80, 120)),
    "burger": ("busy swing jazz shuffle with piano and trumpet, upbeat", (125, 170)),
}


def clip(src: str, dst: str) -> None:
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-ss", "30", "-t", "40", "-i", src, "-ac", "1", "-ar", "48000", dst],
                   check=True)


def main(roles: list) -> None:
    for role in roles:
        d = os.path.join(ROOT, role)
        meta = {m["file"]: m for m in json.load(open(os.path.join(d, "meta.json"), encoding="utf-8"))}
        cd = os.path.join(d, "_clip")
        os.makedirs(cd, exist_ok=True)
        clips = []
        for f in sorted(meta):
            c = os.path.join(cd, os.path.splitext(f)[0] + ".wav")
            try:
                if not os.path.exists(c):
                    clip(os.path.join(d, f), c)
                clips.append(c)
            except subprocess.CalledProcessError:
                print(f"  {role}/{f}: 자르기 실패")
        q, (lo, hi) = WANT[role]
        res = search.rank(clips, q)["results"]
        by_stem = {os.path.splitext(f)[0]: f for f in meta}
        out = []
        for r in res:
            f = by_stem[os.path.splitext(r["name"])[0]]
            m = features.measure(r["path"], music=True, light=True)
            bpm = float(m.get("tempo") or 0)
            ok = lo <= bpm <= hi or lo <= bpm * 2 <= hi or lo <= bpm / 2 <= hi
            out.append({"file": f, "z": r["z"], "verdict": r["verdict"], "like": r["sounds_most_like"], "bpm": round(bpm),
                        "bpm_ok": ok, "title": meta[f]["title"], "creator": meta[f]["creator"],
                        "license": f'{meta[f]["license"]} {meta[f]["license_version"]}', "duration": meta[f]["duration"]})
        json.dump(out, open(os.path.join(d, "rank.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
        print(f"== {role}: {q}")
        for o in out:
            print(f'  {o["file"]} z{o["z"]:+.1f} {o["verdict"]:<9} {o["bpm"]:>4}bpm{"" if o["bpm_ok"] else "?"} '
                  f'{o["duration"]:>5.0f}s  {o["title"]} / {o["creator"]} ({o["license"]}) ~ {o["like"]}')


if __name__ == "__main__":
    main(sys.argv[1:] or list(WANT))
