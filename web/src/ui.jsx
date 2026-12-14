import { useEffect, useRef, useState } from 'react';
import { ICONS, FILLED } from './icons.js';
import { posterUrls } from './lib/media.js';

export const LOGO_PATH =
  'M39 164 C36 139 49 90 62 65 C68 51 80 47 92 58 L124 90 C131 97 139 97 146 90 L180 56 C192 47 205 51 211 65 C224 99 231 140 229 165 C239 173 249 183 244 191 C240 198 226 197 217 197 C195 219 168 227 135 227 C101 227 73 219 51 198 C34 199 17 198 18 187 C19 179 27 171 39 164 Z M76 137 C86 125 99 121 111 126 C121 130 125 136 136 136 C148 136 154 128 165 126 C180 121 192 126 201 140 C211 155 214 172 203 186 C190 202 163 204 136 204 C108 204 84 201 72 188 C59 174 62 152 76 137 Z M112 163 C112 176 107 184 100 184 C93 184 88 176 88 163 C88 150 93 142 100 142 C107 142 112 150 112 163 Z M158 146 C153 142 148 145 148 151 L148 176 C148 181 152 184 157 181 L174 169 C179 166 179 161 174 158 Z M136 7 C134 25 131 29 116 32 C131 35 134 39 136 57 C138 39 141 35 156 32 C141 29 138 25 136 7 Z';

export function Icon({ name, size = 22, color, style, className = '' }) {
  const d = ICONS[name] || ICONS.spark;
  const fill = FILLED.has(name);
  return (
    <svg className={'ic ' + className} width={size} height={size} viewBox="0 0 24 24" style={{ color, ...style }} aria-hidden="true"
      fill={fill ? 'currentColor' : 'none'} stroke={fill ? 'none' : 'currentColor'} strokeWidth="1.75" strokeLinecap="round" strokeLinejoin="round">
      <path d={d} />
    </svg>
  );
}

export function Logo({ size = 30, color = '#9C74FF' }) {
  return (
    <svg className="logo" width={size} height={size} viewBox="17 6 230 230" aria-hidden="true">
      <path fill={color} fillRule="evenodd" d={LOGO_PATH} />
    </svg>
  );
}

export function Wordmark({ size = 21 }) {
  return (
    <span className="brand" style={{ fontSize: size }}>
      <Logo size={size * 1.35} />
      <span>Watch<span className="x">X</span></span>
    </span>
  );
}

export function initials(name = '') {
  const parts = name.trim().split(/\s+/).filter(Boolean);
  if (!parts.length) return '?';
  return (parts.length > 1 ? parts[0][0] + parts[1][0] : parts[0].slice(0, 2)).toUpperCase();
}

export function Avatar({ name, color = '#C2B4FF', photo, size = 40, style }) {
  return (
    <span className="avatar" style={{ width: size, height: size, background: color, fontSize: size * 0.36, ...style }}>
      {photo ? <img src={photo} alt="" /> : initials(name)}
    </span>
  );
}

export function EditableAvatar({ profile, size = 64, onPick }) {
  return (
    <button className="avatar-edit" onClick={onPick} aria-label="Trocar foto de perfil">
      <Avatar name={profile.name} color={profile.color} photo={profile.photo} size={size} />
      <span className="badge"><Icon name="camera" size={Math.max(12, size * 0.2)} /></span>
    </button>
  );
}

export function Btn({ children, icon, kind = 'primary', size, block, busy, className = '', ...rest }) {
  return (
    <button className={['btn', kind, size, block && 'block', className].filter(Boolean).join(' ')} disabled={busy || rest.disabled} {...rest}>
      {busy ? <span className="spin" /> : icon && <Icon name={icon} size={size === 'xs' ? 15 : 18} />}
      {children}
    </button>
  );
}

export function IconBtn({ icon, label, className = '', size = 20, ...rest }) {
  return (
    <button className={'icon-btn ' + className} aria-label={label} title={label} {...rest}>
      <Icon name={icon} size={size} />
    </button>
  );
}

export function Field({ icon, className = '', right, inputRef, ...rest }) {
  return (
    <label className={'field ' + className}>
      {icon && <Icon name={icon} size={19} />}
      <input ref={inputRef} {...rest} />
      {right}
    </label>
  );
}

export function Toggle({ on, onChange, label }) {
  return <button role="switch" aria-checked={on} aria-label={label} className={'toggle' + (on ? ' on' : '')} onClick={() => onChange(!on)} />;
}

export function Spinner({ size = 34 }) {
  return <span className="spin" style={{ width: size, height: size }} />;
}

export function Empty({ icon = 'info', title, text, children }) {
  return (
    <div className="empty">
      <div className="bubble"><Icon name={icon} size={24} /></div>
      <b className="h3">{title}</b>
      {text && <p>{text}</p>}
      {children && <div className="row wrap" style={{ justifyContent: 'center', marginTop: 8 }}>{children}</div>}
    </div>
  );
}

