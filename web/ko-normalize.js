/* 한국어 읽기 정규화 (Korean text normalization for TTS)
 * 브라우저 음성(speechSynthesis)이 숫자·기호를 어색하게 읽는 문제를 줄이기 위해,
 * 읽기 직전에 문장을 "소리 나는 대로" 한글로 바꿉니다.
 *   15,000원 → 만 오천 원      3개 → 세 개          14:30 → 오후 두 시 삼십 분
 *   2026.12.15 → 이천이십육 년 십이 월 십오 일      6월 → 유월
 *   010-1234-5678 → 공일공, 일이삼사, 오육칠팔      3.5% → 삼 점 오 퍼센트
 *   7kWh → 칠 킬로와트시       QR → 큐알
 * 브라우저와 Node 양쪽에서 쓸 수 있습니다: window.KoNormalize / require('./ko-normalize.js')
 */
(function (root) {
  'use strict';
  var D = ['영', '일', '이', '삼', '사', '오', '육', '칠', '팔', '구'];
  var DIGIT_READ = ['공', '일', '이', '삼', '사', '오', '육', '칠', '팔', '구'];

  /* 한자어 수사: 12345 → 만이천삼백사십오, 120000000 → 일억 이천만 */
  function sinoSmall(n) { // 1..9999
    var s = '', units = ['천', '백', '십', ''], div = [1000, 100, 10, 1];
    for (var i = 0; i < 4; i++) {
      var d = Math.floor(n / div[i]) % 10;
      if (!d) continue;
      s += (d === 1 && i < 3 ? '' : D[d]) + units[i];
    }
    return s;
  }
  function sino(numStr) {
    var s = String(numStr).replace(/,/g, '');
    if (!/^\d+$/.test(s)) return s;
    s = s.replace(/^0+(?=\d)/, '');
    if (s === '0') return '영';
    if (s.length > 20) return digits(s);
    var big = ['', '만', '억', '조', '경'], parts = [];
    for (var g = 0; s.length > 0; g++) {
      var chunk = parseInt(s.slice(-4), 10);
      s = s.slice(0, -4);
      if (chunk) parts.unshift((g === 1 && chunk === 1 ? '' : sinoSmall(chunk)) + big[g]);
    }
    return parts.join(' ');
  }
  function digits(s) { return String(s).replace(/\D/g, '').split('').map(function (c) { return DIGIT_READ[+c]; }).join(''); }
  function decimal(numStr) { // 3.14 → 삼 점 일사
    var p = String(numStr).replace(/,/g, '').split('.');
    var r = sino(p[0]);
    if (p.length > 1 && p[1] !== '') r += ' 점 ' + p[1].split('').map(function (c) { return D[+c]; }).join('');
    return r;
  }

  /* 고유어 수사 (관형형): 1 한, 2 두, 3 세, 4 네, 20 스무, 21 스물한 ... 99 아흔아홉. 100 이상은 백 단위를 한자어로 */
  var TENS = ['', '열', '스물', '서른', '마흔', '쉰', '예순', '일흔', '여든', '아흔'];
  var ONES = ['', '한', '두', '세', '네', '다섯', '여섯', '일곱', '여덟', '아홉'];
  function native(n) {
    n = parseInt(String(n).replace(/,/g, ''), 10);
    if (!n) return '영';
    if (n >= 100) {
      var rest = n % 100, head = sino(String(n - rest));
      return rest ? head + native(rest) : head;
    }
    if (n === 20) return '스무';
    return TENS[Math.floor(n / 10)] + ONES[n % 10];
  }
  function month(n) { n = +n; return n === 6 ? '유' : n === 10 ? '시' : sino(String(n)); }

  /* 고유어로 읽는 단위(조사). '대'는 20대·30대(나이대)처럼 10의 배수면 한자어로 읽음 */
  var NATIVE_COUNTERS = '시간|시|개|명|살|마리|잔|권|병|벌|채|켤레|송이|그루|군데|가지|곳|달|장|통|줄|척|자루|쌍|대';
  var NATIVE_RE = new RegExp('(\\d{1,3}(?:,\\d{3})+|\\d+)\\s?(' + NATIVE_COUNTERS + ')', 'g');
  /* 단위 뒤에 이 글자가 오면 다른 낱말이므로 고유어로 읽지 않음: 3개월, 5달러, 3시장, 2대표 ... */
  var NOT_COUNTER = { '개': '월', '달': '러', '시': '장청각', '대': '표학교', '병': '원', '장': '소', '통': '화', '명': '절', '살': '균' };
  var RANGE_UNITS = (NATIVE_COUNTERS + '|개월|원|달러|분|초|일|년|주|층|회|도|퍼센트|세|kWh|kW|km|kg|cm|mm|%|℃|°C').split('|')
    .sort(function (a, b) { return b.length - a.length; });

  var UNITS = [
    ['kWh', '킬로와트시'], ['MWh', '메가와트시'], ['Wh', '와트시'], ['kW', '킬로와트'], ['MW', '메가와트'],
    ['km/h', '킬로미터 퍼 아워'], ['km', '킬로미터'], ['cm', '센티미터'], ['mm', '밀리미터'], ['m²', '제곱미터'], ['㎡', '제곱미터'],
    ['kg', '킬로그램'], ['mg', '밀리그램'], ['ml', '밀리리터'], ['mL', '밀리리터'], ['L', '리터'],
    ['℃', '도'], ['°C', '도'], ['°', '도'], ['%', '퍼센트'], ['GB', '기가바이트'], ['MB', '메가바이트'], ['TB', '테라바이트'],
    ['Hz', '헤르츠'], ['kV', '킬로볼트'], ['V', '볼트'], ['mA', '밀리암페어'], ['A', '암페어'], ['W', '와트'],
    ['m', '미터'], ['g', '그램']
  ];
  function esc(s) { return s.replace(/[.*+?^${}()|[\]\\/]/g, '\\$&'); }
  var RANGE_RE = new RegExp('(\\d[\\d,.]*)\\s?[~∼]\\s?(\\d[\\d,.]*)\\s?(' + RANGE_UNITS.map(esc).join('|') + ')?', 'g');
  var UNIT_MAP = {}; UNITS.forEach(function (u) { UNIT_MAP[u[0]] = u[1]; });
  var UNIT_RE = new RegExp('(\\d{1,3}(?:,\\d{3})+|\\d+)(\\.\\d+)?\\s?(' + UNITS.map(function (u) { return esc(u[0]); }).join('|') + ')(?![A-Za-z])', 'g');

  var LETTERS = { A: '에이', B: '비', C: '씨', D: '디', E: '이', F: '에프', G: '지', H: '에이치', I: '아이', J: '제이', K: '케이', L: '엘', M: '엠', N: '엔', O: '오', P: '피', Q: '큐', R: '알', S: '에스', T: '티', U: '유', V: '브이', W: '더블유', X: '엑스', Y: '와이', Z: '지' };
  var WEEK = { '월': '월요일', '화': '화요일', '수': '수요일', '목': '목요일', '금': '금요일', '토': '토요일', '일': '일요일' };

  function parseDict(text) {
    var list = [];
    String(text || '').split(/\n/).forEach(function (line) {
      var i = line.indexOf('=');
      if (i < 1) return;
      var k = line.slice(0, i).trim(), v = line.slice(i + 1).trim();
      if (k) list.push([k, v]);
    });
    return list.sort(function (a, b) { return b[0].length - a[0].length; });
  }

  function hourText(h, m, s) {
    h = +h; m = +m;
    var pre = '';
    var hh = h;
    if (h === 0) { pre = '밤 '; hh = 12; }
    else if (h === 12) { pre = '낮 '; }
    else if (h > 12 && h < 24) { pre = '오후 '; hh = h - 12; }
    var r = pre + native(hh) + ' 시';
    if (m) r += ' ' + sino(String(m)) + ' 분';
    if (s && +s) r += ' ' + sino(String(+s)) + ' 초';
    return r;
  }

  function normalize(input, opts) {
    opts = opts || {};
    var t = String(input);

    // 1) 사용자 읽기 사전 (먼저 적용)
    parseDict(opts.dict).forEach(function (p) {
      var re = /^[A-Za-z0-9]+$/.test(p[0]) ? new RegExp('(^|[^A-Za-z0-9])' + esc(p[0]) + '(?![A-Za-z0-9])', 'g') : new RegExp(esc(p[0]), 'g');
      t = /^[A-Za-z0-9]+$/.test(p[0]) ? t.replace(re, function (_, a) { return a + p[1]; }) : t.replace(re, p[1]);
    });

    // 2) 날짜: 2026-12-15, 2026.12.15, 2026/12/15 (+ (월) 요일)
    t = t.replace(/(\d{4})[-./](\d{1,2})[-./](\d{1,2})\.?(?:\s?\(([월화수목금토일])\))?/g, function (_, y, mo, d, w) {
      return sino(y) + ' 년 ' + month(mo) + ' 월 ' + sino(String(+d)) + ' 일' + (w ? ' ' + WEEK[w] : '');
    });
    t = t.replace(/\(([월화수목금토일])\)/g, function (_, w) { return ' ' + WEEK[w]; });

    // 3) 시각: 14:30, 09:05:10
    t = t.replace(/(^|[^\d:])([01]?\d|2[0-4]):([0-5]\d)(?::([0-5]\d))?(?![\d:])/g, function (_, a, h, m, s) { return a + hourText(h, m, s); });

    // 4) 전화번호: 010-1234-5678, 02-123-4567, 1588-1234
    t = t.replace(/(^|[^\d-])(0\d{1,2})-(\d{3,4})-(\d{4})(?![\d-])/g, function (_, a, x, y, z) { return a + digits(x) + ', ' + digits(y) + ', ' + digits(z); });
    t = t.replace(/(^|[^\d-])(1[5-9]\d{2})-(\d{4})(?![\d-])/g, function (_, a, x, y) { return a + digits(x) + ', ' + digits(y); });

    // 음수: -5℃ → 마이너스 오 도 (날짜·전화번호는 위에서 이미 바뀜)
    t = t.replace(/(^|[\s(])-(?=\d)/g, '$1마이너스 ');

    // 5) 통화 기호: ₩15,000 / $3.5
    t = t.replace(/₩\s?(\d[\d,]*)/g, '$1원');
    t = t.replace(/\$\s?(\d[\d,]*(?:\.\d+)?)/g, '$1 달러');

    // 6) 범위: 3~5개 → 세 개에서 다섯 개, 10~20% → 십 퍼센트에서 이십 퍼센트, 3~5 → 삼에서 오
    t = t.replace(RANGE_RE, function (_, a, b, unit) {
      if (unit) return a + unit + '에서 ' + b + unit;
      return a + '에서 ' + b;
    });

    // 7) 몇 번째: 1번째 → 첫 번째
    t = t.replace(/(\d+)\s?번째/g, function (_, n) { return (+n === 1 ? '첫' : native(n)) + ' 번째'; });
    // 번 + 횟수 표현(씩/더/만/정도/이나/밖에)은 고유어: 2번씩 → 두 번씩. 그 밖의 '3번 충전기' 같은 번호는 한자어
    t = t.replace(/(\d+)\s?번(?=\s?(씩|더|만|정도|이나|밖에|쯤|도|은|을|이고|이에요|입니다|했|하))/g, function (_, n) { return native(n) + ' 번'; });

    // 8) 월: 6월 → 유월, 10월 → 시월
    t = t.replace(/(\d{1,2})\s?월(?![가-힣]*요일)/g, function (_, n) { return +n >= 1 && +n <= 12 ? month(n) + '월' : sino(n) + '월'; });

    // 9) 고유어 단위: 3개, 2명, 5시 30분, 1시간, 20살
    t = t.replace(NATIVE_RE, function (all, n, c, off, str) {
      var next = str.charAt(off + all.length);
      if (next && NOT_COUNTER[c] && NOT_COUNTER[c].indexOf(next) >= 0) return all;
      var v = parseInt(n.replace(/,/g, ''), 10);
      if (c === '대' && v >= 10 && v % 10 === 0) return sino(n) + ' 대';
      if (c === '시' && v > 24) return sino(n) + ' 시';
      if (v > 9999) return sino(n) + ' ' + c;
      return native(v) + ' ' + c;
    });

    // 10) 단위 기호: 7kWh, 3.5%, 25℃, 120km
    t = t.replace(UNIT_RE, function (_, n, dec, u) { return decimal(n + (dec || '')) + ' ' + UNIT_MAP[u]; });

    // 11) 금액: 15,000원 → 만 오천 원 (한자어, 단위 앞에 띄어 읽기)
    t = t.replace(/(\d{1,3}(?:,\d{3})+|\d+)(\.\d+)?\s?(원|달러|엔|위안|유로)/g, function (_, n, dec, c) { return decimal(n + (dec || '')) + ' ' + c; });

    // 12) 남은 숫자: 소수, 쉼표 숫자, 일반 숫자 → 한자어
    t = t.replace(/(\d{1,3}(?:,\d{3})+|\d+)(\.\d+)?/g, function (_, n, dec) {
      if (!dec && n.length > 1 && n.charAt(0) === '0' && n.indexOf(',') < 0) return digits(n); // 0으로 시작하는 번호는 한 자리씩
      return decimal(n + (dec || ''));
    });

    // 13) 영문 약어(대문자 2~5자): QR → 큐알, EV → 이브이
    if (opts.spellCaps !== false) {
      t = t.replace(/(^|[^A-Za-z])([A-Z]{2,5})(?![A-Za-z])/g, function (_, a, w) { return a + w.split('').map(function (c) { return LETTERS[c]; }).join(''); });
    }

    // 14) 남은 기호
    t = t.replace(/\s?&\s?/g, ' 앤 ').replace(/\s?\+\s?(?=[가-힣\d])/g, ' 플러스 ').replace(/[*#_]{2,}/g, ' ');
    return t.replace(/[ \t]{2,}/g, ' ');
  }

  var api = { normalize: normalize, sino: sino, native: native, digits: digits, parseDict: parseDict };
  if (typeof module !== 'undefined' && module.exports) module.exports = api; else root.KoNormalize = api;
})(typeof window !== 'undefined' ? window : this);
