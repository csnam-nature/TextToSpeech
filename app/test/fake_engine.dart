import 'dart:async';

import 'package:read_aloud/engines/speech_engine.dart';

/// 시험용 가짜 엔진. 말한 문자열을 기록하고, 끝을 시험 코드가 정합니다.
class FakeEngine implements SpeechEngine {
  FakeEngine({this.autoComplete = false, this.voices = const []});

  /// true면 speak가 단어 알림을 보낸 뒤 바로 끝납니다.
  bool autoComplete;
  final List<VoiceInfo> voices;

  final List<String> spoken = [];
  int stops = 0;
  Completer<SpeakEnd>? _pending;
  WordCallback? _onWord;
  VoiceInfo? voice;
  double speed = 1.0;
  double pitch = 1.0;

  bool get speaking => _pending != null;

  @override
  String get description => '가짜 음성';

  @override
  Future<void> init() async {}

  @override
  Future<List<VoiceInfo>> koreanVoices() async => voices;

  @override
  Future<void> setVoice(VoiceInfo? v) async => voice = v;

  @override
  Future<void> setSpeed(double s) async => speed = s;

  @override
  Future<void> setPitch(double p) async => pitch = p;

  @override
  Future<SpeakEnd> speak(String text, {WordCallback? onWord}) async {
    spoken.add(text);
    if (autoComplete) {
      for (final m in RegExp(r'\S+').allMatches(text)) {
        onWord?.call(m.start, m.end);
      }
      await Future<void>.delayed(Duration.zero);
      return SpeakEnd.completed;
    }
    final c = Completer<SpeakEnd>();
    _pending = c;
    _onWord = onWord;
    return c.future;
  }

  /// 지금 읽는 문자열 안의 [word] 위치를 알림.
  void sayWord(String word) {
    final t = spoken.last;
    final i = t.indexOf(word);
    _onWord?.call(i, i + word.length);
  }

  void finish([SpeakEnd end = SpeakEnd.completed]) {
    final c = _pending;
    _pending = null;
    _onWord = null;
    c?.complete(end);
  }

  @override
  Future<void> stop() async {
    stops++;
    finish(SpeakEnd.cancelled);
  }
}
