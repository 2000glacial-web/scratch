# 써치팩 3D

밤의 작은 문방구에 앉아 카드팩을 살펴보고, 안 뜯은 채 팔지 직접 뜯을지 고르면서 카드 16종을 모으는 게임입니다. 게임 속 돈만 씁니다. 웹판 써치팩(index.html, logic.js)을 3D로 옮겼고, 저장소의 다른 게임과는 따로 움직이는 고돗 프로젝트입니다.

## 고돗에서 실행하기

고돗(4.7 이상)에서 **가져오기(Import)** 를 누르고 이 폴더의 `project.godot`을 고른 뒤 **F5**를 누릅니다.

## 조작

- **← →**: 왼쪽 카드첩과 족보, 정면 문방구, 오른쪽 도구 가게와 써치 수첩
- 팩을 누르면 집어 들고, 윗부분을 누른 채 옆으로 그으면 뜯어집니다. 마지막 카드의 덮개는 옆으로 밉니다. 몸통을 끌면 돌려 봅니다.
- 테이블 위의 도구를 누르면 손에 쥐고, 팩 위를 훑으면 검사합니다. 저울은 누른 뒤 팩을 고릅니다. 도장은 안 뜯은 팩을 팝니다.
- **스페이스**: 다음 일, **Esc**: 내려놓기와 메뉴, **F11**: 전체 화면

## 파일 안내

| 파일 | 내용 |
|---|---|
| `scripts/data.gd` | 가격, 확률, 족보. 웹판 `logic.js`와 같은 숫자 |
| `scripts/game.gd` | 게임 규칙 |
| `scripts/main.gd` | 카메라, 마우스 조작, 뜯는 장면 |
| `scripts/room.gd` | 문방구, 테이블, 카드첩, 족보, 도구 가게, 빛 |
| `scripts/pack.gd`, `card.gd`, `figure.gd` | 팩, 카드, 대박 카드의 입체 모형 |
| `scripts/money.gd` | 돈통에 쏟아지는 돈. 조각의 합은 언제나 가진 돈과 같음 |
| `scripts/party.gd` | 당첨 효과 네 단계 |
| `scripts/bot.gd` | 손 대신 하기 |
| `tools/` | 카드와 팩의 인쇄면(`pictures.js`), 벽과 칠(`textures.py`) |
| `tests/` | `bot.gd` 끝까지 해 보기, `hands.gd` 마우스 조작, `look.gd` 화면 사진 |

글꼴은 [주아](https://github.com/google/fonts/tree/main/ofl/jua)(SIL OFL 1.1, `fonts/LICENSE.txt`)입니다.
