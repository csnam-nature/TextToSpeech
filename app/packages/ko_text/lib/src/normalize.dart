/// 한국어 읽기 정규화.
///
/// 웹의 web/ko-normalize.js를 한 줄씩 옮긴 것입니다. 기기 음성이 숫자와
/// 기호를 어색하게 읽는 문제를 줄이려고, 읽기 직전에 문장을 소리 나는
/// 대로 한글로 바꿉니다.
///
///     15,000원 → 만 오천 원      3개 → 세 개      14:30 → 오후 두 시 삼십 분
///     2026.12.15 → 이천이십육 년 십이 월 십오 일      6월 → 유월
///     010-1234-5678 → 공일공, 일이삼사, 오육칠팔      7kWh → 칠 킬로와트시
///
/// 규칙을 바꿀 때는 JS와 이 파일을 같이 고치고, 두 쪽이 같은 시험
/// 파일(tests/fixtures/ko-normalize.json)을 통과하는지 확인합니다.
library;

const List<String> _d = ['영', '일', '이', '삼', '사', '오', '육', '칠', '팔', '구'];
const List<String> _digitRead = ['공', '일', '이', '삼', '사', '오', '육', '칠', '팔', '구'];

int _int(String s) => int.parse(s);

/// 아주 긴 숫자(정수 범위를 넘는 값)도 오류 없이 다루려고, 넘치면 큰 값으로 봅니다.
const int _huge = 1 << 53;
int _count(String s) {
  final v = int.tryParse(s.replaceAll(',', ''));
  return v == null || v > _huge ? _huge : v;
}

/// 숫자 문자열을 고유어로. 너무 크면 한자어로 읽습니다.
String _nativeStr(String s) {
  final v = _count(s);
  return v >= _huge ? sino(s) : native(v);
}

/// 1..9999를 한자어로. 1은 천·백·십 앞에서 생략(천이백, 십오).
String _sinoSmall(int n) {
  const units = ['천', '백', '십', ''];
  const div = [1000, 100, 10, 1];
  final b = StringBuffer();
  for (var i = 0; i < 4; i++) {
    final d = (n ~/ div[i]) % 10;
    if (d == 0) continue;
    b
      ..write(d == 1 && i < 3 ? '' : _d[d])
      ..write(units[i]);
  }
  return b.toString();
}

/// 한자어 수사: 12345 → 만 이천삼백사십오, 120000000 → 일억 이천만.
String sino(String numStr) {
  var s = numStr.replaceAll(',', '');
  if (!RegExp(r'^\d+$').hasMatch(s)) return s;
  s = s.replaceFirst(RegExp(r'^0+(?=\d)'), '');
  if (s == '0') return '영';
  if (s.length > 20) return digits(s);
  const big = ['', '만', '억', '조', '경'];
  final parts = <String>[];
  for (var g = 0; s.isNotEmpty; g++) {
    final cut = s.length > 4 ? s.length - 4 : 0;
    final chunk = _int(s.substring(cut));
    s = s.substring(0, cut);
    if (chunk != 0) {
      parts.insert(0, (g == 1 && chunk == 1 ? '' : _sinoSmall(chunk)) + big[g]);
    }
  }
  return parts.join(' ');
}

/// 숫자를 한 자리씩: 010 → 공일공.
String digits(String s) =>
    s.replaceAll(RegExp(r'\D'), '').split('').map((c) => _digitRead[_int(c)]).join();

/// 3.14 → 삼 점 일사.
String _decimal(String numStr) {
  final p = numStr.replaceAll(',', '').split('.');
  var r = sino(p[0]);
  if (p.length > 1 && p[1].isNotEmpty) {
    r += ' 점 ${p[1].split('').map((c) {
      final v = int.tryParse(c);
      return v == null ? c : _d[v];
    }).join()}';
  }
  return r;
}

const List<String> _tens = ['', '열', '스물', '서른', '마흔', '쉰', '예순', '일흔', '여든', '아흔'];
const List<String> _ones = ['', '한', '두', '세', '네', '다섯', '여섯', '일곱', '여덟', '아홉'];

/// 고유어 수사(관형형): 1 한, 20 스무, 21 스물한. 100 이상은 백 단위를 한자어로(120 백스무).
String native(int n) {
  if (n == 0) return '영';
  if (n >= 100) {
    final rest = n % 100;
    final head = sino('${n - rest}');
    return rest != 0 ? head + native(rest) : head;
  }
  if (n == 20) return '스무';
  return _tens[n ~/ 10] + _ones[n % 10];
}

