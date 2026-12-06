#!/usr/bin/env python3
"""Tune Flutter web DEMO for fast boot + working camera iframe.

- Keep canvaskit/ on disk (needed for HtmlElementView / FaceCaptureWebView).
- Remove canvaskit/skwasm from flutter_service_worker.js RESOURCES so the SW
  does not precache ~19MB (runtime still fetches CanvasKit on demand).
- Patch flutter_bootstrap.js serviceWorker timeoutMillis to 1500ms.
- Drop leftover face models / face-api.js from assets (CDN lazy load).
"""
from __future__ import annotations

import re
import shutil
import sys
from pathlib import Path


def main() -> int:
    web = Path(sys.argv[1] if len(sys.argv) > 1 else "build/web").resolve()
    if not web.is_dir():
        print("missing", web, file=sys.stderr)
        return 1

    sw = web / "flutter_service_worker.js"
    if sw.exists():
        t = sw.read_text()

        def strip(m: re.Match[str]) -> str:
            key = m.group(1)
            # Do not precache heavy wasm; leave files on disk for runtime.
            if "canvaskit" in key or "skwasm" in key:
                return ""
            if "face_bridge/models/" in key or key.endswith("face-api.js"):
                return ""
            return m.group(0)

        t2 = re.sub(r'"([^"]+)":\s*"[a-f0-9]+",?\n?', strip, t)
        t2 = re.sub(r",\s*,", ",", t2)
        t2 = re.sub(r",\s*}", "}", t2)
        sw.write_text(t2)
        print("SW precache lean (canvaskit/models excluded); files kept on disk")

    boot = web / "flutter_bootstrap.js"
    if boot.exists():
        t = boot.read_text()
        if "timeoutMillis" not in t:
            t = t.replace(
                "serviceWorkerSettings: {",
                "serviceWorkerSettings: {\n    timeoutMillis: 1500,",
                1,
            )
            boot.write_text(t)
            print("patched SW timeoutMillis")
        else:
            print("bootstrap already has timeoutMillis")

    fb = web / "assets" / "assets" / "face_bridge"
    for name in ("models", "face-api.js"):
        p = fb / name
        if p.is_dir():
            shutil.rmtree(p)
            print("removed", p)
        elif p.exists():
            p.unlink()
            print("removed", p)

    ck = web / "canvaskit"
    print("canvaskit on disk:", ck.is_dir())
    print("web ready:", web)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
