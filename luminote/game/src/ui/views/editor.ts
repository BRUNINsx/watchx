/** Chart editor — polished placeholder until the next phase. */
import { MENU_SCENE } from "../components/colors";
import { button } from "../components/controls";
import { h } from "../components/dom";
import { icon } from "../components/icons";
import { tr } from "../strings";
import { BaseScreen } from "./base";

// mini chart illustration: [lane, row, kind]
const NOTES: [number, number, string][] = [
  [0, 1, "tap"],
  [2, 2, "alt"],
  [1, 3, "tap"],
  [3, 3, "small"],
  [3, 4, "small"],
  [0, 5, "big"],
  [2, 6, "hold"],
  [1, 8, "tap"],
];

export class EditorScreen extends BaseScreen {
  protected build(): void {
    this.ctx.renderer.setScene(MENU_SCENE, { fadeMs: 900 });
    this.ctx.renderer.setDim(0.3, 600);
    this.el.classList.add("lm-vignette");
    const grid = h(
      "div",
      { class: "lm-ed__grid", "aria-hidden": "true" },
      h("div", { class: "lm-ed__rows" }, Array.from({ length: 10 }, (_, i) => h("i", { class: i % 4 === 0 ? "is-bar" : "" }))),
      NOTES.map(([l, r, k]) => h("span", { class: `lm-ed__note lm-ed__note--${k}`, style: `--l:${l};--r:${r}` })),
      h("span", { class: "lm-ed__cursor" }),
    );
    const feats = ["edit.f1", "edit.f2", "edit.f3", "edit.f4"].map((k) => h("li", null, icon("check"), tr(k)));
    this.el.append(
      this.topbar("edit.title", "edit.jp"),
      h(
        "main",
        { class: "lm-ed" },
        h("div", { class: "lm-ed__art lm-panel lm-edge", "data-in": "left" }, grid),
        h(
          "section",
          { class: "lm-ed__info", "data-in": "right" },
          h("span", { class: "lm-ed__soon" }, icon("sparkle"), tr("edit.soon")),
          h("h2", { class: "lm-ed__title" }, tr("edit.title")),
          h("p", { class: "lm-ed__desc" }, tr("edit.desc")),
          h("ul", { class: "lm-ed__feats" }, feats),
          button({ label: tr("ui.back"), icon: "back", variant: "glass", size: "lg", sound: "back", onClick: () => this.onBack() }),
        ),
      ),
    );
  }
}
