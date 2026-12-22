/**
 * Luminote UI (Agent 3): DOM + CSS screens, components and transitions.
 * Exports the fixed factories from docs/ARCHITECTURE.md §9.
 */
import type { AppContext, Screen, ScreenId } from "../contracts";
import baseCss from "./styles/base.css?inline";
import componentsCss from "./styles/components.css?inline";
import screensCss from "./styles/screens.css?inline";
import homeCss from "./styles/home.css?inline";
import playCss from "./styles/play.css?inline";
import menusCss from "./styles/menus.css?inline";
import txCss from "./styles/transitions.css?inline";
import characterCss from "./styles/character.css?inline";
import { installPressEffects } from "./components/controls";
import { initFeedback } from "./components/feedback";
import { easingCss } from "./components/motion";
import { applyUiSettings } from "./components/theme";
import { onAccent } from "./components/accent";
import { CreditsScreen } from "./views/credits";
import { CustomizeScreen } from "./views/customize";
import { createEditorScreen } from "../editor";
import { HomeScreen } from "./views/home";
import { LibraryScreen } from "./views/library";
import { PlayScreen } from "./views/play";
import { RecordsScreen } from "./views/records";
import { ResultsScreen } from "./views/results";
import { SettingsScreen } from "./views/settings";
import { TitleScreen } from "./views/title";

export { uiStrings } from "./strings";
export { createTransitionLayer } from "./transitions";

/** Fonts are bundled in public/fonts (SIL OFL 1.1, licenses in public/fonts/licenses). */
const FONT_FACES: [family: string, file: string, weight: string, range: string][] = [
  ["Unbounded", "unbounded-latin.woff2", "300 900", "U+0000-00FF,U+0131,U+0152-0153,U+02BB-02BC,U+02C6,U+02DA,U+02DC,U+0304,U+0308,U+0329,U+2000-206F,U+20AC,U+2122,U+2191,U+2193,U+2212,U+2215,U+FEFF,U+FFFD"],
  ["Manrope", "manrope-latin.woff2", "300 800", "U+0000-00FF,U+0131,U+0152-0153,U+02BB-02BC,U+02C6,U+02DA,U+02DC,U+0304,U+0308,U+0329,U+2000-206F,U+20AC,U+2122,U+2191,U+2193,U+2212,U+2215,U+FEFF,U+FFFD"],
  ["Manrope", "manrope-latin-ext.woff2", "300 800", "U+0100-02BA,U+02BD-02C5,U+02C7-02CC,U+02CE-02D7,U+02DD-02FF,U+1D00-1DBF,U+1E00-1E9F,U+1EF2-1EFF,U+2020,U+20A0-20AB,U+20AD-20C4,U+2113,U+2C60-2C7F,U+A720-A7FF"],
  ["Zen Kaku Gothic New", "zenkaku-jp-500.woff2", "500", "U+3000-30FF,U+4E00-9FFF,U+FF00-FFEF"],
  ["Zen Kaku Gothic New", "zenkaku-jp-700.woff2", "700", "U+3000-30FF,U+4E00-9FFF,U+FF00-FFEF"],
];

function fontCss(): string {
  const base = new URL(import.meta.env.BASE_URL || "./", document.baseURI);
  return FONT_FACES.map(
    ([fam, file, w, range]) =>
      `@font-face{font-family:"${fam}";src:url("${new URL(`fonts/${file}`, base).href}") format("woff2");font-weight:${w};font-style:normal;font-display:swap;unicode-range:${range}}`,
  ).join("\n");
}

const PROPS = `@property --song-a{syntax:"<color>";inherits:true;initial-value:#3CF2FF}
@property --song-b{syntax:"<color>";inherits:true;initial-value:#FF4FA3}
@property --song-c{syntax:"<color>";inherits:true;initial-value:#FFC46B}`;

let installed = false;

/** Injects fonts, design tokens and all UI styles; installs the press/ripple effect. Idempotent. */
export function installUi(): void {
  if (installed) return;
  installed = true;
  const style = document.createElement("style");
  style.id = "luminote-ui";
  style.textContent = [fontCss(), PROPS, `:root{${easingCss()}}`, baseCss, componentsCss, screensCss, homeCss, playCss, menusCss, txCss, characterCss].join("\n");
  document.head.appendChild(style);
  installPressEffects();
  // warm the main faces so the title reveal does not flash fallback fonts
  try {
    void document.fonts.load('800 1em "Unbounded"');
    void document.fonts.load('700 1em "Manrope"');
  } catch {
    /* ignore */
  }
}

export function createScreens(ctx: AppContext): Partial<Record<ScreenId, Screen>> {
  installUi();
  initFeedback(ctx);
  // the renderer fades the scene tint itself; register before the first apply
  onAccent((_hex, rgb) => {
    try {
      ctx.renderer.setAccent?.(rgb, 420);
    } catch (err) {
      console.warn("[ui] renderer.setAccent", err);
    }
  });
  applyUiSettings(ctx.settings.get());
  ctx.settings.subscribe((s) => applyUiSettings(s));
  const list: Screen[] = [
    new TitleScreen("title", ctx),
    new HomeScreen("home", ctx),
    new LibraryScreen("library", ctx),
    new PlayScreen("play", ctx) as Screen,
    new ResultsScreen("results", ctx),
    new RecordsScreen("records", ctx),
    new CustomizeScreen("customize", ctx),
    new SettingsScreen("settings", ctx) as Screen,
    new CreditsScreen("credits", ctx),
    createEditorScreen(ctx),
  ];
  const out: Partial<Record<ScreenId, Screen>> = {};
  for (const s of list) out[s.id] = s;
  return out;
}
