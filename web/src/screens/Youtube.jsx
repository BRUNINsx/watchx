import { useState } from 'react';
import { youtubeId, ytSelection, ytSearch, OPEN_YOUTUBE, fetchJson } from '../core.js';
import { Btn, Field, Icon, Title } from '../ui.jsx';
import { TopBar } from './TopBar.jsx';

function Card({ sel, ctx }) {
  return (
    <div className="card" style={{ padding: 10 }}>
      <button className="wide press" style={{ width: '100%' }} onClick={() => ctx.startPlay(sel, 0)}>
        <div className="art"><img src={sel.media.poster} alt="" loading="lazy" referrerPolicy="no-referrer" /><span className="play"><Icon name="play" size={18} /></span></div>
      </button>
      <div className="row" style={{ marginTop: 10, padding: '0 4px 2px' }}>
        <b className="grow clamp2" style={{ fontSize: 14 }}>{sel.media.name}</b>
        <Btn size="xs" kind="secondary" icon="users" onClick={() => ctx.playTogether(sel)}>{ctx.roomState?.active && !ctx.roomState.isHost ? 'Sugerir' : 'Com a turma'}</Btn>
      </div>
    </div>
  );
}

export default function Youtube({ ctx }) {
  const [q, setQ] = useState('');
  const [busy, setBusy] = useState(false);
  const [results, setResults] = useState([]);

  const resolve = async () => {
    const text = q.trim();
    if (!text) { ctx.toast('Cole um link do YouTube ou digite uma busca.'); return null; }
    const id = youtubeId(text);
    if (id) {
      const sel = ytSelection(id);
      try {
        const o = await fetchJson('https://www.youtube.com/oembed?format=json&url=' + encodeURIComponent('https://www.youtube.com/watch?v=' + id));
        if (o?.title) sel.media.name = o.title;
      } catch {}
      return sel;
    }
    setBusy(true);
    try { setResults(await ytSearch(text, ctx.profile.settings.youtubeKey || '')); } catch (e) { ctx.toast(e.message); } finally { setBusy(false); }
    return null;
  };
  const go = async (together) => {
    const sel = await resolve();
    if (!sel) return;
    together ? ctx.playTogether(sel) : ctx.startPlay(sel, 0);
  };

  return (
    <div className="page">
      <TopBar ctx={ctx} />
      <Title eyebrow="YouTube junto" lead="Clipes, trailers, lives e vídeos longos, sincronizados com a sala.">Cole e dê o play</Title>
      <form onSubmit={(e) => { e.preventDefault(); go(false); }} style={{ maxWidth: 640 }}>
        <Field icon="youtube" placeholder="Link do YouTube ou busca…" value={q} onChange={(e) => setQ(e.target.value)} enterKeyHint="go"
          right={<button type="submit" className="icon-btn on" style={{ width: 34, height: 34 }} aria-label="Ir"><Icon name="arrow" size={17} /></button>} />
        <div className="row" style={{ marginTop: 10 }}>
          <Btn icon="play" size="sm" style={{ flex: 1 }} type="submit" busy={busy}>Assistir</Btn>
          <Btn icon="users" size="sm" kind="secondary" style={{ flex: 1 }} type="button" onClick={() => go(true)}>Com a turma</Btn>
        </div>
      </form>
      {results.length > 0 && (
        <section className="section">
          <div className="eyebrow">Resultados</div><h2 className="h2" style={{ marginBottom: 12 }}>Encontramos isso</h2>
          <div className="grid" style={{ gridTemplateColumns: 'repeat(auto-fill,minmax(260px,1fr))' }}>{results.map((s) => <Card key={s.videoId} sel={s} ctx={ctx} />)}</div>
        </section>
      )}
      <section className="section">
        <div className="eyebrow">Abertos</div><h2 className="h2" style={{ marginBottom: 12 }}>Para testar agora</h2>
        <div className="grid" style={{ gridTemplateColumns: 'repeat(auto-fill,minmax(260px,1fr))' }}>{OPEN_YOUTUBE.map((s) => <Card key={s.videoId} sel={s} ctx={ctx} />)}</div>
      </section>
      {!ctx.profile.settings.youtubeKey && <p className="faint small" style={{ marginTop: 18 }}>Para pesquisar por nome, adicione uma chave da YouTube Data API em Configurações. Links funcionam sempre.</p>}
    </div>
  );
}
