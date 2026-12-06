// FieldTrack face bridge - engine (camera, model loading, fast detection).
// Requires face_logic.js (FtFaceLogic) and, after ensureFaceApi(), the global `faceapi`.
//
// Model loading order:   1) bundled local files (works offline, no CDN dependency)
//                        2) jsDelivr CDN fallback (only if the local files are missing)
// The engine is reported "ready" only after every network is loaded AND a warm-up
// inference has run through detector -> landmarks -> recognition on a blank frame,
// so the first real scan does not stall compiling WebGL shaders.
const LOCAL_BASE = new URL("./", window.location.href).href;
const LOCAL_MODEL_URL = new URL("./models/", window.location.href).href;
const CDN_LIB_URL = "https://cdn.jsdelivr.net/npm/@vladmandic/face-api@1.7.13/dist/face-api.js";
const CDN_MODEL_URL = "https://cdn.jsdelivr.net/npm/@vladmandic/face-api@1.7.13/model/";

const IS_APP_WEBVIEW = !!window.flutter_inappwebview;

let modelsReady = false;
let modelsLoading = null;
let cameraStream = null;
let faceApiLoading = null;

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

function withTimeout(promise, ms, label) {
  let t;
  const timeout = new Promise((_, rej) => {
    t = setTimeout(() => rej(new Error(label + " timed out")), ms);
  });
  return Promise.race([promise, timeout]).finally(() => clearTimeout(t));
}

function loadScript(src, ms) {
  return withTimeout(new Promise((resolve, reject) => {
    const s = document.createElement("script");
    s.src = src;
    s.async = true;
    s.onload = () => resolve();
    s.onerror = () => { s.remove(); reject(new Error("failed to load " + src)); };
    document.head.appendChild(s);
  }), ms, "Loading " + src);
}

// face-api.js: bundled copy first, CDN second.
function ensureFaceApi() {
  if (typeof faceapi !== "undefined") return Promise.resolve();
  if (faceApiLoading) return faceApiLoading;
  faceApiLoading = (async () => {
    try {
      await loadScript(LOCAL_BASE + "face-api.js", 20000);
    } catch (localErr) {
      console.warn("local face-api.js unavailable, trying CDN", localErr);
      try {
        await loadScript(CDN_LIB_URL, 20000);
      } catch (cdnErr) {
        throw new Error(
          "Face engine could not be loaded. Check your internet connection and try again."
        );
      }
    }
    if (typeof faceapi === "undefined") {
      throw new Error("Face engine loaded incorrectly. Please reinstall or update the app.");
    }
  })();
  faceApiLoading.catch(() => { faceApiLoading = null; });
  return faceApiLoading;
}

async function pickBackend() {
  const tf = faceapi.tf;
  for (const name of ["webgl", "cpu"]) {
    try {
      const ok = await tf.setBackend(name);
      await tf.ready();
      if (ok !== false && tf.getBackend() === name) return name;
    } catch (e) {
      console.warn("tf backend " + name + " failed", e);
    }
  }
  throw new Error("This device cannot run face detection (no usable compute backend).");
}

function netsInUse(includeRecognition, includeLandmarks) {
  const nets = [
    ["face detector", faceapi.nets.tinyFaceDetector],
  ];
  if (includeLandmarks) {
    nets.push(["face landmarks", faceapi.nets.faceLandmark68Net]);
  }
  if (includeRecognition) {
    nets.push(["face recognition", faceapi.nets.faceRecognitionNet]);
  }
  return nets;
}

async function loadAllFrom(url, includeRecognition, includeLandmarks) {
  const nets = netsInUse(includeRecognition, includeLandmarks);
  await Promise.all(
    nets.map(([label, net]) => withTimeout(net.loadFromUri(url), 30000, "Loading " + label + " model"))
  );
  const missing = nets.filter(([, net]) => !net.isLoaded).map(([label]) => label);
  if (missing.length) throw new Error("Model(s) not loaded: " + missing.join(", "));
}

