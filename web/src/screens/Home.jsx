import { useEffect, useRef, useState } from 'react';
import { catalog, OPEN_MOVIES, CINEMETA, fmtTime } from '../core.js';
import { Btn, Icon, Img, Poster, PosterSkeleton, Empty } from '../ui.jsx';
import { TopBar } from './TopBar.jsx';
import { year, artUrls } from '../lib/media.js';

const cache = new Map();

function useRows(profile) {
  const key = profile.id + '|' + profile.addons.map((a) => a.url).join(',');
  const [rows, setRows] = useState(() => cache.get(key) || null);
  const [nonce, setNonce] = useState(0);
  useEffect(() => {
    if (cache.has(key) && !nonce) { setRows(cache.get(key)); return; }
    const extra = profile.addons.filter((a) => a.url !== CINEMETA).flatMap((a) =>
      (a.manifest.catalogs || [])
        .filter((c) => ['movie', 'series', 'anime', 'tv'].includes(c.type) && !(c.extra || []).some((x) => x.isRequired) && !(c.extraRequired || []).length)
        .map((c) => ({ id: a.url + '|' + c.type + '|' + c.id, eyebrow: (a.manifest.name || 'Complemento').toUpperCase(), title: c.name || 'Catálogo', type: c.type, cat: c.id, addon: a.url })),
    ).slice(0, 10);
    const base = [
      { id: 'open', eyebrow: 'Sem espera', title: 'Prontos para o play', items: OPEN_MOVIES },
      { id: 'movies', eyebrow: 'Cinema', title: 'O que está em alta', type: 'movie', cat: 'top', addon: CINEMETA, loading: true },
      { id: 'series', eyebrow: 'Séries', title: 'Só mais um episódio', type: 'series', cat: 'top', addon: CINEMETA, loading: true },
      ...extra.map((r) => ({ ...r, loading: true })),
    ];
    let cur = base;
    setRows(cur);
    const ac = new AbortController();
    base.filter((r) => r.loading).forEach((r) => {
      catalog(r.type, '', r.addon, r.cat, 0, ac.signal)
        .then((items) => ({ items, loading: false }))
        .catch((e) => ({ items: [], loading: false, error: e.message }))
        .then((patch) => {
          if (ac.signal.aborted) return;
          cur = cur.map((x) => (x.id === r.id ? { ...x, ...patch } : x));
          cache.set(key, cur);
          setRows(cur);
        });
    });
    return () => ac.abort();
  }, [key, nonce]);
  return [rows || [], () => { cache.delete(key); setNonce((n) => n + 1); }];
}

function Hero({ items, ctx }) {
  const track = useRef();
  const [cur, setCur] = useState(0);
  const touching = useRef(false);
  useEffect(() => {
    if (items.length < 2) return;
    const id = setInterval(() => {
      if (touching.current || !track.current) return;
      const n = (cur + 1) % items.length;
      track.current.scrollTo({ left: n * track.current.clientWidth, behavior: 'smooth' });
    }, 6500);
    return () => clearInterval(id);
  }, [cur, items.length]);
  const fav = (m) => ctx.profile.favorites.some((f) => f.id === m.id && f.type === m.type);
  return (
    <div>
      <div className="hero">
        <div className="hero-track" ref={track} onScroll={(e) => setCur(Math.round(e.currentTarget.scrollLeft / e.currentTarget.clientWidth))}
          onPointerDown={() => (touching.current = true)} onPointerUp={() => (touching.current = false)} onTouchEnd={() => (touching.current = false)}>
          {items.map((m, i) => (
            <div key={m.id} className={'hero-slide' + (i === cur ? ' cur' : '')}>
              <Img bare src={artUrls(m)} eager={!i} />
              <div className="hero-info">
                <div className="row" style={{ gap: 6 }}>
                  <span className="pill"><Icon name="spark" size={12} color="var(--gold)" />{i === 0 && m.directUrl ? 'PRONTO' : 'EM ALTA'}</span>
                  {m.imdbRating && <span className="pill">★ {m.imdbRating}</span>}
                </div>
                <div className="title">{m.name}</div>
                <div className="muted small">{[year(m), ...(m.genres || []).slice(0, 2)].filter(Boolean).join(' · ')}</div>
                <div className="row" style={{ marginTop: 14 }}>
                  <Btn icon="play" style={{ flex: 1, maxWidth: 340 }} onClick={() => ctx.openDetails(m)}>Assistir</Btn>
                  <button className={'icon-btn big' + (fav(m) ? ' on' : '')} aria-label="Salvar" onClick={() => { ctx.store.favorite(m); ctx.bump(); }}>
                    <Icon name={fav(m) ? 'check' : 'plus'} />
                  </button>
                </div>
              </div>
            </div>
          ))}
        </div>
      </div>
      {items.length > 1 && <div className="hero-dots">{items.map((m, i) => <i key={m.id} className={i === cur ? 'on' : ''} />)}</div>}
    </div>
  );
}

