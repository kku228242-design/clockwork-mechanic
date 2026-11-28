# 태엽 정비사 (The Clockwork Mechanic) — Godot 4.7.2

디자인씽킹과 문제해결 · 6팀 일단모임

## 열기
1. Godot 4.7.2 (Standard) 실행 → `Import` → 이 폴더의 `project.godot` 선택
2. F5로 실행

## 웹으로 내보내기 (GitHub Pages)
1. `프로젝트 → 내보내기` → 프리셋 **Web** (스레드 지원 꺼 둠: GitHub Pages에서 바로 동작)
2. `build/web/` 에 나온 파일(index.html, index.js, index.wasm, index.pck 등)을 저장소 루트에 올리기

## 구조
- `scenes/main.tscn` — 루트 씬
- `scripts/main.gd` — 게임 흐름(타이틀 · 직업 선택 · 정비사 루트 · 배달부 루트 · 자동 저장)
- `scripts/gear_engine.gd` — 심리 회로(기어) 계산
- `scripts/gear_board.gd` — 기어 퍼즐판 그리기 · 끌어다 놓기
- `scripts/art_view.gd` — 장면 그림(확대 구도 · 불빛 · 기억 필터)
- `scripts/title_view.gd` — 타이틀 시계(초침 59초에서 멈칫)
- `scripts/dial_view.gd` — 시곗바늘 자물쇠
- `data/game.json` — 퍼즐 · 인형 · 단서 · 추리 보드 데이터
- 저장: `user://save.json` (자동 저장 · 이어하기), `user://record.json` (발견한 엔딩)
