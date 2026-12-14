import { useState } from 'react';
import { fetchAddon, CINEMETA } from '../core.js';
import { Btn, Empty, Field, Icon, IconBtn } from '../ui.jsx';

const SUGGESTED = [
  { url: 'https://opensubtitles-v3.strem.io/manifest.json', name: 'OpenSubtitles', desc: 'Legendas em português para quase tudo.' },
  { url: CINEMETA, name: 'Cinemeta', desc: 'Catálogo e informações de filmes e séries.' },
];

function kinds(m) {
  const r = (m.resources || []).map((x) => (typeof x === 'string' ? x : x.name));
  return [r.includes('catalog') || m.catalogs?.length ? 'catálogos' : '', r.includes('stream') ? 'fontes' : '', r.includes('subtitles') ? 'legendas' : '', r.includes('meta') ? 'detalhes' : ''].filter(Boolean).join(' · ');
}

export default function Addons({ ctx }) {
  const p = ctx.profile;
  const [url, setUrl] = useState('');
  const [busy, setBusy] = useState('');
  const install = async (u) => {
    const link = (u || url).trim();
    if (!link) { ctx.toast('Cole o link do complemento.'); return; }
    setBusy(link);
    try {
      const a = await fetchAddon(link);
      ctx.store.addAddon(a);
      ctx.bump();
      setUrl('');
      ctx.toast(a.manifest.name + ' instalado.', 'ok');
    } catch (e) { ctx.toast(e.message || 'Não foi possível instalar.'); } finally { setBusy(''); }
  };
  const installed = new Set(p.addons.map((a) => a.url));
  return (
    <div className="page narrow">
      <div className="topbar">
        <IconBtn icon="back" label="Voltar" onClick={ctx.goBack} />
        <div><div className="eyebrow muted" style={{ fontSize: 9.5 }}>Plugins do Stremio</div><b style={{ fontSize: 18 }}>Complementos</b></div>
      </div>
      <p className="muted" style={{ margin: '4px 0 14px' }}>Cole o link de um complemento compatível com o Stremio. Eles trazem catálogos, fontes e legendas.</p>
      <form onSubmit={(e) => { e.preventDefault(); install(); }}>
        <Field icon="link" placeholder="https://…/manifest.json ou stremio://…" value={url} onChange={(e) => setUrl(e.target.value)} inputMode="url" autoCapitalize="off" autoCorrect="off" />
        <Btn block icon="plus" style={{ marginTop: 10 }} busy={!!busy && busy === url.trim()} type="submit">Instalar</Btn>
      </form>
      <div className="eyebrow muted" style={{ margin: '26px 4px 10px' }}>Sugestões</div>
      <div className="list">
        {SUGGESTED.filter((s) => !installed.has(s.url)).map((s) => (
          <div key={s.url} className="item">
            <span className="ico"><Icon name="puzzle" /></span>
            <span className="grow"><b className="h3">{s.name}</b><div className="muted small">{s.desc}</div></span>
            <Btn size="xs" kind="secondary" busy={busy === s.url} onClick={() => install(s.url)}>Instalar</Btn>
          </div>
        ))}
        {SUGGESTED.every((s) => installed.has(s.url)) && <p className="faint small" style={{ margin: 4 }}>Você já tem todas as sugestões.</p>}
      </div>
      <div className="eyebrow muted" style={{ margin: '26px 4px 10px' }}>Instalados · {p.addons.length}</div>
      {p.addons.length ? (
        <div className="list">
          {p.addons.map((a) => (
            <div key={a.url} className="item">
              <span className="ico" style={{ overflow: 'hidden' }}>{a.manifest.logo ? <img src={a.manifest.logo} alt="" style={{ width: '100%', height: '100%', objectFit: 'contain' }} referrerPolicy="no-referrer" /> : <Icon name="puzzle" />}</span>
              <span className="grow">
                <b className="h3 clamp1" style={{ display: 'block' }}>{a.manifest.name}</b>
                <div className="muted small clamp2">{kinds(a.manifest) || a.manifest.description}</div>
              </span>
              <IconBtn icon="trash" label="Remover" className="plain" onClick={() => { ctx.store.removeAddon(a.url); ctx.bump(); ctx.toast(a.manifest.name + ' removido.', 'ok'); }} />
            </div>
          ))}
        </div>
      ) : (
        <Empty icon="puzzle" title="Nenhum complemento" text="Instale um complemento para ver catálogos e fontes." />
      )}
    </div>
  );
}
