import 'dart:async';

import 'package:flutter/foundation.dart';

import 'engines/cloud_engine.dart';
import 'engines/engine_switch.dart';
import 'engines/gemini_client.dart';
import 'engines/speech_engine.dart';
import 'reader/reader_controller.dart';
import 'settings/app_settings.dart';
import 'settings/voices.dart';
import 'version.dart';

/// 화면에 보일 안내 한 줄.
class Note {
  const Note(this.text, {this.warn = false});
  final String text;
  final bool warn;
}

/// 설정·목소리 목록·읽기를 한데 묶습니다. 설정이 바뀌면 읽기와 엔진에 바로 적용합니다.
class AppState extends ChangeNotifier {
  AppState({
    required this.settings,
    required this.reader,
    this.android = false,
    this.platform = '',
  }) {
    settings.addListener(_apply);
    _apply();
  }

  final AppSettings settings;
  final ReaderController reader;
  final bool android;

  /// 기록에 적을 휴대폰 종류(android, ios, 웹).
  final String platform;

  SpeechEngine get engine => reader.engine;

  /// 엔진을 갈아 끼울 수 있을 때(앱에서는 늘). 시험에서는 가짜 엔진 하나일 수 있습니다.
  EngineSwitch? get _switch {
    final e = reader.engine;
    return e is EngineSwitch ? e : null;
  }

  AzureEngine? get azure => _switch?.find<AzureEngine>();
  GeminiEngine? get gemini => _switch?.find<GeminiEngine>();

  /// 음성을 받는 중인지(Azure·Gemini). 없으면 늘 false.
  ValueListenable<bool> get fetching => _switch?.fetching ?? _never;
  final ValueNotifier<bool> _never = ValueNotifier(false);

  List<VoiceInfo> _voices = const [];
  List<VoiceInfo> get voices => _voices;

  VoiceChoice _choice = VoiceChoice.of(const [], gender: 'F');
  VoiceChoice get voiceChoice => _choice;

  bool get isCloud => settings.engine != EngineKind.device;

  /// 지금 엔진의 한국어 목소리 목록을 (다시) 불러옵니다.
  Future<void> loadVoices() async {
    try {
      _voices = await engine.koreanVoices();
      reader.log('${engine.description} 한국어 목소리 ${_voices.length}개');
    } catch (e) {
      _voices = const [];
      reader.log('목소리 목록 실패: $e');
    }
    _lastVoiceKey = null;
    _apply();
  }

  bool _connecting = false;

  /// 연결 확인 중인지.
  bool get connecting => _connecting;

  Note? _connectNote;
  EngineKind? _connectNoteFor;

  /// 연결 확인 결과. 엔진을 바꾸면 지워집니다.
  Note? get connectNote =>
      _connectNoteFor == settings.engine ? _connectNote : null;

  final Set<EngineKind> _connected = {};

  /// 연결 확인: Azure는 목소리 목록을 불러오고, Gemini는 짧은 문장을 만들어 봅니다.
  Future<void> connect() async {
    final kind = settings.engine;
    if (_connecting || kind == EngineKind.device) return;
    _connecting = true;
    _connectNote = null;
    notifyListeners();
    _push();
    Note note;
    try {
      if (kind == EngineKind.azure) {
        final list = await azure!.connect();
        final f = list.where((v) => v.gender == 'F').length;
        note = Note(
          '연결됐어요. 한국어 목소리 ${list.length}개(여성 $f, 남성 '
          '${list.length - f})를 쓸 수 있어요.',
        );
        reader.log('Azure 연결 확인: 목소리 ${list.length}개');
        await loadVoices();
      } else {
        await gemini!.connect();
        note = Note(
          '연결됐어요. 이 키로 '
          '${GeminiClient.model(settings.gmModel).label} 모델을 쓸 수 있어요.',
        );
        reader.log('Gemini 연결 확인: ${settings.gmModel}');
      }
      _connected.add(kind);
    } catch (e) {
      final CloudEngine c = kind == EngineKind.azure ? azure! : gemini!;
      note = Note(c.message(e), warn: true);
      reader.log('${c.description} 연결 확인 실패: $e');
    }
    _connecting = false;
    _connectNote = note;
    _connectNoteFor = kind;
    notifyListeners();
  }

