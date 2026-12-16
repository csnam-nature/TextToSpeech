/* 문장마다 받은 음성 조각을 파일 하나로 잇기
 * - MP3 (Azure): 프레임을 그대로 이어 붙이고, 문장 사이 쉼은 같은 형식의 무음 프레임으로 채움
 * - WAV (Gemini): PCM 데이터를 이어 붙이고 머리말을 새로 씀, 쉼은 0으로 채움
 * 브라우저와 Node(tests/merge.test.js)에서 같이 씁니다.
 */
(function (root) {
  'use strict';

  /* ---------- MP3 ---------- */
  var BR = { // kbps, [MPEG-1 Layer III, MPEG-2/2.5 Layer III]
    1: [32, 8], 2: [40, 16], 3: [48, 24], 4: [56, 32], 5: [64, 40], 6: [80, 48], 7: [96, 56],
    8: [112, 64], 9: [128, 80], 10: [160, 96], 11: [192, 112], 12: [224, 128], 13: [256, 144], 14: [320, 160]
  };
  var SR = { 3: [44100, 48000, 32000], 2: [22050, 24000, 16000], 0: [11025, 12000, 8000] }; // 버전 비트별

  /* 4바이트 머리말 해석. Layer III만 받음 */
  function header(b, o) {
    if (o + 4 > b.length || b[o] !== 0xFF || (b[o + 1] & 0xE0) !== 0xE0) return null;
    var ver = (b[o + 1] >> 3) & 3, layer = (b[o + 1] >> 1) & 3, bi = (b[o + 2] >> 4) & 15, si = (b[o + 2] >> 2) & 3;
    if (ver === 1 || layer !== 1 || !BR[bi] || si === 3) return null;
    var v1 = ver === 3, rate = SR[ver][si], kbps = BR[bi][v1 ? 0 : 1], pad = (b[o + 2] >> 1) & 1;
    var mono = ((b[o + 3] >> 6) & 3) === 3, spf = v1 ? 1152 : 576;
    var len = Math.floor((v1 ? 144 : 72) * kbps * 1000 / rate) + pad;
    var side = v1 ? (mono ? 17 : 32) : (mono ? 9 : 17), crc = (b[o + 1] & 1) ? 0 : 2;
    return { rate: rate, spf: spf, len: len, side: side, crc: crc, v1: v1, mono: mono };
  }
  function tag(b, o, s) { for (var i = 0; i < s.length; i++) if (b[o + i] !== s.charCodeAt(i)) return false; return true; }
  /* Xing/Info/VBRI 프레임: 전체 길이 정보만 든 첫 프레임. 이어 붙이면 길이가 틀리게 보이므로 뺌 */
  function infoFrame(b, o, h) {
    var x = o + 4 + h.crc + h.side;
    return tag(b, x, 'Xing') || tag(b, x, 'Info') || tag(b, o + 36, 'VBRI');
  }
  /* 조각 하나를 프레임 목록으로. ID3v2 머리 태그와 ID3v1 꼬리 태그는 건너뜀 */
  function parseMp3(b) {
    var o = 0, frames = [], first = null;
    if (tag(b, 0, 'ID3') && b.length > 10) o = 10 + ((b[6] & 127) << 21 | (b[7] & 127) << 14 | (b[8] & 127) << 7 | (b[9] & 127)) + ((b[5] & 16) ? 10 : 0);
    while (o + 4 <= b.length) {
      if (tag(b, o, 'TAG') && b.length - o <= 128) break;
      var h = header(b, o);
      if (!h) { o++; continue; }                         // 다음 동기 신호 찾기
      if (o + h.len > b.length) break;                   // 잘린 마지막 프레임은 버림
      if (!first) {                                       // 첫 프레임은 다음 프레임도 맞는지 보고 확정
        var nx = o + h.len;
        if (nx + 4 <= b.length && !header(b, nx) && !tag(b, nx, 'TAG')) { o++; continue; }
        first = { h: h, at: o };
        if (infoFrame(b, o, h)) { o += h.len; continue; }
      }
      frames.push([o, h.len]);
      o += h.len;
    }
    if (!first) return null;
    var size = 0; frames.forEach(function (f) { size += f[1]; });
    return { frames: frames, h: first.h, head: b.slice(first.at, first.at + 4), size: size };
  }
  /* 같은 형식의 무음 프레임: 보조 정보와 데이터가 모두 0이면 소리 없는 프레임이 됨 */
  function silentFrame(info) {
    var hd = info.head.slice(0, 4);
    hd[1] |= 1;      // CRC 없음
    hd[2] &= ~2;     // 덧붙임 바이트 없음
    var h = header(hd, 0), f = new Uint8Array(h.len);
    f.set(hd, 0);
    return f;
  }
  function silenceMp3(info, seconds) {
    var n = Math.round(seconds * info.h.rate / info.h.spf);
    if (n <= 0) return new Uint8Array(0);
    var f = silentFrame(info), out = new Uint8Array(f.length * n);
    for (var i = 0; i < n; i++) out.set(f, i * f.length);
    return out;
  }
  function mergeMp3(list, gap) {
    var infos = list.map(function (b) { var p = parseMp3(b); if (!p) throw new Error('mp3'); return p; });
    var sil = gap > 0 ? silenceMp3(infos[0], gap) : new Uint8Array(0);
    var silSec = sil.length ? (sil.length / silentFrame(infos[0]).length) * infos[0].h.spf / infos[0].h.rate : 0;
    var total = 0, frames = 0;
    infos.forEach(function (p, i) { total += p.size + (i < infos.length - 1 ? sil.length : 0); frames += p.frames.length; });
    var out = new Uint8Array(total), o = 0, seconds = 0;
    infos.forEach(function (p, i) {
      p.frames.forEach(function (f) { out.set(list[i].subarray(f[0], f[0] + f[1]), o); o += f[1]; });
      seconds += p.frames.length * p.h.spf / p.h.rate;
      if (i < infos.length - 1 && sil.length) { out.set(sil, o); o += sil.length; seconds += silSec; }
    });
    return { bytes: out, seconds: seconds, mime: 'audio/mpeg', ext: 'mp3' };
  }

  /* ---------- WAV ---------- */
  function u32(b, o) { return (b[o] | b[o + 1] << 8 | b[o + 2] << 16 | b[o + 3] << 24) >>> 0; }
  function u16(b, o) { return b[o] | b[o + 1] << 8; }
  function parseWav(b) {
    if (!(tag(b, 0, 'RIFF') && tag(b, 8, 'WAVE'))) return null;
    var o = 12, fmt = null, data = null;
    while (o + 8 <= b.length) {
      var id = String.fromCharCode(b[o], b[o + 1], b[o + 2], b[o + 3]), len = u32(b, o + 4);
      if (id === 'fmt ') fmt = { format: u16(b, o + 8), channels: u16(b, o + 10), rate: u32(b, o + 12), bits: u16(b, o + 22) };
      if (id === 'data') { data = b.subarray(o + 8, Math.min(b.length, o + 8 + len)); break; }
      o += 8 + len + (len & 1);
    }
    if (!fmt || !data || fmt.format !== 1) return null;
    fmt.data = data; return fmt;
  }
  function wavHeader(n, rate, channels, bits) {
    var b = new Uint8Array(44), v = new DataView(b.buffer), block = channels * bits / 8;
    function w(o, s) { for (var j = 0; j < s.length; j++) b[o + j] = s.charCodeAt(j); }
    w(0, 'RIFF'); v.setUint32(4, 36 + n, true); w(8, 'WAVE'); w(12, 'fmt '); v.setUint32(16, 16, true);
    v.setUint16(20, 1, true); v.setUint16(22, channels, true); v.setUint32(24, rate, true); v.setUint32(28, rate * block, true);
    v.setUint16(32, block, true); v.setUint16(34, bits, true); w(36, 'data'); v.setUint32(40, n, true);
    return b;
  }
  function mergeWav(list, gap) {
    var ws = list.map(function (b) { var p = parseWav(b); if (!p) throw new Error('wav'); return p; });
    var f = ws[0], block = f.channels * f.bits / 8;
    ws.forEach(function (w) { if (w.rate !== f.rate || w.channels !== f.channels || w.bits !== f.bits) throw new Error('wav-format'); });
    var silN = gap > 0 ? Math.round(gap * f.rate) * block : 0, n = 0;
    ws.forEach(function (w, i) { n += w.data.length - (w.data.length % block) + (i < ws.length - 1 ? silN : 0); });
    var out = new Uint8Array(44 + n), o = 44;
    out.set(wavHeader(n, f.rate, f.channels, f.bits), 0);
    ws.forEach(function (w, i) {
      var len = w.data.length - (w.data.length % block);
      out.set(w.data.subarray(0, len), o); o += len;
      if (i < ws.length - 1) o += silN; // 새 배열은 0으로 차 있으므로 그대로 무음
    });
    return { bytes: out, seconds: n / (f.rate * block), mime: 'audio/wav', ext: 'wav' };
  }

  /* 첫 조각을 보고 형식을 고름 */
  function merge(list, gap) {
    if (!list.length) throw new Error('empty');
    return parseWav(list[0]) ? mergeWav(list, gap || 0) : mergeMp3(list, gap || 0);
  }

  var api = { parseMp3: parseMp3, silenceMp3: silenceMp3, mergeMp3: mergeMp3, parseWav: parseWav, wavHeader: wavHeader, mergeWav: mergeWav, merge: merge };
  if (typeof module !== 'undefined' && module.exports) module.exports = api; else root.AudioMerge = api;
})(typeof window !== 'undefined' ? window : this);
