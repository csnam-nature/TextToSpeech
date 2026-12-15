import 'package:flutter/foundation.dart';

import 'cloud_engine.dart';
import 'speech_engine.dart';

/// 고른 엔진(기기 음성, Azure, Gemini)에 일을 넘기는 엔진.
/// 읽기 쪽은 이것 하나만 알고, 설정에서 엔진을 바꾸면 [select]로 갈아 끼웁니다.
class EngineSwitch extends SpeechEngine {
  EngineSwitch(Map<String, SpeechEngine> engines, {required String initial})
      : _engines = Map.unmodifiable(engines),
        _id = initial {
    assert(_engines.containsKey(initial));
    for (final e in _engines.values) {
      if (e is CloudEngine) {
        e.onFetching = (b) {
          if (identical(current, e)) fetching.value = b;
        };
      }
    }
  }

  final Map<String, SpeechEngine> _engines;
  String _id;

  /// 음성을 받는 중인지(Azure·Gemini).
  final ValueNotifier<bool> fetching = ValueNotifier(false);

  String get id => _id;
  SpeechEngine get current => _engines[_id]!;
  T? find<T extends SpeechEngine>() {
    for (final e in _engines.values) {
      if (e is T) return e;
    }
    return null;
  }

  /// 엔진을 바꿉니다. 읽던 것은 멈춥니다.
  Future<void> select(String id) async {
    if (id == _id || !_engines.containsKey(id)) return;
    await current.stop();
    fetching.value = false;
    _id = id;
  }

  @override
  String get description => current.description;

  @override
  int get groupChars => current.groupChars;

  @override
  bool get keepsPauseMarks => current.keepsPauseMarks;

  @override
  bool get reportsWords => current.reportsWords;

  @override
  void prepareNext(String? text) => current.prepareNext(text);

  @override
  String? get lastError => current.lastError;

  @override
  Future<void> init() async {
    for (final e in _engines.values) {
      await e.init();
    }
  }

  @override
  Future<List<VoiceInfo>> koreanVoices() => current.koreanVoices();

  @override
  Future<void> setVoice(VoiceInfo? voice) => current.setVoice(voice);

  @override
  Future<void> setSpeed(double speed) async {
    for (final e in _engines.values) {
      await e.setSpeed(speed);
    }
  }

  @override
  Future<void> setPitch(double pitch) => current.setPitch(pitch);

  @override
  Future<SpeakEnd> speak(String text, {WordCallback? onWord}) =>
      current.speak(text, onWord: onWord);

  @override
  Future<void> stop() => current.stop();
}
