import { useEffect, useRef } from 'react';

// The WatchX icon split into its parts (viewport 230, drawn with a -17/-6 offset), same as the Android intro.
const HEAD = 'M39 164 C36 139 49 90 62 65 C68 51 80 47 92 58 L124 90 C131 97 139 97 146 90 L180 56 C192 47 205 51 211 65 C224 99 231 140 229 165 C239 173 249 183 244 191 C240 198 226 197 217 197 C195 219 168 227 135 227 C101 227 73 219 51 198 C34 199 17 198 18 187 C19 179 27 171 39 164 Z M76 137 C86 125 99 121 111 126 C121 130 125 136 136 136 C148 136 154 128 165 126 C180 121 192 126 201 140 C211 155 214 172 203 186 C190 202 163 204 136 204 C108 204 84 201 72 188 C59 174 62 152 76 137 Z';
const EYE = 'M112 163 C112 176 107 184 100 184 C93 184 88 176 88 163 C88 150 93 142 100 142 C107 142 112 150 112 163 Z';
const PLAY = 'M158 146 C153 142 148 145 148 151 L148 176 C148 181 152 184 157 181 L174 169 C179 166 179 161 174 158 Z';
const STAR = 'M136 7 C134 25 131 29 116 32 C131 35 134 39 136 57 C138 39 141 35 156 32 C141 29 138 25 136 7 Z';
const STAR_C = [136, 32], HEAD_C = [135, 150], HEAD_BASE = [135, 212], EYE_C = [100, 163], PLAY_C = [162, 163];
const EXIT = 2050, END = 2650, X_LAND = 1560;
const BOX = 136, PAD = 92, CANVAS = BOX + 2 * PAD; // room around the icon for the halo
const PRIMARY = '156,116,255', LAV = '194,180,255';

const seg = (t, a, b) => Math.min(1, Math.max(0, (t - a) / (b - a)));
const outCubic = (x) => 1 - (1 - x) ** 3;
const inCubic = (x) => x * x * x;
const inOutCubic = (x) => (x < 0.5 ? 4 * x * x * x : 1 - (-2 * x + 2) ** 3 / 2);
const outBack = (x, s = 1.9) => (x <= 0 ? 0 : 1 + (s + 1) * (x - 1) ** 3 + s * (x - 1) ** 2);
const bell = (x) => Math.sin(Math.PI * x);

/**
 * Opening animation built from the app icon: the sparkle spins in and drips a drop that splashes
 * into the head, the eyes open (the play eye spins and pulses), "WatchX" rises letter by letter and
 * the screen opens through the play eye. Tap to skip.
 */
