#!/usr/bin/env python3
"""Builds index.html for the 16:9 WatchX app presentation and trims the screen recordings it uses.

One continuous canvas: every feature is a "station" laid out on a winding path, and the camera
glides from one to the next, landing on each downbeat of the music.
Music: "Bobby James" (N.E.R.D), climax section, file 162.825 s -> 209.755 s, 87 BPM.
"""
import os, math, random, subprocess, json

FPS = 30
SONG_IN = 162.825
DOWNBEATS = [162.825, 165.615, 168.365, 171.125, 173.885, 176.645, 179.405, 182.165, 184.915,
             187.685, 190.435, 193.195, 195.955, 198.715, 201.465, 204.235, 206.985, 209.755]
fr = lambda t: round(t * FPS) / FPS
B = [fr(d - SONG_IN) for d in DOWNBEATS]
DUR = B[-1]
BEAT = 60 / 87.0
LEAD, TAIL = 0.55, 0.3          # videos run a little before/after their station so the camera never sees a blank screen
RAW = '../watchx-features/assets/raw'

# kind: p portrait, p2 two portrait clips, l landscape, d two phones, m montage, end
SHOTS = [
    dict(kind='d', clips=[('sync-host', 40.45), ('sync-guest', 33.5)], eye='WATCHX', title='Seus amigos. O mesmo filme.', acc='mesmo filme.', sub='Cada um no seu celular.'),
    dict(kind='p2', clips=[('intro', 3.55), ('profiles', 0.15)], eye='01 · PERFIS', title='Um perfil pra cada um', acc='cada um', sub='Entre só com seu nome.'),
    dict(kind='p', clip='home', at=0.05, eye='02 · INÍCIO', title='Tudo num lugar só', acc='lugar só', sub='Em alta e de onde você parou.'),
    dict(kind='p', clip='explore', at=0.7, eye='03 · CINEMA', title='Filmes e séries dos seus complementos', acc='complementos', sub='Busque e filtre por gênero.', focus=(50, 52, 1.15, 2)),
    dict(kind='p', clip='details', at=1.0, eye='04 · FONTES', title='Escolha a fonte e dê o play', acc='dê o play', sub='Ordenadas por qualidade.', focus=(50, 82, 1.2, 1)),
    dict(kind='l', clip='Lplay', at=0.3, eye='05 · PLAYER', title='Player de cinema no celular', acc='cinema', sub='Velocidade, ±10 s e bloqueio.'),
    dict(kind='l', clip='Lsubs', at=0.25, eye='06 · LEGENDAS', title='Legendas e áudio do seu jeito', acc='do seu jeito', sub='Tamanho e sincronia da legenda.', focus=(50, 66, 1.25, 1)),
    dict(kind='l', clip='Lcast', at=0.0, eye='07 · TRANSMITIR', title='Manda direto pra TV', acc='pra TV', sub='Chromecast, VLC ou o link.', focus=(50, 45, 1.2, 1)),
    dict(kind='p', clip='room', at=1.6, eye='08 · SALAS', title='Crie uma sala', acc='sala', sub='Abra a sala em um toque.', focus=(50, 30, 1.3, 2)),
    dict(kind='p', clip='join', at=0.0, eye='09 · CONVITE', title='Chame a turma com um link', acc='um link', sub='O anfitrião comanda o play.', focus=(50, 12, 1.3, 2)),
    dict(kind='d', clips=[('sync-host', 16.0), ('sync-guest', 9.05)], eye='10 · SINCRONIA', title='Todo mundo no mesmo segundo', acc='mesmo segundo', sub='Play e pausa em tempo real.', hit=True),
    dict(kind='p', clip='chat', at=0.2, eye='11 · CHAT', title='Chat ao vivo durante o filme', acc='ao vivo', sub='Comente a cena sem pausar.', focus=(70, 78, 1.3, 2)),
    dict(kind='p', clip='call', at=0.3, eye='12 · CALL', title='Call de voz com a turma', acc='voz', sub='Microfone e fone na sala.', focus=(50, 40, 1.3, 1)),
    dict(kind='p', clip='poll', at=1.6, eye='13 · VOTAÇÃO', title='Votem no próximo filme', acc='próximo filme', sub='O resultado sai na hora.', focus=(50, 76, 1.35, 2)),
    dict(kind='m', bars=2, eye='14 · E TEM MAIS', title='E tem mais', acc='mais',
         parts=[('mini', 0.6, 'Mini player'), ('library', 1.2, 'Continuar assistindo'), ('settings', 1.6, 'Complementos Stremio'), ('youtube', 0.6, 'YouTube junto')]),
    dict(kind='end', hit=True),
]
assert sum(s.get('bars', 1) for s in SHOTS) == len(B) - 1


