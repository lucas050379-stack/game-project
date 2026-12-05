"""Godot 웹 내보내기(PWA) 뒤손질 — 배포 Actions 가 내보내기 바로 뒤에 부름: python3 tools/web_pwa_fix.py dist/web
③ '/' 로 끝나는 주소도 저장본으로 열림 · ④ 첫 접속에 게임 파일(wasm · pck)까지 저장 — 한 번 켜면 비행기 모드로도 됨(12-05)
① 서비스 워커의 미리 저장 목록(CACHED_FILES)에 로딩 화면 그림 index.png · 매니페스트 · 아이콘을 더함
   — Godot 기본 목록엔 index.png 가 없어 비행기 모드로 켜면 로딩 화면 그림이 깨져(X) 보였다(12-04 사용자).
② 매니페스트 512 아이콘에 purpose maskable 짝을 더함 — 없으면 안드로이드가 흰 동그라미 안에 작게 줄여 넣어 꽉 차 보이지 않는다(12-04).
카지노(C:/dev/casino/tools/web_pwa_fix.py)에도 같은 파일이 있음 — 고치면 둘 다.
"""
import json, re, sys
from pathlib import Path

d = Path(sys.argv[1] if len(sys.argv) > 1 else "dist/web")

sw = d / "index.service.worker.js"
s = sw.read_text(encoding="utf-8")
m = re.search(r"const CACHED_FILES = (\[.*?\]);", s)
assert m, "CACHED_FILES 를 못 찾음 — Godot 판이 바뀌었나"
files = json.loads(m.group(1))
for f in ["index.png", "index.manifest.json", "index.144x144.png", "index.180x180.png", "index.512x512.png"]:
    if (d / f).exists() and f not in files:
        files.append(f)
s = s[:m.start(1)] + json.dumps(files) + s[m.end(1):]
sw.write_text(s, encoding="utf-8")

mf = d / "index.manifest.json"
j = json.loads(mf.read_text(encoding="utf-8"))
big = [i for i in j["icons"] if i.get("sizes") == "512x512"]
assert big, "512 아이콘이 없음"
if not any("maskable" in i.get("purpose", "") for i in j["icons"]):
    j["icons"].append({**big[0], "purpose": "maskable"})
mf.write_text(json.dumps(j, ensure_ascii=False), encoding="utf-8")
print("PWA 뒤손질:", files, [i.get("purpose", "any") for i in j["icons"]])

# ③ 주소가 '/' 로 끝나면(…/game-project/) 저장본에서 index.html 을 못 찾아 비행기 모드에서 안 열렸다(12-05 사용자) → 페이지 요청은 index.html 저장본으로 대신
s = sw.read_text(encoding="utf-8")
a = "let cached = await cache.match(event.request);"
assert s.count(a) == 1, "서비스 워커 cache.match 줄을 못 찾음 — Godot 판이 바뀌었나"
sw.write_text(s.replace(a, "let cached = await cache.match(event.request) || (isNavigate ? await cache.match(CACHED_FILES[0]) : undefined);"), encoding="utf-8")
# ④ 처음 켤 때는 서비스 워커가 아직 없어 게임 파일(wasm · pck)이 저장되지 않았다(두 번째 접속에야 저장) → 페이지가 직접 저장소에 넣음(방금 받은 것이라 브라우저 캐시에서 옴)
html = d / "index.html"
h = html.read_text(encoding="utf-8")
if "pwa-keep" not in h:
    js = ("<script id=\"pwa-keep\">(function(){var n=0;function keep(){caches.keys().then(function(ks){var k=ks.find(function(x){return x.indexOf('-sw-cache-')>0;});"
          "if(!k){if(++n<20)setTimeout(keep,5000);return;}return caches.open(k).then(function(c){return Promise.all(['index.wasm','index.pck'].map(function(f){"
          "return c.match(f).then(function(r){return r||c.add(f);});}));});}).catch(function(){});}"
          "if('caches' in window)window.addEventListener('load',function(){setTimeout(keep,8000);});})();</script>")
    assert "</body>" in h
    html.write_text(h.replace("</body>", js + "\n</body>", 1), encoding="utf-8")
print("PWA 뒤손질 ③ ④: '/' 주소 저장본 · 첫 접속에 게임 파일 저장")
