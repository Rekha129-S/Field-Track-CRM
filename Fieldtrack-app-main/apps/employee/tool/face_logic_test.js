// Run: node apps/employee/tool/face_logic_test.js
const assert = require("assert");
const L = require("../assets/face_bridge/face_logic.js");

function run(seq, dt = 90) {
  const d = L.createBlinkDetector();
  let t = 0;
  for (const e of seq) { d.update(e, t); t += dt; }
  return d.evidence(t);
}

// EAR of a wide-open vs closed eye
const open = [{x:0,y:0},{x:3,y:-3},{x:7,y:-3},{x:10,y:0},{x:7,y:3},{x:3,y:3}];
const shut = [{x:0,y:0},{x:3,y:-.5},{x:7,y:-.5},{x:10,y:0},{x:7,y:.5},{x:3,y:.5}];
assert(L.eyeAspectRatio(open) > 0.5 && L.eyeAspectRatio(shut) < 0.12, "EAR open/closed");

assert.strictEqual(run([.30,.31,.30,.29,.30,.30,.12,.30,.30]).passed, true, "real blink passes");
assert.strictEqual(run([.30,.31,.30,.29,.30,.30,.30,.31,.30,.30]).passed, false, "static photo fails");
assert.strictEqual(run([.30,.31,.30,.29,.30,.26,.30,.29,.30,.28,.30]).passed, false, "landmark jitter is not a blink");
assert.strictEqual(run([.30,.31,.30,.29,.30, ...Array(24).fill(.10), .30,.30]).passed, false, "eyes shut >1.5s is not a blink");
assert.strictEqual(run([NaN, NaN, NaN]).passed, false, "no eyes -> fail");

const ev = run([.30,.31,.30,.29,.30,.30,.12,.30,.30]);
assert(ev.min_ear < ev.max_ear * 0.8 && ev.baseline_ear >= 0.16 && ev.version === 1);
assert(L.descriptorDistance([0,0],[3,4]) === 5);

function posePoints(noseX, noseY) {
  const points = Array.from({ length: 68 }, () => ({ x: 50, y: 50 }));
  for (let i = 36; i <= 41; i++) points[i] = { x: 40, y: 40 };
  for (let i = 42; i <= 47; i++) points[i] = { x: 60, y: 40 };
  points[30] = { x: noseX, y: noseY };
  return points;
}
const box = { x: 0, y: 0, width: 100, height: 100 };
assert(L.poseMatches(L.estimatePose(posePoints(50, 70), box), "front"), "front pose passes");
assert(L.poseMatches(L.estimatePose(posePoints(53, 70), box), "left"), "left pose passes");
assert(L.poseMatches(L.estimatePose(posePoints(47, 70), box), "right"), "right pose passes");
assert(L.poseMatches(L.estimatePose(posePoints(50, 58), box), "up"), "up pose passes");
assert.strictEqual(L.poseMatches(L.estimatePose(posePoints(53, 70), box), "front"), false,
  "turned face is not accepted as front");
assert.strictEqual(L.poseMatches({ yaw: 0.2, pitch: 0.1 }, "left"), false,
  "tilted-up face is not accepted as left pose");
assert.strictEqual(L.poseMatches({ yaw: 0.6, pitch: 0.3 }, "left"), false,
  "excessive yaw is not accepted as left pose");

function enrollmentCandidate(target) {
  const angles = {
    front: [50, 70],
    left: [53, 70],
    right: [47, 70],
    up: [50, 58],
  };
  const [noseX, noseY] = angles[target];
  return {
    score: 0.95,
    box: { x: 200, y: 200, width: 100, height: 100 },
    frame: { width: 500, height: 500 },
    brightness: 100,
    points: posePoints(noseX, noseY),
  };
}

async function testGuidedEnrollment() {
  let now = 0;
  let activePose;
  const samples = await L.captureGuidedPoses({
    detect: async () => enrollmentCandidate(activePose),
    capture: async (pose) => ({
      image: "image-" + pose,
      descriptor: Array(128).fill(0.01),
    }),
    onPose: (pose) => { activePose = pose; },
    wait: async (ms) => { now += ms; },
    now: () => now,
  });
  assert.deepStrictEqual(samples.map((sample) => sample.pose), [
    "front", "left", "right", "up",
  ], "four ordered face poses are captured");
  assert.deepStrictEqual(samples.map((sample) => sample.image), [
    "image-front", "image-left", "image-right", "image-up",
  ]);
  assert(samples.every((sample) => sample.descriptor.length === 128));

  now = 0;
  const captured = [];
  await assert.rejects(
    L.captureGuidedPoses({
      detect: async () => enrollmentCandidate(
        activePose === "up" ? "front" : activePose
      ),
      capture: async (pose) => {
        captured.push(pose);
        return { image: "image-" + pose, descriptor: Array(128).fill(0.01) };
      },
      onPose: (pose) => { activePose = pose; },
      wait: async (ms) => { now += ms; },
      now: () => now,
      timeoutMs: 240,
    }),
    /Could not capture the up face angle/,
    "registration rejects a missing pose instead of returning partial samples"
  );
  assert.deepStrictEqual(captured, ["front", "left", "right"]);
}

testGuidedEnrollment().then(() => {
  console.log("face_logic liveness and guided enrollment tests passed");
}).catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
