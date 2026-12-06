// Pure, DOM-free helpers for the FieldTrack face bridge.
// Loaded as a plain <script> in the WebView and as a CommonJS module in node tests.
(function (root, factory) {
  if (typeof module === "object" && module.exports) module.exports = factory();
  else root.FtFaceLogic = factory();
})(typeof self !== "undefined" ? self : this, function () {
  // Messages shown to the employee (kept identical to the product wording).
  const MSG = Object.freeze({
    POSITION: "Position your face",
    DETECTING: "Detecting face",
    VERIFYING: "Verifying identity",
    VERIFIED: "Face verified",
    NOT_RECOGNIZED: "Face not recognized",
    BLINK: "Blink once to confirm you are live",
    BLINK_OK: "Blink detected",
  });

  const LIMITS = Object.freeze({
    minScore: 0.55,        // detector confidence
    minWidthRatio: 0.18,   // face width / frame width (arm's-length selfie is ~0.35+)
    maxWidthRatio: 0.95,   // face almost fills the frame -> too close / cropped
    centerTolerance: 0.30, // face centre may deviate 30% of frame size from the middle
    minBrightness: 40,
    maxBrightness: 230,
    stableIou: 0.60,       // two consecutive boxes must overlap this much
  });

  const ENROLL_POSES = Object.freeze(["front", "left", "right", "up"]);

  function iou(a, b) {
    const x1 = Math.max(a.x, b.x), y1 = Math.max(a.y, b.y);
    const x2 = Math.min(a.x + a.width, b.x + b.width);
    const y2 = Math.min(a.y + a.height, b.y + b.height);
    const inter = Math.max(0, x2 - x1) * Math.max(0, y2 - y1);
    const union = a.width * a.height + b.width * b.height - inter;
    return union > 0 ? inter / union : 0;
  }

  // dets: [{score, box:{x,y,width,height}}]; frame: {width,height}; brightness: 0..255 or null
  // Returns {ok, code, message, face}. `message` is always one of MSG or a short coaching hint.
  function assessFrame(dets, frame, brightness, limits) {
    const L = Object.assign({}, LIMITS, limits || {});
    if (!dets || dets.length === 0) {
      return { ok: false, code: "none", message: MSG.POSITION };
    }
    if (dets.length > 1) {
      // Only the dominant face may proceed; a second large face means another person is in view.
      const sorted = dets.slice().sort((a, b) => b.box.width * b.box.height - a.box.width * a.box.height);
      const ratio = (sorted[1].box.width * sorted[1].box.height) / (sorted[0].box.width * sorted[0].box.height);
      if (ratio > 0.45) {
        return { ok: false, code: "multiple", message: "Only one person should be in view" };
      }
      dets = [sorted[0]];
    }
    const d = dets[0];
    if (d.score < L.minScore) return { ok: false, code: "low_score", message: MSG.POSITION };
    const wr = d.box.width / frame.width;
    if (wr < L.minWidthRatio) return { ok: false, code: "small", message: "Move closer" };
    if (wr > L.maxWidthRatio) return { ok: false, code: "large", message: "Move a little back" };
    const cx = (d.box.x + d.box.width / 2) / frame.width - 0.5;
    const cy = (d.box.y + d.box.height / 2) / frame.height - 0.5;
    if (Math.abs(cx) > L.centerTolerance || Math.abs(cy) > L.centerTolerance) {
      return { ok: false, code: "off_center", message: MSG.POSITION };
    }
    if (typeof brightness === "number") {
      if (brightness < L.minBrightness) return { ok: false, code: "dark", message: "Too dark - face a light" };
      if (brightness > L.maxBrightness) return { ok: false, code: "bright", message: "Too bright - avoid light behind you" };
    }
    return { ok: true, code: "ok", message: MSG.DETECTING, face: d };
  }

  // Name comparison used for "face + registered name" confirmation.
  function normalizeName(s) {
    return String(s == null ? "" : s)
      .normalize("NFKC")
      .toLowerCase()
      .replace(/[^\p{L}\p{N}\s]/gu, " ")
      .replace(/\s+/g, " ")
      .trim();
  }
  function namesMatch(a, b) {
    const x = normalizeName(a), y = normalizeName(b);
    return x.length > 0 && x === y;
  }

  // ---- liveness (blink) ------------------------------------------------------
  // Eye Aspect Ratio over the 6 landmarks of one eye (Soukupova & Cech, 2016).
  // pts: six {x,y} in the order p1(outer corner), p2, p3, p4(inner corner), p5, p6.
  function dist(a, b) { return Math.hypot(a.x - b.x, a.y - b.y); }
  function eyeAspectRatio(pts) {
    if (!pts || pts.length !== 6) return NaN;
    const horiz = dist(pts[0], pts[3]);
    if (!(horiz > 0)) return NaN;
    return (dist(pts[1], pts[5]) + dist(pts[2], pts[4])) / (2 * horiz);
  }
  // 68-point landmarks: left eye 36-41, right eye 42-47. Returns mean EAR or NaN.
  function faceEar(points68) {
    if (!points68 || points68.length < 48) return NaN;
    const l = eyeAspectRatio(points68.slice(36, 42));
    const r = eyeAspectRatio(points68.slice(42, 48));
    if (!isFinite(l) || !isFinite(r)) return NaN;
    return (l + r) / 2;
  }

  function estimatePose(points68, box) {
    if (!points68 || points68.length < 48 || !box || !(box.height > 0)) return null;
    function center(points) {
      return points.reduce((sum, p) => ({ x: sum.x + p.x, y: sum.y + p.y }), { x: 0, y: 0 });
    }
    const left = center(points68.slice(36, 42));
    const right = center(points68.slice(42, 48));
    left.x /= 6; left.y /= 6;
    right.x /= 6; right.y /= 6;
    const span = Math.abs(right.x - left.x);
    if (!(span > 0)) return null;
    const eyeMidY = (left.y + right.y) / 2;
    const nose = points68[30];
    return {
      yaw: (nose.x - (left.x + right.x) / 2) / span,
      pitch: (nose.y - eyeMidY) / box.height,
    };
  }

  function poseMatches(pose, target) {
    if (!pose || !isFinite(pose.yaw) || !isFinite(pose.pitch)) return false;
    switch (target) {
      case "front":
        return Math.abs(pose.yaw) <= 0.08 && pose.pitch >= 0.2 && pose.pitch <= 0.38;
      case "left":
        return pose.yaw >= 0.12 && pose.yaw <= 0.5 &&
          pose.pitch >= 0.16 && pose.pitch <= 0.44;
      case "right":
        return pose.yaw <= -0.12 && pose.yaw >= -0.5 &&
          pose.pitch >= 0.16 && pose.pitch <= 0.44;
      case "up":
        return Math.abs(pose.yaw) <= 0.2 && pose.pitch <= 0.19;
      default:
        return false;
    }
  }

  async function captureGuidedPoses({
    detect,
    capture,
    onPose,
    onStatus,
    isPaused,
    wait = (ms) => new Promise((resolve) => setTimeout(resolve, ms)),
    now = Date.now,
    timeoutMs = 20000,
    stableFrames = 3,
  }) {
    if (typeof detect !== "function" || typeof capture !== "function") {
      throw new TypeError("Pose detection and capture callbacks are required.");
    }

    const samples = [];
    for (let index = 0; index < ENROLL_POSES.length; index++) {
      const target = ENROLL_POSES[index];
      onPose && onPose(target, index + 1, ENROLL_POSES.length);
      const startedAt = now();
      let stableCount = 0;
      let previous = null;
      let captured = false;

      while (now() - startedAt < timeoutMs) {
        if (isPaused && isPaused()) {
          stableCount = 0;
          previous = null;
          await wait(200);
          continue;
        }

        const candidate = await detect();
        if (!candidate || !candidate.frame || !candidate.box || !candidate.points) {
          stableCount = 0;
          previous = null;
          await wait(80);
          continue;
        }

        const verdict = assessFrame(
          [{ score: candidate.score, box: candidate.box }],
          candidate.frame,
          candidate.brightness
        );
        const pose = estimatePose(candidate.points, candidate.box);
        if (!verdict.ok || !poseMatches(pose, target)) {
          stableCount = 0;
          previous = null;
          onStatus && onStatus(target, index + 1, false);
          await wait(80);
          continue;
        }

        const consistent = previous &&
          iou(previous.box, candidate.box) >= LIMITS.stableIou &&
          Math.abs(previous.pose.yaw - pose.yaw) <= 0.08 &&
          Math.abs(previous.pose.pitch - pose.pitch) <= 0.08;
        stableCount = consistent ? stableCount + 1 : 1;
        previous = { box: candidate.box, pose };

        if (stableCount >= stableFrames) {
          const sample = await capture(target);
          if (
            sample &&
            typeof sample.image === "string" &&
            sample.image.length > 0 &&
            Array.isArray(sample.descriptor) &&
            sample.descriptor.length === 128 &&
            sample.descriptor.every((value) => Number.isFinite(value))
          ) {
            samples.push({ pose: target, image: sample.image, descriptor: sample.descriptor });
            onStatus && onStatus(target, index + 1, true);
            captured = true;
            break;
          }
          stableCount = 0;
          previous = null;
        }
        await wait(80);
      }

      if (!captured) {
        throw new Error(
          "Could not capture the " + target +
          " face angle. Follow the on-screen pose guide and try again."
        );
      }
    }

    return samples;
  }

  const LIVENESS = Object.freeze({
    minOpenFrames: 4,      // frames used to learn this person's open-eye EAR
    closeRatio: 0.74,      // eyes are "closed" below baseline * ratio
    reopenRatio: 0.88,     // ...and "open again" above baseline * ratio
    minBaseline: 0.16,     // reject degenerate landmark output
    maxBaseline: 0.50,
    maxClosedMs: 1500,     // eyes shut longer than this is not a natural blink
    requiredBlinks: 1,
  });

  // Feed it one EAR sample per frame. Pure state machine -> trivially unit-testable.
  function createBlinkDetector(opts) {
    const L = Object.assign({}, LIVENESS, opts || {});
    const open = [];       // EAR samples while eyes are open (baseline learning)
    let baseline = null;
    let closedSince = null;
    let blinks = 0;
    let frames = 0;
    let minEar = Infinity, maxEar = -Infinity;
    let rejectedLongClose = 0;

    function median(a) {
      const b = a.slice().sort((x, y) => x - y);
      return b[Math.floor(b.length / 2)];
    }

    function update(ear, tMs) {
      if (!isFinite(ear)) return { blinked: false, state: "no_eyes" };
      frames++;
      if (ear < minEar) minEar = ear;
      if (ear > maxEar) maxEar = ear;

      if (baseline === null) {
        open.push(ear);
        if (open.length >= L.minOpenFrames) {
          const b = median(open);
          if (b >= L.minBaseline && b <= L.maxBaseline) baseline = b;
          else open.shift(); // keep a sliding window until the landmarks look sane
        }
        return { blinked: false, state: "calibrating" };
      }

      if (closedSince === null) {
        if (ear < baseline * L.closeRatio) { closedSince = tMs; return { blinked: false, state: "closed" }; }
        // slowly follow lighting / pose drift while the eyes are clearly open
        if (ear > baseline * 0.95) baseline = baseline * 0.9 + ear * 0.1;
        return { blinked: false, state: "open" };
      }

      if (ear >= baseline * L.reopenRatio) {
        const closedFor = tMs - closedSince;
        closedSince = null;
        if (closedFor <= L.maxClosedMs) { blinks++; return { blinked: true, state: "open" }; }
        rejectedLongClose++;
        return { blinked: false, state: "open" };
      }
      return { blinked: false, state: "closed" };
    }

    function evidence(durationMs) {
      return {
        version: 1,
        challenge: "blink",
        passed: blinks >= L.requiredBlinks,
        blinks,
        frames,
        baseline_ear: baseline === null ? 0 : Number(baseline.toFixed(4)),
        min_ear: isFinite(minEar) ? Number(minEar.toFixed(4)) : 0,
        max_ear: isFinite(maxEar) ? Number(maxEar.toFixed(4)) : 0,
        duration_ms: Math.round(durationMs || 0),
      };
    }

    return { update, evidence, get blinks() { return blinks; }, get baseline() { return baseline; }, get rejectedLongClose() { return rejectedLongClose; } };
  }

  function descriptorDistance(a, b) {
    if (!a || !b || a.length !== b.length) return Infinity;
    let s = 0;
    for (let i = 0; i < a.length; i++) { const d = a[i] - b[i]; s += d * d; }
    return Math.sqrt(s);
  }

  return { MSG, LIMITS, LIVENESS, ENROLL_POSES, iou, assessFrame, normalizeName, namesMatch, eyeAspectRatio, faceEar, estimatePose, poseMatches, captureGuidedPoses, createBlinkDetector, descriptorDistance };
});
