/**
 * Cover/brand art page (dev only). Renders a scene with the real renderer into
 * the square/wide canvas at a fixed moment, then the HTML typography overlay is
 * captured by tools/covers/make-covers.mjs.
 *   cover.html?art=yozakura-signal | hyperlane-2099 | hoshizora-orbit | splash
 *   wave 3: mirage-boss-rush | akatsuki-drive | prism-diva | aurora-bloom | mare-dourada | horizon-crown
 */
import { createRenderer } from "../../src/render/index";

interface Art {
  scene: string;
  /** optional scene accent tint (uAccent), CSS hex */
  accent?: string;
  t: number;
  beat: number;
  par: [number, number];
  html: string;
  w: number;
  h: number;
}

const ARTS: Record<string, Art> = {
  "yozakura-signal": {
    scene: "neon-city",
    t: 31.4,
    beat: 0.02,
    par: [0.6, 0.2],
    w: 1024,
    h: 1024,
    html: `
      <div class="frame"></div>
      <div class="jp-vert">夜桜シグナル</div>
      <div class="block bl">
        <div class="kicker">NOTEX SOUND LAB · 128 BPM</div>
        <div class="title t-sakura">YOZAKURA<br/>SIGNAL</div>
      </div>`,
  },
  "hyperlane-2099": {
    scene: "cyber-grid",
    t: 12.2,
    beat: 0.01,
    par: [0, 0],
    w: 1024,
    h: 1024,
    html: `
      <div class="frame cyan"></div>
      <div class="block top-c">
        <div class="kicker c">NOTEX SOUND LAB · 150 BPM</div>
      </div>
      <div class="block bottom-c">
        <div class="title t-cyber">HYPERLANE</div>
        <div class="num">2099</div>
      </div>`,
  },
  "hoshizora-orbit": {
    scene: "cosmos",
    t: 44.0,
    beat: 0.05,
    par: [-0.4, 0.3],
    w: 1024,
    h: 1024,
    html: `
      <div class="frame violet"></div>
      <svg class="orbit" viewBox="0 0 1024 1024"><ellipse cx="560" cy="430" rx="400" ry="120" transform="rotate(-14 560 430)" /></svg>
      <div class="block tr">
        <div class="kicker r">NOTEX SOUND LAB · 100 BPM</div>
        <div class="title t-cosmos">HOSHIZORA<br/>ORBIT</div>
        <div class="jp">星空オービット</div>
      </div>`,
  },
  "mirage-boss-rush": {
    scene: "sahara-dusk",
    accent: "#FF8A3C",
    t: 18.0,
    beat: 0.02,
    par: [0.2, 0.1],
    w: 1024,
    h: 1024,
    html: `
      <div class="frame amber"></div>
      <div class="pixels"></div>
      <div class="block top-c">
        <div class="kicker">NOTEX SOUND LAB · 175 BPM</div>
        <div class="sub-title t-mirage-s">MIRAGE</div>
      </div>
      <div class="block bottom-c">
        <div class="title t-mirage">BOSS<br/>RUSH</div>
      </div>`,
  },
  "akatsuki-drive": {
    scene: "fuji-dawn",
    accent: "#FF5A4F",
    t: 22.0,
    beat: 0.02,
    par: [-0.3, 0.15],
    w: 1024,
    h: 1024,
    html: `
      <div class="frame red"></div>
      <div class="jp-vert red">暁ドライブ</div>
      <div class="block bl">
        <div class="kicker">NOTEX SOUND LAB · 180 BPM</div>
        <div class="title t-akatsuki">AKATSUKI<br/>DRIVE</div>
      </div>`,
  },
  "prism-diva": {
    scene: "aegean-coast",
    accent: "#3CE0FF",
    t: 14.0,
    beat: 0.03,
    par: [0.3, 0.2],
    w: 1024,
    h: 1024,
    html: `
      <div class="frame prism"></div>
      <div class="block tr">
        <div class="kicker r">NOTEX SOUND LAB · 150 BPM</div>
        <div class="title t-prism">PRISM<br/>DIVA</div>
        <div class="jp pink">プリズムディーヴァ</div>
      </div>`,
  },
  "aurora-bloom": {
    scene: "aurora-fjord",
    accent: "#5CFFB8",
    t: 30.0,
    beat: 0.04,
    par: [0, 0.1],
    w: 1024,
    h: 1024,
    html: `
      <div class="frame mint"></div>
      <div class="block top-c">
        <div class="kicker">NOTEX SOUND LAB · 140 BPM</div>
        <div class="title t-aurora">AURORA</div>
        <div class="num outline-violet">BLOOM</div>
      </div>`,
  },
  "mare-dourada": {
    scene: "rio-bay",
    accent: "#FFC93C",
    t: 16.0,
    beat: 0.02,
    par: [-0.2, 0.1],
    w: 1024,
    h: 1024,
    html: `
      <div class="frame gold"></div>
      <div class="block bl">
        <div class="kicker">NOTEX SOUND LAB · 128 BPM</div>
        <div class="title t-mare">MARÉ<br/>DOURADA</div>
      </div>`,
  },
  "horizon-crown": {
    scene: "savanna-sunset",
    accent: "#FFB13C",
    t: 20.0,
    beat: 0.02,
    par: [0, 0.05],
    w: 1024,
    h: 1024,
    html: `
      <div class="frame sun"></div>
      <svg class="crown" viewBox="0 0 200 110"><path d="M12 98 L24 30 L64 66 L100 12 L136 66 L176 30 L188 98 Z" /></svg>
      <div class="block bottom-c">
        <div class="kicker">NOTEX SOUND LAB · 140 BPM</div>
        <div class="title t-crown">HORIZON<br/>CROWN</div>
      </div>`,
  },
  splash: {
    scene: "aurora-peaks",
    t: 26.0,
    beat: 0.1,
    par: [0, 0],
    w: 1920,
    h: 1080,
    html: `
      <div class="splash">
        <div class="logo" id="logo-slot"></div>
        <div class="tag">Toque no ritmo da luz</div>
      </div>`,
  },
};

const q = new URLSearchParams(location.search);
const art = ARTS[q.get("art") ?? "yozakura-signal"];
document.documentElement.style.setProperty("--w", art.w + "px");
document.documentElement.style.setProperty("--h", art.h + "px");
document.getElementById("overlay")!.innerHTML = art.html;
const canvas = document.getElementById("stage") as HTMLCanvasElement;
const r = createRenderer(canvas);
r.setQuality({ quality: "ultra", renderScale: 1, particles: "high", reduceEffects: false, reduceFlashing: false });
r.setScene(art.scene, { fadeMs: 0 });
if (art.accent) {
  const h = art.accent.replace("#", "");
  r.setAccent?.([parseInt(h.slice(0, 2), 16) / 255, parseInt(h.slice(2, 4), 16) / 255, parseInt(h.slice(4, 6), 16) / 255], 0);
}
let n = 0;
function loop() {
  r.frame(16, { timeSec: art.t, beat: art.beat, bpm: 120, energy: 0.8, intensity: 1, parallax: art.par, flash: 0 });
  if (++n === 30) {
    document.fonts.ready.then(() => ((window as unknown as { __ready: boolean }).__ready = true));
  }
  requestAnimationFrame(loop);
}
requestAnimationFrame(loop);
