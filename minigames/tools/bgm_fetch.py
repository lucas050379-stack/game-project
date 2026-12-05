"""Openverse 에서 게임마다 배경 음악 후보를 받는다(개발 때만, 게임은 실행 중에 네트워크를 쓰지 않음).

  python tools/bgm_fetch.py              모든 곡
  python tools/bgm_fetch.py sky burger   몇 곡만

받은 것은 C:/dev/_source/game-project/sound/<곡>/NN.<확장자> 와 meta.json(제목 · 만든 이 · 라이선스 · 주소).
라이선스는 CC0 와 CC BY 만. 고르기는 tools/bgm_pick.py, 고리 만들기는 C:/dev/casino/tools/make_loop.py.
(casino/tools/sfx_fetch.py 를 줄여 옮긴 것)
"""
import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

ROOT = r"C:\dev\_source\game-project\sound"
API = "https://api.openverse.org/v1/audio/"
UA = {"User-Agent": "minigames-dev-fetch/1.0"}

# 곡: (검색어 목록, 받을 개수)
ROLES = {   # Openverse 는 여러 단어 검색이 거의 안 걸린다 — 한 단어씩
    "hub": (["chiptune", "8bit", "arcade", "happy"], 8),
    "jelly": (["cute", "happy", "playful", "children"], 8),
    "sky": (["chiptune", "electro", "rock", "action", "techno"], 8),
    "runner": (["ukulele", "travel", "adventure", "festive", "happy"], 8),
    "gangho": (["guzheng", "chinese", "asian", "oriental", "zen", "erhu"], 8),
    "arcana": (["fantasy", "medieval", "celtic", "mystery", "harp"], 8),
    "tiger": (["asian", "oriental", "japanese", "korean", "folk", "drums"], 8),
    "bubble": (["underwater", "ocean", "dreamy", "waltz", "lullaby"], 8),
    "burger": (["swing", "jazz", "boogie", "funk", "ragtime"], 8),
}
MAX_SEC = 420


def search(q: str, n: int) -> list:
    params = {"q": q, "license": "cc0,by", "page_size": str(min(n * 2, 20)), "mature": "false",
              "category": "music", "length": "medium"}
    req = urllib.request.Request(API + "?" + urllib.parse.urlencode(params), headers=UA)
    for i in range(4):   # Openverse 가 같은 요청에도 가끔 500 — 잠깐 쉬고 다시
        try:
            with urllib.request.urlopen(req, timeout=30) as r:
                return json.load(r).get("results", [])
        except urllib.error.HTTPError as e:
            if e.code < 500 or i == 3:
                raise
            time.sleep(2 + i * 2)
    return []


def main(roles: list) -> None:
    for role in roles:
        qs, n = ROLES[role]
        out = os.path.join(ROOT, role)
        os.makedirs(out, exist_ok=True)
        seen, meta = set(), []
        per_q = max(1, -(-n // len(qs)))   # 검색어마다 고르게
        for q in qs:
            try:
                res = search(q, n)
            except Exception as e:  # 검색 하나가 실패해도 다음으로
                print(f"  {role}: '{q}' 검색 실패 {e}")
                continue
            got = 0
            for it in res:
                if len(meta) >= n or got >= per_q:
                    break
                dur = (it.get("duration") or 0) / 1000.0
                if it["id"] in seen or not it.get("url") or (dur and dur > MAX_SEC):
                    continue
                seen.add(it["id"])
                path = os.path.join(out, f"{len(meta):02d}.mp3")
                try:
                    with urllib.request.urlopen(urllib.request.Request(it["url"], headers=UA), timeout=90) as r:
                        data = r.read()
                    with open(path, "wb") as f:
                        f.write(data)
                except Exception as e:
                    print(f"  {role}: 받기 실패 {it.get('title')} {e}")
                    continue
                got += 1
                meta.append({
                    "file": os.path.basename(path), "title": it.get("title"), "creator": it.get("creator"),
                    "license": it.get("license"), "license_version": it.get("license_version"),
                    "landing": it.get("foreign_landing_url"), "duration": dur, "query": q,
                })
        with open(os.path.join(out, "meta.json"), "w", encoding="utf-8") as f:
            json.dump(meta, f, ensure_ascii=False, indent=1)
        print(f"{role}: {len(meta)}")


if __name__ == "__main__":
    main(sys.argv[1:] or list(ROLES))
