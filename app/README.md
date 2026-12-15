# 문장 읽어 주기 앱 (Flutter)

웹 페이지 "문장 읽어 주기"(`web/`)를 안드로이드·iOS 앱으로 옮기는 Flutter 프로젝트입니다.
지금은 **4단계(읽기 화면·설정·사전)** 상태입니다. 웹과 같은 글을 같은 문장 단위로 읽고, 입력한 글과 설정은 앱을 다시 켜도 남습니다.
확인 방법은 아래 "4단계 앱 확인하기"에 있습니다. 숫자 읽기는 "3단계", 화면 끄고 듣기는 "2단계 시험 항목"을 보세요.

| 항목 | 값 |
| --- | --- |
| Flutter | 3.50.3 (stable, Dart 3.14.3) |
| 대상 | 안드로이드, iOS (휴대폰·태블릿), 웹(PC 확인용) |
| 안드로이드 패키지 이름 | `kr.naturetec.read_aloud` |
| iOS 번들 ID | `kr.naturetec.readAloud` |
| 앱 이름(홈 화면) | 문장 읽어 주기 |

패키지 이름과 번들 ID는 스토어에 올리기 전까지는 바꿀 수 있습니다.
안드로이드는 `android/app/build.gradle.kts`의 `applicationId`·`namespace`, iOS는 Xcode의 Runner 타깃 Bundle Identifier에서 바꿉니다.

## 1. 안드로이드 (Windows PC)

### 설치 (처음 한 번)

1. **Git for Windows** 설치: https://git-scm.com/download/win
2. **Flutter SDK 3.50.3** 받기:
   https://storage.googleapis.com/flutter_infra_release/releases/stable/windows/flutter_windows_3.50.3-stable.zip
   - `C:\dev\flutter`처럼 공백·한글이 없고 관리자 권한이 필요 없는 곳에 풉니다. (`C:\Program Files`는 피함)
   - 받은 파일 확인(선택): PowerShell에서 `Get-FileHash .\flutter_windows_3.50.3-stable.zip`
     → `83E0F5179ACBEF95A2F01DB609753820296834FB7B4E15907A425726FB9963B3`
3. 시스템 환경 변수 `Path`에 `C:\dev\flutter\bin` 추가 후, 새 PowerShell 창에서 `flutter --version`으로 3.50.3인지 확인.
4. **Android Studio** 설치: https://developer.android.com/studio
   - 처음 실행할 때 마법사가 Android SDK를 설치합니다.
   - More Actions → SDK Manager → SDK Tools 탭에서 **Android SDK Command-line Tools**, **Android SDK Platform-Tools**, **Android SDK Build-Tools**를 체크해 설치합니다.
   - Plugins에서 **Flutter** 플러그인 설치(Dart 플러그인이 함께 깔림). VS Code를 쓰시면 Flutter 확장만 깔아도 됩니다.
5. 라이선스 동의와 점검 (PowerShell):

```powershell
flutter doctor --android-licenses   # 각 항목에 y
flutter doctor
```

`Flutter`와 `Android toolchain`에 ✓가 나오면 됩니다. Chrome·Visual Studio 항목의 ✗는 이 앱과 관계없어 무시해도 됩니다.

### 소스 받기

```powershell
git clone https://github.com/csnam-nature/TextToSpeech.git
cd TextToSpeech
git checkout flutter/step4-app
cd app
flutter pub get
```

이미 받아 두셨다면 `git fetch origin` 후 `git checkout flutter/step4-app`만 하시면 됩니다.

### 휴대폰에서 실행

1. 휴대폰 설정 → 휴대전화 정보 → 소프트웨어 정보 → **빌드번호**를 일곱 번 눌러 개발자 옵션을 켭니다.
2. 설정 → 개발자 옵션 → **USB 디버깅** 켜기 → USB로 PC에 연결 → 휴대폰에 뜨는 허용 창에서 허용.
3. PowerShell(`app` 폴더에서):

