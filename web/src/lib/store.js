import { Store, CINEMETA, PROFILE_COLORS } from '../core.js';

const KEY = 'watchx.web.v1';
export const EXTRA_SETTINGS = { autoNext: true, skip: 10, subLang: 'por', subSize: 'M', skipIntro: 'button', introSeconds: 85 };

/** The original WatchX store plus what the 1.1 app added (photo, profile management, addons). */
export class WxStore extends Store {
  constructor() {
    super();
    this.data.profiles.forEach((p) => (p.settings = { ...EXTRA_SETTINGS, ...p.settings }));
  }
  create(name) {
    const p = super.create(name);
    p.settings = { ...EXTRA_SETTINGS, ...p.settings };
    this.persist();
    return p;
  }
  get profiles() { return this.data.profiles; }
  edit(fn, id) {
    const p = id ? this.data.profiles.find((x) => x.id === id) : this.profile;
    if (!p) return false;
    fn(p);
    return this.persist();
  }
  setPhoto(id, dataUrl) { return this.edit((p) => { if (dataUrl) p.photo = dataUrl; else delete p.photo; }, id); }
  setColor(color) { return this.edit((p) => (p.color = color)); }
  setSettings(patch) { return this.edit((p) => (p.settings = { ...p.settings, ...patch })); }
  /** Like the original, plus "done" (watched to the credits / next episode started) that survives later saves. */
  progress(sel, pos, dur, id, done = false) {
    const p = id ? this.data.profiles.find((x) => x.id === id) : this.profile;
    const same = (h) => h.selection.videoId === sel.videoId && h.selection.media.type === sel.media.type;
    const prev = p?.history.find(same);
    const r = super.progress(sel, pos, dur, id);
    const cur = p?.history.find(same);
    if (cur && (done || (prev?.done && pos >= prev.position - 30000))) { cur.done = true; this.persist(); }
    return r;
  }
  markDone(sel) {
    return this.edit((p) => p.history.forEach((h) => { if (h.selection.videoId === sel.videoId && h.selection.media.type === sel.media.type) h.done = true; }));
  }
  /** Where a series' opening was skipped, learned per series. */
  setIntro(seriesId, mark) {
    return this.edit((p) => {
      const all = { ...(p.intros || {}) };
      delete all[seriesId];
      if (mark) all[seriesId] = mark;
      p.intros = Object.fromEntries(Object.entries(all).slice(-300));
    });
  }
  addAddon(addon) {
    return this.edit((p) => {
      p.addons = [...p.addons.filter((a) => a.url !== addon.url), addon];
    });
  }
  removeAddon(url) { return this.edit((p) => (p.addons = p.addons.filter((a) => a.url !== url))); }
  deleteProfile(id) {
    this.data.profiles = this.data.profiles.filter((p) => p.id !== id);
    if (this.data.activeId === id) this.data.activeId = this.data.profiles[0]?.id || '';
    try {
      const raw = JSON.parse(localStorage.getItem(KEY) || '{}');
      raw.profiles = (raw.profiles || []).filter((p) => p.id !== id);
      raw.activeId = this.data.activeId;
      localStorage.setItem(KEY, JSON.stringify(raw));
    } catch {}
    this.remember();
  }
  signOut() {
    this.data.activeId = '';
    this.activeDirty = true;
    this.persist();
  }
  exportJson() { return JSON.stringify({ watchx: 1, profiles: this.data.profiles.map(({ privateKey, publicKey, roomDraft, ...p }) => p) }, null, 2); }
  importJson(text) {
    const raw = JSON.parse(text);
    const list = Array.isArray(raw?.profiles) ? raw.profiles : [];
    let n = 0;
    list.forEach((p) => {
      if (!p?.id || !p?.name) return;
      const clean = { favorites: [], history: [], addons: [], ...p, settings: { ...EXTRA_SETTINGS, ...(p.settings || {}) } };
      const i = this.data.profiles.findIndex((x) => x.id === p.id);
      if (i >= 0) this.data.profiles[i] = { ...this.data.profiles[i], ...clean };
      else this.data.profiles.push(clean);
      n++;
    });
    if (!this.data.activeId && this.data.profiles[0]) { this.data.activeId = this.data.profiles[0].id; this.activeDirty = true; }
    this.persist();
    return n;
  }
}

export { CINEMETA, PROFILE_COLORS };
