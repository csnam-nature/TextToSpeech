import 'dart:async';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'audio_out.dart';
import 'azure_client.dart';
import 'gemini_client.dart';
import 'speech_engine.dart';

/// 인터넷으로 음성을 받아 재생하는 엔진의 공통 부분.
///
/// 받은 음성은 설정과 글을 묶은 열쇠로 보관해서, 같은 글을 다시 읽을 때 다시 받지 않습니다.
/// 지금 글을 받으면 바로 다음 글도 받아 두어 문장 사이가 끊기지 않게 합니다.
abstract class CloudEngine extends SpeechEngine {
  CloudEngine(this.out, {this.onLog, this.cacheSize = 40});

  final AudioOut out;
  final void Function(String message)? onLog;

  /// 보관할 음성 수. 오래된 것부터 지웁니다.
  final int cacheSize;

  /// 음성을 받는 중인지. 화면에 '음성 받는 중'을 보일 때 씁니다.
  void Function(bool fetching)? onFetching;

  final Map<String, Future<Uint8List>> _cache = {};
  int _gen = 0;
  String? _next;
  String? _lastError;

  VoiceInfo? voice;
  double speed = 1;
  double pitch = 1;

  @override
  String? get lastError => _lastError;

  @override
  bool get keepsPauseMarks => true;

  @override
  bool get reportsWords => false;

  /// 키가 없을 때 보일 안내. 키가 있으면 null.
  String? get missingKey;

  /// 같은 음성이면 같은 열쇠.
  String cacheKey(String text);

  Future<Uint8List> fetch(String text);

  String get mime;

  /// 재생 속도. Azure는 속도를 요청에 넣으므로 1.
  double get playbackSpeed;

  String message(Object error);

  int get cached => _cache.length;

  void clearCache() => _cache.clear();

  Future<Uint8List> _get(String text) {
    final k = cacheKey(text);
    final hit = _cache.remove(k);
    if (hit != null) {
      _cache[k] = hit; // 최근에 쓴 것으로 옮김
      return hit;
    }
    final f = fetch(text);
    _cache[k] = f;
    f.then(
      (_) {},
      onError: (Object _) {
        if (identical(_cache[k], f)) _cache.remove(k);
      },
    );
    while (_cache.length > cacheSize) {
      _cache.remove(_cache.keys.first);
    }
    return f;
  }

  @override
  Future<void> init() async {}

  @override
  Future<void> setVoice(VoiceInfo? v) async => voice = v;

  @override
  Future<void> setSpeed(double s) async => speed = s;

  @override
  Future<void> setPitch(double p) async => pitch = p;

  @override
  void prepareNext(String? text) => _next = text;

  @override
  Future<SpeakEnd> speak(String text, {WordCallback? onWord}) async {
    final gen = ++_gen;
    final next = _next;
    _next = null;
    _lastError = missingKey;
    if (_lastError != null) return SpeakEnd.error;
    final Uint8List bytes;
    onFetching?.call(true);
    try {
      bytes = await _get(text);
    } catch (e) {
      if (gen != _gen) return SpeakEnd.cancelled;
      _lastError = message(e);
      onLog?.call('$description 음성 받기 실패: $e');
      return SpeakEnd.error;
    } finally {
      if (gen == _gen) onFetching?.call(false);
    }
    if (gen != _gen) return SpeakEnd.cancelled;
    if (next != null && next.trim().isNotEmpty) {
      // 다음 글을 미리 받아 둠. 실패하면 그 차례에 다시 받고 안내합니다.
      _get(next).then((_) {}, onError: (Object _) {});
    }
    try {
      final ok = await out.play(bytes, mime, playbackSpeed);
      if (gen != _gen) return SpeakEnd.cancelled;
      return ok ? SpeakEnd.completed : SpeakEnd.cancelled;
    } catch (e) {
      if (gen != _gen) return SpeakEnd.cancelled;
      _lastError = '받은 음성을 재생하지 못했어요. 다시 읽기를 눌러 주세요.';
      onLog?.call('$description 재생 실패: $e');
      return SpeakEnd.error;
    }
  }