```powershell
flutter devices          # 휴대폰이 목록에 나오는지 확인
flutter run              # 기기 선택 후 설치·실행 (처음은 Gradle 내려받기로 몇 분 걸림)
```

화면 위에 "읽기 시험 (3단계)"가 나오면 실행된 것입니다. 홈 화면 아이콘 이름은 "문장 읽어 주기"입니다.

### 빌드가 실패할 때

- `Could not close incremental caches`: 프로젝트가 D: 같은 다른 드라이브에 있고 Flutter 패키지 캐시는 C:에 있을 때 Windows에서 나는 Kotlin 오류입니다. `android/gradle.properties`에 `kotlin.incremental=false`를 넣어 두었으니, 최신 브랜치를 받은 뒤 `flutter clean`, `flutter pub get`, `flutter run` 순서로 다시 해 보세요. 그래도 나면 저장소를 C: 드라이브로 옮겨 주세요.
- `plugins that apply Kotlin Gradle Plugin (KGP): flutter_tts` 경고: 지금은 경고일 뿐이고 빌드는 됩니다. flutter_tts 최신판(4.2.5)이 아직 새 방식으로 바뀌지 않아서 나는 것이라, 앱 쪽에서 할 일은 없습니다. 나중 Flutter 버전에서 막히면 그때 패키지 갱신이나 대체를 정합니다.

### 다른 사람 휴대폰에 설치할 파일 만들기 (선택)

```powershell
flutter build apk --debug
# 결과: app\build\app\outputs\flutter-apk\app-debug.apk
```

이 파일을 휴대폰에 옮겨 열면 설치됩니다("출처를 알 수 없는 앱" 허용 필요). 정식 서명 APK는 6단계 사내 배포에서 만듭니다.

### PC에서 할 수 있는 점검

```powershell
flutter analyze    # 코드 검사
flutter test       # 읽기 흐름·화면 시험 18개
cd packages\ko_text
dart test          # 숫자 읽기·문장 나누기 시험 68개(웹과 같은 문장 포함)
```

## 4단계 앱 확인하기

시험 화면을 걷어 내고 실제로 쓸 화면을 만들었습니다. 웹 페이지와 같은 글을 같은 문장 단위로 읽고, 입력한 글과 설정은 앱을 다시 켜도 남습니다.

### 화면 구성

- 가운데: 글 입력 칸. 아래에 **예시**, **지우기**, "N자 · M문장".
- 맨 아래: ⏮ **읽기**(읽는 중엔 **일시정지**, 멈춘 뒤엔 **이어 읽기**) ■ ⏭.
- 위 오른쪽: ⇄ 읽는 대로 보기, 📖 읽기 사전, 조절 아이콘(설정), ⋮(시험 글 넣기, 기록 보기).
- 설정: 읽기 엔진(기기 음성. Azure·Gemini는 다음 단계), 여성·남성, 목소리, 속도, 음높이, 문장 사이 쉼, 숫자·날짜·금액·단위를 자연스럽게 읽기, 읽기 사전, 기록 보기.

### 휴대폰에서 볼 것

