import { forwardRef, useCallback, useEffect, useImperativeHandle, useMemo, useRef, useState } from 'react';
import { streamUrl, isM3u8, loadYouTube, fmtTime, selKey } from '../core.js';
import { Icon, Sheet, Btn, Spinner } from '../ui.jsx';
import { loadSubtitle, cueAt, vttUrl } from './subs.js';
import { airplaySupported, remoteSupported, handoffTargets, isIOS } from './cast.js';
import { langLabel, langMatches, episodeOf, secure, findSubtitles, langFamily, familyLabel, familyOrder, prefFamily } from '../lib/media.js';
import { skipSegments, isEpisode } from '../lib/skips.js';

// One <video> for the whole app: iOS lets an element play with sound once a tap has started it.
let shared = null;
export function sharedVideo() {
  if (!shared) {
    shared = document.createElement('video');
    shared.playsInline = true;
    shared.setAttribute('playsinline', '');
    shared.setAttribute('webkit-playsinline', '');
    shared.setAttribute('x-webkit-airplay', 'allow');
    shared.preload = 'auto';
  }
  return shared;
}
/** Call from a tap handler before starting a video, so the later play() is allowed. */
export function unlockVideo() {
  const v = sharedVideo();
  if (!v.getAttribute('src') && v.paused) {
    try { v.play()?.catch(() => {}); } catch {}
  }
}

const SPEEDS = [0.5, 0.75, 1, 1.25, 1.5, 2];
const SUB_PX = { P: 15, M: 19, G: 24, GG: 30 };
const DELAYS = [-2000, -1000, -500, 0, 500, 1000, 2000];
const YT_ERRORS = {
  2: 'Link do YouTube inválido.', 5: 'O navegador não conseguiu reproduzir este vídeo.', 100: 'Este vídeo foi removido ou é privado.',
  101: 'O canal não permite incorporar este vídeo.', 150: 'O canal não permite incorporar este vídeo.', 153: 'O YouTube não autorizou este endereço. Abra no YouTube.',
};

function SeekBar({ pos, dur, buffered, locked, onSeek, onScrub }) {
  const ref = useRef();
  const [drag, setDrag] = useState(null);
  const at = (e) => {
    const r = ref.current.getBoundingClientRect();
    return Math.min(1, Math.max(0, (e.clientX - r.left) / r.width)) * dur;
  };
  const down = (e) => {
    if (locked || !dur) return;
    e.currentTarget.setPointerCapture?.(e.pointerId);
    const v = at(e);
    setDrag(v);
    onScrub?.(true);
  };
  const move = (e) => drag != null && setDrag(at(e));
  const up = (e) => {
    if (drag == null) return;
    const v = at(e);
    setDrag(null);
    onScrub?.(false);
    onSeek(v);
  };
  const shown = drag ?? pos;
  const pct = dur ? (shown / dur) * 100 : 0;
  return (
    <div className={'seek' + (drag != null ? ' drag' : '') + (locked ? ' locked' : '')} ref={ref} onPointerDown={down} onPointerMove={move} onPointerUp={up} onPointerCancel={() => { setDrag(null); onScrub?.(false); }}
      role="slider" aria-label="Posição" aria-valuemin={0} aria-valuemax={Math.round(dur / 1000)} aria-valuenow={Math.round(shown / 1000)}>
      <div className="trk"><div className="buf" style={{ width: (dur ? Math.min(100, (buffered / dur) * 100) : 0) + '%' }} /><div className="done" style={{ width: pct + '%' }} /></div>
      {!locked && <div className="knob" style={{ left: pct + '%' }} />}
      {drag != null && <div className="bubble" style={{ left: `clamp(24px, ${pct}%, calc(100% - 24px))` }}>{fmtTime(drag)}</div>}
    </div>
  );
}

/**
 * The WatchX player: custom controls and gestures over the shared <video> (HLS via hls.js where the
 * browser lacks it), subtitles drawn on top, AirPlay / Chromecast / hand-off to other apps, and the
 * same imperative API the room sync uses (position, playing, sync…).
 */
