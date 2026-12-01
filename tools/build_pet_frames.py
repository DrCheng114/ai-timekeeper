#!/usr/bin/env python3
"""把 AI 视频模型生成的桌宠动作 MP4 转成透明 PNG 帧序列。

动作内容完全来自视频模型，本脚本只做工程后处理：
  均匀抽帧 -> 去白底(flood-fill, 保留角色服装内部白色) -> 全片段统一裁切框
  -> 统一尺寸 -> 写 RGBA PNG。

统一裁切框是关键：若每帧各自裁到内容边界，播放时角色会上下左右抖动，
看起来就是「生硬」。这里取所有帧非透明像素的**并集**作为公共框。

用法:
  python tools/build_pet_frames.py <input.mp4> <output_dir> [--frames 24]
         [--height 400] [--skip 2] [--preview <preview.png>]

依赖: numpy, opencv-python-headless, Pillow (仅本地构建用，不进项目依赖)
"""
from __future__ import annotations

import argparse
import os
import sys
from collections import deque

import cv2
import numpy as np
from PIL import Image

# 近白判定：压缩后的白底不会是纯 255，留一点容差；同时要求三通道接近，
# 避免把角色身上的淡紫/淡蓝浅色误判成背景。
WHITE_MIN = 230
WHITE_SPREAD = 24


def _near_white(rgb: np.ndarray) -> np.ndarray:
    lo = rgb.min(axis=2).astype(np.int16)
    hi = rgb.max(axis=2).astype(np.int16)
    return (lo >= WHITE_MIN) & ((hi - lo) <= WHITE_SPREAD)


def _background_mask(rgb: np.ndarray) -> np.ndarray:
    """从四条边界做 BFS，只吞掉与画面外连通的近白区域。

    角色内部的白裙/白袜/高光不与边界连通，会完整保留。
    """
    h, w = rgb.shape[:2]
    white = _near_white(rgb)
    bg = np.zeros((h, w), dtype=bool)
    q: deque[tuple[int, int]] = deque()

    def seed(x: int, y: int) -> None:
        if white[y, x] and not bg[y, x]:
            bg[y, x] = True
            q.append((x, y))

    for x in range(w):
        seed(x, 0)
        seed(x, h - 1)
    for y in range(h):
        seed(0, y)
        seed(w - 1, y)

    while q:
        x, y = q.popleft()
        if x > 0:
            seed(x - 1, y)
        if x + 1 < w:
            seed(x + 1, y)
        if y > 0:
            seed(x, y - 1)
        if y + 1 < h:
            seed(x, y + 1)
    return bg


