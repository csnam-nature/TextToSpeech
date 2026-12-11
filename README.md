# TextToSpeech

한 페이지 분량의 한국어 문장을 입력하고 **여성·남성 화자**를 골라 자연스럽게 읽어 주는 웹 페이지입니다.
PC와 휴대폰 브라우저에서 설치 없이 동작하며, 브라우저에 내장된 Web Speech API(`speechSynthesis`)를 사용합니다.

## 사용 방법

1. `web/index.html`을 브라우저(Edge, Chrome, Safari)로 엽니다.
   - PC: 파일을 더블클릭하거나 브라우저로 끌어다 놓습니다.
   - 휴대폰: 웹 서버나 GitHub Pages 등에 올린 주소로 엽니다 (아래 "배포" 참고).
2. 읽을 문장을 붙여 넣습니다.
3. **여성 / 남성**을 고르고, 필요하면 목소리·속도·음높이를 조절합니다.
4. **▶ 읽기**를 누릅니다. 읽는 문장이 강조되며, 다른 문장을 누르면 그 문장부터 읽습니다.

입력한 문장과 설정은 그 브라우저에만 저장됩니다(localStorage). 서버로 전송되는 데이터는 없습니다.
단, Edge의 온라인(Natural) 목소리는 Microsoft 서버에서 음성을 합성합니다.

## 주요 기능

- 문장 단위로 끊어 읽기 (Chrome에서 긴 발화가 약 14초 후 끊기는 문제를 피함, 140자 넘는 문장은 쉼표·띄어쓰기에서 다시 나눔)
- 재생 / 일시정지(이어 읽기) / 정지, 문장 클릭 시 해당 문장부터 읽기
- 속도 0.6~1.6배, 음높이 0.6~1.4
- 해당 성별 목소리가 없는 기기에서는 다른 목소리의 음높이를 바꿔 대신 읽고, 화면에 안내 표시

## 기기별 목소리

Web Speech API는 목소리의 성별을 알려 주지 않으므로, 알려진 목소리 이름으로 여성·남성을 구분합니다
(참고: [Readium Speech 한국어 목소리 목록](https://github.com/readium/speech)).

| 환경 | 여성 | 남성 | 비고 |
|---|---|---|---|
| Windows · Edge | SunHi (Natural) | InJoon, Hyunsu (Natural) | 가장 자연스러움. 인터넷 필요, 음높이 조절 미적용 |
| Windows · Chrome | Google 한국의, Microsoft Heami | 없음 | 남성 선택 시 여성 목소리를 낮은 음으로 대체 |
| iPhone · iPad / macOS | Yuna, Sora, Jian, Suhyun | Minsu | 설정 › 손쉬운 사용 › 읽기 및 말하기 › 음성 › 한국어에서 내려받기. 내려받은 목소리가 브라우저 목록에 안 나올 수 있음 |
| Android · Chrome | 휴대폰 기본 목소리 | 휴대폰 기본 목소리 | 브라우저에서 목소리 선택 불가. 휴대폰 설정 '텍스트 음성 변환(TTS)'에서 Google 엔진의 한국어 목소리를 변경 |
| Android · Edge | — | — | 목소리 목록이 비어 있어 사용 어려움 |

구분 규칙은 `web/index.html`의 정규식 `F`, `M`에 있습니다. 새 목소리 이름을 추가하려면 이 두 줄을 고치면 됩니다.

## 배포 (휴대폰에서 열기)

정적 HTML 파일 하나라서 어떤 웹 서버에 올려도 됩니다. 예를 들어 GitHub Pages를 쓰면:

1. 저장소 Settings › Pages에서 Branch를 `main`, 폴더를 `/ (root)`로 지정
2. `https://<계정>.github.io/<저장소>/web/` 주소로 접속

GitHub Pages 주소는 누구나 열 수 있으니, 공개해도 되는 경우에만 켜 주세요.

## 앞으로 확장할 수 있는 방향

### 1. 클라우드 TTS 연동 (모든 기기에서 같은 품질의 남성·여성 목소리)

브라우저 내장 목소리는 기기마다 다릅니다. 기기와 상관없이 같은 목소리를 쓰려면 클라우드 TTS가 필요합니다.

- Azure AI Speech: `ko-KR-SunHiNeural`(여), `ko-KR-InJoonNeural`(남), `ko-KR-HyunsuNeural`(남) 등
- Google Cloud Text-to-Speech: `ko-KR-Neural2-A`(여), `ko-KR-Neural2-C`(남) 등
- 네이버 CLOVA Voice

API 키를 브라우저에 그대로 넣으면 노출되므로, 작은 서버(ASP.NET Core 등)가 텍스트를 받아 MP3를 돌려주고 페이지는 `<audio>`로 재생하는 구조가 안전합니다. 모두 계정과 요금이 필요합니다.

### 2. C# WinForms 버전

- 가장 간단한 방법: `System.Speech.Synthesis.SpeechSynthesizer` (.NET Framework, 또는 .NET 6+ 에서 `System.Speech` NuGet 패키지)
  - 설치된 SAPI 목소리만 사용 가능. 한국어는 보통 `Microsoft Heami`(여성)만 있음
  - `SelectVoiceByHints(VoiceGender.Female / Male, VoiceAge.Adult, 0, new CultureInfo("ko-KR"))`
- 더 자연스러운 목소리: Azure Speech SDK(`Microsoft.CognitiveServices.Speech` NuGet)로 위 Neural 목소리 사용
- 충전기 단말기처럼 오프라인 환경이라면, 안내 문구를 미리 Neural 목소리로 MP3/WAV로 만들어 두고 재생하는 방식도 고려할 수 있습니다.

## 폴더 구조

```
web/index.html   # 페이지 전체 (HTML·CSS·JS 한 파일)
README.md
```
