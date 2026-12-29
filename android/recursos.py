"""O que o app do Android usa e já mora no do iPhone: os desenhos, a letra, as regras e a biblioteca inventada."""
import glob, os, re, shutil, xml.etree.ElementTree as E
AQUI = os.path.dirname(os.path.abspath(__file__)); DE = os.path.join(AQUI, "..", "Overtone", "Recursos"); PRA = os.path.join(AQUI, "app", "src", "main")
def pasta(*p): d = os.path.join(PRA, *p); os.makedirs(d, exist_ok=True); return d
def traco(a, pai):
    v = lambda k, d=None: a.get(k, pai.get(k, d)); r = []
    if v("fill", "#000") != "none": r.append('android:fillColor="#FFFFFFFF"')
    if v("fill-rule") == "evenodd": r.append('android:fillType="evenOdd"')
    if v("stroke", "none") != "none":
        r.append('android:strokeColor="#FFFFFFFF" android:strokeWidth="%s"' % v("stroke-width", "1"))
        if v("stroke-linecap"): r.append('android:strokeLineCap="%s"' % v("stroke-linecap"))
        if v("stroke-linejoin"): r.append('android:strokeLineJoin="%s"' % v("stroke-linejoin"))
    return " ".join(r)
nomes = []
# (o desenho que veio quebrado do iPhone: um monitor e um celular)
TROCA = {"devices": '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256" fill="none" stroke="#000" stroke-width="16" stroke-linecap="round" stroke-linejoin="round"><path d="M136,176H48a16,16,0,0,1-16-16V72A16,16,0,0,1,48,56H200a16,16,0,0,1,16,16V80"/><path d="M96,216h40"/><path d="M184,112h32a16,16,0,0,1,16,16v72a16,16,0,0,1-16,16H184a16,16,0,0,1-16-16V128A16,16,0,0,1,184,112Z"/></svg>'}
for p in sorted(glob.glob(os.path.join(DE, "Assets.xcassets", "*.imageset", "*.svg"))):
    n = os.path.basename(os.path.dirname(p))[:-9]; x = E.fromstring(TROCA[n]) if n in TROCA else E.parse(p).getroot(); vb = [float(v) for v in x.get("viewBox").split()]; k = 24 / vb[3]; l = []
    for c in x.iter():
        if c.tag.endswith("}path"): l.append('<path android:pathData="%s" %s/>' % (c.get("d"), traco(c.attrib, x.attrib)))
        elif c is not x and not c.tag.endswith("}title"): raise SystemExit("não sei desenhar " + c.tag + " em " + n)
    if not l: raise SystemExit("ícone vazio: " + n)
    r = "ic_" + n.replace("-", "_"); nomes.append((n, r, vb[2] / vb[3]))
    open(os.path.join(pasta("res", "drawable"), r + ".xml"), "w", encoding="utf8").write('<vector xmlns:android="http://schemas.android.com/apk/res/android" android:width="%.2fdp" android:height="24dp" android:viewportWidth="%g" android:viewportHeight="%g"><group android:translateX="%g" android:translateY="%g">%s</group></vector>' % (vb[2] * k, vb[2], vb[3], -vb[0], -vb[1], "".join(l)))
open(os.path.join(pasta("java", "app", "overtone"), "Icones.kt"), "w", encoding="utf8").write("package app.overtone\n\n/** Feito por recursos.py. */\nval ICONES: Map<String, Int> = mapOf(\n" + "".join('    "%s" to R.drawable.%s,\n' % (a, b) for a, b, _ in nomes) + ")\n")
shutil.copy(os.path.join(DE, "Geist.ttf"), os.path.join(pasta("res", "font"), "geist.ttf"))
for a in ("cerebro-en.js", "cerebro-pt.js", "demo.json", "Licencas.txt"): shutil.copy(os.path.join(DE, a), pasta("assets"))
shutil.copy(os.path.join(DE, "Assets.xcassets", "AppIcon.appiconset", "icone.png"), os.path.join(pasta("res", "drawable-nodpi"), "icone.png"))
print(len(nomes), "desenhos")
