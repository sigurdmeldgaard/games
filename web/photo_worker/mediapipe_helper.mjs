// Self-hosted, 100% offline-capable MediaPipe Vision helper for Prinsesse-malebog.
// Runs ImageSegmenter (selfie_multiclass_256x256), FaceLandmarker (478 landmarks),
// and PoseLandmarker Lite (33 keypoints + person mask) locally in the browser,
// auto-centering detected people with crown headroom and returning compact
// semantic masks + facial/pose anchors for the ndarray Wasm worker.

import {
  FilesetResolver,
  ImageSegmenter,
  FaceLandmarker,
  PoseLandmarker,
} from './mediapipe/vision_bundle.mjs';

const WASM_DIR = new URL('./mediapipe/wasm', import.meta.url).href;
const MODELS_DIR = new URL('./mediapipe/models/', import.meta.url).href;

let initPromise = null;

// Use CPU (XNNPACK Wasm SIMD) rather than WebGL2 GPU delegate so we never
// contend with Flutter Skwasm's WebGL2 context or stall on mobile shader
// compilation; for a single still photo, CPU SIMD runs in ~250-450 ms!
async function createTask(creator, baseModelPath, extraOpts) {
  try {
    return await creator({
      baseOptions: {
        modelAssetPath: baseModelPath,
        delegate: 'CPU',
      },
      runningMode: 'IMAGE',
      ...extraOpts,
    });
  } catch (err) {
    console.warn(`[mediapipe_helper] CPU init failed for ${baseModelPath}:`, err);
    return null;
  }
}

async function ensureModels() {
  if (!initPromise) {
    initPromise = (async () => {
      const vision = await FilesetResolver.forVisionTasks(WASM_DIR);
      // Initialize sequentially to keep peak mobile Wasm memory modest.
      const segmenter = await createTask(
        (opts) => ImageSegmenter.createFromOptions(vision, opts),
        `${MODELS_DIR}selfie_multiclass_256x256.tflite`,
        { outputCategoryMask: true, outputConfidenceMasks: false },
      );
      const faceLandmarker = await createTask(
        (opts) => FaceLandmarker.createFromOptions(vision, opts),
        `${MODELS_DIR}face_landmarker.task`,
        { numFaces: 1 },
      );
      const poseLandmarker = await createTask(
        (opts) => PoseLandmarker.createFromOptions(vision, opts),
        `${MODELS_DIR}pose_landmarker_lite.task`,
        { numPoses: 1, outputSegmentationMasks: true },
      );
      if (!segmenter) {
        initPromise = null;
      }
      return { segmenter, faceLandmarker, poseLandmarker };
    })().catch((err) => {
      console.warn('[mediapipe_helper] Init failed; falling back to general mode:', err);
      initPromise = null;
      return { segmenter: null, faceLandmarker: null, poseLandmarker: null };
    });
  }
  return initPromise;
}

async function decodeImageSource(file) {
  if (typeof createImageBitmap === 'function') {
    try {
      const bmp = await createImageBitmap(file);
      return {
        source: bmp,
        width: bmp.width,
        height: bmp.height,
        close: () => bmp.close(),
      };
    } catch (_) {
      // Fallback below
    }
  }
  const url = URL.createObjectURL(file);
  try {
    const img = new Image();
    await new Promise((resolve, reject) => {
      img.onload = resolve;
      img.onerror = reject;
      img.src = url;
    });
    return {
      source: img,
      width: img.naturalWidth,
      height: img.naturalHeight,
      close: () => URL.revokeObjectURL(url),
    };
  } catch (err) {
    URL.revokeObjectURL(url);
    throw err;
  }
}

const FACE_OVAL_INDICES = [
  10, 338, 297, 332, 284, 251, 389, 356, 454, 323, 361, 288,
  397, 365, 379, 378, 400, 377, 152, 148, 176, 149, 150, 136,
  172, 58, 132, 93, 234, 127, 162, 21, 54, 103, 67, 109,
];

const BROW_INDICES = [70, 63, 105, 66, 107, 336, 296, 334, 293, 300];

