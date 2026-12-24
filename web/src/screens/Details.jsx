import { useEffect, useMemo, useRef, useState } from 'react';
import { fullMeta, findStreams, streamVideoId, videoIdFor, fmtTime } from '../core.js';
import { Btn, Empty, Field, Icon, IconBtn, Img, Sheet, Spinner } from '../ui.jsx';
import { streamInfo, sortedVideos, year, typeLabel, posterUrls, artUrls, secure, slimSubs, isFinished, nextVideo } from '../lib/media.js';
import { handoffTargets } from '../player/cast.js';

export default function Details({ ctx, meta: initial }) {
  const [meta, setMeta] = useState(initial);
  const [loading, setLoading] = useState(!initial.directUrl && initial.type !== 'youtube');
  const [season, setSeason] = useState(null);
  const p = ctx.profile;

  useEffect(() => {
    const ac = new AbortController();
    fullMeta(initial, p, ac.signal).then((m) => setMeta(m)).catch((e) => !ac.signal.aborted && ctx.toast(e.message)).finally(() => !ac.signal.aborted && setLoading(false));
    return () => ac.abort();
  }, [initial.id]);

  const isSeries = meta.type === 'series';
  const videos = useMemo(() => sortedVideos(meta), [meta]);
  const seasons = useMemo(() => [...new Set(videos.map((v) => v.season || 0))].sort((a, b) => (a || 99) - (b || 99)), [videos]);
  const hist = p.history.filter((h) => h.selection.media.id === meta.id && h.selection.media.type === meta.type);
  const last = hist[0];
  useEffect(() => {
    if (season != null || !seasons.length) return;
    const fromHist = last?.selection.videoId.match(/:(\d+):\d+$/)?.[1];
    setSeason(fromHist ? +fromHist : seasons.find((s) => s > 0) ?? seasons[0]);
  }, [seasons.length]);

  const fav = p.favorites.some((f) => f.id === meta.id && f.type === meta.type);
  const { videos: _v, ...lite } = meta;
  const watchMain = (together) => {
    if (isSeries && !videos.length) { ctx.toast('Escolha um episódio na lista.'); return; }
    const lastVid = last?.selection.videoId && videos.some((v) => v.id === last.selection.videoId) ? last.selection.videoId : null;
    // Watched that one to the credits: go on with the next episode.
    const vid = isSeries ? (lastVid && isFinished(last) ? nextVideo(meta, lastVid)?.id || lastVid : lastVid || videoIdFor(meta)) : meta.id;
    const ep = videos.find((v) => v.id === vid);
    ctx.setSources({ meta, videoId: vid, together, label: ep ? `T${ep.season} · E${ep.episode ?? ep.number}` : '', current: last?.selection.videoId === vid ? last.selection.source : null });
  };
  const lastDone = isSeries && last && isFinished(last);
  const upNext = lastDone ? nextVideo(meta, last.selection.videoId) : null;
  const resumeLabel = isSeries && last && !lastDone ? (last.selection.videoId.match(/:(\d+):(\d+)$/) || []).slice(1).map((x, i) => (i ? 'E' : 'T') + x).join(' · ') : '';

  return (
    <div className="page">
      <div className="backdrop"><Img bare eager src={artUrls(meta)} /></div>
      <div className="topbar" style={{ position: 'sticky', top: 'calc(var(--sat) + 6px)', zIndex: 5 }}>
        <IconBtn icon="back" label="Voltar" onClick={ctx.goBack} />
        <div className="grow" />
        <IconBtn icon="heart" label={fav ? 'Remover dos salvos' : 'Salvar'} className={fav ? 'on' : ''} onClick={() => { ctx.store.favorite(lite); ctx.bump(); ctx.toast(fav ? 'Removido dos salvos.' : 'Salvo na sua lista.', 'ok'); }} />
      </div>
      <div className="dhead stagger">
        <div className="poster" style={{ pointerEvents: 'none' }}><div className="art"><Img src={posterUrls(meta)} alt="" /></div></div>
        <div className="grow">
          <div className="row" style={{ gap: 6 }}>
            <span className="tag lav">{typeLabel(meta.type).toUpperCase()}</span>
            {meta.imdbRating && <span className="tag gold">★ {meta.imdbRating}</span>}
          </div>
          <h1 className="dtitle">{meta.name}</h1>
          <div className="muted small">{[year(meta), meta.runtime, ...(meta.genres || []).slice(0, 3)].filter(Boolean).join(' · ')}</div>
        </div>
      </div>
      <div style={{ maxWidth: 720 }} className="stagger">
        <div className="actions">
          <Btn icon="play" onClick={() => watchMain(false)} disabled={loading && isSeries}>{upNext ? `Assistir ${upNext.season ? 'T' + upNext.season + ' · ' : ''}E${upNext.episode ?? upNext.number}` : resumeLabel ? 'Continuar ' + resumeLabel : last && !isSeries && !isFinished(last) && last.position > 5000 ? 'Continuar de ' + fmtTime(last.position) : 'Assistir'}</Btn>
          <button className={'icon-btn big' + (fav ? ' on' : '')} aria-label="Salvar" onClick={() => { ctx.store.favorite(lite); ctx.bump(); }}><Icon name={fav ? 'check' : 'plus'} /></button>
        </div>
        <Btn kind="secondary" icon="users" block style={{ marginTop: 10 }} onClick={() => watchMain(true)} disabled={loading && isSeries}>
          {ctx.roomState?.active ? (ctx.roomState.isHost ? 'Tocar na sala' : 'Sugerir para a sala') : 'Assistir junto com a turma'}
        </Btn>
        {meta.description && <p style={{ marginTop: 20, color: '#d9d7e6' }}>{meta.description}</p>}
        {!!meta.genres?.length && <div className="row wrap" style={{ gap: 6 }}>{meta.genres.slice(0, 6).map((g) => <span key={g} className="tag">{g}</span>)}</div>}
      </div>

      {isSeries && (
        <section className="section" style={{ maxWidth: 860 }}>
          <h2 className="h2" style={{ marginBottom: 12 }}>Episódios</h2>
          {loading ? (
            <div className="col">{[0, 1, 2].map((i) => <div key={i} className="skel" style={{ height: 82 }} />)}</div>
          ) : !videos.length ? (
            <p className="faint">Nenhum episódio listado por este catálogo.</p>
          ) : (
            <>
              <div className="chips" style={{ marginBottom: 10 }}>
                {seasons.map((s) => <button key={s} className={'chip' + (season === s ? ' on' : '')} onClick={() => setSeason(s)}>{s ? 'Temporada ' + s : 'Extras'}</button>)}
              </div>
              <div className="col" style={{ gap: 4 }}>
                {videos.filter((v) => (v.season || 0) === season).map((v) => {
                  const h = hist.find((x) => x.selection.videoId === v.id);
                  const n = v.episode ?? v.number;
                  return (
                    <button key={v.id} className="ep" onClick={() => ctx.setSources({ meta, videoId: v.id, label: `T${v.season} · E${n}` })}>
                      <div className="thumb">
                        <Img src={[secure(v.thumbnail), ...artUrls(meta)]} alt="" fallback="play" />
                        {h?.duration > 0 && <div className="bar"><i style={{ width: Math.min(100, (h.position / h.duration) * 100) + '%' }} /></div>}
                      </div>
                      <div className="grow">
                        <div className="faint small" style={{ fontWeight: 800 }}>EPISÓDIO {n}</div>
                        <b className="clamp1" style={{ display: 'block' }}>{v.title || v.name || 'Episódio ' + n}</b>
                        {(v.overview || v.description) && <div className="muted small clamp2">{v.overview || v.description}</div>}
                      </div>
                    </button>
                  );
                })}
              </div>
            </>
          )}
        </section>
      )}
    </div>
  );
}