export default function Intro({ onDone }) {
  const root = useRef(), canvas = useRef(), stage = useRef(), glow = useRef(), letters = useRef([]);

  useEffect(() => {
    const c = canvas.current, g = c.getContext('2d');
    const dpr = Math.min(3, window.devicePixelRatio || 1);
    c.width = c.height = Math.round(CANVAS * dpr);
    const head = new Path2D(HEAD), eye = new Path2D(EYE), play = new Path2D(PLAY), star = new Path2D(STAR);
    let t0 = performance.now(), raf = 0, done = false, buzzed = false;
    let skipFrom = null; // { at, t, dur }

    const pivot = (p, fn) => { g.translate(p[0], p[1]); fn(); g.translate(-p[0], -p[1]); };
    const radial = (p, r, rgb, a) => {
      const gr = g.createRadialGradient(p[0], p[1], 0, p[0], p[1], r);
      gr.addColorStop(0, `rgba(${rgb},${a})`);
      gr.addColorStop(1, `rgba(${rgb},0)`);
      g.fillStyle = gr;
      g.beginPath(); g.arc(p[0], p[1], r, 0, Math.PI * 2); g.fill();
    };

    const draw = (t) => {
      const k = (BOX / 230) * dpr, o = PAD * dpr;
      g.setTransform(1, 0, 0, 1, 0, 0);
      g.clearRect(0, 0, c.width, c.height);
      g.setTransform(k, 0, 0, k, o - 17 * k, o - 6 * k);

      const halo = outCubic(seg(t, 500, 1300));
      if (halo > 0) radial(HEAD_C, 170, PRIMARY, 0.34 * halo);

      // 1. Sparkle spins in, twinkles at the end.
      const sIn = seg(t, 0, 460), tw = seg(t, 1650, 2050);
      if (sIn > 0) {
        radial(STAR_C, 60, LAV, 0.55 * bell(seg(t, 120, 620)));
        g.save();
        pivot(STAR_C, () => {
          g.rotate(((-150 * (1 - outCubic(sIn)) + 90 * outCubic(tw)) * Math.PI) / 180);
          const s = outBack(sIn) * (1 + 0.32 * bell(tw));
          g.scale(s, s);
        });
        g.fillStyle = `rgb(${LAV})`;
        g.fill(star);
        g.restore();
      }

      // 2. A drop falls from the sparkle and splashes where the head will be.
      const fall = seg(t, 300, 660), land = seg(t, 660, 760);
      if (fall > 0 && land < 1) {
        const y = 46 + (HEAD_C[1] - 46) * inCubic(fall), r = 7 + 6 * fall;
        const sx = 1 - 0.25 * fall * (1 - land) + 0.9 * land, sy = 1 + 0.5 * fall * (1 - land) - 0.6 * land;
        g.fillStyle = `rgba(${PRIMARY},${1 - land})`;
        g.beginPath(); g.ellipse(HEAD_C[0], y, r * sx, r * sy, 0, 0, Math.PI * 2); g.fill();
      }

      // 3. The splash opens into the head (circular reveal + squash and stretch).
      const rv = outCubic(seg(t, 650, 1150));
      if (rv > 0) {
        const b = seg(t, 650, 1350), q = bell(seg(t, 650, 820));
        const sy = 1 + 0.1 * bell(b) * (1 - b) - 0.06 * q, sx = 1 - 0.05 * bell(b) * (1 - b) + 0.05 * q;
        g.save();
        g.beginPath(); g.arc(HEAD_C[0], HEAD_C[1], 132 * rv, 0, Math.PI * 2); g.clip();
        pivot(HEAD_BASE, () => g.scale(sx, sy));
        g.fillStyle = `rgb(${PRIMARY})`;
        g.fill(head, 'evenodd');
        g.restore();
        const sp = seg(t, 660, 1150);
        if (sp > 0.001 && sp < 0.999) {
          g.strokeStyle = `rgba(${LAV},${0.45 * (1 - sp)})`;
          g.lineWidth = 5 * (1 - sp) + 1;
          g.beginPath(); g.arc(HEAD_C[0], HEAD_C[1], 132 * outCubic(sp) + 8, 0, Math.PI * 2); g.stroke();
        }
      }

      // 4. Left eye opens, then blinks.
      const e = seg(t, 980, 1300);
      if (e > 0) {
        const blink = 1 - 0.92 * bell(seg(t, 1760, 1940));
        g.save();
        pivot(EYE_C, () => g.scale(0.6 + 0.4 * outBack(e), Math.max(0.001, outBack(e, 2.4) * blink)));
        g.fillStyle = `rgb(${PRIMARY})`;
        g.fill(eye);
        g.restore();
      }

      // 5. The play eye spins in and "presses play": rings pulse out of it.
      const p = seg(t, 1080, 1440);
      if (p > 0) {
        g.save();
        pivot(PLAY_C, () => {
          g.rotate((-140 * (1 - outCubic(p)) * Math.PI) / 180);
          const s = Math.max(0.001, outBack(p, 2.2) * (1 - 0.12 * bell(seg(t, 1420, 1580))));
          g.scale(s, s);
        });
        g.fillStyle = `rgb(${PRIMARY})`;
        g.fill(play);
        g.restore();
      }
      for (let i = 0; i < 2; i++) {
        const rg = seg(t, 1420 + i * 170, 1980 + i * 170);
        if (rg > 0.001 && rg < 0.999) {
          g.strokeStyle = `rgba(${LAV},${0.7 * (1 - rg)})`;
          g.lineWidth = 5 * (1 - rg) + 1.2;
          g.beginPath(); g.arc(PLAY_C[0], PLAY_C[1], 16 + 78 * outCubic(rg), 0, Math.PI * 2); g.stroke();
        }
      }

      // Word.
      letters.current.forEach((el, i) => {
        if (!el) return;
        const isX = i === 5;
        const start = isX ? 1330 : 1120 + i * 55;
        const q = seg(t, start, start + (isX ? 260 : 420));
        el.style.opacity = outCubic(q);
        if (isX) {
          const s = 2.4 - 1.4 * outBack(q, 1.4);
          el.style.transform = `scale(${s}) rotate(${-24 * (1 - outCubic(q))}deg)`;
          const gl = bell(seg(t, X_LAND - 40, X_LAND + 520));
          el.style.textShadow = gl > 0 ? `0 0 ${19 * gl}px rgba(${PRIMARY},${gl})` : 'none';
        } else {
          el.style.transform = `translateY(${26 * (1 - outBack(q, 1.6))}px) scale(${1.15 - 0.15 * outCubic(q)}, ${0.35 + 0.65 * outBack(q, 2.2)})`;
        }
      });

      glow.current.style.opacity = outCubic(seg(t, 200, 1300));
      const exit = inOutCubic(seg(t, EXIT, END));
      const s = 1 + 0.18 * exit;
      stage.current.style.transform = `scale(${s})`;
      stage.current.style.opacity = 1 - seg(t, EXIT + 80, END - 120);
      if (exit > 0) {
        const rc = c.getBoundingClientRect(), kk = BOX / 230;
        const hx = rc.left + PAD + (PLAY_C[0] - 17) * kk, hy = rc.top + PAD + (PLAY_C[1] - 6) * kk;
        const far = Math.hypot(window.innerWidth, window.innerHeight) * exit;
        const m = `radial-gradient(circle at ${hx}px ${hy}px, transparent ${far}px, #000 ${far + 1}px)`;
        root.current.style.webkitMaskImage = m;
        root.current.style.maskImage = m;
      }
      if (!buzzed && t >= X_LAND) { buzzed = true; try { navigator.vibrate?.(8); } catch {} }
    };

    const frame = (now) => {
      let t = now - t0;
      if (skipFrom) t = skipFrom.t + (END - skipFrom.t) * Math.min(1, (now - skipFrom.at) / skipFrom.dur);
      draw(Math.min(END, t));
      if (t >= END) { if (!done) { done = true; onDone(); } return; }
      raf = requestAnimationFrame(frame);
    };
    raf = requestAnimationFrame(frame);
    const skip = () => {
      const t = performance.now() - t0;
      if (skipFrom || t >= EXIT) return;
      skipFrom = { at: performance.now(), t, dur: Math.max(260, (END - t) * 0.3) };
    };
    root.current.addEventListener('pointerdown', skip);
    const el = root.current;
    return () => { cancelAnimationFrame(raf); el?.removeEventListener('pointerdown', skip); };
  }, []);

  return (
    <div className="intro" ref={root} aria-hidden="true">
      <div className="glow" ref={glow} />
      <div className="stage" ref={stage}>
        <canvas ref={canvas} />
        <div className="word">
          {'WatchX'.split('').map((ch, i) => (
            <span key={i} ref={(el) => (letters.current[i] = el)} className={i === 5 ? 'x' : ''} style={{ opacity: 0 }}>{ch}</span>
          ))}
        </div>
      </div>
    </div>
  );
}