| 번호 | 할 일 | 이렇게 되면 통과 |
| --- | --- | --- |
| 1 | 앱을 켬 | 웹 페이지와 같은 예시 글(충전기 안내 5줄)이 들어 있고 "282자 · 11문장"이 보임 |
| 2 | **읽기** | 입력 칸이 문장 목록으로 바뀌고, 읽는 문장 배경과 읽는 단어(굵게)가 따라감. 지난 문장은 흐리게 |
| 3 | 셋째 문장(날짜·요금)을 읽을 때 화면 보기 | 소리는 "이천이십육 년 십이 월 십오 일 화요일 오후 두 시 삼십 분…"으로 읽고, 화면은 원문 "2026.12.15(화) 14:30" 위에서 강조가 움직임 |
| 4 | 아무 문장이나 누름 / ⏮ ⏭ | 그 문장부터 읽음 |
| 5 | **일시정지** → **이어 읽기** → ■ | 멈춘 단어 근처부터 이어 읽고, ■를 누르면 다시 입력 칸 |
| 6 | 설정에서 속도·음높이·문장 사이 쉼을 바꿔 읽기 | 다음 문장부터 바뀐 대로 읽음. 쉼을 1.0초로 하면 문장 사이에 1초 쉼 |
| 7 | 설정에서 남성 → 목소리 고르기 | 휴대폰에 남성 목소리가 없으면 "다른 목소리의 음높이를 낮춰 대신 읽어요" 안내가 나오고 낮은 소리로 읽음 |
| 8 | 숫자 읽기 스위치를 끄고 ⇄ 읽는 대로 보기 | "숫자 읽기가 꺼져 있어 원문 그대로 읽어요"가 보이고, 숫자는 휴대폰 음성 엔진이 알아서 읽음(엔진마다 다름) |
| 9 | 📖 읽기 사전 → **낱말 추가**: 충전기 = 충전 기계 → 읽기 | 화면은 "충전기" 그대로, 소리는 "충전 기계" |
| 10 | 글을 고치고 설정도 바꾼 뒤, 최근 앱 목록에서 앱을 밀어 완전히 끄고 다시 켬 | 고친 글, 목소리, 속도·음높이·쉼, 숫자 읽기 스위치, 사전이 그대로 남아 있음 |
| 11 | 화면을 끈 채 끝까지 듣기 (2단계 5~10번) | 2단계와 같이 잠금 화면·이어폰·전화 끼어들기가 동작함 |

### 태블릿·가로 화면

너비에 따라 배치가 바뀝니다. 휴대폰을 가로로 돌리거나 태블릿에서 켜 보세요.

- 600 미만(휴대폰 세로): 설정이 따로 열리는 화면.
- 600~839(휴대폰 가로, 작은 태블릿): 설정이 오른쪽에서 나오는 서랍.
- 840 이상(태블릿 가로): 왼쪽에 글, 오른쪽에 설정이 늘 함께 보임.

태블릿이 없으면 PC에서 `flutter run -d chrome`으로 켜고 브라우저 창 너비를 줄였다 늘려 보시면 같은 배치를 볼 수 있습니다.

### 저장되는 것

웹 페이지와 같은 이름(`tts.text`, `tts.rate` 등)으로 휴대폰 안에만 저장합니다. 앱을 지우면 함께 지워집니다.
읽던 문장 위치는 저장하지 않아 다시 켜면 처음부터 읽습니다.

## 3단계 숫자 읽기 확인하기

웹의 `web/ko-normalize.js`를 Dart(`packages/ko_text`)로 옮겼습니다. 규칙은 웹과 한 글자도 다르지 않게 맞췄습니다.

### 1) 명령으로 바로 보기 (PC, 휴대폰 필요 없음)

```powershell
cd app\packages\ko_text
dart run bin/ko_read.dart "충전 요금은 15,000원입니다." "2026.12.15(화) 14:30, 3~5개"
# 원문:  충전 요금은 15,000원입니다.
# 읽기:  충전 요금은 만 오천 원입니다.
dart run bin/ko_read.dart --dict "QR=큐 알" "QR 결제"    # 읽기 사전 더하기
dart run bin/ko_read.dart --file 내글.txt                 # 파일(UTF-8)의 줄마다
dart run bin/ko_read.dart                                 # 한 줄씩 입력해 보기
```

한글이 깨져 보이면 `chcp 65001`을 먼저 입력하거나, `--file`로 파일을 주세요.

### 2) 앱에서 보고 듣기 (휴대폰 또는 `flutter run -d chrome`)

1. 오른쪽 위 ⋮ → **숫자 시험 글 넣기**. 날짜·시각·전화번호·단위가 섞인 8줄이 들어갑니다.
2. 오른쪽 위 ⇄ 아이콘 → **읽는 대로 보기**: 문장마다 원문과 읽는 글을 위아래로 보여 줍니다(예: "충전 요금은 만 오천 원입니다."). 시트 안 **읽기 사전**으로 사전을 바로 고칠 수 있습니다.
3. **읽기**를 누르면 바뀐 글로 읽고, 화면은 원문 위에서 강조합니다(4단계부터).
4. 설정의 **숫자·날짜·금액·단위를 자연스럽게 읽기**를 끄면 원문 그대로 읽습니다. 웹의 같은 체크와 같습니다.