export function Rail({ row, ctx }) {
  return (
    <section className="section">
      <div className="section-head">
        <div><div className="eyebrow">{row.eyebrow}</div><h2 className="h2">{row.title}</h2></div>
      </div>
      <div className="rail">
        {row.loading ? <PosterSkeleton /> : row.items?.length ? row.items.slice(0, 24).map((m) => <Poster key={m.type + m.id} meta={m} onClick={ctx.openDetails} />)
          : <p className="faint small" style={{ margin: '4px 0' }}>{row.error || 'Nada por aqui ainda.'}</p>}
      </div>
    </section>
  );
}

export function ContinueRail({ ctx }) {
  const items = ctx.profile.history.filter((h) => !h.duration || h.position < h.duration * 0.96).slice(0, 14);
  if (!items.length) return null;
  return (
    <section className="section">
      <div className="section-head"><div><div className="eyebrow">Seu play, sua memória</div><h2 className="h2">De onde você parou</h2></div></div>
      <div className="rail">
        {items.map((h) => {
          const m = h.selection.media;
          const left = h.duration ? h.duration - h.position : 0;
          return (
            <div key={h.selection.videoId + m.type} className="wide">
              <button className="press" style={{ width: '100%', textAlign: 'left' }} onClick={() => ctx.startPlay(h.selection, h.position)}>
                <div className="art">
                  <span className="ph" style={{ position: 'absolute', inset: 0, display: 'grid', placeItems: 'center', color: 'var(--faint)' }}><Icon name="film" /></span>
                  <Img bare src={artUrls(m)} style={{ position: 'relative' }} />
                  <span className="play"><Icon name="play" size={18} /></span>
                  {left > 0 && <span className="left">faltam {fmtTime(left)}</span>}
                  <div className="bar"><i style={{ width: (h.duration ? (h.position / h.duration) * 100 : 8) + '%' }} /></div>
                </div>
                <div className="name clamp1">{m.name}{/:(\d+):(\d+)$/.test(h.selection.videoId) ? ' · ' + h.selection.videoId.match(/:(\d+):(\d+)$/).slice(1).map((x, i) => (i ? 'E' : 'T') + x).join(' ') : ''}</div>
              </button>
              <button className="x" aria-label="Remover" onClick={() => { ctx.store.removeHistory(h.selection.videoId); ctx.bump(); }}><Icon name="close" size={14} /></button>
            </div>
          );
        })}
      </div>
    </section>
  );
}

export default function Home({ ctx }) {
  const [rows, reload] = useRows(ctx.profile);
  const trending = rows.find((r) => r.id === 'movies');
  const hero = (trending?.items || []).filter((m) => m.background).slice(0, 7);
  const failed = rows.length && rows.filter((r) => r.type).every((r) => !r.loading && r.error);
  return (
    <div className="page">
      <TopBar ctx={ctx} />
      <div className="stagger">
        <div className="eyebrow">Bem-vindo ao seu clube</div>
        <h1 className="h1" style={{ marginBottom: 18 }}>Oi, {ctx.profile.name.split(' ')[0]}<span className="dot">.</span></h1>
      </div>
      {trending?.loading ? <div className="hero skel" /> : <Hero items={hero.length ? hero : OPEN_MOVIES} ctx={ctx} />}
      {failed ? (
        <Empty icon="info" title="Não deu para carregar" text="O catálogo não respondeu. Verifique sua conexão e tente novamente.">
          <Btn kind="secondary" size="sm" icon="refresh" onClick={reload}>Tentar de novo</Btn>
        </Empty>
      ) : null}
      <ContinueRail ctx={ctx} />
      {rows.map((r) => <Rail key={r.id} row={r} ctx={ctx} />)}
    </div>
  );
}
