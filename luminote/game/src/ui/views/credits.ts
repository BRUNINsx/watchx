/** Credits: project, music + per-song licenses, fonts (OFL texts), technology, disclaimer. */
import type { LoadedSong } from "../../contracts";
import { menuScene } from "../components/colors";
import { button } from "../components/controls";
import { cover, h } from "../components/dom";
import { icon, type IconName } from "../components/icons";
import { openModal } from "../components/overlay";
import { tr } from "../strings";
import { BEATRIX } from "../character/beatrix";
import { BaseScreen } from "./base";

const FONTS = [
  { name: "Unbounded", by: "The Unbounded Project Authors", use: "Logo e títulos", file: "Unbounded-OFL.txt" },
  { name: "Manrope", by: "The Manrope Project Authors", use: "Textos e números", file: "Manrope-OFL.txt" },
  { name: "Zen Kaku Gothic New", by: "The Zen Kaku Gothic Project Authors", use: "Acentos em japonês", file: "ZenKakuGothicNew-OFL.txt" },
];

export class CreditsScreen extends BaseScreen {
  protected async build(): Promise<void> {
    this.ctx.renderer.setScene(menuScene(this.ctx.renderer), { fadeMs: 900 });
    this.ctx.renderer.setDim(0.3, 600);
    this.el.classList.add("lm-vignette");
    const songs = await this.ctx.library.load().catch(() => [] as LoadedSong[]);

    const hero = h(
      "section",
      { class: "lm-cred__hero", "data-in": "left" },
      h("span", { class: "lm-jp lm-cred__kana" }, tr("ui.brand.kana")),
      h("div", { class: "lm-cred__logo" }, tr("ui.brand")),
      h("div", { class: "lm-cred__tag" }, h("span", { class: "lm-jp" }, tr("ui.tagline.jp")), " · ", tr("ui.tagline")),
      h("p", { class: "lm-cred__lead" }, h("strong", null, tr("cred.project")), h("br"), tr("cred.project.desc")),
      h("p", { class: "lm-cred__disc" }, icon("shield"), tr("cred.disclaimer")),
      h("p", { class: "lm-cred__thanks" }, tr("cred.thanks")),
    );

    const music = block(
      "library",
      tr("cred.music"),
      h("p", { class: "lm-cred__p" }, tr("cred.music.by")),
      songs.map((s) => {
        const l = s.meta.license;
        return h(
          "div",
          { class: "lm-cred__song" },
          cover(s.coverUrl, "lm-cred__cover"),
          h(
            "div",
            { class: "lm-cred__songtext" },
            h("strong", null, s.meta.title, s.meta.titleAlt ? h("span", { class: "lm-jp lm-cred__alt" }, ` ${s.meta.titleAlt}`) : null),
            h("span", null, s.meta.artist),
            h(
              "span",
              { class: "lm-cred__lic" },
              h("b", null, `${tr("cred.license")}: ${l?.type ?? "—"}`),
              ` · ${tr("cred.holder")}: ${l?.holder ?? "—"} · `,
              h("span", { class: l?.verified ? "is-ok" : "is-warn" }, l?.verified ? tr("cred.verified") : tr("cred.unverified")),
            ),
            l?.terms ? h("span", { class: "lm-cred__terms" }, l.terms) : null,
            l?.attribution ? h("span", { class: "lm-cred__terms" }, l.attribution) : null,
          ),
        );
      }),
    );

    // the menu character: the player's own art
    const portrait = h("img", { class: "lm-cred__bxart", src: BEATRIX.ready.url, alt: "", decoding: "async", draggable: "false" });
    const character = block(
      "sparkle",
      tr("cred.character"),
      h(
        "div",
        { class: "lm-cred__song lm-cred__char" },
        h("span", { class: "lm-cred__bx", "aria-hidden": "true" }, portrait),
        h(
          "div",
          { class: "lm-cred__songtext" },
          h("strong", null, tr("cred.character.name")),
          h("span", null, tr("cred.character.art")),
          h("span", { class: "lm-cred__terms" }, tr("cred.character.desc")),
        ),
      ),
    );

    const fonts = block(
      "font",
      tr("cred.fonts"),
      FONTS.map((f) =>
        h(
          "div",
          { class: "lm-cred__font" },
          h("div", { class: "lm-cred__fonttext" }, h("strong", { style: `font-family:"${f.name}"` }, f.name), h("span", null, `${f.use} · © ${f.by} · ${tr("cred.font.license")}`)),
          button({ label: tr("cred.font.show"), icon: "info", variant: "glass", size: "sm", onClick: () => void this.showLicense(f.name, f.file) }),
        ),
      ),
    );

    const tech = block("code", tr("cred.tech"), h("p", { class: "lm-cred__p" }, tr("cred.tech.list")), h("p", { class: "lm-cred__p lm-muted" }, tr("cred.team.list")));

    this.el.append(this.topbar("cred.title", "cred.jp"), h("main", { class: "lm-cred" }, hero, h("div", { class: "lm-cred__cols lm-scroll", "data-in": "right" }, character, music, fonts, tech)));
  }

  private async showLicense(name: string, file: string): Promise<void> {
    const pre = h("pre", { class: "lm-pre" }, tr("ui.loading"));
    openModal({ title: name, jp: tr("cred.font.license"), body: pre, cls: "lm-modal--wide", actions: [{ label: tr("ui.close"), variant: "primary", sound: "back" }] });
    try {
      const url = new URL(`fonts/licenses/${file}`, new URL(import.meta.env.BASE_URL || "./", document.baseURI)).href;
      const res = await fetch(url);
      pre.textContent = res.ok ? await res.text() : `${tr("cred.font.license")} — https://openfontlicense.org`;
    } catch {
      pre.textContent = `${tr("cred.font.license")} — https://openfontlicense.org`;
    }
  }
}

function block(ico: IconName, title: string, ...children: (HTMLElement | HTMLElement[] | null)[]): HTMLElement {
  return h("section", { class: "lm-cred__block lm-panel lm-edge" }, h("h2", { class: "lm-cred__h" }, icon(ico), title), ...children);
}
