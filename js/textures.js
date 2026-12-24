import * as THREE from '../vendor/three.module.min.js';

function makeCanvas(w, h, draw) {
  const c = document.createElement('canvas');
  c.width = w;
  c.height = h;
  const ctx = c.getContext('2d');
  draw(ctx, w, h);
  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

export function createTextures() {
  // Lush Indonesian village grass
  const grass = makeCanvas(256, 256, (ctx, w, h) => {
    ctx.fillStyle = '#6da34e';
    ctx.fillRect(0, 0, w, h);
    for (let i = 0; i < 420; i++) {
      const x = (i * 73) % w;
      const y = (i * 139) % h;
      const r = 4 + (i % 7) * 2.2;
      ctx.fillStyle = i % 3 === 0 ? 'rgba(130,185,82,0.28)' : i % 3 === 1 ? 'rgba(72,126,52,0.26)' : 'rgba(98,156,64,0.25)';
      ctx.beginPath();
      ctx.ellipse(x, y, r, r * 0.7, (i % 5) * 0.4, 0, Math.PI * 2);
      ctx.fill();
    }
    // Tiny grass blades
    ctx.strokeStyle = 'rgba(54, 98, 38, 0.35)';
    ctx.lineWidth = 1.5;
    for (let i = 0; i < 160; i++) {
      const x = (i * 97 + 13) % w;
      const y = (i * 53 + 29) % h;
      ctx.beginPath();
      ctx.moveTo(x, y);
      ctx.lineTo(x + (i % 2 ? 2 : -2), y - 6);
      ctx.stroke();
    }
  });
  grass.wrapS = grass.wrapT = THREE.RepeatWrapping;
  grass.repeat.set(8, 6);

  // Dusty sandy dirt road
  const dirt = makeCanvas(256, 256, (ctx, w, h) => {
    ctx.fillStyle = '#d3a974';
    ctx.fillRect(0, 0, w, h);
    for (let i = 0; i < 360; i++) {
      const x = (i * 89) % w;
      const y = (i * 151) % h;
      ctx.fillStyle = i % 2 === 0 ? 'rgba(235, 200, 148, 0.35)' : 'rgba(165, 120, 74, 0.25)';
      ctx.beginPath();
      ctx.ellipse(x, y, 5 + (i % 8), 3 + (i % 5), 0, 0, Math.PI * 2);
      ctx.fill();
    }
    for (let i = 0; i < 80; i++) {
      const x = (i * 47 + 11) % w;
      const y = (i * 83 + 7) % h;
      ctx.fillStyle = 'rgba(120, 88, 56, 0.45)';
      ctx.beginPath();
      ctx.arc(x, y, 1.4 + (i % 2), 0, Math.PI * 2);
      ctx.fill();
    }
  });
  dirt.wrapS = dirt.wrapT = THREE.RepeatWrapping;
  dirt.repeat.set(3, 1);

  // Terracotta genteng tiles
  const roof = makeCanvas(256, 256, (ctx, w, h) => {
    ctx.fillStyle = '#b94f2d';
    ctx.fillRect(0, 0, w, h);
    const cols = 8, rows = 8;
    const cw = w / cols, rh = h / rows;
    for (let r = 0; r < rows; r++) {
      for (let c = 0; c < cols; c++) {
        const x = c * cw;
        const y = r * rh;
        const shade = ((r + c) % 3) * 7 - 7;
        ctx.fillStyle = `rgb(${194 + shade}, ${85 + Math.round(shade * 0.6)}, ${48 + Math.round(shade * 0.4)})`;
        ctx.fillRect(x + 1, y + 1, cw - 2, rh - 2);
        // Curved tile ridge highlight
        ctx.fillStyle = 'rgba(255, 195, 145, 0.22)';
        ctx.fillRect(x + 3, y + 2, cw * 0.45, rh - 5);
        // Overlap shadow
        ctx.fillStyle = 'rgba(72, 24, 12, 0.35)';
        ctx.fillRect(x, y + rh - 4, cw, 4);
      }
    }
  });
  roof.wrapS = roof.wrapT = THREE.RepeatWrapping;
  roof.repeat.set(2, 1.3);

  // Plaster village wall
  const plaster = makeCanvas(256, 256, (ctx, w, h) => {
    const g = ctx.createLinearGradient(0, 0, 0, h);
    g.addColorStop(0, '#f7efe0');
    g.addColorStop(0.76, '#eee2c9');
    g.addColorStop(1, '#c8b494');
    ctx.fillStyle = g;
    ctx.fillRect(0, 0, w, h);
    for (let i = 0; i < 180; i++) {
      const x = (i * 67) % w;
      const y = (i * 109) % h;
      ctx.fillStyle = 'rgba(130, 102, 70, 0.08)';
      ctx.beginPath();
      ctx.arc(x, y, 3 + (i % 5), 0, Math.PI * 2);
      ctx.fill();
    }
  });

  // Brick masonry (for sumur!)
  const brick = makeCanvas(256, 128, (ctx, w, h) => {
    ctx.fillStyle = '#c8b79f';
    ctx.fillRect(0, 0, w, h);
    const bh = 22, bw = 42;
    for (let r = 0; r < 6; r++) {
      const offset = r % 2 === 0 ? 0 : bw / 2;
      for (let c = -1; c < 8; c++) {
        const x = c * bw + offset;
        const y = r * bh;
        ctx.fillStyle = (r + c) % 2 === 0 ? '#b65b3d' : '#a44d31';
        ctx.fillRect(x + 2, y + 2, bw - 4, bh - 4);
      }
    }
  });
  brick.wrapS = brick.wrapT = THREE.RepeatWrapping;
  brick.repeat.set(2, 1);

  // Wooden planks (porch, bridge, pos ronda)
  const wood = makeCanvas(256, 256, (ctx, w, h) => {
    ctx.fillStyle = '#a4723f';
    ctx.fillRect(0, 0, w, h);
    const planks = 8;
    const ph = h / planks;
    for (let i = 0; i < planks; i++) {
      ctx.fillStyle = i % 2 === 0 ? '#a87743' : '#966636';
      ctx.fillRect(0, i * ph + 1, w, ph - 2);
      ctx.fillStyle = 'rgba(65, 38, 18, 0.45)';
      ctx.fillRect(0, i * ph + ph - 2, w, 2);
      ctx.strokeStyle = 'rgba(72, 42, 18, 0.16)';
      ctx.beginPath();
      ctx.moveTo(0, i * ph + ph * 0.45);
      ctx.lineTo(w, i * ph + ph * 0.52);
      ctx.stroke();
    }
  });
  wood.wrapS = wood.wrapT = THREE.RepeatWrapping;

  // Water ripples
  const water = makeCanvas(256, 256, (ctx, w, h) => {
    ctx.fillStyle = '#3f9ec2';
    ctx.fillRect(0, 0, w, h);
    for (let i = 0; i < 65; i++) {
      const x = (i * 59) % w;
      const y = (i * 97) % h;
      ctx.fillStyle = i % 2 === 0 ? 'rgba(150, 228, 245, 0.35)' : 'rgba(255, 255, 255, 0.22)';
      ctx.beginPath();
      ctx.ellipse(x, y, 16 + (i % 6) * 4, 3.5, 0.12, 0, Math.PI * 2);
      ctx.fill();
    }
  });
  water.wrapS = water.wrapT = THREE.RepeatWrapping;
  water.repeat.set(3, 1.5);

  // Soccer pitch texture with crisp chalk lines
  const pitch = makeCanvas(512, 320, (ctx, w, h) => {
    // Striped mowed turf
    for (let i = 0; i < 8; i++) {
      ctx.fillStyle = i % 2 === 0 ? '#5ea442' : '#52963a';
      ctx.fillRect((i * w) / 8, 0, w / 8, h);
    }
    ctx.strokeStyle = 'rgba(255, 252, 238, 0.88)';
    ctx.lineWidth = 6;
    ctx.strokeRect(20, 20, w - 40, h - 40);
    ctx.beginPath();
    ctx.moveTo(w / 2, 20);
    ctx.lineTo(w / 2, h - 20);
    ctx.stroke();
    ctx.beginPath();
    ctx.arc(w / 2, h / 2, 42, 0, Math.PI * 2);
    ctx.stroke();
    // Penalty boxes
    ctx.strokeRect(20, h / 2 - 68, 66, 136);
    ctx.strokeRect(w - 86, h / 2 - 68, 66, 136);
  });

  // Tilled garden soil
  const soil = makeCanvas(256, 256, (ctx, w, h) => {
    ctx.fillStyle = '#6b472b';
    ctx.fillRect(0, 0, w, h);
    for (let r = 0; r < 6; r++) {
      const y = r * (h / 6);
      ctx.fillStyle = r % 2 === 0 ? '#593921' : '#785032';
      ctx.fillRect(0, y, w, h / 6);
    }
  });

  return { grass, dirt, roof, plaster, brick, wood, water, pitch, soil };
}
