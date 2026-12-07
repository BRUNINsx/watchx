// Core of the original WatchX web app (rooms, crypto, Stremio client, call),
// kept as-is so rooms stay compatible with the Android app and the first site.
function a(e) {
  return e
    ? e.media.type === `youtube` || e.source.ytId
      ? `yt:` + (e.source.ytId || e.media.id)
      : e.videoId + `:` + (e.source.infoHash || e.source.url || ``)
    : ``;
}
var o = () =>
  `wx-` +
  Array.from(crypto.getRandomValues(new Uint8Array(16)))
    .map((e) => e.toString(16).padStart(2, `0`))
    .join(``);
function s(e) {
  let t = e.trim();
  if (/^[\w-]{11}$/.test(t)) return t;
  try {
    let e = new URL(/^https?:/.test(t) ? t : `https://` + t),
      n = e.hostname.replace(/^(www\.|m\.)/, ``),
      r = ``;
    return (
      n === `youtu.be`
        ? (r = e.pathname.split(`/`)[1])
        : (n === `youtube.com` || n === `youtube-nocookie.com`) &&
          (r =
            e.pathname === `/watch`
              ? e.searchParams.get(`v`) || ``
              : /^\/(shorts|live|embed)\//.test(e.pathname)
                ? e.pathname.split(`/`)[2]
                : ``),
      /^[\w-]{11}$/.test(r) ? r : null
    );
  } catch {
    return null;
  }
}
var c = (e, t = `Vídeo do YouTube`) => ({
  media: {
    id: e,
    type: `youtube`,
    name: t,
    poster: `https://i.ytimg.com/vi/` + e + `/hqdefault.jpg`,
  },
  source: { ytId: e },
  videoId: e,
});
function l(e) {
  let t = Math.max(0, Math.floor(e / 1e3));
  return (
    (t >= 3600
      ? Math.floor(t / 3600) +
        `:` +
        String(Math.floor(t / 60) % 60).padStart(2, `0`)
      : Math.floor(t / 60)) +
    `:` +
    String(t % 60).padStart(2, `0`)
  );
}
var u = `watchx.web.v1`,
  ee = [`#C2B4FF`, `#8DDCC4`, `#F0B6C6`, `#E9CC91`, `#91BDFA`],
  te = {
    broker: `wss://broker.emqx.io:8084/mqtt`,
    streamingServer: ``,
    youtubeKey: ``,
    turnUrl: ``,
    turnUser: ``,
    turnPassword: ``,
  },
  ne = class {
    constructor() {
      (this.data = { activeId: ``, profiles: [] }),
        (this.error = ``),
        (this.baseline = new Map()),
        (this.activeDirty = !1);
      try {
        let e = localStorage.getItem(u);
        if (e) {
          let t = JSON.parse(e);
          Array.isArray(t.profiles) && (this.data = t);
        }
      } catch {
        this.error = `Não foi possível ler os perfis deste navegador.`;
      }
      this.data.profiles.forEach((e) => {
        (e.settings = { ...te, ...e.settings }),
          (e.history = e.history || []),
          (e.favorites = e.favorites || []),
          (e.addons = e.addons || []);
      }),
        this.remember();
    }
    get profile() {
      return (
        this.data.profiles.find((e) => e.id === this.data.activeId) || null
      );
    }
    remember() {
      this.baseline.clear(),
        this.data.profiles.forEach((e) =>
          this.baseline.set(e.id, JSON.stringify(e)),
        );
    }
    persist() {
      try {
        let e = localStorage.getItem(u),
          t = e ? JSON.parse(e) : { activeId: ``, profiles: [] },
          n = new Map(this.data.profiles.map((e) => [e.id, e])),
          r = [];
        (t.profiles || []).forEach((e) => {
          let t = n.get(e.id);
          if (t) {
            let i = this.baseline.get(t.id) !== JSON.stringify(t);
            r.push(i ? t : Object.assign(t, e)), n.delete(t.id);
          } else r.push(e);
        }),
          n.forEach((e) => r.push(e)),
          (this.data.profiles = r);
        let i = {
          activeId: this.activeDirty
            ? this.data.activeId
            : t.activeId || this.data.activeId,
          profiles: r,
        };
        return (
          localStorage.setItem(u, JSON.stringify(i)),
          (this.activeDirty = !1),
          this.remember(),
          (this.error = ``),
          !0
        );
      } catch {
        return (
          (this.error = `Armazenamento cheio ou indisponível. Libere espaço para salvar seu progresso.`),
          !1
        );
      }
    }
    create(e) {
      let t = {
        id: o(),
        name: e.trim().slice(0, 30) || `Convidado`,
        color: ee[this.data.profiles.length % ee.length],
        favorites: [],
        history: [],
        addons: [],
        settings: { ...te },
      };
      return (
        this.data.profiles.push(t),
        (this.data.activeId = t.id),
        (this.activeDirty = !0),
        this.persist(),
        t
      );
    }
    select(e) {
      this.data.profiles.some((t) => t.id === e) &&
        ((this.data.activeId = e), (this.activeDirty = !0), this.persist());
    }
    rename(e) {
      this.profile &&
        ((this.profile.name = e.trim().slice(0, 30) || `Convidado`),
        this.persist());
    }
    progress(e, t, n, r) {
      let i = r ? this.data.profiles.find((e) => e.id === r) : this.profile;
      if (!i || !Number.isFinite(t) || t < 1e3) return;
      let a = i.history.filter(
        (t) =>
          !(
            t.selection.videoId === e.videoId &&
            t.selection.media.type === e.media.type
          ),
      );
      a.unshift({
        selection: e,
        position: t,
        duration: Number.isFinite(n) ? n : 0,
        at: Date.now(),
      }),
        (i.history = a.slice(0, 60)),
        this.persist();
    }
    favorite(e) {
      let t = this.profile;
      if (!t) return;
      let n = t.favorites.some((t) => t.id === e.id && t.type === e.type);
      (t.favorites = t.favorites.filter(
        (t) => !(t.id === e.id && t.type === e.type),
      )),
        n || t.favorites.unshift(e),
        this.persist();
    }
    removeHistory(e) {
      this.profile &&
        ((this.profile.history = this.profile.history.filter(
          (t) => t.selection.videoId !== e,
        )),
        this.persist());
    }
  };
