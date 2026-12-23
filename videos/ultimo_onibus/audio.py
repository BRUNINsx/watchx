"""Áudio procedural do teste (48 kHz estéreo). Sincronizado com os passos do motor de caminhada."""
import numpy as np, math, sys, subprocess
from scipy.signal import butter, sosfilt, fftconvolve
from scipy.io import wavfile
sys.argv = sys.argv[:1] if __name__ != '__main__' else sys.argv
import story
from core import K, clamp, sm, hash01

SR = 48000; DUR = 20.0; N = int(SR * DUR)
rng = np.random.default_rng(7)

def noise(n, r=None):
    return (r or rng).standard_normal(n)
def bp(x, lo, hi, o=2):
    return sosfilt(butter(o, [lo, hi], 'bandpass', fs=SR, output='sos'), x)
def lp(x, f, o=2):
    return sosfilt(butter(o, f, 'low', fs=SR, output='sos'), x)
def hp(x, f, o=2):
    return sosfilt(butter(o, f, 'high', fs=SR, output='sos'), x)
def tt(n): return np.arange(n) / SR
def env_ad(n, a, d):
    t = tt(n); e = np.minimum(t / max(a, 1e-4), 1.0) * np.exp(-t / d); return e

L = np.zeros(N); R_ = np.zeros(N)
def put(sig, t0, gain=1.0, pan=0.0):
    i0 = int(t0 * SR)
    if i0 >= N or i0 + len(sig) <= 0: return
    a = max(0, -i0); b = min(len(sig), N - i0)
    g_l = math.cos((pan + 1) * math.pi / 4) * gain; g_r = math.sin((pan + 1) * math.pi / 4) * gain
    L[i0 + a:i0 + b] += sig[a:b] * g_l; R_[i0 + a:i0 + b] += sig[a:b] * g_r

# ---------- chuva ----------
def rain_bed(n):
    a = bp(noise(n), 900, 7000, 2) * 0.9 + hp(noise(n), 6000, 1) * 0.25
    drops = np.zeros(n)
    k = int(n / SR * 60)
    for _ in range(k):
        i = rng.integers(0, n - 800); d = bp(noise(700), 1500, 6500) * np.exp(-tt(700) / 0.004) * rng.uniform(0.1, 0.5)
        drops[i:i + 700] += d
    return a * 0.18 + drops * 0.5
rn = rain_bed(N); rn2 = rain_bed(N)
t_ = tt(N)
rain_gain = np.array([K([(0, 0.5), (4.3, 0.5), (4.5, 0.85), (8.1, 0.85), (8.3, 0.5), (10.0, 0.55), (12.2, 0.5), (13.9, 0.08), (14.5, 0.04), (20, 0.04)])(x) for x in t_[::480]])
rain_gain = np.interp(t_, t_[::480], rain_gain)
under = np.array([K([(0, 0), (12.3, 0), (14.0, 1), (20, 1)])(x) for x in t_[::480]]); under = np.interp(t_, t_[::480], under)
rain_dry = rn * (1 - under * 0.93) * rain_gain
rain_dry_r = rn2 * (1 - under * 0.93) * rain_gain
L += rain_dry * 0.55; R_ += rain_dry_r * 0.55
mu = lp(rn, 700) * rain_gain * under * 0.5
L += mu; R_ += lp(rn2, 700) * rain_gain * under * 0.5
# chuva no abrigo (chapas): gotas mais pesadas
for _ in range(90):
    t0 = rng.uniform(0.2, 9.8); d = bp(noise(1500), 500, 3000) * np.exp(-tt(1500) / 0.012) * rng.uniform(0.05, 0.25)
    put(d, t0, 0.8, rng.uniform(-0.8, 0.8))

# ---------- zumbido do poste (acompanha o flicker) ----------
lamp_g = np.array([story.lamp_level(x) for x in t_[::240]]); lamp_g = np.interp(t_, t_[::240], lamp_g)
hum = (np.sin(2 * np.pi * 100 * t_) * 0.5 + np.sin(2 * np.pi * 200 * t_) * 0.25 + np.sin(2 * np.pi * 300 * t_) * 0.12 + bp(noise(N), 3000, 6000) * 0.05)
lamp_gate = np.where(t_ < 10.0, lamp_g, 0) * np.where(t_ < 10.0, np.clip((10.0 - t_) / 0.6, 0, 1), 0)
lamp_tone = hum * lamp_gate * 0.05 * np.clip((lamp_g > 0.3) + 0.0, 0, 1)
# crepitar elétrico quando a luz cai
for b in [1.25, 3.05, 4.9, 6.7, 8.5]:
    for k in range(5):
        put(bp(noise(900), 2000, 9000) * np.exp(-tt(900) / 0.006) * 0.12, b + k * 0.07 + rng.uniform(0, 0.02), 1.0, -0.6)
