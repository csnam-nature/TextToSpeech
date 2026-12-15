// 실행: node tests/gemini.test.js  (실제 Gemini에 연결하지 않고 fetch를 흉내 내서 요청 형식만 확인)
const assert = require('assert');
const calls = [];
let reply = null;
const res = (status, obj) => ({ ok: status >= 200 && status < 300, status, text: async () => (obj === undefined ? '' : JSON.stringify(obj)) });
global.fetch = async (url, opts = {}) => { calls.push({ url, opts }); return reply(url, opts); };
const GM = require('../web/gemini-tts.js');
const b64 = buf => Buffer.from(buf).toString('base64');
const blobBytes = async b => new Uint8Array(await b.arrayBuffer());

(async () => {
  // 1) 새 모델: 말투는 speech_metadata.style, 쉼 표시는 <short pause>/<long pause>, 목소리는 voiceConfig.voice
  const md = GM.markPauses('첫째 [쉼] 둘째 [긴 쉼] 셋째');
  const b1 = GM.body({ model: 'gemini-3.8-flash-tts', voice: 'Charon', text: md, style: 'news anchor' });
  assert.strictEqual(b1.contents[0].parts[0].text, '첫째 <short pause> 둘째 <long pause> 셋째');
  assert.deepStrictEqual(b1.contents[0].parts[0].speech_metadata, { style: 'news anchor' });
  assert.deepStrictEqual(b1.generationConfig.responseModalities, ['AUDIO']);
  assert.deepStrictEqual(b1.generationConfig.speechConfig.voiceConfig, { voice: 'Charon' });
  // 내 목소리 ID도 같은 자리
  const b2 = GM.body({ model: 'gemini-3.8-flash-tts', voice: 'voice_abc', replicated: true, text: '안녕', style: '' });
  assert.deepStrictEqual(b2.generationConfig.speechConfig.voiceConfig, { voice: 'voice_abc' });
  assert.strictEqual(b2.contents[0].parts[0].speech_metadata, undefined);
  // 2) 2.5 모델: 말투는 문장 앞 지시문, 쉼은 문장부호, 목소리는 prebuiltVoiceConfig
  const b3 = GM.body({ model: 'gemini-2.5-flash-preview-tts', voice: 'Kore', text: md, style: 'calm' });
  assert(b3.contents[0].parts[0].text.startsWith('Read the following Korean text aloud in this style: calm\nText: 첫째, 둘째… 셋째'), b3.contents[0].parts[0].text);
  assert.deepStrictEqual(b3.generationConfig.speechConfig.voiceConfig, { prebuiltVoiceConfig: { voiceName: 'Kore' } });
  assert.strictEqual(GM.stripPauses(md), '첫째 둘째 셋째');

  // 3) 머리말 없는 PCM(audio/L16)이 오면 WAV 머리말을 붙임
  const pcm = new Uint8Array(480); // 10ms, 24kHz, 16bit
  reply = () => res(200, { candidates: [{ content: { parts: [{ inlineData: { mimeType: 'audio/L16;codec=pcm;rate=24000', data: b64(pcm) } }] } }] });
  let blob = await GM.synth('KEY', { model: 'gemini-3.8-flash-tts', voice: 'Kore', text: '안녕하세요', style: 'x' });
  let bytes = await blobBytes(blob);
  assert.strictEqual(Buffer.from(bytes.slice(0, 4)).toString(), 'RIFF');
  assert.strictEqual(new DataView(bytes.buffer).getUint32(24, true), 24000);
  assert.strictEqual(bytes.length, 44 + 480);
  assert.strictEqual(blob.type, 'audio/wav');
  const c = calls[calls.length - 1];
  assert.strictEqual(c.url, 'https://generativelanguage.googleapis.com/v1beta/models/gemini-3.8-flash-tts:generateContent');
  assert.strictEqual(c.opts.method, 'POST');
  assert.strictEqual(c.opts.headers['x-goog-api-key'], 'KEY');
  assert.strictEqual(c.opts.headers['Content-Type'], 'application/json');
  // WAV가 오면 그대로
  const wav = GM.wavFromPcm16(new Uint8Array(4), 24000, 1);
  reply = () => res(200, { candidates: [{ content: { parts: [{ inlineData: { mimeType: 'audio/wav', data: b64(wav) } }] } }] });
  bytes = await blobBytes(await GM.synth('KEY', { model: 'gemini-3.8-flash-tts', voice: 'Kore', text: 'a' }));
  assert.strictEqual(bytes.length, wav.length);
  // 음성이 없으면 empty
  reply = () => res(200, { candidates: [{ finishReason: 'OTHER', content: { parts: [] } }] });
  await assert.rejects(GM.synth('KEY', { model: 'gemini-3.8-flash-tts', voice: 'Kore', text: 'a' }), e => e.kind === 'empty' && e.detail === 'OTHER');

  // 4) 오류 구분: 실제 Gemini가 잘못된 키에 돌려주는 400 응답 형식
  reply = () => res(400, { error: { code: 400, message: 'API key not valid. Please pass a valid API key.', status: 'INVALID_ARGUMENT', details: [{ reason: 'API_KEY_INVALID' }] } });
  await assert.rejects(GM.synth('BAD', { model: 'gemini-3.8-flash-tts', voice: 'Kore', text: 'a' }), e => e.kind === 'auth');
  reply = () => res(429, { error: { message: 'quota' } });
  await assert.rejects(GM.synth('K', { model: 'gemini-3.8-flash-tts', voice: 'Kore', text: 'a' }), e => e.kind === 'limit');
  reply = () => res(404, { error: { message: 'not found' } });
  await assert.rejects(GM.synth('K', { model: 'gemini-3.8-flash-tts', voice: 'Kore', text: 'a' }), e => e.kind === 'model');
  reply = () => res(403, { error: { message: 'permission denied' } });
  await assert.rejects(GM.synth('K', { model: 'gemini-3.8-flash-tts', voice: 'Kore', text: 'a' }), e => e.kind === 'denied');
  reply = () => Promise.reject(new TypeError('Failed to fetch'));
  await assert.rejects(GM.synth('K', { model: 'gemini-3.8-flash-tts', voice: 'Kore', text: 'a' }), e => e.kind === 'network');
  ['auth', 'denied', 'limit', 'model', 'bad', 'empty', 'network', 'http'].forEach(k => assert(GM.message({ kind: k, status: 0 }).length > 10));

  // 5) 내 목소리 만들기·목록·지우기
  calls.length = 0;
  reply = () => res(200, { id: 'voice_123', type: 'replicated', display_name: '남 목소리' });
  const v = await GM.createVoice('KEY', { model: 'gemini-3.8-flash-tts', name: '남 목소리', sourceB64: 'U1JD', consentB64: 'Q09O' });
  assert.deepStrictEqual(v, { id: 'voice_123', name: '남 목소리' });
  const cb = JSON.parse(calls[0].opts.body);
  assert.strictEqual(calls[0].url, 'https://generativelanguage.googleapis.com/v1beta/voices');
  assert.strictEqual(cb.store, true);
  assert.strictEqual(cb.voice.model, 'gemini-3.8-flash-tts');
  assert.strictEqual(cb.voice.type, 'replicated');
  assert.deepStrictEqual(cb.voice.replicated.source_audio, { mime_type: 'audio/wav', data: 'U1JD' });
  assert.deepStrictEqual(cb.voice.replicated.consent_audio, { mime_type: 'audio/wav', data: 'Q09O' });
  reply = () => res(200, { voices: [{ id: 'voice_1', display_name: 'A' }, { name: 'voices/voice_2', displayName: 'B' }] });
  assert.deepStrictEqual(await GM.listMyVoices('KEY'), [{ id: 'voice_1', name: 'A' }, { id: 'voice_2', name: 'B' }]);
  assert.strictEqual(calls[calls.length - 1].url, 'https://generativelanguage.googleapis.com/v1beta/voices?type=replicated');
  reply = () => res(200, {});
  await GM.deleteVoice('KEY', 'voice_1');
  assert.strictEqual(calls[calls.length - 1].opts.method, 'DELETE');
  assert.strictEqual(calls[calls.length - 1].url, 'https://generativelanguage.googleapis.com/v1beta/voices/voice_1');

  // 6) 녹음 WAV 변환: Float32 → 16비트 24kHz
  const w = GM.encodeWav(new Float32Array([0, 1, -1, 0.5]), 24000);
  const dv = new DataView(w.buffer);
  assert.strictEqual(dv.getInt16(44 + 2, true), 32767);
  assert.strictEqual(dv.getInt16(44 + 4, true), -32768);
  assert.strictEqual(GM.bytesToB64(new Uint8Array([1, 2, 3])), 'AQID');
  assert.strictEqual(GM.CONSENT_KO, '나는 이 음성의 소유자이며 구글이 이 음성을 사용하여 음성 합성 모델을 생성할 것을 허용합니다.');
  // 7) Gemini 목소리가 아닌 이름(예: Azure 목소리)은 서버로 보내지 않음
  const before = calls.length;
  await assert.rejects(GM.synth('KEY', { model: 'gemini-3.8-flash-tts', voice: 'ko-KR-SunHiNeural', text: '안녕' }), e => e.kind === 'voice');
  await assert.rejects(GM.test('KEY', { model: 'gemini-3.8-flash-tts', voice: 'ko-KR-InJoonNeural' }), e => e.kind === 'voice');
  assert.strictEqual(calls.length, before);
  assert.ok(GM.validVoice('Kore') && GM.validVoice('Charon') && GM.validVoice('voice_abc'));
  assert.ok(!GM.validVoice('ko-KR-SunHiNeural') && !GM.validVoice('') && !GM.validVoice(undefined));
  assert.ok(/Gemini 목소리가 아니에요/.test(GM.message(Object.assign(new Error('voice'), { kind: 'voice', detail: 'ko-KR-SunHiNeural' }))));
  console.log('gemini: 모든 시험 통과');
})().catch(e => { console.error(e); process.exit(1); });
