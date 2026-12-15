import 'dart:async';

import 'package:flutter/foundation.dart';

import 'engines/speech_engine.dart';
import 'reader/reader_controller.dart';
import 'settings/app_settings.dart';
import 'settings/voices.dart';

/// 설정·목소리 목록·읽기를 한데 묶습니다. 설정이 바뀌면 읽기와 엔진에 바로 적용합니다.
class AppState extends ChangeNotifier {
  AppState({
    required this.settings,
    required this.reader,
    this.android = false,
  }) {
    settings.addListener(_apply);
    _apply();
  }

  final AppSettings settings;
  final ReaderController reader;
  final bool android;

  SpeechEngine get engine => reader.engine;

  List<VoiceInfo> _voices = const [];
  List<VoiceInfo> get voices => _voices;

  VoiceChoice _choice = VoiceChoice.of(const [], gender: 'F');
  VoiceChoice get voiceChoice => _choice;

  /// 기기의 한국어 목소리 목록을 (다시) 불러옵니다.
  Future<void> loadVoices() async {
    try {
      _voices = await engine.koreanVoices();
      reader.log('한국어 목소리 ${_voices.length}개');
    } catch (e) {
      _voices = const [];
      reader.log('목소리 목록 실패: $e');
    }
    _lastVoiceKey = null;
    _apply();
  }

  String? _lastText;
  String? _lastReading;
  double? _lastRate;
  String? _lastVoiceKey;

  void _apply() {
    final s = settings;
    if (s.text != _lastText) {
      _lastText = s.text;
      unawaited(reader.setText(s.text));
    }
    final reading = '${s.normalize}|${s.dict}';
    if (reading != _lastReading) {
      _lastReading = reading;
      unawaited(reader.setReading(normalizeOn: s.normalize, dict: s.dict));
    }
    if (s.rate != _lastRate) {
      _lastRate = s.rate;
      unawaited(engine.setSpeed(s.rate));
    }
    reader.gap = Duration(milliseconds: (s.gap * 1000).round());

    _choice = VoiceChoice.of(_voices,
        gender: s.gender, wanted: s.voiceFor(s.gender), android: android);
    final voiceKey = '${_choice.voice?.name}|${s.pitch}|${_choice.pitchShift}';
    if (voiceKey != _lastVoiceKey) {
      _lastVoiceKey = voiceKey;
      final v = _choice.voice;
      unawaited(() async {
        await engine.setVoice(v);
        await engine.setPitch((s.pitch * _choice.pitchShift).clamp(0.1, 2.0));
      }());
    }
    notifyListeners();
  }

  /// 목소리를 골라 지금 성별의 목소리로 저장합니다.
  void chooseVoice(VoiceInfo v) => settings.setVoiceFor(settings.gender, v.name);

  @override
  void dispose() {
    settings.removeListener(_apply);
    super.dispose();
  }
}
