import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:ko_text/ko_text.dart';

import 'cloud_error.dart';
import 'speech_engine.dart';

/// Azure AI Speech 텍스트 음성 변환 (REST API). 웹 페이지의 azure-tts.js와 같은 요청을 보냅니다.
///
/// 키는 사용자가 앱에서 넣고 휴대폰 보안 저장소에만 둡니다. 소스나 저장소에 넣지 마세요.
/// 문서: https://learn.microsoft.com/azure/ai-services/speech-service/rest-text-to-speech
class AzureClient {
  AzureClient(this._http, {DateTime Function()? clock})
    : _now = clock ?? DateTime.now;

  final http.Client _http;
  final DateTime Function() _now;

  static const format = 'audio-24khz-48kbitrate-mono-mp3';
  static const defaultRegion = 'koreacentral';

  /// 목록을 못 불러왔을 때 쓰는 기본 목소리.
  static final fallbackVoices = [
    azureVoice('ko-KR-SunHiNeural', '선히', 'Female'),
    azureVoice('ko-KR-InJoonNeural', '인준', 'Male'),
    azureVoice('ko-KR-HyunsuMultilingualNeural', '현수', 'Male'),
  ];

  final Map<String, (String, DateTime)> _tokens = {};

  static String _region(String region) => region.trim().toLowerCase();

  static Uri _base(String region, String path) => Uri.https(
    '${Uri.encodeComponent(_region(region))}.tts.speech.microsoft.com',
    path,
  );

  static CloudError _classify(int status) => switch (status) {
    401 || 403 => CloudError('auth', status: status),
    429 => CloudError('limit', status: status),
    400 => CloudError('bad', status: status),
    _ => CloudError('http', status: status),
  };

  Future<http.Response> _call(Future<http.Response> Function() send) async {
    try {
      return await send();
    } on CloudError {
      rethrow;
    } catch (e) {
      throw CloudError('network', detail: '$e');
    }
  }

  /// 키로 바로 안 될 때(401)를 대비해 토큰을 받음(10분 유효, 9분 다시 씀).
  Future<String> _bearer(String region, String key) async {
    final id = '${_region(region)}|$key';
    final c = _tokens[id];
    if (c != null && _now().difference(c.$2) < const Duration(minutes: 9)) {
      return c.$1;
    }
    final url = Uri.https(
      '${Uri.encodeComponent(_region(region))}.api.cognitive.microsoft.com',
      '/sts/v1.0/issueToken',
    );
    final res = await _call(
      () => _http.post(url, headers: {'Ocp-Apim-Subscription-Key': key}),
    );
    if (res.statusCode != 200) throw _classify(res.statusCode);
    _tokens[id] = (res.body, _now());
    return res.body;
  }

  Future<http.Response> _withAuth(
    String region,
    String key,
    Future<http.Response> Function(Map<String, String> h) send,
  ) async {
    final res = await _call(() => send({'Ocp-Apim-Subscription-Key': key}));
    if (res.statusCode != 401) return res;
    final t = await _bearer(region, key);
    return _call(() => send({'Authorization': 'Bearer $t'}));
  }

  /// 한국어 목소리 목록.
  Future<List<VoiceInfo>> listVoices(String region, String key) async {
    final res = await _withAuth(
      region,
      key,
      (h) => _http.get(
        _base(region, '/cognitiveservices/voices/list'),
        headers: h,
      ),
    );
    if (res.statusCode != 200) throw _classify(res.statusCode);
    final all = jsonList(res.bodyBytes);
    return [
      for (final v in all)
        if (v is Map && '${v['Locale']}'.toLowerCase() == 'ko-kr')
          azureVoice(
            '${v['ShortName']}',
            '${v['LocalName'] ?? v['DisplayName'] ?? v['ShortName']}',
            '${v['Gender']}',
          ),
    ];
  }

  /// 문장 하나를 MP3로.
  Future<Uint8List> synth({
    required String region,
    required String key,
    required String voice,
    required String text,
    double rate = 1,
    double pitch = 1,
  }) async {
    final body = ssml(text, voice, rate, pitch);
    final res = await _withAuth(
      region,
      key,
      (h) => _http.post(
        _base(region, '/cognitiveservices/v1'),
        headers: {
          ...h,
          'Content-Type': 'application/ssml+xml',
          'X-Microsoft-OutputFormat': format,
        },
        body: body,
      ),
    );
    if (res.statusCode != 200) throw _classify(res.statusCode);
    return res.bodyBytes;
  }

  static String _xml(String s) => s.replaceAllMapped(
    RegExp(r'''[&<>"']'''),
    (m) => const {
      '&': '&amp;',
      '<': '&lt;',
      '>': '&gt;',
      '"': '&quot;',
      "'": '&apos;',
    }[m[0]]!,
  );

  static String _pct(double x) {
    final n = x.round();
    return '${n >= 0 ? '+' : ''}$n%';
  }

  /// 요청 SSML. 속도·음높이는 여기에 넣고, [쉼]·[긴 쉼]은 400ms·1000ms 쉼으로.
  static String ssml(String text, String voice, double rate, double pitch) =>
      "<speak version='1.0' xmlns='http://www.w3.org/2001/10/synthesis' xml:lang='ko-KR'>"
      "<voice name='${_xml(voice)}'><prosody rate='${_pct((rate - 1) * 100)}' pitch='${_pct((pitch - 1) * 50)}'>"
      "${_xml(text).replaceAll(pauseMark, "<break time='400ms'/>").replaceAll(longPauseMark, "<break time='1000ms'/>")}"
      '</prosody></voice></speak>';

  static String message(Object e) {
    final kind = e is CloudError ? e.kind : '';
    return switch (kind) {
      'auth' => 'Azure 키나 지역이 맞지 않아요. Azure 포털의 "키 및 엔드포인트"에서 키와 지역(예: koreacentral)을 다시 확인해 주세요.',
      'limit' => 'Azure 요청 한도에 걸렸어요. 무료(F0) 플랜은 한 달 사용량과 요청 속도에 제한이 있어요. 잠시 뒤 다시 시도해 주세요.',
      'bad' => 'Azure가 요청을 거절했어요. 목소리 이름이나 문장에 문제가 있을 수 있어요.',
      'network' => 'Azure에 연결하지 못했어요. 인터넷 연결과 지역 이름을 확인해 주세요.',
      _ => 'Azure 음성을 만들지 못했어요 (${e is CloudError ? e.status : e}).',
    };
  }
}

/// Azure 목소리 하나. 이름은 ShortName, 화면에는 한국어 이름.
VoiceInfo azureVoice(String shortName, String localName, String gender) =>
    VoiceInfo({
      'name': shortName,
      'locale': 'ko-KR',
      'gender': gender.toLowerCase(),
      'network_required': '0',
      'display':
          '$localName ${shortName.replaceAll(RegExp(r'^ko-KR-|Neural$'), '')}',
    });