const Player = forwardRef(function Player(props, ref) {
  const { selection: sel, profile, mode = 'full', following = false, inRoom = false } = props;
  const p = useRef(props);
  p.current = props;
  const yt = !!sel.source.ytId || sel.media.type === 'youtube';
  const settings = profile.settings || {};
  const skip = (settings.skip || 10) * 1000;

  const box = useRef(), mount = useRef(), ytBox = useRef(), ytp = useRef(null), hls = useRef(null);
  const ready = useRef(false);
  const target = useRef({ pos: props.start || 0, playing: props.playing !== false, at: performance.now() });
  const quietUntil = useRef(0);
  const [attempt, setAttempt] = useState(0);
  const [loading, setLoading] = useState(true);
  const [stalled, setStalled] = useState(false);
  const [error, setError] = useState('');
  const [blocked, setBlocked] = useState(false);
  const [playing, setPlaying] = useState(false);
  const [pos, setPos] = useState(props.start || 0);
  const [dur, setDur] = useState(0);
  const [buffered, setBuffered] = useState(0);
  const [ui, setUi] = useState(true);
  const [scrub, setScrub] = useState(false);
  const [menu, setMenu] = useState(null);
  const [castOpen, setCastOpen] = useState(false);
  const [locked, setLocked] = useState(false);
  const [fill, setFill] = useState(false);
  const [speed, setSpeed] = useState(1);
  const [ripple, setRipple] = useState(null);
  const [resumeChip, setResumeChip] = useState((props.start || 0) > 5000 && !following);
  const [subUrl, setSubUrl] = useState('');
  const [cues, setCues] = useState([]);
  const [subErr, setSubErr] = useState('');
  const [subLoading, setSubLoading] = useState(false);
  const [extraSubs, setExtraSubs] = useState([]);
  const [subsSearch, setSubsSearch] = useState('idle');
  const [langTab, setLangTab] = useState(null);
  const [subSize, setSubSize] = useState(settings.subSize || 'M');
  const [subDelay, setSubDelay] = useState(0);
  const [stallChip, setStallChip] = useState(false);
  const [airplay, setAirplay] = useState(false);
  const [remote, setRemote] = useState('disconnected');
  const [remoteOk, setRemoteOk] = useState(false);
  const [wireless, setWireless] = useState(false);
  const [levels, setLevels] = useState([]);
  const [level, setLevel] = useState(-1);
  const [audios, setAudios] = useState([]);
  const [audio, setAudio] = useState(0);
  const [nextIn, setNextIn] = useState(null);
  const [skips, setSkips] = useState([]);
  const skipsRef = useRef([]);
  skipsRef.current = skips;
  /** Inside the known ending (AniSkip): counts as watched. */
  const inCredits = () => { const t = now(), d = duration(); return skipsRef.current.some((s) => s.type === 'ed' && t >= s.start && (!d || s.end >= d - 90000)); };
  /** Last skip made without known times: a seek soon after fine-tunes the learned opening. */
  const learning = useRef(null);
  const skipTaken = useRef(false);
  const autoDone = useRef(new Set());
  const [directUrl, setDirectUrl] = useState('');
  const subs = sel.source.subtitles || [];
  const allSubs = useMemo(() => {
    const seen = new Set();
    return [...subs, ...extraSubs].filter((s) => s?.url && !seen.has(s.url) && seen.add(s.url));
  }, [subs, extraSubs]);

  // ---------- media primitives ----------
  const video = () => sharedVideo();
  const expected = () => target.current.pos + (p.current.following && target.current.playing ? Math.max(0, performance.now() - target.current.at) : 0);
  const now = () => {
    try { return yt ? (ytp.current?.getCurrentTime?.() || 0) * 1000 : (video().currentTime || 0) * 1000; } catch { return 0; }
  };
  const duration = () => {
    try { const d = yt ? (ytp.current?.getDuration?.() || 0) * 1000 : (video().duration || 0) * 1000; return Number.isFinite(d) ? d : 0; } catch { return 0; }
  };
  const isPlaying = () => (yt ? ytp.current?.getPlayerState?.() === 1 : !video().paused && !video().ended && video().readyState >= 3);
  const play = () => {
    if (!ready.current) { target.current.playing = true; return; }
    if (yt) {
      ytp.current?.playVideo?.();
      setTimeout(() => { [-1, 2, 5].includes(ytp.current?.getPlayerState?.()) && setBlocked(true); }, 1200);
    } else {
      video().play()?.then(() => setBlocked(false)).catch((e) => { if (e?.name === 'NotAllowedError') setBlocked(true); });
    }
  };
  const pause = () => {
    target.current.playing = false;
    yt ? ytp.current?.pauseVideo?.() : video().pause();
  };
  const seek = (ms) => {
    const l = learning.current;
    if (l && !following) {
      if (Date.now() - l.at < 25000 && ms - l.start > 15000 && Math.abs(ms - l.landed) < 90000) {
        learning.current = { ...l, landed: ms };
        p.current.onIntro?.(sel.media.id, { start: l.start, length: Math.round(ms - l.start) });
      } else if (Date.now() - l.at >= 25000) learning.current = null;
    }
    target.current.pos = Math.max(0, ms);
    target.current.at = performance.now();
    if (!ready.current) return;
    try { yt ? ytp.current?.seekTo?.(ms / 1000, true) : (video().currentTime = ms / 1000); } catch {}
    setPos(ms);
  };
  const sync = (ms, shouldPlay) => {
    target.current = { pos: ms, playing: shouldPlay, at: performance.now() };
    if (!ready.current) return;
    const far = Math.abs(now() - ms) > (shouldPlay ? (yt ? 500 : 900) : 150);
    const running = yt ? [1, 3].includes(ytp.current?.getPlayerState?.()) : !video().paused;
    if (!far && running === shouldPlay) return;
    quietUntil.current = Date.now() + 650;
    if (far) seek(ms);
    if (shouldPlay) running || play(); else running && pause();
  };
  useImperativeHandle(ref, () => ({ position: now, duration, playing: isPlaying, play, pause, seek, sync }));

  const report = useCallback(() => {
    p.current.onProgress?.(now(), duration(), sel, inCredits());
    if (!p.current.following || Date.now() > quietUntil.current) p.current.onChange?.();
  }, [sel]);

  // ---------- load ----------
  useEffect(() => {
    let dead = false, cleanup = null;
    setError(''); setLoading(true); setBlocked(false); setStalled(false); setLevels([]); setAudios([]); setDirectUrl('');
    ready.current = false;
    target.current = { pos: p.current.start || 0, playing: p.current.playing !== false, at: performance.now() };
    const fail = (msg) => { if (dead) return; setLoading(false); setError(msg); p.current.onError?.(msg); };

    (async () => {
      if (yt) {
        const YT = await loadYouTube();
        if (dead || !ytBox.current) return;
        const div = document.createElement('div');
        ytBox.current.appendChild(div);
        ytp.current = new YT.Player(div, {
          host: 'https://www.youtube-nocookie.com',
          videoId: sel.source.ytId || sel.media.id,
          width: '100%', height: '100%',
          playerVars: { playsinline: 1, controls: 1, rel: 0, modestbranding: 1, enablejsapi: 1, origin: location.origin, autoplay: target.current.playing ? 1 : 0 },
          events: {
            onReady: () => {
              if (dead) return;
              ready.current = true; setLoading(false);
              const t = expected();
              if (t > 150) ytp.current.seekTo(t / 1000, true);
              target.current.playing && play();
            },
            onStateChange: (e) => {
              if (dead) return;
              if (e.data === 1) { setBlocked(false); setLoading(false); setPlaying(true); } else setPlaying(false);
              if (e.data === 3) setLoading(true); else if (e.data !== -1) setLoading(false);
              if (e.data === 1 && p.current.following) sync(expected(), target.current.playing);
              report();
              if (e.data === 0) p.current.onEnded?.();
            },
            onAutoplayBlocked: () => { setBlocked(true); setLoading(false); },
            onError: (e) => fail(YT_ERRORS[e.data] || 'Este vídeo não está disponível no player do YouTube.'),
          },
        });
        return;
      }
      const v = video();
      mount.current?.appendChild(v);
      let url;
      try { url = streamUrl(sel.source, profile); } catch (e) { fail(e.message); return; }
      setDirectUrl(url);
      const nativeHls = !!v.canPlayType('application/vnd.apple.mpegurl');
      let triedHls = false;
      const useHls = async () => {
        triedHls = true;
        const Hls = (await import('hls.js')).default;
        if (dead) return;
        if (!Hls.isSupported()) { fail('Este navegador não toca HLS. Abra no app Android ou no VLC.'); return; }
        const h = new Hls({ maxBufferLength: 30, capLevelToPlayerSize: true, enableWorker: true });
        hls.current = h;
        h.on(Hls.Events.MANIFEST_PARSED, (_, d) => setLevels(d.levels.map((l, i) => ({ i, h: l.height, br: l.bitrate }))));
        h.on(Hls.Events.AUDIO_TRACKS_UPDATED, (_, d) => setAudios(d.audioTracks.map((a, i) => ({ i, name: a.name || langLabel(a.lang || '') || 'Áudio ' + (i + 1) }))));
        h.on(Hls.Events.ERROR, (_, d) => {
          if (!d.fatal) return;
          if (d.type === Hls.ErrorTypes.MEDIA_ERROR) { h.recoverMediaError(); return; }
          fail(d.response?.code ? `A fonte recusou a conexão (${d.response.code}). Ela pode ter expirado.` : 'A fonte HLS falhou. Verifique a conexão ou escolha outra fonte.');
        });
        h.loadSource(url);
        h.attachMedia(v);
      };
      const onMeta = () => {
        if (dead) return;
        ready.current = true; setLoading(false); setDur(duration());
        const t = expected();
        if (t > 150) seek(t);
        if (target.current.playing) play();
        if (v.audioTracks && v.audioTracks.length > 1) setAudios(Array.from(v.audioTracks).map((a, i) => ({ i, name: a.label || langLabel(a.language || '') || 'Áudio ' + (i + 1) })));
      };
      const onErr = () => {
        const code = v.error?.code;
        if (!code || dead) return;
        if (code === 4 && !triedHls && !nativeHls) { useHls(); return; }
        fail(code === 4 ? 'Formato ou codec incompatível com este navegador. Escolha outra fonte (MP4/HLS) ou abra em outro app pelo botão Transmitir.'
          : code === 2 ? 'A fonte parou de responder. Ela pode ter expirado.' : code === 3 ? 'Falha ao decodificar este vídeo. Tente outra qualidade.' : 'Não foi possível carregar esta fonte. Escolha outra.');
      };
      v.addEventListener('loadedmetadata', onMeta);
      v.addEventListener('error', onErr);
      cleanup = () => { v.removeEventListener('loadedmetadata', onMeta); v.removeEventListener('error', onErr); };
      v.poster = secure(sel.media.background || sel.media.poster || '');
      if (isM3u8(sel.source.url || url) && !nativeHls) await useHls();
      else { v.src = url; v.load(); }
    })().catch((e) => fail(e?.message || 'Não foi possível abrir este vídeo.'));

    return () => {
      dead = true;
      ready.current = false;
      cleanup?.();
      hls.current?.destroy(); hls.current = null;
      try { ytp.current?.destroy?.(); } catch {}
      ytp.current = null;
      if (ytBox.current) ytBox.current.replaceChildren();
      if (!yt) {
        const v = video();
        v.pause();
        v.removeAttribute('src');
        v.querySelectorAll('track').forEach((t) => t.remove());
        try { v.load(); } catch {}
        v.remove();
      }
    };
  }, [selKey(sel), attempt]);

  // ---------- video events ----------
  useEffect(() => {
    if (yt) return;
    const v = video();
    const on = {
      play: () => { setBlocked(false); setPlaying(true); report(); },
      pause: () => { setPlaying(false); report(); },
      playing: () => { setLoading(false); setStalled(false); setPlaying(true); setBlocked(false); if (p.current.following) sync(expected(), target.current.playing); report(); },
      waiting: () => { setLoading(true); report(); },
      canplay: () => setLoading(false),
      seeked: () => report(),
      timeupdate: () => { if (!scrubRef.current) setPos(v.currentTime * 1000); },
      durationchange: () => setDur(duration()),
      progress: () => { try { const b = v.buffered; for (let i = 0; i < b.length; i++) if (b.start(i) <= v.currentTime + 1 && b.end(i) >= v.currentTime) { setBuffered(b.end(i) * 1000); break; } } catch {} },
      ratechange: () => setSpeed(v.playbackRate),
      ended: () => { report(); p.current.onEnded?.(); },
      webkitbeginfullscreen: () => v.querySelectorAll('track').forEach((t) => t.track && (t.track.mode = 'showing')),
      webkitendfullscreen: () => v.querySelectorAll('track').forEach((t) => t.track && (t.track.mode = 'hidden')),
      webkitcurrentplaybacktargetiswirelesschanged: () => setWireless(!!v.webkitCurrentPlaybackTargetIsWireless),
      webkitplaybacktargetavailabilitychanged: (e) => setAirplay(e.availability === 'available'),
    };
    Object.entries(on).forEach(([k, f]) => v.addEventListener(k, f));
    let watchId = null;
    if (remoteSupported(v)) {
      v.remote.watchAvailability((a) => setRemoteOk(a)).then((id) => (watchId = id)).catch(() => setRemoteOk(false));
      const st = () => setRemote(v.remote.state);
      v.remote.addEventListener('connecting', st); v.remote.addEventListener('connect', st); v.remote.addEventListener('disconnect', st);
      on._remote = st;
    }
    return () => {
      Object.entries(on).forEach(([k, f]) => k !== '_remote' && v.removeEventListener(k, f));
      if (on._remote) ['connecting', 'connect', 'disconnect'].forEach((k) => v.remote.removeEventListener(k, on._remote));
      if (watchId != null) v.remote.cancelWatchAvailability(watchId).catch(() => {});
    };
  }, [selKey(sel), yt]);
  const scrubRef = useRef(false);
  scrubRef.current = scrub;

  // YouTube has no time events: poll.
  useEffect(() => {
    if (!yt) return;
    const id = setInterval(() => { if (ready.current) { setPos(now()); setDur(duration()); } }, 500);
    return () => clearInterval(id);
  }, [yt, selKey(sel)]);

  // Progress every 5 s and when the page goes away.
  useEffect(() => {
    const save = () => ready.current && p.current.onProgress?.(now(), duration(), sel, inCredits());
    const id = setInterval(save, 5000);
    const vis = () => save();
    window.addEventListener('pagehide', save);
    document.addEventListener('visibilitychange', vis);
    return () => { clearInterval(id); save(); window.removeEventListener('pagehide', save); document.removeEventListener('visibilitychange', vis); };
  }, [selKey(sel)]);

  // Stalled loading hint.
  useEffect(() => {
    setStalled(false);
    if (!loading || error || blocked) return;
    const id = setTimeout(() => setStalled(true), 15000);
    return () => clearTimeout(id);
  }, [loading, error, blocked, attempt, selKey(sel)]);
  // Buffering for a while after it already played: offer another source.
  useEffect(() => {
    setStallChip(false);
    if (!loading || error || blocked || !ready.current) return;
    const id = setTimeout(() => setStallChip(true), 7000);
    return () => clearTimeout(id);
  }, [loading, error, blocked, selKey(sel)]);

  // ---------- subtitles ----------
  const pref = settings.subLang || 'por';
  const liveKey = useRef('');
  const subPicked = useRef(false);
  const searching = useRef('idle');
  const searchSubs = useCallback(async (auto) => {
    if (yt || searching.current !== 'idle') return;
    const key = selKey(sel);
    searching.current = 'loading'; setSubsSearch('loading');
    let found = [];
    try { found = await findSubtitles(sel.media, sel.videoId, profile); } catch {}
    if (liveKey.current !== key) return;
    searching.current = 'done'; setSubsSearch('done');
    setExtraSubs(found);
    if (auto && !subPicked.current && pref !== 'off') {
      const m = found.find((s) => langMatches(s.lang || '', pref));
      if (m) setSubUrl(m.url);
    }
  }, [selKey(sel), yt]);
  useEffect(() => {
    liveKey.current = selKey(sel);
    subPicked.current = false; searching.current = 'idle';
    setExtraSubs([]); setSubsSearch('idle'); setLangTab(null); setSubDelay(0);
    const m = pref === 'off' ? null : subs.find((s) => langMatches(s.lang || '', pref));
    setSubUrl(m?.url || '');
    // No subtitle in your language came with the source: look for one in the background.
    if (pref !== 'off' && !m && !yt) searchSubs(true);
  }, [selKey(sel)]);
  const chooseSub = (url) => { subPicked.current = true; setSubErr(''); setSubUrl(url); };
  useEffect(() => {
    setCues([]); setSubErr(''); setSubLoading(false);
    const s = allSubs.find((x) => x.url === subUrl);
    if (!subUrl || !s) return;
    const ac = new AbortController();
    setSubLoading(true);
    loadSubtitle(s.url, ac.signal).then((c) => {
      setSubLoading(false);
      if (!c.length) throw Error('vazia');
      setCues(c);
      if (!yt) {
        const v = video();
        v.querySelectorAll('track').forEach((t) => t.remove());
        const t = document.createElement('track');
        t.kind = 'subtitles'; t.label = langLabel(s.lang); t.srclang = (s.lang || 'und').slice(0, 3); t.src = vttUrl(c);
        v.appendChild(t);
        setTimeout(() => t.track && (t.track.mode = 'hidden'), 0);
      }
    }).catch(() => {
      if (ac.signal.aborted) return;
      setSubLoading(false);
      setSubErr('Essa legenda não abriu. Escolha outra.');
      if (subPicked.current) p.current.onError?.('Essa legenda não abriu. Escolha outra.');
      setSubUrl('');
    });
    return () => ac.abort();
  }, [subUrl, selKey(sel)]);
  const subText = useMemo(() => (cues.length ? cueAt(cues, pos - subDelay) : ''), [cues, pos, subDelay]);
  const fams = useMemo(() => [...new Set(allSubs.map((s) => langFamily(s.lang)))].sort((a, b) => familyOrder(a) - familyOrder(b)), [allSubs]);
  const tab = langTab ?? (fams.includes(prefFamily(pref)) ? prefFamily(pref) : 'all');
  const listed = tab === 'all' ? allSubs : allSubs.filter((s) => langFamily(s.lang) === tab);
  const openTracks = () => { setMenu('tracks'); if (subsSearch === 'idle') searchSubs(false); };
  const openSources = (filter) => { setMenu(null); setStallChip(false); p.current.onSources?.(filter); };

  // ---------- chrome visibility ----------
  const poke = useCallback(() => setUi(true), []);
  useEffect(() => {
    if (!ui || !playing || menu || scrub || castOpen || locked) return;
    const id = setTimeout(() => setUi(false), 3200);
    return () => clearTimeout(id);
  }, [ui, playing, menu, scrub, castOpen, locked, pos > 0]);
  useEffect(() => { if (!resumeChip) return; const id = setTimeout(() => setResumeChip(false), 7000); return () => clearTimeout(id); }, [resumeChip]);

  // ---------- gestures ----------
  const taps = useRef({ t: 0, x: 0, timer: 0 });
  const onTap = (e) => {
    if (locked) { setUi((u) => !u); return; }
    const r = box.current.getBoundingClientRect();
    const x = (e.clientX - r.left) / r.width;
    const t = performance.now();
    const last = taps.current;
    if (t - last.t < 280 && Math.abs(x - last.x) < 0.25) {
      clearTimeout(last.timer);
      last.t = t;
      if (following) return;
      if (x < 0.36) { seek(Math.max(0, now() - skip)); setRipple({ side: 'l', k: t }); }
      else if (x > 0.64) { seek(Math.min(duration() || Infinity, now() + skip)); setRipple({ side: 'r', k: t }); }
      else (isPlaying() ? pause() : play());
      return;
    }
    last.t = t; last.x = x;
    last.timer = setTimeout(() => { setUi((u) => !u); setMenu(null); }, 240);
  };
  useEffect(() => { if (!ripple) return; const id = setTimeout(() => setRipple(null), 600); return () => clearTimeout(id); }, [ripple]);

  // ---------- keyboard ----------
  useEffect(() => {
    if (mode !== 'full') return;
    const k = (e) => {
      if (e.target.closest?.('input,textarea,select') || document.querySelector('.scrim')) return;
      if (e.key === ' ' || e.key === 'k') { e.preventDefault(); if (!following) isPlaying() ? pause() : play(); }
      else if (e.key === 'ArrowLeft' && !following) seek(Math.max(0, now() - skip));
      else if (e.key === 'ArrowRight' && !following) seek(now() + skip);
      else if (e.key === 'f') toggleFullscreen();
      else if (e.key === 'Escape' && !document.fullscreenElement) p.current.onClose?.();
      else return;
      poke();
    };
    window.addEventListener('keydown', k);
    return () => window.removeEventListener('keydown', k);
  }, [mode, following]);

  // ---------- actions ----------
  const [isFs, setIsFs] = useState(false);
  useEffect(() => {
    const f = () => setIsFs(!!(document.fullscreenElement || document.webkitFullscreenElement));
    document.addEventListener('fullscreenchange', f); document.addEventListener('webkitfullscreenchange', f);
    return () => { document.removeEventListener('fullscreenchange', f); document.removeEventListener('webkitfullscreenchange', f); };
  }, []);
  const toggleFullscreen = () => {
    const el = box.current?.closest('.dock') || box.current;
    if (document.fullscreenElement || document.webkitFullscreenElement) {
      (document.exitFullscreen || document.webkitExitFullscreen)?.call(document);
      return;
    }
    const req = el.requestFullscreen || el.webkitRequestFullscreen;
    if (req) {
      Promise.resolve(req.call(el)).then(() => screen.orientation?.lock?.('landscape').catch(() => {})).catch(() => {});
    } else if (!yt && video().webkitEnterFullscreen) {
      video().webkitEnterFullscreen();
    }
  };
  const canPip = !yt && (document.pictureInPictureEnabled || video().webkitSupportsPresentationMode?.('picture-in-picture'));
  const pip = () => {
    const v = video();
    if (document.pictureInPictureElement) document.exitPictureInPicture().catch(() => {});
    else if (v.requestPictureInPicture && document.pictureInPictureEnabled) v.requestPictureInPicture().catch(() => p.current.onError?.('Picture-in-picture indisponível agora.'));
    else v.webkitSetPresentationMode?.(v.webkitPresentationMode === 'picture-in-picture' ? 'inline' : 'picture-in-picture');
  };
  const setRate = (r) => { if (yt) ytp.current?.setPlaybackRate?.(r); else video().playbackRate = r; setSpeed(r); setMenu(null); };
  const chooseLevel = (i) => { if (hls.current) hls.current.currentLevel = i; setLevel(i); setMenu(null); };
  const chooseAudio = (i) => {
    if (hls.current) hls.current.audioTrack = i;
    else { const t = video().audioTracks; if (t) for (let j = 0; j < t.length; j++) t[j].enabled = j === i; }
    setAudio(i);
  };

  // Next episode countdown after the end.
  const next = props.next;
  const ended = useRef(false);
  useEffect(() => { ended.current = false; setNextIn(null); }, [selKey(sel)]);
  useEffect(() => {
    if (!next || following || !settings.autoNext || !dur || dur - pos > 1200 || ended.current) return;
    if (!playing && pos > 0 && dur - pos < 1200) { ended.current = true; setNextIn(Date.now()); }
  }, [pos, dur, playing, next, following]);
  useEffect(() => {
    if (!nextIn) return;
    const id = setTimeout(() => { setNextIn(null); p.current.next?.go(); }, 6000);
    return () => clearTimeout(id);
  }, [nextIn]);

  // ---------- skip opening / recap / ending ----------
  const skipMode = settings.skipIntro || 'button';
  const episode = !yt && isEpisode(sel);
  const longEnough = dur > 60000;
  useEffect(() => {
    if (!episode || skipMode === 'off' || !longEnough) return;
    const ac = new AbortController();
    skipSegments(props.meta || sel.media, sel.videoId, dur, ac.signal).then((s) => !ac.signal.aborted && setSkips(s)).catch(() => {});
    return () => ac.abort();
  }, [longEnough, episode, skipMode]);
  const introMark = (profile.intros || {})[sel.media.id];
  let offer = null;
  if (episode && skipMode !== 'off' && !following && ready.current && !error && mode !== 'mini') {
    const seg = skips.find((s) => pos >= s.start - 1000 && pos < s.end - 1500);
    if (seg) {
      const key = seg.type + seg.start;
      if (seg.type === 'ed') offer = dur && seg.end >= dur - 20000 && next ? { label: 'Próximo episódio', next: true, key } : { label: 'Pular encerramento', target: seg.end, key };
      else offer = { label: seg.type === 'recap' ? 'Pular resumo' : 'Pular abertura', target: seg.end, key, auto: true };
    } else if (!skips.some((s) => s.type === 'op') && (!dur || dur > 480000)) {
      if (introMark) {
        const end = introMark.start + introMark.length;
        if (pos >= Math.max(0, introMark.start - 30000) && pos < end - 3000 && pos < 900000) offer = { label: 'Pular abertura', target: end, key: 'learned', learned: true };
      }
      if (!offer && !skipTaken.current && pos >= 3000 && pos < 600000) offer = { label: 'Pular abertura', guess: true, key: 'guess' };
    }
  }
  useEffect(() => {
    if (!offer?.auto || skipMode !== 'auto' || autoDone.current.has(offer.key)) return;
    autoDone.current.add(offer.key);
    seek(offer.target);
    p.current.onToast?.(offer.label === 'Pular resumo' ? 'Resumo pulado.' : 'Abertura pulada.', 'info');
  }, [offer?.key]);
  const takeSkip = () => {
    if (!offer) return;
    if (offer.next) { next?.go(); return; }
    const here = now();
    const to = offer.guess ? here + (introMark?.length || (settings.introSeconds || 85) * 1000) : offer.target;
    learning.current = null;
    skipTaken.current = true;
    seek(to);
    if (offer.guess || offer.learned) {
      const start = Math.round(offer.learned ? introMark.start : here);
      learning.current = { start, landed: to, at: Date.now() };
      p.current.onIntro?.(sel.media.id, { start: Math.round(start), length: Math.round(to - start) });
    }
    poke();
  };
  const showSkip = !!offer && !(offer.guess && !(ui || !playing)) && !nextIn && !locked;

  const ep = episodeOf(sel.videoId);
  const subtitle = [ep?.label, sel.source.ytId ? 'YouTube' : (sel.source.name || '').split('\n')[0]].filter(Boolean).join(' · ');
  const casting = remote === 'connected' || wireless;
  const castable = !yt;
  const subPx = (SUB_PX[subSize] || 19) * (mode === 'inline' ? 0.82 : 1);
  const showChrome = yt || ui || !playing || !!error || blocked;

  return (
    <div ref={box} className={'player' + (fill ? ' fill' : '') + (yt ? ' yt-mode' : '') + (showChrome ? ' ui' : '') + (showSkip ? ' has-skip' : '')} onPointerMove={(e) => e.pointerType === 'mouse' && poke()}>
      {yt ? <div className="yt" ref={ytBox} /> : <div ref={mount} style={{ position: 'absolute', inset: 0 }} />}
      {casting && (
        <div className="casting-layer">
          <div><div className="radar"><Icon name="cast" size={34} /></div><b>Transmitindo para a TV</b><p className="muted small" style={{ margin: '4px 0 0' }}>Os controles daqui comandam o vídeo na TV.</p></div>
        </div>
      )}
      {!yt && <div className="tap" onPointerUp={(e) => e.pointerType !== 'mouse' || e.button === 0 ? onTap(e) : null} />}
      {!yt && subText && (
        <div className="subs" style={{ fontSize: subPx }}><span>{subText}</span></div>
      )}
      {ripple && <div key={ripple.k} className={'ripple ' + ripple.side}><span><Icon name={ripple.side === 'l' ? 'replay' : 'fwd'} size={26} />{settings.skip || 10}s</span></div>}

      <div className={'chrome' + (showChrome ? '' : ' hide')}>
        <div className="p-top">
          {mode !== 'mini' && !(mode === 'inline' && following) && (
            <button className="p-btn" aria-label={mode === 'inline' ? 'Fechar vídeo' : 'Voltar'} onClick={() => (mode === 'full' && inRoom ? p.current.onCollapse?.() : p.current.onClose?.())}>
              <Icon name={mode === 'full' && inRoom ? 'down' : mode === 'inline' ? 'close' : 'back'} />
            </button>
          )}
          <div className="t"><b>{sel.media.name}</b>{subtitle && <span className="clamp1">{subtitle}</span>}</div>
          {!locked && mode !== 'mini' && (
            <>
              <button className={'p-btn' + (casting ? ' on' : '')} aria-label="Transmitir" onClick={() => { setCastOpen(true); setMenu(null); }}><Icon name="cast" /></button>
              {!yt && <button className={'p-btn' + (subUrl ? ' on' : '')} aria-label="Áudio e legendas" data-test="cc-btn" onClick={() => (menu === 'tracks' ? setMenu(null) : openTracks())}><Icon name="cc" /></button>}
              {canPip && <button className="p-btn p-hide-inline" aria-label="Picture-in-picture" onClick={pip}><Icon name="pip" /></button>}
              {!yt && <button className="p-btn" aria-label="Mais opções" onClick={() => setMenu(menu === 'more' ? null : 'more')}><Icon name="more" /></button>}
            </>
          )}
          {mode === 'mini' && (
            <button className="p-btn keep" aria-label="Abrir" onClick={() => p.current.onExpand?.()}><Icon name="expand" size={18} /></button>
          )}
        </div>

        {!yt && !locked && !error && !following && !(loading && !ready.current) && (
          <div className="p-mid">
            {!following && <button className="p-skip" aria-label={'Voltar ' + (settings.skip || 10) + ' segundos'} onClick={() => { seek(Math.max(0, now() - skip)); poke(); }}><Icon name="replay" size={30} /><small>{settings.skip || 10}</small></button>}
            <button className="p-play" aria-label={playing ? 'Pausar' : 'Reproduzir'} disabled={following} style={following ? { opacity: 0.85 } : null}
              onClick={() => { if (following) return; isPlaying() ? pause() : play(); poke(); }}>
              {loading ? <Spinner /> : <Icon name={playing ? 'pause' : 'play'} size={28} />}
            </button>
            {!following && <button className="p-skip fwd" aria-label={'Avançar ' + (settings.skip || 10) + ' segundos'} onClick={() => { seek(now() + skip); poke(); }}><Icon name="fwd" size={30} /><small>{settings.skip || 10}</small></button>}
          </div>
        )}

        {resumeChip && !yt && !error && (
          <div className="p-resume">
            <button className="p-chip" onClick={() => { seek(0); setResumeChip(false); }}><Icon name="replay" size={15} />Continuando de {fmtTime(props.start || 0)} · <b>Do início</b></button>
          </div>
        )}
        {stallChip && !error && p.current.onSources && (
          <div className="p-stall">
            <button className="p-chip" data-test="stall-chip" onClick={() => openSources()}><Icon name="layers" size={15} />Travando? <b>Trocar fonte</b></button>
          </div>
        )}
        {following && !error && (
          <div className="p-guest"><span className="p-chip"><Icon name="crown" size={15} />O anfitrião comanda o play</span></div>
        )}

        {!yt && (
          <div className="p-bottom">
            <div className="p-times"><span>{fmtTime(pos)}</span><span>{dur ? fmtTime(dur) : '--:--'}</span></div>
            <SeekBar pos={pos} dur={dur} buffered={buffered} locked={locked || following} onScrub={setScrub} onSeek={(v) => { seek(v); poke(); }} />
            <div className="p-row">
              <button className={'p-btn' + (locked ? ' on' : '')} aria-label={locked ? 'Desbloquear' : 'Bloquear toques'} onClick={() => setLocked(!locked)}><Icon name={locked ? 'lock' : 'unlock'} size={19} /></button>
              {!locked && (
                <>
                  <button className="txt" onClick={() => setMenu(menu === 'speed' ? null : 'speed')} disabled={following}>{speed}x</button>
                  <button className="p-btn p-hide-inline" aria-label="Ajustar à tela" onClick={() => setFill(!fill)}><Icon name="aspect" size={19} /></button>
                  {p.current.onSources && <button className="txt" data-test="sources-btn" onClick={() => openSources()}><Icon name="layers" size={16} />Fontes</button>}
                  <div className="grow" />
                  {next && !following && <button className="txt" onClick={() => next.go()}><Icon name="next" size={16} />Próximo</button>}
                  {mode === 'inline'
                    ? <button className="p-btn" aria-label="Tela cheia" onClick={() => p.current.onExpand?.()}><Icon name="expand" size={19} /></button>
                    : <button className="p-btn" aria-label="Tela cheia" onClick={toggleFullscreen}><Icon name={isFs ? 'shrink' : 'expand'} size={19} /></button>}
                </>
              )}
            </div>
          </div>
        )}
        {yt && mode === 'inline' && (
          <div style={{ position: 'absolute', right: 8, bottom: 52 }}><button className="p-btn" aria-label="Tela cheia" onClick={() => p.current.onExpand?.()}><Icon name="expand" size={19} /></button></div>
        )}

        {menu === 'speed' && (
          <div className="p-menu" style={{ top: 'auto', bottom: 'calc(var(--sab) + 60px)', left: 'calc(var(--sal) + 10px)', right: 'auto', width: 200 }} onPointerUp={(e) => e.stopPropagation()}>
            <h4>Velocidade</h4>
            {SPEEDS.map((r) => <button key={r} className={speed === r ? 'on' : ''} onClick={() => setRate(r)}><span className="grow">{r === 1 ? 'Normal' : r + 'x'}</span>{speed === r && <Icon name="check" size={17} />}</button>)}
          </div>
        )}
        {menu === 'more' && (
          <div className="p-menu" onPointerUp={(e) => e.stopPropagation()}>
            {levels.length > 1 && (
              <>
                <h4>Qualidade</h4>
                <button className={level < 0 ? 'on' : ''} onClick={() => chooseLevel(-1)}><span className="grow">Automática</span>{level < 0 && <Icon name="check" size={17} />}</button>
                {[...levels].sort((a, b) => b.h - a.h).map((l) => <button key={l.i} className={level === l.i ? 'on' : ''} onClick={() => chooseLevel(l.i)}><span className="grow">{l.h ? l.h + 'p' : Math.round(l.br / 1000) + ' kbps'}</span>{level === l.i && <Icon name="check" size={17} />}</button>)}
              </>
            )}
            <h4>Vídeo</h4>
            <button onClick={openTracks}><Icon name="cc" size={18} /><span className="grow">Áudio e legendas</span></button>
            <button onClick={() => { setFill(!fill); setMenu(null); }}><Icon name="aspect" size={18} /><span className="grow">{fill ? 'Mostrar inteiro' : 'Preencher a tela'}</span></button>
            {isIOS && video().webkitEnterFullscreen && <button onClick={() => { setMenu(null); video().webkitEnterFullscreen(); }}><Icon name="expand" size={18} /><span className="grow">Tela cheia do iPhone</span></button>}
            {p.current.onSources && <button onClick={() => openSources()}><Icon name="layers" size={18} /><span className="grow">Trocar de fonte</span></button>}
          </div>
        )}
      </div>

      <div className="p-center">
        {loading && !error && !blocked && (!ready.current || stalled || following || locked || !showChrome) && (
          <div className="p-msg">
            <Spinner />
            <b style={{ fontSize: 14 }}>{stalled ? 'O servidor de vídeo está demorando…' : ready.current ? 'Carregando…' : sel.source.infoHash ? 'Conectando ao torrent…' : 'Preparando seu vídeo…'}</b>
            {stalled && <p className="small" style={{ margin: 0, maxWidth: 300 }}>{sel.source.infoHash ? 'Poucas pessoas compartilhando esse torrent. Outra fonte pode abrir mais rápido.' : 'Essa fonte está lenta. Tente de novo ou escolha outra.'}</p>}
            {stalled && (
              <div className="row wrap" style={{ justifyContent: 'center', pointerEvents: 'auto' }}>
                <Btn kind="secondary" size="sm" icon="refresh" onClick={() => setAttempt((a) => a + 1)}>Tentar de novo</Btn>
                {p.current.onSources && <Btn size="sm" icon="layers" data-test="slow-switch" onClick={() => openSources()}>Trocar fonte</Btn>}
              </div>
            )}
          </div>
        )}
        {blocked && !error && (
          <div className="p-msg">
            <button className="p-play" onClick={() => { quietUntil.current = 0; setBlocked(false); play(); }} aria-label="Tocar"><Icon name="play" size={28} /></button>
            <b style={{ fontSize: 14 }}>Toque para reproduzir</b>
          </div>
        )}
        {error && (
          <div className="p-msg">
            <div className="ib"><Icon name="info" size={24} /></div>
            <b>Vamos tentar outra fonte?</b>
            <p>{error}</p>
            {following && <p className="small" style={{ marginTop: -4 }}>Peça ao anfitrião para trocar a fonte da sala.</p>}
            <div className="row wrap" style={{ justifyContent: 'center' }}>
              <Btn size="sm" icon="refresh" onClick={() => setAttempt((a) => a + 1)}>Tentar de novo</Btn>
              {p.current.onSources && <Btn size="sm" kind="secondary" icon="layers" onClick={() => openSources()}>Outras fontes</Btn>}
              {yt && <a className="btn secondary sm" target="_blank" rel="noopener noreferrer" href={'https://www.youtube.com/watch?v=' + (sel.source.ytId || sel.media.id)}>Abrir no YouTube</a>}
              {!yt && directUrl && <Btn size="sm" kind="secondary" icon="openext" onClick={() => setCastOpen(true)}>Abrir em outro app</Btn>}
            </div>
          </div>
        )}
        {nextIn && next && (
          <div className="p-next" data-test="next-card">
            <div className="eyebrow">Próximo episódio</div>
            <b className="clamp2" style={{ display: 'block', marginTop: 4 }}>{next.label}</b>
            <div className="ring"><i style={{ animationDuration: '6s' }} /></div>
            <div className="row"><Btn size="xs" icon="play" onClick={() => { setNextIn(null); next.go(); }}>Assistir</Btn><Btn size="xs" kind="secondary" onClick={() => setNextIn(null)}>Cancelar</Btn></div>
          </div>
        )}
      </div>

      {showSkip && (
        <button key={offer.key} className="p-skipbtn" data-test="skip-btn" onPointerUp={(e) => e.stopPropagation()} onClick={takeSkip}>
          {offer.label}<Icon name={offer.next ? 'next' : 'forward'} size={17} />
        </button>
      )}

      <Sheet open={menu === 'tracks'} onClose={() => setMenu(null)} title="Áudio e legendas">
        <div className="tracks" data-test="tracks-sheet" onPointerUp={(e) => e.stopPropagation()}>
          <h4>Idioma do áudio</h4>
          {audios.length > 1 ? (
            <div className="chips">
              {audios.map((a) => <button key={a.i} className={'chip' + (audio === a.i ? ' on' : '')} onClick={() => chooseAudio(a.i)}>{a.name}</button>)}
            </div>
          ) : (
            <p className="muted small" style={{ margin: '0 2px 8px' }}>Esta fonte tem um só idioma de áudio.</p>
          )}
          {p.current.onSources && (
            <button className="item" data-test="dub-sources" onClick={() => openSources('pt')}>
              <span className="ico"><Icon name="layers" /></span>
              <span className="grow"><b className="h3">Quer outro idioma?</b><div className="muted small">Ver fontes dubladas em português</div></span>
              <Icon name="arrow" size={18} />
            </button>
          )}

          <h4>Legendas</h4>
          {fams.length > 1 && (
            <div className="chips">
              <button className={'chip' + (tab === 'all' ? ' on' : '')} onClick={() => setLangTab('all')}>Todas</button>
              {fams.map((f) => <button key={f} className={'chip' + (tab === f ? ' on' : '')} onClick={() => setLangTab(f)}>{familyLabel(f)}</button>)}
            </div>
          )}
          <div className="list">
            <button className={'item' + (!subUrl ? ' on' : '')} onClick={() => chooseSub('')}>
              <span className="grow"><b className="h3">Desligada</b></span>{!subUrl && <Icon name="check" size={18} color="var(--mint)" />}
            </button>
            {listed.map((s) => (
              <button key={s.url} className={'item' + (subUrl === s.url ? ' on' : '')} onClick={() => chooseSub(s.url)}>
                <span className="grow" style={{ minWidth: 0 }}>
                  <b className="h3">{langLabel(s.lang)}</b>
                  {s.name && <div className="muted small clamp1">{s.name}</div>}
                </span>
                {subUrl === s.url && (subLoading ? <Spinner /> : <Icon name="check" size={18} color="var(--mint)" />)}
              </button>
            ))}
          </div>
          {subsSearch === 'loading' && <div className="row muted small" style={{ margin: '10px 4px' }}><Spinner />Buscando mais legendas…</div>}
          {subsSearch === 'done' && !allSubs.length && <p className="muted small" style={{ margin: '10px 4px' }}>Nenhuma legenda encontrada para este vídeo.</p>}
          {subErr && <p className="small" style={{ color: 'var(--danger)', margin: '8px 4px' }}>{subErr}</p>}

          <h4>Tamanho da legenda</h4>
          <div className="chips">
            {Object.keys(SUB_PX).map((k) => <button key={k} className={'chip' + (subSize === k ? ' on' : '')} onClick={() => { setSubSize(k); p.current.onSettings?.({ subSize: k }); }}>{k}</button>)}
          </div>
          <h4>Sincronia da legenda</h4>
          <div className="chips">
            {DELAYS.map((d) => <button key={d} className={'chip' + (subDelay === d ? ' on' : '')} onClick={() => setSubDelay(d)}>{d === 0 ? 'Normal' : (d > 0 ? '+' : '') + d / 1000 + 's'}</button>)}
          </div>
        </div>
      </Sheet>

      <CastSheet open={castOpen} onClose={() => setCastOpen(false)} yt={yt} sel={sel} url={directUrl} castable={castable}
        airplay={airplay} remoteOk={remoteOk} remote={remote} wireless={wireless} usingHls={!!hls.current} onError={props.onError} />
    </div>
  );
});

