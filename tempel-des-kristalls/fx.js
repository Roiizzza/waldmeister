/* Visuelle FX, 2.5D-Kachel-Renderer, 10 Kapitel-Bosse & Wetter-Layer für Tempel des Kristalls */
(function (G) {
  const COL = { 1: '#4aa3ff', 2: '#ff5c5c', 3: '#4ade80', 4: '#fbbf24' };

  function drawCbShape(c, kind, cx, cy, r, fill, stroke) {
    c.save();
    c.fillStyle = fill;
    c.strokeStyle = stroke || '#0b1024';
    c.lineWidth = 1.4;
    c.beginPath();
    if (kind === 'circle') {
      c.arc(cx, cy, r, 0, Math.PI * 2);
    } else if (kind === 'tri') {
      c.moveTo(cx, cy - r);
      c.lineTo(cx + r, cy + r * 0.85);
      c.lineTo(cx - r, cy + r * 0.85);
      c.closePath();
    } else if (kind === 'diamond') {
      c.moveTo(cx, cy - r);
      c.lineTo(cx + r, cy);
      c.lineTo(cx, cy + r);
      c.lineTo(cx - r, cy);
      c.closePath();
    } else {
      c.rect(cx - r * 0.85, cy - r * 0.85, r * 1.7, r * 1.7);
    }
    c.fill();
    if (stroke) c.stroke();
    c.restore();
  }

  function isWallLike(ch) {
    return ch === '#' || ch === 'F' || ch === 'X';
  }

  function drawFloorTile25D(c, px, py, x, y, TS, theme, hasWallNorth) {
    c.fillStyle = ((x + y) & 1) ? theme.flA : theme.flB;
    c.fillRect(px, py, TS, TS);

    // Dezente Steinfugen & Bevel
    c.fillStyle = 'rgba(255,255,255,0.045)';
    c.fillRect(px, py, TS, 1);
    c.fillRect(px, py, 1, TS);
    c.fillStyle = 'rgba(0,0,0,0.16)';
    c.fillRect(px, py + TS - 1, TS, 1);
    c.fillRect(px + TS - 1, py, 1, TS);

    // Subtile deterministische Steintextur
    const h = ((x * 73 + y * 37) % 17);
    if (h < 4) {
      c.fillStyle = 'rgba(255,255,255,0.035)';
      c.fillRect(px + 6 + h * 4, py + 9 + h * 3, 5, 2);
    } else if (h > 13) {
      c.fillStyle = 'rgba(0,0,0,0.09)';
      c.fillRect(px + 5 + (h - 13) * 5, py + 18, 4, 2);
    }

    // 2.5D-Schlagschatten von nördlicher Wand
    if (hasWallNorth) {
      const sg = c.createLinearGradient(px, py, px, py + 11);
      sg.addColorStop(0, 'rgba(4, 6, 18, 0.48)');
      sg.addColorStop(1, 'rgba(4, 6, 18, 0)');
      c.fillStyle = sg;
      c.fillRect(px, py, TS, 11);
    }
  }

  function drawWallTile25D(c, px, py, x, y, TS, theme, hasFloorSouth) {
    c.fillStyle = theme.wall;
    c.fillRect(px, py, TS, TS);

    // 2.5D obere Wandfläche & Mauerwerk
    c.fillStyle = theme.mortar;
    c.fillRect(px + 2, py + 2, TS - 4, TS - 4);

    // Helle 3D-Oberkante
    c.fillStyle = theme.cap;
    c.fillRect(px + 2, py + 2, TS - 4, 5);
    c.fillStyle = 'rgba(255,255,255,0.22)';
    c.fillRect(px + 2, py + 2, TS - 4, 1.5);

    // Mauerfugen
    c.fillStyle = 'rgba(0,0,0,0.34)';
    c.fillRect(px + 2, py + 15, TS - 4, 2);
    const sx = ((x + y) & 1) ? 14 : 20;
    c.fillRect(px + sx, py + 7, 2, 8);
    c.fillRect(px + (TS - sx), py + 17, 2, 11);

    // 2.5D-Wandfront unten, wenn darunter begehbarer Boden ist
    if (hasFloorSouth) {
      c.fillStyle = 'rgba(0,0,0,0.42)';
      c.fillRect(px, py + TS - 5, TS, 5);
      c.fillStyle = 'rgba(255,255,255,0.08)';
      c.fillRect(px + 2, py + TS - 6, TS - 4, 1);
    }
  }

  /* Statische Raumschicht einmalig in Offscreen-Canvas vorrendern (60 FPS + Akku-Schonung) */
  function renderStaticRoom(c, r, TS, theme, colorblind, L) {
    const H = L.H, W = L.W;
    for (let y = 0; y < H; y++) {
      for (let x = 0; x < W; x++) {
        const t = r.tiles[y][x];
        const px = x * TS, py = y * TS;
        const northWall = y > 0 && isWallLike(r.tiles[y - 1][x]);
        const southFloor = y < H - 1 && !isWallLike(r.tiles[y + 1][x]);

        drawFloorTile25D(c, px, py, x, y, TS, theme, northWall);

        if (t === '#' || t === 'F') {
          drawWallTile25D(c, px, py, x, y, TS, theme, southFloor);
        } else if (t === 'I') {
          // 2.5D Eisfläche mit frostigem Glanz
          const ig = c.createLinearGradient(px, py, px + TS, py + TS);
          ig.addColorStop(0, '#b5f0ff');
          ig.addColorStop(1, '#7fd6f4');
          c.fillStyle = ig;
          c.fillRect(px + 1, py + 1, TS - 2, TS - 2);
          c.fillStyle = 'rgba(255,255,255,0.48)';
          c.fillRect(px + 2, py + 2, TS - 4, 3);
          c.strokeStyle = 'rgba(255,255,255,0.65)';
          c.lineWidth = 1.5;
          c.beginPath();
          c.moveTo(px + 6, py + 23); c.lineTo(px + 17, py + 11);
          c.moveTo(px + 16, py + 25); c.lineTo(px + 24, py + 17);
          c.stroke();
          if (northWall) {
            c.fillStyle = 'rgba(10, 28, 56, 0.25)';
            c.fillRect(px + 1, py + 1, TS - 2, 6);
          }
        } else if (t === '~') {
          // Wasser-Tiefe (animierte Wellen folgen dynamisch)
          c.fillStyle = '#154e8a';
          c.fillRect(px, py, TS, TS);
          if (y > 0 && r.tiles[y - 1][x] !== '~') {
            c.fillStyle = 'rgba(5, 14, 32, 0.45)';
            c.fillRect(px, py, TS, 5);
          }
        } else if (t === '=') {
          // Steinbrücke mit 2.5D-Kante
          c.fillStyle = 'rgba(6, 16, 34, 0.45)';
          c.fillRect(px + 1, py + TS - 3, TS - 2, 3);
          c.fillStyle = '#7e6a54';
          c.fillRect(px + 1, py + 1, TS - 2, TS - 3);
          c.fillStyle = '#a89074';
          c.fillRect(px + 3, py + 3, TS - 6, 4);
          c.strokeStyle = '#473a2d';
          c.lineWidth = 1.5;
          c.strokeRect(px + 2, py + 2, TS - 4, TS - 5);
        } else if (t === 'G') {
          if (r.open) {
            c.fillStyle = 'rgba(74,222,128,0.18)';
            c.fillRect(px + 2, py + 2, TS - 4, TS - 4);
            c.strokeStyle = 'rgba(74,222,128,0.45)';
            c.lineWidth = 1.2;
            c.strokeRect(px + 3, py + 3, TS - 6, TS - 6);
          } else {
            c.fillStyle = '#171933';
            c.fillRect(px, py, TS, TS);
            c.fillStyle = '#9aa8d9';
            for (let i = 4; i < TS; i += 7) c.fillRect(px + i, py + 2, 3, TS - 4);
            c.fillStyle = '#f6c453';
            c.fillRect(px + 2, py + 13, TS - 4, 5);
            c.fillStyle = 'rgba(255,255,255,0.4)';
            c.fillRect(px + 2, py + 13, TS - 4, 1.5);
          }
        } else if (t === 'D') {
          c.fillStyle = '#6c3e20';
          c.fillRect(px + 1, py + 1, TS - 2, TS - 2);
          c.fillStyle = '#8b512a';
          c.fillRect(px + 3, py + 3, TS - 6, 6);
          c.strokeStyle = '#d9a441';
          c.lineWidth = 2;
          c.strokeRect(px + 3, py + 3, TS - 6, TS - 6);
          c.fillStyle = '#f6c453';
          c.beginPath(); c.arc(px + 16, py + 13, 3.8, 0, Math.PI * 2); c.fill();
          c.fillRect(px + 14.2, py + 15, 3.6, 8);
        } else if (t === 'm') {
          c.fillStyle = 'rgba(0,0,0,0.34)';
          c.fillRect(px + 6, py + 6, TS - 10, TS - 6);
          c.fillStyle = '#5c668f';
          c.fillRect(px + 5, py + 3, TS - 10, TS - 6);
          c.fillStyle = '#9aa7d8';
          c.fillRect(px + 6, py + 4, TS - 12, 3);
          c.fillStyle = '#e0e7ff';
          c.fillRect(px + 9, py + 11, 14, 2);
          c.fillRect(px + 9, py + 16, 11, 2);
          c.fillRect(px + 9, py + 21, 13, 2);
        } else if (t === 'x') {
          c.fillStyle = '#59546e';
          c.fillRect(px + 1, py + 1, TS - 2, TS - 2);
          c.strokeStyle = '#181424';
          c.lineWidth = 1.8;
          c.beginPath();
          c.moveTo(px + 5, py + 7); c.lineTo(px + 16, py + 15); c.lineTo(px + 27, py + 11);
          c.moveTo(px + 16, py + 15); c.lineTo(px + 12, py + 27);
          c.stroke();
        } else if (t === 'o') {
          c.fillStyle = '#04050c';
          c.fillRect(px, py, TS, TS);
          c.strokeStyle = '#23284a';
          c.lineWidth = 1;
          c.strokeRect(px + 0.5, py + 0.5, TS - 1, TS - 1);
          c.fillStyle = 'rgba(10,14,34,0.6)';
          c.fillRect(px + 1, py + 1, TS - 2, 4);
        } else if (t === 'r' || t === 'b') {
          const solid = (t === 'r' && r.toggle === 0) || (t === 'b' && r.toggle === 1);
          const col = t === 'r' ? '#ff5c5c' : '#4aa3ff';
          const shape = t === 'r' ? 'tri' : 'circle';
          if (solid) {
            c.fillStyle = 'rgba(0,0,0,0.35)';
            c.fillRect(px + 4, py + 6, TS - 6, TS - 6);
            c.fillStyle = col;
            c.fillRect(px + 3, py + 3, TS - 6, TS - 6);
            c.fillStyle = 'rgba(255,255,255,0.32)';
            c.fillRect(px + 5, py + 5, TS - 10, 4);
            c.strokeStyle = '#0b1024';
            c.lineWidth = 2;
            c.strokeRect(px + 3, py + 3, TS - 6, TS - 6);
            if (colorblind) drawCbShape(c, shape, px + 16, py + 17, 5.2, '#ffffff', '#0b1024');
          } else {
            c.strokeStyle = col;
            c.lineWidth = 2;
            c.setLineDash([4, 3]);
            c.strokeRect(px + 5, py + 5, TS - 10, TS - 10);
            c.setLineDash([]);
            if (colorblind) drawCbShape(c, shape, px + 16, py + 16, 4.2, 'rgba(255,255,255,0.35)', col);
          }
        } else if (t === 't') {
          c.fillStyle = '#262d52';
          c.fillRect(px + 4, py + 4, TS - 8, TS - 8);
          c.fillStyle = r.toggle ? '#ff5c5c' : '#4aa3ff';
          c.beginPath();
          c.moveTo(px + 16, py + 6); c.lineTo(px + 25, py + 16);
          c.lineTo(px + 16, py + 26); c.lineTo(px + 7, py + 16);
          c.closePath();
          c.fill();
          c.strokeStyle = '#ffffff';
          c.lineWidth = 1.5;
          c.stroke();
          if (colorblind) drawCbShape(c, r.toggle ? 'tri' : 'circle', px + 16, py + 16, 3.6, '#ffffff', '#0b1024');
        } else if (t === '/' || t === '\\') {
          c.fillStyle = 'rgba(0,0,0,0.32)';
          c.beginPath(); c.arc(px + 16, py + 18, 12, 0, Math.PI * 2); c.fill();
          c.fillStyle = '#2c345c';
          c.beginPath(); c.arc(px + 16, py + 16, 12, 0, Math.PI * 2); c.fill();
          c.strokeStyle = '#6070b0'; c.lineWidth = 1.5; c.stroke();
          c.lineCap = 'round';
          c.strokeStyle = '#94a3b8'; c.lineWidth = 6;
          c.beginPath();
          if (t === '/') { c.moveTo(px + 8, py + 24); c.lineTo(px + 24, py + 8); }
          else { c.moveTo(px + 8, py + 8); c.lineTo(px + 24, py + 24); }
          c.stroke();
          c.strokeStyle = '#e0f2fe'; c.lineWidth = 3; c.stroke();
          c.strokeStyle = '#ffffff'; c.lineWidth = 1.2; c.stroke();
        } else if ('1234'.includes(t)) {
          const n = +t, done = r.order && r.order.slice(0, r.seq).includes(n);
          c.fillStyle = '#1b2042';
          c.fillRect(px + 3, py + 3, TS - 6, TS - 6);
          c.fillStyle = COL[n];
          c.beginPath(); c.arc(px + 16, py + 16, done ? 11 : 9.2, 0, Math.PI * 2); c.fill();
          c.strokeStyle = done ? '#fff' : '#0d1024'; c.lineWidth = 2; c.stroke();
          c.fillStyle = '#0d1024';
          c.font = 'bold 12px system-ui, sans-serif';
          c.textAlign = 'center'; c.textBaseline = 'middle';
          c.fillText(String(n), px + 16, py + 16.5);
          if (colorblind) {
            const sym = ['', 'circle', 'tri', 'diamond', 'sq'][n];
            drawCbShape(c, sym, px + 26, py + 6.5, 3.2, '#ffffff', '#0b1024');
          }
        }
      }
    }
  }

  /* Teleporter mit unterscheidbaren Formen für alle 3 Paare (p = Kreis, q = Raute, u = Dreieck) */
  function drawTeleporter(c, px, py, ch, now, colorblind) {
    const col = ch === 'p' ? '#38bdf8' : ch === 'q' ? '#c084fc' : '#fbbf24';
    const pulse = 0.65 + 0.35 * Math.sin(now / 260);
    const g = c.createRadialGradient(px + 16, py + 16, 2, px + 16, py + 16, 14);
    g.addColorStop(0, col);
    g.addColorStop(1, 'rgba(0,0,0,0)');
    c.save();
    c.globalAlpha = 0.45 * pulse;
    c.fillStyle = g;
    c.beginPath(); c.arc(px + 16, py + 16, 14, 0, Math.PI * 2); c.fill();
    c.restore();

    c.strokeStyle = col;
    c.lineWidth = colorblind ? 2.4 : 2;
    c.beginPath(); c.arc(px + 16, py + 16, 10.5, 0, Math.PI * 2); c.stroke();

    c.save();
    c.translate(px + 16, py + 16);
    c.rotate((ch === 'p' ? 1 : ch === 'q' ? -1 : 0.7) * now / 650);
    c.strokeStyle = '#ffffff';
    c.lineWidth = 1.6;
    c.beginPath();
    if (ch === 'p') {
      c.arc(0, 0, 5.2, 0, Math.PI * 2);
    } else if (ch === 'q') {
      c.moveTo(0, -6.2); c.lineTo(6.2, 0); c.lineTo(0, 6.2); c.lineTo(-6.2, 0); c.closePath();
    } else {
      c.moveTo(0, -6.2); c.lineTo(6, 4.8); c.lineTo(-6, 4.8); c.closePath();
    }
    c.stroke();
    c.restore();
  }

  /* 10 individuelle Kapitel-Boss-Silhouetten */
  function drawBossUnique(c, boss, chapter, now, TS) {
    if (!boss || !boss.active || boss.defeated) return;

    // Gefahren- & Einschlagszonen
    if (boss.attackZones && boss.attackZones.length) {
      const isStrike = boss.attackPhase === 'strike';
      const blink = 0.45 + 0.4 * Math.sin(now / 70);
      boss.attackZones.forEach(z => {
        const zx = z.x * TS, zy = z.y * TS;
        c.fillStyle = isStrike ? 'rgba(248, 113, 113, 0.8)' : ('rgba(251, 146, 60,' + (0.24 + 0.22 * blink) + ')');
        c.fillRect(zx + 2, zy + 2, TS - 4, TS - 4);
        c.strokeStyle = isStrike ? '#fef08a' : '#fb923c';
        c.lineWidth = isStrike ? 2.5 : 1.5;
        c.strokeRect(zx + 3, zy + 3, TS - 6, TS - 6);
        if (!isStrike) {
          c.strokeStyle = 'rgba(254, 240, 138, 0.5)';
          c.lineWidth = 1.2;
          c.beginPath();
          c.moveTo(zx + 6, zy + 6); c.lineTo(zx + TS - 6, zy + TS - 6);
          c.moveTo(zx + TS - 6, zy + 6); c.lineTo(zx + 6, zy + TS - 6);
          c.stroke();
        }
      });
    }

    const bx = boss.x * TS + 16;
    const by = boss.y * TS + 16 + Math.sin(now / 200) * 2.2;
    const col = boss.color || '#67e8f9';
    const bodyCol = boss.shield ? col : '#fbbf24';
    const ch = chapter || 1;

    // Weicher 2.5D-Bodenschatten
    c.fillStyle = 'rgba(0,0,0,0.48)';
    c.beginPath(); c.ellipse(bx, boss.y * TS + 29, 14, 5.2, 0, 0, Math.PI * 2); c.fill();

    // Schild- oder Verwundbarkeits-Aura
    if (boss.shield) {
      const g = c.createRadialGradient(bx, by, 6, bx, by, 22);
      g.addColorStop(0, 'rgba(103, 232, 249, 0.14)');
      g.addColorStop(0.75, 'rgba(56, 189, 248, 0.42)');
      g.addColorStop(1, 'rgba(56, 189, 248, 0)');
      c.fillStyle = g;
      c.beginPath(); c.arc(bx, by, 22, 0, Math.PI * 2); c.fill();
      c.strokeStyle = col; c.lineWidth = 2;
      c.beginPath(); c.arc(bx, by, 16, 0, Math.PI * 2); c.stroke();
    } else {
      c.strokeStyle = '#fde047'; c.lineWidth = 2.4;
      c.beginPath(); c.arc(bx, by, 16.5 + Math.sin(now / 80) * 1.8, 0, Math.PI * 2); c.stroke();
    }

    c.save();
    c.translate(bx, by);
    c.fillStyle = bodyCol;
    c.strokeStyle = '#ffffff';
    c.lineWidth = 1.4;

    if (ch === 1) {
      // Kap. 1: Frost-Golem mit gezackten Eisschultern
      c.beginPath();
      c.moveTo(0, -14); c.lineTo(6, -10); c.lineTo(14, -12); c.lineTo(13, 3);
      c.lineTo(9, 12); c.lineTo(-9, 12); c.lineTo(-13, 3); c.lineTo(-14, -12); c.lineTo(-6, -10);
      c.closePath(); c.fill(); c.stroke();
    } else if (ch === 2) {
      // Kap. 2: Spiegel-Konstrukt mit schwebenden Prismen
      c.beginPath();
      c.moveTo(0, -15); c.lineTo(12, 0); c.lineTo(0, 14); c.lineTo(-12, 0);
      c.closePath(); c.fill(); c.stroke();
      const ang = now / 500;
      c.fillStyle = '#e0f2fe';
      c.fillRect(Math.cos(ang) * 15 - 2.5, Math.sin(ang) * 11 - 2.5, 5, 5);
      c.fillRect(Math.cos(ang + Math.PI) * 15 - 2.5, Math.sin(ang + Math.PI) * 11 - 2.5, 5, 5);
    } else if (ch === 3) {
      // Kap. 3: Flut-Wächter mit Wellen-Krone
      c.beginPath();
      c.arc(0, 1, 11.5, 0, Math.PI * 2); c.fill(); c.stroke();
      c.beginPath();
      c.moveTo(-10, -7); c.lineTo(-6, -15); c.lineTo(0, -9); c.lineTo(6, -15); c.lineTo(10, -7);
      c.closePath(); c.fill(); c.stroke();
    } else if (ch === 4) {
      // Kap. 4: Runen-Sphinx mit 4 Element-Kugeln
      c.beginPath();
      c.moveTo(-10, -11); c.lineTo(10, -11); c.lineTo(13, 4); c.lineTo(8, 12); c.lineTo(-8, 12); c.lineTo(-13, 4);
      c.closePath(); c.fill(); c.stroke();
      for (let i = 0; i < 4; i++) {
        const a = now / 550 + i * Math.PI / 2;
        c.fillStyle = COL[i + 1];
        c.beginPath(); c.arc(Math.cos(a) * 15, Math.sin(a) * 12, 2.7, 0, Math.PI * 2); c.fill();
      }
    } else if (ch === 5) {
      // Kap. 5: Wind-Djinn mit Wirbel-Schweif
      c.beginPath();
      c.moveTo(0, -14); c.quadraticCurveTo(14, -8, 9, 4);
      c.quadraticCurveTo(4, 10, 0, 15);
      c.quadraticCurveTo(-4, 10, -9, 4);
      c.quadraticCurveTo(-14, -8, 0, -14);
      c.fill(); c.stroke();
    } else if (ch === 6) {
      // Kap. 6: Magma-Titan mit Hörnern & Rissen
      c.beginPath();
      c.moveTo(-11, -6); c.lineTo(-14, -15); c.lineTo(-5, -10); c.lineTo(5, -10);
      c.lineTo(14, -15); c.lineTo(11, -6); c.lineTo(12, 11); c.lineTo(-12, 11);
      c.closePath(); c.fill(); c.stroke();
      c.strokeStyle = '#fef08a'; c.lineWidth = 1.4;
      c.beginPath(); c.moveTo(-6, 5); c.lineTo(0, 2); c.lineTo(6, 7); c.stroke();
    } else if (ch === 7) {
      // Kap. 7: Portal-Phantom mit Kapuze & Void-Ring
      c.save(); c.rotate(now / 450);
      c.strokeStyle = '#e879f9'; c.lineWidth = 1.6;
      c.beginPath(); c.ellipse(0, 0, 16, 7, 0, 0, Math.PI * 2); c.stroke();
      c.restore();
      c.beginPath();
      c.moveTo(0, -15); c.quadraticCurveTo(12, -4, 10, 12); c.lineTo(4, 9);
      c.lineTo(0, 13); c.lineTo(-4, 9); c.lineTo(-10, 12); c.quadraticCurveTo(-12, -4, 0, -15);
      c.fill(); c.stroke();
    } else if (ch === 8) {
      // Kap. 8: Barrieren-Ritter mit Rot/Blau-Schilden
      c.beginPath();
      c.moveTo(0, -14); c.lineTo(10, -8); c.lineTo(9, 11); c.lineTo(-9, 11); c.lineTo(-10, -8);
      c.closePath(); c.fill(); c.stroke();
      c.fillStyle = '#ff5c5c'; c.fillRect(-15, -4, 4, 10);
      c.fillStyle = '#4aa3ff'; c.fillRect(11, -4, 4, 10);
    } else if (ch === 9) {
      // Kap. 9: Zitadellen-Wächter mit Gyro-Ringen
      c.save(); c.rotate(now / 380);
      c.strokeStyle = '#fde047'; c.lineWidth = 1.4;
      c.strokeRect(-11, -11, 22, 22);
      c.restore();
      c.beginPath();
      for (let i = 0; i < 6; i++) {
        const a = i * Math.PI / 3 - Math.PI / 2;
        const rx = Math.cos(a) * 12, ry = Math.sin(a) * 12;
        if (i === 0) c.moveTo(rx, ry); else c.lineTo(rx, ry);
      }
      c.closePath(); c.fill(); c.stroke();
    } else {
      // Kap. 10 (Level 100): Großer Kristall-Kaiser mit Krone & 4 schwebenden Splittern
      for (let i = 0; i < 4; i++) {
        const a = now / 420 + i * Math.PI / 2;
        const sx = Math.cos(a) * 17, sy = Math.sin(a) * 14;
        c.fillStyle = '#e0f9ff';
        c.beginPath();
        c.moveTo(sx, sy - 4); c.lineTo(sx + 3, sy); c.lineTo(sx, sy + 4); c.lineTo(sx - 3, sy);
        c.closePath(); c.fill();
      }
      c.fillStyle = bodyCol;
      c.beginPath();
      c.moveTo(0, -16); c.lineTo(5, -10); c.lineTo(12, -13); c.lineTo(13, 0);
      c.lineTo(8, 13); c.lineTo(-8, 13); c.lineTo(-13, 0); c.lineTo(-12, -13); c.lineTo(-5, -10);
      c.closePath(); c.fill(); c.stroke();
    }

    // Augen
    c.fillStyle = '#0b1026';
    c.fillRect(-6, -3, 4, 4);
    c.fillRect(2, -3, 4, 4);
    c.fillStyle = boss.shield ? '#ffffff' : '#ef4444';
    c.fillRect(-5, -2, 2, 2);
    c.fillRect(3, -2, 2, 2);
    c.restore();
  }

  /* Kapitel-Wetter & Umgebungs-Partikel */
  function createWeatherPool(theme, baseW, baseH, reduced) {
    const count = reduced ? 6 : (theme === 'ice' || theme === 'lava' ? 28 : theme === 'wind' ? 18 : 20);
    const list = [];
    for (let i = 0; i < count; i++) {
      list.push({
        x: Math.random() * baseW,
        y: Math.random() * baseH,
        r: 1 + Math.random() * 2.1,
        sp: 0.4 + Math.random() * 0.9,
        ph: Math.random() * Math.PI * 2
      });
    }
    return { theme, list };
  }

  function updateAndDrawWeather(c, pool, theme, dt, now, baseW, baseH, reduced) {
    if (!pool || !pool.list) return;
    c.save();

    // Dezenter Lichteinfall in Stein/Ruinen/Schrein-Kapiteln
    if (!reduced && (theme === 'stone' || theme === 'ruin' || theme === 'vault' || theme === 'shrine')) {
      const lg = c.createLinearGradient(0, 0, baseW * 0.65, baseH * 0.55);
      lg.addColorStop(0, theme === 'shrine' ? 'rgba(103, 232, 249, 0.08)' : 'rgba(254, 240, 138, 0.06)');
      lg.addColorStop(1, 'rgba(0, 0, 0, 0)');
      c.fillStyle = lg;
      c.beginPath();
      c.moveTo(0, 0); c.lineTo(baseW * 0.55, 0); c.lineTo(baseW * 0.85, baseH * 0.65); c.lineTo(0, baseH * 0.35);
      c.closePath(); c.fill();
    }

    // Hitzeschimmer in Lava-Kapiteln
    if (!reduced && theme === 'lava') {
      const hg = c.createLinearGradient(0, baseH - 70, 0, baseH);
      hg.addColorStop(0, 'rgba(251, 146, 60, 0)');
      hg.addColorStop(1, 'rgba(251, 113, 36,' + (0.14 + 0.05 * Math.sin(now / 260)) + ')');
      c.fillStyle = hg;
      c.fillRect(0, baseH - 70, baseW, 70);
    }

    for (let i = 0; i < pool.list.length; i++) {
      const p = pool.list[i];
      if (theme === 'ice' || theme === 'shrine') {
        p.y += (18 + 18 * p.sp) * dt;
        p.x += Math.sin(now / 700 + p.ph) * 14 * dt;
        if (p.y > baseH + 4) { p.y = -4; p.x = Math.random() * baseW; }
        c.fillStyle = theme === 'shrine' ? 'rgba(165, 243, 252, 0.5)' : 'rgba(224, 247, 255, 0.55)';
        c.beginPath(); c.arc(p.x, p.y, p.r, 0, Math.PI * 2); c.fill();
      } else if (theme === 'lava') {
        p.y -= (24 + 26 * p.sp) * dt;
        p.x += Math.sin(now / 320 + p.ph) * 16 * dt;
        if (p.y < -4) { p.y = baseH + 4; p.x = Math.random() * baseW; }
        c.fillStyle = (i & 1) ? 'rgba(251, 146, 60, 0.7)' : 'rgba(254, 240, 138, 0.65)';
        c.beginPath(); c.arc(p.x, p.y, p.r * 0.9, 0, Math.PI * 2); c.fill();
      } else if (theme === 'wind') {
        p.x += (68 + 52 * p.sp) * dt;
        p.y += Math.sin(now / 500 + p.ph) * 10 * dt;
        if (p.x > baseW + 24) { p.x = -24; p.y = Math.random() * baseH; }
        c.strokeStyle = 'rgba(110, 231, 183, 0.28)';
        c.lineWidth = 1.4;
        c.beginPath();
        c.moveTo(p.x - 14 * p.sp, p.y);
        c.lineTo(p.x, p.y - 2);
        c.stroke();
      } else if (theme === 'portal' || theme === 'citadel') {
        p.y -= (10 + 12 * p.sp) * dt;
        p.x += Math.cos(now / 800 + p.ph) * 10 * dt;
        if (p.y < -6) { p.y = baseH + 6; p.x = Math.random() * baseW; }
        const a = 0.25 + 0.3 * Math.sin(now / 360 + p.ph);
        c.fillStyle = theme === 'portal' ? ('rgba(192, 132, 252,' + a + ')') : ('rgba(103, 232, 249,' + a + ')');
        c.save();
        c.translate(p.x, p.y);
        c.rotate(Math.PI / 4);
        c.fillRect(-p.r, -p.r, p.r * 2, p.r * 2);
        c.restore();
      } else if (theme === 'water') {
        p.x += (10 + 10 * p.sp) * dt;
        p.y += Math.sin(now / 650 + p.ph) * 7 * dt;
        if (p.x > baseW + 8) { p.x = -8; p.y = Math.random() * baseH; }
        c.fillStyle = 'rgba(125, 211, 252, 0.34)';
        c.beginPath(); c.arc(p.x, p.y, p.r * 0.9, 0, Math.PI * 2); c.fill();
      } else {
        // stone, ruin, color, barrier, vault: schwebende Staub-/Prismenkörner
        p.y -= (6 + 8 * p.sp) * dt;
        p.x += Math.sin(now / 900 + p.ph) * 8 * dt;
        if (p.y < -4) { p.y = baseH + 4; p.x = Math.random() * baseW; }
        const a = 0.2 + 0.25 * Math.sin(now / 450 + p.ph);
        c.fillStyle = theme === 'color' ? ('rgba(196, 181, 253,' + a + ')') : ('rgba(254, 243, 199,' + a + ')');
        c.beginPath(); c.arc(p.x, p.y, p.r * 0.85, 0, Math.PI * 2); c.fill();
      }
    }
    c.restore();
  }

  /* Klarer Ziel-Indikator mit Kontext-Symbol auf anvisiertem Feld */
  function drawActionReticle(c, inter, r, w, TS, now) {
    if (!inter) return;
    const x = inter.x * TS, y = inter.y * TS;
    const pulse = 0.6 + 0.4 * Math.sin(now / 170);
    const pad = 2.5 - pulse * 1.2;
    const len = 7;

    c.save();
    c.strokeStyle = 'rgba(246, 196, 83,' + (0.55 + 0.45 * pulse) + ')';
    c.lineWidth = 2.4;
    c.lineCap = 'round';
    c.beginPath();
    // 4 animierte Eckenklammern
    c.moveTo(x + pad, y + pad + len); c.lineTo(x + pad, y + pad); c.lineTo(x + pad + len, y + pad);
    c.moveTo(x + TS - pad - len, y + pad); c.lineTo(x + TS - pad, y + pad); c.lineTo(x + TS - pad, y + pad + len);
    c.moveTo(x + pad, y + TS - pad - len); c.lineTo(x + pad, y + TS - pad); c.lineTo(x + pad + len, y + TS - pad);
    c.moveTo(x + TS - pad - len, y + TS - pad); c.lineTo(x + TS - pad, y + TS - pad); c.lineTo(x + TS - pad, y + TS - pad - len);
    c.stroke();

    // Kleines schwebendes Kontext-Icon über dem Ziel
    const ch = r.tiles[inter.y] && r.tiles[inter.y][inter.x];
    let badge = '';
    if (ch === '/' || ch === '\\' || ch === 't') badge = '↻';
    else if (ch === 'X') badge = (w.bombs || 0) > 0 ? '💥' : '🔒';
    else if (ch === 'm') badge = '📜';
    else if (ch && '1234'.includes(ch)) badge = '✦';
    else if (inter.kind === 'enemy' || inter.kind === 'boss') badge = '⚔';

    if (badge) {
      const bx = x + TS / 2;
      const by = Math.max(9, y - 5 - Math.sin(now / 180) * 1.6);
      c.fillStyle = 'rgba(10, 14, 30, 0.88)';
      c.beginPath(); c.arc(bx, by, 7.5, 0, Math.PI * 2); c.fill();
      c.strokeStyle = 'rgba(246, 196, 83, 0.85)';
      c.lineWidth = 1.2; c.stroke();
      c.fillStyle = '#fff7d6';
      c.font = 'bold 9.5px system-ui, sans-serif';
      c.textAlign = 'center'; c.textBaseline = 'middle';
      c.fillText(badge, bx, by + 0.5);
    }
    c.restore();
  }

  /* Druckwellen & schwebende Pickup-Popups */
  function drawShockwavesAndPopups(c, shockwaves, floaters, now) {
    c.save();
    for (let i = shockwaves.length - 1; i >= 0; i--) {
      const sw = shockwaves[i];
      const p = (now - sw.t0) / sw.dur;
      if (p >= 1) { shockwaves.splice(i, 1); continue; }
      const ease = 1 - Math.pow(1 - p, 2);
      c.strokeStyle = sw.color;
      c.globalAlpha = (1 - p) * 0.85;
      c.lineWidth = Math.max(1, (1 - p) * 4);
      c.beginPath();
      c.arc(sw.x, sw.y, sw.r0 + (sw.r1 - sw.r0) * ease, 0, Math.PI * 2);
      c.stroke();
    }
    c.globalAlpha = 1;
    c.textAlign = 'center';
    c.textBaseline = 'middle';
    c.font = 'bold 11.5px system-ui, sans-serif';
    for (let i = floaters.length - 1; i >= 0; i--) {
      const f = floaters[i];
      const p = (now - f.t0) / f.dur;
      if (p >= 1) { floaters.splice(i, 1); continue; }
      const yy = f.y - p * 22;
      c.globalAlpha = p < 0.7 ? 1 : (1 - p) / 0.3;
      c.fillStyle = 'rgba(6, 10, 24, 0.85)';
      c.fillText(f.text, f.x + 1, yy + 1);
      c.fillStyle = f.color || '#fef08a';
      c.fillText(f.text, f.x, yy);
    }
    c.restore();
  }

  G.TempelFX = {
    renderStaticRoom,
    drawTeleporter,
    drawBossUnique,
    createWeatherPool,
    updateAndDrawWeather,
    drawActionReticle,
    drawShockwavesAndPopups
  };
})(window);
