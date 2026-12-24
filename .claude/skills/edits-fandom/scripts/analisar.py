"""Mede uma referencia: cortes, regularidade na batida, flashes, BPM e folhas de quadros.
uso: python analisar.py video.mp4 pasta_saida [fim_s]   (corte o cartao final do TikTok com fim_s)"""
import sys, subprocess, numpy as np, cv2, librosa
v, out = sys.argv[1:3]; c = cv2.VideoCapture(v); fps = c.get(5); fim = float(sys.argv[3]) if len(sys.argv) > 3 else 1e9
pg = ph = None; R = []
while True:
    ok, f = c.read()
    if not ok or len(R) / fps > fim: break
    f = cv2.resize(f, (288, 288)); g = cv2.cvtColor(f, 6); hs = cv2.cvtColor(f, 40)
    h = cv2.calcHist([hs], [0, 1, 2], None, [12, 6, 6], [0, 180, 0, 256, 0, 256]); cv2.normalize(h, h, 1, 0, 2); d = hd = k = 0
    if pg is not None:
        d = np.abs(g.astype(float) - pg).mean(); hd = 1 - cv2.compareHist(h, ph, 0); p = cv2.goodFeaturesToTrack(pg, 200, .01, 6)
        if p is not None and len(p) > 12:
            q, s, _ = cv2.calcOpticalFlowPyrLK(pg, g, p, None, winSize=(31, 31), maxLevel=4); b, _, _ = cv2.calcOpticalFlowPyrLK(g, pg, q, None, winSize=(31, 31), maxLevel=4)
            k = ((s.ravel() == 1) & (np.linalg.norm((b - p).reshape(-1, 2), axis=1) < 1)).mean()
    R.append((d, hd, k, g.mean())); pg, ph = g, h
R = np.array(R); cut = []
for i in range(1, len(R)):
    if ((R[i, 0] > 18 and R[i, 2] < .35) or (R[i, 1] > .45 and R[i, 0] > 9 and R[i, 2] < .6)) and (not cut or (i / fps - cut[-1]) > .12): cut.append(i / fps)
cut = np.array(cut); print('fps', round(fps, 2), 'cortes', np.round(cut, 2).tolist()); print('intervalos', np.round(np.diff(cut), 2).tolist())
g = sorted(((abs(np.exp(2j * np.pi * cut / p).mean()), p) for p in np.arange(.25, .8, .002)), reverse=True)[:3]
print('grade dos cortes (forca 0-1, periodo s, BPM):', [(round(float(a), 2), round(float(p), 3), round(60 / p)) for a, p in g])
print('flashes', [round(i / fps, 2) for i in range(2, len(R)) if R[i, 3] - R[i - 2, 3] > 45])
subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', v, '-ac', '1', '-ar', '22050', out + '/a.wav']); y, sr = librosa.load(out + '/a.wav', sr=22050)
print('BPM audio', librosa.beat.beat_track(y=y, sr=sr)[0], 'volume/0,5s', np.round(librosa.feature.rms(y=y, frame_length=11025, hop_length=11025)[0], 2).tolist())
for n, a in enumerate(np.arange(0, min(fim, len(R) / fps), 4)):   # 20 quadros/s: transicao so aparece assim
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-ss', str(a), '-i', v, '-t', '4', '-vf', f"fps=20,scale=190:-2,drawtext=text='%{{pts\\:flt\\:{a}}}':fontsize=15:fontcolor=yellow:box=1:boxcolor=black,tile=10x8", '-frames:v', '1', '-update', '1', f'{out}/folha{n:02d}.jpg'])
