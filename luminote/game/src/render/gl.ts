/**
 * Small WebGL2 helpers: program compilation (with KHR_parallel_shader_compile when
 * available), render targets and colour parsing. No allocations after setup.
 */

export const GLSL_HEADER = "#version 300 es\nprecision highp float;\nprecision highp int;\n";

/** Full-screen triangle generated from gl_VertexID (no buffers needed). */
export const FULLSCREEN_VS = `${GLSL_HEADER}
out vec2 vUv;
void main() {
  vec2 p = vec2(float((gl_VertexID << 1) & 2), float(gl_VertexID & 2));
  vUv = p;
  gl_Position = vec4(p * 2.0 - 1.0, 0.0, 1.0);
}`;

export interface GlProgram {
  name: string;
  prog: WebGLProgram | null;
  vs: WebGLShader | null;
  fs: WebGLShader | null;
  ready: boolean;
  failed: boolean;
  /** Uniform locations, filled once the program is linked. */
  u: Record<string, WebGLUniformLocation | null>;
}

export interface ParallelExt {
  COMPLETION_STATUS_KHR: number;
}

function compile(gl: WebGL2RenderingContext, type: number, src: string): WebGLShader | null {
  const sh = gl.createShader(type);
  if (!sh) return null;
  gl.shaderSource(sh, src);
  gl.compileShader(sh);
  return sh;
}

/** Starts compiling a program. Call `pollProgram` until `ready` or `failed`. */
export function createProgram(gl: WebGL2RenderingContext, name: string, vsSrc: string, fsSrc: string): GlProgram {
  const p: GlProgram = { name, prog: null, vs: null, fs: null, ready: false, failed: false, u: {} };
  p.vs = compile(gl, gl.VERTEX_SHADER, vsSrc);
  p.fs = compile(gl, gl.FRAGMENT_SHADER, fsSrc);
  const prog = gl.createProgram();
  if (!prog || !p.vs || !p.fs) {
    p.failed = true;
    return p;
  }
  gl.attachShader(prog, p.vs);
  gl.attachShader(prog, p.fs);
  gl.linkProgram(prog);
  p.prog = prog;
  return p;
}

/** Returns true when the program is usable. Non-blocking when the parallel extension exists. */
export function pollProgram(gl: WebGL2RenderingContext, p: GlProgram, ext: ParallelExt | null): boolean {
  if (p.ready) return true;
  if (p.failed || !p.prog) return false;
  if (ext && !gl.getProgramParameter(p.prog, ext.COMPLETION_STATUS_KHR)) return false;
  if (!gl.getProgramParameter(p.prog, gl.LINK_STATUS)) {
    if (!gl.isContextLost()) {
      const log =
        (p.vs && gl.getShaderInfoLog(p.vs)) + "\n" + (p.fs && gl.getShaderInfoLog(p.fs)) + "\n" + gl.getProgramInfoLog(p.prog);
      console.error(`[render] shader "${p.name}" failed:\n${log}`);
    }
    p.failed = true;
    return false;
  }
  const n = gl.getProgramParameter(p.prog, gl.ACTIVE_UNIFORMS) as number;
  for (let i = 0; i < n; i++) {
    const info = gl.getActiveUniform(p.prog, i);
    if (!info) continue;
    const key = info.name.replace(/\[0\]$/, "");
    p.u[key] = gl.getUniformLocation(p.prog, info.name);
  }
  if (p.vs) gl.deleteShader(p.vs);
  if (p.fs) gl.deleteShader(p.fs);
  p.vs = p.fs = null;
  p.ready = true;
  return true;
}

export function deleteProgram(gl: WebGL2RenderingContext, p: GlProgram | null): void {
  if (!p) return;
  if (p.prog) gl.deleteProgram(p.prog);
  if (p.vs) gl.deleteShader(p.vs);
  if (p.fs) gl.deleteShader(p.fs);
  p.prog = p.vs = p.fs = null;
  p.ready = false;
}

export interface RenderTarget {
  fbo: WebGLFramebuffer | null;
  tex: WebGLTexture | null;
  width: number;
  height: number;
}

export function createTarget(gl: WebGL2RenderingContext): RenderTarget {
  return { fbo: gl.createFramebuffer(), tex: gl.createTexture(), width: 0, height: 0 };
}

export function resizeTarget(gl: WebGL2RenderingContext, t: RenderTarget, w: number, h: number): void {
  w = Math.max(1, w | 0);
  h = Math.max(1, h | 0);
  if (t.width === w && t.height === h) return;
  t.width = w;
  t.height = h;
  gl.bindTexture(gl.TEXTURE_2D, t.tex);
  gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA8, w, h, 0, gl.RGBA, gl.UNSIGNED_BYTE, null);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
  gl.bindFramebuffer(gl.FRAMEBUFFER, t.fbo);
  gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, t.tex, 0);
  gl.bindFramebuffer(gl.FRAMEBUFFER, null);
}

export function deleteTarget(gl: WebGL2RenderingContext, t: RenderTarget): void {
  gl.deleteFramebuffer(t.fbo);
  gl.deleteTexture(t.tex);
  t.fbo = t.tex = null;
  t.width = t.height = 0;
}

/** Parse "#rgb", "#rrggbb" or "rgb(r,g,b)" into out[offset..offset+2] (0..1). */
export function parseColor(css: string | undefined, out: Float32Array, offset: number, fallback = 0xffffff): void {
  let v = fallback;
  if (css) {
    const s = css.trim();
    if (s[0] === "#") {
      let hex = s.slice(1);
      if (hex.length === 3 || hex.length === 4) hex = hex[0] + hex[0] + hex[1] + hex[1] + hex[2] + hex[2];
      const n = parseInt(hex.slice(0, 6), 16);
      if (!Number.isNaN(n)) v = n;
    } else {
      const m = /rgba?\(\s*([\d.]+)[,\s]+([\d.]+)[,\s]+([\d.]+)/i.exec(s);
      if (m) v = ((+m[1] & 255) << 16) | ((+m[2] & 255) << 8) | (+m[3] & 255);
    }
  }
  out[offset] = ((v >> 16) & 255) / 255;
  out[offset + 1] = ((v >> 8) & 255) / 255;
  out[offset + 2] = (v & 255) / 255;
}
