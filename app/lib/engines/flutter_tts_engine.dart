import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'speech_engine.dart';

/// 기기 음성(flutter_tts) 엔진.
///
/// speak의 끝을 플러그인의 완료·취소·오류 알림으로 직접 잡습니다.
/// (awaitSpeakCompletion은 플랫폼마다 멈춤 때 돌아오는 방식이 달라서 쓰지 않음)
class FlutterTtsEngine implements SpeechEngine {
  FlutterTtsEngine({this.onLog});

  final void Function(String message)? onLog;
  final FlutterTts _tts = FlutterTts();

  Completer<SpeakEnd>? _pending;
  WordCallback? _onWord;
  bool _stopping = false;

  bool get _isIOS => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  @override
  String get description => kIsWeb ? '브라우저 음성' : '기기 음성';

  @override
  Future<void> init() async {
    if (_isIOS) {
      // 잠금 화면에서도 계속 읽도록: playback 범주, 문장 사이에 세션을 끄지 않음.
      await _tts.setSharedInstance(true);
      await _tts.autoStopSharedSession(false);
      await _tts.setIosAudioCategory(
        IosTextToSpeechAudioCategory.playback,
        [
          IosTextToSpeechAudioCategoryOptions.allowBluetooth,
          IosTextToSpeechAudioCategoryOptions.allowBluetoothA2DP,
        ],
        IosTextToSpeechAudioMode.spokenAudio,
      );
    }
    await _tts.awaitSpeakCompletion(false);
    final ok = await _tts.setLanguage('ko-KR');
    if (ok != 1 && ok != null) onLog?.call('한국어 설정 결과: $ok');

    _tts.setCompletionHandler(() => _finish(SpeakEnd.completed));
    _tts.setCancelHandler(() => _finish(SpeakEnd.cancelled));
    _tts.setErrorHandler((msg) {
      if (!_stopping) onLog?.call('음성 오류: $msg');
      _finish(SpeakEnd.error);
    });
    _tts.setProgressHandler((text, start, end, word) {
      _onWord?.call(start, end);
    });
  }

  void _finish(SpeakEnd end) {
    final p = _pending;
    if (p == null || p.isCompleted) return;
    _pending = null;
    _onWord = null;
    // 우리가 멈춘 경우에는 어떤 알림이 오든 '취소'로 봅니다.
    p.complete(_stopping ? SpeakEnd.cancelled : end);
  }

  @override
  Future<List<VoiceInfo>> koreanVoices() async {
    final raw = await _tts.getVoices;
    if (raw is! List) return const [];
    final out = <VoiceInfo>[];
    for (final v in raw) {
      if (v is! Map) continue;
      final m = <String, String>{
        for (final e in v.entries)
          if (e.key != null && e.value != null) '${e.key}': '${e.value}',
      };
      final loc = (m['locale'] ?? '').replaceAll('_', '-').toLowerCase();
      final name = (m['name'] ?? '').toLowerCase();
      if (loc.startsWith('ko') || name.contains('korean') || name.contains('한국')) {
        out.add(VoiceInfo(m));
      }
    }
    out.sort((a, b) => a.name.compareTo(b.name));
    return out;
  }

  @override
  Future<void> setVoice(VoiceInfo? voice) async {
    if (voice == null) {
      await _tts.clearVoice();
      await _tts.setLanguage('ko-KR');
      return;
    }
    final r = await _tts.setVoice(Map<String, String>.from(voice.raw));
    if (r == 0) onLog?.call('목소리 바꾸기 실패: ${voice.name}');
  }

  @override
  Future<void> setSpeed(double speed) async {
    // 안드로이드·iOS 플러그인은 0.5가 보통 속도, 웹은 1.0이 보통 속도.
    final v = kIsWeb ? speed : (speed * 0.5).clamp(0.1, 1.0);
    await _tts.setSpeechRate(v.toDouble());
  }

  @override
  Future<void> setPitch(double pitch) async {
    // 안드로이드·iOS는 0.5~2.0만 받습니다.
    final v = kIsWeb ? pitch.clamp(0.1, 2.0) : pitch.clamp(0.5, 2.0);
    await _tts.setPitch(v.toDouble());
  }

  @override
  Future<SpeakEnd> speak(String text, {WordCallback? onWord}) async {
    if (_pending != null) await stop();
    final c = Completer<SpeakEnd>();
    _pending = c;
    _onWord = onWord;
    final r = await _tts.speak(text);
    // 안드로이드·iOS는 1(성공)/0(실패), 웹은 null.
    if (r == 0) {
      onLog?.call('speak 요청이 거절됨');
      _finish(SpeakEnd.error);
    }
    return c.future;
  }

  @override
  Future<void> stop() async {
    final p = _pending;
    _onWord = null;
    _stopping = true;
    try {
      await _tts.stop();
      if (p != null && !p.isCompleted) {
        // 멈춘 문장의 취소 알림이 다음 문장에 잘못 붙지 않도록 잠깐 기다림.
        await p.future.timeout(const Duration(milliseconds: 600),
            onTimeout: () => SpeakEnd.cancelled);
      }
    } finally {
      _stopping = false;
      _finish(SpeakEnd.cancelled);
    }
  }
}
