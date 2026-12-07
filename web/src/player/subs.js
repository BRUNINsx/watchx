/** Loads a subtitle file (SRT or WebVTT) and returns cues in milliseconds. */
export async function loadSubtitle(url, signal) {
  const r = await fetch(url, { signal });
  if (!r.ok) throw Error('Legenda indisponível (' + r.status + ').');
  const buf = await r.arrayBuffer();
  let text = new TextDecoder('utf-8').decode(buf);
  if (text.includes('�')) text = new TextDecoder('windows-1252').decode(buf);
  return parseCues(text);
}

const ts = (s) => {
  const m = s.trim().replace(',', '.').match(/(?:(\d+):)?(\d{1,2}):(\d{1,2})(?:\.(\d{1,3}))?/);
  if (!m) return NaN;
  return ((+(m[1] || 0) * 60 + +m[2]) * 60 + +m[3]) * 1000 + +(m[4] || 0).toString().padEnd(3, '0');
};

export function parseCues(text) {
  const cues = [];
  const blocks = text.replace(/\r/g, '').replace(/^﻿/, '').split(/\n{2,}/);
  for (const b of blocks) {
    const lines = b.split('\n');
    const i = lines.findIndex((l) => l.includes('-->'));
    if (i < 0) continue;
    const [a, z] = lines[i].split('-->');
    const start = ts(a), end = ts(z.split(/\s+/).filter(Boolean)[0] || '');
    if (!Number.isFinite(start) || !Number.isFinite(end)) continue;
    const body = lines.slice(i + 1).join('\n').replace(/<[^>]+>/g, '').replace(/\{\\[^}]*\}/g, '').trim();
    if (body) cues.push({ start, end, text: body });
  }
  return cues.sort((x, y) => x.start - y.start);
}

export function cueAt(cues, ms) {
  let lo = 0, hi = cues.length - 1, out = [];
  while (lo <= hi) {
    const mid = (lo + hi) >> 1;
    if (cues[mid].start <= ms) lo = mid + 1; else hi = mid - 1;
  }
  for (let i = hi; i >= 0 && i > hi - 6; i--) if (cues[i].start <= ms && cues[i].end > ms) out.unshift(cues[i].text);
  return out.join('\n');
}

/** WebVTT blob URL, used for the native iPhone fullscreen player. */
export function vttUrl(cues) {
  const f = (ms) => new Date(ms).toISOString().slice(11, 23);
  const body = 'WEBVTT\n\n' + cues.map((c) => `${f(c.start)} --> ${f(c.end)}\n${c.text}`).join('\n\n');
  return URL.createObjectURL(new Blob([body], { type: 'text/vtt' }));
}
