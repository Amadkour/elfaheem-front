// The exam hall's face detector in the browser (PROCTOR_PLAN C1): MediaPipe Face Landmarker, self-hosted under
// proctor/mp/1.4.0/ (scripts/proctor/fetch_mediapipe.sh, never a CDN). Injected on first use by
// lib/features/exams/proctor/face/face_probe_web.dart; every path is resolved against document.baseURI, so it works
// under --base-href /app/.
//
//   nbFace.load(baseUrl?)            -> Promise<string> JSON {delegate, loadMs}; rejects with an Error whose message
//                                      starts with "modelLoadFailed:" (wrong wasm type, missing file, timeout)
//   nbFace.start(video, perSecond, cb) detects at about perSecond a second (default 2) while the page is visible;
//                                      cb(json) per detection: {faces, matrix: [16] | null, eyes: {name: score} | null}
//                                      or {noFrame: true} when the <video> has no picture
//   nbFace.stop()                      stops the loop (the model stays loaded)
//
// CPU delegate (S1: GPU froze the page for about 8 s on its first detection). The loop is a setTimeout chain, so a
// slow detection never piles up ticks.
(function () {
  'use strict';
  var VERSION = '1.4.0';
  var LOAD_TIMEOUT_MS = 20000;
  var EYE_KEYS = [
    'eyeLookOutLeft', 'eyeLookInLeft', 'eyeLookUpLeft', 'eyeLookDownLeft',
    'eyeLookOutRight', 'eyeLookInRight', 'eyeLookUpRight', 'eyeLookDownRight',
  ];

  var loading = null;
  var landmarker = null;
  var timer = null;
  var runId = 0;
  var lastTs = 0;

  function fail(why) {
    return new Error('modelLoadFailed: ' + why);
  }

  function addScript(src) {
    return new Promise(function (ok, no) {
      var s = document.createElement('script');
      s.src = src;
      s.async = true;
      s.onload = function () { ok(); };
      s.onerror = function () { no(fail('could not load ' + src)); };
      document.head.appendChild(s);
    });
  }

  // A missing file under /app/ comes back as index.html with 200 (the SPA fallback), so the type is the real check.
  async function checkWasm(url) {
    var r;
    try {
      r = await fetch(url, { method: 'HEAD', cache: 'no-cache' });
    } catch (e) {
      throw fail('wasm unreachable: ' + e);
    }
    if (r.status === 405 || r.status === 501) return; // no HEAD on this server: MediaPipe's own load decides
    if (!r.ok) throw fail('wasm answered ' + r.status);
    var type = (r.headers.get('content-type') || '').toLowerCase();
    if (type.indexOf('application/wasm') !== 0) throw fail('wasm served as "' + type + '", not application/wasm');
  }

  async function doLoad(base) {
    var t0 = performance.now();
    await checkWasm(base + 'wasm/vision_wasm_internal.wasm');
    if (!window.Vision || !window.Vision.FaceLandmarker) await addScript(base + 'vision_bundle.js');
    var vision = window.Vision;
    if (!vision || !vision.FaceLandmarker) throw fail('vision_bundle.js did not define Vision');
    var fileset = await vision.FilesetResolver.forVisionTasks(base + 'wasm');
    landmarker = await vision.FaceLandmarker.createFromOptions(fileset, {
      baseOptions: { modelAssetPath: base + 'face_landmarker.task', delegate: 'CPU' },
      runningMode: 'VIDEO',
      numFaces: 3,
      outputFaceBlendshapes: true,
      outputFacialTransformationMatrixes: true,
    });
    return JSON.stringify({ delegate: 'CPU', loadMs: Math.round(performance.now() - t0) });
  }

  function load(baseUrl) {
    if (loading) return loading;
    var base = new URL(baseUrl || 'proctor/mp/' + VERSION + '/', document.baseURI).href;
    if (base.charAt(base.length - 1) !== '/') base += '/';
    var timeout;
    loading = Promise.race([
      doLoad(base),
      new Promise(function (_, no) {
        timeout = setTimeout(function () { no(fail('timed out after ' + LOAD_TIMEOUT_MS / 1000 + ' s')); }, LOAD_TIMEOUT_MS);
      }),
    ]).then(
      function (v) { clearTimeout(timeout); return v; },
      function (e) {
        clearTimeout(timeout);
        loading = null; // a later start may try again
        var msg = String((e && e.message) || e);
        throw msg.indexOf('modelLoadFailed:') === 0 ? e : fail(msg);
      }
    );
    return loading;
  }

  function detectOnce(video) {
    if (!video || video.readyState < 2 || !video.videoWidth) return JSON.stringify({ noFrame: true });
    var ts = performance.now();
    if (ts <= lastTs) ts = lastTs + 1; // detectForVideo wants rising timestamps
    lastTs = ts;
    var res = landmarker.detectForVideo(video, ts);
    var out = { faces: (res.faceLandmarks || []).length, matrix: null, eyes: null };
    var m = res.facialTransformationMatrixes;
    if (m && m.length && m[0].data) out.matrix = Array.prototype.slice.call(m[0].data, 0, 16);
    var b = res.faceBlendshapes;
    if (b && b.length && b[0].categories) {
      var eyes = {};
      b[0].categories.forEach(function (c) {
        if (EYE_KEYS.indexOf(c.categoryName) >= 0) eyes[c.categoryName] = c.score;
      });
      out.eyes = eyes;
    }
    return JSON.stringify(out);
  }

  function start(video, perSecond, cb) {
    if (!landmarker) throw new Error('nbFace.start before load');
    stop();
    var id = ++runId;
    var every = 1000 / (perSecond > 0 ? perSecond : 2);
    function tick() {
      if (id !== runId) return;
      var t0 = performance.now();
      if (!document.hidden) {
        var json;
        try {
          json = detectOnce(video);
        } catch (e) {
          json = JSON.stringify({ noFrame: true, error: String(e) });
        }
        try {
          cb(json);
        } catch (_) {}
      }
      if (id !== runId) return;
      timer = setTimeout(tick, Math.max(0, every - (performance.now() - t0)));
    }
    timer = setTimeout(tick, 0);
  }

  function stop() {
    runId++;
    if (timer !== null) clearTimeout(timer);
    timer = null;
  }

  window.nbFace = { version: VERSION, load: load, start: start, stop: stop };
})();