function re(e) {
  if (e.length > 8192) throw Error(`Link de vídeo inválido.`);
  let t = new URL(e),
    n = t.hostname.toLowerCase().replace(/\.$/, ``);
  if (![`http:`, `https:`].includes(t.protocol) || t.username || t.password)
    throw Error(`Use uma fonte de vídeo HTTP ou HTTPS pública.`);
  if (
    !n.includes(`.`) ||
    n === `localhost` ||
    [`.localhost`, `.local`, `.internal`, `.arpa`, `.chatgpt.site`].some((e) =>
      n.endsWith(e),
    ) ||
    n.startsWith(`[`)
  )
    throw Error(`Esta fonte precisa estar em um servidor público.`);
  if (/^\d+\.\d+\.\d+\.\d+$/.test(n)) {
    let [e, t, r] = n.split(`.`).map(Number);
    if (
      e === 0 ||
      e === 10 ||
      e === 127 ||
      e >= 224 ||
      (e === 169 && t === 254) ||
      (e === 172 && t >= 16 && t <= 31) ||
      (e === 192 && (t === 168 || t === 0 || t === 2)) ||
      (e === 100 && t >= 64 && t <= 127) ||
      (e === 198 && (t === 18 || t === 19 || (t === 51 && r === 100))) ||
      (e === 203 && t === 0 && r === 113)
    )
      throw Error(`Esta fonte precisa estar em um servidor público.`);
  }
  return (t.hash = ``), t;
}
var d = new Set([
  `user-agent`,
  `referer`,
  `origin`,
  `authorization`,
  `cookie`,
  `accept`,
  `accept-language`,
]);
function f(e) {
  if (e == null) return {};
  if (typeof e != `object` || Array.isArray(e))
    throw Error(`Cabeçalhos de vídeo inválidos.`);
  let t = {};
  for (let [n, r] of Object.entries(e)) {
    let e = n.toLowerCase();
    if (d.has(e)) {
      if (typeof r != `string` || /[\r\n\0]/.test(r) || r.length > 4096)
        throw Error(`Cabeçalhos de vídeo inválidos.`);
      t[e] = r;
    }
  }
  if (JSON.stringify(t).length > 8192)
    throw Error(`Cabeçalhos de vídeo muito grandes.`);
  return t;
}
function p(e, t, n = !1) {
  let r = re(e),
    i = f(t);
  if (Object.keys(i).length)
    throw Error(`Esta fonte exige cabeçalhos especiais e só toca no app Android. Escolha outra fonte.`);
  if (r.protocol !== `https:`)
    throw Error(`O navegador só toca fontes HTTPS. Escolha outra fonte ou use o app Android.`);
  return e;
}
function m(e) {
  try {
    return /\.m3u8$/i.test(new URL(e, `https://watchx.invalid`).pathname);
  } catch {
    return !1;
  }
}
async function h(e, t = {}, n = 2e4) {
  let r = new AbortController(),
    i = () => r.abort(t.signal?.reason);
  t.signal?.aborted
    ? i()
    : t.signal?.addEventListener(`abort`, i, { once: !0 });
  let a = setTimeout(
    () => r.abort(Error(`O servidor demorou a responder. Tente novamente.`)),
    n,
  );
  try {
    let n = await fetch(e, { ...t, signal: r.signal });
    return { response: n, data: await n.json() };
  } catch (e) {
    throw t.signal?.aborted
      ? t.signal.reason || e
      : r.signal.aborted
        ? Error(`O servidor demorou a responder. Tente novamente.`)
        : e;
  } finally {
    clearTimeout(a), t.signal?.removeEventListener(`abort`, i);
  }
}
var g = `https://v3-cinemeta.strem.io/manifest.json`,
  _ = [
    {
      id: `wx:bigbuckbunny`,
      type: `movie`,
      name: `Big Buck Bunny`,
      releaseInfo: `2008`,
      imdbRating: `6.4`,
      genres: [`Animação`, `Comédia`],
      poster: `https://images.metahub.space/poster/medium/tt1254207/img`,
      background: `https://images.metahub.space/background/medium/tt1254207/img`,
      description: `Um coelho tranquilo, três pequenos encrenqueiros e uma grande ideia. Curta de animação da Blender Foundation, disponível para assistir agora.`,
      directUrl: `https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8`,
    },
    {
      id: `wx:sintel`,
      type: `movie`,
      name: `Sintel · Trailer`,
      releaseInfo: `2010`,
      imdbRating: `7.4`,
      genres: [`Fantasia`, `Animação`],
      poster: `https://images.metahub.space/poster/medium/tt1727587/img`,
      background: `https://images.metahub.space/background/medium/tt1727587/img`,
      description: `Uma jovem embarca em uma jornada para encontrar seu pequeno dragão. Trailer oficial do projeto aberto da Blender Foundation.`,
      directUrl: `https://media.w3.org/2010/05/sintel/trailer.mp4`,
    },
    {
      id: `wx:tearsofsteel`,
      type: `movie`,
      name: `Tears of Steel`,
      releaseInfo: `2012`,
      imdbRating: `5.4`,
      genres: [`Ficção científica`, `Ação`],
      poster: `https://images.metahub.space/poster/medium/tt2285752/img`,
      background: `https://images.metahub.space/background/medium/tt2285752/img`,
      description: `Uma equipe tenta salvar o mundo em uma Amsterdã futurista. Curta aberto da Blender Foundation.`,
      directUrl: `https://demo.unified-streaming.com/k8s/features/stable/video/tears-of-steel/tears-of-steel.ism/.m3u8`,
    },
  ],
  ie = [
    c(`aqz-KE-bpKQ`, `Big Buck Bunny · Blender`),
    c(`eRsGyueVLvQ`, `Sintel · Blender`),
    c(`R6MlUcmOul8`, `Tears of Steel · Blender`),
  ];
