import { useEffect, useRef, useState } from 'react';
import { Avatar, Btn, Empty, Field, Icon, IconBtn, Img, Logo, Title } from '../ui.jsx';
import { posterUrls } from '../lib/media.js';
import { TopBar } from './TopBar.jsx';
import { PROFILE_COLORS } from '../core.js';

const colorFor = (id = '') => PROFILE_COLORS[[...id].reduce((a, c) => a + c.charCodeAt(0), 0) % PROFILE_COLORS.length];

async function hostIdOf(hostKey) {
  try {
    const raw = Uint8Array.from(atob(hostKey.replace(/-/g, '+').replace(/_/g, '/')), (c) => c.charCodeAt(0));
    const h = new Uint8Array(await crypto.subtle.digest('SHA-256', raw));
    let s = '';
    h.forEach((b) => (s += String.fromCharCode(b)));
    return btoa(s).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '').slice(0, 22);
  } catch { return ''; }
}

function Lobby({ ctx }) {
  const p = ctx.profile;
  const [name, setName] = useState('');
  const [code, setCode] = useState(ctx.joinCode || '');
  const [busy, setBusy] = useState('');
  const create = async (e) => { e.preventDefault(); setBusy('create'); await ctx.createRoom(name.trim() || 'Sala de ' + p.name); setBusy(''); };
  const join = async (e) => {
    e?.preventDefault();
    if (!code.trim()) { ctx.toast('Cole o link do convite.'); return; }
    setBusy('join'); await ctx.joinRoom(code.trim()); setBusy('');
  };
  const sats = [['VI', 0, 92, '#C2B4FF'], ['BX', 120, 70, '#8DDCC4'], ['AM', 230, 96, '#F0B6C6']];
  return (
    <div className="page">
      <TopBar ctx={ctx} />
      <Title eyebrow="Salas" lead="Crie uma sala, mande o convite e assistam sincronizados com chamada de voz.">Assistam juntos</Title>
      <div className="orbit" aria-hidden="true">
        <div className="ring" style={{ width: 180, height: 180 }} />
        <div className="ring" style={{ width: 280, height: 280, opacity: 0.5 }} />
        {sats.map(([t, a, r, c]) => (
          <div key={t} className="sat" style={{ animationDelay: -(a / 360) * 26 + 's' }}>
            <span style={{ left: r, top: 0, animationDelay: -(a / 360) * 26 + 's' }}><Avatar name={t} color={c} size={36} /></span>
          </div>
        ))}
        <div className="center"><Logo size={52} /></div>
        <span className="bubble" style={{ left: 'calc(50% + 46px)', top: 26 }}>Essa cena! ✦</span>
      </div>
      <div className="grid" style={{ gridTemplateColumns: 'repeat(auto-fit,minmax(min(100%,340px),1fr))', gap: 14 }}>
        <form className="card cream stagger" onSubmit={create}>
          <div className="eyebrow">Nova sala</div>
          <h2 className="h2" style={{ margin: '6px 0 2px' }}>Você comanda o play.</h2>
          <p className="muted small" style={{ margin: '0 0 14px' }}>Todo mundo vê a mesma cena no mesmo segundo.</p>
          <Field className="light" placeholder={'Sala de ' + p.name} value={name} maxLength={80} onChange={(e) => setName(e.target.value)} />
          <Btn block icon="plus" style={{ marginTop: 10 }} busy={busy === 'create'} type="submit">Criar sala</Btn>
        </form>
        <form className="card stagger" onSubmit={join}>
          <div className="eyebrow">Tem um convite?</div>
          <h2 className="h2" style={{ margin: '6px 0 14px' }}>Entrar em uma sala</h2>
          <Field icon="link" placeholder="Link do convite" value={code} onChange={(e) => setCode(e.target.value)} autoCapitalize="off" autoCorrect="off" inputMode="url" />
          <Btn block kind="secondary" icon="arrow" style={{ marginTop: 10 }} busy={busy === 'join'} type="submit">Entrar</Btn>
          {p.lastInvite && (
            <button type="button" className="item press" style={{ marginTop: 12 }} onClick={() => { setBusy('join'); ctx.joinRoom(p.lastInvite).finally(() => setBusy('')); }}>
              <span className="ico"><Icon name="replay" size={19} /></span>
              <span className="grow"><b className="clamp1" style={{ display: 'block', fontSize: 14 }}>Voltar para {p.lastRoomName || 'a última sala'}</b><span className="muted small">Mesmo convite de antes</span></span>
              <Icon name="arrow" size={17} />
            </button>
          )}
        </form>
      </div>
    </div>
  );
}

