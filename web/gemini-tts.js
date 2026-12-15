/* Google Gemini 음성 생성 (Gemini API) — 브라우저에서 직접 호출
 * 키는 사용자가 페이지에서 입력합니다. 소스나 저장소에 키를 넣지 마세요.
 * 문서: https://ai.google.dev/gemini-api/docs/generate-content/speech-generation
 *       https://ai.google.dev/gemini-api/docs/generate-content/voice-replication
 */
(function (root) {
  'use strict';
  var API = 'https://generativelanguage.googleapis.com/v1beta';

  /* fmt 'new': 말투를 speech_metadata.style로 전달, 내 목소리(복제) 사용 가능
   * fmt 'old': 말투를 문장 앞의 지시문으로 전달 (2.5 미리보기 모델 방식) */
  var MODELS = [
    { id: 'gemini-3.8-flash-tts', label: 'Gemini 3.8 Flash TTS (내 목소리 가능)', fmt: 'new', clone: true },
    { id: 'gemini-3.8-flash-lite-tts', label: 'Gemini 3.8 Flash-Lite TTS (빠름, 내 목소리 가능)', fmt: 'new', clone: true },
    { id: 'gemini-2.5-flash-preview-tts', label: 'Gemini 2.5 Flash TTS 미리보기 (무료 사용량 있음)', fmt: 'old', clone: false }
  ];

  /* 기본 목소리 30개. 성별은 같은 이름을 쓰는 Google Chirp 3 HD 목소리 목록 기준 */
  var VOICES = [
    ['Kore', 'F', '단단한'], ['Zephyr', 'F', '밝은'], ['Leda', 'F', '젊은'], ['Aoede', 'F', '산뜻한'],
    ['Callirrhoe', 'F', '편안한'], ['Autonoe', 'F', '밝은'], ['Despina', 'F', '부드러운'], ['Erinome', 'F', '또렷한'],
    ['Laomedeia', 'F', '경쾌한'], ['Achernar', 'F', '여린'], ['Gacrux', 'F', '성숙한'], ['Pulcherrima', 'F', '힘 있는'],
    ['Vindemiatrix', 'F', '온화한'], ['Sulafat', 'F', '따뜻한'],
    ['Charon', 'M', '정보 전달형'], ['Orus', 'M', '단단한'], ['Puck', 'M', '경쾌한'], ['Fenrir', 'M', '들뜬'],
    ['Iapetus', 'M', '또렷한'], ['Alnilam', 'M', '단단한'], ['Rasalgethi', 'M', '정보 전달형'], ['Sadaltager', 'M', '박식한'],
    ['Schedar', 'M', '고른'], ['Algieba', 'M', '부드러운'], ['Umbriel', 'M', '편안한'], ['Enceladus', 'M', '숨결 섞인'],
    ['Algenib', 'M', '거친'], ['Achird', 'M', '친근한'], ['Zubenelgenubi', 'M', '가벼운'], ['Sadachbia', 'M', '활기찬']
  ].map(function (v) { return { name: v[0], g: v[1], desc: v[2] }; });

  /* 말투 미리 설정. style은 모델에 그대로 전달되는 지시문 */
  var STYLES = [
    { id: 'anchor', label: '아나운서 (뉴스)', style: 'A professional Korean TV news anchor. Clear, confident and trustworthy, standard Seoul pronunciation, measured pace, crisp articulation, calm and neutral tone.' },
    { id: 'pt', label: 'PT 발표', style: 'A confident business presenter giving a slide presentation to an audience. Clear and engaging, steady pace, light emphasis on key numbers and keywords, natural pauses between points.' },
    { id: 'guide', label: '차분한 안내 방송', style: 'A calm and polite public guidance announcement, like a station or EV charger voice guide. Slow, clear and reassuring.' },
    { id: 'friendly', label: '밝고 친근하게', style: 'Warm, bright and friendly, natural conversational tone.' },
    { id: 'none', label: '지정하지 않음', style: '' },
    { id: 'custom', label: '직접 입력', style: '' }
  ];

  var CONSENT_KO = '나는 이 음성의 소유자이며 구글이 이 음성을 사용하여 음성 합성 모델을 생성할 것을 허용합니다.';

  /* 문장 안의 쉼 표시: 정규화 전에 이 문자로 바꿔 두었다가 엔진마다 다르게 바꿈 */
  var PAUSE_SHORT = '', PAUSE_LONG = '';
  function markPauses(t) { return String(t).replace(/\[\s*긴\s*쉼\s*\]/g, PAUSE_LONG).replace(/\[\s*쉼\s*\]/g, PAUSE_SHORT); }
  function pauseTags(t) { return String(t).replace(//g, ' <short pause> ').replace(//g, ' <long pause> ').replace(/ {2,}/g, ' ').trim(); }
  function stripPauses(t) { return String(t).replace(/[]/g, ' ').replace(/ {2,}/g, ' ').trim(); }

  function model(id) { for (var i = 0; i < MODELS.length; i++) if (MODELS[i].id === id) return MODELS[i]; return MODELS[0]; }

  function GeminiError(kind, status, detail) { var e = new Error(kind); e.kind = kind; e.status = status; e.detail = detail || ''; return e; }
  function fail(res) {
    return res.text().then(function (txt) {
      var j = null; try { j = JSON.parse(txt); } catch (e) {}
      var err = (j && j.error) || {}, m = String(err.message || ''), reasons = JSON.stringify(err.details || '');
      var kind = 'http';
      if (/API_KEY_INVALID|API key/i.test(m + reasons) || res.status === 401) kind = 'auth';
      else if (res.status === 403) kind = 'denied';
      else if (res.status === 429) kind = 'limit';
      else if (res.status === 404) kind = 'model';
      else if (res.status === 400) kind = 'bad';
      throw GeminiError(kind, res.status, m);
    });
  }
  function call(url, key, opts) {
    opts = opts || {};
    var h = { 'x-goog-api-key': key };
    if (opts.body) h['Content-Type'] = 'application/json';
    return fetch(url, { method: opts.method || (opts.body ? 'POST' : 'GET'), headers: h, body: opts.body })
      .catch(function (e) { throw GeminiError('network', 0, e && e.message); })
      .then(function (res) { if (!res.ok) return fail(res); return res.status === 204 ? {} : res.text().then(function (t) { return t ? JSON.parse(t) : {}; }); });
  }

  /* 요청 본문 만들기 (시험에서도 씀) */
  function body(o) {
    var m = model(o.model), style = String(o.style || '').trim();
    /* 새 모델은 <short pause> 같은 쉼 태그를 알아듣고, 2.5 모델은 쉼표·말줄임표로 대신함 */
    var text = m.fmt === 'new' ? pauseTags(o.text) : String(o.text).replace(/\s*\uE000\s*/g, ', ').replace(/\s*\uE001\s*/g, '… ').replace(/ {2,}/g, ' ').trim();
    var part = { text: text };
    if (m.fmt === 'new') { if (style) part.speech_metadata = { style: style }; }
    else if (style) part.text = 'Read the following Korean text aloud in this style: ' + style + '\nText: ' + text;
    var voiceConfig = m.fmt === 'new' ? { voice: o.voice } : { prebuiltVoiceConfig: { voiceName: o.voice } };
    return {
      contents: [{ role: 'user', parts: [part] }],
      generationConfig: { responseModalities: ['AUDIO'], speechConfig: { voiceConfig: voiceConfig } }
    };
  }

  function b64ToBytes(b64) { var s = atob(b64), a = new Uint8Array(s.length); for (var i = 0; i < s.length; i++) a[i] = s.charCodeAt(i); return a; }
  function bytesToB64(bytes) { var s = '', CH = 0x8000; for (var i = 0; i < bytes.length; i += CH) s += String.fromCharCode.apply(null, bytes.subarray(i, i + CH)); return btoa(s); }

  /* 16비트 PCM에 WAV 머리말 붙이기 */
  function wavFromPcm16(pcm, rate, channels) {
    channels = channels || 1;
    var buf = new ArrayBuffer(44 + pcm.length), v = new DataView(buf);
    function w(o, s) { for (var j = 0; j < s.length; j++) v.setUint8(o + j, s.charCodeAt(j)); }
    w(0, 'RIFF'); v.setUint32(4, 36 + pcm.length, true); w(8, 'WAVE'); w(12, 'fmt '); v.setUint32(16, 16, true);
    v.setUint16(20, 1, true); v.setUint16(22, channels, true); v.setUint32(24, rate, true); v.setUint32(28, rate * channels * 2, true);
    v.setUint16(32, channels * 2, true); v.setUint16(34, 16, true); w(36, 'data'); v.setUint32(40, pcm.length, true);
    new Uint8Array(buf, 44).set(pcm);
    return new Uint8Array(buf);
  }
  function isRiff(b) { return b.length > 12 && b[0] === 82 && b[1] === 73 && b[2] === 70 && b[3] === 70; }

  /* 응답의 오디오를 WAV 바이트로. WAV면 그대로, 머리말 없는 PCM(audio/L16)이면 머리말을 붙임 */
  function audioBytes(json) {
    var parts = (((json || {}).candidates || [])[0] || {}).content;
    parts = parts && parts.parts || [];
    for (var i = 0; i < parts.length; i++) {
      var d = parts[i].inlineData || parts[i].inline_data;
      if (d && d.data) {
        var bytes = b64ToBytes(d.data), mime = String(d.mimeType || d.mime_type || '');
        if (isRiff(bytes) || /wav/i.test(mime)) return bytes;
        var rate = +((mime.match(/rate=(\d+)/) || [])[1] || 24000);
        return wavFromPcm16(bytes, rate, 1);
      }
    }
    var reason = (((json || {}).candidates || [])[0] || {}).finishReason || (json && json.promptFeedback && json.promptFeedback.blockReason) || '';
    throw GeminiError('empty', 200, reason);
  }

  /* 목소리 이름 확인: 기본 목소리 30개 또는 내 목소리 ID(voice_…, voicekey_…)만 허용 */
  function validVoice(name) {
    if (/^voice(key)?_/.test(String(name))) return true;
    for (var i = 0; i < VOICES.length; i++) if (VOICES[i].name === name) return true;
    return false;
  }

  /* 문장(또는 문장 묶음) 하나를 WAV Blob으로 */
  function synth(key, o) {
    if (!validVoice(o.voice)) return Promise.reject(GeminiError('voice', 0, String(o.voice)));
    return call(API + '/models/' + encodeURIComponent(model(o.model).id) + ':generateContent', key, { body: JSON.stringify(body(o)) })
      .then(function (json) { return new Blob([audioBytes(json)], { type: 'audio/wav' }); });
  }

  /* 연결 확인: 짧은 문장 하나를 만들어 봄 */
  function test(key, o) { return synth(key, { model: o.model, voice: o.voice || 'Kore', text: '연결 확인' }); }

  /* ---------- 내 목소리 (음성 복제) ---------- */
  function createVoice(key, o) {
    return call(API + '/voices', key, {
      body: JSON.stringify({
        store: true,
        voice: {
          model: model(o.model).id, type: 'replicated', display_name: o.name || '내 목소리',
          replicated: {
            source_audio: { mime_type: 'audio/wav', data: o.sourceB64 },
            consent_audio: { mime_type: 'audio/wav', data: o.consentB64 }
          }
        }
      })
    }).then(function (j) {
      var id = j.id || (j.name && String(j.name).replace(/^voices\//, '')) || j.key;
      if (!id) throw GeminiError('empty', 200, 'no voice id');
      return { id: id, name: j.display_name || j.displayName || o.name || '내 목소리' };
    });
  }
  function listMyVoices(key) {
    return call(API + '/voices?type=replicated', key).then(function (j) {
      var arr = j.voices || j.items || [];
      return arr.map(function (v) {
        return { id: v.id || String(v.name || '').replace(/^voices\//, ''), name: v.display_name || v.displayName || v.id || '내 목소리' };
      }).filter(function (v) { return v.id; });
    });
  }
  function deleteVoice(key, id) { return call(API + '/voices/' + encodeURIComponent(id), key, { method: 'DELETE' }); }

  /* ---------- 녹음과 WAV 변환 (24kHz, 모노, 16비트) ---------- */
  function encodeWav(samples, rate) {
    var pcm = new Uint8Array(samples.length * 2), v = new DataView(pcm.buffer);
    for (var i = 0; i < samples.length; i++) { var s = Math.max(-1, Math.min(1, samples[i])); v.setInt16(i * 2, s < 0 ? s * 0x8000 : s * 0x7fff, true); }
    return wavFromPcm16(pcm, rate, 1);
  }
  function mono(buf) {
    if (buf.numberOfChannels === 1) return buf.getChannelData(0);
    var out = new Float32Array(buf.length);
    for (var c = 0; c < buf.numberOfChannels; c++) { var d = buf.getChannelData(c); for (var i = 0; i < d.length; i++) out[i] += d[i] / buf.numberOfChannels; }
    return out;
  }
  /* AudioBuffer를 24kHz 모노 WAV로 바꿈 → {bytes, seconds} */
  function toWav24k(audioBuffer) {
    var R = 24000, OAC = root.OfflineAudioContext || root.webkitOfflineAudioContext;
    var len = Math.max(1, Math.ceil(audioBuffer.duration * R));
    if (!OAC || audioBuffer.sampleRate === R) return Promise.resolve({ bytes: encodeWav(mono(audioBuffer), audioBuffer.sampleRate), seconds: audioBuffer.duration });
    var ctx = new OAC(1, len, R), src = ctx.createBufferSource();
    src.buffer = audioBuffer; src.connect(ctx.destination); src.start(0);
    return Promise.resolve(ctx.startRendering()).then(function (out) { return { bytes: encodeWav(out.getChannelData(0), R), seconds: out.duration }; });
  }
  /* 사용자가 고른 녹음 파일(mp3, m4a, wav 등)을 24kHz WAV로 */
  function fileToWav(file) {
    var AC = root.AudioContext || root.webkitAudioContext, ctx = new AC();
    return file.arrayBuffer().then(function (ab) {
      return new Promise(function (ok, no) { var p = ctx.decodeAudioData(ab, ok, no); if (p && p.then) p.then(ok, no); });
    }).then(function (b) { ctx.close && ctx.close(); return toWav24k(b); });
  }
  /* 마이크 녹음: start() → stop()이 {bytes, seconds}를 돌려줌 */
  function Recorder() {
    var ctx, stream, node, src, chunks = [], rate = 48000;
    this.start = function () {
      var AC = root.AudioContext || root.webkitAudioContext;
      return navigator.mediaDevices.getUserMedia({ audio: { channelCount: 1, echoCancellation: true, noiseSuppression: true } }).then(function (s) {
        stream = s; ctx = new AC(); rate = ctx.sampleRate; src = ctx.createMediaStreamSource(s);
        node = ctx.createScriptProcessor(4096, 1, 1); chunks = [];
        node.onaudioprocess = function (e) { chunks.push(new Float32Array(e.inputBuffer.getChannelData(0))); };
        src.connect(node); node.connect(ctx.destination);
      });
    };
    this.stop = function () {
      try { node.disconnect(); src.disconnect(); } catch (e) {}
      if (stream) stream.getTracks().forEach(function (t) { t.stop(); });
      var n = 0, i; for (i = 0; i < chunks.length; i++) n += chunks[i].length;
      var all = new Float32Array(n), o = 0; for (i = 0; i < chunks.length; i++) { all.set(chunks[i], o); o += chunks[i].length; }
      var c = ctx; ctx = null;
      var buf = c.createBuffer(1, Math.max(1, n), rate); buf.getChannelData(0).set(all);
      return toWav24k(buf).then(function (r) { c.close && c.close(); return r; });
    };
  }

  function message(e) {
    switch (e && e.kind) {
      case 'auth': return 'Gemini API 키가 맞지 않아요. Google AI Studio의 API 키 화면에서 키를 다시 복사해 넣어 주세요.';
      case 'denied': return 'Gemini가 이 키로는 쓸 수 없다고 했어요. 키에 Gemini API 사용이 허용돼 있는지, 이 모델이나 기능을 쓸 수 있는 계정인지 확인해 주세요.' + (e.detail ? ' (' + e.detail + ')' : '');
      case 'limit': return 'Gemini 요청 한도에 걸렸어요. 무료 사용량은 1분·하루 요청 수에 제한이 있어요. 잠시 뒤 다시 시도하거나 다른 모델을 골라 보세요.';
      case 'voice': return '"' + e.detail + '"은(는) Gemini 목소리가 아니에요. 음성 엔진에서 Gemini를 고른 뒤 목소리 목록에서 다시 골라 주세요.';
      case 'model': return '이 모델을 찾지 못했어요. 모델 목록에서 다른 모델을 골라 주세요.';
      case 'bad': return 'Gemini가 요청을 거절했어요. 목소리·모델·말투 설정을 확인해 주세요.' + (e.detail ? ' (' + e.detail + ')' : '');
      case 'empty': return 'Gemini가 음성을 돌려주지 않았어요' + (e.detail ? ' (' + e.detail + ')' : '') + '. 문장을 조금 바꾸거나 다시 시도해 주세요.';
      case 'network': return 'Gemini에 연결하지 못했어요. 인터넷 연결을 확인해 주세요. claude.ai 미리보기 페이지 안에서는 외부 연결이 막혀 있으니, 저장소의 web/index.html 파일을 직접 열어 주세요.';
      default: return 'Gemini 음성을 만들지 못했어요 (' + (e && e.status) + (e && e.detail ? ', ' + e.detail : '') + ').';
    }
  }

  var api = {
    MODELS: MODELS, VOICES: VOICES, STYLES: STYLES, CONSENT_KO: CONSENT_KO,
    model: model, body: body, validVoice: validVoice, synth: synth, test: test, audioBytes: audioBytes, wavFromPcm16: wavFromPcm16,
    createVoice: createVoice, listMyVoices: listMyVoices, deleteVoice: deleteVoice,
    encodeWav: encodeWav, toWav24k: toWav24k, fileToWav: fileToWav, Recorder: Recorder, bytesToB64: bytesToB64,
    markPauses: markPauses, pauseTags: pauseTags, stripPauses: stripPauses, message: message
  };
  if (typeof module !== 'undefined' && module.exports) module.exports = api; else root.GeminiTTS = api;
})(typeof window !== 'undefined' ? window : this);
