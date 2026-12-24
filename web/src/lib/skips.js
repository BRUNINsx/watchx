// Opening and ending times of anime episodes from AniSkip (crowd-sourced, per MyAnimeList episode).
// Kitsu, MAL and AniList ids map directly; IMDb ids go through ani.zip and only when season and episode match.
// AniSkip is asked with the real episode length, so a wrong match finds nothing instead of wrong times.

const maps = new Map();

const looksAnime = (m) => m?.type === 'anime' || (m?.genres || m?.genre || []).some((g) => /^(anime|animation|animação)$/i.test(g));

async function mapping(key, id, signal) {
  const k = key + '=' + id;
  if (maps.has(k)) return maps.get(k);
  const r = await fetch(`https://api.ani.zip/mappings?${key}=${encodeURIComponent(id)}`, { signal }).then((x) => (x.ok ? x.json() : null)).catch(() => undefined);
  if (r === undefined) return null; // network error: try again next time
  const mal = r?.mappings?.mal_id;
  const eps = {};
  Object.entries(r?.episodes || {}).forEach(([n, e]) => {
    if (!/^\d+$/.test(n) || !e || e.seasonNumber == null || e.episodeNumber == null) return;
    const s = `${e.seasonNumber}:${e.episodeNumber}`;
    if (!(s in eps)) eps[s] = +n;
  });
  const out = mal ? { mal, eps } : null;
  maps.set(k, out);
  return out;
}

/** [malId, episode] for a WatchX video id, or null. */
export async function malEpisode(meta, videoId, signal) {
  const parts = String(videoId || '').split(':');
  if (parts[0] === 'mal') return parts[1] ? [+parts[1], +(parts[2] || 1)] : null;
  if (parts[0] === 'kitsu' || parts[0] === 'anilist') {
    const m = parts[1] && (await mapping(parts[0] + '_id', parts[1], signal));
    return m ? [m.mal, +(parts[2] || 1)] : null;
  }
  if (!/^tt\d+$/.test(parts[0]) || !looksAnime(meta) || parts.length < 3) return null;
  const m = await mapping('imdb_id', parts[0], signal);
  const ep = m?.eps[`${+parts[1]}:${+parts[2]}`];
  return ep ? [m.mal, ep] : null;
}

/** AniSkip answer to [{type: 'op'|'ed'|'recap', start, end}] in ms. Mixed ones only where no plain one overlaps. */
export function parseAniSkip(r) {
  const all = (r?.results || []).map((x) => {
    const s = x?.interval?.startTime, e = x?.interval?.endTime;
    const type = { op: 'op', 'mixed-op': 'op', ed: 'ed', 'mixed-ed': 'ed', recap: 'recap' }[x?.skipType];
    if (!type || !(e - s >= 5)) return null;
    return { type, start: Math.round(s * 1000), end: Math.round(e * 1000), mixed: String(x.skipType).startsWith('mixed') };
  }).filter(Boolean);
  const plain = all.filter((x) => !x.mixed);
  const mixed = all.filter((x) => x.mixed && !plain.some((p) => p.type === x.type && p.start < x.end && x.start < p.end));
  return [...plain, ...mixed].map(({ mixed: _, ...x }) => x).sort((a, b) => a.start - b.start);
}

export async function skipSegments(meta, videoId, durMs, signal) {
  if (!(durMs > 60000)) return [];
  const me = await malEpisode(meta, videoId, signal).catch(() => null);
  if (!me) return [];
  const types = ['op', 'ed', 'mixed-op', 'mixed-ed', 'recap'].map((t) => 'types=' + t).join('&');
  const r = await fetch(`https://api.aniskip.com/v2/skip-times/${me[0]}/${me[1]}?${types}&episodeLength=${Math.round(durMs / 1000)}`, { signal })
    .then((x) => (x.ok ? x.json() : null)).catch(() => null);
  return parseAniSkip(r);
}

/** Video id of an episode (not a movie, YouTube or direct link). */
export const isEpisode = (sel) => !!sel && !sel.source?.ytId && !sel.media?.directUrl && sel.videoId !== sel.media?.id;