function CallBar({ ctx, rs }) {
  const call = ctx.call;
  const inCall = rs.peers.filter((x) => x.inCall);
  const [busy, setBusy] = useState(false);
  const join = async () => {
    setBusy(true);
    try { await call.join(); } catch (e) { ctx.toast(e?.name === 'NotAllowedError' ? 'Permita o microfone para entrar na call.' : e.message || 'Não foi possível abrir o microfone.'); }
    setBusy(false);
  };
  if (!rs.inCall) {
    return (
      <div className="callbar">
        <Icon name="phone" size={19} color="var(--muted)" />
        <span className="grow small" style={{ fontWeight: 600 }}>{inCall.length ? inCall.map((x) => x.name).slice(0, 2).join(', ') + (inCall.length > 2 ? ' e +' + (inCall.length - 2) : '') + ' na call' : 'Ninguém na call ainda'}</span>
        <Btn size="xs" icon="phone" busy={busy} onClick={join}>Entrar na call</Btn>
      </div>
    );
  }
  return (
    <div className="callbar live">
      <div className="stack">{inCall.slice(0, 4).map((x) => <Avatar key={x.id} name={x.name} color={x.id === rs.ownId ? ctx.profile.color : colorFor(x.id)} photo={x.id === rs.ownId ? ctx.profile.photo : null} size={30} />)}</div>
      <span className="grow small" style={{ fontWeight: 700 }}>{inCall.length} na call</span>
      {call.blocked && <Btn size="xs" kind="light" icon="audio" onClick={() => call.unlock()}>Ativar áudio</Btn>}
      <IconBtn icon={rs.muted ? 'micoff' : 'mic'} label={rs.muted ? 'Ligar microfone' : 'Silenciar'} className={rs.muted ? 'on' : ''} onClick={() => call.mute()} />
      <IconBtn icon={call.deafened ? 'headoff' : 'headphones'} label={call.deafened ? 'Ouvir a sala' : 'Ensurdecer'} className={call.deafened ? 'on' : ''} onClick={() => call.deafen()} />
      <button className="icon-btn" style={{ background: 'rgba(241,154,168,.18)', color: 'var(--danger)', borderColor: 'transparent' }} aria-label="Sair da call" onClick={() => call.leave()}><Icon name="phoneoff" size={19} /></button>
    </div>
  );
}

function Chat({ ctx, rs }) {
  const [text, setText] = useState('');
  const end = useRef();
  useEffect(() => { end.current?.scrollIntoView({ block: 'nearest', behavior: 'smooth' }); }, [rs.chat.length]);
  const send = (e) => { e.preventDefault(); if (!text.trim()) return; ctx.room.sendChat(text); setText(''); };
  return (
    <>
      <div className="chat">
        {!rs.chat.length && <p className="faint small" style={{ textAlign: 'center', margin: '60px 0' }}>Diga oi para a turma ✦</p>}
        {rs.chat.map((m) => (
          <div key={m.id} className={'msg' + (m.system ? ' sys' : m.sender === rs.ownId ? ' me' : '')}>
            {!m.system && m.sender !== rs.ownId && <div className="who">{m.name}</div>}
            <div className="body">{m.text}</div>
          </div>
        ))}
        <div ref={end} />
      </div>
      <form className="composer" onSubmit={send}>
        <Field placeholder="Mensagem…" value={text} maxLength={1500} onChange={(e) => setText(e.target.value)} enterKeyHint="send" />
        <button className="icon-btn big on" aria-label="Enviar" type="submit" style={{ background: 'var(--primary)' }}><Icon name="send" size={20} /></button>
      </form>
    </>
  );
}

function Queue({ ctx, rs }) {
  if (!rs.queue.length) {
    return <Empty icon="queue" title="Fila vazia" text={rs.isHost ? 'Escolha títulos no Cinema ou no YouTube para tocar ou guardar aqui.' : 'Escolha um título no Cinema ou no YouTube e ele vira uma sugestão para o anfitrião.'}>
      <Btn size="sm" kind="secondary" icon="film" onClick={() => ctx.goTab('explore')}>Cinema</Btn><Btn size="sm" kind="secondary" icon="youtube" onClick={() => ctx.goTab('youtube')}>YouTube</Btn>
    </Empty>;
  }
  return (
    <div className="list">
      {rs.queue.map((s, i) => (
        <div key={i + s.videoId} className="item">
          <span className="ico" style={{ overflow: 'hidden' }}>{posterUrls(s.media).length ? <Img bare src={posterUrls(s.media)} style={{ width: '100%', height: '100%', objectFit: 'cover' }} /> : <Icon name="film" />}</span>
          <span className="grow"><b className="clamp1" style={{ display: 'block', fontSize: 14 }}>{s.media.name}</b><span className="muted small">{s.source.ytId ? 'YouTube' : (s.source.name || '').split('\n')[0]}</span></span>
          {rs.isHost && <>
            <Btn size="xs" icon="play" onClick={() => { ctx.room.choose(s, 0); ctx.room.removeSuggestion(i); }}>Tocar</Btn>
            <IconBtn icon="close" label="Remover" className="plain" onClick={() => ctx.room.removeSuggestion(i)} />
          </>}
        </div>
      ))}
    </div>
  );
}

