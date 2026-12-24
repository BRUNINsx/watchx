import { useState } from 'react';
import { PROFILE_COLORS, DEFAULT_SETTINGS } from '../core.js';
import { Btn, EditableAvatar, Field, Icon, IconBtn, Toggle } from '../ui.jsx';
import { cropPhoto, pickImage } from '../lib/photo.js';

export async function changePhoto(ctx, id) {
  const f = await pickImage();
  if (!f) return;
  try {
    const url = await cropPhoto(f);
    if (!ctx.store.setPhoto(id, url)) throw Error(ctx.store.error || 'Sem espaço para salvar a foto.');
    ctx.bump();
    ctx.toast('Foto de perfil atualizada.', 'ok');
  } catch (e) { ctx.toast(e.message || 'Não foi possível usar essa imagem.'); }
}

function Row({ icon, title, sub, children, onClick }) {
  const Tag = onClick ? 'button' : 'div';
  return (
    <Tag className="setrow" onClick={onClick} style={onClick ? { width: '100%', textAlign: 'left' } : null}>
      <span className="ico"><Icon name={icon} size={19} /></span>
      <span className="grow"><b style={{ display: 'block', fontSize: 14 }}>{title}</b>{sub && <span className="muted small">{sub}</span>}</span>
      {children}
    </Tag>
  );
}

function Opts({ value, options, onChange }) {
  return (
    <div className="row wrap" style={{ gap: 6, padding: '0 14px 14px 64px' }}>
      {options.map(([v, l]) => <button key={v} className={'chip' + (value === v ? ' on' : '')} style={{ height: 32 }} onClick={() => onChange(v)}>{l}</button>)}
    </div>
  );
}

