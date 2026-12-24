import { useEffect, useRef, useState } from 'react';
import { catalog, searchAll, fetchJson, addonResource, normalizeMeta, CINEMETA } from '../core.js';
import { Btn, Empty, Field, Icon, Poster, PosterSkeleton, Title } from '../ui.jsx';
import { TopBar } from './TopBar.jsx';

const GENRES = [
  ['Action', 'Ação'], ['Comedy', 'Comédia'], ['Drama', 'Drama'], ['Animation', 'Animação'], ['Horror', 'Terror'], ['Sci-Fi', 'Ficção'],
  ['Thriller', 'Suspense'], ['Romance', 'Romance'], ['Crime', 'Crime'], ['Adventure', 'Aventura'], ['Fantasy', 'Fantasia'],
  ['Family', 'Família'], ['Mystery', 'Mistério'], ['Documentary', 'Documentário'],
];

const memo = { type: 'movie', genre: '', source: 'default', q: '' };

async function loadPage({ type, genre, source, q }, profile, skip, signal) {
  if (q) return source === 'default' ? searchAll(profile, type, q, skip, signal) : catalog(type, q, source.split('|')[0], source.split('|')[2], skip, signal);
  if (source !== 'default') {
    const [url, t, id] = source.split('|');
    return catalog(t, '', url, id, skip, signal);
  }
  if (!genre) return catalog(type, '', CINEMETA, 'top', skip, signal);
  const extra = ['genre=' + encodeURIComponent(genre), skip ? 'skip=' + skip : ''].filter(Boolean).join('&');
  const data = await fetchJson(addonResource(CINEMETA, `catalog/${type}/top/${extra}.json`), signal);
  return (data.metas || []).filter((m) => m.id).map((m) => normalizeMeta(m, CINEMETA));
}

export default function Explore({ ctx }) {
  const [f, setF] = useState(memo);
  const [qText, setQText] = useState(memo.q);
  const [items, setItems] = useState([]);
  const [loading, setLoading] = useState(true);
  const [more, setMore] = useState(true);
  const [error, setError] = useState('');
  const [nonce, setNonce] = useState(0);
  const sentinel = useRef();
  const busy = useRef(false);
  Object.assign(memo, f);

  const addonCats = ctx.profile.addons.filter((a) => a.url !== CINEMETA).flatMap((a) =>
    (a.manifest.catalogs || []).filter((c) => !(c.extraRequired || []).length && !(c.extra || []).some((x) => x.isRequired && x.name !== 'search'))
      .map((c) => ({ key: a.url + '|' + c.type + '|' + c.id, label: (c.name || c.id) + ' · ' + (a.manifest.name || '') })),
  ).slice(0, 20);

  useEffect(() => {
    const t = setTimeout(() => setF((x) => ({ ...x, q: qText.trim() })), 380);
    return () => clearTimeout(t);
  }, [qText]);

  useEffect(() => {
    const ac = new AbortController();
    setLoading(true); setError(''); setItems([]); setMore(true);
    busy.current = true;
    loadPage(f, ctx.profile, 0, ac.signal)
      .then((list) => { setItems(list); setMore(list.length >= 20 && !f.q); })
      .catch((e) => { if (!ac.signal.aborted) setError(e.message); })
      .finally(() => { if (!ac.signal.aborted) { setLoading(false); busy.current = false; } });
    return () => ac.abort();
  }, [f.type, f.genre, f.source, f.q, nonce]);

  useEffect(() => {
    if (!sentinel.current) return;
    const io = new IntersectionObserver(([e]) => {
      if (!e.isIntersecting || busy.current || !more || loading) return;
      busy.current = true;
      loadPage(f, ctx.profile, items.length).then((list) => {
        setItems((cur) => {
          const seen = new Set(cur.map((m) => m.type + m.id));
          return [...cur, ...list.filter((m) => !seen.has(m.type + m.id))];
        });
        setMore(list.length >= 20);
      }).catch(() => setMore(false)).finally(() => (busy.current = false));
    }, { rootMargin: '600px' });
    io.observe(sentinel.current);
    return () => io.disconnect();
  }, [items.length, more, loading, f]);

  return (
    <div className="page">
      <TopBar ctx={ctx} />
      <Title eyebrow="Cinema de bolso" lead="Filmes e séries de todos os seus complementos.">Explorar</Title>
      <Field icon="search" placeholder="Buscar filmes e séries…" value={qText} onChange={(e) => setQText(e.target.value)} type="search" enterKeyHint="search"
        right={qText && <button aria-label="Limpar" onClick={() => setQText('')}><Icon name="close" size={18} /></button>} />
      <div className="chips" style={{ marginTop: 14 }}>
        <button className={'chip' + (f.type === 'movie' && f.source === 'default' ? ' on' : '')} onClick={() => setF({ ...f, type: 'movie', source: 'default' })}><Icon name="film" size={15} />Filmes</button>
        <button className={'chip' + (f.type === 'series' && f.source === 'default' ? ' on' : '')} onClick={() => setF({ ...f, type: 'series', source: 'default' })}><Icon name="tv" size={15} />Séries</button>
        {addonCats.map((c) => (
          <button key={c.key} className={'chip' + (f.source === c.key ? ' on' : '')} onClick={() => setF({ ...f, source: c.key, genre: '' })}><Icon name="puzzle" size={15} />{c.label}</button>
        ))}
      </div>
      {f.source === 'default' && !f.q && (
        <div className="chips" style={{ marginTop: 6 }}>
          <button className={'chip' + (!f.genre ? ' on' : '')} onClick={() => setF({ ...f, genre: '' })}>Todos</button>
          {GENRES.map(([g, l]) => <button key={g} className={'chip' + (f.genre === g ? ' on' : '')} onClick={() => setF({ ...f, genre: g })}>{l}</button>)}
        </div>
      )}
      <div style={{ marginTop: 18 }}>
        {error ? (
          <Empty icon="info" title="Não deu para carregar" text={error}><Btn kind="secondary" size="sm" icon="refresh" onClick={() => setNonce((n) => n + 1)}>Tentar de novo</Btn></Empty>
        ) : !loading && !items.length ? (
          <Empty icon="search" title="Nada encontrado" text={f.q ? 'Tente outro nome ou instale mais complementos.' : 'Este catálogo está vazio.'} />
        ) : (
          <div className="grid">
            {items.map((m) => <Poster key={m.type + m.id} meta={m} onClick={ctx.openDetails} />)}
            {loading && <PosterSkeleton count={12} />}
          </div>
        )}
        <div ref={sentinel} style={{ height: 1 }} />
      </div>
    </div>
  );
}