const FILTERS = [['all', 'Todas'], ['pt', 'Dublado · PT-BR'], ['direct', 'Sem torrent'], ['4K', '4K'], ['1080p', '1080p'], ['720p', '720p']];
const passes = (i, k) => k === 'all' || (k === 'pt' ? i.tags.includes('PT-BR') : k === 'direct' ? i.kind === 'direct' && i.playable : i.q === k);
/** Same stream: same link, or same torrent file. */
export const sameStream = (a, b) => !!a && !!b && ((!!a.url && a.url === b.url) || (!!a.infoHash && a.infoHash === b.infoHash && (a.fileIdx ?? null) === (b.fileIdx ?? null)));

function SourceRow({ info, onClick, current, currentLabel }) {
  const color = { '4K': 'var(--gold)', '1080p': 'var(--lavender)', '720p': 'var(--mint)', CAM: 'var(--danger)' }[info.q] || 'var(--muted)';
  return (
    <button className={'item' + (current ? ' src-cur' : '')} onClick={onClick} style={info.playable ? null : { opacity: 0.72 }} aria-current={current ? 'true' : undefined}>
      <span className="src-q" style={{ color, background: `color-mix(in srgb, ${color} 13%, transparent)`, border: `1px solid color-mix(in srgb, ${color} 30%, transparent)` }}>
        {info.q || <Icon name={info.kind === 'torrent' ? 'magnet' : info.playable ? 'play' : 'globe'} size={17} />}
      </span>
      <span className="grow">
        <b className="clamp2" style={{ display: 'block', fontSize: 14 }}>{info.headline}</b>
        <span className="muted small clamp1" style={{ display: 'block' }}>{[info.addonName, info.size, info.seeds && info.seeds + ' seeds', info.note].filter(Boolean).join('  ·  ')}</span>
        {(current || !!info.tags.length) && <span className="row" style={{ gap: 5, marginTop: 6 }}>{current && <span className="tag gold">{currentLabel}</span>}{info.tags.slice(0, 4).map((t) => <span key={t} className={'tag ' + (t === 'PT-BR' ? 'mint' : 'lav')}>{t}</span>)}</span>}
      </span>
      <Icon name={info.kind === 'torrent' ? 'magnet' : info.playable ? 'play' : 'openext'} size={16} color="var(--faint)" />
    </button>
  );
}

