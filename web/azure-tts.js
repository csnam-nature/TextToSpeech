/* Azure AI Speech 텍스트 음성 변환 (REST API) — 브라우저에서 직접 호출
 * 키는 사용자가 페이지에서 입력합니다. 소스나 저장소에 키를 넣지 마세요.
 * 문서: https://learn.microsoft.com/azure/ai-services/speech-service/rest-text-to-speech
 */
(function (root) {
  'use strict';
  var FORMAT = 'audio-24khz-48kbitrate-mono-mp3';
  /* 목록을 못 불러올 때 쓰는 기본 목소리 (Edge의 같은 이름 목소리와 같은 계열) */
  var FALLBACK = [
    { ShortName: 'ko-KR-SunHiNeural', LocalName: '선히', Gender: 'Female' },
    { ShortName: 'ko-KR-InJoonNeural', LocalName: '인준', Gender: 'Male' },
    { ShortName: 'ko-KR-HyunsuMultilingualNeural', LocalName: '현수', Gender: 'Male' }
  ];
  var tokenCache = {};

  function base(region) { return 'https://' + encodeURIComponent(String(region).trim().toLowerCase()) + '.tts.speech.microsoft.com'; }
  function xml(s) { return String(s).replace(/[&<>"']/g, function (c) { return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&apos;' }[c]; }); }
  function pct(x) { var n = Math.round(x); return (n >= 0 ? '+' : '') + n + '%'; }

  function AzureError(kind, status, detail) { var e = new Error(kind); e.kind = kind; e.status = status; e.detail = detail || ''; return e; }
  function classify(res) {
    if (res.status === 401 || res.status === 403) return AzureError('auth', res.status);
    if (res.status === 429) return AzureError('limit', res.status);
    if (res.status === 400) return AzureError('bad', res.status);
    return AzureError('http', res.status);
  }
  function call(url, opts) {
    return fetch(url, opts).catch(function (e) { throw AzureError('network', 0, e && e.message); });
  }

  /* 키로 바로 안 될 때(401)를 대비해 토큰 발급(10분 유효, 9분 재사용) */
  function bearer(region, key) {
    var c = tokenCache[region + '|' + key];
    if (c && Date.now() - c.at < 9 * 60 * 1000) return Promise.resolve(c.token);
    var url = 'https://' + encodeURIComponent(String(region).trim().toLowerCase()) + '.api.cognitive.microsoft.com/sts/v1.0/issueToken';
    return call(url, { method: 'POST', headers: { 'Ocp-Apim-Subscription-Key': key } }).then(function (res) {
      if (!res.ok) throw classify(res);
      return res.text();
    }).then(function (token) { tokenCache[region + '|' + key] = { token: token, at: Date.now() }; return token; });
  }

  function withAuth(region, key, makeReq) {
    return makeReq({ 'Ocp-Apim-Subscription-Key': key }).then(function (res) {
      if (res.status !== 401) return res;
      return bearer(region, key).then(function (t) { return makeReq({ Authorization: 'Bearer ' + t }); });
    });
  }

  /* 한국어 목소리 목록: [{ShortName, LocalName, Gender: 'Female'|'Male'}] */
  function listVoices(region, key) {
    return withAuth(region, key, function (h) {
      return call(base(region) + '/cognitiveservices/voices/list', { headers: h });
    }).then(function (res) {
      if (!res.ok) throw classify(res);
      return res.json();
    }).then(function (all) {
      return all.filter(function (v) { return /^ko-KR$/i.test(v.Locale); })
        .map(function (v) { return { ShortName: v.ShortName, LocalName: v.LocalName || v.DisplayName || v.ShortName, Gender: v.Gender }; });
    });
  }

  function ssml(text, voice, rate, pitch) {
    return "<speak version='1.0' xmlns='http://www.w3.org/2001/10/synthesis' xml:lang='ko-KR'>" +
      "<voice name='" + xml(voice) + "'><prosody rate='" + pct((rate - 1) * 100) + "' pitch='" + pct((pitch - 1) * 50) + "'>" +
      xml(text).replace(/\uE000/g, "<break time='400ms'/>").replace(/\uE001/g, "<break time='1000ms'/>") + '</prosody></voice></speak>';
  }

  /* 문장 하나를 MP3 Blob으로 */
  function synth(region, key, voice, text, rate, pitch) {
    var body = ssml(text, voice, rate, pitch);
    return withAuth(region, key, function (h) {
      h['Content-Type'] = 'application/ssml+xml';
      h['X-Microsoft-OutputFormat'] = FORMAT;
      return call(base(region) + '/cognitiveservices/v1', { method: 'POST', headers: h, body: body });
    }).then(function (res) {
      if (!res.ok) throw classify(res);
      return res.blob();
    });
  }

  function message(e) {
    switch (e && e.kind) {
      case 'auth': return 'Azure 키나 지역이 맞지 않아요. Azure 포털의 "키 및 엔드포인트"에서 키와 지역(예: koreacentral)을 다시 확인해 주세요.';
      case 'limit': return 'Azure 요청 한도에 걸렸어요. 무료(F0) 플랜은 한 달 사용량과 요청 속도에 제한이 있어요. 잠시 뒤 다시 시도해 주세요.';
      case 'bad': return 'Azure가 요청을 거절했어요. 목소리 이름이나 문장에 문제가 있을 수 있어요.';
      case 'network': return 'Azure에 연결하지 못했어요. 인터넷 연결과 지역 이름을 확인해 주세요. claude.ai 미리보기 페이지 안에서는 외부 연결이 막혀 있으니, 저장소의 web/index.html 파일을 직접 열어 주세요.';
      default: return 'Azure 음성을 만들지 못했어요 (' + (e && e.status) + ').';
    }
  }

  /* 무음 WAV: 아이폰에서 첫 재생을 버튼 누르는 순간에 허용받기 위해 사용 */
  function silentWav() {
    var n = 800, buf = new ArrayBuffer(44 + n), v = new DataView(buf), i;
    function w(o, s) { for (var j = 0; j < s.length; j++) v.setUint8(o + j, s.charCodeAt(j)); }
    w(0, 'RIFF'); v.setUint32(4, 36 + n, true); w(8, 'WAVE'); w(12, 'fmt '); v.setUint32(16, 16, true);
    v.setUint16(20, 1, true); v.setUint16(22, 1, true); v.setUint32(24, 8000, true); v.setUint32(28, 8000, true);
    v.setUint16(32, 1, true); v.setUint16(34, 8, true); w(36, 'data'); v.setUint32(40, n, true);
    for (i = 0; i < n; i++) v.setUint8(44 + i, 128);
    return URL.createObjectURL(new Blob([buf], { type: 'audio/wav' }));
  }

  var api = { listVoices: listVoices, synth: synth, ssml: ssml, message: message, silentWav: silentWav, FALLBACK: FALLBACK };
  if (typeof module !== 'undefined' && module.exports) module.exports = api; else root.AzureTTS = api;
})(typeof window !== 'undefined' ? window : this);
