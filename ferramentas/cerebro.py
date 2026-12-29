"""Junta os módulos que cuidam dos nomes, da lista e dos mixes num arquivo só, que o app roda com o JavaScriptCore.

    python ferramentas/cerebro.py PASTA_DOS_MODULOS

Sai um arquivo por língua em Overtone/Recursos: cerebro-pt.js e cerebro-en.js."""
import json, pathlib, re, sys

aqui = pathlib.Path(__file__).resolve().parent.parent / "Overtone" / "Recursos"
de = pathlib.Path(sys.argv[1])
PONTE = 'const motor = () => Promise.reject(), pede = () => Promise.reject(), fala = (v) => M.fora.FORA[v] ?? v;\n'

GENEROS = ['K-pop', 'J-pop e anime', 'Indie', 'Shoegaze e dream pop', 'Emo e pós-hardcore', 'Rock alternativo', 'Rock clássico', 'Metal e nu metal', 'Pop', 'R&B e soul', 'Rap e trap', 'Rap geek', 'MPB e samba', 'Rock e festa do Brasil', 'Jazz e bossa', 'Chanson francesa', 'Anos dourados', 'Eletrônica e dance', 'Trilhas sonoras', 'Clássica e calma', 'Latinas', 'Outros']


def modulo(nome, texto):
    sai = []
    def importa(m): return f"const {{{m[1].replace(' as ', ': ')}}} = M[{m[2]!r}];" if m[2] != "ponte" else PONTE
    texto = re.sub(r'^import \{([^}]*)\} from "\./(\w+)\.js";$', importa, texto, flags=re.M)
    texto = re.sub(r"^export \{([^}]*)\};$", lambda m: sai.extend(x.strip() for x in m[1].split(",")) or "", texto, flags=re.M)
    def solta(m): sai.append(m[2]); return f"{m[1]} {m[2]}"
    texto = re.sub(r"^export ((?:async )?function|const|let|class) (\w+)", solta, texto, flags=re.M)
    # (um "export const" pode declarar mais de um nome, separados por vírgula)
    extra = {"mixes": ["energia", "sabe"]}.get(nome, [])
    return f"M.{nome} = (() => {{\n{texto}\nreturn {{ {', '.join(dict.fromkeys(sai + extra))} }};\n}})();\n"


for lingua, pasta in (("pt", de), ("en", de / "en")):
    le = lambda n: (pasta / f"{n}.js" if (pasta / f"{n}.js").exists() else de / f"{n}.js").read_text("utf8")
    # (da tabela de textos do PC, aqui só servem os nomes dos gêneros)
    fora = le("fora"); t = re.search(r"FORA = (\{.*?\});", fora, re.S)
    if t and len(t[1]) > 2: fora = fora.replace(t[1], json.dumps({k: v for k, v in json.loads(t[1]).items() if k in GENEROS}, ensure_ascii=False))
    dados = le("dados").replace("function monta(d, fi)", "export function monta(d, fi)")
    tudo = "// Feito por ferramentas/cerebro.py. Não edite aqui.\n(() => {\nconst M = {};\nvar localStorage = globalThis.localStorage || (globalThis.localStorage = {});\n"
    tudo += "".join(modulo(n, {"dados": dados, "fora": fora}.get(n) or le(n)) for n in ("fora", "nomes", "dados", "mixes"))
    tudo += f"const LINGUA_EN = {'true' if lingua == 'en' else 'false'};\n" + modulo("frase", pathlib.Path(__file__).with_name("frase.js").read_text("utf8"))
    tudo += (pathlib.Path(__file__).with_name("porta.js")).read_text("utf8") + "})();\n"
    (aqui / f"cerebro-{lingua}.js").write_text(tudo, "utf8", newline="\n")
    print(lingua, len(tudo))