function CastSheet({ open, onClose, yt, sel, url, airplay, remoteOk, remote, wireless, usingHls, onError }) {
  const v = sharedVideo();
  const hand = handoffTargets(url, sel.media.name);
  const airplayApi = airplaySupported();
  const remoteApi = remoteSupported(v);
  const copy = async () => {
    try { await navigator.clipboard.writeText(url); onError?.('Link do vídeo copiado.', 'ok'); } catch { onError?.('Não foi possível copiar.'); }
  };
  return (
    <Sheet open={open} onClose={onClose} title="Transmitir" subtitle={yt ? 'Vídeos do YouTube transmitem pelo app oficial do YouTube.' : 'Mande para a TV pela rede Wi-Fi ou abra o vídeo em outro app.'}>
      <div className="list">
        {yt && (
          <a className="item" href={'https://www.youtube.com/watch?v=' + (sel.source.ytId || sel.media.id)} target="_blank" rel="noopener noreferrer">
            <span className="ico"><Icon name="youtube" /></span><span className="grow"><b className="h3">Abrir no YouTube</b><div className="muted small">Use o botão de transmitir do app do YouTube</div></span><Icon name="arrow" size={18} />
          </a>
        )}
        {!yt && airplayApi && (
          <button className="item" onClick={() => { onClose(); v.webkitShowPlaybackTargetPicker?.(); }}>
            <span className="ico"><Icon name="tv" /></span>
            <span className="grow"><b className="h3">AirPlay</b><div className="muted small">{wireless ? 'Transmitindo agora' : airplay ? 'Apple TV e Smart TVs com AirPlay' : 'Nenhum aparelho AirPlay encontrado ainda'}</div></span>
            {wireless ? <Icon name="check" size={18} color="var(--mint)" /> : <Icon name="arrow" size={18} />}
          </button>
        )}
        {!yt && remoteApi && (
          <button className="item" disabled={usingHls} style={usingHls ? { opacity: 0.5 } : null} onClick={() => {
            v.remote.prompt().then(onClose).catch((e) => e?.name !== 'AbortError' && onError?.(e?.name === 'NotFoundError' ? 'Nenhuma TV encontrada na rede.' : 'Não foi possível transmitir esta fonte.'));
          }}>
            <span className="ico"><Icon name="cast" /></span>
            <span className="grow"><b className="h3">Chromecast e TVs</b><div className="muted small">{usingHls ? 'Esta fonte não pode ser transmitida pelo navegador' : remote === 'connected' ? 'Transmitindo agora' : remoteOk ? 'Aparelhos disponíveis na rede' : 'Procura Chromecast e TVs na rede'}</div></span>
            {remote === 'connected' ? <Icon name="check" size={18} color="var(--mint)" /> : <Icon name="arrow" size={18} />}
          </button>
        )}
        {!yt && hand.map((h) => (
          <a key={h.id} className="item" href={h.href} onClick={() => setTimeout(onClose, 300)}>
            <span className="ico"><Icon name={h.icon} /></span><span className="grow"><b className="h3">{h.name}</b><div className="muted small">{h.note}</div></span><Icon name="openext" size={18} />
          </a>
        ))}
        {!yt && url && (
          <button className="item" onClick={copy}><span className="ico"><Icon name="copy" /></span><span className="grow"><b className="h3">Copiar link do vídeo</b><div className="muted small">Cole em qualquer player ou app de transmissão</div></span></button>
        )}
      </div>
      {!yt && <p className="faint small" style={{ margin: '14px 4px 0' }}>Apps externos precisam estar instalados. Na sala, use o próprio WatchX para manter todo mundo sincronizado.</p>}
    </Sheet>
  );
}

export default Player;
