"""Roda os testes sem tela, em paralelo. Erro de script no log também reprova."""
import concurrent.futures as cf, os, pathlib, re, subprocess, sys, tempfile

RAIZ = pathlib.Path(__file__).resolve().parent.parent
GODOT = os.environ.get("GODOT", "godot")
LIMITE = int(os.environ.get("TEST_TIMEOUT", "170"))
RUIM = re.compile(r"^(SCRIPT ERROR|ERROR: Failed|FAIL|\s+at: GDScript)")


def godot(*args, limite):
    cmd = [GODOT, "--headless", "--path", str(RAIZ), *args]
    try:
        r = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=limite)
        return r.returncode, r.stdout.decode("utf8", "replace")
    except subprocess.TimeoutExpired as e:
        return 124, (e.stdout or b"").decode("utf8", "replace")


def testar(arq, pasta):
    cod, txt = godot("--fixed-fps", "60", "--script", f"res://tests/{arq.name}", limite=LIMITE)
    (pasta / f"{arq.stem}.log").write_text(txt)
    fim = re.search(r"^Results: (\d+) passed, (\d+) failed", txt, re.M)
    erros = [l for l in txt.splitlines() if RUIM.match(l)]
    bom = cod == 0 and fim and int(fim[1]) > 0 and not [l for l in erros if not l.startswith("  ")]
    return arq.name, bom, cod, fim[0] if fim else "sem resultado", erros


def main():
    filtro = re.compile(sys.argv[1] if len(sys.argv) > 1 else ".")
    pasta = pathlib.Path(tempfile.mkdtemp(prefix="testes_"))
    if os.environ.get("REIMPORT") or not (RAIZ / ".godot/imported").is_dir():
        godot("--import", limite=600)
    lista = [a for a in sorted((RAIZ / "tests").glob("test_*.gd")) if a.stem not in ("test_base", "test_aulas_todas") and filtro.search(str(a))]
    ruins = 0
    with cf.ThreadPoolExecutor(int(os.environ.get("JOBS", "3"))) as p:
        for nome, bom, cod, res, erros in p.map(lambda a: testar(a, pasta), lista):
            print("✓" if bom else "✗", nome, res, "" if bom else f"(saída {cod})")
            if not bom:
                ruins += 1
                print("\n".join(erros[:20]))
    print("logs:", pasta)
    sys.exit(1 if ruins or not lista else 0)


main()