def trim(name, at, dur, out):
    if os.path.exists(out):
        return
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-ss', str(at), '-i', f'{RAW}/{name}.mp4', '-t', str(dur + 0.2),
                    '-an', '-vf', 'tpad=stop_mode=clone:stop_duration=8', '-c:v', 'libx264', '-crf', '17', '-preset', 'medium',
                    '-pix_fmt', 'yuv420p', '-r', '30', out], check=True)


def words(title, acc):
    out, pos = [], 0
    a0 = title.find(acc) if acc else -1
    for w in title.split(' '):
        i = title.find(w, pos); pos = i + len(w)
        hit = a0 >= 0 and a0 <= i < a0 + len(acc)
        inner = f'<i class="hl"></i>{w}' if hit else w
        out.append(f'<span class="wm"><span class="w{" acc" if hit else ""}">{inner}</span></span>')
    return ' '.join(out)


def video(id_, src, start, dur):
    return (f'<video id="{id_}" class="clip scr" src="{src}" muted playsinline data-start="{start:.4f}" '
            f'data-duration="{dur:.4f}" data-track-index="2"></video>')


def win(t0, t1):
    a = max(0.0, fr(t0 - LEAD))
    return a, fr(min(DUR, t1 + TAIL)) - a


def textblock(sid, s, cls=''):
    return (f'<div class="txt {cls}" id="{sid}-txt"><div class="eye" id="{sid}-eye">{s["eye"]}</div>'
            f'<div class="head" id="{sid}-head">{words(s["title"], s.get("acc"))}</div>'
            f'<div class="sub" id="{sid}-sub">{s["sub"]}</div></div>') if s.get('sub') else ''