String _month(String s) {
  final n = _int(s);
  return n == 6 ? '유' : n == 10 ? '시' : sino('$n');
}

/// 고유어로 읽는 단위. '대'는 20대·30대(나이대)처럼 10의 배수면 한자어.
const String _nativeCounters =
    '시간|시|개|명|살|마리|잔|권|병|벌|채|켤레|송이|그루|군데|가지|곳|달|장|통|줄|척|자루|쌍|대';
final RegExp _nativeRe =
    RegExp('(\\d{1,3}(?:,\\d{3})+|\\d+)\\s?($_nativeCounters)');

/// 단위 뒤에 이 글자가 오면 다른 낱말: 3개월, 5달러, 3시장, 2대표 ...
const Map<String, String> _notCounter = {
  '개': '월', '달': '러', '시': '장청각', '대': '표학교', '병': '원',
  '장': '소', '통': '화', '명': '절', '살': '균',
};

final List<String> _rangeUnits = _stableSortByLengthDesc(
    '$_nativeCounters|개월|원|달러|분|초|일|년|주|층|회|도|퍼센트|세|kWh|kW|km|kg|cm|mm|%|℃|°C'
        .split('|'),
    (s) => s);

const List<List<String>> _units = [
  ['kWh', '킬로와트시'], ['MWh', '메가와트시'], ['Wh', '와트시'], ['kW', '킬로와트'], ['MW', '메가와트'],
  ['km/h', '킬로미터 퍼 아워'], ['km', '킬로미터'], ['cm', '센티미터'], ['mm', '밀리미터'], ['m²', '제곱미터'], ['㎡', '제곱미터'],
  ['kg', '킬로그램'], ['mg', '밀리그램'], ['ml', '밀리리터'], ['mL', '밀리리터'], ['L', '리터'],
  ['℃', '도'], ['°C', '도'], ['°', '도'], ['%', '퍼센트'], ['GB', '기가바이트'], ['MB', '메가바이트'], ['TB', '테라바이트'],
  ['Hz', '헤르츠'], ['kV', '킬로볼트'], ['V', '볼트'], ['mA', '밀리암페어'], ['A', '암페어'], ['W', '와트'],
  ['m', '미터'], ['g', '그램'],
];

/// JS의 esc()와 같은 문자를 이스케이프.
String _esc(String s) =>
    s.replaceAllMapped(RegExp(r'[.*+?^${}()|[\]\\/]'), (m) => '\\${m[0]}');

final RegExp _rangeRe = RegExp(
    '(\\d[\\d,.]*)\\s?[~∼]\\s?(\\d[\\d,.]*)\\s?(${_rangeUnits.map(_esc).join('|')})?');
final Map<String, String> _unitMap = {for (final u in _units) u[0]: u[1]};
final RegExp _unitRe = RegExp(
    '(\\d{1,3}(?:,\\d{3})+|\\d+)(\\.\\d+)?\\s?(${_units.map((u) => _esc(u[0])).join('|')})(?![A-Za-z])');

const Map<String, String> _letters = {
  'A': '에이', 'B': '비', 'C': '씨', 'D': '디', 'E': '이', 'F': '에프', 'G': '지',
  'H': '에이치', 'I': '아이', 'J': '제이', 'K': '케이', 'L': '엘', 'M': '엠', 'N': '엔',
  'O': '오', 'P': '피', 'Q': '큐', 'R': '알', 'S': '에스', 'T': '티', 'U': '유',
  'V': '브이', 'W': '더블유', 'X': '엑스', 'Y': '와이', 'Z': '지',
};
const Map<String, String> _week = {
  '월': '월요일', '화': '화요일', '수': '수요일', '목': '목요일',
  '금': '금요일', '토': '토요일', '일': '일요일',
};

/// 길이가 긴 것부터, 길이가 같으면 원래 순서대로(JS sort와 같은 안정 정렬).
List<T> _stableSortByLengthDesc<T>(List<T> list, String Function(T) key) {
  final indexed = [for (var i = 0; i < list.length; i++) (i, list[i])];
  indexed.sort((a, b) {
    final c = key(b.$2).length - key(a.$2).length;
    return c != 0 ? c : a.$1 - b.$1;
  });
  return [for (final e in indexed) e.$2];
}

