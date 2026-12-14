import { useState } from 'react';
import { Avatar, Btn, EditableAvatar, Field, Icon, IconBtn, Sheet } from '../ui.jsx';
import { changePhoto } from './Settings.jsx';

export default function Profiles({ ctx }) {
  const { store } = ctx;
  const [adding, setAdding] = useState(false);
  const [name, setName] = useState('');
  const [del, setDel] = useState(null);
  const active = store.profile?.id;
  const choose = (id) => {
    if (id !== active && ctx.roomState?.active) ctx.leaveRoom();
    store.select(id);
    ctx.bump();
    ctx.goBack();
  };
  const create = (e) => {
    e.preventDefault();
    if (!name.trim()) return;
    if (ctx.roomState?.active) ctx.leaveRoom();
    store.create(name);
    setName(''); setAdding(false);
    ctx.bump();
    ctx.goBack();
  };
  return (
    <div className="page narrow">
      <div className="topbar">
        <IconBtn icon="back" label="Voltar" onClick={ctx.goBack} />
        <div><div className="eyebrow muted" style={{ fontSize: 9.5 }}>Quem está assistindo?</div><b style={{ fontSize: 18 }}>Perfis</b></div>
      </div>
      <div className="list stagger" style={{ marginTop: 10 }}>
        {store.profiles.map((p) => (
          <div key={p.id} className="item" style={p.id === active ? { borderColor: 'rgba(194,180,255,.5)', background: 'rgba(43,33,64,.8)' } : null}>
            <EditableAvatar profile={p} size={52} onPick={() => changePhoto(ctx, p.id)} />
            <button className="grow" style={{ textAlign: 'left' }} onClick={() => choose(p.id)}>
              <b className="h3 clamp1" style={{ display: 'block' }}>{p.name}</b>
              <span className="muted small">{p.id === active ? 'Perfil atual' : 'Toque para entrar'} · {p.history.length} assistidos</span>
            </button>
            {p.id === active ? <Icon name="check" color="var(--mint)" /> : <IconBtn icon="trash" label="Excluir perfil" className="plain" onClick={() => setDel(p)} />}
          </div>
        ))}
      </div>
      {adding ? (
        <form onSubmit={create} className="card" style={{ marginTop: 14 }}>
          <Field icon="user" placeholder="Nome do novo perfil" value={name} maxLength={30} autoFocus onChange={(e) => setName(e.target.value)} />
          <div className="row" style={{ marginTop: 10 }}><Btn size="sm" icon="check" type="submit" style={{ flex: 1 }}>Criar perfil</Btn><Btn size="sm" kind="secondary" type="button" onClick={() => setAdding(false)}>Cancelar</Btn></div>
        </form>
      ) : (
        <Btn kind="secondary" block icon="plus" style={{ marginTop: 14 }} onClick={() => setAdding(true)}>Novo perfil</Btn>
      )}
      <Sheet open={!!del} onClose={() => setDel(null)} title="Excluir perfil?" subtitle={del ? `O histórico, os salvos e a foto de ${del.name} saem deste aparelho.` : ''}>
        {del && (
          <div className="row" style={{ marginTop: 6 }}>
            <Avatar name={del.name} color={del.color} photo={del.photo} size={44} />
            <div className="grow" />
            <Btn kind="secondary" size="sm" onClick={() => setDel(null)}>Cancelar</Btn>
            <Btn kind="danger" size="sm" icon="trash" onClick={() => { store.deleteProfile(del.id); setDel(null); ctx.bump(); }}>Excluir</Btn>
          </div>
        )}
      </Sheet>
    </div>
  );
}
