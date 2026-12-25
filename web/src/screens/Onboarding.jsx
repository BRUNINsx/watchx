import { useState } from 'react';
import { Btn, Field, Icon, Logo } from '../ui.jsx';

export default function Onboarding({ ctx }) {
  const [name, setName] = useState('');
  const go = (e) => {
    e?.preventDefault();
    if (!name.trim()) { ctx.toast('Digite como quer ser chamado.'); return; }
    ctx.store.create(name);
    ctx.bump();
  };
  const importFile = () => {
    const i = document.createElement('input');
    i.type = 'file'; i.accept = 'application/json,.json';
    i.onchange = async () => {
      try {
        const n = ctx.store.importJson(await i.files[0].text());
        ctx.toast(n ? n + ' perfil(is) importado(s).' : 'Nenhum perfil nesse arquivo.', n ? 'ok' : 'err');
        ctx.bump();
      } catch { ctx.toast('Arquivo de backup inválido.'); }
    };
    i.click();
  };
  return (
    <div className="page narrow" style={{ minHeight: '100dvh', display: 'flex', flexDirection: 'column', justifyContent: 'center', paddingBottom: 'calc(var(--sab) + 30px)' }}>
      <div className="stagger" style={{ textAlign: 'center' }}>
        <div style={{ width: 112, height: 112, margin: '0 auto 18px', borderRadius: 34, background: 'linear-gradient(160deg,#2b2140,#1b1724)', border: '1px solid rgba(194,180,255,.2)', display: 'grid', placeItems: 'center', boxShadow: '0 0 80px rgba(156,116,255,.35)' }}>
          <div style={{ width: 76, height: 76, borderRadius: 24, background: 'var(--cream)', display: 'grid', placeItems: 'center' }}><Logo size={58} /></div>
        </div>
        <div className="eyebrow muted">Bem-vindo ao</div>
        <h1 className="h1" style={{ fontSize: 44 }}>Watch<span style={{ color: 'var(--lavender)' }}>X</span></h1>
        <p className="muted" style={{ margin: '0 auto 26px', maxWidth: 320 }}>Seus complementos, seus filmes e a sua turma no mesmo play.</p>
      </div>
      <form onSubmit={go} className="stagger" style={{ maxWidth: 420, width: '100%', margin: '0 auto' }}>
        <label className="lbl">Como quer ser chamado?</label>
        <Field icon="user" placeholder="Seu nome ou apelido" value={name} maxLength={30} autoComplete="nickname" onChange={(e) => setName(e.target.value)} />
        <div style={{ height: 14 }} />
        <Btn icon="arrow" block type="submit">Entrar no WatchX</Btn>
        <div style={{ textAlign: 'center', marginTop: 12 }}>
          <Btn kind="ghost" size="sm" icon="download" type="button" onClick={importFile}>Importar backup de perfis</Btn>
        </div>
      </form>
      <p className="faint small" style={{ textAlign: 'center', marginTop: 26 }}><Icon name="lock" size={13} /> Tudo fica salvo só neste aparelho.</p>
    </div>
  );
}
