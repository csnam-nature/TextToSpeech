import 'package:flutter/foundation.dart';
import 'package:ko_text/ko_text.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../reader/sample_text.dart';

/// 읽기 엔진 종류. Azure·Gemini는 다음 단계에서 붙입니다.
enum EngineKind { device, azure, gemini }

/// 앱 설정과 입력 글. 바꾸는 즉시 기기에 저장해서 앱을 다시 켜도 남습니다.
///
/// 저장 이름은 웹 페이지(localStorage의 `tts.*`)와 같게 맞췄습니다.
class AppSettings extends ChangeNotifier {
  AppSettings._(this._prefs) {
    _text = _get('text') ?? sampleText;
    _normalize = (_get('norm') ?? '1') == '1';
    _dict = _get('dict') ?? defaultReadingDict;
    _rate = _num('rate', 1, minRate, maxRate);
    _pitch = _num('pitch', 1, minPitch, maxPitch);
    _gap = _num('gap', 0, 0, maxGap);
    _gender = _get('g') == 'M' ? 'M' : 'F';
    _voiceF = _get('vF') ?? '';
    _voiceM = _get('vM') ?? '';
    _engine = EngineKind.values.firstWhere((e) => e.name == _get('engine'),
        orElse: () => EngineKind.device);
    // 아직 쓸 수 없는 엔진이 저장돼 있으면 기기 음성으로.
    if (!isAvailable(_engine)) _engine = EngineKind.device;
  }

  static Future<AppSettings> load() async =>
      AppSettings._(await SharedPreferences.getInstance());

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

  late String _voiceF;
  late String _voiceM;

  /// 성별마다 고른 목소리 이름. 없으면 ''.
  String voiceFor(String g) => g == 'M' ? _voiceM : _voiceF;
  void setVoiceFor(String g, String name) {
    if (g == 'M') {
      _voiceM = name;
      _set('vM', name);
    } else {
      _voiceF = name;
      _set('vF', name);
    }
  }

  late EngineKind _engine;
  EngineKind get engine => _engine;
  set engine(EngineKind v) {
    if (!isAvailable(v)) return;
    _engine = v;
    _set('engine', v.name);
  }

  static bool isAvailable(EngineKind e) => e == EngineKind.device;

  /// 화면에 보일 값들.
  static String rateLabel(double v) => '${_fmt(v)}배';
  static String pitchLabel(double p) =>
      p < 0.95 ? '낮게 ${_fmt(p)}' : (p > 1.05 ? '높게 ${_fmt(p)}' : '보통');
  static String gapLabel(double g) => g > 0 ? '${_fmt(g)}초' : '없음';
}