L += lamp_tone; R_ += lamp_tone * 0.8
# fluorescentes do túnel
flo = (np.sin(2 * np.pi * 120 * t_) * 0.5 + np.sin(2 * np.pi * 240 * t_) * 0.2 + bp(noise(N), 4000, 8000) * 0.04)
fl_gate = np.clip((t_ - 11.8) / 2.5, 0, 1) * 0.05 * (0.75 + 0.25 * np.array([story.lamp_level(x + 7) for x in t_[::240]]).repeat(240)[:N])
L += flo * fl_gate; R_ += flo * fl_gate * 0.9

# ---------- celular ----------
def beep(f, d=0.13, g=0.3):
    n = int(SR * d); t = tt(n)
    return np.sin(2 * np.pi * f * t) * np.minimum(t / 0.006, 1) * np.exp(-t / 0.07) * g + np.sin(2 * np.pi * f * 2 * t) * np.exp(-t / 0.04) * g * 0.2
put(beep(880), 5.05, 0.5, 0.0); put(beep(660), 5.2, 0.5, 0.0)
vib = bp(noise(int(SR * 0.45)), 100, 260) * (0.6 + 0.4 * np.sign(np.sin(2 * np.pi * 28 * tt(int(SR * 0.45))))) * env_ad(int(SR * 0.45), 0.01, 0.25)
put(vib, 5.02, 0.55, 0.0)
put(beep(520, 0.16, 0.22), 6.9, 0.4, 0.0); put(beep(380, 0.2, 0.22), 7.08, 0.4, 0.0)   # aviso de tela escurecendo

# ---------- passos ----------
def step_sig(kind='wet', pitch=1.0, rr=None):
    r = rr or rng
    n = int(SR * 0.5); t = tt(n)
    f0 = (95 if kind != 'stairs' else 120) * pitch
    thump = np.sin(2 * np.pi * (f0 * np.exp(-t * 18) + 45) * t) * np.exp(-t / 0.05) * 0.9
    body = bp(noise(n, r), 180, 1800) * np.exp(-t / 0.035) * 0.8
    click = hp(noise(n, r), 2500) * np.exp(-t / 0.012) * (0.35 if kind == 'wet' else 0.55)
    splash = bp(noise(n, r), 900, 5000) * np.exp(-t / 0.09) * (0.35 if kind == 'wet' else 0.05)
    s = thump + body + click + splash
    return s / (np.max(np.abs(s)) + 1e-6)

rooms = None
def reverb_ir(rt=2.2, n=None):
    n = n or int(SR * rt)
    t = tt(n)
    ir = noise(n, np.random.default_rng(3)) * np.exp(-t / (rt / 6.9))
    ir = lp(ir, 4200) * np.minimum(t / 0.02, 1)
    ir[0] = 0
    return ir
IR = reverb_ir(2.4)