### 웹과 같은지 확인한 방법

- `tests/fixtures/ko-normalize.json`: 웹 시험에 있던 문장 38개와 새로 더한 15개. 웹 시험(`node tests/normalize.test.js`)과 Dart 시험이 이 파일 하나를 같이 읽습니다.
- `packages/ko_text/test/parity_cases.json`: 날짜·시각·전화번호·단위·사전을 무작위로 섞은 600문장을 웹 코드로 바꾼 결과. Dart 결과가 600개 모두 글자 하나까지 같습니다. 다시 만들기: 저장소 맨 위에서 `node app/packages/ko_text/tool/make_parity.js`.

## 2단계 시험 항목 (화면 끄고 듣기)

4단계부터 시험 화면은 없어졌고, 같은 항목을 지금 화면에서 확인합니다. 긴 글은 ⋮ → **긴 시험 글(2,000자) 넣기**, 기록은 설정 → **기록 보기**(또는 ⋮ → 기록 보기)에 있습니다.

### 휴대폰에서 볼 것

| 번호 | 할 일 | 이렇게 되면 통과 |
| --- | --- | --- |
| 1 | 앱을 켬 | 설정 → 기록 보기에 "한국어 목소리 N개"가 남음. 설정에서 여성·남성 목소리를 골라 들어 봄 |
| 2 | 읽기 | 읽는 문장 배경이 바뀌고, 그 안에서 읽는 단어가 굵게 따라감 |
| 3 | 읽다가 ⏸, 다시 ▶ | 멈춘 단어 근처부터 이어 읽음(단어 알림이 없는 기기는 그 문장 처음부터) |
| 4 | 아무 문장이나 누름 | 그 문장부터 읽음 |
| 5 | ▶ 누르고 전원 버튼으로 화면 끄기 | 끝까지 계속 읽음(보통 속도로 5분 안팎). 잠금 화면에 재생 조절이 보임 |
| 6 | 다 읽은 뒤 화면 켜기 | 기록 보기 맨 위에 "끝까지 읽음: N문장, 몇 분 몇 초, 단어 알림 몇 회"가 나옴 |
| 7 | 화면 끈 채 중간에 켜 보기 | 지금 들리는 문장이 강조되어 있고 그 위치로 스크롤되어 있음 |
| 8 | 잠금 화면의 ⏸/▶, 이어폰 버튼 한 번 누르기 | 멈췄다가 이어 읽음 |
| 9 | 읽는 중 다른 휴대폰으로 전화 걸기 | 벨이 울리면 멈추고, 전화가 끝나면 이어 읽음 |
| 10 | 유선·블루투스 이어폰으로 듣다가 빼기 | 스피커로 넘어가지 않고 멈춤 |

기록 보기에는 위 일이 시간 순서로 남아 있습니다(문장마다 걸린 시간, 일시정지 이유, 이어폰 버튼, 끼어든 소리 등).
오른쪽 위 복사 버튼으로 기록을 복사해 보내 주시면 기기별 결과를 정리하겠습니다.

### 알아 둘 것

- 단어 위치 알림은 안드로이드 8.0(API 26) 이상에서만 옵니다. 안 오면 문장 단위 강조만 됩니다.
- 목소리 목록에 "인터넷 필요"가 붙은 목소리는 데이터 연결이 있어야 읽습니다.
- 안드로이드는 처음 ▶를 누를 때 알림 영역에 "문장 읽어 주기"가 나타납니다. 이것이 화면이 꺼져도 앱이 계속 도는 표시입니다.
- 배터리 절약 설정이 강한 기기(일부 삼성 기기 등)는 화면을 끄면 앱이 멈출 수 있습니다. 5번이 실패하면 설정 → 애플리케이션 → 문장 읽어 주기 → 배터리 → "제한 없음"으로 바꾸고 다시 해 봐 주세요. 이 경우도 결과로 기록해 둡니다.

