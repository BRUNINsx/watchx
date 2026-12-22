/** Original 24×24 stroke icon set (currentColor). */

const P = {
  play: '<path d="M8 5.2v13.6L18.8 12z" fill="currentColor" stroke="none"/>',
  back: '<path d="M14.5 5.5 8 12l6.5 6.5"/>',
  pin: '<path d="M12 21s-6.5-6.1-6.5-11.2a6.5 6.5 0 0 1 13 0C18.5 14.9 12 21 12 21z"/><circle cx="12" cy="9.8" r="2.3"/>',
  globe: '<circle cx="12" cy="12" r="8.5"/><path d="M3.5 12h17M12 3.5c2.4 2.4 3.6 5.2 3.6 8.5s-1.2 6.1-3.6 8.5c-2.4-2.4-3.6-5.2-3.6-8.5S9.6 5.9 12 3.5z"/>',
  next: '<path d="M9.5 5.5 16 12l-6.5 6.5"/>',
  library: '<path d="M9 18V6.2l10-2.2v11.8"/><circle cx="6.5" cy="18" r="2.5"/><circle cx="16.5" cy="15.8" r="2.5"/>',
  trophy:
    '<path d="M8 4h8v5.2a4 4 0 0 1-8 0z"/><path d="M8 6H5.2A3 3 0 0 0 8 10.4M16 6h2.8a3 3 0 0 1-2.8 4.4"/><path d="M12 13.2V17M8.5 20h7M10 17h4"/>',
  palette:
    '<path d="M12 3a9 9 0 1 0 0 18c1.2 0 1.8-.9 1.4-1.9-.5-1.1.3-2.1 1.4-2.1H17a4 4 0 0 0 4-4c0-5.5-4-10-9-10z"/><circle cx="7.6" cy="11" r="1.1" fill="currentColor"/><circle cx="10.2" cy="7.2" r="1.1" fill="currentColor"/><circle cx="14.6" cy="7.4" r="1.1" fill="currentColor"/>',
  sliders:
    '<path d="M4 7h9.5M18.5 7H20M4 17h3.5M12.5 17H20"/><circle cx="16" cy="7" r="2.4"/><circle cx="10" cy="17" r="2.4"/>',
  editor:
    '<rect x="4" y="3.5" width="16" height="17" rx="2.2"/><path d="M9.3 3.5v17M14.7 3.5v17"/><path d="M5.6 8.2h2.2M11 13.4h2M16.3 10.4h2.1M5.6 16.6h2.2" stroke-width="2.6"/>',
  info: '<circle cx="12" cy="12" r="8.6"/><path d="M12 11v5.2"/><circle cx="12" cy="7.9" r=".9" fill="currentColor" stroke="none"/>',
  star: '<path d="M12 3.4l2.6 5.4 5.9.8-4.3 4.1 1.05 5.85L12 16.8l-5.25 2.75 1.05-5.85-4.3-4.1 5.9-.8z"/>',
  starFill:
    '<path d="M12 3.4l2.6 5.4 5.9.8-4.3 4.1 1.05 5.85L12 16.8l-5.25 2.75 1.05-5.85-4.3-4.1 5.9-.8z" fill="currentColor"/>',
  search: '<circle cx="11" cy="11" r="6.2"/><path d="M20 20l-4.6-4.6"/>',
  pause: '<path d="M9 6v12M15 6v12" stroke-width="2.6"/>',
  restart: '<path d="M4.6 12a7.4 7.4 0 1 0 2.2-5.3"/><path d="M4.6 4.4v4.2h4.2"/>',
  exit: '<path d="M14 4h3.8A2.2 2.2 0 0 1 20 6.2v11.6a2.2 2.2 0 0 1-2.2 2.2H14"/><path d="M10 8l-4 4 4 4M6 12h10"/>',
  check: '<path d="M5 12.5l4.5 4.5L19 7.5"/>',
  plus: '<path d="M12 5v14M5 12h14"/>',
  minus: '<path d="M5 12h14"/>',
  close: '<path d="M6.5 6.5l11 11M17.5 6.5l-11 11"/>',
  volume: '<path d="M4 9.5h3.5L12 5.5v13l-4.5-4H4z"/><path d="M15.5 9a4 4 0 0 1 0 6M18 6.5a7.5 7.5 0 0 1 0 11"/>',
  vibrate: '<rect x="8" y="4" width="8" height="16" rx="2"/><path d="M4.5 8.5v7M19.5 8.5v7M2 10.5v3M22 10.5v3"/>',
  eye: '<path d="M2.5 12S6 5.5 12 5.5 21.5 12 21.5 12 18 18.5 12 18.5 2.5 12 2.5 12z"/><circle cx="12" cy="12" r="3"/>',
  gauge: '<path d="M4 16.5a8 8 0 1 1 16 0"/><path d="M12 16.5l4.2-5"/><circle cx="12" cy="16.5" r="1.3" fill="currentColor"/>',
  target: '<circle cx="12" cy="12" r="8"/><circle cx="12" cy="12" r="3.6"/><path d="M12 2v3M12 19v3M2 12h3M19 12h3"/>',
  lanes: '<path d="M6 3.5v17M12 3.5v17M18 3.5v17"/><path d="M3 16.5h18" stroke-width="2.4"/>',
  image: '<rect x="3.5" y="5" width="17" height="14" rx="2"/><circle cx="9" cy="10" r="1.6"/><path d="M4 17l5-4.5 4 3.5 3-2.5 4 3.5"/>',
  sparkle: '<path d="M12 3l1.9 5.1L19 10l-5.1 1.9L12 17l-1.9-5.1L5 10l5.1-1.9z"/><path d="M18.5 15.5l.7 1.8 1.8.7-1.8.7-.7 1.8-.7-1.8-1.8-.7 1.8-.7z"/>',
  clock: '<circle cx="12" cy="12" r="8.5"/><path d="M12 7.5V12l3 2"/>',
  metronome: '<path d="M9 3.5h6l3.5 17h-13z"/><path d="M12 15l4.5-8"/><path d="M7.4 15.5h9.2"/>',
  disc: '<circle cx="12" cy="12" r="8.6"/><circle cx="12" cy="12" r="2.4"/><path d="M12 6.2a5.8 5.8 0 0 1 5.8 5.8" opacity=".6"/>',
  upload: '<path d="M12 15.5V5M7.5 9.5 12 5l4.5 4.5"/><path d="M5 15v3a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2v-3"/>',
  trash: '<path d="M5 7h14M10 7V5h4v2M7 7l1 12.5h8L17 7"/>',
  robot: '<rect x="5" y="8" width="14" height="11" rx="3"/><path d="M12 4.2V8"/><circle cx="12" cy="3.6" r=".9" fill="currentColor"/><circle cx="9.4" cy="13.2" r="1.2" fill="currentColor"/><circle cx="14.6" cy="13.2" r="1.2" fill="currentColor"/>',
  bolt: '<path d="M13 3 5 13.5h6L10 21l8-10.5h-6z"/>',
  history: '<path d="M4.5 12a7.5 7.5 0 1 0 2.2-5.3"/><path d="M4.5 4.5v4h4"/><path d="M12 8v4.2l2.8 1.8"/>',
  grid: '<rect x="4" y="4" width="7" height="7" rx="1.6"/><rect x="13" y="4" width="7" height="7" rx="1.6"/><rect x="4" y="13" width="7" height="7" rx="1.6"/><rect x="13" y="13" width="7" height="7" rx="1.6"/>',
  layers: '<path d="M12 4 3 8.5l9 4.5 9-4.5z"/><path d="M3 12.5 12 17l9-4.5M3 16.5 12 21l9-4.5"/>',
  heart: '<path d="M12 19.5S4 14.6 4 9.2A4.2 4.2 0 0 1 12 7a4.2 4.2 0 0 1 8 2.2c0 5.4-8 10.3-8 10.3z"/>',
  code: '<path d="M8.5 7 3.5 12l5 5M15.5 7l5 5-5 5M13.5 4.5l-3 15"/>',
  font: '<path d="M5 19 11 5h2l6 14M7.6 13.5h8.8"/>',
  shield: '<path d="M12 3.5 19 6v5.5c0 4.4-3 7.6-7 9-4-1.4-7-4.6-7-9V6z"/><path d="M8.8 12.2l2.2 2.2 4.2-4.4"/>',
  users: '<circle cx="9" cy="8.5" r="3.2"/><path d="M3.5 19.5a5.5 5.5 0 0 1 11 0"/><circle cx="17" cy="9.5" r="2.4"/><path d="M15.8 14.3a4.6 4.6 0 0 1 5 4.7"/>',
  hand: '<path d="M8.5 12.5V6a1.5 1.5 0 0 1 3 0v5M11.5 10.5V4.8a1.5 1.5 0 0 1 3 0v5.7M14.5 10.5V6.6a1.5 1.5 0 0 1 3 0V14a6.5 6.5 0 0 1-6.5 6.5c-2.4 0-3.9-1.1-5.2-3l-2.6-4a1.5 1.5 0 0 1 2.5-1.7l1.8 2.4"/>',
} as const;

export type IconName = keyof typeof P;

export function icon(name: IconName, cls = ""): SVGSVGElement {
  const t = document.createElement("template");
  t.innerHTML = `<svg class="lm-ico ${cls}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true" focusable="false">${P[name]}</svg>`;
  return t.content.firstElementChild as SVGSVGElement;
}

/** Note-shape glyph used by customization controls and previews. */
export function shapeGlyph(shape: string, cls = ""): SVGSVGElement {
  const body: Record<string, string> = {
    circle: '<circle cx="12" cy="12" r="7"/>',
    square: '<rect x="5.2" y="5.2" width="13.6" height="13.6" rx="2.6"/>',
    diamond: '<path d="M12 3.6 20.4 12 12 20.4 3.6 12z"/>',
    hexagon: '<path d="M7.8 4.8h8.4L20.4 12l-4.2 7.2H7.8L3.6 12z"/>',
    bar: '<rect x="2.8" y="9" width="18.4" height="6" rx="3"/>',
  };
  const t = document.createElement("template");
  t.innerHTML = `<svg class="lm-shape ${cls}" viewBox="0 0 24 24" aria-hidden="true">${body[shape] ?? body.circle}</svg>`;
  return t.content.firstElementChild as SVGSVGElement;
}
