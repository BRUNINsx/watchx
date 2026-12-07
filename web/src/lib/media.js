import { streamUrl } from '../core.js';

export const LANGS = {
  por: 'Português', pt: 'Português', pob: 'Português (BR)', 'pt-br': 'Português (BR)', ptbr: 'Português (BR)', pb: 'Português (BR)',
  eng: 'English', en: 'English', spa: 'Español', es: 'Español', fre: 'Français', fra: 'Français', fr: 'Français',
  ger: 'Deutsch', deu: 'Deutsch', de: 'Deutsch', ita: 'Italiano', it: 'Italiano', jpn: '日本語', ja: '日本語',
};
export const langLabel = (c = '') => LANGS[c.toLowerCase()] || c.toUpperCase() || 'Legenda';
export const isPt = (c = '') => /^(por|pt|pob|pt-br|ptbr|pb)$/i.test(c);
export const langMatches = (code, pref) => (pref === 'por' ? isPt(code) : pref === 'eng' ? /^(eng|en)$/i.test(code) : pref === 'spa' ? /^(spa|es)$/i.test(code) : false);

const human = (b) => (b >= 2 ** 30 ? (b / 2 ** 30).toFixed(1) + ' GB' : (b / 2 ** 20).toFixed(0) + ' MB');

/** Parses quality, tags and whether a Stremio stream can play inside the browser. */
export function streamInfo(s, profile) {
  const text = `${s.name || ''} ${s.title || s.description || ''} ${s.behaviorHints?.filename || ''}`.toLowerCase();
  const q = /2160p|\b4k\b|uhd/.test(text) ? '4K' : /1440p/.test(text) ? '1440p' : /1080p|fhd|full ?hd/.test(text) ? '1080p'
    : /720p|\bhd\b/.test(text) ? '720p' : /480p|\bsd\b/.test(text) ? '480p' : /\bcam\b|hdcam|\bts\b|telesync/.test(text) ? 'CAM' : '';
  const rank = { '4K': 5, '1440p': 4, '1080p': 3, '720p': 2, '480p': 1, CAM: -1 }[q] ?? 0;
  const tags = [];
  if (/dolby ?vision|\bdv\b|dovi/.test(text)) tags.push('Dolby Vision');
  else if (/hdr10\+|hdr10|\bhdr\b/.test(text)) tags.push('HDR');
  if (/atmos/.test(text)) tags.push('Atmos');
  if (/x265|hevc|h\.?265/.test(text)) tags.push('HEVC');
  if (/dublado|dual|pt-br|ptbr|portugu/.test(text)) tags.push('PT-BR');
  const title = String(s.title || s.description || '');
  const size = s.behaviorHints?.videoSize ? human(s.behaviorHints.videoSize) : title.match(/(\d+(?:[.,]\d+)?)\s?(GB|MB|GiB|MiB)/i)?.[0];
  const seeds = Number(title.match(/👤\s?(\d+)/)?.[1] || title.match(/seeds?:?\s?(\d+)/i)?.[1]) || undefined;
  const headline = title.split('\n').map((l) => l.trim()).find(Boolean) || s.name || 'Fonte';
  const addonName = s._watchx?.addonName || String(s.name || '').split('\n')[0];
  let playable = true, note = '', kind = s.ytId ? 'youtube' : s.infoHash ? 'torrent' : s.url ? 'direct' : 'external';
  if (kind === 'external') { playable = false; note = 'abre fora do WatchX'; }
  else if (kind !== 'youtube') {
    try { streamUrl(s, profile); } catch (e) { playable = false; note = kind === 'torrent' ? 'torrent · precisa do app Android ou de um servidor' : 'só no app Android'; }
  }
  if (playable && /\.mkv(\?|$)/i.test(s.url || s.behaviorHints?.filename || '')) note = 'MKV · pode não tocar no iPhone';
  return { raw: s, q, rank, tags, size, seeds, headline, addonName, playable, note, kind };
}

/** Selection without the (possibly huge) episode list, as rooms and history keep it. */
export function lean(sel) {
  if (!sel) return sel;
  const { videos, ...media } = sel.media || {};
  return { ...sel, media };
}

export function episodeOf(videoId = '') {
  const m = String(videoId).match(/:(\d+):(\d+)$/);
  return m ? { season: +m[1], episode: +m[2], label: `T${m[1]} · E${m[2]}` } : null;
}

export function sortedVideos(meta) {
  return [...(meta?.videos || [])].sort((a, b) => (a.season || 0) - (b.season || 0) || (a.episode ?? a.number ?? 0) - (b.episode ?? b.number ?? 0));
}

export function nextVideo(meta, videoId) {
  const vs = sortedVideos(meta).filter((v) => (v.season || 0) > 0);
  const i = vs.findIndex((v) => v.id === videoId || videoId?.endsWith(':' + v.season + ':' + (v.episode ?? v.number)));
  return i >= 0 ? vs[i + 1] || null : null;
}

/** Best stream to continue with: same addon and quality as the current one when possible. */
export function pickSimilar(streams, current, profile) {
  const infos = streams.map((s) => streamInfo(s, profile)).filter((i) => i.playable && i.q !== 'CAM');
  if (!infos.length) return null;
  const cur = current ? streamInfo(current, profile) : null;
  const score = (i) => (cur && i.addonName === cur.addonName ? 10 : 0) + (cur && i.q === cur.q ? 5 : 0) + (i.kind === 'direct' ? 2 : 0) + Math.min(i.rank, 3);
  return infos.sort((a, b) => score(b) - score(a))[0].raw;
}

export const year = (m) => String(m?.releaseInfo || '').slice(0, 4);
export const typeLabel = (t) => ({ series: 'Série', youtube: 'YouTube', channel: 'Canal', tv: 'TV' })[t] || 'Filme';
