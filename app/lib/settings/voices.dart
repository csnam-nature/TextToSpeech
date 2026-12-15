import '../engines/speech_engine.dart';

/// 고른 성별에 맞춰 목소리를 묶고 고른 결과. 웹 페이지의 list()·sub()·shift()·explain()과 같은 규칙.
class VoiceChoice {
  VoiceChoice._({
    required this.gender,
    required this.own,
    required this.rest,
    required this.voice,
    required this.note,
    required this.warn,
  });

  /// [voices]는 기기의 한국어 목소리, [wanted]는 저장된 목소리 이름.
  factory VoiceChoice.of(
    List<VoiceInfo> voices, {
    required String gender,
    String wanted = '',
    bool android = false,
  }) {
    final sorted = [...voices];
    // 점수가 같으면 원래(이름) 순서를 지킵니다.
    final order = {for (var i = 0; i < voices.length; i++) voices[i]: i};
    sorted.sort((a, b) {
      final d = b.score - a.score;
      return d != 0 ? d : order[a]!.compareTo(order[b]!);
    });
    final own = sorted.where((v) => v.gender == gender).toList();
    final rest = sorted.where((v) => v.gender != gender).toList();
    final all = [...own, ...rest];
    VoiceInfo? voice;
    if (wanted.isNotEmpty) {
      for (final v in all) {
        if (v.name == wanted) voice = v;
      }
    }
    voice ??= all.isEmpty ? null : all.first;

    final sub = voice != null && _isSubstitute(voice, gender, own.isNotEmpty);
    final word = gender == 'M' ? '남성' : '여성';
    String? note;
    var warn = false;
    if (voices.isEmpty) {
      warn = true;
      note = android
          ? '이 휴대폰은 목소리 목록을 알려 주지 않아요. 휴대폰 기본 한국어 목소리로 읽어요. '
                '여성·남성은 휴대폰 설정의 ‘텍스트 음성 변환’에서 바꿔 주세요.'
          : '이 기기에서 한국어 목소리를 찾지 못했어요. 그래도 읽기를 눌러 보세요. '
                '소리가 나지 않으면 기기 설정에서 한국어 음성을 추가해 주세요.';
    } else if (sub) {
      warn = true;
      note =
          '이 기기에는 $word 한국어 목소리가 없어요. 다른 목소리의 음높이를 '
          '${gender == 'M' ? '낮춰' : '높여'} 대신 읽어요.';
      if (android) {
        note += ' 진짜 $word 목소리는 휴대폰 설정의 ‘텍스트 음성 변환’에서 고를 수 있어요.';
      }
    } else if (voice != null && voice.needsNetwork) {
      note = '인터넷 연결이 필요한 목소리예요. 인터넷이 끊기면 소리가 나지 않을 수 있어요.';
    }
    return VoiceChoice._(
      gender: gender,
      own: own,
      rest: rest,
      voice: voice,
      note: note,
      warn: warn,
    );
  }

  static bool _isSubstitute(VoiceInfo v, String gender, bool hasOwn) {
    final k = v.gender;
    return k != gender && (k != 'U' || !hasOwn);
  }

  final String gender;

  /// 고른 성별의 목소리(좋은 것부터).
  final List<VoiceInfo> own;

  /// 다른 목소리.
  final List<VoiceInfo> rest;

  /// 읽을 목소리. 목록이 비어 있으면 null(기기 기본 목소리).
  final VoiceInfo? voice;

  /// 화면에 보일 안내. 없으면 null.
  final String? note;

  /// 안내가 주의 표시인지.
  final bool warn;

  bool get isSubstitute =>
      voice != null && _isSubstitute(voice!, gender, own.isNotEmpty);

  /// 대체 목소리의 음높이 배율: 남성 0.72, 여성 1.25.
  double get pitchShift => isSubstitute ? (gender == 'M' ? 0.72 : 1.25) : 1.0;

  /// 성별 버튼 옆에 보일 글: "3개 목소리", "대체 목소리", "없음".
  static String countLabel(List<VoiceInfo> voices, String g) {
    final n = voices.where((v) => v.gender == g).length;
    if (n > 0) return '$n개 목소리';
    return voices.isEmpty ? '없음' : '대체 목소리';
  }
}
