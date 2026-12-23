import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { Room, Call, selKey, findStreams, fullMeta, streamVideoId, ytSelection } from './core.js';
import { WxStore } from './lib/store.js';
import { lean, nextVideo, pickSimilar, episodeOf, isFinished } from './lib/media.js';
import { isEpisode } from './lib/skips.js';
import { Aurora, Icon, Toasts } from './ui.jsx';
import Intro from './Intro.jsx';
import Player, { unlockVideo } from './player/Player.jsx';
import Onboarding from './screens/Onboarding.jsx';
import Home from './screens/Home.jsx';
import Explore from './screens/Explore.jsx';
import Details, { SourcesSheet } from './screens/Details.jsx';
import Youtube from './screens/Youtube.jsx';
import Rooms from './screens/Rooms.jsx';
import Library from './screens/Library.jsx';
import Settings from './screens/Settings.jsx';
import Addons from './screens/Addons.jsx';
import Profiles from './screens/Profiles.jsx';

const TABS = [
  { id: 'home', icon: 'home', label: 'Início' },
  { id: 'explore', icon: 'film', label: 'Cinema' },
  { id: 'youtube', icon: 'youtube', label: 'YouTube' },
  { id: 'rooms', icon: 'users', label: 'Salas' },
  { id: 'library', icon: 'heart', label: 'Salvos' },
];

export const inviteLink = (code) => location.origin + location.pathname + '#join=' + code;

