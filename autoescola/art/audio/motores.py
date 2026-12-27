"""Motores por ordens. O espectro de um motor em giro constante são raias nos múltiplos
do ciclo; o peso de cada raia sai de quando cada cilindro queima. Monta-se o espectro do
laço inteiro (raias, bandas laterais da irregularidade) e uma única FFT inversa devolve
um som que fecha sem emenda. Por cima, ruído de combustão no compasso das queimas."""
from sint import *

# queima: fase de cada cilindro no ciclo (0..1); cano: comprimento do escape (m);
# abafa: Hz em que o silencioso começa a cortar; bate: batida de diesel; assobio: Hz da turbina no giro mais alto
FAMILIAS = {
    "flex": dict(giros=(900, 2200, 4600), queima=(0, .335, .665), cano=3.1, abafa=520, treme=.10, bate=.10, assobio=0),
    "quatro": dict(giros=(800, 2200, 4800), queima=(0, .25, .5, .75), cano=3.6, abafa=480, treme=.05, bate=.06, assobio=0),
    "esportivo": dict(giros=(950, 3000, 6000), queima=(0, .166, .333, .5, .667, .833), cano=2.6, abafa=1100, treme=.05, bate=.03, assobio=0),
    "diesel": dict(giros=(800, 1700, 3200), queima=(0, .25, .5, .75), cano=3.9, abafa=430, treme=.07, bate=.75, assobio=5200),
    "moto_leve": dict(giros=(1500, 4000, 7600), queima=(0,), cano=.95, abafa=900, treme=.12, bate=.14, assobio=0),
    "moto_dupla": dict(giros=(1250, 3400, 6800), queima=(0, .375), cano=1.3, abafa=850, treme=.08, bate=.07, assobio=0),
    "moto_quatro": dict(giros=(1350, 5000, 10500), queima=(0, .25, .5, .75), cano=1.1, abafa=1500, treme=.04, bate=.05, assobio=0),
    "scooter": dict(giros=(1700, 4500, 7600), queima=(0,), cano=.8, abafa=520, treme=.09, bate=.10, assobio=2900),
    "caminhao": dict(giros=(620, 1250, 2100), queima=(0, .166, .333, .5, .667, .833), cano=4.8, abafa=340, treme=.06, bate=.65, assobio=6100),
    "onibus": dict(giros=(600, 1150, 2000), queima=(0, .166, .333, .5, .667, .833), cano=5.6, abafa=250, treme=.05, bate=.28, assobio=4300),
}
ELETRICO = dict(giros=(1800, 5000, 10000))
SOM = 340.0


def compasso(t, periodo, queima, dureza):
    """Envelope que abre a cada queima: 1 no estouro, cai conforme a dureza."""
    e = np.zeros(len(t))
    for q in queima:
        e += np.exp(-dureza * ((t / periodo - q) % 1.0) * len(queima))
    return e / np.max(e)


def motor(fam, faixa, carga):
    giro = fam["giros"][faixa]
    ciclos = max(int(np.ceil(1.5 * giro / 120)), 8)
    n = int(round(ciclos * 120 / giro * SR))
    f = np.fft.rfftfreq(n, 1 / SR)
    espectro = np.zeros(len(f), complex)
    pesos = 1 + sorte.normal(0, .07, len(fam["queima"]))
    corte = fam["abafa"] * (1 + 1.6 * carga) * (1 + .35 * faixa)
    solto = fam["treme"] / (1 + 1.4 * faixa)
    for ordem in range(1, int(9000 * n / SR / ciclos)):
        hz = ordem * ciclos * SR / n
        cilindros = sum(p * np.exp(-2j * np.pi * ordem * q) for p, q in zip(pesos, fam["queima"]))
        # Pulso de escape: cheio nos graves, cai 9 a 12 dB por oitava depois do silencioso.
        pulso = 1 / (1 + (hz / corte) ** 2) ** (.95 - .2 * carga)
        # Tubo aberto na ponta reforça os múltiplos ímpares do quarto de onda.
        tubo = 1 / np.sqrt(1.25 - np.cos(4 * np.pi * hz * fam["cano"] / SOM + np.pi))
        raia = cilindros * pulso * tubo * np.exp(1j * ordem ** 1.35)
        i = ordem * ciclos
        espectro[i] += raia
        # Nenhum ciclo sai igual ao outro: a energia vaza para as raias vizinhas.
        for m in range(1, 7):
            vaza = abs(raia) * solto / m ** .7
            for lado in (-m, m):
                if 0 < i + lado < len(espectro):
                    espectro[i + lado] += vaza * (sorte.normal() + 1j * sorte.normal())
    y = np.fft.irfft(espectro, n)
    y /= np.std(y)
    y = satura(y, .8 + 2.2 * carga)
    y /= np.std(y)
    t = np.arange(n) / SR
    periodo = n / SR / ciclos
    d = n / SR
    sopro = ruido(d, [(180, -6), (700, 0), (2600, -4), (7000, -16)])[:n] * (.25 + .75 * compasso(t, periodo, fam["queima"], 3.0))
    y += sopro * (.07 + .22 * carga) * (1 + .4 * faixa)
    lasca = ruido(d, [(1100, -8), (2300, 0), (4200, -3), (7500, -20)])[:n] * compasso(t, periodo, fam["queima"], 16.0)
    y += lasca / np.std(lasca) * fam["bate"] * (.32 + .18 * carga) / (1 + .7 * faixa)
    if fam["assobio"]:
        alto = fam["assobio"] * giro / fam["giros"][2]
        i = int(round(alto * n / SR))
        y += np.sin(2 * np.pi * i * np.arange(n) / n) * .10 * carga * (.3 + .35 * faixa)
    # Peso para o que o alto-falante pequeno consegue tocar.
    return equaliza(y, [(45, -14), (110, -7), (260, 0), (900, 4), (2400, 3), (6000, -3), (11000, -14)])


def eletrico(faixa, carga):
    """Par de engrenagens e comutação do inversor, com um fio de vento de rotor."""
    n = amostras(1.6)
    giro = ELETRICO["giros"][faixa] / 60
    t = np.arange(n) / n
    y = np.zeros(n)
    for razao, peso in ((3, .5), (6, 1), (9, .45), (12, .6 * carga + .1), (23, .16)):
        if giro * razao < 7500:
            ciclos = round(giro * razao * n / SR)
            y += peso * np.sin(2 * np.pi * ciclos * t + .7 * np.sin(2 * np.pi * 5 * t) + dado(0, 6))
    return y / np.std(y) + ruido(n / SR, [(250, -4), (900, 0), (3000, -10)]) * (.18 + .2 * carga)


def gera():
    for nome, fam in FAMILIAS.items():
        for faixa in range(3):
            for tipo, carga in (("solto", .08), ("puxa", 1.0)):
                semente(f"motor{nome}{faixa}{tipo}")
                grava(f"motor_{nome}_{faixa}_{tipo}", motor(fam, faixa, carga), -20 if tipo == "puxa" else -22, True)
    for faixa in range(3):
        for tipo, carga in (("solto", .1), ("puxa", 1.0)):
            semente(f"eletrico{faixa}{tipo}")
            grava(f"motor_eletrico_{faixa}_{tipo}", eletrico(faixa, carga), -25, True)