  /// 엔진 설명. 웹 페이지의 explain()과 같은 내용입니다.
  Note? get engineNote {
    switch (settings.engine) {
      case EngineKind.device:
        return null;
      case EngineKind.azure:
        if (settings.azKey.isEmpty) {
          return const Note(
            'Azure 키를 넣어 주세요. 키 만드는 방법은 app/README.md의 '
            '"5단계 Azure·Gemini 키 넣기"에 있어요.',
            warn: true,
          );
        }
        if (azure?.loadedVoices == null) {
          return const Note(
            '연결 확인을 누르면 쓸 수 있는 한국어 목소리 목록을 불러와요. '
            '지금은 기본 목소리 3개만 보여요.',
          );
        }
        return const Note(
          'Azure 신경망 음성이에요. 문장마다 음성을 받아 재생하고, '
          '무료(F0) 플랜은 한 달 50만 자까지예요.',
        );
      case EngineKind.gemini:
        if (settings.gmKey.isEmpty) {
          return const Note(
            'Gemini API 키를 넣어 주세요. 키 만드는 방법은 app/README.md의 '
            '"5단계 Azure·Gemini 키 넣기"에 있어요.',
            warn: true,
          );
        }
        var t =
            'Gemini 음성이에요. 문장 몇 개씩 묶어 음성을 받아 오고, 고른 말투를 지시해요. '
            '음높이 조절은 안 되고, 속도는 재생 속도로 바꿔요.';
        if (!_connected.contains(EngineKind.gemini)) {
          t += ' 처음이라면 연결 확인을 눌러 키가 맞는지 확인해 보세요.';
        }
        return Note(t);
    }
  }

  String? _lastText;
  String? _lastReading;
  double? _lastRate;
  String? _lastVoiceKey;
  EngineKind? _lastEngine;

  /// 설정의 키·지역·모델·말투를 Azure·Gemini 엔진에 넣습니다.
  void _push() {
    final s = settings;
    final az = azure, gm = gemini;
    if (az != null) {
      if (az.key != s.azKey || az.region != s.azRegion) {
        // 키나 지역이 바뀌면 불러온 목록은 다시 확인해야 함.
        if (az.loadedVoices != null) az.loadedVoices = null;
        _connected.remove(EngineKind.azure);
      }
      az.key = s.azKey;
      az.region = s.azRegion;
    }
    if (gm != null) {
      if (gm.key != s.gmKey) _connected.remove(EngineKind.gemini);
      gm.key = s.gmKey;
      gm.model = s.gmModel;
      gm.style = s.gmStyleText;
    }
  }

  void _apply() {
    final s = settings;
    _push();
    final sw = _switch;
    if (sw != null && s.engine != _lastEngine) {
      final first = _lastEngine == null;
      _lastEngine = s.engine;
      if (sw.id != s.engine.name) {
        unawaited(() async {
          await reader.stop();
          await sw.select(s.engine.name);
          await sw.setSpeed(s.rate);
          reader.log('읽기 엔진: ${sw.description}');
          await loadVoices();
        }());
        if (!first) {
          notifyListeners();
          return;
        }
      }
    }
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

    _choice = VoiceChoice.of(
      _voices,
      gender: s.gender,
      wanted: s.voiceFor(s.gender),
      android: android && !isCloud,
    );
    final voiceKey =
        '${s.engine.name}|${_choice.voice?.name}|${s.gender}|'
        '${s.pitch}|${_choice.pitchShift}';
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

  /// 문제를 알릴 때 기록 앞에 붙이는 요약. 키는 넣지 않습니다.
  String get reportHeader {
    final s = settings;
    final engineText = switch (s.engine) {
      EngineKind.device => '기기 음성',
      EngineKind.azure => 'Azure (${s.azRegion})',
      EngineKind.gemini => 'Gemini (${s.gmModel}, 말투 ${s.gmStyle})',
    };
    final g = s.gender == 'M' ? '남성' : '여성';
    return [
      '문장 읽어 주기 $appVersionLabel · $platform',
      '엔진: $engineText · $g 목소리: ${_choice.voice?.name ?? '기본'}',
      '속도 ${AppSettings.rateLabel(s.rate)} · 음높이 ${AppSettings.pitchLabel(s.pitch)}'
          ' · 문장 사이 쉼 ${AppSettings.gapLabel(s.gap)}'
          ' · 숫자 읽기 ${s.normalize ? '켬' : '끔'}',
    ].join('\n');
  }

  /// 목소리를 골라 지금 성별의 목소리로 저장합니다.
  void chooseVoice(VoiceInfo v) =>
      settings.setVoiceFor(settings.gender, v.name);

  @override
  void dispose() {
    settings.removeListener(_apply);
    super.dispose();
  }
}