/** Image with a retry and fallbacks: src may be one URL or a list of candidates, tried in order. */
export function Img({ src, alt = '', className = '', fallback = 'film', bare = false, eager = false, style }) {
  const list = (Array.isArray(src) ? src : [src]).filter(Boolean);
  const sig = list.join('|');
  const [at, setAt] = useState({ i: 0, retry: 0 });
  const [state, setState] = useState(list.length ? 'loading' : 'error');
  useEffect(() => { setAt({ i: 0, retry: 0 }); setState(list.length ? 'loading' : 'error'); }, [sig]);
  const timer = useRef();
  useEffect(() => () => clearTimeout(timer.current), []);
  const url = list[at.i];
  const failed = () => {
    // First miss on a candidate: wait and ask again (metahub renders new posters on demand), then move on.
    if (at.retry === 0) { timer.current = setTimeout(() => setAt((a) => ({ ...a, retry: 1 })), 1400); return; }
    if (at.i + 1 < list.length) setAt({ i: at.i + 1, retry: 0 });
    else setState('error');
  };
  const shownUrl = url && at.retry ? url + (url.includes('?') ? '&' : '?') + 'r=1' : url;
  return (
    <>
      {!bare && state !== 'ok' && <span className="ph"><Icon name={fallback} size={26} /></span>}
      {url && state !== 'error' && (
        <img key={shownUrl} src={shownUrl} alt={alt} loading={eager ? 'eager' : 'lazy'} decoding="async" style={style} className={(state === 'ok' ? 'ok ' : '') + className}
          onLoad={() => setState('ok')} onError={failed} referrerPolicy="no-referrer" />
      )}
    </>
  );
}

export function Poster({ meta, onClick, progress }) {
  const year = String(meta.releaseInfo || '').slice(0, 4);
  return (
    <button className="poster" onClick={() => onClick(meta)}>
      <div className="art">
        <Img src={posterUrls(meta)} alt={meta.name} />
        {meta.imdbRating && <span className="tag gold rate">★ {meta.imdbRating}</span>}
        {progress > 0 && <div className="pbar"><i style={{ width: Math.min(100, progress * 100) + '%' }} /></div>}
      </div>
      <div className="name clamp2">{meta.name}</div>
      {year && <div className="sub">{year}</div>}
    </button>
  );
}

export function PosterSkeleton({ count = 6 }) {
  return Array.from({ length: count }, (_, i) => (
    <div key={i} className="poster"><div className="art skel" style={{ border: 0 }} /><div className="skel" style={{ height: 12, marginTop: 9, width: '80%', borderRadius: 6 }} /></div>
  ));
}

/** Bottom sheet (centered dialog on wide screens) with an exit animation. */
export function Sheet({ open, onClose, title, subtitle, children, wide }) {
  const [shown, setShown] = useState(open);
  const [closing, setClosing] = useState(false);
  const timer = useRef();
  useEffect(() => {
    if (open) { clearTimeout(timer.current); setShown(true); setClosing(false); }
    else if (shown) { setClosing(true); timer.current = setTimeout(() => { setShown(false); setClosing(false); }, 230); }
  }, [open]);
  useEffect(() => {
    if (!shown) return;
    const k = (e) => e.key === 'Escape' && onClose?.();
    window.addEventListener('keydown', k);
    return () => window.removeEventListener('keydown', k);
  }, [shown, onClose]);
  if (!shown) return null;
  return (
    <div className={'scrim' + (closing ? ' closing' : '')} onMouseDown={(e) => e.target === e.currentTarget && onClose?.()}>
      <div className="sheet" style={wide ? { maxWidth: 760 } : undefined} role="dialog" aria-modal="true">
        <div className="grab" />
        {title && <h2>{title}</h2>}
        {subtitle && <p className="muted" style={{ margin: '0 0 14px', fontSize: 14 }}>{subtitle}</p>}
        {children}
      </div>
    </div>
  );
}

export function Toasts({ items }) {
  return (
    <div className="toasts" aria-live="polite">
      {items.map((t) => (
        <div key={t.id} className={'toast ' + (t.kind || '') + (t.out ? ' out' : '')}>
          <span className="ti"><Icon name={t.kind === 'ok' ? 'check' : t.kind === 'err' ? 'info' : 'spark'} size={15} /></span>
          <span>{t.text}</span>
        </div>
      ))}
    </div>
  );
}

export function Aurora() {
  return <div className="aurora" aria-hidden="true"><i /><i /><i /></div>;
}

export function Title({ eyebrow, children, lead }) {
  return (
    <div className="stagger">
      {eyebrow && <div className="eyebrow">{eyebrow}</div>}
      <h1 className="h1">{children}<span className="dot">.</span></h1>
      {lead && <p className="lead">{lead}</p>}
    </div>
  );
}
