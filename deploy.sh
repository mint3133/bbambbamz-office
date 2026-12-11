#!/usr/bin/env bash
# 밤밤즈 오피스 → GitHub Pages 재배포 스크립트
#
# 이 저장소의 Pages 소스는 `main`이 아니라 **`gh-pages` 브랜치**입니다.
# (Pickle의 GitHub 연결에는 `pages: write`·`workflows` 권한이 없어서
#  - Pages 활성화 API(POST .../pages)는 403,
#  - 워크플로우 파일 푸시도 거부됩니다.
#  대신 `gh-pages` 브랜치를 푸시하면 GitHub가 Pages를 자동 활성화/재빌드해 줍니다.)
# 그래서 이 스크립트는 main과 gh-pages 양쪽에 같은 내용을 올립니다.
#
# PWA: 이 디렉토리의 manifest.json · sw.js · icon-192.png · icon-512.png ·
#      robots.txt 는 저장소에 커밋되어 함께 배포되며, 아래 1) 단계가 index.html 에
#      manifest 링크 / apple-touch-icon / noindex 메타 / 서비스 워커 등록을
#      매번(멱등하게) 다시 넣어 줍니다. 즉 HTML을 다시 생성해도 PWA 설정은 유지됩니다.
#
# 사용법: bash documents/gh-pages-bbambbamz-office/deploy.sh
set -euo pipefail

REPO="${REPO:-mint3133/bbambbamz-office}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="$HERE/../bbambbamz_office.html"
OUT="$HERE/index.html"

cd "$HERE"

# 0) PWA 필수 파일 확인
for f in manifest.json sw.js robots.txt icon-192.png icon-512.png; do
  [ -f "$f" ] || { echo "PWA 파일 누락: $f"; exit 1; }
done

# 0-b) 치이카와 루틴체크(/routine/) 동봉 확인
#     gh-pages를 main 내용으로 덮어쓰므로, routine/ 폴더가 이 디렉토리에 없으면
#     재배포 때 /routine/ 페이지가 지워집니다. 그래서 여기서 막습니다.
[ -f routine/index.html ] || { echo "routine/index.html 누락: /routine/ 배포가 지워질 수 있어 중단합니다"; exit 1; }

# 1) 최신 HTML에서 index.html 재생성 (앱 메타 태그/아이콘/PWA 설정 자동 보정)
python3 - "$SRC" "$OUT" <<'PY'
import sys

src, dst = sys.argv[1], sys.argv[2]
html = open(src, encoding='utf-8').read()

# (1-1) 홈 화면 추가용 메타 태그 + 파비콘
anchor = '<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">'
extra = anchor + '''
<meta name="mobile-web-app-capable" content="yes">
<meta name="apple-mobile-web-app-capable" content="yes">
<meta name="apple-mobile-web-app-status-bar-style" content="default">
<meta name="apple-mobile-web-app-title" content="밤밤즈 오피스">
<meta name="application-name" content="밤밤즈 오피스">
<meta name="description" content="Bbambbamz Office · 젤리 본부 대시보드">
<link rel="icon" href="data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64'%3E%3Crect width='64' height='64' rx='16' fill='%23ff8fb1'/%3E%3Ctext x='32' y='44' font-family='-apple-system,Segoe UI,Roboto,sans-serif' font-size='34' font-weight='700' fill='%23ffffff' text-anchor='middle'%3EB%3C/text%3E%3C/svg%3E">'''
if anchor in html and 'mobile-web-app-capable' not in html:
    html = html.replace(anchor, extra, 1)

# (1-2) PWA: manifest + apple-touch-icon + 검색엔진 noindex
if 'rel="manifest"' not in html:
    pwa_head = '''<link rel="manifest" href="manifest.json">
<link rel="apple-touch-icon" href="icon-192.png">
<meta name="robots" content="noindex, nofollow">'''
    for head_anchor in ('<meta name="theme-color" content="#f3f4f9">', '</title>'):
        if head_anchor in html:
            html = html.replace(head_anchor, head_anchor + '\n' + pwa_head, 1)
            break
    else:
        sys.exit('index.html: <head> 앵커를 찾지 못했습니다')

# (1-3) PWA: 서비스 워커 등록 (</body> 직전)
if 'serviceWorker' not in html:
    sw_snippet = '''<script>
/* PWA: 서비스 워커 등록 — 안드로이드 Chrome '앱 설치' 조건 + 오프라인 폴백 */
if ('serviceWorker' in navigator) {
  window.addEventListener('load', function () {
    navigator.serviceWorker.register('sw.js').catch(function () {});
  });
}
</script>
'''
    if '</body>' not in html:
        sys.exit('index.html: </body>를 찾지 못했습니다')
    html = html.replace('</body>', sw_snippet + '</body>', 1)

open(dst, 'w', encoding='utf-8').write(html)
print('index.html ok:', len(html), 'chars')
PY

# 2) main + gh-pages 커밋 & 푸시
git init -q 2>/dev/null || true
git checkout -q main
git add -A
git -c user.name="mint3133" -c user.email="mint3133@users.noreply.github.com" \
    commit -q -m "deploy: 밤밤즈 오피스 대시보드 $(TZ=Asia/Seoul date '+%Y-%m-%d %H:%M')" || echo "(main: no changes)"
if ! git remote get-url origin >/dev/null 2>&1; then
  git remote add origin "https://github.com/${REPO}.git"
fi
git push -q origin main

git checkout -q -B gh-pages main
git push -q -f origin gh-pages   # gh-pages는 배포용 사본이므로 main 내용으로 덮어씀
git checkout -q main

# 3) Pages 상태 확인 (없으면 유저가 설정에서 한 번 켜야 함)
if gh api "repos/${REPO}/pages" >/dev/null 2>&1; then
  gh api "repos/${REPO}/pages" --jq '{status, html_url, source}'
else
  echo "Pages가 아직 꺼져 있습니다 → https://github.com/${REPO}/settings/pages 에서"
  echo "Source: Deploy from a branch / Branch: gh-pages / (root) → Save"
fi

echo "https://${REPO%%/*}.github.io/${REPO##*/}/"
