import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:ko_text/ko_text.dart';

import 'cloud_error.dart';
import 'speech_engine.dart';

/// Gemini 음성 모델 하나. [newFormat]이면 말투를 speech_metadata.style로 보내고,
/// 아니면(2.5 미리보기 모델) 문장 앞 지시문으로 보냅니다.
class GeminiModel {
  const GeminiModel(this.id, this.label, {required this.newFormat});
  final String id;
  final String label;
  final bool newFormat;
}

/// 말투 미리 설정. [style]은 모델에 그대로 가는 지시문입니다.
class GeminiStyle {
  const GeminiStyle(this.id, this.label, this.style);
  final String id;
  final String label;
  final String style;
}

/// Google Gemini 음성 생성 (Gemini API). 웹 페이지의 gemini-tts.js와 같은 요청을 보냅니다.
///
/// 키는 사용자가 앱에서 넣고 휴대폰 보안 저장소에만 둡니다. 소스나 저장소에 넣지 마세요.
/// 문서: https://ai.google.dev/gemini-api/docs/generate-content/speech-generation
class GeminiClient {
  GeminiClient(this._http);

  final http.Client _http;

  static const api = 'https://generativelanguage.googleapis.com/v1beta';

  static const models = [
    GeminiModel(
      'gemini-3.8-flash-tts',
      'Gemini 3.8 Flash TTS',
      newFormat: true,
    ),
    GeminiModel(
      'gemini-3.8-flash-lite-tts',
      'Gemini 3.8 Flash-Lite TTS (빠름)',
      newFormat: true,
    ),
    GeminiModel(
      'gemini-2.5-flash-preview-tts',
      'Gemini 2.5 Flash TTS 미리보기 (무료 사용량 있음)',
      newFormat: false,
    ),
  ];

  static GeminiModel model(String id) =>
      models.firstWhere((m) => m.id == id, orElse: () => models.first);

  /// 기본 목소리 30개. 성별은 같은 이름을 쓰는 Google Chirp 3 HD 목소리 목록 기준.
  static final voices = [
    for (final v in const [
      ['Kore', 'F', '단단한'],
      ['Zephyr', 'F', '밝은'],
      ['Leda', 'F', '젊은'],
      ['Aoede', 'F', '산뜻한'],
      ['Callirrhoe', 'F', '편안한'],
      ['Autonoe', 'F', '밝은'],
      ['Despina', 'F', '부드러운'],
      ['Erinome', 'F', '또렷한'],
      ['Laomedeia', 'F', '경쾌한'],
      ['Achernar', 'F', '여린'],
      ['Gacrux', 'F', '성숙한'],
      ['Pulcherrima', 'F', '힘 있는'],
      ['Vindemiatrix', 'F', '온화한'],
      ['Sulafat', 'F', '따뜻한'],
      ['Charon', 'M', '정보 전달형'],
      ['Orus', 'M', '단단한'],
      ['Puck', 'M', '경쾌한'],
      ['Fenrir', 'M', '들뜬'],
      ['Iapetus', 'M', '또렷한'],
      ['Alnilam', 'M', '단단한'],
      ['Rasalgethi', 'M', '정보 전달형'],
      ['Sadaltager', 'M', '박식한'],
      ['Schedar', 'M', '고른'],
      ['Algieba', 'M', '부드러운'],
      ['Umbriel', 'M', '편안한'],
      ['Enceladus', 'M', '숨결 섞인'],
      ['Algenib', 'M', '거친'],
      ['Achird', 'M', '친근한'],
      ['Zubenelgenubi', 'M', '가벼운'],
      ['Sadachbia', 'M', '활기찬'],
    ])
      VoiceInfo({
        'name': v[0],
        'locale': 'ko-KR',
        'gender': v[1] == 'F' ? 'female' : 'male',
        'network_required': '0',
        'display': v[0],
        'desc': v[2],
      }),
  ];