function blankCanvas(w, h) {
  const c = document.createElement("canvas");
  c.width = w; c.height = h;
  const ctx = c.getContext("2d");
  ctx.fillStyle = "#808080";
  ctx.fillRect(0, 0, w, h);
  return c;
}

async function warmUp(includeRecognition, includeLandmarks) {
  const c = blankCanvas(224, 224);
  await faceapi.detectAllFaces(c, new faceapi.TinyFaceDetectorOptions({ inputSize: 224, scoreThreshold: 0.5 }));
  if (includeLandmarks) {
    const lm = await faceapi.nets.faceLandmark68Net.detectLandmarks(blankCanvas(112, 112));
    if (!lm) throw new Error("Landmark model returned no output");
  }
  if (includeRecognition) {
    const desc = await faceapi.nets.faceRecognitionNet.computeFaceDescriptor(blankCanvas(150, 150));
    if (!desc || desc.length !== 128) throw new Error("Recognition model returned an invalid descriptor");
  }
}

// Resolves only when the engine is fully ready. Throws a user-readable Error otherwise.
async function loadModels(setStatus, includeRecognition, includeLandmarks) {
  if (modelsReady) return;
  if (modelsLoading) return modelsLoading;
  modelsLoading = (async () => {
    const needsRecognition = includeRecognition !== false;
    const needsLandmarks = includeLandmarks !== false;
    setStatus("Preparing face engine…", "info");
    const backend = await pickBackend();
    setStatus("Loading face models…", "info");
    let source = "local";
    try {
      await loadAllFrom(LOCAL_MODEL_URL, needsRecognition, needsLandmarks);
    } catch (localErr) {
      console.warn("local models failed, trying CDN", localErr);
      setStatus("Loading face models (online)…", "warn");
      source = "cdn";
      try {
        await loadAllFrom(CDN_MODEL_URL, needsRecognition, needsLandmarks);
      } catch (cdnErr) {
        console.warn("CDN models failed", cdnErr);
        throw new Error(
          "Face models could not be loaded. Check your internet connection and try again."
        );
      }
    }
    setStatus("Warming up face engine…", "info");
    try {
      await withTimeout(
        warmUp(needsRecognition, needsLandmarks),
        30000,
        "Face engine warm-up"
      );
    } catch (e) {
      throw new Error("Face engine self-test failed: " + (e.message || e));
    }
    modelsReady = true;
    console.log("face engine ready", { backend, source });
  })();
  try {
    await modelsLoading;
  } finally {
    modelsLoading = null;
  }
}

function cameraHelpMessage(err) {
  const name = (err && err.name) || "";
  const msg = String((err && err.message) || err || "");
  if (!window.isSecureContext) {
    return "Camera needs a secure (HTTPS) page. Please reopen the app.";
  }
  if (name === "NotAllowedError" || name === "SecurityError" || /Permission|denied|NotAllowed/i.test(msg)) {
    return IS_APP_WEBVIEW
      ? "Camera permission is blocked. Open Settings > Apps > FieldTrack > Permissions, allow Camera, then retry."
      : "Camera blocked. Allow camera for this site in the address bar, reload, then try again.";
  }
  if (name === "NotFoundError" || name === "OverconstrainedError" || /not found|no device/i.test(msg)) {
    return "No front camera was found on this device.";
  }
  if (name === "NotReadableError" || name === "AbortError" || /in use|NotReadable/i.test(msg)) {
    return "The camera is busy. Close other apps using the camera, then retry.";
  }
  if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) {
    return "Camera is not available in this browser.";
  }
  return "Camera error: " + msg;
}

