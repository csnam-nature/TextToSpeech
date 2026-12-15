import 'package:flutter/foundation.dart';
import 'package:ko_text/ko_text.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../engines/azure_client.dart';
import '../engines/gemini_client.dart';
import '../reader/sample_text.dart';
import 'key_store.dart';

/// 읽기 엔진 종류.
enum EngineKind { device, azure, gemini }

/// 앱 설정과 입력 글. 바꾸는 즉시 기기에 저장해서 앱을 다시 켜도 남습니다.
///
/// 저장 이름은 웹 페이지(localStorage의 `tts.*`)와 같게 맞췄습니다.
/// Azure·Gemini 키만은 [KeyStore](휴대폰 보안 저장소)에 따로 둡니다.
class AppSettings extends ChangeNotifier {
  AppSettings._(this._prefs, this._keys, this._azKey, this._gmKey) {
    _text = _get('text') ?? sampleText;
    _normalize = (_get('norm') ?? '1') == '1';
    _dict = _get('dict') ?? defaultReadingDict;
    _rate = _num('rate', 1, minRate, maxRate);
    _pitch = _num('pitch', 1, minPitch, maxPitch);
    _gap = _num('gap', 0, 0, maxGap);
    _gender = _get('g') == 'M' ? 'M' : 'F';
    _engine = EngineKind.values.firstWhere(
      (e) => e.name == _get('engine'),
      orElse: () => EngineKind.device,
    );
    _azRegion = _get('azRegion') ?? AzureClient.defaultRegion;
    final m = _get('gmModel') ?? '';
    _gmModel = GeminiClient.models.any((x) => x.id == m)
        ? m
        : GeminiClient.models.first.id;
    final st = _get('gmStyle') ?? 'anchor';
    _gmStyle = GeminiClient.styles.any((x) => x.id == st) ? st : 'anchor';
    _gmCustom = _get('gmCustom') ?? '';
    final th = _get('theme') ?? 'system';
    _theme = themes.contains(th) ? th : 'system';
    final ts = double.tryParse(_get('textSize') ?? '');
    _textSize = textSizes.contains(ts) ? ts! : 1.0;
  }

  static const azKeyName = 'tts.azKey';
  static const gmKeyName = 'tts.gmKey';

  static Future<AppSettings> load({
    KeyStore keys = const SecureKeyStore(),
  }) async {
    final prefs = await SharedPreferences.getInstance();
    Future<String> read(String n) async {
      try {
        return await keys.read(n) ?? '';
      } catch (_) {
        // 보안 저장소를 못 읽으면(백업 복원 등) 키를 다시 넣게 합니다.
        return '';
      }
    }

    return AppSettings._(
      prefs,
      keys,
      await read(azKeyName),
      await read(gmKeyName),
    );
  }

  final KeyStore _keys;

  static const minRate = 0.6, maxRate = 1.6;
  static const minPitch = 0.6, maxPitch = 1.4;
  static const maxGap = 2.0;

  final SharedPreferences _prefs;

  String? _get(String k) => _prefs.getString('tts.$k');

  double _num(String k, double d, double lo, double hi) {
    final v = double.tryParse(_get(k) ?? '');
    return v == null || v.isNaN ? d : v.clamp(lo, hi).toDouble();
  }

  void _set(String k, String v) {
    _prefs.setString('tts.$k', v);
    notifyListeners();
  }

  static String _fmt(double v) => v.toStringAsFixed(1);

  late String _text;
  String get text => _text;
  set text(String v) {
    if (v == _text) return;
    _text = v;
    _set('text', v);
  }

  late bool _normalize;

  /// 숫자·기호를 읽는 대로 바꾸기.
  bool get normalize => _normalize;
  set normalize(bool v) {
    _normalize = v;
    _set('norm', v ? '1' : '0');
  }

  late String _dict;

  /// 읽기 사전 글(한 줄에 `글자=읽는 말`).
  String get dict => _dict;
  set dict(String v) {
    _dict = v;
    _set('dict', v);
  }

  late double _rate;
  double get rate => _rate;
  set rate(double v) {
    _rate = double.parse(_fmt(v.clamp(minRate, maxRate)));
    _set('rate', _fmt(_rate));
  }

