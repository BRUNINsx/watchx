// WatchX web room peer driven by JSON lines on stdin; prints JSON events on stdout.
// node peer.mjs host <brokerUrl> <name>      |  node peer.mjs guest <encodedInvite> <name>
import { Identity, makeInvite, Room } from './web.mjs';
import readline from 'node:readline';
const [role, arg, name] = process.argv.slice(2);
const out = (o) => process.stdout.write(JSON.stringify(o) + '\n');
const profile = { id: 'p1', name, settings: { broker: role === 'host' ? arg : '' }, history: [], favorites: [], addons: [] };
const room = new Room(profile, () => {});
let last = '';
room.onUpdate = () => {
  const s = room.state();
  const sig = JSON.stringify({ c: s.connected, n: s.name, p: s.peers.map((x) => x.name + x.inCall), ch: s.chat.length, q: s.queue.length, poll: s.poll, sel: s.selection?.media?.name, pl: s.playing, st: s.status });
  if (sig !== last) { last = sig; out({ type: 'state', connected: s.connected, name: s.name, status: s.status, isHost: s.isHost, ownId: s.ownId, peers: s.peers.map((x) => x.name), chat: s.chat.map((m) => m.text), queue: s.queue.map((x) => x.media.name), poll: s.poll, selection: s.selection?.media?.name || null, playing: s.playing, position: Math.round(s.position) }); }
};
room.onPlayback = (sel, pos, playing, changed) => out({ type: 'playback', selection: sel?.media?.name || null, position: Math.round(pos), playing, changed });
room.onSignal = (from, data) => out({ type: 'signal', from, data });
room.onError = (m) => out({ type: 'error', message: m });
if (role === 'host') {
  await room.create('Sala do Web');
  out({ type: 'invite', encoded: room.invite.encoded, ownId: room.ownId });
} else {
  const raw = JSON.parse(Buffer.from(arg.replace(/-/g, '+').replace(/_/g, '/'), 'base64').toString());
  const secret = Uint8Array.from(Buffer.from(raw.k.replace(/-/g, '+').replace(/_/g, '/'), 'base64'));
  room.identity = await Identity.load(profile);
  await room.enter(await makeInvite(raw.h, raw.b, secret), 'Entrando na sala…');
  out({ type: 'joined', ownId: room.ownId });
}
const rl = readline.createInterface({ input: process.stdin });
rl.on('line', (line) => {
  const c = JSON.parse(line);
  if (c.cmd === 'chat') room.sendChat(c.text);
  if (c.cmd === 'choose') room.choose(c.selection, c.position || 0);
  if (c.cmd === 'suggest') room.suggest(c.selection);
  if (c.cmd === 'poll') room.createPoll(c.question, c.options);
  if (c.cmd === 'vote') room.vote(c.option);
  if (c.cmd === 'pause') { room.playing = false; room.position = c.position; room.playbackChanged(); }
  if (c.cmd === 'call') room.setCall(true, false);
  if (c.cmd === 'signal') room.signal(c.target, c.data);
  if (c.cmd === 'leave') { room.leave(); setTimeout(() => process.exit(0), 300); }
});