// Reinforces the 6-class semanticMask inside MediaPipe's exact 36-point
// FaceLandmarker oval so dark eyes, glasses, open mouths, or shadows never
// punch holes or disconnect the face region, while preserving forehead bangs
// and side hair curtains.
function reinforceFaceOvalInMask(semanticMask, lm, w, h) {
  if (!semanticMask || !lm || lm.length < 468) return;
  const ovalCanvas = document.createElement('canvas');
  ovalCanvas.width = w;
  ovalCanvas.height = h;
  const ctx = ovalCanvas.getContext('2d', { willReadFrequently: true });
  if (!ctx) return;

  let minX = w;
  let maxX = 0;
  ctx.fillStyle = '#ffffff';
  ctx.beginPath();
  let started = false;
  for (const idx of FACE_OVAL_INDICES) {
    const p = lm[idx];
    if (!p) continue;
    const px = p.x * w;
    const py = p.y * h;
    if (px < minX) minX = px;
    if (px > maxX) maxX = px;
    if (!started) {
      ctx.moveTo(px, py);
      started = true;
    } else {
      ctx.lineTo(px, py);
    }
  }
  if (!started) return;
  ctx.closePath();
  ctx.fill();

  let browY = h;
  for (const idx of BROW_INDICES) {
    const p = lm[idx];
    if (p) {
      const py = p.y * h;
      if (py < browY) browY = py;
    }
  }
  const faceW = Math.max(1, maxX - minX);
  const innerMinX = minX + faceW * 0.14;
  const innerMaxX = maxX - faceW * 0.14;

  const ovalData = ctx.getImageData(0, 0, w, h).data;
  for (let y = 0; y < h; y++) {
    const row = y * w;
    for (let x = 0; x < w; x++) {
      const idx = row + x;
      if (ovalData[idx * 4 + 3] < 128) continue;
      const cur = semanticMask[idx];
      if (cur !== 1) {
        semanticMask[idx] = 3;
      } else if (y > browY + 2 && x >= innerMinX && x <= innerMaxX) {
        // Interior eye/glasses/brow area below the brow line stays face-skin
        // so dark frames or eyebrows never split the face for flood fill.
        semanticMask[idx] = 3;
      }
    }
  }
}

function round4(v) {
  return Math.round(v * 10000) / 10000;
}

function extractCompactFace(lm) {
  if (!lm || lm.length < 468) return null;
  const pick = (indices) => {
    const out = [];
    for (const idx of indices) {
      const p = lm[idx];
      if (!p) continue;
      out.push(round4(p.x), round4(p.y));
    }
    return out;
  };
  const pt = (idx) => (lm[idx] ? [round4(lm[idx].x), round4(lm[idx].y)] : null);

  return {
    lBrow: pick([70, 63, 105, 66, 107]),
    rBrow: pick([336, 296, 334, 293, 300]),
    lEye: pick([33, 246, 161, 160, 159, 158, 157, 173, 133, 155, 154, 153, 145, 144, 163, 7]),
    rEye: pick([362, 398, 384, 385, 386, 387, 388, 466, 263, 249, 390, 373, 374, 380, 381, 382]),
    lIris: lm.length > 468 ? pt(468) : null,
    rIris: lm.length > 473 ? pt(473) : null,
    noseTip: pt(1),
    noseL: pt(98),
    noseR: pt(327),
    lCheek: pt(50),
    rCheek: pt(280),
    outerLips: pick([61, 185, 40, 39, 37, 0, 267, 269, 270, 409, 291, 375, 321, 405, 314, 17, 84, 181, 91, 146]),
    innerLips: pick([78, 95, 88, 178, 87, 14, 317, 402, 318, 324, 308]),
    foreheadTop: pt(10),
    templeL: pt(234),
    templeR: pt(454),
    eyeOuterL: pt(33),
    eyeOuterR: pt(263),
  };
}

function extractCompactPose(lm) {
  if (!lm || lm.length < 25) return null;
  const pt = (idx) => {
    const p = lm[idx];
    if (!p) return null;
    return [round4(p.x), round4(p.y), round4(p.visibility ?? 1.0)];
  };
  return {
    lShoulder: pt(11),
    rShoulder: pt(12),
    lElbow: pt(13),
    rElbow: pt(14),
    lWrist: pt(15),
    rWrist: pt(16),
    lHip: pt(23),
    rHip: pt(24),
  };
}