  late double _pitch;
  double get pitch => _pitch;
  set pitch(double v) {
    _pitch = double.parse(_fmt(v.clamp(minPitch, maxPitch)));
    _set('pitch', _fmt(_pitch));
  }

  late double _gap;

  /// 문장 사이 쉼(초).
  double get gap => _gap;
  set gap(double v) {
    _gap = double.parse(_fmt(v.clamp(0, maxGap)));
    _set('gap', _fmt(_gap));
  }

  late String _gender;

  /// 'F' 또는 'M'.
  String get gender => _gender;
  set gender(String v) {
    _gender = v == 'M' ? 'M' : 'F';
    _set('g', _gender);
  }

  /// 목소리 저장 이름: 기기 음성은 vF·vM, Azure는 azF·azM, Gemini는 gmF·gmM.
  String _voiceKey(String g) {
    final p = switch (_engine) {
      EngineKind.device => 'v',
      EngineKind.azure => 'az',
      EngineKind.gemini => 'gm',
    };
    return '$p${g == 'M' ? 'M' : 'F'}';
  }

  /// 지금 엔진에서 성별마다 고른 목소리 이름. 없으면 ''.
  String voiceFor(String g) => _get(_voiceKey(g)) ?? '';
  void setVoiceFor(String g, String name) => _set(_voiceKey(g), name);

  late EngineKind _engine;
  EngineKind get engine => _engine;
  set engine(EngineKind v) {
    _engine = v;
    _set('engine', v.name);
  }

  late String _azRegion;

  /// Azure 지역(예: koreacentral).
  String get azRegion => _azRegion;
  set azRegion(String v) {
    _azRegion = v.trim().toLowerCase();
    _set('azRegion', _azRegion);
  }

  String _azKey;
  String get azKey => _azKey;
  set azKey(String v) {
    _azKey = v.trim();
    _keys.write(azKeyName, _azKey);
    notifyListeners();
  }

  String _gmKey;
  String get gmKey => _gmKey;
  set gmKey(String v) {
    _gmKey = v.trim();
    _keys.write(gmKeyName, _gmKey);
    notifyListeners();
  }

  late String _gmModel;
  String get gmModel => _gmModel;
  set gmModel(String v) {
    _gmModel = GeminiClient.model(v).id;
    _set('gmModel', _gmModel);
  }

  late String _gmStyle;

  /// 말투 id(anchor, pt, guide, friendly, none, custom).
  String get gmStyle => _gmStyle;
  set gmStyle(String v) {
    _gmStyle = v;
    _set('gmStyle', v);
  }

  late String _gmCustom;

  /// '직접 입력' 말투 글.
  String get gmCustom => _gmCustom;
  set gmCustom(String v) {
    _gmCustom = v;
    _set('gmCustom', v);
  }

  /// Gemini에 보낼 말투 지시문.
  String get gmStyleText => GeminiClient.styleText(_gmStyle, _gmCustom);

  /// 화면 색: 휴대폰 설정 따름(system), 밝게(light), 어둡게(dark).
  static const themes = ['system', 'light', 'dark'];

  late String _theme;
  String get theme => _theme;
  set theme(String v) {
    _theme = themes.contains(v) ? v : 'system';
    _set('theme', _theme);
  }

  /// 글자 크기 배율. 휴대폰의 글자 크기 설정 위에 한 번 더 곱합니다.
  static const textSizes = [1.0, 1.15, 1.3, 1.5];

  late double _textSize;
  double get textSize => _textSize;
  set textSize(double v) {
    _textSize = textSizes.contains(v) ? v : 1.0;
    _set('textSize', _textSize.toString());
  }

  static String textSizeLabel(double v) => switch (v) {
    1.15 => '크게',
    1.3 => '더 크게',
    1.5 => '아주 크게',
    _ => '보통',
  };

  /// 화면에 보일 값들.
  static String rateLabel(double v) => '${_fmt(v)}배';
  static String pitchLabel(double p) =>
      p < 0.95 ? '낮게 ${_fmt(p)}' : (p > 1.05 ? '높게 ${_fmt(p)}' : '보통');
  static String gapLabel(double g) => g > 0 ? '${_fmt(g)}초' : '없음';
}
