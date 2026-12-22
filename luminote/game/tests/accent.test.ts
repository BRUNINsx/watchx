import { describe, expect, it } from "vitest";
import { contrast, derivePalette, hexToRgb, hueBrightnessToHex, SWATCHES } from "../src/ui/components/accent";
import { sanitizeSettings } from "../src/app/settings";

describe("accent palette (fixed menu theme)", () => {
  const all = [...SWATCHES.map((s) => s.hex), "#000000", "#FFFFFF", "#808080", "#0000FF", "#FFFF00", "#FF0000", hueBrightnessToHex(250, 0), hueBrightnessToHex(90, 1)];
  it("text on the accent reaches 4.5:1 on every stop of the button gradient", () => {
    for (const hex of all) {
      const p = derivePalette(hex);
      const ink = hexToRgb(p.onAccent);
      for (const k of ["--accent", "--btn-a", "--btn-b", "--btn-c"]) {
        expect(contrast(ink, hexToRgb(p.vars[k]!)), `${hex} ${k}`).toBeGreaterThanOrEqual(4.5);
      }
    }
  });
  it("accent and body text are readable on the darkest panel", () => {
    for (const hex of all) {
      const p = derivePalette(hex);
      const panel = hexToRgb(p.vars["--panel-solid"]!);
      expect(contrast(hexToRgb(p.accent), panel), hex).toBeGreaterThanOrEqual(4.5);
      expect(contrast(hexToRgb(p.vars["--text"]!), panel), hex).toBeGreaterThanOrEqual(7);
    }
  });
  it("keeps a picked colour exactly when it is already in range", () => {
    expect(derivePalette("#FF7EB9").accent).toBe("#FF7EB9");
    expect(derivePalette("#3CF2FF").accent).toBe("#3CF2FF");
  });
});

describe("settings migration: old UI themes → accent colour", () => {
  it("maps each old theme and pins the fixed theme", () => {
    const s = sanitizeSettings({ version: 1, visuals: { uiTheme: "sakura" } });
    expect(s.visuals.accentColor).toBe("#FF7EB9");
    expect(s.visuals.uiTheme).toBe("nocturne");
    expect(sanitizeSettings({ visuals: { uiTheme: "aurora" } }).visuals.accentColor).toBe("#3EEBC0");
    expect(sanitizeSettings({}).visuals.accentColor).toBe("#3CF2FF");
  });
  it("keeps a saved accent and normalises short hex", () => {
    expect(sanitizeSettings({ visuals: { uiTheme: "sakura", accentColor: "#abc" } }).visuals.accentColor).toBe("#AABBCC");
    expect(sanitizeSettings({ visuals: { accentColor: "red" } }).visuals.accentColor).toBe("#3CF2FF");
  });
});
