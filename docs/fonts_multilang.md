# 다국어 폰트 다운로드 링크

모두 SIL OFL 라이선스 (상업적 무료 사용 가능)

---

## 한국어

| 역할 | 폰트 | 링크 |
|---|---|---|
| Display (Cinzel 대응) | Noto Serif KR | https://fonts.google.com/specimen/Noto+Serif+KR |
| UI (Inter 대응) | Pretendard | https://github.com/orioncactus/pretendard/releases |
| Mono (Space Mono 대응) | D2Coding | https://github.com/naver/d2codingfont/releases |
| Decorative (Cinzel Decorative 대응) | Gowun Batang | https://fonts.google.com/specimen/Gowun+Batang |
| Old-style (IM Fell English 대응) | Nanum Myeongjo | https://fonts.google.com/specimen/Nanum+Myeongjo |

---

## 일본어

| 역할 | 폰트 | 링크 |
|---|---|---|
| Display | Shippori Mincho | https://fonts.google.com/specimen/Shippori+Mincho |
| UI | Noto Sans JP | https://fonts.google.com/specimen/Noto+Sans+JP |
| Mono | Source Han Code JP | https://github.com/adobe-fonts/source-han-code-jp/releases |
| Decorative | Kaisei Decol | https://fonts.google.com/specimen/Kaisei+Decol |
| Old-style | Klee One | https://fonts.google.com/specimen/Klee+One |

---

## 중국어 간체 (zh-Hans)

| 역할 | 폰트 | 링크 |
|---|---|---|
| Display | Noto Serif SC | https://fonts.google.com/specimen/Noto+Serif+SC |
| UI | Noto Sans SC | https://fonts.google.com/specimen/Noto+Sans+SC |
| Mono | Sarasa Mono SC | https://github.com/be5invis/Sarasa-Gothic/releases |
| Decorative | Ma Shan Zheng | https://fonts.google.com/specimen/Ma+Shan+Zheng |

---

## 중국어 번체 (zh-Hant)

| 역할 | 폰트 | 링크 |
|---|---|---|
| Display | Noto Serif TC | https://fonts.google.com/specimen/Noto+Serif+TC |
| UI | Noto Sans TC | https://fonts.google.com/specimen/Noto+Sans+TC |
| Mono | Sarasa Mono TC | https://github.com/be5invis/Sarasa-Gothic/releases |
| Decorative | ZCOOL XiaoWei | https://fonts.google.com/specimen/ZCOOL+XiaoWei |

---

## 그리스어

| 역할 | 폰트 | 링크 |
|---|---|---|
| Display (Cinzel 미지원 → 대체 필수) | GFS Didot | https://fonts.google.com/specimen/GFS+Didot |
| UI | Inter (원본 그대로) | — |
| Mono (Space Mono 미지원 → 대체 필수) | JetBrains Mono | https://www.jetbrains.com/lp/mono/ |
| Decorative | GFS Olga | https://greekfontsociety-gfs.gr/typefaces/20th_century |
| Old-style | EB Garamond | https://fonts.google.com/specimen/EB+Garamond |

적용 (2026-12-21)
- Display는 GFS Didot를 쓴다(`assets/fonts/el/GFSDidot-Regular.ttf`, OFL 원문 `GFSDidot-OFL.txt`).
- 전에는 Cormorant Garamond Bold가 들어가 있었다. 그런데 그리스 글자가 Δ·Ω·μ·π뿐이라 제목에서 이 글자만 다른 글꼴로 섞였다. Cormorant는 키릴 문자를 모두 가져서 러시아어 display로만 쓴다.
- 코드가 직접 고르는 라틴 글꼴(Space Mono·IM Fell·Cinzel)도 이 글자 몇 개를 가진다. 그래서 그리스어에서는 `SacredTheme.font_for_file()`이 같은 역할의 그리스어 글꼴로 바꾼다. 영웅 이름 글꼴도 같다.
- Decorative(GFS Olga)는 쓰지 않는다.

---

## 프랑스어 / 스페인어 / 이탈리아어

추가 폰트 불필요. 기존 5종(Cinzel, Cinzel Decorative, IM Fell English, Inter, Space Mono) 모두 Latin Extended-A 지원.
