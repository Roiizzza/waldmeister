#!/bin/bash
# exportiert einmal, nutzt den Export für beide Spiele
R=/home/claude/waldmeister; A=$R/schub-und-zug; B=$R/plus-und-minus; GD=/home/claude/gd/Godot_v4.5.1-stable_linux.x86_64
cd $A/quelle; timeout 90 $GD --headless --import . 2>&1 | grep -E "ERROR|Error|at:" | head -${1:-12}
timeout 300 $GD --headless --export-release Web 2>&1 | grep -iE "error" | head
cp $A/{index.js,index.wasm,index.pck,index.audio.worklet.js,index.audio.position.worklet.js,peerjs.min.js,netz.js,kern.js,arbeiter.js,spiel.js} $B/ 2>/dev/null
sed -e 's/<title>[^<]*/<title>Plus \&amp; Minus/' -e 's/content="Koop[^"]*"/content="Koop-Denkspiel mit Magneten für zwei: online oder allein."/' $A/index.html > $B/index.html
sed -i -e 's/<title>[^<]*/<title>Schub \&amp; Zug/' $A/index.html
python3 - <<'P'
from PIL import Image
for i,d in enumerate(['schub-und-zug','plus-und-minus']):
    m=Image.open(f'/tmp/icon{i}.png'); R='/home/claude/waldmeister/'+d
    m.resize((256,256),Image.LANCZOS).save(R+'/index.icon.png'); a=Image.new('RGB',(180,180),'#1f2138'); q=m.resize((180,180),Image.LANCZOS); a.paste(q,(0,0),q); a.save(R+'/index.apple-touch-icon.png')
P
ls $A $B