export default function Settings({ ctx }) {
  const p = ctx.profile;
  const s = p.settings;
  const [name, setName] = useState(p.name);
  const [editing, setEditing] = useState(false);
  const [adv, setAdv] = useState({ streamingServer: s.streamingServer || '', broker: s.broker || DEFAULT_SETTINGS.broker, turnUrl: s.turnUrl || '', turnUser: s.turnUser || '', turnPassword: s.turnPassword || '', youtubeKey: s.youtubeKey || '' });
  const set = (patch) => { ctx.store.setSettings(patch); ctx.bump(); };
  const saveName = () => {
    ctx.store.rename(name);
    ctx.room?.refreshName?.();
    setEditing(false);
    ctx.bump();
  };
  const saveAdv = () => {
    const srv = adv.streamingServer.trim().replace(/\/+$/, '');
    if (srv && !/^https:\/\//i.test(srv)) { ctx.toast('O servidor de streaming precisa ser HTTPS.'); return; }
    if (!/^wss:\/\//i.test(adv.broker.trim())) { ctx.toast('O servidor das salas precisa começar com wss://'); return; }
    set({ ...adv, streamingServer: srv, broker: adv.broker.trim() });
    ctx.toast('Ajustes salvos.', 'ok');
  };
  const exportData = () => {
    const blob = new Blob([ctx.store.exportJson()], { type: 'application/json' });
    const a = document.createElement('a');
    a.href = URL.createObjectURL(blob);
    a.download = 'watchx-perfis.json';
    a.click();
    setTimeout(() => URL.revokeObjectURL(a.href), 2000);
  };
  const importData = () => {
    const i = document.createElement('input');
    i.type = 'file'; i.accept = 'application/json,.json';
    i.onchange = async () => {
      try { const n = ctx.store.importJson(await i.files[0].text()); ctx.bump(); ctx.toast(n + ' perfil(is) importado(s).', 'ok'); } catch { ctx.toast('Arquivo de backup inválido.'); }
    };
    i.click();
  };

  return (
    <div className="page narrow">
      <div className="topbar">
        <IconBtn icon="back" label="Voltar" onClick={ctx.goBack} />
        <div><div className="eyebrow muted" style={{ fontSize: 9.5 }}>Seu WatchX</div><b style={{ fontSize: 18 }}>Configurações</b></div>
      </div>

      <div className="card stagger" style={{ marginTop: 8 }}>
        <div className="row" style={{ gap: 14 }}>
          <EditableAvatar profile={p} size={64} onPick={() => changePhoto(ctx, p.id)} />
          <div className="grow">
            {editing ? (
              <Field value={name} maxLength={30} autoFocus onChange={(e) => setName(e.target.value)} onKeyDown={(e) => e.key === 'Enter' && saveName()} style={{ height: 44 }}
                right={<button aria-label="Salvar nome" onClick={saveName}><Icon name="check" size={18} color="var(--mint)" /></button>} />
            ) : (
              <>
                <b style={{ fontSize: 18, display: 'block' }} className="clamp1">{p.name}</b>
                <span className="muted small">{p.addons.length} complementos · {p.favorites.length} salvos</span>
              </>
            )}
          </div>
          {!editing && <IconBtn icon="edit" label="Editar nome" onClick={() => { setName(p.name); setEditing(true); }} />}
        </div>
        <div className="row" style={{ marginTop: 16, justifyContent: 'space-between' }}>
          <div className="row" style={{ gap: 8 }}>
            {PROFILE_COLORS.map((c) => <button key={c} aria-label={'Cor ' + c} className={'swatch' + (p.color === c ? ' on' : '')} style={{ background: c }} onClick={() => { ctx.store.setColor(c); ctx.bump(); }} />)}
          </div>
          <Btn kind="secondary" size="xs" icon="users" onClick={() => ctx.open({ name: 'profiles' })}>Trocar</Btn>
        </div>
        {p.photo && <Btn kind="ghost" size="xs" icon="trash" style={{ marginTop: 10 }} onClick={() => { ctx.store.setPhoto(p.id, null); ctx.bump(); }}>Remover foto</Btn>}
      </div>

      <div className="eyebrow muted" style={{ margin: '26px 4px 10px' }}>Reprodução</div>
      <div className="setgroup">
        <Row icon="next" title="Próximo episódio automático" sub="Ao terminar, busca o próximo na mesma fonte."><Toggle on={s.autoNext !== false} onChange={(v) => set({ autoNext: v })} label="Próximo episódio automático" /></Row>
        <Row icon="forward" title="Pular abertura" sub={{ auto: 'Pula sozinho quando o tempo da abertura é conhecido', off: 'Botão escondido' }[s.skipIntro] || 'Mostra o botão Pular abertura'} />
        <Opts value={s.skipIntro || 'button'} options={[['button', 'Botão'], ['auto', 'Automático'], ['off', 'Desligado']]} onChange={(v) => set({ skipIntro: v })} />
        {s.skipIntro !== 'off' && <p className="faint small" style={{ margin: '0 16px 6px 60px' }}>Sem tempo conhecido, o botão avança:</p>}
        {s.skipIntro !== 'off' && <Opts value={s.introSeconds || 85} options={[[60, '1min'], [85, '1:25'], [90, '1:30'], [120, '2min']]} onChange={(v) => set({ introSeconds: v })} />}
        <Row icon="rewind" title="Pular ao tocar duas vezes" sub={(s.skip || 10) + ' segundos'} />
        <Opts value={s.skip || 10} options={[[5, '5s'], [10, '10s'], [15, '15s'], [30, '30s']]} onChange={(v) => set({ skip: v })} />
        <Row icon="cc" title="Idioma da legenda" sub="Escolhida automaticamente quando existir." />
        <Opts value={s.subLang || 'por'} options={[['por', 'Português'], ['eng', 'Inglês'], ['spa', 'Espanhol'], ['off', 'Desligada']]} onChange={(v) => set({ subLang: v })} />
        <Row icon="aspect" title="Tamanho da legenda" />
        <Opts value={s.subSize || 'M'} options={[['P', 'P'], ['M', 'M'], ['G', 'G'], ['GG', 'GG']]} onChange={(v) => set({ subSize: v })} />
      </div>

      <div className="eyebrow muted" style={{ margin: '26px 4px 10px' }}>Complementos</div>
      <div className="setgroup">
        <Row icon="puzzle" title="Complementos Stremio" sub={p.addons.length ? p.addons.map((a) => a.manifest.name).slice(0, 3).join(', ') + (p.addons.length > 3 ? '…' : '') : 'Nenhum instalado'} onClick={() => ctx.open({ name: 'addons' })}><Icon name="arrow" size={18} color="var(--faint)" /></Row>
      </div>

      <div className="eyebrow muted" style={{ margin: '26px 4px 10px' }}>Avançado</div>
      <div className="card">
        <label className="lbl" style={{ marginTop: 0 }}>Servidor de streaming (torrents)</label>
        <Field icon="server" placeholder="https://seu-servidor-stremio" value={adv.streamingServer} onChange={(e) => setAdv({ ...adv, streamingServer: e.target.value })} inputMode="url" />
        <p className="faint small" style={{ margin: '6px 4px 0' }}>No navegador, torrents precisam de um servidor Stremio com HTTPS. O app Android toca torrents sozinho.</p>
        <label className="lbl">Servidor das salas</label>
        <Field icon="globe" value={adv.broker} onChange={(e) => setAdv({ ...adv, broker: e.target.value })} inputMode="url" />
        <label className="lbl">TURN (redes restritas, opcional)</label>
        <Field icon="phone" placeholder="turn:servidor:3478" value={adv.turnUrl} onChange={(e) => setAdv({ ...adv, turnUrl: e.target.value })} />
        <div className="row" style={{ marginTop: 8 }}>
          <Field placeholder="Usuário" value={adv.turnUser} onChange={(e) => setAdv({ ...adv, turnUser: e.target.value })} className="grow" />
          <Field placeholder="Senha" type="password" value={adv.turnPassword} onChange={(e) => setAdv({ ...adv, turnPassword: e.target.value })} className="grow" />
        </div>
        <label className="lbl">Chave YouTube Data API (busca)</label>
        <Field icon="youtube" placeholder="AIza…" value={adv.youtubeKey} onChange={(e) => setAdv({ ...adv, youtubeKey: e.target.value })} />
        <Btn block size="sm" icon="check" style={{ marginTop: 16 }} onClick={saveAdv}>Salvar ajustes</Btn>
      </div>

      <div className="eyebrow muted" style={{ margin: '26px 4px 10px' }}>Dados e apps</div>
      <div className="setgroup">
        <Row icon="upload" title="Exportar perfis" sub="Backup com histórico, salvos e complementos." onClick={exportData} />
        <Row icon="download" title="Importar perfis" sub="De um backup do WatchX." onClick={importData} />
        <Row icon="bolt" title="Baixar app Android" sub="Torrents, Chromecast, TVs DLNA e mais." onClick={() => (location.href = './WatchX.apk')}><Icon name="arrow" size={18} color="var(--faint)" /></Row>
      </div>
      <p className="faint small" style={{ textAlign: 'center', marginTop: 24 }}>WatchX Web 1.3.1 · salas compatíveis com o app Android</p>
    </div>
  );
}
