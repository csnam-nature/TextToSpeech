import 'package:ko_text/ko_text.dart';

/// 한 번의 speak가 어떻게 끝났는지.
enum SpeakEnd { completed, cancelled, error }

/// 읽는 중 단어 위치(말하는 글자 범위). 보낸 문자열 기준 위치.
typedef WordCallback = void Function(int start, int end);

/// 기기에 있는 목소리 하나. 플러그인이 준 값을 그대로 들고 다닙니다.
class VoiceInfo {
  VoiceInfo(Map<String, String> raw) : raw = Map.unmodifiable(raw);

  final Map<String, String> raw;

  String get name => raw['name'] ?? '';
  String get locale => raw['locale'] ?? '';

  /// 'F', 'M', 'U'
  String get gender =>
      guessGender('$name ${raw['identifier'] ?? ''}', gender: raw['gender']);

  /// 안드로이드는 network_required, 웹은 이름의 Online/Natural로 판단.
  /// 목소리 순서를 정하는 점수. 웹의 score()와 같은 기준.
  int get score {
    final n = name;
    var s = 0;
    if (RegExp(r'natural|online', caseSensitive: false).hasMatch(n)) s += 4;
    if (RegExp(
      r'neural|premium|enhanced|향상|고품질',
      caseSensitive: false,
    ).hasMatch(n)) {
      s += 2;
    }
    if (RegExp(r'compact', caseSensitive: false).hasMatch(n)) s -= 1;
    if (needsNetwork) s += 1;
    return s;
  }

  bool get needsNetwork {
    final n = raw['network_required'];
    if (n != null) return n == '1' || n.toLowerCase() == 'true';
    return RegExp(r'online|natural', caseSensitive: false).hasMatch(name);
  }

  String get label {
    final g = switch (gender) {
      'F' => '여성',
      'M' => '남성',
      _ => '성별 모름',
    };
    // Azure·Gemini 목소리는 화면용 이름과 설명을 따로 들고 있음.
    final display = raw['display'];
    if (display != null) {
      final desc = raw['desc'];
      return '$display ($g${desc == null ? '' : ', $desc'})';
    }
    final extra = <String>[
      g,
      if (raw['quality'] != null) raw['quality']!,
      if (needsNetwork) '인터넷 필요',
    ];
    return '$name (${extra.join(', ')})';
  }

  @override
  bool operator ==(Object other) =>
      other is VoiceInfo && other.name == name && other.locale == locale;

  @override
  int get hashCode => Object.hash(name, locale);
}

/// 읽기 엔진: 기기 음성, Azure, Gemini가 이 틀을 씁니다.
abstract class SpeechEngine {
  String get description;

  /// 문장 몇 개를 몇 글자 안에서 묶어 한 번에 읽을지. 0이면 문장 하나씩.
  int get groupChars => 0;

  /// [쉼]·[긴 쉼] 기호를 그대로 받는지. false면 띄어쓰기로 바꿔 보냅니다.
  bool get keepsPauseMarks => false;

  /// 읽는 도중 단어 위치를 알려 주는지. 아니면 그 문장 처음부터 이어 읽습니다.
  bool get reportsWords => true;

  /// 지금 읽을 글 다음에 읽을 글. 미리 받아 둘 수 있는 엔진만 씁니다.
  void prepareNext(String? text) {}

  /// 마지막으로 실패한 이유(사람이 읽는 글). 없으면 null.
  String? get lastError => null;

  Future<void> init();

  /// 한국어 목소리만.
  Future<List<VoiceInfo>> koreanVoices();

  Future<void> setVoice(VoiceInfo? voice);

  /// 1.0이 보통 속도. 0.5~2.0.
  Future<void> setSpeed(double speed);

  /// 1.0이 보통 음높이. 0.1~2.0.
  Future<void> setPitch(double pitch);

  /// [text]를 읽고, 끝나거나 멈춰지면 결과를 돌려줍니다.
  Future<SpeakEnd> speak(String text, {WordCallback? onWord});

  /// 지금 읽는 것을 멈춥니다. 돌아올 때는 진행 중이던 speak도 끝나 있습니다.
  Future<void> stop();
}
