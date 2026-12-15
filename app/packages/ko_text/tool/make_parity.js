// 웹 정규화(web/ko-normalize.js)로 무작위 문장 수백 개의 결과를 뽑아 test/parity_cases.json에 저장합니다.
// Dart 시험(test/parity_test.dart)이 같은 입력을 넣어 결과가 글자 하나까지 같은지 봅니다.
// 실행(저장소 맨 위에서): node app/packages/ko_text/tool/make_parity.js
const fs = require('fs');
const path = require('path');
const root = path.resolve(__dirname, '../../../..');
const { normalize } = require(path.join(root, 'web/ko-normalize.js'));

let seed = 20261215; // 늘 같은 문장이 나오도록 고정
function rnd() { seed |= 0; seed = (seed + 0x6d2b79f5) | 0; let t = Math.imul(seed ^ (seed >>> 15), 1 | seed); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }
const pick = (a) => a[Math.floor(rnd() * a.length)];
const int = (max) => Math.floor(rnd() * max);
function num() {
  switch (int(8)) {
    case 0: return String(int(10));
    case 1: return String(int(100));
    case 2: return String(int(10000));
    case 3: return int(1000000).toLocaleString('en-US');
    case 4: return int(100) + '.' + int(100);
    case 5: return '0' + int(1000);
    case 6: return String(int(1e9));
    default: return String(int(30));
  }
}
const units = ['개', '명', '살', '시', '시간', '분', '초', '원', '달러', '대', '번', '번째', '번씩', '월', '일', '년', '%', 'kWh', 'kW', 'km', 'kg', '℃', 'm', 'g', 'L', 'V', 'A', 'W', '층', '회', '개월', '달', '장', '병', '통', '마리', '잔', '권', '곳', ''];
const after = ['', '이에요', '입니다', '을', '은', '에', '부터', '까지', '쯤', '정도', '씩', '장', '러', '원', '표', '소', '화', '절'];
const words = ['충전', '요금은', '오늘', 'QR 코드', 'EV', 'OCPP', 'Wi-Fi', '앱', '배터리', '완속', '급속', '고객', 'A&B', '1+1', '(월)', '(금)', '**강조**', '###', '-', '~', '∼', '$', '₩', ':', '/', '.', ','];
function fragment() {
  switch (int(9)) {
    case 0: return `${2000 + int(40)}${pick(['-', '.', '/'])}${1 + int(12)}${pick(['-', '.', '/'])}${1 + int(31)}${pick(['', '(화)', ' (토)', '.'])}`;
    case 1: return `${String(int(25)).padStart(pick([1, 2]), '0')}:${String(int(60)).padStart(2, '0')}${pick(['', ':' + String(int(60)).padStart(2, '0')])}`;
    case 2: return pick(['010', '02', '031']) + '-' + (1000 + int(9000)) + '-' + (1000 + int(9000));
    case 3: return (1500 + int(500)) + '-' + (1000 + int(9000));
    case 4: return num() + pick(['~', ' ~ ', '∼']) + num() + pick(units);
    case 5: return pick(['$', '₩', '-', '']) + num() + pick(['', ' ']) + pick(units) + pick(after);
    default: return num() + pick(units) + pick(after);
  }
}
const cases = [];
const seen = new Set();
while (cases.length < 600) {
  const parts = [];
  const n = 1 + int(4);
  for (let i = 0; i < n; i++) parts.push(rnd() < 0.7 ? fragment() : pick(words));
  const input = parts.join(pick([' ', ' ', ', ', '']));
  if (seen.has(input)) continue;
  seen.add(input);
  const c = { input, expected: normalize(input) };
  if (rnd() < 0.1) { c.dict = 'OCPP=오씨피피\nWi-Fi=와이파이\napp=앱\n충전=충전하기'; c.expected = normalize(input, { dict: c.dict }); }
  cases.push(c);
}
const out = path.join(__dirname, '../test/parity_cases.json');
fs.writeFileSync(out, '{\n "_설명": "tool/make_parity.js가 웹 정규화로 만든 결과입니다. 손으로 고치지 말고 스크립트로 다시 만드세요.",\n "cases": [\n' + cases.map((c) => '  ' + JSON.stringify(c)).join(',\n') + '\n ]\n}\n');
console.log(cases.length + '개 저장: ' + path.relative(root, out));