function Poll({ ctx, rs }) {
  const poll = rs.poll;
  const [q, setQ] = useState('');
  const [opts, setOpts] = useState(() => {
    const fromQueue = rs.queue.slice(0, 4).map((s) => s.media.name);
    return fromQueue.length >= 2 ? fromQueue : ['', ''];
  });
  const [making, setMaking] = useState(false);
  const create = () => {
    try { ctx.room.createPoll(q, opts); setMaking(false); setQ(''); } catch (e) { ctx.toast(e.message); }
  };
  if (making || (!poll && rs.isHost)) {
    return (
      <div className="card">
        <b>Nova votação</b>
        <Field placeholder="O que vamos assistir?" value={q} onChange={(e) => setQ(e.target.value)} style={{}} className="" />
        <div className="col" style={{ marginTop: 10 }}>
          {opts.map((o, i) => (
            <Field key={i} icon="vote" placeholder={'Opção ' + (i + 1)} value={o} maxLength={100} onChange={(e) => setOpts(opts.map((x, j) => (j === i ? e.target.value : x)))}
              right={opts.length > 2 && <button type="button" aria-label="Remover opção" onClick={() => setOpts(opts.filter((_, j) => j !== i))}><Icon name="close" size={16} /></button>} />
          ))}
        </div>
        <div className="row" style={{ marginTop: 10 }}>
          {opts.length < 8 && <Btn size="xs" kind="secondary" icon="plus" onClick={() => setOpts([...opts, ''])}>Opção</Btn>}
          <div className="grow" />
          {poll && <Btn size="xs" kind="secondary" onClick={() => setMaking(false)}>Cancelar</Btn>}
          <Btn size="xs" icon="check" onClick={create}>Abrir votação</Btn>
        </div>
      </div>
    );
  }
  if (!poll) return <Empty icon="vote" title="Nenhuma votação" text="Quando o anfitrião abrir uma votação, ela aparece aqui." />;
  const votes = Object.values(poll.votes || {});
  const mine = poll.votes?.[rs.ownId];
  return (
    <div className="card">
      <div className="row"><span className="eyebrow grow">{poll.closed ? 'Votação encerrada' : 'Votação aberta'}</span><span className="faint small">{votes.length} voto(s)</span></div>
      <h2 className="h2" style={{ margin: '6px 0 12px' }}>{poll.question}</h2>
      <div className="col" style={{ gap: 8 }}>
        {poll.options.map((o) => {
          const n = votes.filter((v) => v === o).length;
          const pct = votes.length ? Math.round((n / votes.length) * 100) : 0;
          return (
            <button key={o} className={'vote' + (mine === o ? ' mine' : '')} disabled={poll.closed} onClick={() => ctx.room.vote(o)}>
              <span className="fill" style={{ width: pct + '%' }} />
              <span className="grow" style={{ fontWeight: 700 }}>{o}</span>
              {mine === o && <Icon name="check" size={16} color="var(--lavender)" />}
              <span className="small muted">{pct}%</span>
            </button>
          );
        })}
      </div>
      {rs.isHost && (
        <div className="row" style={{ marginTop: 12 }}>
          {!poll.closed && <Btn size="xs" kind="secondary" onClick={() => ctx.room.closePoll()}>Encerrar</Btn>}
          <Btn size="xs" kind="ghost" icon="plus" onClick={() => setMaking(true)}>Nova votação</Btn>
        </div>
      )}
    </div>
  );
}

function People({ ctx, rs, hostId }) {
  return (
    <div className="list">
      {rs.peers.map((x) => {
        const me = x.id === rs.ownId;
        const st = !me && x.inCall && rs.inCall ? ctx.call?.status(x.id) : '';
        return (
          <div key={x.id} className="item">
            <Avatar name={x.name} color={me ? ctx.profile.color : colorFor(x.id)} photo={me ? ctx.profile.photo : null} size={42} />
            <span className="grow">
              <b className="clamp1" style={{ display: 'block', fontSize: 14 }}>{x.name}{me ? ' (você)' : ''}</b>
              <span className="muted small">{x.id === hostId || (me && rs.isHost) ? 'Anfitrião' : 'Convidado'}{x.inCall ? ' · na call' + (st === 'connected' ? '' : st ? ' · ' + (st === 'failed' ? 'sem áudio' : 'conectando') : '') : ''}</span>
            </span>
            {(x.id === hostId || (me && rs.isHost)) && <Icon name="crown" size={18} color="var(--gold)" />}
            {x.inCall && <Icon name={x.muted ? 'micoff' : 'mic'} size={18} color={x.muted ? 'var(--danger)' : 'var(--mint)'} />}
          </div>
        );
      })}
    </div>
  );
}

