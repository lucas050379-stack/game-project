"""다른 게임이 이미 쓰는 무료 곡을 배경 음악 후보에 더한다(tools/bgm_fetch.py 다음, bgm_pick.py 전).

  python tools/bgm_pool.py

C:/dev/_source/game-project/sound/<곡>/kNN.<확장자> 로 복사하고 meta.json 에 덧붙인다(이미 있으면 건너뜀).
  · 꼼지락 후보 — Kevin MacLeod(incompetech.com), CC BY 4.0
  · 몬스터 어드벤처 — OpenGameArt CC0 곡(출처는 monster-adventure/docs/design/bgm.md)
"""
import json
import os
import shutil

ROOT = r"C:\dev\_source\game-project\sound"
KM = r"C:\dev\_source\kkomjirak\sound\bgm_candidates"
MA = r"C:\dev\monster-adventure\audio\bgm"

# 몬스터 어드벤처 파일 → (원곡 이름, 만든 이)
MA_SRC = {
    "town-sa_city": ("tivoli", "troutsneeze"), "town-sa_townb": ("jungle", "troutsneeze"),
    "route": ("map", "troutsneeze"), "town-sa_town2": ("beach", "troutsneeze"), "town-sa_town5": ("farmer", "troutsneeze"),
    "town-sa_town6": ("dockknocking", "troutsneeze"), "tower-quiet": ("monastery", "troutsneeze"), "hall": ("keep", "troutsneeze"),
    "town-sa_town8": ("forest", "troutsneeze"), "cave-ice": ("moon2", "troutsneeze"), "town-sa_town3": ("moon", "troutsneeze"),
    "cave-sea": ("underwater", "troutsneeze"), "town-sa_sea": ("seaside", "troutsneeze"), "battle-elite": ("chase", "troutsneeze"),
    "villain-lab": ("shmup2", "troutsneeze"),
    "battle-leader-t2": ("Twists", "Alexander Ehlers"), "battle-leader-t3": ("Spacetime", "Alexander Ehlers"),
    "battle-leader-t6": ("Great mission", "Alexander Ehlers"), "battle-leader-t7": ("Flags", "Alexander Ehlers"),
    "battle-leader-t5": ("Fast fight", "XCVG"), "battle-leader-t8": ("Epic Boss Battle", "Juhani Junkala"),
}
POOL = {
    "hub": ["km:Pixel_Peeker_Polka_-_slower", "km:Merry_Go", "km:Bumbly_March", "ma:town-sa_city"],
    "jelly": ["km:Fluffing_a_Duck", "km:Easy_Lemon", "km:Carefree", "km:Wholesome", "km:Life_of_Riley", "ma:town-sa_townb"],
    "sky": ["ma:battle-leader-t2", "ma:battle-leader-t3", "ma:battle-leader-t5", "ma:battle-leader-t6", "ma:battle-leader-t7",
            "ma:battle-leader-t8", "ma:battle-elite", "ma:villain-lab"],
    "runner": ["km:Somewhere_Sunny", "km:Life_of_Riley", "ma:route", "ma:town-sa_town2", "ma:town-sa_town5", "ma:town-sa_town6"],
    "gangho": ["ma:tower-quiet"],
    "arcana": ["ma:tower-quiet", "ma:hall", "ma:town-sa_town8", "ma:cave-ice", "ma:town-sa_town3"],
    "bubble": ["km:Frost_Waltz", "km:Music_Box_Theme", "km:Dreamy_Flashback", "km:Gymnopedie_No_1", "ma:cave-sea", "ma:town-sa_sea"],
    "burger": ["ma:town-sa_city", "km:Daily_Beetle", "km:Life_of_Riley", "km:Pixel_Peeker_Polka_-_slower"],
}


def main() -> None:
    for role, items in POOL.items():
        d = os.path.join(ROOT, role)
        os.makedirs(d, exist_ok=True)
        mp = os.path.join(d, "meta.json")
        meta = json.load(open(mp, encoding="utf-8")) if os.path.exists(mp) else []
        have = {m.get("origin") for m in meta}
        k = sum(1 for m in meta if m["file"].startswith("k"))
        for it in items:
            if it in have:
                continue
            kind, name = it.split(":", 1)
            if kind == "km":
                src = os.path.join(KM, name + ".mp3")
                m = {"title": name.replace("_-_slower", "").replace("_", " "), "creator": "Kevin MacLeod", "license": "by",
                     "license_version": "4.0", "landing": "https://incompetech.com"}
            else:
                src = os.path.join(MA, name + ".ogg")
                title, who = MA_SRC[name]
                m = {"title": title, "creator": who, "license": "cc0", "license_version": "1.0",
                     "landing": "https://opengameart.org"}
            f = f"k{k:02d}{os.path.splitext(src)[1]}"
            shutil.copyfile(src, os.path.join(d, f))
            k += 1
            meta.append({"file": f, **m, "duration": 0, "query": "pool", "origin": it})
        json.dump(meta, open(mp, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
        print(role, len(meta))


if __name__ == "__main__":
    main()
