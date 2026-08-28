# Dungeon 개발 규칙

이 문서는 Godot 4.7.2와 GDScript를 사용하는 `Dungeon` 프로젝트의 필수 개발 규칙이다.

## 1. 기존 API 우선

새 함수, 클래스, signal, 프로퍼티를 만들기 전에 다음 순서로 기존 구현을 확인한다.

1. 현재 클래스와 모든 부모 클래스의 Godot 4.7 API
2. `@GlobalScope`와 내장 타입 API
3. 프로젝트 전체의 `class_name`, `func`, `signal` 선언
4. 설치된 애드온의 공개 API

Godot 또는 프로젝트가 이미 제공하는 기능은 다시 구현하지 않는다. 단순히 기존 함수를 한 번 호출하는 래퍼는 금지한다. 검증, 도메인 불변식, 오류 변환처럼 명확한 추가 책임이 있을 때만 래퍼를 허용한다.

## 2. 이름 충돌 금지

- 의도적인 Godot 가상 콜백만 정확한 이름과 시그니처로 재정의한다.
- 일반 프로젝트 API에 `get`, `set`, `load`, `save`, `free`, `duplicate`, `connect`, `move` 같은 포괄적인 내장 이름을 사용하지 않는다.
- 함수 이름은 `find_cell_path`, `save_active_expedition`처럼 대상과 결과를 드러낸다.
- `class_name`은 Godot 내장 클래스, Autoload, 기존 전역 클래스와 중복하지 않는다.
- 부모 Node가 가진 프로퍼티 또는 signal 이름을 새 멤버에 사용하지 않는다.

구현 전 검색 예시:

```powershell
rg -n "^class_name |^[[:space:]]*func |^[[:space:]]*signal " src tests
```

## 3. GDScript 스타일

- 모든 함수 인자, 반환값, 멤버 변수와 가능한 지역 변수에 정적 타입을 사용한다.
- 파일과 폴더는 `snake_case`, 클래스와 Node는 `PascalCase`, 상수는 `CONSTANT_CASE`를 사용한다.
- private 멤버와 private 함수에는 `_` 접두사를 붙인다.
- signal은 이미 일어난 사건을 나타내는 과거형 이름을 사용한다.
- 경고 억제는 원인을 제거할 수 없고 근거 주석이 있는 한 줄에만 허용한다.

## 4. 책임 분리

- `Resource`: 변경하지 않는 콘텐츠 정의
- `RefCounted`: SceneTree와 독립적인 게임 규칙과 계산
- `Node`: 입력, 화면 표현, 수명 주기와 엔진 연결
- 저장 데이터: 안정적인 ID와 직렬화 가능한 기본 타입

런타임 상태를 공유 Resource에 기록하지 않는다. 타일 좌표를 게임 상태의 기준으로 사용하고 Node의 픽셀 위치는 표현 결과로 취급한다.

## 5. 검증 기준

변경을 커밋하기 전에 다음을 수행한다.

1. Godot headless 에디터 로드
2. 관련 headless 테스트
3. 프로젝트 심볼 중복 검색
4. `git diff --check`
5. 예상하지 않은 생성 파일과 경고 확인

테스트를 통과시키기 위해 경고나 실패 조건을 무조건 비활성화하지 않는다.