### PC 브라우저에서 보기 (웹)

```powershell
flutter run -d chrome     # 또는 -d edge
```

- 되는 것: 목소리 목록, 읽기, 문장 강조, 일시정지·이어 읽기, 문장 누르기, 속도.
- 브라우저에 따라 다른 것: 단어 강조는 Windows에 깔린 목소리(Heami 등)에서는 되지만, Chrome의 "Google 한국의"처럼 인터넷 목소리에서는 안 될 수 있습니다(브라우저가 단어 위치를 알려 주지 않음).
- 웹에서는 시험하지 않는 것: 잠금 화면, 이어폰 버튼, 전화 끼어들기, 이어폰 빠짐. 이것들은 휴대폰에서만 의미가 있습니다.

## 2. iOS (Mac 필요, 아직 보류)

iOS 빌드·실행은 Mac의 Xcode가 있어야 해서, Mac과 Apple 개발자 계정(개인·회사)이 정해질 때까지 **보류**입니다.
안드로이드만으로 다음 단계 시험 앱까지 진행할 수 있고, 시험 앱의 iOS 확인은 Mac이 정해진 뒤에 합니다.

Mac이 준비되면 할 일:

```bash
# 1) Xcode 최신판(App Store) 설치 후
sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
sudo xcodebuild -runFirstLaunch
xcodebuild -downloadPlatform iOS

# 2) Flutter 3.50.3 (Apple 실리콘)
#   https://storage.googleapis.com/flutter_infra_release/releases/stable/macos/flutter_macos_arm64_3.50.3-stable.zip
#   ~/development/flutter 에 풀고 ~/.zshrc 에 export PATH="$HOME/development/flutter/bin:$PATH"

# 3) CocoaPods (flutter_tts 같은 일부 패키지가 아직 필요)
brew install cocoapods

# 4) 점검과 실행
flutter doctor
cd TextToSpeech/app
open ios/Runner.xcworkspace   # Runner 타깃 → Signing & Capabilities → Team 선택
flutter run                   # 아이폰을 USB로 연결, 아이폰의 개발자 모드 켜기
```

무료 Apple ID로도 본인 아이폰에 7일짜리 설치는 됩니다. TestFlight로 사내 분들께 나눠 드리려면 Apple Developer Program(연 US$99)이 필요합니다.

## 폴더

```
app/
  lib/main.dart                  앱 시작(설정 불러오기, 음성·잠금 화면 연결)
  lib/app_state.dart             설정을 읽기·엔진에 바로 적용
  lib/engines/                   엔진 공통 틀(speech_engine), 기기 음성(flutter_tts_engine). 다음 단계에 Azure·Gemini
  lib/reader/                    문장 차례대로 읽기·일시정지·문장 사이 쉼(reader_controller), 예시·시험 글
  lib/playback/background.dart   잠금 화면·이어폰 버튼(audio_service), 전화·이어폰 빠짐(audio_session)
  lib/settings/                  설정 저장(app_settings), 목소리 고르기·대체 목소리(voices)
  lib/ui/                        읽기 화면, 설정, 읽기 사전, 읽는 대로 보기, 기록
  test/                          읽기 흐름·화면 시험(가짜 엔진 사용)
  packages/ko_text/              숫자 읽기(정규화)·읽기 사전·문장 나누기·쉼 표시. Flutter 없이 dart test
    lib/src/normalize.dart       web/ko-normalize.js를 옮긴 것
    lib/src/align.dart           읽는 글의 단어 위치를 원문 위치로 옮기는 표(강조용)
    bin/ko_read.dart             읽는 대로 바꿔 보여 주는 명령
    tool/make_parity.js          웹과 비교할 무작위 문장 만들기
  android/  ios/         플랫폼별 설정
```

숫자 읽기 규칙을 고칠 때는 `web/ko-normalize.js`와 `packages/ko_text/lib/src/normalize.dart`를 같이 고치고, 두 쪽 시험을 모두 돌립니다.