  static const styles = [
    GeminiStyle(
      'anchor',
      '아나운서 (뉴스)',
      'A professional Korean TV news anchor. Clear, confident and trustworthy, '
          'standard Seoul pronunciation, measured pace, crisp articulation, calm and neutral tone.',
    ),
    GeminiStyle(
      'pt',
      'PT 발표',
      'A confident business presenter giving a slide presentation to an audience. '
          'Clear and engaging, steady pace, light emphasis on key numbers and keywords, '
          'natural pauses between points.',
    ),
    GeminiStyle(
      'guide',
      '차분한 안내 방송',
      'A calm and polite public guidance announcement, like a station or EV charger '
          'voice guide. Slow, clear and reassuring.',
    ),
    GeminiStyle(
      'friendly',
      '밝고 친근하게',
      'Warm, bright and friendly, natural conversational tone.',
    ),
    GeminiStyle('none', '지정하지 않음', ''),
    GeminiStyle('custom', '직접 입력', ''),
  ];

  /// 말투 id와 직접 입력한 글로 실제 지시문을 고릅니다.
  static String styleText(String id, String custom) {
    if (id == 'custom') return custom.trim();
    for (final s in styles) {
      if (s.id == id) return s.style;
    }
    return '';
  }

  static bool validVoice(String name) =>
      RegExp(r'^voice(key)?_').hasMatch(name) ||
      voices.any((v) => v.name == name);

  /// 새 모델은 쉼 태그를 알아듣습니다.
  static String pauseTags(String t) => t
      .replaceAll(pauseMark, ' <short pause> ')
      .replaceAll(longPauseMark, ' <long pause> ')
      .replaceAll(RegExp(r' {2,}'), ' ')
      .trim();

  /// 요청 본문.
  static Map<String, Object?> body({
    required String model,
    required String voice,
    required String text,
    String style = '',
  }) {
    final m = GeminiClient.model(model);
    final st = style.trim();
    // 2.5 모델은 쉼 태그 대신 쉼표·말줄임표.
    final t = m.newFormat
        ? pauseTags(text)
        : text
              .replaceAll(RegExp('\\s*$pauseMark\\s*'), ', ')
              .replaceAll(RegExp('\\s*$longPauseMark\\s*'), '… ')
              .replaceAll(RegExp(r' {2,}'), ' ')
              .trim();
    final part = <String, Object?>{'text': t};
    if (m.newFormat) {
      if (st.isNotEmpty) part['speech_metadata'] = {'style': st};
    } else if (st.isNotEmpty) {
      part['text'] =
          'Read the following Korean text aloud in this style: $st\nText: $t';
    }
    final voiceConfig = m.newFormat
        ? {'voice': voice}
        : {
            'prebuiltVoiceConfig': {'voiceName': voice},
          };
    return {
      'contents': [
        {
          'role': 'user',
          'parts': [part],
        },
      ],
      'generationConfig': {
        'responseModalities': ['AUDIO'],
        'speechConfig': {'voiceConfig': voiceConfig},
      },
    };
  }

  static CloudError _fail(http.Response res) {
    final j = jsonOf(res.bodyBytes);
    final err = (j is Map && j['error'] is Map) ? j['error'] as Map : const {};
    final m = '${err['message'] ?? ''}';
    final reasons = jsonEncode(err['details'] ?? '');
    final s = res.statusCode;
    final kind =
        RegExp(
              r'API_KEY_INVALID|API key',
              caseSensitive: false,
            ).hasMatch(m + reasons) ||
            s == 401
        ? 'auth'
        : switch (s) {
            403 => 'denied',
            429 => 'limit',
            404 => 'model',
            400 => 'bad',
            _ => 'http',
          };
    return CloudError(kind, status: s, detail: m);
  }

  /// 문장(또는 문장 묶음) 하나를 WAV로.
  Future<Uint8List> synth({
    required String key,
    required String model,
    required String voice,
    required String text,
    String style = '',
  }) async {
    if (!validVoice(voice)) throw CloudError('voice', detail: voice);
    final url = Uri.parse(
      '$api/models/${Uri.encodeComponent(GeminiClient.model(model).id)}:generateContent',
    );
    final http.Response res;
    try {
      res = await _http.post(
        url,
        headers: {'x-goog-api-key': key, 'Content-Type': 'application/json'},
        body: jsonEncode(
          body(model: model, voice: voice, text: text, style: style),
        ),
      );
    } catch (e) {
      throw CloudError('network', detail: '$e');
    }
    if (res.statusCode < 200 || res.statusCode >= 300) throw _fail(res);
    return audioBytes(jsonOf(res.bodyBytes));
  }

  /// 연결 확인: 짧은 문장 하나를 만들어 봅니다.
  Future<Uint8List> test({required String key, required String model}) =>
      synth(key: key, model: model, voice: 'Kore', text: '연결 확인');

