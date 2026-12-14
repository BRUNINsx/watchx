import { Avatar, Wordmark, IconBtn } from '../ui.jsx';

/** Header shared by the main tabs. */
export function TopBar({ ctx }) {
  const p = ctx.profile;
  return (
    <div className="topbar">
      <Wordmark />
      <div className="grow" />
      <IconBtn icon="settings" label="Configurações" className="plain" onClick={() => ctx.open({ name: 'settings' })} />
      <button onClick={() => ctx.open({ name: 'profiles' })} aria-label="Perfis" className="press" style={{ borderRadius: '50%' }}>
        <Avatar name={p.name} color={p.color} photo={p.photo} size={38} />
      </button>
    </div>
  );
}
