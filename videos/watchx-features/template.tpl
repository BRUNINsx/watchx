<!doctype html>
<html lang="pt-BR">
  <head>
    <meta charset="UTF-8" />
    <meta name="viewport" content="width=1080, height=1920" />
    <script src="assets/gsap.min.js"></script>
    <style>
      @font-face { font-family: "Manrope"; src: url("assets/fonts/manrope.ttf") format("truetype"); font-weight: 200 800; }
      :root { --ground: #07060a; --ink: #f5f2ff; --violet: #9c74ff; --lilac: #c2b4ff; --pink: #f0b6c6; }
      * { margin: 0; padding: 0; box-sizing: border-box; }
      html, body { width: 1080px; height: 1920px; overflow: hidden; background: var(--ground); }
      #root { position: relative; width: 1080px; height: 1920px; overflow: hidden; font-family: "Manrope", sans-serif; color: var(--ink); background: var(--ground); }

      /* ---------- background ---------- */
      .layer { position: absolute; inset: 0; pointer-events: none; }
      .aur { position: absolute; border-radius: 50%; filter: blur(90px); }
      #aur1 { width: 900px; height: 900px; left: -260px; top: 80px; background: radial-gradient(circle, rgba(156,116,255,.55), rgba(156,116,255,0) 70%); }
      #aur2 { width: 820px; height: 820px; left: 480px; top: 900px; background: radial-gradient(circle, rgba(240,182,198,.32), rgba(240,182,198,0) 70%); }
      #aur3 { width: 760px; height: 760px; left: 180px; top: 1350px; background: radial-gradient(circle, rgba(110,80,255,.42), rgba(110,80,255,0) 70%); }
      #pulse { position: absolute; left: 90px; top: 520px; width: 900px; height: 1300px; border-radius: 50%;
               background: radial-gradient(closest-side, rgba(170,140,255,.55), rgba(156,116,255,.12) 60%, rgba(156,116,255,0)); filter: blur(30px); opacity: .35; }
      #grid { background-image: linear-gradient(rgba(194,180,255,.06) 1px, transparent 1px), linear-gradient(90deg, rgba(194,180,255,.06) 1px, transparent 1px);
              background-size: 90px 90px; -webkit-mask-image: radial-gradient(ellipse at 50% 60%, #000 20%, transparent 70%); mask-image: radial-gradient(ellipse at 50% 60%, #000 20%, transparent 70%); }
      #sparks .spk { position: absolute; border-radius: 50%; background: #e6dcff; box-shadow: 0 0 12px 3px rgba(194,180,255,.7); opacity: .5; }
      #streak { position: absolute; left: 0; top: -400px; width: 260px; height: 2800px; transform: rotate(18deg);
                background: linear-gradient(90deg, rgba(255,255,255,0), rgba(214,200,255,.38), rgba(255,255,255,0)); filter: blur(14px); opacity: 0; mix-blend-mode: screen; }

      /* ---------- shots ---------- */
      #stage { position: absolute; inset: 0; }
      .shot { position: absolute; inset: 0; opacity: 0; }
      .shot-in { position: absolute; inset: 0; }
      .dev { position: absolute; background: #121019; border: 2px solid rgba(194,180,255,.28); padding: 10px;
             box-shadow: 0 0 0 1px rgba(0,0,0,.6), 0 40px 120px rgba(0,0,0,.65), 0 0 90px rgba(156,116,255,.42); }
      .dev .cam { position: relative; width: 100%; height: 100%; overflow: hidden; background: #000; }
      .dev .zm { position: absolute; inset: 0; }
      .dev video { position: absolute; inset: 0; width: 100%; height: 100%; object-fit: cover; }
      .dev::after { content: ""; position: absolute; inset: 10px; pointer-events: none; border-radius: inherit;
                    background: linear-gradient(125deg, rgba(255,255,255,.13), rgba(255,255,255,0) 32%); }
      .dev.port { left: 270px; top: 560px; width: 540px; height: 1189px; border-radius: 66px; }
      .dev.port .cam, .dev.port::after { border-radius: 56px; }
      .dev.land { left: 50px; top: 790px; width: 980px; height: 473px; border-radius: 60px; }
      .dev.land .cam, .dev.land::after { border-radius: 50px; }
      .dev.duo { top: 640px; width: 450px; height: 974px; border-radius: 58px; }
      .dev.duo .cam, .dev.duo::after { border-radius: 48px; }
      .dev.duo.a { left: 70px; transform: rotate(-4deg); }
      .dev.duo.b { left: 560px; transform: rotate(4deg); }
      .tag { position: absolute; left: 50%; top: -70px; transform: translateX(-50%); font-weight: 800; font-size: 34px; letter-spacing: .02em;
             padding: 8px 26px; border-radius: 40px; background: rgba(156,116,255,.18); border: 1px solid rgba(194,180,255,.4); color: var(--lilac); white-space: nowrap; }
      .syncbadge { position: absolute; left: 50%; top: 1090px; transform: translateX(-50%); display: flex; align-items: center; gap: 16px; white-space: nowrap;
                   font-weight: 800; font-size: 28px; letter-spacing: .16em; padding: 18px 32px; border-radius: 60px;
                   background: rgba(18,14,30,.85); border: 1px solid rgba(194,180,255,.5); box-shadow: 0 0 50px rgba(156,116,255,.5); }
      .syncbadge .dot { width: 18px; height: 18px; border-radius: 50%; background: #ff4f7b; box-shadow: 0 0 18px #ff4f7b; }

      .ttl { position: absolute; left: 130px; right: 130px; top: 300px; text-align: center; }
      .eye { font-weight: 800; font-size: 28px; letter-spacing: .32em; color: var(--lilac); margin-bottom: 20px; }
      .head { font-weight: 800; font-size: 70px; line-height: 1.04; letter-spacing: -.02em; }
      .head .w { display: inline-block; }
      .head .acc { color: #b99dff; }
      .mlabs { position: absolute; left: 130px; right: 130px; top: 360px; height: 110px; }
      .mlab { position: absolute; left: 0; right: 0; top: 0; text-align: center; font-weight: 800; font-size: 70px; letter-spacing: -.02em; opacity: 0; color: var(--ink); }

      .endcard { position: absolute; inset: 0; display: flex; flex-direction: column; align-items: center; justify-content: flex-start; padding-top: 400px; }
      .end-eye { font-weight: 800; font-size: 28px; letter-spacing: .3em; color: var(--lilac); margin-bottom: 50px; }
      #end-logo { width: 220px; height: 220px; filter: drop-shadow(0 0 60px rgba(156,116,255,.8)); }
      .end-word { font-weight: 800; font-size: 120px; line-height: 1.1; letter-spacing: -.04em; margin-top: 20px; }
      .end-word span { color: var(--violet); }
      .end-tag { font-weight: 600; font-size: 36px; color: #ddd6f5; margin-top: 18px; }
      .end-cta { margin-top: 50px; font-weight: 800; font-size: 36px; padding: 22px 44px; border-radius: 70px; background: linear-gradient(90deg, #8c62ff, #b99dff);
                 color: #0b0814; box-shadow: 0 0 70px rgba(156,116,255,.7); }
      .end-sub { margin-top: 22px; font-weight: 600; font-size: 28px; letter-spacing: .12em; color: #a99fc8; }

      /* ---------- overlays ---------- */
      #flash { background: #f1ebff; opacity: 0; mix-blend-mode: screen; }
      #glitch { opacity: 0; background: repeating-linear-gradient(0deg, rgba(156,116,255,.0) 0 22px, rgba(156,116,255,.55) 22px 30px, rgba(255,80,140,.0) 30px 70px, rgba(80,220,255,.45) 70px 76px); mix-blend-mode: screen; }
      #vig { background: radial-gradient(ellipse at 50% 50%, rgba(0,0,0,0) 55%, rgba(0,0,0,.72) 100%); }
      #fadein { background: #000; }
    </style>
  </head>
  <body>
    <div id="root" data-composition-id="main" data-start="0" data-duration="{{DUR}}" data-width="1080" data-height="1920" data-motion-blur="on">
      <div class="layer" id="bg" data-layout-ignore data-motion-blur="off">
        <div class="aur" id="aur1"></div><div class="aur" id="aur2"></div><div class="aur" id="aur3"></div>
        <div class="layer" id="grid"></div>
        <div id="pulse"></div>
        <div class="layer" id="sparks">{{SPARKS}}</div>
        <div id="streak"></div>
      </div>
      <div id="stage">
{{SHOTS}}
      </div>
      <div class="layer" id="glitch" data-layout-ignore data-motion-blur="off"></div>
      <div class="layer" id="flash" data-layout-ignore data-motion-blur="off"></div>
      <div class="layer" id="vig" data-layout-ignore data-motion-blur="off"></div>
      <div class="layer" id="fadein" data-layout-ignore data-motion-blur="off"></div>
      <audio id="music" class="clip" src="assets/bobby-james.mp3" data-start="0" data-duration="{{DUR}}" data-media-start="{{SONG_IN}}"
             data-volume="1" data-fade-in="0.05" data-fade-out="1.4" data-track-index="9"></audio>
    </div>
    <script>
      (function () {
        const META = {{META}};
        const BARS = {{BARS}};
        const BEAT = {{BEAT}};
        const DUR = {{DUR}};
        const tl = gsap.timeline({ paused: true });
        const $ = (s) => document.querySelector(s);
        const $$ = (s) => Array.from(document.querySelectorAll(s));
        const IN = 0.42, OUT = 0.2;

        /* ---------- background life ---------- */
        tl.fromTo("#aur1", { x: 0, y: 0 }, { x: 320, y: 260, duration: DUR, ease: "sine.inOut" }, 0);
        tl.fromTo("#aur2", { x: 0, y: 0 }, { x: -420, y: -380, duration: DUR, ease: "sine.inOut" }, 0);
        tl.fromTo("#aur3", { x: 0, y: 0 }, { x: 260, y: -520, duration: DUR, ease: "sine.inOut" }, 0);
        tl.fromTo("#grid", { y: 0 }, { y: 360, duration: DUR, ease: "none" }, 0);
        tl.fromTo("#sparks", { y: 120 }, { y: -320, duration: DUR, ease: "none" }, 0);
        $$("#sparks .spk").forEach((el, i) => {
          tl.fromTo(el, { opacity: 0.12 }, { opacity: 0.85, duration: 0.6 + (i % 5) * 0.23, repeat: Math.floor(DUR / (0.6 + (i % 5) * 0.23)) - 1, yoyo: true, ease: "sine.inOut" }, (i % 7) * 0.17);
        });
        for (let b = 0, k = 0; b < DUR - 0.2; b += BEAT, k++) {
          const down = k % 4 === 0;
          tl.fromTo("#pulse", { opacity: down ? 0.95 : 0.7, scale: down ? 1.08 : 1.04 }, { opacity: 0.32, scale: 1, duration: BEAT * 0.9, ease: "power2.out", immediateRender: false }, b);
        }
        BARS.slice(1, -1).forEach((b, i) => {
          tl.fromTo("#streak", { x: i % 2 ? 1300 : -500, opacity: 0.9 }, { x: i % 2 ? -500 : 1300, opacity: 0, duration: 0.55, ease: "power2.out", immediateRender: false }, b - 0.04);
        });
        tl.fromTo("#fadein", { opacity: 1 }, { opacity: 0, duration: 0.35, ease: "power2.out" }, 0);

        /* ---------- helpers ---------- */
        function flash(t, a) { tl.fromTo("#flash", { opacity: a || 0.85 }, { opacity: 0, duration: 0.38, ease: "power2.out", immediateRender: false }, t); }
        function shake(t, amp) {
          const xs = [amp, -amp * 0.8, amp * 0.55, -amp * 0.3, amp * 0.12, 0];
          xs.forEach((x, j) => tl.set("#stage", { x: x, y: -x * 0.6 }, t + j / 30));
        }
        function glitch(t) {
          const xs = [-46, 34, -20, 14, -6, 0], sk = [8, -6, 4, -2, 1, 0];
          return xs.map((x, j) => [t + j / 30, x, sk[j]]);
        }

        /* ---------- shots ---------- */
        META.forEach((m, i) => {
          const s = "#" + m.id, inn = s + "-in", t0 = m.t0, t1 = m.t1, d = t1 - t0;
          const last = i === META.length - 1;
          tl.set(s, { opacity: 1 }, t0);
          if (!last) tl.set(s, { opacity: 0 }, t1);

          /* entrance */
          const tr = m.tr;
          if (i === 0) {
            tl.fromTo(inn, { scale: 1.18, filter: "blur(24px)" }, { scale: 1, filter: "blur(0px)", duration: 0.7, ease: "expo.out" }, t0);
          } else if (tr === "flash") {
            flash(t0, 0.9); shake(t0, 16);
            tl.fromTo(inn, { scale: 1.14, filter: "brightness(1.8) blur(10px)" }, { scale: 1, filter: "brightness(1) blur(0px)", duration: IN + 0.1, ease: "expo.out" }, t0);
          } else if (tr === "whip") {
            tl.fromTo(inn, { x: 900, filter: "blur(26px)" }, { x: 0, filter: "blur(0px)", duration: IN, ease: "expo.out" }, t0);
          } else if (tr === "whipv") {
            tl.fromTo(inn, { y: 1300, filter: "blur(26px)" }, { y: 0, filter: "blur(0px)", duration: IN, ease: "expo.out" }, t0);
          } else if (tr === "zoom") {
            tl.fromTo(inn, { scale: 0.55, opacity: 0, filter: "blur(18px)" }, { scale: 1, opacity: 1, filter: "blur(0px)", duration: IN + 0.05, ease: "expo.out" }, t0);
            flash(t0, 0.35);
          } else if (tr === "glitch") {
            glitch(t0).forEach(([t, x, k]) => tl.set(inn, { x: x, skewX: k }, t));
            tl.fromTo("#glitch", { opacity: 1, y: 0 }, { opacity: 0, y: 120, duration: 0.26, ease: "steps(5)", immediateRender: false }, t0);
            tl.fromTo(inn, { filter: "hue-rotate(80deg) saturate(2.2)" }, { filter: "hue-rotate(0deg) saturate(1)", duration: 0.26, ease: "steps(4)" }, t0);
          } else if (tr === "rotate" || tr === "unrotate") {
            const r = tr === "rotate" ? 90 : -90;
            tl.fromTo(inn, { rotation: r, scale: 0.62, filter: "blur(8px)" }, { rotation: 0, scale: 1, filter: "blur(0px)", duration: IN + 0.12, ease: "expo.out" }, t0);
          }

          /* exit, shaped by the next shot's entrance */
          if (!last) {
            const nx = META[i + 1].tr, te = t1 - OUT;
            if (nx === "whip") tl.to(inn, { x: -900, filter: "blur(26px)", duration: OUT, ease: "power3.in" }, te);
            else if (nx === "whipv") tl.to(inn, { y: -1300, filter: "blur(26px)", duration: OUT, ease: "power3.in" }, te);
            else if (nx === "zoom") tl.to(inn, { scale: 1.7, opacity: 0, filter: "blur(16px)", duration: OUT, ease: "power3.in" }, te);
            else if (nx === "flash") tl.to(inn, { scale: 1.08, filter: "brightness(2.2) blur(4px)", duration: OUT, ease: "power2.in" }, te);
            else if (nx === "glitch") glitch(t1 - 0.16).slice(0, 5).forEach(([t, x, k]) => tl.set(inn, { x: -x * 1.4, skewX: -k }, t));
            else if (nx === "rotate" || nx === "unrotate") tl.to(inn, { rotation: nx === "rotate" ? -90 : 90, scale: 0.7, filter: "blur(8px)", duration: OUT + 0.05, ease: "power3.in" }, te - 0.05);
          }

          /* device life: slow float through the shot */
          const dev = $(s + "-dev");
          if (dev) tl.fromTo(dev, { y: 16, rotation: -0.8 }, { y: -16, rotation: 0.8, duration: d, ease: "sine.inOut" }, t0);

          /* duo */
          if (m.kind === "d") {
            tl.fromTo(s + "-deva", { x: -520, rotation: -16 }, { x: 0, rotation: -4, duration: 0.8, ease: "expo.out" }, t0);
            tl.fromTo(s + "-devb", { x: 520, rotation: 16 }, { x: 0, rotation: 4, duration: 0.8, ease: "expo.out" }, t0 + 0.08);
            tl.fromTo(s + "-deva", { y: 0 }, { y: -24, duration: d, ease: "sine.inOut" }, t0);
            tl.fromTo(s + "-devb", { y: -10 }, { y: 18, duration: d, ease: "sine.inOut" }, t0);
            tl.fromTo(s + "-badge", { scale: 0.4, opacity: 0, y: 30 }, { scale: 1, opacity: 1, y: 0, duration: 0.5, ease: "back.out(2)" }, t0 + BEAT * 1.5);
            const dot = $(s + "-badge .dot");
            tl.fromTo(dot, { opacity: 1 }, { opacity: 0.25, duration: BEAT / 2, repeat: Math.floor((d - BEAT * 1.5) / (BEAT / 2)) - 1, yoyo: true, ease: "sine.inOut" }, t0 + BEAT * 1.5);
          }

          /* punch-in on the action */
          if (m.focus) {
            const [fx, fy, sc, bt] = m.focus;
            gsap.set(s + "-zm", { transformOrigin: fx + "% " + fy + "%" });
            tl.fromTo(s + "-zm", { scale: 1 }, { scale: sc, duration: 0.55, ease: "power3.inOut" }, t0 + bt * BEAT);
          }

          /* titles: words arrive sharp out of a blur with a colour split */
          const eye = $(s + "-eye");
          if (eye) tl.fromTo(eye, { opacity: 0, scaleX: 1.35, y: -10 }, { opacity: 1, scaleX: 1, y: 0, duration: 0.5, ease: "expo.out" }, t0 + 0.08);
          $$(s + "-head .w").forEach((w, j) => {
            tl.fromTo(w, { opacity: 0, y: 40, filter: "blur(14px)", textShadow: "-14px 0 rgba(255,70,140,.85), 14px 0 rgba(80,200,255,.85)" },
              { opacity: 1, y: 0, filter: "blur(0px)", textShadow: "0px 0 rgba(255,70,140,0), 0px 0 rgba(80,200,255,0)", duration: 0.45, ease: "expo.out" }, t0 + 0.14 + j * 0.075);
          });
          $$(s + "-head .acc").forEach((w) => {
            tl.fromTo(w, { textShadow: "0 0 0px rgba(156,116,255,0)" }, { textShadow: "0 0 34px rgba(156,116,255,.9)", duration: BEAT, ease: "sine.out", immediateRender: false }, t0 + BEAT * 1.2);
          });

          /* montage: one feature per beat-pair, label swaps */
          if (m.kind === "m") {
            const q = d / m.parts;
            for (let j = 0; j < m.parts; j++) {
              const a = t0 + j * q, lab = s + "-l" + j;
              tl.fromTo(lab, { opacity: 0, y: 30, filter: "blur(12px)" }, { opacity: 1, y: 0, filter: "blur(0px)", duration: 0.3, ease: "expo.out" }, a + 0.03);
              if (j < m.parts - 1) tl.to(lab, { opacity: 0, y: -24, filter: "blur(10px)", duration: 0.14, ease: "power2.in" }, a + q - 0.14);
              if (j > 0) {
                tl.fromTo(s + "-v" + j, { xPercent: 100 }, { xPercent: 0, duration: 0.3, ease: "expo.out" }, a);
                tl.fromTo(s + "-cam", { scale: 1.06 }, { scale: 1, duration: 0.3, ease: "expo.out", immediateRender: false }, a);
                flash(a, 0.3);
              }
            }
          }

          /* end card */
          if (m.kind === "end") {
            tl.fromTo("#end-eye", { opacity: 0, scaleX: 1.4 }, { opacity: 1, scaleX: 1, duration: 0.6, ease: "expo.out" }, t0 + 0.05);
            tl.fromTo("#end-logo", { scale: 0.2, rotation: -25, opacity: 0 }, { scale: 1, rotation: 0, opacity: 1, duration: 0.7, ease: "back.out(1.8)" }, t0);
            tl.fromTo("#end-word", { clipPath: "inset(0 100% 0 0)", x: -30 }, { clipPath: "inset(0 0% 0 0)", x: 0, duration: 0.55, ease: "expo.out" }, t0 + 0.3);
            tl.fromTo("#end-tag", { opacity: 0, y: 24, filter: "blur(10px)" }, { opacity: 1, y: 0, filter: "blur(0px)", duration: 0.45, ease: "expo.out" }, t0 + 0.35);
            tl.fromTo("#end-cta", { opacity: 0, scale: 0.7 }, { opacity: 1, scale: 1, duration: 0.4, ease: "back.out(2)" }, t0 + 0.45);
            tl.fromTo("#end-sub", { opacity: 0 }, { opacity: 1, duration: 0.3, ease: "power2.out" }, t0 + 0.5);
            tl.fromTo("#end-logo", { y: 0 }, { y: -12, duration: d - 0.7, ease: "sine.inOut" }, t0 + 0.7);
          }
        });

        window.__timelines = window.__timelines || {};
        window.__timelines["main"] = tl;
      })();
    </script>
  </body>
</html>
