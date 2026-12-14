#!/usr/bin/env python3
"""Builds index.html (static HyperFrames composition) and trims the screen recordings it uses.

Music: "Bobby James" (N.E.R.D), climax section, file 162.825 s -> 209.755 s, 87 BPM.
Every shot starts on a measured downbeat of that section.
"""
import os, random, subprocess, json

FPS = 30
SONG_IN = 162.825
DOWNBEATS = [162.825, 165.615, 168.365, 171.125, 173.885, 176.645, 179.405, 182.165, 184.915,
             187.685, 190.435, 193.195, 195.955, 198.715, 201.465, 204.235, 206.985, 209.755]
fr = lambda t: round(t * FPS) / FPS
B = [fr(d - SONG_IN) for d in DOWNBEATS]          # bar starts in film time
DUR = B[-1]
BEAT = 60 / 87.0

RAW = 'assets/raw'   # full recordings (kept out of the render)

# kind: p = portrait phone, l = landscape phone, d = two phones, m = montage, logo, end
# clip, media in-point, title, accent word, eyebrow, focus (x%, y%, scale, beat)
SHOTS = [
    dict(kind='d', clips=[('sync-host', 40.45), ('sync-guest', 33.5)], title='Seus amigos. O mesmo filme.', acc='mesmo filme.', eye='WATCHX', tr='cut'),
    dict(kind='p2', clips=[('intro', 3.55), ('profiles', 0.15)], title='Um perfil pra cada um', acc='cada um', eye='01 · PERFIS', tr='whip'),
    dict(kind='p', clip='home', at=0.05, title='Tudo num lugar só', acc='lugar só', eye='02 · INÍCIO', tr='zoom'),
    dict(kind='p', clip='explore', at=0.7, title='Filmes e séries dos seus complementos', acc='complementos', eye='03 · CINEMA', tr='glitch', focus=(50, 52, 1.18, 2)),
    dict(kind='p', clip='details', at=1.0, title='Escolha a fonte e dê o play', acc='dê o play', eye='04 · FONTES', tr='whipv', focus=(50, 82, 1.2, 1)),
    dict(kind='l', clip='Lplay', at=0.3, title='Player de cinema no celular', acc='cinema', eye='05 · PLAYER', tr='rotate'),
    dict(kind='l', clip='Lsubs', at=0.25, title='Legendas e áudio do seu jeito', acc='do seu jeito', eye='06 · LEGENDAS', tr='flash', focus=(50, 66, 1.3, 1)),
    dict(kind='l', clip='Lcast', at=0.0, title='Manda direto pra TV', acc='pra TV', eye='07 · TRANSMITIR', tr='whip', focus=(50, 45, 1.25, 1)),
    dict(kind='p', clip='room', at=1.6, title='Crie uma sala', acc='sala', eye='08 · SALAS', tr='unrotate', focus=(50, 30, 1.35, 2)),
    dict(kind='p', clip='join', at=0.0, title='Chame a turma com um link', acc='um link', eye='09 · CONVITE', tr='zoom', focus=(50, 12, 1.3, 1)),
    dict(kind='d', clips=[('sync-host', 16.0), ('sync-guest', 9.05)], title='Todo mundo no mesmo segundo', acc='mesmo segundo', eye='10 · SINCRONIA', tr='flash'),
    dict(kind='p', clip='chat', at=0.2, title='Chat ao vivo durante o filme', acc='ao vivo', eye='11 · CHAT', tr='glitch', focus=(70, 78, 1.3, 2)),
    dict(kind='p', clip='call', at=0.3, title='Call de voz com a turma', acc='voz', eye='12 · CALL', tr='whipv', focus=(50, 40, 1.35, 1)),
    dict(kind='p', clip='poll', at=1.6, title='Votem no próximo filme', acc='próximo filme', eye='13 · VOTAÇÃO', tr='zoom', focus=(50, 76, 1.45, 2)),
    dict(kind='m', bars=2, parts=[('mini', 0.6, 'Mini player'), ('library', 1.2, 'Continuar assistindo'),
                          ('settings', 1.6, 'Complementos Stremio'), ('youtube', 0.6, 'YouTube junto')], eye='14 · E MAIS', tr='whip'),
    dict(kind='end', tr='flash'),
]
assert sum(s.get('bars', 1) for s in SHOTS) == len(B) - 1


def trim(name, at, dur, out):
    if os.path.exists(out):
        return
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-ss', str(at), '-i', f'{RAW}/{name}.mp4', '-t', str(dur + 0.4),
                    '-an', '-vf', 'tpad=stop_mode=clone:stop_duration=1', '-c:v', 'libx264', '-crf', '17', '-preset', 'medium', '-pix_fmt', 'yuv420p', '-r', '30', out], check=True)


def words(title, acc):
    out = []
    a0 = title.find(acc) if acc else -1
    pos = 0
    for w in title.split(' '):
        i = title.find(w, pos); pos = i + len(w)
        hit = a0 >= 0 and a0 <= i < a0 + len(acc)
        out.append(f'<span class="w{" acc" if hit else ""}">{w}</span>')
    return ' '.join(out)


def zm(sid, body):
    return f'<div class="zm" id="{sid}-zm" data-layout-allow-overflow>{body}</div>'


def video(id_, src, start, dur, cls='scr'):
    return (f'<video id="{id_}" class="clip {cls}" src="{src}" muted playsinline data-start="{start:.4f}" '
            f'data-duration="{dur:.4f}" data-track-index="2"></video>')