/// 읽기 사전 한 줄.
class DictEntry {
  const DictEntry(this.word, this.reading);
  final String word;
  final String reading;
  @override
  String toString() => '$word=$reading';
}

/// 웹 페이지의 기본 읽기 사전과 같은 내용.
const String defaultReadingDict = 'OCPP=오씨피피\nWi-Fi=와이파이\napp=앱';

/// "단어=읽는 법" 줄들을 읽습니다. 긴 단어부터 바꾸도록 정렬합니다.
List<DictEntry> parseDict(String? text) {
  final list = <DictEntry>[];
  for (final line in (text ?? '').split('\n')) {
    final i = line.indexOf('=');
    if (i < 1) continue;
    final k = line.substring(0, i).trim();
    final v = line.substring(i + 1).trim();
    if (k.isNotEmpty) list.add(DictEntry(k, v));
  }
  return _stableSortByLengthDesc(list, (e) => e.word);
}

String _hourText(String h0, String m0, String? s0) {
  final h = _int(h0);
  final m = _int(m0);
  var pre = '';
  var hh = h;
  if (h == 0) {
    pre = '밤 ';
    hh = 12;
  } else if (h == 12) {
    pre = '낮 ';
  } else if (h > 12 && h < 24) {
    pre = '오후 ';
    hh = h - 12;
  }
  var r = '$pre${native(hh)} 시';
  if (m != 0) r += ' ${sino('$m')} 분';
  if (s0 != null && _int(s0) != 0) r += ' ${sino('${_int(s0)}')} 초';
  return r;
}

final RegExp _alnum = RegExp(r'^[A-Za-z0-9]+$');