os.makedirs('assets/shots', exist_ok=True)
html, meta = [], []
bi = 0
rnd = random.Random(11)
for i, s in enumerate(SHOTS):
    t0, t1 = B[bi], B[bi + s.get('bars', 1)]
    bi += s.get('bars', 1)
    sid, k = f's{i:02d}', s['kind']
    side = 'R' if i % 2 == 0 else 'L'          # which side the device sits on
    a, wd = win(t0, t1)
    inner = ''
    if k == 'p':
        f = f'assets/shots/{sid}.mp4'; trim(s['clip'], max(0, s['at'] - (t0 - a)), wd, f)
        inner = f'<div class="dev port {side}" id="{sid}-dev"><div class="cam"><div class="zm" id="{sid}-zm" data-layout-allow-overflow>{video(sid + "-v", f, a, wd)}</div></div></div>'
        inner += textblock(sid, s, 'L' if side == 'R' else 'R')
    elif k == 'p2':
        h = fr((t0 + t1) / 2)
        fa, fb = f'assets/shots/{sid}a.mp4', f'assets/shots/{sid}b.mp4'
        trim(s['clips'][0][0], max(0, s['clips'][0][1] - (t0 - a)), h - a + 0.4, fa)
        trim(s['clips'][1][0], s['clips'][1][1], fr(t1 + TAIL) - h, fb)
        inner = (f'<div class="dev port {side}" id="{sid}-dev"><div class="cam"><div class="zm" id="{sid}-zm" data-layout-allow-overflow>'
                 f'{video(sid + "-va", fa, a, fr(h + 0.35 - a))}{video(sid + "-vb", fb, h, fr(t1 + TAIL - h))}</div></div></div>')
        inner += textblock(sid, s, 'L' if side == 'R' else 'R')
    elif k == 'l':
        f = f'assets/shots/{sid}.mp4'; trim(s['clip'], max(0, s['at'] - (t0 - a)), wd, f)
        inner = f'<div class="dev land {side}" id="{sid}-dev"><div class="cam"><div class="zm" id="{sid}-zm" data-layout-allow-overflow>{video(sid + "-v", f, a, wd)}</div></div></div>'
        inner += textblock(sid, s, 'nar ' + ('L' if side == 'R' else 'R'))
    elif k == 'd':
        fa, fb = f'assets/shots/{sid}a.mp4', f'assets/shots/{sid}b.mp4'
        off = t0 - a
        trim(s['clips'][0][0], s['clips'][0][1] - off, wd, fa); trim(s['clips'][1][0], s['clips'][1][1] - off, wd, fb)
        inner = (f'<div class="duo {side}"><div class="dev port d1" id="{sid}-da"><div class="cam">{video(sid + "-va", fa, a, wd)}</div><div class="tag">Bruno</div></div>'
                 f'<div class="dev port d2" id="{sid}-db"><div class="cam">{video(sid + "-vb", fb, a, wd)}</div><div class="tag">Ana</div></div></div>')
        inner += textblock(sid, s, 'L' if side == 'R' else 'R')
        inner += f'<div class="syncbadge {side}" id="{sid}-badge"><span class="dot"></span>AO VIVO · SINCRONIZADO</div>'
    elif k == 'm':
        phones, labs = '', ''
        for j, (c, at, lab) in enumerate(s['parts']):
            f = f'assets/shots/{sid}{j}.mp4'; trim(c, max(0, at - (t0 - a)), wd, f)
            phones += (f'<div class="mcol" id="{sid}-c{j}"><div class="dev port mini" id="{sid}-p{j}"><div class="cam">{video(f"{sid}-v{j}", f, a, wd)}</div></div>'
                       f'<div class="mlab" id="{sid}-l{j}">{lab}</div></div>')
        inner = (f'<div class="mtop"><div class="eye" id="{sid}-eye">{s["eye"]}</div><div class="head" id="{sid}-head">{words(s["title"], s["acc"])}</div></div>'
                 f'<div class="mrow">{phones}</div>')
    elif k == 'end':
        inner = ('<div class="endcard"><img id="end-logo" src="assets/logo.svg" alt="" /><div class="end-word" id="end-word">Watch<span>X</span></div>'
                 '<div class="end-tag" id="end-tag">Assista junto. No mesmo segundo.</div>'
                 '<div class="end-cta" id="end-cta">bruninsx.github.io/watchx</div><div class="end-sub" id="end-sub">App Android e Web</div></div>')
    # station placement on the canvas: a winding path, each one slightly tilted
    X = i * 2350
    Y = round(720 * math.sin(i * 1.15))
    R = [0, -3, 2.5, -2, 3, -2.5, 2, -3, 2.5, -2, 0, 3, -2.5, 2, -1.5, 0][i]
    html.append(f'<div class="st" id="{sid}" style="left:{X}px;top:{Y}px;transform:rotate({R}deg)">{inner}</div>')
    meta.append(dict(id=sid, kind=k, t0=t0, t1=t1, X=X, Y=Y, R=R, side=side, focus=s.get('focus'),
                     parts=len(s.get('parts', [])), hit=s.get('hit', False)))

# dotted floor of the canvas + drifting sparkles (seeded)
sparks = ''.join(
    f'<i class="spk" style="left:{rnd.uniform(-1500, 37000):.0f}px;top:{rnd.uniform(-1400, 2600):.0f}px;'
    f'width:{(sz := rnd.uniform(3, 8)):.1f}px;height:{sz:.1f}px"></i>' for _ in range(220))

tpl = open('template.tpl', encoding='utf-8').read()
out = (tpl.replace('{{DUR}}', f'{DUR:.4f}').replace('{{STATIONS}}', '\n'.join(html)).replace('{{SPARKS}}', sparks)
       .replace('{{META}}', json.dumps(meta)).replace('{{BARS}}', json.dumps(B)).replace('{{BEAT}}', f'{BEAT:.6f}')
       .replace('{{SONG_IN}}', f'{SONG_IN}'))
open('index.html', 'w', encoding='utf-8').write(out)
print('stations', len(meta), 'duration', DUR)