async function startCamera(video) {
  if (!window.isSecureContext) {
    throw new Error(cameraHelpMessage({ name: "SecurityError" }));
  }
  if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) {
    throw new Error(cameraHelpMessage({ message: "getUserMedia missing" }));
  }
  stopCamera();
  try {
    let stream;
    const permissionWasDenied = (e) =>
      e && (e.name === "NotAllowedError" || e.name === "SecurityError");
    try {
      stream = await navigator.mediaDevices.getUserMedia({
        video: {
          facingMode: { ideal: "user" },
          width: { ideal: 640 },
          height: { ideal: 480 },
          frameRate: { ideal: 30, max: 30 },
        },
        audio: false,
      });
    } catch (e) {
      if (permissionWasDenied(e)) throw e;
    }
    if (!stream) {
      try {
        stream = await navigator.mediaDevices.getUserMedia({
          video: { facingMode: { ideal: "user" } },
          audio: false,
        });
      } catch (e) {
        if (permissionWasDenied(e)) throw e;
      }
    }
    const activeTrack = stream && stream.getVideoTracks()[0];
    const activeSettings = activeTrack && activeTrack.getSettings
      ? activeTrack.getSettings()
      : {};
    if (activeSettings.facingMode === "environment") {
      for (const track of stream.getTracks()) track.stop();
      stream = null;
      try {
        stream = await navigator.mediaDevices.getUserMedia({
          video: { facingMode: { exact: "user" } },
          audio: false,
        });
      } catch (e) {
        if (permissionWasDenied(e)) throw e;
      }
    }
    if (!stream && navigator.mediaDevices.enumerateDevices) {
      try {
        const devices = await navigator.mediaDevices.enumerateDevices();
        const frontCamera = devices.find((device) =>
          device.kind === "videoinput" &&
          /front|user|selfie|facetime/i.test(device.label)
        );
        if (frontCamera) {
          stream = await navigator.mediaDevices.getUserMedia({
            video: { deviceId: { exact: frontCamera.deviceId } },
            audio: false,
          });
        }
      } catch (e) {
        if (permissionWasDenied(e)) throw e;
      }
    }
    if (!stream) {
      stream = await navigator.mediaDevices.getUserMedia({ video: true, audio: false });
    }
    cameraStream = stream;
    video.srcObject = stream;
    video.muted = true;
    video.playsInline = true;
    video.autoplay = true;
    video.setAttribute("playsinline", "");
    video.setAttribute("webkit-playsinline", "");
    await video.play();
    const t0 = Date.now();
    while ((video.readyState < 2 || !video.videoWidth) && Date.now() - t0 < 12000) {
      await sleep(60);
    }
    if (!video.videoWidth) {
      throw new Error("Camera opened but is not producing video. Close other camera apps and retry.");
    }
  } catch (e) {
    stopCamera();
    video.srcObject = null;
    if (e && /produc/i.test(String(e.message))) throw e;
    throw new Error(cameraHelpMessage(e));
  }
}

function stopCamera() {
  if (cameraStream) {
    for (const track of cameraStream.getTracks()) track.stop();
    cameraStream = null;
  }
}

window.addEventListener("pagehide", stopCamera);
window.addEventListener("message", (event) => {
  if (
    event.origin === window.location.origin &&
    event.data &&
    event.data.source === "ftFaceHost" &&
    event.data.type === "stop"
  ) {
    stopCamera();
  }
});

// ---- detection -------------------------------------------------------------

const FAST_OPTS = () => new faceapi.TinyFaceDetectorOptions({ inputSize: 224, scoreThreshold: 0.5 });
const FALLBACK_OPTS = () => new faceapi.TinyFaceDetectorOptions({ inputSize: 320, scoreThreshold: 0.4 });
const FINAL_OPTS = () => new faceapi.TinyFaceDetectorOptions({ inputSize: 320, scoreThreshold: 0.5 });

let missStreak = 0;

// Cheap per-frame pass: detector only (no landmarks / recognition).
async function quickDetect(video) {
  if (!modelsReady || !video || video.readyState < 2 || !video.videoWidth) return [];
  let dets = await faceapi.detectAllFaces(video, FAST_OPTS());
  if (dets.length === 0) {
    missStreak++;
    // Every 3rd miss, retry with a larger input to catch small / off-angle faces.
    if (missStreak % 3 === 0) dets = await faceapi.detectAllFaces(video, FALLBACK_OPTS());
  }
  if (dets.length) missStreak = 0;
  return dets.map((d) => ({
    score: d.score,
    box: { x: d.box.x, y: d.box.y, width: d.box.width, height: d.box.height },
  }));
}

