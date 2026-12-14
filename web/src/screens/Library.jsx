import { fmtTime } from '../core.js';
import { Empty, Icon, Img, Poster, Title, Btn } from '../ui.jsx';
import { posterUrls } from '../lib/media.js';
import { TopBar } from './TopBar.jsx';
import { ContinueRail } from './Home.jsx';

export default function Library({ ctx }) {
  const p = ctx.profile;
  const fav = p.favorites;
  const hist = p.history.slice(0, 40);
  const finished = (h) => h.duration && h.position >= h.duration * 0.96;
  return (
    <div className="page">
      <TopBar ctx={ctx} />
      <Title eyebrow="Sua coleção" lead="O que você salvou e tudo que já assistiu neste aparelho.">Salvos</Title>
      <ContinueRail ctx={ctx} />
      <section className="section">
        <div className="section-head"><div><div className="eyebrow">Minha lista</div><h2 className="h2">Para assistir</h2></div><span className="faint small">{fav.length}</span></div>
        {fav.length ? <div className="grid">{fav.map((m) => <Poster key={m.type + m.id} meta={m} onClick={ctx.openDetails} />)}</div>
          : <Empty icon="heart" title="Nada salvo ainda" text="Toque no coração de um filme ou série para guardar aqui."><Btn size="sm" kind="secondary" icon="film" onClick={() => ctx.goTab('explore')}>Explorar</Btn></Empty>}
      </section>
      {hist.length > 0 && (
        <section className="section" style={{ maxWidth: 760 }}>
          <div className="section-head"><div><div className="eyebrow">Histórico</div><h2 className="h2">Assistidos</h2></div></div>
          <div className="list">
            {hist.map((h) => {
              const m = h.selection.media;
              const ep = h.selection.videoId.match(/:(\d+):(\d+)$/);
              return (
                <div key={h.selection.videoId + m.type} className="item">
                  <button className="row grow press" style={{ textAlign: 'left' }} onClick={() => ctx.startPlay(h.selection, finished(h) ? 0 : h.position)}>
                    <span className="ico" style={{ overflow: 'hidden', width: 46, height: 46 }}>{posterUrls(m).length ? <Img bare src={posterUrls(m)} style={{ width: '100%', height: '100%', objectFit: 'cover' }} /> : <Icon name="film" />}</span>
                    <span className="grow">
                      <b className="clamp1" style={{ display: 'block' }}>{m.name}{ep ? ` · T${ep[1]} E${ep[2]}` : ''}</b>
                      <span className="muted small">{finished(h) ? 'Concluído' : h.duration ? `${fmtTime(h.position)} de ${fmtTime(h.duration)}` : fmtTime(h.position)} · {new Date(h.at).toLocaleDateString('pt-BR')}</span>
                    </span>
                  </button>
                  <button className="icon-btn plain" aria-label="Remover do histórico" onClick={() => { ctx.store.removeHistory(h.selection.videoId); ctx.bump(); }}><Icon name="trash" size={18} /></button>
                </div>
              );
            })}
          </div>
        </section>
      )}
    </div>
  );
}
