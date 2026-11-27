#!/usr/bin/env bash
# 밤밤즈 오피스 → GitHub Pages 배포 스크립트
# 전제: 빈 공개 저장소 mint3133/bbambbamz-office 가 이미 존재해야 한다.
#       (GitHub 연결 권한에 'Administration'이 없어 저장소 생성만은 불가 — 유저가 github.com/new 에서 1회 생성)
set -euo pipefail

REPO="${REPO:-mint3133/bbambbamz-office}"
BRANCH="${BRANCH:-main}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

cd "$HERE"

# 1) 최신 HTML을 index.html 로 재생성 (메타 태그 누락 시 자동 보정)
python3 - "$HERE/../bbambbamz_office.html" "$HERE/index.html" <<'PY'
import sys
src, dst = sys.argv[1], sys.argv[2]
html = open(src, encoding='utf-8').read()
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
open(dst, 'w', encoding='utf-8').write(html)
print('index.html ok:', len(html), 'chars')
PY

# 2) 커밋 & 푸시
git init -q 2>/dev/null || true
git checkout -q -B "$BRANCH"
git add -A
git -c user.name="mint3133" -c user.email="mint3133@users.noreply.github.com" \
    commit -q -m "deploy: 밤밤즈 오피스 대시보드 $(date '+%Y-%m-%d %H:%M')" || echo "(no changes to commit)"
if ! git remote get-url origin >/dev/null 2>&1; then
  git remote add origin "https://github.com/${REPO}.git"
fi
git push -u origin "$BRANCH"

# 3) GitHub Pages 활성화 (이미 켜져 있으면 상태만 조회)
if gh api "repos/${REPO}/pages" >/dev/null 2>&1; then
  echo "Pages already enabled:"
  gh api "repos/${REPO}/pages" --jq '{status, html_url, source}'
else
  gh api -X POST "repos/${REPO}/pages" \
    -f 'source[branch]=main' -f 'source[path]=/' \
    --jq '{status, html_url, source}'
fi

echo "https://$(echo "${REPO%%/*}").github.io/${REPO##*/}/"
