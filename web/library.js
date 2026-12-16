/* 저장한 음성 목록 — 브라우저 IndexedDB에 보관 (이 기기, 이 브라우저에만)
 * meta 저장소: 제목·날짜·엔진·목소리·길이·크기·글 등 목록에 보이는 정보
 * audio 저장소: 음성 파일(Blob). 목록을 볼 때는 꺼내지 않음
 */
(function (root) {
  'use strict';
  var DB = 'tts-library', VER = 1, dbp = null;

  function open() {
    if (dbp) return dbp;
    dbp = new Promise(function (ok, no) {
      var idb = root.indexedDB;
      if (!idb) return no(new Error('no-idb'));
      var r;
      try { r = idb.open(DB, VER); } catch (e) { return no(e); }
      r.onupgradeneeded = function () {
        var db = r.result;
        if (!db.objectStoreNames.contains('meta')) db.createObjectStore('meta', { keyPath: 'id', autoIncrement: true });
        if (!db.objectStoreNames.contains('audio')) db.createObjectStore('audio');
      };
      r.onsuccess = function () { ok(r.result); };
      r.onerror = function () { no(r.error || new Error('open')); };
      r.onblocked = function () { no(new Error('blocked')); };
    });
    dbp.catch(function () { dbp = null; });
    return dbp;
  }
  function tx(stores, mode, fn) {
    return open().then(function (db) {
      return new Promise(function (ok, no) {
        var t = db.transaction(stores, mode);
        t.oncomplete = function () { ok(); };
        t.onerror = function () { no(t.error); };
        t.onabort = function () { no(t.error || new Error('abort')); };
        fn(t);
      });
    });
  }
  function req(r) { return new Promise(function (ok, no) { r.onsuccess = function () { ok(r.result); }; r.onerror = function () { no(r.error); }; }); }

  /* item: 목록 정보, blob: 음성 파일(없으면 null — 기기 음성은 글과 설정만 저장) → 새 id */
  function add(item, blob) {
    var id;
    return tx(['meta', 'audio'], 'readwrite', function (t) {
      var r = t.objectStore('meta').add(item);
      r.onsuccess = function () { id = r.result; if (blob) t.objectStore('audio').put(blob, id); };
    }).then(function () { return id; });
  }
  function list() {
    return open().then(function (db) {
      return new Promise(function (ok, no) {
        var all = [], t = db.transaction(['meta'], 'readonly'), r = t.objectStore('meta').openCursor(null, 'prev');
        r.onsuccess = function () { var c = r.result; if (c) { all.push(c.value); c.continue(); } };
        t.oncomplete = function () { ok(all); };
        t.onerror = function () { no(t.error); };
      });
    });
  }
  function getAudio(id) {
    return open().then(function (db) { return req(db.transaction(['audio'], 'readonly').objectStore('audio').get(id)); });
  }
  function rename(id, title) {
    return tx(['meta'], 'readwrite', function (t) {
      var s = t.objectStore('meta'), r = s.get(id);
      r.onsuccess = function () { if (r.result) { r.result.title = title; s.put(r.result); } };
    });
  }
  function remove(id) {
    return tx(['meta', 'audio'], 'readwrite', function (t) { t.objectStore('meta').delete(id); t.objectStore('audio').delete(id); });
  }
  /* 브라우저가 공간이 부족할 때 마음대로 지우지 않게 요청 (허용 여부는 브라우저가 정함) */
  function persist() {
    var s = root.navigator && root.navigator.storage;
    if (!s || !s.persist) return Promise.resolve(false);
    return s.persisted().then(function (p) { return p || s.persist(); }).catch(function () { return false; });
  }
  function estimate() {
    var s = root.navigator && root.navigator.storage;
    if (!s || !s.estimate) return Promise.resolve(null);
    return s.estimate().catch(function () { return null; });
  }

  root.TTSLibrary = { open: open, add: add, list: list, getAudio: getAudio, rename: rename, remove: remove, persist: persist, estimate: estimate };
})(typeof window !== 'undefined' ? window : this);