export default function App() {
  const store = useMemo(() => new WxStore(), []);
  const [, setVer] = useState(0);
  const bump = useCallback(() => setVer((v) => v + 1), []);
  const profile = store.profile;

  const [intro, setIntro] = useState(() => !sessionStorage.getItem('wx.intro'));
  const [tab, setTab] = useState('home');
  const [stack, setStack] = useState([]);
  const [toasts, setToasts] = useState([]);
  const [play, setPlay] = useState(null); // { sel, start, playing }
  const [mode, setMode] = useState(null); // full | inline | mini
  const [metas, setMetas] = useState({}); // id -> full meta (episode lists for "next")
  const [sources, setSources] = useState(null); // { meta, videoId, together, label }
  const [roomState, setRoomState] = useState(null);
  const [, setCallVer] = useState(0);
  const [syncTarget, setSyncTarget] = useState(null);
  const [joinCode, setJoinCode] = useState('');

  const playerRef = useRef(null);
  const roomRef = useRef(null);
  const callRef = useRef(null);
  const playRef = useRef(null);
  playRef.current = play;
  const backs = useRef([]);

  // ---------- toasts ----------
  const toast = useCallback((text, kind = 'err') => {
    if (!text) return;
    const id = Math.random();
    setToasts((t) => [...t.filter((x) => x.text !== text).slice(-2), { id, text, kind }]);
    setTimeout(() => setToasts((t) => t.map((x) => (x.id === id ? { ...x, out: true } : x))), 3400);
    setTimeout(() => setToasts((t) => t.filter((x) => x.id !== id)), 3750);
  }, []);
  useEffect(() => { if (store.error) toast(store.error); }, []);

  // ---------- back navigation (browser / Android back button) ----------
  const pushLayer = useCallback((onBack) => {
    backs.current.push(onBack);
    history.pushState({ wx: backs.current.length }, '');
  }, []);
  const goBack = useCallback(() => { if (backs.current.length) history.back(); }, []);
  useEffect(() => {
    const pop = () => { const f = backs.current.pop(); f?.(); };
    window.addEventListener('popstate', pop);
    return () => window.removeEventListener('popstate', pop);
  }, []);

  const open = useCallback((screen) => {
    setStack((s) => [...s, screen]);
    pushLayer(() => setStack((s) => s.slice(0, -1)));
    window.scrollTo({ top: 0 });
  }, [pushLayer]);
  const openDetails = useCallback((meta) => open({ name: 'details', meta, key: meta.type + ':' + meta.id + ':' + Math.random() }), [open]);
  const goTab = useCallback((t) => {
    if (backs.current.length && stack.length) { setStack([]); }
    setTab(t);
    window.scrollTo({ top: 0 });
  }, [stack.length]);

  // ---------- rooms ----------
  const profileId = profile?.id;
  useEffect(() => {
    if (!profileId) return;
    const room = new Room(store.profile, () => { store.persist(); if (store.error) toast(store.error); });
    const call = new Call(room);
    roomRef.current = room; callRef.current = call;
    room.onUpdate = () => { setRoomState(room.state()); call.reconcile(); };
    room.onError = (m) => toast(m);
    call.onError = (m) => toast(m);
    call.onUpdate = () => setCallVer((v) => v + 1);
    room.localPlayback = () =>
      selKey(playRef.current?.sel) === selKey(room.selection) && playerRef.current
        ? [playerRef.current.position(), playerRef.current.playing()]
        : [room.position, room.playing];
    room.onPlayback = (sel, pos, playing, changed) => {
      if (changed || selKey(playRef.current?.sel) !== selKey(sel)) {
        if (sel) {
          setPlay({ sel, start: pos, playing });
          setMode((m) => (m === 'full' ? 'full' : 'inline'));
          setTab('rooms');
          setStack([]);
        } else {
          setPlay(null); setMode(null);
        }
      }
      setSyncTarget({ pos, playing, n: Date.now() + Math.random() });
    };
    setRoomState(room.state());
    return () => { call.leave(); room.leave(); roomRef.current = null; callRef.current = null; setRoomState(null); };
  }, [profileId]);

  useEffect(() => {
    if (syncTarget && playerRef.current && roomRef.current?.active) playerRef.current.sync(syncTarget.pos, syncTarget.playing);
  }, [syncTarget]);

  const room = roomRef.current;
  const inRoom = !!roomState?.active;
  const isHost = !!roomState?.isHost;

  const joinRoom = useCallback(async (code) => {
    const r = roomRef.current;
    if (!r) return false;
    try {
      await r.join(code);
      setPlay(null); setMode(null);
      setTab('rooms'); setStack([]);
      toast('Você entrou na sala.', 'ok');
      return true;
    } catch (e) {
      toast(e?.message?.includes('JSON') || e instanceof SyntaxError ? 'Convite inválido. Confira o link.' : e.message || 'Convite inválido.');
      return false;
    }
  }, [toast]);

  const createRoom = useCallback(async (name, withSel) => {
    const r = roomRef.current;
    if (!r) return false;
    try {
      const keep = withSel || playRef.current?.sel;
      const at = withSel ? 0 : playerRef.current?.position() || 0;
      await r.create(name || 'Sala de ' + store.profile.name);
      setTab('rooms'); setStack([]);
      if (keep) r.choose(lean(keep), at);
      toast('Sala criada. Envie o convite para a turma.', 'ok');
      return true;
    } catch (e) { toast(e.message); return false; }
  }, [toast]);

  const leaveRoom = useCallback(() => {
    callRef.current?.leave();
    roomRef.current?.leave();
    setPlay(null); setMode(null);
  }, []);

  // Invite links: #join=…
  useEffect(() => {
    if (!profileId) return;
    const check = () => {
      if (!location.hash.startsWith('#join=')) return;
      const code = location.href;
      history.replaceState(null, '', location.pathname + location.search);
      setJoinCode(code);
      setTab('rooms');
      joinRoom(code);
    };
    const t = setTimeout(check, 50);
    window.addEventListener('hashchange', check);
    return () => { clearTimeout(t); window.removeEventListener('hashchange', check); };
  }, [profileId, joinRoom]);

  // ---------- playback ----------
  const startPlay = useCallback((sel, start, meta) => {
    if (!store.profile) return;
    unlockVideo();
    if (meta?.videos?.length) setMetas((m) => ({ ...m, [meta.id]: meta }));
    const s = lean(sel);
    const resume = start ?? store.profile.history.find((h) => h.selection.videoId === s.videoId && h.selection.media.type === s.media.type && !isFinished(h))?.position ?? 0;
    const r = roomRef.current;
    if (r?.active) {
      if (r.isHost) r.choose(s, resume);
      else { r.suggest(s); toast('Sugestão enviada para a fila.', 'ok'); setTab('rooms'); setStack([]); }
      return;
    }
    setPlay({ sel: s, start: resume, playing: true });
    if (mode !== 'full') pushLayer(() => { setMode(null); setPlay(null); bump(); });
    setMode('full');
  }, [mode, pushLayer, toast]);

  // Another source for what is playing: same video, same point.
  const switchSource = useCallback((sel, meta) => {
    const r = roomRef.current;
    if (r?.active && !r.isHost) { toast('Só o anfitrião troca a fonte da sala.'); return; }
    const cur = playRef.current?.sel;
    let pos;
    if (cur && cur.videoId === sel.videoId && playerRef.current) {
      const p = playerRef.current.position();
      if (p > 1000) pos = p;
    }
    toast('Trocando de fonte…', 'info');
    startPlay(sel, pos, meta);
  }, [startPlay, toast]);

  const playTogether = useCallback(async (sel, meta) => {
    if (meta?.videos?.length) setMetas((m) => ({ ...m, [meta.id]: meta }));
    const r = roomRef.current;
    if (r?.active) { startPlay(sel, 0, meta); return; }
    await createRoom('', sel);
  }, [startPlay, createRoom]);

  const closePlayer = useCallback(() => {
    const r = roomRef.current;
    if (r?.active) {
      if (r.isHost) r.choose(null, 0);
      return;
    }
    if (mode === 'full' && backs.current.length) goBack();
    else { setPlay(null); setMode(null); bump(); }
  }, [mode, goBack]);

  const expandPlayer = useCallback(() => {
    if (mode === 'mini') { setTab('rooms'); setStack([]); setMode('inline'); return; }
    setMode('full');
    pushLayer(() => setMode((m) => (m === 'full' ? 'inline' : m)));
  }, [mode, pushLayer]);
  const collapsePlayer = useCallback(() => { if (backs.current.length) goBack(); else setMode('inline'); }, [goBack]);

  // In a room the player follows you: big on the room tab, small elsewhere.
  useEffect(() => {
    if (!inRoom || !play || mode === 'full') return;
    setMode(tab === 'rooms' && !stack.length ? 'inline' : 'mini');
  }, [inRoom, tab, stack.length, !!play]);

  // Episode lists for "next episode" when playing a series from history.
  const curMedia = play?.sel?.media;
  useEffect(() => {
    if (!curMedia || !isEpisode(play.sel) || metas[curMedia.id]?.videos?.length || !store.profile) return;
    const ac = new AbortController();
    fullMeta(curMedia, store.profile, ac.signal).then((m) => m?.videos?.length && setMetas((x) => ({ ...x, [m.id]: m }))).catch(() => {});
    return () => ac.abort();
  }, [curMedia?.id]);

  const next = useMemo(() => {
    if (!play || !isEpisode(play.sel) || (inRoom && !isHost)) return null;
    const meta = metas[play.sel.media.id];
    const v = meta && nextVideo(meta, play.sel.videoId);
    if (!v) return null;
    const ep = (v.season ? `T${v.season} · ` : '') + `E${v.episode ?? v.number}`;
    return {
      label: ep + (v.title || v.name ? ' · ' + (v.title || v.name) : ''),
      go: async () => {
        // Moving on from the credits (or past half of it): the episode leaves "De onde você parou".
        const pl = playerRef.current;
        const pos = pl?.position?.() || 0, dur = pl?.duration?.() || 0;
        if (pos > 1000) store.progress(lean(play.sel), pos, dur);
        if (!dur || pos >= dur / 2) store.markDone(play.sel);
        bump();
        toast('Buscando o próximo episódio…', 'info');
        try {
          const res = await findStreams(meta, v.id, store.profile);
          const pick = pickSimilar(res.sources, play.sel.source, store.profile);
          if (!pick) { setSources({ meta, videoId: v.id, label: ep }); return; }
          const sel = { media: lean({ media: meta }).media, source: { ...pick, subtitles: [...(pick.subtitles || []), ...res.subtitles] }, videoId: streamVideoId(meta, v.id, pick) };
          const r = roomRef.current;
          if (r?.active && r.isHost) r.choose(sel, 0);
          else setPlay({ sel, start: 0, playing: true });
        } catch (e) { toast(e.message); }
      },
    };
  }, [play, metas, inRoom, isHost]);

  const onProgress = useCallback((pos, dur, sel, credits) => {
    if (!store.profile || !sel) return;
    if (roomRef.current?.active && !roomRef.current.isHost && dur && pos < 1000) return;
    store.progress(lean(sel), pos, dur, undefined, !!credits);
  }, []);

  // ---------- render ----------
  const ctx = {
    store, profile, bump, toast, open, openDetails, goTab, goBack, tab, startPlay, playTogether, setSources, switchSource,
    room, roomState, call: callRef.current, joinRoom, createRoom, leaveRoom, joinCode, setJoinCode, play, mode, expandPlayer, inviteLink,
  };

  // While switching inside the full player the sheet lives in the player, so it also shows in fullscreen.
  const sheetHome = useRef('root');
  if (sources) sheetHome.current = sources.replace && play && mode === 'full' ? 'dock' : 'root';
  const sourcesSheet = <SourcesSheet ctx={ctx} req={sources} onClose={() => setSources(null)} />;

  const top = stack[stack.length - 1];
  let page;
  if (!profile) page = <Onboarding ctx={ctx} />;
  else if (top?.name === 'details') page = <Details key={top.key} ctx={ctx} meta={top.meta} />;
  else if (top?.name === 'settings') page = <Settings ctx={ctx} />;
  else if (top?.name === 'addons') page = <Addons ctx={ctx} />;
  else if (top?.name === 'profiles') page = <Profiles ctx={ctx} />;
  else if (tab === 'home') page = <Home ctx={ctx} />;
  else if (tab === 'explore') page = <Explore ctx={ctx} />;
  else if (tab === 'youtube') page = <Youtube ctx={ctx} />;
  else if (tab === 'rooms') page = <Rooms ctx={ctx} />;
  else page = <Library ctx={ctx} />;

  const showNav = profile && !top && mode !== 'full';
  const following = inRoom && !isHost;

  useEffect(() => {
    document.documentElement.style.overflow = mode === 'full' ? 'hidden' : '';
  }, [mode]);

  return (
    <div className="app">
      <Aurora />
      <div key={profile ? (top ? top.key || top.name : tab) : 'onb'} style={mode === 'full' ? { visibility: 'hidden' } : null}>{page}</div>

      {play && mode && (
        <div className={'dock ' + mode}>
          <Player
            ref={playerRef}
            key={selKey(play.sel) + ':' + (play.nonce || '')}
            selection={play.sel}
            start={play.start}
            playing={play.playing}
            profile={profile}
            mode={mode}
            following={following}
            inRoom={inRoom}
            next={next}
            onProgress={onProgress}
            onChange={() => roomRef.current?.playbackChanged()}
            onEnded={() => { bump(); if (roomRef.current?.isHost && roomRef.current.queue.length) toast('Vídeo concluído. Escolha o próximo na fila.', 'info'); }}
            onError={toast}
            onToast={toast}
            meta={metas[play.sel.media.id]}
            onIntro={(id, mark) => store.setIntro(id, mark)}
            onSettings={(patch) => { store.setSettings(patch); }}
            onClose={closePlayer}
            onExpand={expandPlayer}
            onCollapse={collapsePlayer}
            onSources={play.sel.source.ytId || play.sel.media.directUrl || following ? null : (filter) => {
              const meta = metas[play.sel.media.id] || play.sel.media;
              setSources({ meta, videoId: play.sel.videoId, label: episodeOf(play.sel.videoId)?.label, replace: true, current: play.sel.source, filter });
            }}
          />
          {sheetHome.current === 'dock' && sourcesSheet}
        </div>
      )}

      {showNav && (
        <div className="nav-wrap">
          {inRoom && tab !== 'rooms' && mode !== 'mini' && (
            <button className="minibar press" onClick={() => goTab('rooms')}>
              <span className={'livedot' + (roomState.connected ? '' : ' off')} />
              <span className="grow" style={{ textAlign: 'left' }}>
                <b className="clamp1" style={{ display: 'block', fontSize: 13.5 }}>{roomState.name}</b>
                <span className="faint small">{roomState.peers.length} na sala{roomState.inCall ? ' · na call' : ''}</span>
              </span>
              <span className="btn primary xs">Abrir</span>
            </button>
          )}
          <nav className="nav" aria-label="Navegação">
            {TABS.map((t) => (
              <button key={t.id} className={tab === t.id ? 'on' : ''} onClick={() => goTab(t.id)} aria-label={t.label}>
                <Icon name={t.icon} size={21} />
                <span className="lbl">{t.label}</span>
                {t.id === 'rooms' && inRoom && tab !== 'rooms' && <span className="live" />}
              </button>
            ))}
          </nav>
        </div>
      )}

      {sheetHome.current !== 'dock' && sourcesSheet}
      <Toasts items={toasts} />
      {intro && <Intro onDone={() => { sessionStorage.setItem('wx.intro', '1'); setIntro(false); }} />}
    </div>
  );
}

