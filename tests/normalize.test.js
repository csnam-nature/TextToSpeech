// 실행: node tests/normalize.test.js
// 시험 문장은 tests/fixtures/ko-normalize.json에 있고, 앱(app/packages/ko_text)도 같은 파일을 읽습니다.
const { normalize, sino, native } = require('../web/ko-normalize.js');
const cases = require('./fixtures/ko-normalize.json');

let fail = 0;
const run = [
  ...cases.sino.map(([n, w]) => [sino(n), w, 'sino(' + n + ')']),
  ...cases.native.map(([n, w]) => [native(n), w, 'native(' + n + ')']),
  ...cases.normalize.map((c) => [
    normalize(c.input, c.dict ? { dict: c.dict } : undefined),
    c.expected,
    c.input + (c.dict ? '  (사전 ' + c.dict + ')' : ''),
  ]),
];
for (const [got, want, input] of run) {
  const ok = got === want;
  if (!ok) fail++;
  console.log((ok ? 'ok   ' : 'FAIL ') + input + ' → ' + got + (ok ? '' : '   (기대: ' + want + ')'));
}
console.log(run.length + '개 중 ' + (fail ? fail + '개 실패' : '모두 통과'));
process.exit(fail ? 1 : 0);