def _rgba_for(rgb: np.ndarray) -> np.ndarray:
    """去白底 + 边缘软过渡，避免硬锯齿与白边光晕。"""
    bg = _background_mask(rgb)
    alpha = np.where(bg, 0, 255).astype(np.uint8)
    # 只对背景/前景交界处做 1px 级羽化，不模糊角色内部。
    edge = cv2.morphologyEx(
        bg.astype(np.uint8), cv2.MORPH_GRADIENT, np.ones((3, 3), np.uint8)
    ).astype(bool)
    blurred = cv2.GaussianBlur(alpha.astype(np.float32), (0, 0), 0.9)
    alpha[edge] = np.clip(blurred[edge], 0, 255).astype(np.uint8)

    # 去白溢色：半透明边缘像素的颜色是被白底混过的，用最近的不透明像素
    # 颜色覆盖，避免桌宠深色背景下出现一圈白边。
    solid = (alpha >= 250).astype(np.uint8)
    dist, labels = cv2.distanceTransformWithLabels(
        (1 - solid).astype(np.uint8), cv2.DIST_L2, 3, labelType=cv2.DIST_LABEL_PIXEL
    )
    # labels 指向最近的前景连通块；用 cv2.inpaint 太重，这里做简单的最近邻外推。
    out = rgb.copy()
    soft = (alpha > 0) & (alpha < 250)
    if soft.any() and solid.any():
        # 用 3x3 邻域里 alpha 最高像素的颜色做近似外推，足够消除白边。
        padded = np.pad(rgb, ((1, 1), (1, 1), (0, 0)), mode="edge")
        padded_a = np.pad(solid, ((1, 1), (1, 1)), mode="edge")
        ys, xs = np.where(soft)
        for y, x in zip(ys, xs):
            block_a = padded_a[y : y + 3, x : x + 3]
            if not block_a.any():
                continue
            block = padded[y : y + 3, x : x + 3]
            # 取邻域内不透明像素的中位色
            colors = block[block_a > 0]
            out[y, x] = np.median(colors, axis=0).astype(np.uint8)
    return np.dstack((out, alpha))


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("input")
    ap.add_argument("output_dir")
    ap.add_argument("--frames", type=int, default=24)
    ap.add_argument("--height", type=int, default=400)
    ap.add_argument("--skip", type=int, default=2, help="首尾各跳过几帧(淡入/收尾)")
    ap.add_argument("--preview", default="")
    args = ap.parse_args()

    cap = cv2.VideoCapture(args.input)
    if not cap.isOpened():
        print("[失败] 无法打开视频", args.input, file=sys.stderr)
        return 1
    raw: list[np.ndarray] = []
    while True:
        ok, bgr = cap.read()
        if not ok:
            break
        raw.append(cv2.cvtColor(bgr, cv2.COLOR_BGR2RGB))
    cap.release()
    total = len(raw)
    if total < args.frames + args.skip * 2:
        print(f"[失败] 只有 {total} 帧，不够抽 {args.frames} 帧", file=sys.stderr)
        return 1

    start, end = args.skip, total - args.skip
    picks = np.linspace(start, end - 1, args.frames).round().astype(int)
    frames = [_rgba_for(raw[i]) for i in picks]

    # 公共裁切框：所有帧非透明像素的并集，保证播放时角色不位移。
    masks = [f[:, :, 3] > 24 for f in frames]
    union = np.logical_or.reduce(masks)
    ys, xs = np.where(union)
    if len(xs) == 0:
        print("[失败] 去背后没有任何可见像素，检查白底阈值", file=sys.stderr)
        return 1
    x0, x1 = int(xs.min()), int(xs.max()) + 1
    y0, y1 = int(ys.min()), int(ys.max()) + 1
    pad = 8
    x0, y0 = max(0, x0 - pad), max(0, y0 - pad)
    x1, y1 = min(frames[0].shape[1], x1 + pad), min(frames[0].shape[0], y1 + pad)

    scale = args.height / (y1 - y0)
    out_w = max(1, round((x1 - x0) * scale))
    size = (out_w, args.height)

    os.makedirs(args.output_dir, exist_ok=True)
    for i, f in enumerate(frames):
        crop = f[y0:y1, x0:x1]
        rgba = cv2.resize(crop, size, interpolation=cv2.INTER_AREA)
        Image.fromarray(rgba, "RGBA").save(
            os.path.join(args.output_dir, f"f_{i:03d}.png"), optimize=True
        )

    total_bytes = sum(
        os.path.getsize(os.path.join(args.output_dir, f"f_{i:03d}.png"))
        for i in range(len(frames))
    )
    print(
        f"[完成] {len(frames)} 帧 / 公共框 ({x0},{y0})-({x1},{y1}) / "
        f"输出 {size[0]}x{size[1]} / 合计 {total_bytes / 1024:.0f} KiB / {args.output_dir}"
    )

    if args.preview:
        # 6 张等距帧拼成一行，方便肉眼检查动作连贯性与去背质量。
        idxs = np.linspace(0, len(frames) - 1, 6).round().astype(int)
        thumbs = []
        for i in idxs:
            crop = frames[i][y0:y1, x0:x1]
            small = cv2.resize(crop, (out_w // 2, args.height // 2),
                               interpolation=cv2.INTER_AREA)
            # 深灰棋盘底，白边一眼可见
            bg = np.full_like(small[:, :, :3], 60)
            a = small[:, :, 3:4].astype(np.float32) / 255.0
            comp = (small[:, :, :3] * a + bg * (1 - a)).astype(np.uint8)
            thumbs.append(comp)
        grid = np.hstack(thumbs)
        Image.fromarray(grid, "RGB").save(args.preview)
        print(f"[预览] {args.preview}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
