import { streamUrl, fetchJson, addonResource, addonSupports, videoIdFor } from '../core.js';

export const LANGS = {
  por: 'Português', pt: 'Português', pob: 'Português (BR)', 'pt-br': 'Português (BR)', ptbr: 'Português (BR)', pb: 'Português (BR)',
  eng: 'English', en: 'English', spa: 'Español', es: 'Español', fre: 'Français', fra: 'Français', fr: 'Français',
  ger: 'Deutsch', deu: 'Deutsch', de: 'Deutsch', ita: 'Italiano', it: 'Italiano', jpn: '日本語', ja: '日本語',
};
export const langLabel = (c = '') => LANGS[c.toLowerCase()] || c.toUpperCase() || 'Legenda';
export const isPt = (c = '') => /^(por|pt|pob|pt-br|ptbr|pb)$/i.test(c);
export const langMatches = (code, pref) => (pref === 'por' ? isPt(code) : pref === 'eng' ? /^(eng|en)$/i.test(code) : pref === 'spa' ? /^(spa|es)$/i.test(code) : false);

const FAMILIES = { pt: /^(por|pt|pob|pt-br|ptbr|pb|pt_br)$/i, en: /^(eng|en)$/i, es: /^(spa|es|spn|es-419)$/i, fr: /^(fre|fra|fr)$/i, de: /^(ger|deu|de)$/i, it: /^(ita|it)$/i, ja: /^(jpn|ja)$/i };
const FAMILY_NAMES = { pt: 'Português', en: 'English', es: 'Español', fr: 'Français', de: 'Deutsch', it: 'Italiano', ja: '日本語' };
/** Groups language codes: pob, por and pt-br are all "pt". */
export const langFamily = (c = '') => Object.keys(FAMILIES).find((k) => FAMILIES[k].test(c)) || String(c).toLowerCase();
export const familyLabel = (f) => FAMILY_NAMES[f] || (f ? f.toUpperCase() : 'Outros');
export const prefFamily = (pref) => ({ por: 'pt', eng: 'en', spa: 'es' })[pref] || '';
const ORDER = { pt: 0, en: 1, es: 2 };
export const familyOrder = (f) => ORDER[f] ?? (f ? 10 : 99);

/** Keeps only what the player needs of each subtitle, best languages first, so history and rooms stay small. */
export function slimSubs(list = []) {
  const seen = new Set();
  return list
    .filter((s) => s && /^https:\/\//i.test(s.url || '') && !seen.has(s.url) && seen.add(s.url))
    .map((s) => ({ id: String(s.id || s.url), url: s.url, lang: s.lang || '', ...(s.subtitleFileName || s.name ? { name: String(s.subtitleFileName || s.name).slice(0, 90) } : {}) }))
    .sort((a, b) => familyOrder(langFamily(a.lang)) - familyOrder(langFamily(b.lang)) || (a.lang === 'pob' ? -1 : b.lang === 'pob' ? 1 : 0))
    .slice(0, 48);
}

const OPENSUBTITLES = 'https://opensubtitles-v3.strem.io/manifest.json';
const pathId = (id) => encodeURIComponent(id).replace(/%3A/gi, ':');
/** Subtitles from the installed subtitle addons, plus OpenSubtitles when none of them is it. */
export async function findSubtitles(media, videoId, profile, signal) {
  if (!media || media.type === 'youtube' || media.directUrl) return [];
  const vid = videoIdFor(media, videoId);
  const imdb = String(media.imdbId || media.id || '').match(/^tt\d+/)?.[0];
  const ep = String(vid).match(/:\d+:\d+$/)?.[0];
  const addons = (profile?.addons || []).filter((a) => addonSupports(a, 'subtitles', media.type, vid));
  const ask = (url) => Promise.race([fetchJson(url, signal), new Promise((_, no) => setTimeout(() => no(Error('timeout')), 12000))]);
  const jobs = addons.map((a) => ask(addonResource(a.url, 'subtitles/' + encodeURIComponent(media.type) + '/' + pathId(vid) + '.json')));
  if (imdb && !addons.some((a) => /opensubtitles/i.test(a.url))) {
    jobs.push(ask(addonResource(OPENSUBTITLES, 'subtitles/' + media.type + '/' + pathId(imdb + (media.type === 'series' && ep ? ep : '')) + '.json')));
  }
  const all = (await Promise.allSettled(jobs)).flatMap((r) => (r.status === 'fulfilled' ? r.value?.subtitles || [] : []));
  return slimSubs(all);
}

/** https for protocol-relative and plain http image links (iPhone blocks mixed content). */
export const secure = (u) => {
  if (!u) return '';
  const s = String(u).trim();
  if (s.startsWith('//')) return 'https:' + s;
  if (/^http:\/\/(?!localhost|127\.|192\.168\.)/i.test(s)) return 'https://' + s.slice(7);
  return s;
};
const hubId = (m) => {
  const id = String(m?.imdbId || String(m?.id || '').split(':')[0]);
  return /^tt\d+$/.test(id) ? id : '';
};
const uniq = (a) => [...new Set(a.filter(Boolean))];
/** Poster candidates: the catalog's own, then the metahub copies (fixes covers that only appeared in the details). */
export function posterUrls(m) {
  const id = hubId(m);
  return uniq([secure(m?.poster), id && `https://images.metahub.space/poster/medium/${id}/img`, id && `https://images.metahub.space/poster/small/${id}/img`, secure(m?.background)]);
}
/** Wide art candidates for heroes and rows. */
export function artUrls(m) {
  const id = hubId(m);
  return uniq([secure(m?.background), id && `https://images.metahub.space/background/medium/${id}/img`, secure(m?.poster), id && `https://images.metahub.space/poster/medium/${id}/img`]);
}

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
  const all = sortedVideos(meta);
  const seasons = all.filter((v) => (v.season || 0) > 0);
  const vs = seasons.length ? seasons : all;
  const i = vs.findIndex((v) => v.id === videoId || ((v.season || 0) > 0 && videoId?.endsWith(':' + v.season + ':' + (v.episode ?? v.number))));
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

/** Counts as watched once the credits start: 92%, the last 2.5 minutes, or marked done (same rule as the app). */
export const isFinished = (h) => !!h && (!!h.done || (h.duration > 0 && (h.position >= h.duration * 0.92 || (h.duration >= 600000 && h.duration - h.position <= 150000))));

/** "De onde você parou": one card per series (its latest episode), none once it was watched to the credits. */
export function continueList(history = []) {
  const seen = new Set();
  return [...history].sort((a, b) => (b.at || 0) - (a.at || 0)).filter((h) => {
    const k = h.selection?.media?.type + ':' + h.selection?.media?.id;
    if (seen.has(k)) return false;
    seen.add(k);
    return !isFinished(h);
  });
}
