// 실행: node tests/merge.test.js  (음성 조각 잇기: MP3 프레임 잇기와 무음, WAV 잇기와 머리말)
const assert = require('assert');
const AM = require('../web/audio-merge.js');
const GM = require('../web/gemini-tts.js');

// MPEG-2 Layer III, 48kbps, 24kHz, 모노 (Azure audio-24khz-48kbitrate-mono-mp3와 같은 형식) → 프레임 144바이트, 576샘플
const HEAD = [0xFF, 0xF3, 0x64, 0xC0];
function frame(fill, pad) {
  const f = new Uint8Array(144 + (pad ? 1 : 0));
  f.set(HEAD); if (pad) f[2] |= 2;
  f.fill(fill, 4);
  return f;
}
function cat(...parts) { const n = parts.reduce((s, p) => s + p.length, 0), o = new Uint8Array(n); let i = 0; parts.forEach(p => { o.set(p, i); i += p.length; }); return o; }
function xing() { const f = frame(0); f.fill(0, 4); f.set(Buffer.from('Info'), 4 + 9); return f; }
function id3v2(size) { const t = new Uint8Array(10 + size); t.set(Buffer.from('ID3')); t[3] = 4; t[9] = size; return t; }
function id3v1() { const t = new Uint8Array(128); t.set(Buffer.from('TAG')); return t; }

// 1) 프레임 읽기: ID3v2 머리 태그, Info 프레임, ID3v1 꼬리 태그는 빼고 소리 프레임만
const a = cat(id3v2(20), xing(), frame(1), frame(2, true), frame(3), id3v1());
const pa = AM.parseMp3(a);
assert.strictEqual(pa.frames.length, 3);
assert.strictEqual(pa.h.rate, 24000);
assert.strictEqual(pa.h.spf, 576);
assert.strictEqual(pa.size, 144 + 145 + 144);
assert.strictEqual(AM.parseMp3(new Uint8Array([1, 2, 3, 4, 5])), null);
// 앞에 쓰레기 바이트가 있어도 동기 신호를 찾음
assert.strictEqual(AM.parseMp3(cat(new Uint8Array([0, 0xFF, 7]), frame(1), frame(1))).frames.length, 2);
// 잘린 마지막 프레임은 버림
assert.strictEqual(AM.parseMp3(cat(frame(1), frame(1).slice(0, 60))).frames.length, 1);

// 2) 무음 프레임: 같은 머리말(CRC·덧붙임 없음) + 나머지 0
const sil = AM.silenceMp3(AM.parseMp3(cat(frame(9, true), frame(9))), 0.48);
assert.strictEqual(sil.length, 20 * 144);                 // 0.48초 = 20프레임 × 24ms
assert.deepStrictEqual([...sil.slice(0, 4)], HEAD);
assert(sil.slice(4, 144).every(x => x === 0));

// 3) MP3 잇기: 조각 사이에만 쉼
const b = cat(frame(5), frame(6));
let m = AM.mergeMp3([a, b], 0.48);
assert.strictEqual(m.mime, 'audio/mpeg');
assert.strictEqual(m.bytes.length, 433 + 20 * 144 + 288);
assert(Math.abs(m.seconds - (5 * 0.024 + 0.48)) < 1e-9, m.seconds);
assert.strictEqual(m.bytes[4], 1);                        // 첫 소리 프레임부터 시작 (태그·Info 빠짐)
assert.strictEqual(m.bytes[433 + 20 * 144 + 4], 5);       // 쉼 뒤 둘째 조각
m = AM.mergeMp3([b, b], 0);
assert.strictEqual(m.bytes.length, 576);
assert.throws(() => AM.mergeMp3([b, new Uint8Array(10)], 0));

// 4) WAV 잇기: Gemini가 주는 24kHz 16비트 모노
const w1 = GM.wavFromPcm16(new Uint8Array(4800).fill(7), 24000, 1);   // 0.1초
const pcm2 = new Uint8Array(2401).fill(9);                             // 홀수 길이는 마지막 바이트를 버림
const w2 = GM.wavFromPcm16(pcm2, 24000, 1);
let w = AM.mergeWav([w1, w2], 0.5);
const n = 4800 + 24000 + 2400;
assert.strictEqual(w.mime, 'audio/wav');
assert.strictEqual(w.bytes.length, 44 + n);
const dv = new DataView(w.bytes.buffer);
assert.strictEqual(Buffer.from(w.bytes.slice(0, 4)).toString(), 'RIFF');
assert.strictEqual(dv.getUint32(4, true), 36 + n);
assert.strictEqual(dv.getUint32(24, true), 24000);
assert.strictEqual(dv.getUint32(40, true), n);
assert.strictEqual(w.bytes[44], 7);
assert(w.bytes.slice(44 + 4800, 44 + 4800 + 24000).every(x => x === 0));
assert.strictEqual(w.bytes[44 + 4800 + 24000], 9);
assert(Math.abs(w.seconds - (0.1 + 0.5 + 0.05)) < 1e-9, w.seconds);
// fmt와 data 사이에 다른 덩어리(LIST)가 있어도 읽음
const list = cat(w1.slice(0, 36), Buffer.from('LIST'), new Uint8Array([3, 0, 0, 0, 1, 2, 3, 0]), w1.slice(36));
assert.strictEqual(AM.parseWav(list).data.length, 4800);
// 형식이 다르면 잇지 않음
assert.throws(() => AM.mergeWav([w1, GM.wavFromPcm16(new Uint8Array(10), 16000, 1)], 0), /wav-format/);

// 5) merge()는 첫 조각을 보고 형식을 고름
assert.strictEqual(AM.merge([w1, w1], 0).mime, 'audio/wav');
assert.strictEqual(AM.merge([b], 0).mime, 'audio/mpeg');
assert.throws(() => AM.merge([], 0));

console.log('merge tests passed');