/// 문장을 읽는 대로 바꿉니다.
///
/// [dict]는 "단어=읽는 법" 줄들입니다(웹의 읽기 사전과 같은 형식).
/// [spellCaps]가 false면 QR→큐알 같은 대문자 약어 풀어 읽기를 하지 않습니다.
String normalize(String input, {String? dict, bool spellCaps = true}) {
  var t = input;

  // 1) 사용자 읽기 사전 (먼저 적용)
  for (final p in parseDict(dict)) {
    if (_alnum.hasMatch(p.word)) {
      t = t.replaceAllMapped(
          RegExp('(^|[^A-Za-z0-9])${_esc(p.word)}(?![A-Za-z0-9])'),
          (m) => m[1]! + p.reading);
    } else {
      t = t.replaceAll(p.word, p.reading);
    }
  }

  // 2) 날짜: 2026-12-15, 2026.12.15, 2026/12/15 (+ (월) 요일)
  t = t.replaceAllMapped(
      RegExp(r'(\d{4})[-./](\d{1,2})[-./](\d{1,2})\.?(?:\s?\(([월화수목금토일])\))?'),
      (m) =>
          '${sino(m[1]!)} 년 ${_month(m[2]!)} 월 ${sino('${_int(m[3]!)}')} 일'
          '${m[4] != null ? ' ${_week[m[4]]}' : ''}');
  t = t.replaceAllMapped(
      RegExp(r'\(([월화수목금토일])\)'), (m) => ' ${_week[m[1]]}');

  // 3) 시각: 14:30, 09:05:10
  t = t.replaceAllMapped(
      RegExp(r'(^|[^\d:])([01]?\d|2[0-4]):([0-5]\d)(?::([0-5]\d))?(?![\d:])'),
      (m) => m[1]! + _hourText(m[2]!, m[3]!, m[4]));

  // 4) 전화번호: 010-1234-5678, 02-123-4567, 1588-1234
  t = t.replaceAllMapped(
      RegExp(r'(^|[^\d-])(0\d{1,2})-(\d{3,4})-(\d{4})(?![\d-])'),
      (m) => '${m[1]}${digits(m[2]!)}, ${digits(m[3]!)}, ${digits(m[4]!)}');
  t = t.replaceAllMapped(RegExp(r'(^|[^\d-])(1[5-9]\d{2})-(\d{4})(?![\d-])'),
      (m) => '${m[1]}${digits(m[2]!)}, ${digits(m[3]!)}');

  // 음수: -5℃ → 마이너스 오 도
  t = t.replaceAllMapped(RegExp(r'(^|[\s(])-(?=\d)'), (m) => '${m[1]}마이너스 ');

  // 5) 통화 기호: ₩15,000 / $3.5
  t = t.replaceAllMapped(RegExp(r'₩\s?(\d[\d,]*)'), (m) => '${m[1]}원');
  t = t.replaceAllMapped(
      RegExp(r'\$\s?(\d[\d,]*(?:\.\d+)?)'), (m) => '${m[1]} 달러');

  // 6) 범위: 3~5개 → 3개에서 5개 (아래 단계에서 세 개에서 다섯 개로)
  t = t.replaceAllMapped(_rangeRe, (m) {
    final unit = m[3];
    if (unit != null && unit.isNotEmpty) return '${m[1]}$unit에서 ${m[2]}$unit';
    return '${m[1]}에서 ${m[2]}';
  });

  // 7) 몇 번째: 1번째 → 첫 번째. 횟수의 '번'은 고유어, 번호는 한자어
  t = t.replaceAllMapped(RegExp(r'(\d+)\s?번째'),
      (m) => '${_count(m[1]!) == 1 ? '첫' : _nativeStr(m[1]!)} 번째');
  t = t.replaceAllMapped(
      RegExp(r'(\d+)\s?번(?=\s?(씩|더|만|정도|이나|밖에|쯤|도|은|을|이고|이에요|입니다|했|하))'),
      (m) => '${_nativeStr(m[1]!)} 번');

  // 8) 월: 6월 → 유월, 10월 → 시월
  t = t.replaceAllMapped(RegExp(r'(\d{1,2})\s?월(?![가-힣]*요일)'), (m) {
    final n = _int(m[1]!);
    return n >= 1 && n <= 12 ? '${_month(m[1]!)}월' : '${sino(m[1]!)}월';
  });

  // 9) 고유어 단위: 3개, 2명, 5시 30분, 1시간, 20살
  t = t.replaceAllMapped(_nativeRe, (m) {
    final all = m[0]!;
    final n = m[1]!;
    final c = m[2]!;
    final nextAt = m.end;
    final next = nextAt < m.input.length ? m.input[nextAt] : '';
    if (next.isNotEmpty && (_notCounter[c]?.contains(next) ?? false)) return all;
    final v = _count(n);
    if (c == '대' && v >= 10 && v % 10 == 0) return '${sino(n)} 대';
    if (c == '시' && v > 24) return '${sino(n)} 시';
    if (v > 9999) return '${sino(n)} $c';
    return '${_nativeStr(n)} $c';
  });

  // 10) 단위 기호: 7kWh, 3.5%, 25℃, 120km
  t = t.replaceAllMapped(
      _unitRe, (m) => '${_decimal(m[1]! + (m[2] ?? ''))} ${_unitMap[m[3]]}');

  // 11) 금액: 15,000원 → 만 오천 원
  t = t.replaceAllMapped(
      RegExp(r'(\d{1,3}(?:,\d{3})+|\d+)(\.\d+)?\s?(원|달러|엔|위안|유로)'),
      (m) => '${_decimal(m[1]! + (m[2] ?? ''))} ${m[3]}');

  // 12) 남은 숫자 → 한자어. 0으로 시작하는 번호는 한 자리씩
  t = t.replaceAllMapped(RegExp(r'(\d{1,3}(?:,\d{3})+|\d+)(\.\d+)?'), (m) {
    final n = m[1]!;
    final dec = m[2];
    if (dec == null && n.length > 1 && n[0] == '0' && !n.contains(',')) {
      return digits(n);
    }
    return _decimal(n + (dec ?? ''));
  });

  // 13) 영문 약어(대문자 2~5자): QR → 큐알, EV → 이브이
  if (spellCaps) {
    t = t.replaceAllMapped(RegExp(r'(^|[^A-Za-z])([A-Z]{2,5})(?![A-Za-z])'),
        (m) => m[1]! + m[2]!.split('').map((c) => _letters[c]!).join());
  }

  // 14) 남은 기호
  t = t
      .replaceAll(RegExp(r'\s?&\s?'), ' 앤 ')
      .replaceAll(RegExp(r'\s?\+\s?(?=[가-힣\d])'), ' 플러스 ')
      .replaceAll(RegExp(r'[*#_]{2,}'), ' ');
  return t.replaceAll(RegExp(r'[ \t]{2,}'), ' ');
}