  static bool _isRiff(List<int> b) =>
      b.length > 12 && b[0] == 82 && b[1] == 73 && b[2] == 70 && b[3] == 70;

  /// 응답의 오디오를 WAV 바이트로. WAV면 그대로, 머리말 없는 PCM이면 머리말을 붙입니다.
  static Uint8List audioBytes(Object? json) {
    Map? first;
    if (json is Map && json['candidates'] is List) {
      final c = json['candidates'] as List;
      if (c.isNotEmpty && c.first is Map) first = c.first as Map;
    }
    final content = first?['content'];
    final parts = content is Map && content['parts'] is List
        ? content['parts'] as List
        : const [];
    for (final p in parts) {
      if (p is! Map) continue;
      final d = p['inlineData'] ?? p['inline_data'];
      if (d is Map && d['data'] is String && (d['data'] as String).isNotEmpty) {
        final bytes = base64Decode(d['data'] as String);
        final mime = '${d['mimeType'] ?? d['mime_type'] ?? ''}';
        if (_isRiff(bytes) ||
            RegExp('wav', caseSensitive: false).hasMatch(mime)) {
          return bytes;
        }
        final rate =
            int.tryParse(RegExp(r'rate=(\d+)').firstMatch(mime)?[1] ?? '') ??
            24000;
        return wavFromPcm16(bytes, rate);
      }
    }
    var reason = '${first?['finishReason'] ?? ''}';
    if (reason.isEmpty && json is Map && json['promptFeedback'] is Map) {
      reason = '${(json['promptFeedback'] as Map)['blockReason'] ?? ''}';
    }
    throw CloudError('empty', status: 200, detail: reason);
  }

  /// 16비트 PCM에 WAV 머리말 붙이기.
  static Uint8List wavFromPcm16(List<int> pcm, int rate, [int channels = 1]) {
    final out = Uint8List(44 + pcm.length);
    final v = ByteData.sublistView(out);
    void w(int o, String s) {
      for (var j = 0; j < s.length; j++) {
        out[o + j] = s.codeUnitAt(j);
      }
    }

    w(0, 'RIFF');
    v.setUint32(4, 36 + pcm.length, Endian.little);
    w(8, 'WAVE');
    w(12, 'fmt ');
    v.setUint32(16, 16, Endian.little);
    v.setUint16(20, 1, Endian.little);
    v.setUint16(22, channels, Endian.little);
    v.setUint32(24, rate, Endian.little);
    v.setUint32(28, rate * channels * 2, Endian.little);
    v.setUint16(32, channels * 2, Endian.little);
    v.setUint16(34, 16, Endian.little);
    w(36, 'data');
    v.setUint32(40, pcm.length, Endian.little);
    out.setRange(44, out.length, pcm);
    return out;
  }

  static String message(Object e) {
    final c = e is CloudError ? e : null;
    final detail = c == null || c.detail.isEmpty ? '' : ' (${c.detail})';
    return switch (c?.kind) {
      'auth' =>
        'Gemini API 키가 맞지 않아요. Google AI Studio의 API 키 화면에서 키를 다시 복사해 넣어 주세요.',
      'denied' =>
        'Gemini가 이 키로는 쓸 수 없다고 했어요. 키에 Gemini API 사용이 허용돼 있는지, 이 모델이나 기능을 쓸 수 있는 계정인지 확인해 주세요.$detail',
      'limit' => 'Gemini 요청 한도에 걸렸어요. 무료 사용량은 1분·하루 요청 수에 제한이 있어요. 잠시 뒤 다시 시도하거나 다른 모델을 골라 보세요.',
      'voice' => '"${c!.detail}"은(는) Gemini 목소리가 아니에요. 목소리 목록에서 다시 골라 주세요.',
      'model' => '이 모델을 찾지 못했어요. 모델 목록에서 다른 모델을 골라 주세요.',
      'bad' => 'Gemini가 요청을 거절했어요. 목소리·모델·말투 설정을 확인해 주세요.$detail',
      'empty' => 'Gemini가 음성을 돌려주지 않았어요$detail. 문장을 조금 바꾸거나 다시 시도해 주세요.',
      'network' => 'Gemini에 연결하지 못했어요. 인터넷 연결을 확인해 주세요.',
      _ => 'Gemini 음성을 만들지 못했어요 (${c?.status ?? e}).',
    };
  }
}