async function v(e, t, n = !1, r = !1) {
  let i;
  try {
    i = await h(e, { signal: t, cache: n || r ? `no-store` : `default` });
  } catch (a) {
    if (t?.aborted) throw a;
    throw Error(
      /demorou/.test(a?.message || ``)
        ? a.message
        : `Não foi possível falar com o complemento. Verifique a conexão.`,
    );
  }
  if (!i.response.ok)
    throw Error(i.data?.error || `O complemento respondeu com erro (` + i.response.status + `).`);
  return { data: i.data, url: i.response.url || e, transport: r ? `bridge` : `direct` };
}
async function y(e, t) {
  return (await v(e, t)).data;
}
function b(e) {
  let t = e
    .trim()
    .replace(/^(https?)\/\//i, `$1://`)
    .replace(/^stremio:\/\//i, `https://`);
  if (!/^https:\/\//i.test(t)) throw Error(`Use o link HTTPS do complemento.`);
  let n = new URL(t);
  if (n.username || n.password) throw Error(`Link inválido.`);
  return (
    (n.hash = ``),
    (n.pathname = n.pathname.replace(/\/+$/, ``)),
    n.pathname.endsWith(`/manifest.json`) || (n.pathname += `/manifest.json`),
    n.toString()
  );
}
function x(e, t) {
  let n = new URL(b(e));
  return (
    (n.pathname = n.pathname.replace(/\/manifest\.json$/, ``) + `/` + t),
    n.toString()
  );
}
async function ae(e) {
  let t = await v(b(e), void 0, !0),
    n = t.data;
  if (!n.id || !n.name || !Array.isArray(n.resources))
    throw Error(`Este link não contém um complemento Stremio válido.`);
  return { url: b(t.url), manifest: n };
}
function S(e, t, n, r = ``) {
  let i = e.manifest,
    a = (e) => !e?.length || e.includes(n),
    o = (e) =>
      t === `catalog` || !r || !e?.length || e.some((e) => r.startsWith(e));
  return (i.resources || []).some((e) =>
    typeof e == `string`
      ? e === t && a(i.types) && o(i.idPrefixes)
      : e?.name === t && a(e.types) && o(e.idPrefixes),
  );
}
function C(e, t) {
  return !!(
    e.extra?.some((e) => e.name === t) ||
    e.extraSupported?.includes(t) ||
    e.extraRequired?.includes(t)
  );
}
function w(e) {
  let t = String(e || ``).toLowerCase();
  return /^tt\d+$/.test(t) ? t : void 0;
}
function T(e) {
  let t = String(e || ``).replace(/^tmdb:/, ``);
  return /^\d+$/.test(t) && Number(t) > 0 ? t : void 0;
}
function E(e, t) {
  return {
    id: String(e.id),
    type: e.type || `movie`,
    name: String(e.name || e.title || `Sem título`),
    poster: e.poster || ``,
    background: e.background || ``,
    description: e.description || ``,
    releaseInfo: String(e.releaseInfo || e.year || ``),
    imdbRating: String(e.imdbRating || ``),
    genres: e.genres || [],
    videos: e.videos || [],
    addon: t,
    directUrl: e.directUrl || ``,
    imdbId: w(e.imdb_id || e.imdbId || e.id),
    tmdbId: T(
      e.moviedb_id ||
        e.tmdb_id ||
        e.tmdbId ||
        (/^tmdb:\d+$/.test(String(e.id)) ? e.id : void 0),
    ),
  };
}
async function oe(e = `movie`, t = ``, n = g, r = `top`, i = 0, a) {
  let o = [];
  return (
    t && o.push(`search=` + encodeURIComponent(t)),
    i && o.push(`skip=` + i),
    (
      (
        await y(
          x(
            n,
            `catalog/` +
              encodeURIComponent(e) +
              `/` +
              encodeURIComponent(r) +
              (o.length ? `/` + o.join(`&`) : ``) +
              `.json`,
          ),
          a,
        )
      ).metas || []
    )
      .filter((e) => e.id)
      .map((e) => E(e, n))
  );
}
async function se(e, t, n, r = 0, i) {
  let a = [
      ...e.addons
        .filter((e) => e.url !== g)
        .flatMap((e) =>
          (e.manifest.catalogs || [])
            .filter((e) => e.type === t && C(e, `search`))
            .map((t) => ({ url: e.url, id: t.id })),
        ),
      { url: g, id: `top` },
    ],
    o = null,
    s = 0,
    c = await Promise.all(
      a.map(async (e) => {
        try {
          let a = await oe(t, n, e.url, e.id, r, i);
          return s++, a;
        } catch (e) {
          if (i?.aborted) throw e;
          return (o = e), [];
        }
      }),
    );
  if (!s && o) throw o;
  let l = new Set();
  return c.flat().filter((e) => {
    let t = e.type + `:` + e.id;
    return l.has(t) ? !1 : (l.add(t), !0);
  });
}
async function ce(e, t, n) {
  if (e.directUrl || e.type === `youtube`) return e;
  let r = [
    e.addon || `https://v3-cinemeta.strem.io/manifest.json`,
    ...t.addons.filter((t) => S(t, `meta`, e.type, e.id)).map((e) => e.url),
    g,
  ].filter((e, t, n) => n.indexOf(e) === t);
  for (let t of r)
    try {
      let r = await y(
        x(
          t,
          `meta/` +
            encodeURIComponent(e.type) +
            `/` +
            encodeURIComponent(e.id) +
            `.json`,
        ),
        n,
      );
      if (r.meta) {
        let n = E(r.meta, t);
        return {
          ...e,
          ...n,
          imdbId: n.imdbId || e.imdbId,
          tmdbId: n.tmdbId || e.tmdbId,
        };
      }
    } catch (e) {
      if (n?.aborted) throw e;
    }
  return e;
}
function D(e, t) {
  return (
    (e.type === `series` &&
      (t ||
        e.videos?.find((e) => (e.season || 0) > 0)?.id ||
        e.videos?.[0]?.id)) ||
    e.id
  );
}
function O(e, t) {
  let n = D(e, t),
    r = w(e.id) || w(e.imdbId),
    i = /^tmdb:\d+$/.test(e.id) ? T(e.id) : T(e.tmdbId),
    a = [e.id, ...(r ? [r] : []), ...(i ? [`tmdb:` + i] : [])];
  if (e.type !== `series`) return [...new Set([n, ...a])];
  let o = n.match(/:(\d+):(\d+)$/);
  if (!o) return [n];
  let s = n.slice(0, -o[0].length);
  return a.includes(s) ? [...new Set([n, ...a.map((e) => e + o[0])])] : [n];
}
function k(e, t, n) {
  let r = n._watchx?.videoId;
  return r && O(e, t).includes(r) ? r : D(e, t);
}
function A(e) {
  return encodeURIComponent(e).replace(/%3A/gi, `:`);
}
async function le(e, t, n) {
  if (e.directUrl)
    return {
      sources: [
        {
          name: `Blender Open Movies`,
          title: `Assistir agora · HTTPS`,
          url: e.directUrl,
        },
      ],
      subtitles: [],
      errors: [],
      consulted: [`Cinema aberto`],
      responded: [`Cinema aberto`],
    };
  if (e.type === `youtube`)
    return {
      sources: [{ ytId: e.id }],
      subtitles: [],
      errors: [],
      consulted: [`YouTube`],
      responded: [`YouTube`],
    };
  t = D(e, t);
  let r = O(e, t),
    i = n.addons.filter((t) => r.some((n) => S(t, `stream`, e.type, n))),
    a = [],
    o = [],
    s = await Promise.all(
      i.map(async (t) => {
        let n = [],
          i = t.manifest.name || `Complemento`;
        for (let a of r.filter((n) => S(t, `stream`, e.type, n)))
          try {
            let r = x(
                t.url,
                `stream/` + encodeURIComponent(e.type) + `/` + A(a) + `.json`,
              ),
              s = await v(r, void 0, !0);
            if (!Array.isArray(s.data?.streams))
              throw Error(`Resposta de fontes inválida.`);
            if (
              (o.includes(i) || o.push(i),
              !s.data.streams.length && s.transport === `direct`)
            )
              try {
                let e = await v(r, void 0, !0, !0);
                if (!Array.isArray(e.data?.streams))
                  throw Error(`Resposta de fontes inválida.`);
                s = e;
              } catch (e) {
                n.push(
                  i +
                    `: não foi possível confirmar a consulta alternativa. ` +
                    e.message,
                );
              }
            let c = s.data.streams.filter((e) => e && typeof e == `object`);
            if (c.length)
              return c.map((e) => ({
                ...e,
                name: e.name || i,
                _watchx: {
                  addonId: t.manifest.id || ``,
                  addonUrl: t.url,
                  addonName: i,
                  videoId: a,
                },
              }));
          } catch (e) {
            n.push(i + `: ` + e.message);
          }
        return a.push(...n), [];
      }),
    ),
    c = [];
  return (
    await Promise.all(
      n.addons
        .filter((n) => S(n, `subtitles`, e.type, t))
        .map(async (n) => {
          try {
            (
              (
                await y(
                  x(
                    n.url,
                    `subtitles/` +
                      encodeURIComponent(e.type) +
                      `/` +
                      encodeURIComponent(t) +
                      `.json`,
                  ),
                )
              ).subtitles || []
            ).forEach((e) => {
              e.url?.startsWith(`https://`) && c.push(e);
            });
          } catch {}
        }),
    ),
    {
      sources: s.flat(),
      subtitles: c,
      errors: a,
      consulted: i.map((e) => e.manifest.name || `Complemento`),
      responded: o,
    }
  );
}
function ue(e, t) {
  if (e.infoHash) {
    if (!/^[a-f0-9]{40}$/i.test(e.infoHash))
      throw Error(`Hash do torrent inválido.`);
    let n = t.settings.streamingServer.trim().replace(/\/+$/, ``);
    if (!n)
      throw Error(
        `Este torrent precisa de um servidor Stremio HTTPS. Configure em Ajustes ou escolha uma fonte HTTPS.`,
      );
    if (new URL(n).protocol !== `https:`)
      throw Error(`O Safari exige um servidor de streaming HTTPS.`);
    return (
      n +
      `/` +
      e.infoHash +
      `/` +
      (Number.isInteger(e.fileIdx) ? e.fileIdx : `null`)
    );
  }
  if (e.url) return p(e.url, e.behaviorHints?.proxyHeaders?.request);
  throw Error(
    e.externalUrl
      ? `Este complemento só oferece reprodução externa. Escolha uma fonte direta.`
      : `Esta fonte não oferece vídeo compatível.`,
  );
}
async function de(e, t) {
  if (!t.trim())
    throw Error(
      `Para pesquisar aqui, configure uma chave YouTube Data API em Ajustes. Você também pode colar qualquer link de vídeo.`,
    );
  let n =
      `https://www.googleapis.com/youtube/v3/search?part=snippet&type=video&maxResults=20&videoEmbeddable=true&q=` +
      encodeURIComponent(e) +
      `&key=` +
      encodeURIComponent(t.trim()),
    r = await fetch(n),
    i = await r.json();
  if (!r.ok)
    throw Error(
      i.error?.message || `Busca indisponível. Confira a chave do YouTube.`,
    );
  return (i.items || []).map((e) => c(e.id.videoId, fe(e.snippet.title)));
}
function fe(e) {
  if (typeof document > `u`) return e;
  let t = document.createElement(`textarea`);
  return (t.innerHTML = e), t.value;
}
var pe = new TextEncoder(),
  me = new TextDecoder();
function j(e) {
  let t = ``;
  return (
    new Uint8Array(
      e instanceof Uint8Array
        ? e.buffer.slice(e.byteOffset, e.byteOffset + e.byteLength)
        : e,
    ).forEach((e) => (t += String.fromCharCode(e))),
    btoa(t).replace(/\+/g, `-`).replace(/\//g, `_`).replace(/=+$/, ``)
  );
}
function M(e) {
  let t = atob(e.replace(/-/g, `+`).replace(/_/g, `/`));
  return Uint8Array.from(t, (e) => e.charCodeAt(0));
}
async function he(e) {
  return new Uint8Array(await crypto.subtle.digest(`SHA-256`, e));
}
function ge(e) {
  if (e.length !== 64) return e;
  let t = (e) => {
      let t = 0;
      for (; t < e.length - 1 && e[t] === 0; ) t++;
      return (
        (e = e.slice(t)),
        e[0] & 128 && (e = Uint8Array.from([0, ...e])),
        Uint8Array.from([2, e.length, ...e])
      );
    },
    n = t(e.slice(0, 32)),
    r = t(e.slice(32));
  return Uint8Array.from([48, n.length + r.length, ...n, ...r]);
}
function _e(e) {
  if (e.length === 64) return e;
  if (e[0] !== 48 || e[2] !== 2) throw Error(`Assinatura inválida`);
  let t = e[3],
    n = 4 + t;
  if (e[n] !== 2) throw Error(`Assinatura inválida`);
  let r = e[n + 1],
    i = e.slice(4, 4 + t),
    a = e.slice(n + 2, n + 2 + r),
    o = new Uint8Array(64),
    s = i.slice(-32),
    c = a.slice(-32);
  return o.set(s, 32 - s.length), o.set(c, 64 - c.length), o;
}
var ve = class e {
  constructor(e, t, n) {
    (this.publicText = e), (this.id = t), (this.key = n);
  }
  static async load(t) {
    if (!crypto.subtle)
      throw Error(`Abra o WatchX por HTTPS para usar as salas.`);
    let n = t.publicKey,
      r = t.privateKey;
    if (!n || !r) {
      let e = await crypto.subtle.generateKey(
        { name: `ECDSA`, namedCurve: `P-256` },
        !0,
        [`sign`, `verify`],
      );
      (n = j(await crypto.subtle.exportKey(`spki`, e.publicKey))),
        (r = j(await crypto.subtle.exportKey(`pkcs8`, e.privateKey))),
        (t.publicKey = n),
        (t.privateKey = r);
    }
    let i = await crypto.subtle.importKey(
      `pkcs8`,
      M(r),
      { name: `ECDSA`, namedCurve: `P-256` },
      !1,
      [`sign`],
    );
    return new e(n, j(await he(M(n))).slice(0, 22), i);
  }
  async sign(e) {
    return ge(
      new Uint8Array(
        await crypto.subtle.sign(
          { name: `ECDSA`, hash: `SHA-256` },
          this.key,
          e,
        ),
      ),
    );
  }
};
async function ye(e, t, n = crypto.getRandomValues(new Uint8Array(32))) {
  let r = j(await he(n));
  return {
    secret: n,
    host: e,
    broker: t,
    topic: `watchx/v1/` + r,
    shortId: r.slice(0, 6).toUpperCase(),
    encoded: j(pe.encode(JSON.stringify({ v: 1, k: j(n), h: e, b: t }))),
  };
}
async function be(e) {
  let t = e.trim();
  t.includes(`#join=`)
    ? (t = t.split(`#join=`)[1].split(`&`)[0])
    : t.includes(`watchx://join/`) && (t = t.split(`watchx://join/`)[1]),
    (t = decodeURIComponent(t).split(/\s/)[0]);
  let n = JSON.parse(me.decode(M(t))),
    r = M(n.k);
  if (n.v !== 1 || r.length !== 32)
    throw Error(`Convite inválido ou de outra versão.`);
  let i = new URL(n.b);
  if (i.protocol !== `wss:` || i.username || i.password)
    throw Error(`Servidor do convite inválido.`);
  return (
    await crypto.subtle.importKey(
      `spki`,
      M(n.h),
      { name: `ECDSA`, namedCurve: `P-256` },
      !1,
      [`verify`],
    ),
    ye(n.h, n.b, r)
  );
}
var xe = class {
    constructor(e, t) {
      (this.invite = e),
        (this.identity = t),
        (this.seen = new Set()),
        (this.keys = new Map()),
        (this.key = crypto.subtle.importKey(`raw`, e.secret, `AES-GCM`, !1, [
          `encrypt`,
          `decrypt`,
        ]));
    }
    async seal(e) {
      let t = JSON.stringify({
          key: this.identity.publicText,
          time: Date.now(),
          id: o(),
          event: e,
        }),
        n = j(await this.identity.sign(pe.encode(t))),
        r = crypto.getRandomValues(new Uint8Array(12)),
        i = new Uint8Array(
          await crypto.subtle.encrypt(
            { name: `AES-GCM`, iv: r },
            await this.key,
            pe.encode(JSON.stringify({ payload: t, signature: n })),
          ),
        );
      return Uint8Array.from([...r, ...i]);
    }
    async open(e, t = !1) {
      try {
        if (e.length < 29 || e.length > 196608) return null;
        let n = await crypto.subtle.decrypt(
            { name: `AES-GCM`, iv: e.slice(0, 12) },
            await this.key,
            e.slice(12),
          ),
          r = JSON.parse(me.decode(n)),
          i = JSON.parse(r.payload),
          a = Date.now() - i.time;
        if (a < -12e4 || a > (t ? 864e5 : 3e5) || this.seen.has(i.id))
          return null;
        let o = this.keys.get(i.key);
        return (
          o ||
            (this.keys.size > 100 && this.keys.clear(),
            (o = await crypto.subtle.importKey(
              `spki`,
              M(i.key),
              { name: `ECDSA`, namedCurve: `P-256` },
              !1,
              [`verify`],
            )),
            this.keys.set(i.key, o)),
          (await crypto.subtle.verify(
            { name: `ECDSA`, hash: `SHA-256` },
            o,
            _e(M(r.signature)),
            pe.encode(r.payload),
          ))
            ? (this.seen.add(i.id),
              this.seen.size > 2048 &&
                this.seen.delete(this.seen.values().next().value),
              {
                sender: j(await he(M(i.key))).slice(0, 22),
                publicKey: i.key,
                event: i.event,
              })
            : null
        );
      } catch {
        return null;
      }
    }
  },
  N = (e) => {
    let t = new TextEncoder().encode(e);
    return Uint8Array.from([t.length >> 8, t.length & 255, ...t]);
  },
  Se = (e) => [e >> 8, e & 255];
function Ce(e, t) {
  let n = t.length,
    r = [];
  do {
    let e = n % 128;
    (n = Math.floor(n / 128)), n && (e |= 128), r.push(e);
  } while (n);
  return Uint8Array.from([e, ...r, ...t]);
}
var we = class {
    constructor(e, t, n, r, i) {
      (this.url = e),
        (this.topic = t),
        (this.will = n),
        (this.receive = r),
        (this.status = i),
        (this.connected = !1),
        (this.socket = null),
        (this.stopped = !1),
        (this.pending = new Uint8Array()),
        (this.id = 1),
        (this.attempt = 0),
        (this.timer = null),
        (this.retry = null);
    }
    start() {
      (this.stopped = !1), this.connect();
    }
    next() {
      return (this.id = (this.id % 65535) + 1), this.id;
    }
    send(e, t) {
      this.socket?.readyState === WebSocket.OPEN && this.socket.send(Ce(e, t));
    }
    connect() {
      if (this.stopped) return;
      this.status(!1, this.attempt ? `Reconectando…` : `Conectando…`);
      let e;
      try {
        e = new WebSocket(this.url, [`mqtt`]);
      } catch {
        this.lost();
        return;
      }
      (this.socket = e),
        (e.binaryType = `arraybuffer`),
        (this.pending = new Uint8Array());
      let t = setTimeout(() => {
        this.connected || e.close();
      }, 18e3);
      (e.onopen = () => {
        this.send(
          16,
          Uint8Array.from([
            ...N(`MQTT`),
            4,
            46,
            0,
            30,
            ...N(`wx-web-` + Math.random().toString(36).slice(2, 16)),
            ...N(this.topic + `/events`),
            ...Se(this.will.length),
            ...this.will,
          ]),
        );
      }),
        (e.onmessage = (e) => {
          e.data instanceof ArrayBuffer && this.consume(new Uint8Array(e.data));
        }),
        (e.onclose = () => {
          clearTimeout(t), e === this.socket && this.lost();
        }),
        (e.onerror = () => {
          e.close();
        });
    }
    lost() {
      this.stopped ||
        ((this.connected = !1),
        this.timer && clearInterval(this.timer),
        this.status(!1, `Reconectando…`),
        this.retry && clearTimeout(this.retry),
        (this.retry = setTimeout(
          () => {
            this.attempt++, this.connect();
          },
          Math.min(3e4, 1e3 * 2 ** Math.min(this.attempt, 5)),
        )));
    }
    consume(e) {
      if (e.length + this.pending.length > 524288) {
        this.socket?.close();
        return;
      }
      this.pending = Uint8Array.from([...this.pending, ...e]);
      let t = 0;
      for (; t < this.pending.length; ) {
        let e = t;
        if (this.pending.length - t < 2) break;
        let n = this.pending[t++],
          r = 0,
          i = 1,
          a = 0,
          o = 0,
          s = !1;
        do {
          if (t >= this.pending.length) {
            s = !0;
            break;
          }
          if (
            ((a = this.pending[t++]),
            (r += (a & 127) * i),
            (i *= 128),
            ++o > 4 || r > 262144)
          ) {
            this.socket?.close();
            return;
          }
        } while (a & 128);
        if (s || this.pending.length - t < r) {
          t = e;
          break;
        }
        let c = this.pending.slice(t, t + r);
        (t += r), this.handle(n, c);
      }
      this.pending = this.pending.slice(t);
    }
    handle(e, t) {
      let n = e >> 4;
      if (n === 2) {
        if (t.length < 2 || t[1] !== 0) {
          this.socket?.close();
          return;
        }
        this.send(
          130,
          Uint8Array.from([...Se(this.next()), ...N(this.topic + `/#`), 1]),
        );
      } else if (n === 9) {
        if (t.length < 3 || t[2] === 128) {
          this.socket?.close();
          return;
        }
        (this.connected = !0),
          (this.attempt = 0),
          this.status(!0, `Conectado`),
          this.timer && clearInterval(this.timer),
          (this.timer = setInterval(
            () => this.send(192, new Uint8Array()),
            15e3,
          ));
      } else if (n === 3) {
        if (t.length < 2) return;
        let n = 2 + ((t[0] << 8) + t[1]);
        if (n > t.length) return;
        let r = new TextDecoder().decode(t.slice(2, n)),
          i = (e >> 1) & 3;
        if (i) {
          if (n + 2 > t.length) return;
          i === 1 && this.send(64, t.slice(n, n + 2)), (n += 2);
        }
        this.receive(r, t.slice(n), (e & 1) == 1);
      }
    }
    publish(e, t, n = !1) {
      return this.connected
        ? (this.send(
            n ? 51 : 50,
            Uint8Array.from([
              ...N(this.topic + `/` + e),
              ...Se(this.next()),
              ...t,
            ]),
          ),
          !0)
        : !1;
    }
    stop() {
      (this.stopped = !0),
        this.retry && clearTimeout(this.retry),
        this.timer && clearInterval(this.timer),
        this.send(224, new Uint8Array()),
        this.socket?.close(1e3, `leave`),
        (this.socket = null),
        (this.connected = !1);
    }
  },
  P = class {
    constructor(e = () => performance.now()) {
      (this.clock = e), (this.value = 0), (this.playing = !1), (this.at = e());
    }
    get position() {
      return (
        this.value + (this.playing ? Math.max(0, this.clock() - this.at) : 0)
      );
    }
    update(e, t) {
      (this.value = Math.max(0, Number.isFinite(e) ? e : 0)),
        (this.at = this.clock()),
        (this.playing = t);
    }
  },
  Te = class {
    constructor() {
      (this.samples = []), (this.offset = 0), (this.calibrated = !1);
    }
    sample(e, t, n) {
      let r = t - e;
      ![e, t, n].every(Number.isFinite) ||
        r < 0 ||
        r > 1e4 ||
        (this.samples.push({ rtt: r, offset: n - e - r / 2 }),
        (this.samples = this.samples.slice(-8)),
        (this.offset = this.samples.reduce((e, t) =>
          t.rtt < e.rtt ? t : e,
        ).offset),
        (this.calibrated = !0));
    }
    elapsed(e, t) {
      return this.calibrated && Number.isFinite(e)
        ? Math.min(1e4, Math.max(0, t + this.offset - e))
        : 0;
    }
    reset() {
      (this.samples = []), (this.offset = 0), (this.calibrated = !1);
    }
  },
  Ee = class {
    constructor(e, t) {
      (this.profile = e),
        (this.save = t),
        (this.invite = null),
        (this.identity = null),
        (this.wire = null),
        (this.cipher = null),
        (this.ticker = null),
        (this.revision = 0),
        (this.applied = -1),
        (this.clock = new Te()),
        (this.timeline = new P()),
        (this.appliedAt = -1 / 0),
        (this.hostSeen = 0),
        (this.joinedAt = 0),
        (this.generation = 0),
        (this.sending = Promise.resolve()),
        (this.receiving = Promise.resolve()),
        (this.requests = new Set()),
        (this.connected = !1),
        (this.name = `Minha sala`),
        (this.status = `Desconectado`),
        (this.selection = null),
        (this.poll = null),
        (this.queue = []),
        (this.peers = new Map()),
        (this.chat = []),
        (this.inCall = !1),
        (this.muted = !1),
        (this.onUpdate = () => {}),
        (this.onPlayback = () => {}),
        (this.onSignal = () => {}),
        (this.onPeerLeft = () => {}),
        (this.onError = () => {}),
        (this.localPlayback = () => [this.position, this.playing]);
    }
    get active() {
      return !!this.invite;
    }
    get ownId() {
      return this.identity?.id || ``;
    }
    get isHost() {
      return !!this.identity && this.invite?.host === this.identity.publicText;
    }
    get hostOnline() {
      return this.isHost || Date.now() - this.hostSeen < 22e3;
    }
    get position() {
      return this.timeline.position;
    }
    set position(e) {
      this.timeline.update(e, this.timeline.playing);
    }
    get playing() {
      return this.timeline.playing;
    }
    set playing(e) {
      this.timeline.update(this.timeline.position, e);
    }
    state() {
      return {
        active: this.active,
        connected: this.connected,
        name: this.name,
        status: this.status,
        isHost: this.isHost,
        hostOnline: this.hostOnline,
        ownId: this.ownId,
        shortId: this.invite?.shortId || ``,
        peers: [...this.peers.values()],
        chat: [...this.chat],
        queue: [...this.queue],
        poll: this.poll,
        selection: this.selection,
        playing: this.playing,
        position: this.position,
        inCall: this.inCall,
        muted: this.muted,
        invite: this.invite?.encoded || ``,
      };
    }
    async create(e) {
      (this.identity = await ve.load(this.profile)),
        this.save(),
        await this.enter(
          await ye(this.identity.publicText, this.profile.settings.broker),
          e.trim().slice(0, 80) || `Sala de ` + this.profile.name,
        );
    }
    async join(e) {
      let t = await be(e);
      (this.identity = await ve.load(this.profile)), this.save();
      let n = this.profile.roomDraft,
        r =
          t.host === this.identity.publicText && n?.invite === t.encoded
            ? n
            : null;
      await this.enter(
        t,
        r?.name ||
          (t.host === this.identity.publicText
            ? `Sala de ` + this.profile.name
            : `Entrando na sala…`),
      ),
        r &&
          ((this.selection = r.selection),
          (this.position = r.position),
          (this.playing = !1),
          (this.poll = r.poll),
          (this.queue = r.queue),
          (this.chat = r.chat),
          this.revision++,
          this.onPlayback(this.selection, this.position, !1, !0),
          this.connected && this.snapshot(!1),
          this.onUpdate());
    }
    async enter(e, t) {
      this.leave();
      let n = ++this.generation;
      (this.invite = e),
        (this.name = t),
        (this.cipher = new xe(e, this.identity)),
        (this.joinedAt = Date.now()),
        (this.hostSeen = 0),
        (this.revision = this.isHost ? Date.now() : 0),
        (this.applied = -1),
        this.clock.reset(),
        (this.appliedAt = -1 / 0),
        this.peers.set(this.ownId, {
          id: this.ownId,
          name: this.profile.name,
          inCall: !1,
          muted: !1,
          lastSeen: Date.now(),
        }),
        (this.profile.lastInvite = `watchx://join/` + e.encoded),
        (this.profile.lastRoomName = t),
        this.save();
      let r = await this.cipher.seal({ kind: `bye` });
      if (n !== this.generation) return;
      (this.wire = new we(
        e.broker,
        e.topic,
        r,
        (e, t, r) => {
          this.receiving = this.receiving
            .then(() => (n === this.generation ? this.receive(t, r) : void 0))
            .catch(() => {});
        },
        (e, t) => {
          n === this.generation &&
            ((this.connected = e),
            (this.status = t),
            e &&
              (this.hello(!0),
              this.send({ kind: `ping`, sent: Date.now() }),
              this.isHost && this.snapshot()),
            this.onUpdate());
        },
      )),
        this.wire.start();
      let i = 0;
      (this.ticker = setInterval(() => {
        i++,
          this.connected &&
            (i % 5 == 0 && this.hello(),
            this.isHost
              ? this.snapshot(!0, i % 5 == 0)
              : (i <= 3 || i % 10 == 0) &&
                this.send({ kind: `ping`, sent: Date.now() })),
          this.peers.forEach((e) => {
            e.id !== this.ownId &&
              Date.now() - e.lastSeen > 3e4 &&
              (this.peers.delete(e.id), this.onPeerLeft(e.id));
          }),
          !this.isHost &&
            Date.now() - this.joinedAt > 18e3 &&
            !this.hostOnline &&
            (this.status = `Anfitrião desconectado`),
          this.onUpdate();
      }, 1e3)),
        this.onUpdate();
    }
    send(e, t = `events`, n = !1) {
      let r = this.cipher,
        i = this.wire,
        a = this.generation;
      !r ||
        !i ||
        (this.sending = this.sending
          .then(async () => {
            let o = await r.seal(e);
            a === this.generation && i.publish(t, o, n);
          })
          .catch(() =>
            this.onError(`Não foi possível enviar. Tente novamente.`),
          ));
    }
    hello(e = !1) {
      this.send({
        kind: `hello`,
        name: this.profile.name,
        inCall: this.inCall,
        muted: this.muted,
        joined: e,
      });
    }
    refreshName() {
      let e = this.peers.get(this.ownId);
      e && (e.name = this.profile.name), this.hello(), this.onUpdate();
    }
    async receive(e, t) {
      let n = await this.cipher?.open(e, t);
      if (!n || n.sender === this.ownId) return;
      let r = n.event,
        i = n.publicKey === this.invite?.host;
      i && (this.hostSeen = Date.now());
      let o = this.peers.get(n.sender);
      if (r.kind === `hello`) {
        let e = {
          id: n.sender,
          name: String(r.name || `Convidado`).slice(0, 30),
          inCall: !!r.inCall,
          muted: !!r.muted,
          lastSeen: Date.now(),
        };
        this.peers.set(e.id, e),
          this.isHost &&
            (!o || r.joined) &&
            (this.send({
              kind: `welcome`,
              target: e.id,
              messages: this.chat.slice(-60),
            }),
            this.snapshot(),
            this.hello(),
            o || this.system(e.name + ` entrou na sala.`)),
          o?.inCall && !e.inCall && this.onPeerLeft(e.id),
          this.onUpdate();
        return;
      }
      if (r.kind === `bye`) {
        this.peers.delete(n.sender),
          this.onPeerLeft(n.sender),
          i && ((this.hostSeen = 0), (this.status = `Anfitrião saiu da sala`)),
          this.onUpdate();
        return;
      }
      if (r.kind === `ping` && this.isHost) {
        this.send({
          kind: `pong`,
          target: n.sender,
          sent: r.sent,
          hostTime: Date.now(),
        });
        return;
      }
      if (r.kind === `pong` && i && r.target === this.ownId) {
        Date.now() - Number(r.sent),
          this.clock.sample(Number(r.sent), Date.now(), Number(r.hostTime));
        return;
      }
      if (
        r.kind === `signal` &&
        r.target === this.ownId &&
        o?.inCall &&
        this.inCall
      ) {
        this.onSignal(n.sender, r.data);
        return;
      }
      if (r.kind === `state` && i && !this.isHost) {
        if (
          !Number.isFinite(r.revision) ||
          r.revision < this.applied ||
          (r.revision === this.applied && Number(r.at) <= this.appliedAt)
        )
          return;
        (this.applied = r.revision),
          (this.appliedAt = Number(r.at)),
          (this.name = String(r.name || `Sala WatchX`).slice(0, 80)),
          this.profile.lastRoomName !== this.name &&
            ((this.profile.lastRoomName = this.name), this.save());
        let e = r.selection?.media && r.selection?.source ? r.selection : null,
          t = a(this.selection) !== a(e);
        (this.selection = e),
          (this.playing = !!r.playing),
          (this.position =
            Math.max(0, Number(r.position) || 0) +
            (this.playing ? this.clock.elapsed(Number(r.at), Date.now()) : 0)),
          (this.poll = r.poll?.options && r.poll?.votes ? r.poll : null),
          (this.queue = Array.isArray(r.queue)
            ? r.queue.filter((e) => e?.media && e?.source).slice(0, 30)
            : []),
          o && (o.lastSeen = Date.now()),
          (this.status = `Conectado`),
          this.onPlayback(e, this.position, this.playing, t),
          this.onUpdate();
        return;
      }
      if (r.kind === `welcome` && i && r.target === this.ownId) {
        Array.isArray(r.messages) &&
          r.messages.slice(-60).forEach((e) => this.addChat(e)),
          this.hello(),
          this.onUpdate();
        return;
      }
      if (r.kind === `chat` && i) {
        this.addChat(r.message), this.onUpdate();
        return;
      }
      if (!(!this.isHost || !o || !r.request || this.requests.has(r.request)))
        if (
          (this.requests.add(r.request),
          this.requests.size > 1024 &&
            this.requests.delete(this.requests.values().next().value),
          r.kind === `chat_request`)
        ) {
          let e = String(r.text || ``)
            .trim()
            .slice(0, 1500);
          e &&
            this.broadcast({
              id: r.request,
              sender: o.id,
              name: o.name,
              text: e,
              time: Date.now(),
            });
        } else
          r.kind === `queue_request` &&
          r.selection?.media &&
          r.selection?.source
            ? this.queue.length < 30 &&
              !this.queue.some((e) => a(e) === a(r.selection)) &&
              (this.queue.push(r.selection),
              this.revision++,
              this.snapshot(),
              this.system(o.name + ` sugeriu ` + r.selection.media.name + `.`))
            : r.kind === `vote` && this.applyVote(o.id, r.option);
    }
    addChat(e) {
      !e ||
        typeof e.id != `string` ||
        typeof e.text != `string` ||
        this.chat.some((t) => t.id === e.id) ||
        (this.chat.push({
          ...e,
          text: e.text.slice(0, 1500),
          name: String(e.name || `Convidado`).slice(0, 30),
        }),
        (this.chat = this.chat.slice(-100)));
    }
    broadcast(e) {
      this.addChat(e), this.send({ kind: `chat`, message: e }), this.onUpdate();
    }
    system(e) {
      this.broadcast({
        id: o(),
        sender: this.ownId,
        name: `WatchX`,
        text: e,
        time: Date.now(),
        system: !0,
      });
    }
    snapshot(e = !0, t = !0) {
      if (this.isHost) {
        if (e) {
          let [e, t] = this.localPlayback();
          (this.playing = t), (this.position = Math.max(0, e));
        }
        (this.profile.roomDraft = {
          invite: this.invite.encoded,
          name: this.name,
          selection: this.selection,
          position: this.position,
          poll: this.poll,
          queue: [...this.queue],
          chat: [...this.chat],
        }),
          t && this.save(),
          this.revision++,
          this.send(
            {
              kind: `state`,
              revision: this.revision,
              name: this.name,
              selection: this.selection,
              position: this.position,
              playing: this.playing,
              at: Date.now(),
              poll: this.poll,
              queue: this.queue,
            },
            `state`,
            !0,
          );
      }
    }
    sendChat(e) {
      if (((e = e.trim().slice(0, 1500)), !e)) return;
      if (!this.connected || !this.hostOnline) {
        this.onError(`Aguarde a conexão com a sala.`);
        return;
      }
      let t = o();
      this.isHost
        ? this.broadcast({
            id: t,
            sender: this.ownId,
            name: this.profile.name,
            text: e,
            time: Date.now(),
          })
        : this.send({ kind: `chat_request`, request: t, text: e });
    }
    choose(e, t = 0) {
      if (!this.isHost) {
        this.suggest(e);
        return;
      }
      (this.selection = e),
        (this.position = t),
        (this.playing = !0),
        this.revision++,
        this.onPlayback(e, t, !0, !0),
        this.snapshot(!1),
        this.onUpdate();
    }
    playbackChanged() {
      this.isHost && (this.revision++, this.snapshot());
    }
    suggest(e) {
      if (!this.connected || !this.hostOnline) {
        this.onError(`Aguarde a conexão com a sala.`);
        return;
      }
      this.isHost
        ? this.queue.length < 30 &&
          !this.queue.some((t) => a(t) === a(e)) &&
          (this.queue.push(e),
          this.revision++,
          this.snapshot(),
          this.onUpdate())
        : this.send({ kind: `queue_request`, request: o(), selection: e });
    }
    removeSuggestion(e) {
      this.isHost &&
        (this.queue.splice(e, 1),
        this.revision++,
        this.snapshot(),
        this.onUpdate());
    }
    createPoll(e, t) {
      if (!this.isHost) return;
      let n = t
        .map((e) => e.trim().slice(0, 100))
        .filter((e, t, n) => e && n.indexOf(e) === t)
        .slice(0, 8);
      if (n.length < 2) throw Error(`Adicione duas opções diferentes.`);
      (this.poll = {
        id: o(),
        question: e.trim().slice(0, 160) || `O que vamos assistir?`,
        options: n,
        votes: {},
        closed: !1,
      }),
        this.revision++,
        this.snapshot(),
        this.onUpdate();
    }
    vote(e) {
      this.isHost
        ? this.applyVote(this.ownId, e)
        : this.send({ kind: `vote`, request: o(), option: e });
    }
    applyVote(e, t) {
      !this.poll ||
        this.poll.closed ||
        !this.poll.options.includes(t) ||
        ((this.poll = { ...this.poll, votes: { ...this.poll.votes, [e]: t } }),
        this.revision++,
        this.snapshot(),
        this.onUpdate());
    }
    closePoll() {
      this.isHost &&
        this.poll &&
        ((this.poll = { ...this.poll, closed: !0 }),
        this.revision++,
        this.snapshot(),
        this.onUpdate());
    }
    setCall(e, t) {
      (this.inCall = e), (this.muted = t);
      let n = this.peers.get(this.ownId);
      n && ((n.inCall = e), (n.muted = t)), this.hello(), this.onUpdate();
    }
    signal(e, t) {
      this.send({ kind: `signal`, target: e, data: t });
    }
    leave() {
      let e = this.wire,
        t = this.cipher,
        n = this.isHost;
      e && t && this.connected
        ? t
            .seal({ kind: `bye` })
            .then((t) => {
              e.publish(`events`, t),
                n && e.publish(`state`, new Uint8Array(), !0),
                setTimeout(() => e.stop(), 100);
            })
            .catch(() => e.stop())
        : e?.stop(),
        this.generation++,
        this.ticker && clearInterval(this.ticker),
        (this.ticker = null),
        (this.wire = null),
        (this.cipher = null),
        (this.invite = null),
        (this.connected = !1),
        (this.status = `Desconectado`),
        (this.selection = null),
        this.timeline.update(0, !1),
        (this.poll = null),
        (this.queue = []),
        this.peers.clear(),
        (this.chat = []),
        this.requests.clear(),
        (this.inCall = !1),
        (this.muted = !1),
        this.onUpdate();
    }
  },
  De = class {
    constructor(e) {
      (this.room = e),
        (this.stream = null),
        (this.deafened = !1),
        (this.blocked = !1),
        (this.peers = new Map()),
        (this.disposed = !1),
        (this.retries = new Map()),
        (this.onUpdate = () => {}),
        (this.onError = () => {}),
        (e.onSignal = (e, t) =>
          this.signal(e, t).catch(() =>
            this.onError(
              `Falha ao conectar o áudio. Confira a rede ou configure TURN.`,
            ),
          )),
        (e.onPeerLeft = (e) => this.remove(e));
    }
    async join() {
      if (this.stream) return;
      if (((this.disposed = !1), !navigator.mediaDevices?.getUserMedia))
        throw Error(
          `Microfone disponível somente em HTTPS e navegadores compatíveis.`,
        );
      let e = await navigator.mediaDevices.getUserMedia({
        audio: {
          echoCancellation: !0,
          noiseSuppression: !0,
          autoGainControl: !0,
        },
        video: !1,
      });
      if (this.disposed) {
        e.getTracks().forEach((e) => e.stop());
        return;
      }
      (this.stream = e),
        this.room.setCall(!0, !1),
        this.reconcile(),
        this.onUpdate();
    }
    ensure(e) {
      let t = this.peers.get(e);
      if (t) return t;
      let n = this.room.profile.settings,
        r = [
          {
            urls: [
              `stun:stun.l.google.com:19302`,
              `stun:stun1.l.google.com:19302`,
            ],
          },
        ];
      n.turnUrl &&
        r.push({
          urls: n.turnUrl,
          username: n.turnUser,
          credential: n.turnPassword,
        });
      let i = new RTCPeerConnection({ iceServers: r }),
        a = document.createElement(`audio`);
      return (
        (a.autoplay = !0),
        a.setAttribute(`playsinline`, ``),
        (a.muted = this.deafened),
        (a.hidden = !0),
        document.body.appendChild(a),
        (t = { pc: i, audio: a, ice: [], offered: !1 }),
        this.peers.set(e, t),
        this.stream?.getTracks().forEach((e) => i.addTrack(e, this.stream)),
        (i.onicecandidate = (t) => {
          t.candidate &&
            this.room.signal(e, {
              type: `ice`,
              candidate: t.candidate.candidate,
              sdpMid: t.candidate.sdpMid,
              sdpMLineIndex: t.candidate.sdpMLineIndex,
            });
        }),
        (i.ontrack = (e) => {
          (a.srcObject = e.streams[0] || new MediaStream([e.track])),
            a.play().catch(() => {
              (this.blocked = !0), this.onUpdate();
            });
        }),
        (i.onconnectionstatechange = () => this.onUpdate()),
        (i.oniceconnectionstatechange = () => {
          i.iceConnectionState === `failed` &&
            this.peers.get(e)?.pc === i &&
            (this.remove(e),
            this.onError(
              `O áudio caiu. Tentando reconectar; redes restritas podem precisar de TURN.`,
            ),
            this.retries.set(
              e,
              setTimeout(() => {
                this.retries.delete(e),
                  this.stream && !this.disposed && this.reconcile();
              }, 15e3),
            ),
            this.onUpdate());
        }),
        t
      );
    }
    reconcile() {
      this.stream &&
        this.room.peers.forEach((e) => {
          if (e.id === this.room.ownId) return;
          if (!e.inCall) {
            this.remove(e.id);
            return;
          }
          if (this.retries.has(e.id)) return;
          let t = this.ensure(e.id);
          this.room.ownId < e.id &&
            !t.offered &&
            ((t.offered = !0),
            t.pc
              .createOffer()
              .then(async (n) => {
                await t.pc.setLocalDescription(n),
                  this.room.signal(e.id, { type: `offer`, sdp: n.sdp });
              })
              .catch(() => {
                (t.offered = !1),
                  this.onError(`Não foi possível iniciar a chamada.`);
              }));
        });
    }
    async signal(e, t) {
      if (!this.stream || !t) return;
      let n = this.ensure(e);
      if (t.type === `ice`) {
        let e = {
          candidate: t.candidate,
          sdpMid: t.sdpMid,
          sdpMLineIndex: t.sdpMLineIndex,
        };
        n.pc.remoteDescription ? await n.pc.addIceCandidate(e) : n.ice.push(e);
        return;
      }
      if (t.type === `offer`) {
        await n.pc.setRemoteDescription({ type: `offer`, sdp: t.sdp });
        for (let e of n.ice.splice(0)) await n.pc.addIceCandidate(e);
        let r = await n.pc.createAnswer();
        await n.pc.setLocalDescription(r),
          this.room.signal(e, { type: `answer`, sdp: r.sdp });
      } else if (t.type === `answer`) {
        await n.pc.setRemoteDescription({ type: `answer`, sdp: t.sdp });
        for (let e of n.ice.splice(0)) await n.pc.addIceCandidate(e);
      }
    }
    mute() {
      if (!this.stream) return;
      let e = !this.room.muted;
      this.stream.getAudioTracks().forEach((t) => (t.enabled = !e)),
        this.room.setCall(!0, e),
        this.onUpdate();
    }
    deafen() {
      (this.deafened = !this.deafened),
        this.peers.forEach((e) => (e.audio.muted = this.deafened)),
        this.onUpdate();
    }
    unlock() {
      (this.blocked = !1),
        this.peers.forEach((e) =>
          e.audio.play().catch(() => {
            (this.blocked = !0), this.onUpdate();
          }),
        ),
        this.onUpdate();
    }
    status(e) {
      let t = this.peers.get(e)?.pc;
      return t?.connectionState || t?.iceConnectionState || ``;
    }
    remove(e) {
      let t = this.retries.get(e);
      t && clearTimeout(t), this.retries.delete(e);
      let n = this.peers.get(e);
      n &&
        (n.pc.close(),
        n.audio.pause(),
        (n.audio.srcObject = null),
        n.audio.remove(),
        this.peers.delete(e));
    }
    leave() {
      (this.disposed = !0),
        this.retries.forEach(clearTimeout),
        this.retries.clear(),
        this.stream?.getTracks().forEach((e) => e.stop()),
        (this.stream = null),
        [...this.peers.keys()].forEach((e) => this.remove(e)),
        this.room.active && this.room.setCall(!1, !1),
        (this.blocked = !1),
        (this.deafened = !1),
        this.onUpdate();
    }
  },
  F = null;
function I(e = 15e3) {
  return window.YT?.Player
    ? Promise.resolve(window.YT)
    : F ||
        ((F = new Promise((t, n) => {
          let r = window.onYouTubeIframeAPIReady,
            i =
              document.querySelector(`script[data-watchx-youtube]`) ||
              document.createElement(`script`),
            a = !1,
            o = () => {
              clearTimeout(l),
                (i.onerror = null),
                window.onYouTubeIframeAPIReady === c &&
                  (window.onYouTubeIframeAPIReady = r);
            },
            s = () => {
              a ||
                ((a = !0),
                o(),
                i.remove(),
                (F = null),
                n(
                  Error(
                    `Não foi possível carregar o YouTube. Verifique a conexão e tente novamente.`,
                  ),
                ));
            },
            c = () => {
              if (!a) {
                if (!window.YT?.Player) {
                  s();
                  return;
                }
                (a = !0), o(), (F = null);
                try {
                  r?.();
                } finally {
                  t(window.YT);
                }
              }
            },
            l = setTimeout(s, e);
          (window.onYouTubeIframeAPIReady = c),
            (i.onerror = s),
            i.isConnected ||
              ((i.src = `https://www.youtube.com/iframe_api`),
              (i.dataset.watchxYoutube = `true`),
              document.head.appendChild(i));
        })),
        F);
}

export {
  ne as Store, te as DEFAULT_SETTINGS, ee as PROFILE_COLORS, _ as OPEN_MOVIES, ie as OPEN_YOUTUBE,
  s as youtubeId, c as ytSelection, l as fmtTime, a as selKey, o as randomId, g as CINEMETA,
  oe as catalog, se as searchAll, ce as fullMeta, le as findStreams, ue as streamUrl, de as ytSearch,
  ae as fetchAddon, b as manifestUrl, y as fetchJson, k as streamVideoId, x as addonResource, S as addonSupports, C as catalogHas, m as isM3u8,
  D as videoIdFor, E as normalizeMeta, Ee as Room, De as Call, I as loadYouTube, ve as Identity, be as parseInvite, ye as makeInvite,
};
