// Ways to send a video to a TV or another app from a browser, like Web Video Caster does on phones.

export const ua = typeof navigator === 'undefined' ? '' : navigator.userAgent;
export const isIOS = /iPad|iPhone|iPod/.test(ua) || (/Macintosh/.test(ua) && typeof document !== 'undefined' && 'ontouchend' in document);
export const isAndroid = /Android/i.test(ua);

export const airplaySupported = () => typeof window !== 'undefined' && !!window.WebKitPlaybackTargetAvailabilityEvent;
export const remoteSupported = (v) => !!v && 'remote' in v && typeof v.remote?.prompt === 'function';

function androidIntent(url, pkg) {
  const u = new URL(url);
  const rest = url.slice(u.protocol.length + 2);
  return `intent://${rest}#Intent;scheme=${u.protocol.replace(':', '')};type=video/*;${pkg ? 'package=' + pkg + ';' : ''}end`;
}

/** External players that can take a plain video link (and cast it to DLNA/Chromecast/Fire TV/Roku). */
export function handoffTargets(url, title = '') {
  if (!/^https?:\/\//.test(url || '')) return [];
  const e = encodeURIComponent(url);
  if (isIOS) {
    return [
      { id: 'wvc', name: 'Web Video Caster', note: 'Chromecast, Fire TV, Roku e Smart TVs (DLNA)', icon: 'cast', href: `wvc-x-callback://open?url=${e}` },
      { id: 'vlc', name: 'VLC', note: 'Toca qualquer formato e transmite para Chromecast', icon: 'play', href: `vlc-x-callback://x-callback-url/stream?url=${e}` },
      { id: 'infuse', name: 'Infuse', note: 'Player com AirPlay e legendas', icon: 'film', href: `infuse://x-callback-url/play?url=${e}` },
    ];
  }
  if (isAndroid) {
    return [
      { id: 'wvc', name: 'Web Video Caster', note: 'Chromecast, Fire TV, Roku e Smart TVs (DLNA)', icon: 'cast', href: androidIntent(url, 'com.instantbits.cast.webvideo') },
      { id: 'vlc', name: 'VLC', note: 'Toca qualquer formato', icon: 'play', href: androidIntent(url, 'org.videolan.vlc') },
      { id: 'any', name: 'Outro app', note: 'Escolha qualquer player instalado', icon: 'openext', href: androidIntent(url) },
    ];
  }
  return [{ id: 'vlc', name: 'VLC', note: 'Abre o link no VLC do computador', icon: 'play', href: `vlc://${url}` }];
}