  @override
  Future<void> stop() async {
    _gen++;
    _next = null;
    onFetching?.call(false);
    await out.stop();
  }
}

/// Azure 신경망 음성. 문장마다 MP3를 받고, 속도·음높이는 요청(SSML)에 넣습니다.
class AzureEngine extends CloudEngine {
  AzureEngine(super.out, {required http.Client client, super.onLog})
    : api = AzureClient(client);

  final AzureClient api;

  String region = AzureClient.defaultRegion;
  String key = '';

  /// 연결 확인으로 받은 목록. 없으면 기본 3개.
  List<VoiceInfo>? loadedVoices;

  @override
  String get description => 'Azure';

  @override
  String? get missingKey => key.trim().isEmpty
      ? 'Azure 키를 넣어 주세요. 설정의 읽기 엔진에서 Azure 키와 지역을 넣을 수 있어요.'
      : null;

  String get _voiceName => voice?.name ?? AzureClient.fallbackVoices.first.name;

  @override
  String cacheKey(String text) => [
    'az',
    region.trim().toLowerCase(),
    _voiceName,
    speed.toStringAsFixed(2),
    pitch.toStringAsFixed(2),
    text,
  ].join('|');

  @override
  Future<Uint8List> fetch(String text) => api.synth(
    region: region,
    key: key.trim(),
    voice: _voiceName,
    text: text,
    rate: speed,
    pitch: pitch,
  );

  @override
  String get mime => 'audio/mpeg';

  @override
  double get playbackSpeed => 1;

  @override
  String message(Object error) => AzureClient.message(error);

  @override
  Future<List<VoiceInfo>> koreanVoices() async =>
      loadedVoices ?? AzureClient.fallbackVoices;

  /// 연결 확인: 목소리 목록을 불러옵니다. 실패하면 안내 글을 담은 [CloudError]를 던집니다.
  Future<List<VoiceInfo>> connect() async {
    final list = await api.listVoices(region, key.trim());
    loadedVoices = list.isEmpty ? null : list;
    return list;
  }
}

/// Gemini 음성. 같은 문단의 문장을 300자 안에서 묶어 WAV를 받고, 고른 말투를 지시합니다.
/// 음높이는 바꿀 수 없고, 속도는 재생 속도로 바꿉니다.
class GeminiEngine extends CloudEngine {
  GeminiEngine(super.out, {required http.Client client, super.onLog})
    : api = GeminiClient(client);

  final GeminiClient api;

  String key = '';
  String model = GeminiClient.models.first.id;
  String style = GeminiClient.styles.first.style;

  @override
  String get description => 'Gemini';

  @override
  int get groupChars => 300;

  @override
  String? get missingKey => key.trim().isEmpty
      ? 'Gemini 키를 넣어 주세요. 설정의 읽기 엔진에서 Gemini API 키를 넣을 수 있어요.'
      : null;

  /// Gemini 목소리가 아니면(예: 다른 엔진에서 고른 이름) 성별 기본 목소리.
  String get _voiceName {
    final v = voice;
    if (v != null && GeminiClient.validVoice(v.name)) return v.name;
    return v?.gender == 'M' ? 'Charon' : 'Kore';
  }

  @override
  String cacheKey(String text) =>
      ['gm', model, _voiceName, style, text].join('|');

  @override
  Future<Uint8List> fetch(String text) => api.synth(
    key: key.trim(),
    model: model,
    voice: _voiceName,
    text: text,
    style: style,
  );

  @override
  String get mime => 'audio/wav';

  @override
  double get playbackSpeed => speed;

  @override
  String message(Object error) => GeminiClient.message(error);

  @override
  Future<List<VoiceInfo>> koreanVoices() async => GeminiClient.voices;

  /// 연결 확인: 짧은 문장 하나를 만들어 봅니다.
  Future<void> connect() => api.test(key: key.trim(), model: model);
}
