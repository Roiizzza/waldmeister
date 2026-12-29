"""Exportiert das Spiel mit Godot 4.5 und packt es in den Ordner darüber.
Aufruf in quelle/: python3 web/bauen.py   (braucht `godot` im PATH und die Web-Exportvorlage ohne Threads)
Engine und Daten liegen als Base64-Text vor, damit das Spiel auch dort läuft, wo .wasm nicht ausgeliefert wird."""
import base64,gzip,json,os,shutil,subprocess,tempfile
Q=os.path.dirname(os.path.dirname(os.path.abspath(__file__)));Z=os.path.dirname(Q)
with tempfile.TemporaryDirectory() as o:
    subprocess.run(['godot','--headless','--path',Q,'--import'],check=True,stdout=subprocess.DEVNULL)
    subprocess.run(['godot','--headless','--path',Q,'--export-release','Web',o+'/index.html'],check=True,stdout=subprocess.DEVNULL)
    shutil.copy(o+'/index.js',Z+'/engine.js');teile=[];summe=0
    def schreibe(name,b):
        global summe
        t=base64.b64encode(b);open(f'{Z}/{name}','wb').write(t);teile.append(name);summe+=len(t)
    schreibe('pack.txt',open(o+'/index.pck','rb').read())
    g=gzip.compress(open(o+'/index.wasm','rb').read(),9,mtime=0);k=(len(g)//9+1)*3
    for i in range(3): schreibe(f'core{i+1}.txt',g[i*k:(i+1)*k])
h=open(Q+'/web/huelle.html').read().replace('/*PARTS*/[]',json.dumps(teile)).replace('/*TOTAL*/0',str(summe));open(Z+'/index.html','w').write(h);print(teile,summe)
