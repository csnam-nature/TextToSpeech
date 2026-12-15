import 'dart:async';
import 'dart:typed_data';

import 'package:read_aloud/engines/audio_out.dart';
import 'package:read_aloud/engines/speech_engine.dart';

/// 시험용 가짜 엔진. 말한 문자열을 기록하고, 끝을 시험 코드가 정합니다.
class FakeEngine extends SpeechEngine {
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

/// Azure·Gemini처럼 쉼 기호를 받고, 문장을 묶고, 다음 글을 미리 받는 가짜 엔진.
class FakeCloudEngine extends FakeEngine {
  FakeCloudEngine({this.group = 0, super.autoComplete});

  int group;
  String? error;
  final List<String?> prepared = [];

  @override
  int get groupChars => group;

  @override
  bool get keepsPauseMarks => true;

  @override
  bool get reportsWords => false;

  @override
  void prepareNext(String? text) => prepared.add(text);

  @override
  String? get lastError => error;
}

/// 재생을 기록만 하는 가짜. [autoEnd]면 바로 끝까지 들은 것으로.
class FakeOut implements AudioOut {
  FakeOut({this.autoEnd = true});
  bool autoEnd;
  final List<(Uint8List, String, double)> played = [];
  Completer<bool>? _c;

  @override
  Future<bool> play(Uint8List bytes, String mime, double speed) async {
    played.add((bytes, mime, speed));
    if (autoEnd) return true;
    _c = Completer<bool>();
    return _c!.future;
  }

  void end() => _c?.complete(true);

  @override
  Future<void> stop() async {
    final c = _c;
    _c = null;
    if (c != null && !c.isCompleted) c.complete(false);
  }
}