/** Stream picker: asks every installed addon, ranks the results and plays the chosen one. */
export function SourcesSheet({ ctx, req: live, onClose }) {
  const lastReq = useRef(live);
  if (live) lastReq.current = live;
  const req = live || lastReq.current;
  const [res, setRes] = useState(null);
  const [err, setErr] = useState('');
  const [filter, setFilter] = useState('all');
  const [link, setLink] = useState('');
  const [showLink, setShowLink] = useState(false);
  const [outside, setOutside] = useState(null);
  const p = ctx.profile;

  useEffect(() => {
    if (!live) return;
    setRes(null); setErr(''); setFilter(req.filter || 'all'); setOutside(null); setShowLink(false);
    let dead = false;
    findStreams(req.meta, req.videoId, p).then((r) => !dead && setRes(r)).catch((e) => !dead && setErr(e.message || 'Erro ao buscar fontes.'));
    return () => { dead = true; };
  }, [live]);

  if (!p) return null;
  const infos = (res?.sources || []).map((s) => streamInfo(s, p));
  const cur = req?.current;
  const switching = !!req?.replace;
  const isCur = (i) => sameStream(i.raw, cur);
  const shown = infos.filter((i) => passes(i, filter))
    .sort((a, b) => isCur(b) - isCur(a) || b.playable - a.playable || b.rank - a.rank || (b.seeds || 0) - (a.seeds || 0));
  const best = infos.filter((i) => i.playable && i.q !== 'CAM' && !isCur(i) && passes(i, filter)).sort((a, b) => (b.kind === 'direct') - (a.kind === 'direct') || Math.min(b.rank, 3) - Math.min(a.rank, 3) || (b.seeds || 0) - (a.seeds || 0))[0];

  const pick = (info) => {
    const raw = info.raw;
    if (!info.playable) {
      if (raw.externalUrl) { window.open(raw.externalUrl, '_blank', 'noopener'); return; }
      if (raw.url && !raw.behaviorHints?.proxyHeaders) { setOutside(raw.url); return; }
      ctx.toast(info.kind === 'torrent' ? 'Torrents tocam no app Android do WatchX. No navegador, configure um servidor de streaming HTTPS em Ajustes.' : 'Esta fonte só toca no app Android. Escolha outra.');
      return;
    }
    if (switching && isCur(info)) { onClose(); return; }
    const meta = req.meta;
    const { videos, ...media } = meta;
    const sel = { media, source: { ...raw, subtitles: slimSubs([...(raw.subtitles || []), ...(res?.subtitles || [])]) }, videoId: streamVideoId(meta, req.videoId, raw) };
    onClose();
    if (switching) ctx.switchSource(sel, meta);
    else if (req.together) ctx.playTogether(sel, meta); else ctx.startPlay(sel, undefined, meta);
  };
  const playLink = () => {
    const u = link.trim();
    if (!/^https?:\/\//i.test(u)) { ctx.toast('Cole um link HTTP ou HTTPS.'); return; }
    pick(streamInfo({ name: 'Link direto', title: 'Link direto', url: u }, p));
  };

  return (
    <Sheet open={!!live} onClose={onClose} wide title={(switching ? 'Trocar fonte' : req?.label ? 'Fontes' : 'Escolha a fonte') + (req?.label ? ' · ' + req.label : '')}
      subtitle={switching ? 'O vídeo continua do mesmo ponto. A fonte atual aparece marcada.' : req?.together ? 'A sala abre com a fonte escolhida e todo mundo assiste junto.' : 'Ordenadas por qualidade. As que tocam no navegador aparecem primeiro.'}>
      {err ? (
        <Empty icon="info" title="Não deu para buscar fontes" text={err}><Btn kind="secondary" size="sm" icon="puzzle" onClick={() => { onClose(); ctx.open({ name: 'addons' }); }}>Complementos</Btn></Empty>
      ) : !res ? (
        <div className="col">
          <div className="row muted small"><span className="livedot" style={{ background: 'var(--lavender)' }} />Consultando seus complementos…</div>
          {[0, 1, 2, 3].map((i) => <div key={i} className="skel" style={{ height: 70 }} />)}
        </div>
      ) : !infos.length ? (
        <Empty icon="puzzle" title="Nenhuma fonte encontrada" text={res.consulted.length ? 'Consultamos ' + res.consulted.join(', ') + '. Tente outro complemento ou um link direto.' : 'Nenhum complemento instalado oferece fontes para este título. Instale um complemento de streams.'}>
          <Btn size="sm" icon="plus" onClick={() => { onClose(); ctx.open({ name: 'addons' }); }}>Instalar complementos</Btn>
        </Empty>
      ) : (
        <div className="col">
          <div className="chips" style={{ margin: '0 -20px', paddingLeft: 20, paddingRight: 20 }}>
            {FILTERS.filter(([k]) => k === 'all' || k === filter || infos.some((i) => passes(i, k))).map(([k, l]) => (
              <button key={k} className={'chip' + (filter === k ? ' on' : '')} onClick={() => setFilter(k)}>{l}</button>
            ))}
          </div>
          {!shown.length && <p className="muted small" style={{ margin: '2px 4px' }}>Nenhuma fonte com esse filtro. Toque em “Todas”.</p>}
          {best && (filter === 'all' || switching) && (
            <div className="card glow">
              <div className="row" style={{ gap: 6 }}><Icon name="spark" size={15} color="var(--gold)" /><span className="eyebrow" style={{ color: 'var(--gold)' }}>{switching ? 'Melhor alternativa' : 'Escolha rápida'}</span></div>
              <b className="clamp2" style={{ display: 'block', margin: '8px 0 2px' }}>{best.headline}</b>
              <div className="muted small">{[best.q, best.addonName, best.size].filter(Boolean).join('  ·  ')}</div>
              <Btn size="sm" icon="play" block style={{ marginTop: 12 }} onClick={() => pick(best)}>{switching ? 'Trocar para essa' : req.together ? 'Abrir sala com essa' : 'Tocar agora'}</Btn>
            </div>
          )}
          {outside && (
            <div className="card" style={{ borderColor: 'rgba(194,180,255,.35)' }}>
              <b>Esta fonte não toca no navegador</b>
              <p className="muted small" style={{ margin: '4px 0 10px' }}>Abra em um player externo (que também transmite para a TV):</p>
              <div className="list">
                {handoffTargets(outside).map((h) => (
                  <a key={h.id} className="item" href={h.href}><span className="ico"><Icon name={h.icon} /></span><span className="grow"><b className="h3">{h.name}</b><div className="muted small">{h.note}</div></span><Icon name="openext" size={17} /></a>
                ))}
              </div>
            </div>
          )}
          {shown.map((i, n) => <SourceRow key={n + (i.raw.url || i.raw.infoHash || '') + i.headline} info={i} current={isCur(i)} currentLabel={switching ? 'Tocando agora' : 'Última usada'} onClick={() => pick(i)} />)}
          {res.errors.length > 0 && <p className="faint small" style={{ margin: '4px 2px' }}>{res.errors.length} complemento(s) não responderam.</p>}
        </div>
      )}
      <div style={{ marginTop: 14 }}>
        {!showLink ? (
          <Btn kind="ghost" size="sm" icon="link" onClick={() => setShowLink(true)}>Tenho um link direto</Btn>
        ) : (
          <div className="col">
            <Field icon="link" placeholder="https://…/video.mp4 ou .m3u8" value={link} onChange={(e) => setLink(e.target.value)} inputMode="url" onKeyDown={(e) => e.key === 'Enter' && playLink()} />
            <Btn kind="secondary" icon="play" block onClick={playLink}>Tocar link</Btn>
          </div>
        )}
      </div>
    </Sheet>
  );
}