function Live({ ctx }) {
  const rs = ctx.roomState;
  const [tab, setTab] = useState('chat');
  const [hostId, setHostId] = useState('');
  useEffect(() => { const h = ctx.room?.invite?.host; if (h) hostIdOf(h).then(setHostId); }, [rs.invite]);
  const link = ctx.inviteLink(rs.invite);
  const share = async () => {
    try {
      if (navigator.share) await navigator.share({ title: rs.name, text: 'Assista comigo no WatchX', url: link });
      else { await navigator.clipboard.writeText(link); ctx.toast('Convite copiado. Envie para seus amigos.', 'ok'); }
    } catch (e) { if (e?.name !== 'AbortError') copy(); }
  };
  const copy = async () => {
    try { await navigator.clipboard.writeText(link); ctx.toast('Convite copiado. Envie para seus amigos.', 'ok'); } catch { prompt('Copie o convite:', link); }
  };
  const docked = !!ctx.play && ctx.mode === 'inline';
  const status = rs.connected ? (rs.hostOnline || rs.isHost ? 'Conectado' : rs.status) : rs.status;
  return (
    <div className={'page' + (docked ? ' room-with-player' : '')}>
      <div className="room-side">
        {!docked && <TopBar ctx={ctx} />}
        <div className="roomhead">
          <div className="grow">
            <div className="status"><span className={'livedot' + (rs.connected ? (rs.hostOnline ? '' : ' off') : ' bad')} />{rs.isHost ? 'Você é o anfitrião' : 'Convidado'} · {status}</div>
            <h1 className="h2" style={{ fontSize: 24, margin: '6px 0 0' }}>{rs.name}</h1>
          </div>
          <IconBtn icon="logout" label="Sair da sala" onClick={() => { ctx.leaveRoom(); ctx.toast('Você saiu da sala.', 'info'); }} />
        </div>
        <div className="row" style={{ marginTop: 14 }}>
          <Btn size="sm" icon="share" style={{ flex: 1 }} onClick={share}>Convidar</Btn>
          <Btn size="sm" kind="secondary" icon="copy" style={{ flex: 1 }} onClick={copy}>Copiar convite</Btn>
        </div>
        {!ctx.play && (
          <div className="item" style={{ marginTop: 12 }}>
            <span className="ico" style={{ width: 54, height: 54 }}><Icon name="film" /></span>
            <span className="grow">
              <span className="eyebrow muted" style={{ fontSize: 9.5 }}>Nada tocando</span>
              <b style={{ display: 'block', fontSize: 15 }}>{rs.isHost ? 'Escolha algo para a turma' : 'Aguardando o anfitrião escolher'}</b>
            </span>
            <IconBtn icon="search" label="Escolher" onClick={() => ctx.goTab('explore')} />
          </div>
        )}
        <div style={{ marginTop: 12 }}><CallBar ctx={ctx} rs={rs} /></div>
        <div className="tabs" style={{ marginTop: 12 }}>
          {[['chat', 'chat', 'Chat'], ['queue', 'queue', 'Fila' + (rs.queue.length ? ' · ' + rs.queue.length : '')], ['poll', 'vote', 'Votação'], ['people', 'users', String(rs.peers.length)]].map(([id, ic, l]) => (
            <button key={id} className={tab === id ? 'on' : ''} onClick={() => setTab(id)}><Icon name={ic} size={16} />{l}</button>
          ))}
        </div>
        <div style={{ marginTop: 14 }} key={tab} className="stagger">
          {tab === 'chat' && <Chat ctx={ctx} rs={rs} />}
          {tab === 'queue' && <Queue ctx={ctx} rs={rs} />}
          {tab === 'poll' && <Poll ctx={ctx} rs={rs} />}
          {tab === 'people' && <People ctx={ctx} rs={rs} hostId={hostId} />}
        </div>
      </div>
    </div>
  );
}

export default function Rooms({ ctx }) {
  return ctx.roomState?.active ? <Live ctx={ctx} /> : <Lobby ctx={ctx} />;
}
