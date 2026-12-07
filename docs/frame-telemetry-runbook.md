# Frame telemetry runbook — `--profile` + DevTools/Perfetto

P6 (X-M6) made frame measurement a first-class feature of the app. This
runbook is the Glenn-side procedure: the device `--profile` run itself is
not runnable from this VM, so these steps are what to do on the Moto G
(or any Android device) to get a before/after number for P3/P4/P5/P7/P13/P24.

## What the app now does on its own

- `lib/core/frame_telemetry.dart` — `FrameTelemetry` collects per-frame UI
  vs Raster durations via `WidgetsBinding.instance.addTimingsCallback`,
  counts dropped frames against a 16.6 ms budget, and logs over-budget
  frames with the corrected one-line `dev.log` form:
  `JANK ui=12.3ms raster=21.4ms` (the book's Pack 4 §2 snippet breaks the
  string literal across two lines — Dart syntax error; the notes' §21b form
  is the correct one).
- Attached from `main.dart` in **debug/profile builds only**; release pays
  nothing. A debug-only overlay (top-right, pointer-transparent) shows
  live frames / dropped % / UI and Raster averages and worsts.
- `main.dart` also caps the image cache at **50 MiB**
  (`imageCache.maximumSizeBytes = 50 * 1024 * 1024`). This is the app's
  single cap — P21 also touches it; reconcile to one value at rebase.
- Dev-only export: `FrameTelemetry.instance.exportJson()` returns the
  aggregate snapshot plus the recent jank frames as JSON. Nothing in the
  app ships or uploads it; call it from a debug session or DevTools
  evaluation. `FrameTelemetry.instance.debugDump()` writes the same JSON to
  the developer log (DevTools → Logging).

## 1. Run in `--profile` (never debug — JIT + asserts add ~10x overhead)

```bash
flutter run --profile
```

Physical hardware, not the emulator. The emulator's GPU path does not
represent the Moto G.

## 2. Read the two bars per frame (DevTools → Performance)

- **UI bar (Dart build/layout)** — high (>8 ms): heavy `build()`, JSON
  parse on the UI isolate. Fix: `const`, split widgets, `Isolate.run()`.
- **Raster bar (Impeller GPU)** — high (>8 ms): GPU overdraw, `Opacity` /
  `saveLayer`, `BackdropFilter` in lists. Fix: paint alpha into the layer
  (what P3 did), avoid `saveLayer` in hot paths.

A frame is **dropped** when UI + Raster exceeds 16.6 ms (one 60 Hz
vsync). The in-app overlay counts exactly that; DevTools shows the same
frames as red bars in the timeline.

## 3. Capture a Perfetto trace for a before/after comparison

1. In DevTools → Performance, start recording.
2. Drive the exact interaction under test for ~30 s:
   - P3: dashboard path tab with Ken Burns running, then constellation.
   - P4: drag-rotate the 3D constellation; drag the wellness wheel;
     play a pet trial (pops + lunge).
3. Stop recording → **Export** → save the `.json` / Perfetto trace.
4. Compare: dropped-frame count, worst UI, worst Raster, before vs after
   the fix, on the same device, same build flavour.

## 4. Reading the in-app numbers

- Overlay (debug builds): `frames N · dropped M (x.x%)`, `ui avg/worst`,
  `raster avg/worst`. A healthy scroll/drag session stays under ~1%
  dropped with worsts under 16.6 ms.
- The overlay border turns error-coloured as soon as any frame drops, so
  a glance during a drag tells you whether the path under test janks.
- For a number to paste into a PR: run the interaction, then evaluate
  `FrameTelemetry.instance.exportJson()` in the DevTools console (debug
  session) or call `FrameTelemetry.instance.debugDump()` from a temporary
  debug hook and read DevTools → Logging.

## 5. What to record for a perf PR

- Device + build flavour (`--profile`, physical device).
- Interaction driven (screen + gesture, duration).
- Before/after: frames, dropped %, avg/worst UI, avg/worst Raster — from
  the export JSON, not from eyeballing the timeline.
- Perfetto trace file name, if captured.

## 6. Known limits

- Timings are UI-isolate observations; a frame that stalls in the engine
  or GPU driver shows up as Raster time, not as a missing frame.
- The overlay itself costs a rebuild per timings batch (cheap text, 10 sp,
  pointer-transparent) — it is debug-only and never ships.
- `--trace-skia` is legacy and intentionally absent; Perfetto is current.
  `--enable-impeller` is a no-op (Impeller is default on Android API 29+
  Vulkan); do not add either flag.
