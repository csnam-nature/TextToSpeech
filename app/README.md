# 문장 읽어 주기 앱 (Flutter)

웹 페이지 "문장 읽어 주기"(`web/`)를 안드로이드·iOS 앱으로 옮기는 Flutter 프로젝트입니다.
지금은 **1단계 준비** 상태라 Flutter 기본 예제 앱(카운터)만 들어 있고, 제목과 앱 이름만 한국어로 바꿨습니다.

| 항목 | 값 |
| --- | --- |
| Flutter | 3.50.3 (stable, Dart 3.14.3) |
| 대상 | 안드로이드, iOS (휴대폰·태블릿) |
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
git checkout flutter/step1-setup
cd app
flutter pub get
```

이미 받아 두셨다면 `git fetch origin` 후 `git checkout flutter/step1-setup`만 하시면 됩니다.

### 휴대폰에서 실행

1. 휴대폰 설정 → 휴대전화 정보 → 소프트웨어 정보 → **빌드번호**를 일곱 번 눌러 개발자 옵션을 켭니다.
2. 설정 → 개발자 옵션 → **USB 디버깅** 켜기 → USB로 PC에 연결 → 휴대폰에 뜨는 허용 창에서 허용.
3. PowerShell(`app` 폴더에서):

```powershell
flutter devices          # 휴대폰이 목록에 나오는지 확인
flutter run              # 기기 선택 후 설치·실행 (처음은 Gradle 내려받기로 몇 분 걸림)
```

화면에 "문장 읽어 주기 (준비 단계 예제)"와 숫자 0이 나오고, 오른쪽 아래 + 버튼을 누르면 숫자가 올라가면 성공입니다.
홈 화면 아이콘 이름은 "문장 읽어 주기"입니다.

### 다른 사람 휴대폰에 설치할 파일 만들기 (선택)

```powershell
flutter build apk --debug
# 결과: app\build\app\outputs\flutter-apk\app-debug.apk
```

이 파일을 휴대폰에 옮겨 열면 설치됩니다("출처를 알 수 없는 앱" 허용 필요). 정식 서명 APK는 6단계 사내 배포에서 만듭니다.

### PC에서 할 수 있는 점검

```powershell
flutter analyze    # 코드 검사
flutter test       # 화면 시험 2개
```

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
  lib/main.dart          지금은 기본 예제 앱
  test/widget_test.dart  화면 시험
  android/  ios/         플랫폼별 설정
```

계획서의 `packages/ko_text`(정규화), 엔진·재생·설정 모듈은 다음 단계에서 추가합니다.