// Per-frame pass for pose and liveness checks: detector + 68 landmarks.
// Returns {score, box, points:[{x,y}...]} or null.
async function quickLandmarks(video) {
  if (!modelsReady || !video || video.readyState < 2 || !video.videoWidth) return null;
  const r = await faceapi.detectSingleFace(video, FAST_OPTS()).withFaceLandmarks();
  if (!r) return null;
  return {
    score: r.detection.score,
    box: { x: r.detection.box.x, y: r.detection.box.y, width: r.detection.box.width, height: r.detection.box.height },
    points: r.landmarks.positions.map((p) => ({ x: p.x, y: p.y })),
  };
}

// Heavy pass, run once per capture: detector + landmarks + 128-d descriptor.
async function computeDescriptor(video) {
  const r = await faceapi
    .detectSingleFace(video, FINAL_OPTS())
    .withFaceLandmarks()
    .withFaceDescriptor();
  if (!r) return null;
  return { descriptor: Array.from(r.descriptor).map(Number), score: r.detection.score, box: r.detection.box };
}

function frameBrightness(video) {
  const canvas = frameBrightness._c || (frameBrightness._c = document.createElement("canvas"));
  canvas.width = 32;
  canvas.height = 24;
  const ctx = canvas.getContext("2d", { willReadFrequently: true });
  if (!ctx) return null;
  ctx.drawImage(video, 0, 0, canvas.width, canvas.height);
  const px = ctx.getImageData(0, 0, canvas.width, canvas.height).data;
  let total = 0;
  for (let i = 0; i < px.length; i += 4) total += 0.299 * px[i] + 0.587 * px[i + 1] + 0.114 * px[i + 2];
  return total / (px.length / 4);
}

function capturePhotoBase64(video) {
  if (!video.videoWidth || !video.videoHeight) {
    throw new Error("Camera frame is not ready. Wait for the preview and retry.");
  }
  const scale = Math.min(1, 640 / video.videoWidth);
  const canvas = document.createElement("canvas");
  canvas.width = Math.round(video.videoWidth * scale);
  canvas.height = Math.round(video.videoHeight * scale);
  const ctx = canvas.getContext("2d");
  if (!ctx) throw new Error("Could not capture the camera image.");
  ctx.drawImage(video, 0, 0, canvas.width, canvas.height);
  const dataUrl = canvas.toDataURL("image/jpeg", 0.85);
  const comma = dataUrl.indexOf(",");
  if (comma < 0) throw new Error("Could not encode the camera image.");
  return dataUrl.slice(comma + 1);
}

// ---- host messaging ----------------------------------------------------------

let _lastPosted = "";
function postToFlutter(payload) {
  const body = {
    source: "ftFace",
    token: (window.FT_FACE_CONFIG || {}).messageToken,
    ...payload,
  };
  if (body.type === "status") {
    const key = body.kind + "|" + body.message;
    if (key === _lastPosted) return; // do not flood the channel with identical statuses
    _lastPosted = key;
  }
  try {
    if (body.descriptor && typeof body.descriptor.length === "number") {
      body.descriptor = Array.from(body.descriptor).map(Number);
    }
    if (Array.isArray(body.descriptors)) {
      body.descriptors = body.descriptors.map((d) => Array.from(d).map(Number));
    }
  } catch (_) {}
  const raw = JSON.stringify(body);
  if (window.flutter_inappwebview && window.flutter_inappwebview.callHandler) {
    window.flutter_inappwebview.callHandler("ftFace", raw);
  }
  if (window.parent && window.parent !== window) {
    window.parent.postMessage(raw, window.location.origin);
  }
}
