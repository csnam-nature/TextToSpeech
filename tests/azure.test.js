// 실행: node tests/azure.test.js  (실제 Azure에 연결하지 않고 fetch를 흉내 내서 요청 형식만 확인)
const assert = require('assert');
const calls = [];
let mode = 'ok';
global.fetch = async (url, opts = {}) => {
  calls.push({ url, opts });
  const h = opts.headers || {};
  if (url.includes('issueToken')) return { ok: true, status: 200, text: async () => 'TOKEN' };
  if (mode === '401first' && h['Ocp-Apim-Subscription-Key']) return { ok: false, status: 401 };
  if (url.endsWith('/voices/list')) return { ok: true, status: 200, json: async () => [
    { ShortName: 'ko-KR-SunHiNeural', LocalName: '선히', Gender: 'Female', Locale: 'ko-KR' },
    { ShortName: 'ko-KR-InJoonNeural', LocalName: '인준', Gender: 'Male', Locale: 'ko-KR' },
    { ShortName: 'en-US-JennyNeural', LocalName: 'Jenny', Gender: 'Female', Locale: 'en-US' }] };
  return { ok: true, status: 200, blob: async () => 'MP3' };
};
const AZ = require('../web/azure-tts.js');
(async () => {
  const s = AZ.ssml('A & B <C> "d"', 'ko-KR-InJoonNeural', 1.2, 0.8);
  assert(s.includes("rate='+20%'") && s.includes("pitch='-10%'"), s);
  assert(s.includes('A &amp; B &lt;C&gt; &quot;d&quot;'), s);
  const v = await AZ.listVoices('koreacentral', 'KEY');
  assert.deepStrictEqual(v.map(x => x.ShortName), ['ko-KR-SunHiNeural', 'ko-KR-InJoonNeural']);
  assert.strictEqual(calls[0].url, 'https://koreacentral.tts.speech.microsoft.com/cognitiveservices/voices/list');
  const b = await AZ.synth('koreacentral', 'KEY', 'ko-KR-InJoonNeural', '안녕하세요', 1, 1);
  assert.strictEqual(b, 'MP3');
  const last = calls[calls.length - 1];
  assert.strictEqual(last.opts.headers['Content-Type'], 'application/ssml+xml');
  assert.strictEqual(last.opts.headers['X-Microsoft-OutputFormat'], 'audio-24khz-48kbitrate-mono-mp3');
  mode = '401first'; calls.length = 0;
  await AZ.synth('koreacentral', 'KEY2', 'ko-KR-SunHiNeural', '테스트', 1, 1);
  assert(calls.some(c => c.url === 'https://koreacentral.api.cognitive.microsoft.com/sts/v1.0/issueToken'));
  assert.strictEqual(calls[calls.length - 1].opts.headers.Authorization, 'Bearer TOKEN');
  global.fetch = async () => ({ ok: false, status: 403 });
  await AZ.synth('koreacentral', 'BAD', 'x', 'y', 1, 1).then(() => assert.fail(), e => assert.strictEqual(e.kind, 'auth'));
  global.fetch = async () => { throw new TypeError('Failed to fetch'); };
  await AZ.listVoices('koreacentral', 'K').then(() => assert.fail(), e => assert.strictEqual(e.kind, 'network'));
  console.log('모두 통과');
})().catch(e => { console.error('실패:', e.message); process.exit(1); });