os.makedirs('assets/shots', exist_ok=True)
html_shots, meta = [], []
bi = 0
for i, s in enumerate(SHOTS):
    t0, t1 = B[bi], B[bi + s.get('bars', 1)]
    bi += s.get('bars', 1)
    d = round(t1 - t0, 4)
    sid = f's{i:02d}'
    k = s['kind']
    inner = ''
    if k in ('p', 'logo'):
        f = f'assets/shots/{sid}.mp4'; trim(s['clip'], s['at'], d, f)
        inner = f'<div class="dev port" id="{sid}-dev"><div class="cam" id="{sid}-cam">{zm(sid, video(sid + "-v", f, t0, d))}</div></div>'
    elif k == 'p2':
        h = fr(d / 2)
        fa, fb = f'assets/shots/{sid}a.mp4', f'assets/shots/{sid}b.mp4'
        trim(s['clips'][0][0], s['clips'][0][1], h, fa); trim(s['clips'][1][0], s['clips'][1][1], d - h, fb)
        inner = (f'<div class="dev port" id="{sid}-dev"><div class="cam" id="{sid}-cam">' + zm(sid, video(sid + "-va", fa, t0, h) + video(sid + "-vb", fb, fr(t0 + h), fr(t1 - fr(t0 + h)))) + '</div></div>')
    elif k == 'l':
        f = f'assets/shots/{sid}.mp4'; trim(s['clip'], s['at'], d, f)
        inner = f'<div class="dev land" id="{sid}-dev"><div class="cam" id="{sid}-cam">{zm(sid, video(sid + "-v", f, t0, d))}</div></div>'
    elif k == 'd':
        fa, fb = f'assets/shots/{sid}a.mp4', f'assets/shots/{sid}b.mp4'
        trim(s['clips'][0][0], s['clips'][0][1], d, fa); trim(s['clips'][1][0], s['clips'][1][1], d, fb)
        inner = (f'<div class="dev duo a" id="{sid}-deva"><div class="cam">{video(sid + "-va", fa, t0, d)}</div><div class="tag">Bruno</div></div>'
                 f'<div class="dev duo b" id="{sid}-devb"><div class="cam">{video(sid + "-vb", fb, t0, d)}</div><div class="tag">Ana</div></div>'
                 f'<div class="syncbadge" id="{sid}-badge"><span class="dot"></span>AO VIVO · SINCRONIZADO</div>')
    elif k == 'm':
        n = len(s['parts']); q = d / n
        vids, labels = '', ''
        for j, (c, at, lab) in enumerate(s['parts']):
            f = f'assets/shots/{sid}{j}.mp4'; trim(c, at, q + 0.35, f)
            a = fr(t0 + j * q)
            e = fr(t0 + (j + 1) * q + 0.35) if j < n - 1 else t1   # overlap: the next part slides in over this one
            vids += video(f'{sid}-v{j}', f, a, fr(e - a))
            labels += f'<div class="mlab" id="{sid}-l{j}">{lab}</div>'
        inner = f'<div class="dev port" id="{sid}-dev"><div class="cam" id="{sid}-cam">{zm(sid, vids)}</div></div><div class="mlabs">{labels}</div>'
    elif k == 'end':
        inner = ('<div class="endcard"><div class="end-eye" id="end-eye">SUA TURMA · O MESMO PLAY</div>'
                 '<img id="end-logo" src="assets/logo.svg" alt="" /><div class="end-word" id="end-word">Watch<span>X</span></div>'
                 '<div class="end-tag" id="end-tag">Assista junto. No mesmo segundo.</div>'
                 '<div class="end-cta" id="end-cta">bruninsx.github.io/watchx</div><div class="end-sub" id="end-sub">App Android e Web</div></div>')
    title = ''
    if s.get('title'):
        title = (f'<div class="ttl" id="{sid}-ttl"><div class="eye" id="{sid}-eye">{s["eye"]}</div>'
                 f'<div class="head" id="{sid}-head">{words(s["title"], s.get("acc"))}</div></div>')
    elif k == 'm':
        title = f'<div class="ttl" id="{sid}-ttl"><div class="eye" id="{sid}-eye">{s["eye"]}</div></div>'
    html_shots.append(f'<div id="{sid}" class="shot">'
                      f'<div class="shot-in" id="{sid}-in">{inner}{title}</div></div>')
    meta.append(dict(id=sid, kind=k, t0=t0, t1=t1, tr=s['tr'], focus=s.get('focus'), parts=len(s.get('parts', []))))

# seeded sparkles
rnd = random.Random(7)
sparks = ''.join(
    f'<i class="spk" style="left:{rnd.uniform(0, 1080):.0f}px;top:{rnd.uniform(0, 1920):.0f}px;width:{(sz := rnd.uniform(3, 9)):.1f}px;height:{sz:.1f}px"></i>'
    for _ in range(46))

tpl = open('template.tpl', encoding='utf-8').read()
out = (tpl.replace('{{DUR}}', f'{DUR:.4f}').replace('{{SHOTS}}', '\n'.join(html_shots)).replace('{{SPARKS}}', sparks)
       .replace('{{META}}', json.dumps(meta)).replace('{{BARS}}', json.dumps(B)).replace('{{BEAT}}', f'{BEAT:.6f}')
       .replace('{{SONG_IN}}', f'{SONG_IN}'))
open('index.html', 'w', encoding='utf-8').write(out)
print('bars', B, 'duration', DUR)
