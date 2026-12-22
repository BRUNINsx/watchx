/** Beatrix pose framing: every swap keeps her head (bust) or her floor (stage) in place. */
import { describe, expect, it } from "vitest";
import { BEATRIX, BUST_TOP, IDLE_ART, POSE_SCALE, STAGE_PUSH, placePose, type BeatrixPose } from "../src/ui/character/beatrix";

const POSES: BeatrixPose[] = ["idle", "ready", "fever", "miss", "victory"];
const eyeOf = (p: BeatrixPose, frame: "bust" | "stage") => {
  const b = placePose(p, frame);
  const a = BEATRIX[p];
  return [b.x + (a.eye[0] / a.w) * b.w, b.y + (a.eye[1] / a.h) * b.h];
};

describe("beatrix poses", () => {
  it("keep the eyes on the idle art's eye line in the gameplay bust", () => {
    const [ix, iy] = eyeOf("idle", "bust");
    for (const p of POSES) {
      const [x, y] = eyeOf(p, "bust");
      expect(Math.abs(x - ix)).toBeLessThan(0.5);
      expect(Math.abs(y - iy)).toBeLessThan(0.5);
    }
    expect(iy).toBeCloseTo(BEATRIX.idle.eye[1] + BUST_TOP, 6);
  });

  it("draw every pose at the sheet scale (head size matched), keeping the aspect ratio", () => {
    for (const p of POSES) {
      const b = placePose(p, "bust");
      const a = BEATRIX[p];
      const s = p === "idle" ? 1 : POSE_SCALE * (a.fit ?? 1);
      expect(b.w).toBeCloseTo(a.w * s, 6);
      expect(b.h / b.w).toBeCloseTo(a.h / a.w, 6);
    }
  });

  it("stand full-body poses on the idle floor and sink thigh-cut poses just below it (home stage)", () => {
    const floor = BEATRIX.idle.foot!;
    for (const p of POSES) {
      const a = BEATRIX[p];
      const b = placePose(p, "stage");
      if (p === "idle") {
        expect(b).toEqual({ x: 0, y: 0, w: IDLE_ART.w, h: IDLE_ART.h });
      } else if (a.foot !== undefined) {
        expect(b.y + (a.foot / a.h) * b.h).toBeCloseTo(floor, 6);
      } else {
        expect(b.w).toBeCloseTo(a.w * POSE_SCALE * STAGE_PUSH * (a.fit ?? 1), 6);
        expect(b.y + b.h).toBeGreaterThanOrEqual(IDLE_ART.h);
        expect(b.y + b.h).toBeLessThan(IDLE_ART.h * 1.05);
      }
    }
  });

  it("ship small alpha art (webp) for every pose", () => {
    for (const p of POSES) {
      expect(BEATRIX[p].url).toMatch(/\.webp/);
      expect(BEATRIX[p].w).toBeGreaterThan(400);
      expect(BEATRIX[p].h).toBeGreaterThan(700);
    }
  });
});