function resampleMaskNearest(src, sw, sh, dw, dh) {
  if (sw === dw && sh === dh) return new Uint8Array(src);
  const out = new Uint8Array(dw * dh);
  for (let y = 0; y < dh; y++) {
    const sy = Math.min(sh - 1, Math.floor((y * sh) / dh));
    const sRow = sy * sw;
    const dRow = y * dw;
    for (let x = 0; x < dw; x++) {
      const sx = Math.min(sw - 1, Math.floor((x * sw) / dw));
      out[dRow + x] = src[sRow + sx];
    }
  }
  return out;
}

export async function warmupMediaPipe() {
  const { segmenter } = await ensureModels();
  return Boolean(segmenter);
}

export async function analyzePhotoFile(file, targetSize = 360) {
  const decoded = await decodeImageSource(file);
  try {
    const { source, width: w0, height: h0 } = decoded;
    if (w0 <= 0 || h0 <= 0) return null;

    const { segmenter, faceLandmarker, poseLandmarker } = await ensureModels();

    const outCanvas = document.createElement('canvas');
    outCanvas.width = targetSize;
    outCanvas.height = targetSize;
    const outCtx = outCanvas.getContext('2d', { willReadFrequently: true });
    if (!outCtx) return null;

    let hasPerson = false;

    // Pass 1: Detect person bbox on a scaled preview canvas so we can
    // auto-center the person cleanly with headroom for a royal crown!
    if (segmenter) {
      try {
        const maxDim = 512;
        const scale = Math.min(1, maxDim / Math.max(w0, h0));
        const pw = Math.max(64, Math.round(w0 * scale));
        const ph = Math.max(64, Math.round(h0 * scale));
        const workCanvas = document.createElement('canvas');
        workCanvas.width = pw;
        workCanvas.height = ph;
        const workCtx = workCanvas.getContext('2d');
        workCtx.drawImage(source, 0, 0, pw, ph);

        const seg0 = segmenter.segment(workCanvas);
        const catMask = seg0.categoryMask;
        if (catMask) {
          const mw = catMask.width;
          const mh = catMask.height;
          const data = catMask.getAsUint8Array();
          let minX = mw;
          let maxX = -1;
          let minY = mh;
          let maxY = -1;
          let fgPixels = 0;
          for (let y = 0; y < mh; y++) {
            const row = y * mw;
            for (let x = 0; x < mw; x++) {
              if (data[row + x] > 0) {
                fgPixels++;
                if (x < minX) minX = x;
                if (x > maxX) maxX = x;
                if (y < minY) minY = y;
                if (y > maxY) maxY = y;
              }
            }
          }
          catMask.close?.();

          if (fgPixels >= mw * mh * 0.03 && maxX > minX && maxY > minY) {
            hasPerson = true;
            const pxMin = (minX / mw) * w0;
            const pxMax = (maxX / mw) * w0;
            const pyMin = (minY / mh) * h0;
            const pyMax = (maxY / mh) * h0;
            const personW = pxMax - pxMin;
            const personH = pyMax - pyMin;
            const personCx = (pxMin + pxMax) * 0.5;

            const side = Math.max(
              256,
              Math.min(Math.max(w0, h0) * 0.96, Math.max(personW * 1.65, personH * 0.80)),
            );
            const sx = personCx - side * 0.50;
            const sy = pyMin - side * 0.16;

            // Fill neutral pad if person stands near an edge, then draw centered crop.
            outCtx.fillStyle = '#282320';
            outCtx.fillRect(0, 0, targetSize, targetSize);
            const scaleToOut = targetSize / side;
            outCtx.drawImage(
              source,
              0,
              0,
              w0,
              h0,
              -sx * scaleToOut,
              -sy * scaleToOut,
              w0 * scaleToOut,
              h0 * scaleToOut,
            );
          }
        }
        seg0.close?.();
      } catch (err) {
        console.warn('[mediapipe_helper] Pass 1 segmentation failed:', err);
      }
    }

    if (!hasPerson) {
      // Standard top-biased square crop for non-person photos (pets, toys, etc.)
      const side = Math.min(w0, h0);
      const sx = (w0 - side) * 0.5;
      const sy = h0 > w0 ? (h0 - side) * 0.10 : (h0 - side) * 0.5;
      outCtx.drawImage(source, sx, sy, side, side, 0, 0, targetSize, targetSize);
    }

    const imageData = outCtx.getImageData(0, 0, targetSize, targetSize);
    const rgba = new Uint8Array(imageData.data);

    let semanticMask = null;
    let faceData = null;
    let poseData = null;

    // Pass 2: High-res semantic mask + pose sleeve repair + 478 face landmarks!
    if (hasPerson && segmenter) {
      try {
        const seg = segmenter.segment(outCanvas);
        if (seg.categoryMask) {
          semanticMask = resampleMaskNearest(
            seg.categoryMask.getAsUint8Array(),
            seg.categoryMask.width,
            seg.categoryMask.height,
            targetSize,
            targetSize,
          );
          seg.categoryMask.close?.();
        }
        seg.close?.();
      } catch (err) {
        console.warn('[mediapipe_helper] Pass 2 segmentation failed:', err);
      }

      // Compute chin Y from face-skin pixels (class 3) before pose sleeve repair.
      let chinY = Math.round(targetSize * 0.35);
      if (semanticMask) {
        let maxFaceY = -1;
        for (let y = 0; y < targetSize; y++) {
          const row = y * targetSize;
          for (let x = 0; x < targetSize; x++) {
            if (semanticMask[row + x] === 3 && y > maxFaceY) maxFaceY = y;
          }
        }
        if (maxFaceY > 0) chinY = maxFaceY;
      }

      if (poseLandmarker) {
        try {
          const pres = poseLandmarker.detect(outCanvas);
          if (pres.landmarks && pres.landmarks.length > 0) {
            poseData = extractCompactPose(pres.landmarks[0]);
          }
          // Repair shaded clothes/sleeves using PoseLandmarker's person mask!
          if (
            semanticMask &&
            pres.segmentationMasks &&
            pres.segmentationMasks.length > 0
          ) {
            const pMask = pres.segmentationMasks[0];
            const pw = pMask.width;
            const ph = pMask.height;
            const floats = pMask.getAsFloat32Array();
            for (let y = chinY; y < targetSize; y++) {
              const sy = Math.min(ph - 1, Math.floor((y * ph) / targetSize));
              const sRow = sy * pw;
              const dRow = y * targetSize;
              for (let x = 0; x < targetSize; x++) {
                if (semanticMask[dRow + x] !== 0) continue;
                const sx = Math.min(pw - 1, Math.floor((x * pw) / targetSize));
                if (floats[sRow + sx] > 0.53) {
                  semanticMask[dRow + x] = 4; // clothes
                }
              }
            }
          }
          pres.close?.();
        } catch (err) {
          console.warn('[mediapipe_helper] PoseLandmarker failed:', err);
        }
      }

      if (faceLandmarker) {
        try {
          const fres = faceLandmarker.detect(outCanvas);
          if (fres.faceLandmarks && fres.faceLandmarks.length > 0) {
            const lm = fres.faceLandmarks[0];
            faceData = extractCompactFace(lm);
            if (semanticMask) {
              reinforceFaceOvalInMask(semanticMask, lm, targetSize, targetSize);
            }
          }
        } catch (err) {
          console.warn('[mediapipe_helper] FaceLandmarker failed:', err);
        }
      }
    }

    const rawName = file.name || '';
    const cleanName = rawName.replace(/\.[^.]+$/, '').trim();

    return {
      rgba,
      width: targetSize,
      height: targetSize,
      semanticMask,
      faceDataJson: faceData ? JSON.stringify(faceData) : null,
      poseDataJson: poseData ? JSON.stringify(poseData) : null,
      hasPerson: Boolean(hasPerson && semanticMask),
      suggestedTitle:
        cleanName && cleanName.length <= 20 ? cleanName : null,
    };
  } finally {
    decoded.close();
  }
}

globalThis.__spillekassenPhotoAI = {
  warmupMediaPipe,
  analyzePhotoFile,
};