def wet_send(sig, rt_gain=1.0):
    return fftconvolve(sig, IR)[:len(sig) + len(IR) // 2] * rt_gain

def footstep(t0, kind, level, pan, echo=False, tun=False):
    s = step_sig(kind, pitch=np.random.default_rng(int(t0 * 100)).uniform(0.9, 1.1), rr=np.random.default_rng(int(t0 * 1000)))
    put(s, t0, level, pan)
    if tun:
        w = wet_send(s, 0.5)
        put(w * 0.35, t0, level, pan * 0.5)
        if echo:   # eco com 1 s de atraso, mais abafado e largo
            e = lp(s, 1400) * 0.7
            we = wet_send(e, 0.7)
            put(e, t0 + 1.0, level * 0.55, -pan if pan else 0.5)
            put(we * 0.5, t0 + 1.0, level * 0.55, 0.0)

g1c = story._c1_gait(); g2a = story.gait_2a(); g2b = story.gait_2b()
# 1C (levanta e sai): rangido do banco + passos molhados
creak = bp(noise(int(SR * 0.4)), 300, 900) * (np.sin(2 * np.pi * 7 * tt(int(SR * 0.4))) * 0.5 + 0.5) * env_ad(int(SR * 0.4), 0.05, 0.25)
put(creak, 8.2 + 0.95, 0.25, -0.2)
put(bp(noise(int(SR * 0.25)), 600, 2500) * env_ad(int(SR * 0.25), 0.02, 0.08), 8.2 + 0.78, 0.2, 0.0)  # tecido do moletom
for (t, s, y) in g1c.falls:
    footstep(8.2 + t, 'wet', 0.55, -0.3)
# 2A: rua (molhada) + escada (concreto) e eco depois de entrar no túnel
for (t, s, y) in g2a.falls:
    kind = 'wet' if y < 1 else 'stairs'
    tun = (10.0 + t) > 12.5
    footstep(10.0 + t, kind, 0.5, -0.15, echo=tun, tun=tun)
# 2B
last2b = g2b.falls[-1][0]
for (t, s, y) in g2b.falls:
    footstep(14.0 + t, 'tunnel', 0.6, -0.1, echo=True, tun=True)
# passos extras depois da parada: continuam por mais um instante, cada vez mais perto
base = 14.0 + last2b
extras = [base + 1.5, base + 2.0, base + 2.55]
print('ultimo passo real', base, 'extras', extras)
for i, te in enumerate(extras):
    footstep(te, 'tunnel', 0.38 + 0.16 * i, 0.25 + 0.0 * i, echo=False, tun=True)

# ---------- respiração ----------
def breath(dur, g=1.0, lo=500, hi=3000):
    n = int(SR * dur); t = tt(n) / dur
    e = (np.sin(np.pi * np.clip(t, 0, 1)) ** 1.8) * (0.6 + 0.4 * t)
    return bp(noise(n), lo, hi) * e * g
def breaths(t_start, t_end, rate0, rate1, g0, g1):
    t = t_start; k = 0
    while t < t_end:
        p = (t - t_start) / (t_end - t_start)
        per = 1.0 / lerp_(rate0, rate1, p)
        gg = lerp_(g0, g1, p)
        put(breath(per * 0.42, gg), t, 1.0, 0.0)               # inspira
        put(breath(per * 0.34, gg * 0.8, 400, 2400), t + per * 0.5, 1.0, 0.0)  # expira
        t += per; k += 1
def lerp_(a, b, t): return a + (b - a) * t
breaths(4.6, 8.2, 0.34, 0.4, 0.05, 0.07)        # calmo, no close do celular
breaths(14.4, 17.4, 0.62, 0.85, 0.08, 0.12)     # caminhando
breaths(17.4, 20.0, 0.95, 1.5, 0.12, 0.26)      # medo

# ---------- coração + drone ----------
def heart(t0, g):
    n = int(SR * 0.35); t = tt(n)
    th = np.sin(2 * np.pi * 48 * t) * np.exp(-t / 0.07)
    return th * g
t = 13.2; 
while t < 20.0:
    p = (t - 13.2) / 6.8
    bpm = lerp_(66, 118, p ** 1.2); per = 60.0 / bpm
    gg = lerp_(0.12, 0.42, p)
    put(heart(t, 1.0), t, gg, 0.0); put(heart(t, 1.0) * 0.7, t + per * 0.3, gg * 0.8, 0.0)
    t += per
dr_g = np.clip((t_ - 10.0) / 7.0, 0, 1) ** 1.4
drone = (np.sin(2 * np.pi * 55 * t_ + 1.2 * np.sin(2 * np.pi * 0.11 * t_)) * 0.6 + np.sin(2 * np.pi * 82.4 * t_) * 0.3 + lp(noise(N), 200) * 0.3)
dis = np.sin(2 * np.pi * 233 * t_) * np.clip((t_ - 17.0) / 3.0, 0, 1) * 0.03 + np.sin(2 * np.pi * 247.6 * t_) * np.clip((t_ - 17.3) / 3.0, 0, 1) * 0.03
ring = np.sin(2 * np.pi * 5200 * t_) * np.clip((t_ - 19.2) / 0.4, 0, 1) * 0.004
dr = drone * dr_g * 0.10 + dis + ring
L += dr; R_ += dr * 0.95

# ---------- mix ----------
out = np.stack([L, R_], 1)
fade = np.minimum(np.minimum(t_ / 0.5, 1), np.minimum((DUR - t_) / 0.12, 1))[:, None]
out = out * fade
peak = np.max(np.abs(out)); out = out / peak * 0.84
wavfile.write('ultimo_audio.wav', SR, (out * 32767).astype(np.int16))
print('ok peak', peak)
