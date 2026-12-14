<!doctype html>
<html lang="pt-BR">
  <head>
    <meta charset="UTF-8" />
    <meta name="viewport" content="width=1920, height=1080" />
    <script src="assets/gsap.min.js"></script>
    <style>
      @font-face { font-family: "Manrope"; src: url("assets/fonts/manrope.ttf") format("truetype"); font-weight: 200 800; }
      :root { --ground: #07060a; --ink: #f5f2ff; --violet: #9c74ff; --lilac: #c2b4ff; --pink: #f0b6c6; }
      * { margin: 0; padding: 0; box-sizing: border-box; }
      html, body { width: 1920px; height: 1080px; overflow: hidden; background: var(--ground); }
      #root { position: relative; width: 1920px; height: 1080px; overflow: hidden; font-family: "Manrope", sans-serif; color: var(--ink); background: var(--ground); }
      .layer { position: absolute; inset: 0; pointer-events: none; }

      /* ---------- fixed background ---------- */
      .aur { position: absolute; border-radius: 50%; filter: blur(110px); }
      #aur1 { width: 1100px; height: 1100px; left: -300px; top: -350px; background: radial-gradient(circle, rgba(156,116,255,.5), rgba(156,116,255,0) 70%); }
      #aur2 { width: 1000px; height: 1000px; left: 1150px; top: 300px; background: radial-gradient(circle, rgba(240,182,198,.26), rgba(240,182,198,0) 70%); }
      #aur3 { width: 900px; height: 900px; left: 600px; top: 500px; background: radial-gradient(circle, rgba(110,80,255,.36), rgba(110,80,255,0) 70%); }
      #pulse { position: absolute; left: 260px; top: 40px; width: 1400px; height: 1000px; border-radius: 50%;
               background: radial-gradient(closest-side, rgba(170,140,255,.42), rgba(156,116,255,.1) 60%, rgba(156,116,255,0)); filter: blur(30px); opacity: .3; }

      /* ---------- camera + canvas ---------- */
      #cam { position: absolute; inset: 0; transform-origin: 960px 540px; }
      #world { position: absolute; left: 0; top: 0; width: 1px; height: 1px; }
      #floor { position: absolute; left: -3000px; top: -2600px; width: 44000px; height: 6400px;
               background-image: radial-gradient(circle, rgba(194,180,255,.16) 2px, transparent 2.6px); background-size: 64px 64px; }
      #sparks .spk { position: absolute; border-radius: 50%; background: #e6dcff; box-shadow: 0 0 12px 3px rgba(194,180,255,.7); opacity: .55; }
      .st { position: absolute; width: 1920px; height: 1080px; transform-origin: 960px 540px; }

      .dev { position: absolute; background: #121019; border: 2px solid rgba(194,180,255,.3); padding: 9px;
             box-shadow: 0 0 0 1px rgba(0,0,0,.6), 0 40px 120px rgba(0,0,0,.7), 0 0 100px rgba(156,116,255,.4); }
      .dev .cam { position: relative; width: 100%; height: 100%; overflow: hidden; background: #000; }
      .dev .zm { position: absolute; inset: 0; }
      .dev video { position: absolute; inset: 0; width: 100%; height: 100%; object-fit: cover; }
      .dev::after { content: ""; position: absolute; inset: 9px; pointer-events: none; border-radius: inherit;
                    background: linear-gradient(125deg, rgba(255,255,255,.12), rgba(255,255,255,0) 30%); }
      .dev.port { width: 440px; height: 952px; top: 64px; border-radius: 56px; }
      .dev.port .cam, .dev.port::after { border-radius: 47px; }
      .dev.port.R { left: 1290px; } .dev.port.L { left: 190px; }
      .dev.land { width: 1120px; height: 518px; top: 281px; border-radius: 52px; }
      .dev.land .cam, .dev.land::after { border-radius: 43px; }
      .dev.land.R { left: 690px; } .dev.land.L { left: 110px; }

      .duo .dev.port { width: 400px; height: 866px; top: 110px; border-radius: 52px; }
      .duo .dev.port .cam, .duo .dev.port::after { border-radius: 43px; }
      .duo.R .d1 { left: 1000px; } .duo.R .d2 { left: 1430px; }
      .duo.L .d1 { left: 120px; } .duo.L .d2 { left: 550px; }
      .duo .d1 { transform: rotate(-4deg); } .duo .d2 { transform: rotate(4deg); }
      .tag { position: absolute; left: 50%; top: -66px; transform: translateX(-50%); font-weight: 800; font-size: 30px; white-space: nowrap;
             padding: 7px 24px; border-radius: 40px; background: rgba(156,116,255,.18); border: 1px solid rgba(194,180,255,.4); color: var(--lilac); }
      .syncbadge { position: absolute; top: 800px; display: flex; align-items: center; gap: 14px; white-space: nowrap;
                   font-weight: 800; font-size: 28px; letter-spacing: .16em; padding: 16px 30px; border-radius: 60px;
                   background: rgba(18,14,30,.85); border: 1px solid rgba(194,180,255,.5); box-shadow: 0 0 50px rgba(156,116,255,.45); }
      .syncbadge.R { left: 150px; } .syncbadge.L { left: 1080px; }
      .syncbadge .dot { width: 16px; height: 16px; border-radius: 50%; background: #ff4f7b; box-shadow: 0 0 16px #ff4f7b; }

      /* ---------- type ---------- */
      .txt { position: absolute; top: 300px; width: 860px; }
      .txt.L { left: 150px; } .txt.R { left: 860px; }
      .txt.nar { width: 520px; top: 330px; } .txt.nar.L { left: 120px; } .txt.nar.R { left: 1300px; }
      .duo ~ .txt { top: 280px; width: 760px; } .duo.L ~ .txt { left: 1080px; }
      .eye { font-weight: 800; font-size: 28px; letter-spacing: .3em; color: var(--lilac); margin-bottom: 26px; }
      .head { font-weight: 800; font-size: 84px; line-height: 1.06; letter-spacing: -.025em; }
      .txt.nar .head { font-size: 64px; }
      .head .wm { display: inline-block; overflow: hidden; vertical-align: top; padding: 0 .04em .1em; margin: 0 -.04em -.1em; }
      .head .w { display: inline-block; }
      .head .acc { position: relative; isolation: isolate; }
      .head .hl { position: absolute; left: -.08em; right: -.08em; bottom: .08em; height: .36em; z-index: -1; border-radius: .08em;
                  background: linear-gradient(90deg, #7f52ff, #b99dff); transform-origin: 0 50%; }
      .sub { font-weight: 600; font-size: 38px; color: #c4bae2; margin-top: 30px; }

      .mtop { position: absolute; left: 0; right: 0; top: 46px; text-align: center; }
      .mtop .eye { margin-bottom: 12px; }
      .mtop .head { font-size: 72px; }
      .mrow { position: absolute; left: 0; right: 0; top: 230px; display: flex; justify-content: center; gap: 40px; }
      .mcol { position: relative; width: 380px; display: flex; flex-direction: column; align-items: center; }
      .dev.port.mini { position: relative; top: 0; width: 330px; height: 714px; border-radius: 44px; }
      .dev.port.mini .cam, .dev.port.mini::after { border-radius: 36px; }
      .mlab { margin-top: 30px; font-weight: 800; font-size: 34px; text-align: center; white-space: nowrap; }

      .endcard { position: absolute; inset: 0; display: flex; flex-direction: column; align-items: center; justify-content: center; }
      #end-logo { width: 200px; height: 200px; filter: drop-shadow(0 0 60px rgba(156,116,255,.8)); }
      .end-word { font-weight: 800; font-size: 150px; line-height: 1.08; letter-spacing: -.04em; margin-top: 14px; }
      .end-word span { color: #b99dff; }
      .end-tag { font-weight: 600; font-size: 44px; color: #ddd6f5; margin-top: 6px; }
      .end-cta { margin-top: 44px; font-weight: 800; font-size: 38px; padding: 22px 48px; border-radius: 70px;
                 background: linear-gradient(90deg, #8c62ff, #b99dff); color: #0b0814; box-shadow: 0 0 70px rgba(156,116,255,.7); }
      .end-sub { margin-top: 22px; font-weight: 600; font-size: 30px; letter-spacing: .12em; color: #cfc6ea; }

      /* ---------- overlays ---------- */
      #streak { position: absolute; left: 0; top: -600px; width: 320px; height: 2400px; transform: rotate(16deg);
                background: linear-gradient(90deg, rgba(255,255,255,0), rgba(214,200,255,.3), rgba(255,255,255,0)); filter: blur(16px); opacity: 0; mix-blend-mode: screen; }
      #flash { background: #f1ebff; opacity: 0; mix-blend-mode: screen; }
      #vig { background: radial-gradient(ellipse at 50% 50%, rgba(0,0,0,0) 58%, rgba(0,0,0,.66) 100%); }
      #fadein { background: #000; }
    </style>
  </head>
  <body>
    <div id="root" data-composition-id="main" data-start="0" data-duration="{{DUR}}" data-width="1920" data-height="1080" data-motion-blur="on">
      <div class="layer" id="bg" data-layout-ignore data-motion-blur="off">
        <div class="aur" id="aur1"></div><div class="aur" id="aur2"></div><div class="aur" id="aur3"></div>
        <div id="pulse"></div>
      </div>
      <div id="cam">
        <div id="world">
          <div id="floor" data-layout-ignore></div>
          <div id="sparks" data-layout-ignore>{{SPARKS}}</div>
{{STATIONS}}
        </div>
      </div>
      <div class="layer" id="fx" data-layout-ignore data-motion-blur="off"><div id="streak"></div></div>
      <div class="layer" id="flash" data-layout-ignore data-motion-blur="off"></div>
      <div class="layer" id="vig" data-layout-ignore data-motion-blur="off"></div>
      <div class="layer" id="fadein" data-layout-ignore data-motion-blur="off"></div>
      <audio id="music" class="clip" src="assets/bobby-james.mp3" data-start="0" data-duration="{{DUR}}" data-media-start="{{SONG_IN}}"
             data-volume="1" data-fade-in="0.05" data-fade-out="1.4" data-track-index="9"></audio>
    </div>
    <script>
      (function () {
        const META = {{META}};
        const BEAT = {{BEAT}};
        const DUR = {{DUR}};
        const tl = gsap.timeline({ paused: true });
        const $ = (s) => document.querySelector(s);
        const $$ = (s) => Array.from(document.querySelectorAll(s));
        const DEP = 0.45, TRAVEL = 0.82, DIP = 0.74, PUSH = 1;

        /* ---------- background life ---------- */
        tl.fromTo("#aur1", { x: 0, y: 0 }, { x: 520, y: 300, duration: DUR, ease: "sine.inOut" }, 0);
        tl.fromTo("#aur2", { x: 0, y: 0 }, { x: -620, y: -260, duration: DUR, ease: "sine.inOut" }, 0);
        tl.fromTo("#aur3", { x: 0, y: 0 }, { x: 380, y: -300, duration: DUR, ease: "sine.inOut" }, 0);
        $$("#sparks .spk").forEach((el, i) => {
          const p = 0.6 + (i % 5) * 0.23;
          tl.fromTo(el, { opacity: 0.12 }, { opacity: 0.9, duration: p, repeat: Math.max(0, Math.floor(DUR / p) - 1), yoyo: true, ease: "sine.inOut" }, (i % 7) * 0.17);
        });
        for (let b = 0, k = 0; b < DUR - 0.2; b += BEAT, k++) {
          const down = k % 4 === 0;
          tl.fromTo("#pulse", { opacity: down ? 0.85 : 0.6, scale: down ? 1.06 : 1.03 }, { opacity: 0.28, scale: 1, duration: BEAT * 0.9, ease: "power2.out", immediateRender: false }, b);
        }
        tl.fromTo("#fadein", { opacity: 1 }, { opacity: 0, duration: 0.3, ease: "power2.out" }, 0);

        function flash(t, a) { tl.fromTo("#flash", { opacity: a }, { opacity: 0, duration: 0.42, ease: "power2.out", immediateRender: false }, t); }
        function shake(t, amp) {
          [amp, -amp * 0.8, amp * 0.55, -amp * 0.3, amp * 0.12, 0].forEach((x, j) => tl.set("#cam", { x: x, y: -x * 0.5 }, t + j / 30));
        }

        /* ---------- camera: glide from station to station, landing on the downbeat ---------- */
        const pos = (m) => ({ x: -m.X, y: -m.Y });
        gsap.set("#world", pos(META[0]));
        tl.fromTo("#cam", { scale: 0.86, rotation: -3 }, { scale: 1, rotation: -META[0].R, duration: 1.2, ease: "expo.out" }, 0);
        META.forEach((m, i) => {
          const next = META[i + 1];
          const arrive = i === 0 ? 1.2 : m.t0 - DEP + TRAVEL;
          if (!next) {
            return;
          }
          const dep = next.t0 - DEP;
          tl.fromTo("#world", pos(m), Object.assign(pos(next), { duration: TRAVEL, ease: "expo.inOut", immediateRender: false }), dep);   // the glide
          tl.fromTo("#cam", { rotation: -m.R }, { rotation: -next.R, duration: TRAVEL, ease: "expo.inOut", immediateRender: false }, dep);
          tl.fromTo("#cam", { scale: PUSH }, { scale: DIP, duration: TRAVEL / 2, ease: "power2.in", immediateRender: false }, dep);
          tl.fromTo("#cam", { scale: DIP }, { scale: 1, duration: TRAVEL / 2, ease: "power3.out", immediateRender: false }, dep + TRAVEL / 2);
          const dir = next.X > m.X ? 1 : -1;
          tl.fromTo("#streak", { x: dir > 0 ? 2100 : -500, opacity: 0.85 }, { x: dir > 0 ? -500 : 2100, opacity: 0, duration: 0.6, ease: "power2.out", immediateRender: false }, next.t0 - 0.2);
          if (next.hit) { flash(next.t0, 0.75); shake(next.t0, 14); }
          else flash(next.t0, 0.16);
        });

        /* ---------- what happens inside each station ---------- */
        META.forEach((m) => {
          const s = "#" + m.id, t0 = m.t0, t1 = m.t1, d = t1 - t0;
          const enter = Math.max(0, t0 - DEP);
          const P = (x) => Math.max(0, x);   // a negative position would shift the whole timeline off the beat

          /* devices rise into place while the camera arrives, then float */
          const devs = m.kind === "d" ? [s + "-da", s + "-db"] : m.kind === "m" ? [] : [s + "-dev"];
          devs.forEach((dv, j) => {
            if (!$(dv)) return;
            const base = m.kind === "d" ? (j ? 4 : -4) : 0;
            tl.fromTo(dv, { y: 140, rotation: base + (j ? 6 : -6), opacity: 0.4 }, { y: 0, rotation: base, opacity: 1, duration: 1.0, ease: "expo.out" }, P(enter + j * 0.08));
            tl.fromTo(dv, { y: 0 }, { y: j ? 14 : -14, duration: d, ease: "sine.inOut", immediateRender: false }, enter + 1.0);
          });

          /* type: words rise out of a mask, accent gets a highlighter stroke */
          const eye = $(s + "-eye");
          if (eye) tl.fromTo(eye, { opacity: 0, x: -40 }, { opacity: 1, x: 0, duration: 0.6, ease: "expo.out" }, P(t0 - 0.1));
          $$(s + "-head .w").forEach((w, j) => {
            tl.fromTo(w, { yPercent: 115, rotation: 4 }, { yPercent: 0, rotation: 0, duration: 0.7, ease: "expo.out" }, P(t0 - 0.05 + j * 0.055));
          });
          $$(s + "-head .hl").forEach((h, j) => {
            tl.fromTo(h, { scaleX: 0 }, { scaleX: 1, duration: 0.55, ease: "expo.inOut" }, t0 + 0.45 + j * 0.08);
          });
          const sub = $(s + "-sub");
          if (sub) tl.fromTo(sub, { opacity: 0, y: 24, filter: "blur(8px)" }, { opacity: 1, y: 0, filter: "blur(0px)", duration: 0.6, ease: "expo.out" }, t0 + 0.3);

          /* punch-in on the action inside the phone */
          if (m.focus) {
            const [fx, fy, sc, bt] = m.focus;
            gsap.set(s + "-zm", { transformOrigin: fx + "% " + fy + "%" });
            tl.fromTo(s + "-zm", { scale: 1 }, { scale: sc, duration: 0.7, ease: "power3.inOut" }, t0 + bt * BEAT);
          }

          /* two clips in one phone: the second slides over the first */
          if (m.kind === "p2") tl.fromTo(s + "-vb", { xPercent: 100 }, { xPercent: 0, duration: 0.5, ease: "expo.out" }, (t0 + t1) / 2);

          if (m.kind === "d") {
            tl.fromTo(s + "-badge", { scale: 0.4, opacity: 0, y: 30 }, { scale: 1, opacity: 1, y: 0, duration: 0.5, ease: "back.out(2)" }, t0 + BEAT * 1.4);
            const dot = $(s + "-badge .dot");
            tl.fromTo(dot, { opacity: 1 }, { opacity: 0.25, duration: BEAT / 2, repeat: Math.max(0, Math.floor((d - BEAT * 1.4) / (BEAT / 2)) - 1), yoyo: true, ease: "sine.inOut" }, t0 + BEAT * 1.4);
          }

          if (m.kind === "m") {
            for (let j = 0; j < m.parts; j++) {
              tl.fromTo(s + "-p" + j, { y: 220, opacity: 0, rotation: j % 2 ? 5 : -5 }, { y: 0, opacity: 1, rotation: 0, duration: 0.9, ease: "expo.out" }, enter + 0.15 + j * 0.12);
              tl.fromTo(s + "-p" + j, { y: 0 }, { y: j % 2 ? 12 : -12, duration: d - 0.6, ease: "sine.inOut", immediateRender: false }, enter + 1.2);
              tl.fromTo(s + "-l" + j, { opacity: 0, y: 26, filter: "blur(10px)" }, { opacity: 1, y: 0, filter: "blur(0px)", duration: 0.5, ease: "expo.out" }, t0 + 0.3 + j * BEAT / 2);
            }
          }

          if (m.kind === "end") {
            tl.fromTo("#end-logo", { scale: 0.2, rotation: -25, opacity: 0 }, { scale: 1, rotation: 0, opacity: 1, duration: 0.75, ease: "back.out(1.8)" }, t0 - 0.35);
            tl.fromTo("#end-word", { clipPath: "inset(0 100% 0 0)", x: -40 }, { clipPath: "inset(0 0% 0 0)", x: 0, duration: 0.6, ease: "expo.out" }, t0 - 0.1);
            tl.fromTo("#end-tag", { opacity: 0, y: 24, filter: "blur(10px)" }, { opacity: 1, y: 0, filter: "blur(0px)", duration: 0.45, ease: "expo.out" }, t0 - 0.05);
            tl.fromTo("#end-cta", { opacity: 0, scale: 0.7 }, { opacity: 1, scale: 1, duration: 0.4, ease: "back.out(2)" }, t0);
            tl.fromTo("#end-sub", { opacity: 0 }, { opacity: 1, duration: 0.3, ease: "power2.out" }, t0 + 0.05);
            tl.fromTo("#end-logo", { y: 0 }, { y: -10, duration: d - 0.65, ease: "sine.inOut", immediateRender: false }, t0 + 0.65);
          }
        });

        if (tl.getChildren(false, true, true).some((c) => c.startTime() < 0)) throw new Error("negative tween position");
        window.__timelines = window.__timelines || {};
        window.__timelines["main"] = tl;
      })();
    </script>
  </body>
</html>
