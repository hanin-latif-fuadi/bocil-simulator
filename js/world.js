import * as THREE from '../vendor/three.module.min.js';
import { createTextures } from './textures.js';

export const WORLD_HALF_X = 24;
export const WORLD_HALF_Z = 18;

// Interactive location registry with authentic Bocil/Harvest Moon schedules
export const LOCATIONS = [
  {
    id: 'rumah', name: 'Rumah', icon: '🏠',
    x: -11.5, z: -6.2, ix: -11.5, iz: -2.2, radius: 3.3,
    labelY: 5.1, hoursLabel: 'Tidur ≥17:00', openMin: 0, closeMin: 1440
  },
  {
    id: 'kebun', name: 'Kebun & Sumur', icon: '🌱',
    x: -3.8, z: -6.0, ix: -3.8, iz: -2.2, radius: 3.3,
    labelY: 3.6, hoursLabel: '05:30–17:00', openMin: 330, closeMin: 1020
  },
  {
    id: 'sekolah', name: 'SD Negeri 01', icon: '🏫',
    x: 6.2, z: -10.5, ix: 6.2, iz: -5.6, radius: 3.8,
    labelY: 5.8, hoursLabel: '07:00–12:00', openMin: 420, closeMin: 720
  },
  {
    id: 'warung', name: 'Warung Bu Siti', icon: '🏪',
    x: 2.2, z: 3.8, ix: 2.2, iz: 0.4, radius: 3.2,
    labelY: 4.5, hoursLabel: '06:00–20:00', openMin: 360, closeMin: 1200
  },
  {
    id: 'ps', name: 'Rental PS', icon: '🎮',
    x: 10.6, z: 3.8, ix: 10.6, iz: 0.4, radius: 3.2,
    labelY: 4.6, hoursLabel: '12:00–17:00', openMin: 720, closeMin: 1020
  },
  {
    id: 'posronda', name: 'Pos Ronda', icon: '🏮',
    x: 2.6, z: 10.2, ix: 2.6, iz: 7.4, radius: 3.2,
    labelY: 4.3, hoursLabel: '17:00–21:00', openMin: 1020, closeMin: 1260
  },
  {
    id: 'lapangan', name: 'Lapangan Bola', icon: '⚽',
    x: -12.0, z: 9.8, ix: -10.4, iz: 7.8, radius: 4.0,
    labelY: 2.8, hoursLabel: '12:00–17:00', openMin: 720, closeMin: 1020
  },
  {
    id: 'sungai', name: 'Mandi Sungai', icon: '🌊',
    x: -6.4, z: 4.3, ix: -6.4, iz: 2.2, radius: 3.0,
    labelY: 2.2, hoursLabel: '07:00–15:00', openMin: 420, closeMin: 900
  },
  {
    id: 'alas', name: 'Alas (Hutan)', icon: '🌳',
    x: 17.5, z: -3.2, ix: 14.8, iz: -2.0, radius: 3.6,
    labelY: 5.5, hoursLabel: '08:00–16:30', openMin: 480, closeMin: 990
  }
];

// Axis-aligned collision boxes [minX, maxX, minZ, maxZ]
export const SOLIDS = [
  [-15.2, -7.8, -8.8, -3.9], // Rumah
  [1.0, 11.4, -13.1, -8.0],  // Sekolah
  [-0.8, 5.2, 2.0, 5.9],     // Warung
  [7.9, 13.3, 2.0, 5.8],     // Rental PS
  [1.0, 4.2, 8.7, 11.7],     // Pos Ronda
  [-1.9, -0.5, -7.3, -5.9],  // Sumur
  [16.8, 25.0, -18.5, 18.5]  // Dense Alas wall
];

function shadowify(mesh, cast = true, receive = true) {
  mesh.castShadow = cast;
  mesh.receiveShadow = receive;
  return mesh;
}

// Handcrafted pitched terracotta roof (genteng)
function createGableRoof(w, d, h, roofMat, ridgeMat) {
  const group = new THREE.Group();
  const slopeLen = Math.hypot(d / 2, h);
  const angle = Math.atan2(h, d / 2);

  const front = shadowify(new THREE.Mesh(new THREE.BoxGeometry(w, 0.24, slopeLen + 0.35), roofMat));
  front.position.set(0, h / 2, d / 4 + 0.04);
  front.rotation.x = angle;
  group.add(front);

  const back = shadowify(new THREE.Mesh(new THREE.BoxGeometry(w, 0.24, slopeLen + 0.35), roofMat));
  back.position.set(0, h / 2, -d / 4 - 0.04);
  back.rotation.x = -angle;
  group.add(back);

  // Triangle gable ends
  const tri = new THREE.Shape();
  tri.moveTo(-d / 2, 0);
  tri.lineTo(d / 2, 0);
  tri.lineTo(0, h);
  tri.closePath();
  const triGeo = new THREE.ExtrudeGeometry(tri, { depth: w - 0.55, bevelEnabled: false });
  triGeo.center();
  const gable = shadowify(new THREE.Mesh(triGeo, new THREE.MeshStandardMaterial({ color: 0xe7d8bc, roughness: 0.9 })));
  gable.rotation.y = Math.PI / 2;
  gable.position.y = h / 2 - 0.05;
  group.add(gable);

  // Ridge cap
  const ridge = shadowify(new THREE.Mesh(new THREE.CylinderGeometry(0.18, 0.18, w + 0.18, 8), ridgeMat));
  ridge.rotation.z = Math.PI / 2;
  ridge.position.y = h + 0.04;
  group.add(ridge);

  return group;
}

function createBambooFence(length, mat) {
  const g = new THREE.Group();
  const rail1 = shadowify(new THREE.Mesh(new THREE.BoxGeometry(length, 0.1, 0.08), mat));
  rail1.position.y = 0.35;
  const rail2 = shadowify(new THREE.Mesh(new THREE.BoxGeometry(length, 0.1, 0.08), mat));
  rail2.position.y = 0.72;
  g.add(rail1, rail2);
  const count = Math.max(2, Math.floor(length / 0.65) + 1);
  for (let i = 0; i < count; i++) {
    const px = -length / 2 + (i / (count - 1)) * length;
    const post = shadowify(new THREE.Mesh(new THREE.CylinderGeometry(0.06, 0.07, 1.0, 6), mat));
    post.position.set(px, 0.5, 0);
    g.add(post);
  }
  return g;
}

export function createChibiCharacter(shirtColor, pantsColor, hasBackpack = false) {
  const root = new THREE.Group();

  // Legs
  const legGeo = new THREE.CylinderGeometry(0.11, 0.1, 0.42, 8);
  const skinMat = new THREE.MeshStandardMaterial({ color: 0xf4c49c, roughness: 0.65 });
  const pantsMat = new THREE.MeshStandardMaterial({ color: pantsColor, roughness: 0.8 });
  const shirtMat = new THREE.MeshStandardMaterial({ color: shirtColor, roughness: 0.7 });
  const hairMat = new THREE.MeshStandardMaterial({ color: 0x261a14, roughness: 0.85 });
  const shoeMat = new THREE.MeshStandardMaterial({ color: 0x4b3322, roughness: 0.9 });

  const leftLeg = new THREE.Group();
  leftLeg.position.set(-0.14, 0.44, 0);
  const ll = shadowify(new THREE.Mesh(legGeo, skinMat));
  ll.position.y = -0.18;
  const ls = shadowify(new THREE.Mesh(new THREE.BoxGeometry(0.22, 0.12, 0.3), shoeMat));
  ls.position.set(0, -0.38, 0.05);
  leftLeg.add(ll, ls);

  const rightLeg = new THREE.Group();
  rightLeg.position.set(0.14, 0.44, 0);
  const rl = shadowify(new THREE.Mesh(legGeo, skinMat));
  rl.position.y = -0.18;
  const rs = shadowify(new THREE.Mesh(new THREE.BoxGeometry(0.22, 0.12, 0.3), shoeMat));
  rs.position.set(0, -0.38, 0.05);
  rightLeg.add(rl, rs);

  const body = new THREE.Group();
  // Shorts
  const shorts = shadowify(new THREE.Mesh(new THREE.BoxGeometry(0.54, 0.3, 0.38), pantsMat));
  shorts.position.y = 0.56;
  // Torso
  const torso = shadowify(new THREE.Mesh(new THREE.BoxGeometry(0.56, 0.52, 0.38), shirtMat));
  torso.position.y = 0.95;

  // Arms
  const armGeo = new THREE.CylinderGeometry(0.085, 0.08, 0.46, 8);
  const leftArm = new THREE.Group();
  leftArm.position.set(-0.37, 1.12, 0);
  const la = shadowify(new THREE.Mesh(armGeo, shirtMat));
  la.position.y = -0.18;
  const lh = shadowify(new THREE.Mesh(new THREE.SphereGeometry(0.095, 8, 8), skinMat));
  lh.position.y = -0.4;
  leftArm.add(la, lh);

  const rightArm = new THREE.Group();
  rightArm.position.set(0.37, 1.12, 0);
  const ra = shadowify(new THREE.Mesh(armGeo, shirtMat));
  ra.position.y = -0.18;
  const rh = shadowify(new THREE.Mesh(new THREE.SphereGeometry(0.095, 8, 8), skinMat));
  rh.position.y = -0.4;
  rightArm.add(ra, rh);

  // Cute big chibi head
  const head = shadowify(new THREE.Mesh(new THREE.SphereGeometry(0.42, 16, 14), skinMat));
  head.position.y = 1.56;
  const hair = shadowify(new THREE.Mesh(new THREE.SphereGeometry(0.44, 16, 12, 0, Math.PI * 2, 0, Math.PI * 0.58), hairMat));
  hair.position.y = 1.62;
  hair.rotation.x = -0.18;
  // Tuft bang
  const tuft = shadowify(new THREE.Mesh(new THREE.BoxGeometry(0.52, 0.16, 0.2), hairMat));
  tuft.position.set(0, 1.82, 0.28);

  // Eyes
  const eyeMat = new THREE.MeshBasicMaterial({ color: 0x1d130d });
  const eyeL = new THREE.Mesh(new THREE.SphereGeometry(0.055, 8, 8), eyeMat);
  eyeL.position.set(-0.14, 1.56, 0.37);
  const eyeR = new THREE.Mesh(new THREE.SphereGeometry(0.055, 8, 8), eyeMat);
  eyeR.position.set(0.14, 1.56, 0.37);

  body.add(shorts, torso, leftArm, rightArm, head, hair, tuft, eyeL, eyeR);

  if (hasBackpack) {
    const pack = shadowify(new THREE.Mesh(new THREE.BoxGeometry(0.42, 0.44, 0.22), new THREE.MeshStandardMaterial({ color: 0xd99b26, roughness: 0.75 })));
    pack.position.set(0, 0.96, -0.26);
    body.add(pack);
  }

  root.add(leftLeg, rightLeg, body);
  return { root, leftLeg, rightLeg, leftArm, rightArm, body };
}

export function buildVillage(scene) {
  const tex = createTextures();

  // Shared materials
  const roofMat = new THREE.MeshStandardMaterial({ map: tex.roof, roughness: 0.72 });
  const ridgeMat = new THREE.MeshStandardMaterial({ color: 0x7e2e19, roughness: 0.8 });
  const wallMat = new THREE.MeshStandardMaterial({ map: tex.plaster, roughness: 0.88 });
  const woodMat = new THREE.MeshStandardMaterial({ map: tex.wood, roughness: 0.85 });
  const darkWoodMat = new THREE.MeshStandardMaterial({ color: 0x5c3a1f, roughness: 0.88 });
  const bambooMat = new THREE.MeshStandardMaterial({ color: 0xbc9152, roughness: 0.82 });
  const dirtMat = new THREE.MeshStandardMaterial({ map: tex.dirt, roughness: 0.95 });
  const stoneMat = new THREE.MeshStandardMaterial({ color: 0x8d9599, roughness: 0.9 });

  const lampLights = [];
  const lampBulbs = [];
  const emissiveWindows = [];
  const schoolWindows = [];
  const swayObjects = [];

  // ==================== DIORAMA BASE ISLAND ====================
  const ground = shadowify(
    new THREE.Mesh(new THREE.BoxGeometry(50, 2.2, 38), new THREE.MeshStandardMaterial({ map: tex.grass, roughness: 0.95 })),
    false, true
  );
  ground.position.y = -1.1;
  scene.add(ground);

  // Earthy soil skirt beneath diorama rim (Harvest Moon miniature feel)
  const skirt = new THREE.Mesh(
    new THREE.BoxGeometry(50.3, 1.4, 38.3),
    new THREE.MeshStandardMaterial({ color: 0x6f4d30, roughness: 0.98 })
  );
  skirt.position.y = -2.2;
  scene.add(skirt);

  // Raycast pickable ground plane
  const pickPlane = new THREE.Mesh(
    new THREE.PlaneGeometry(52, 40),
    new THREE.MeshBasicMaterial({ visible: false })
  );
  pickPlane.rotation.x = -Math.PI / 2;
  pickPlane.position.y = 0.02;
  scene.add(pickPlane);

  // ==================== DIRT ROADS (JALAN TANAH) ====================
  function addRoad(x, z, w, d, rotY = 0) {
    const r = shadowify(new THREE.Mesh(new THREE.BoxGeometry(w, 0.06, d), dirtMat), false, true);
    r.position.set(x, 0.015, z);
    r.rotation.y = rotY;
    scene.add(r);
  }
  // Main east-west road
  addRoad(-0.5, -1.2, 33, 3.3);
  // Side road north to school
  addRoad(6.2, -5.0, 3.1, 6.2);
  // Side road south to warung & ps
  addRoad(2.2, 0.6, 2.6, 3.4);
  addRoad(10.6, 0.6, 2.6, 3.4);
  // Path south-west to river bridge
  addRoad(-10.2, 2.3, 2.7, 7.6);
  // Path to Pos Ronda
  addRoad(2.6, 7.6, 2.2, 4.6);
  // Dirt patch by Pos Ronda
  const prPad = shadowify(new THREE.Mesh(new THREE.CylinderGeometry(2.7, 2.9, 0.05, 16), dirtMat), false, true);
  prPad.position.set(2.6, 0.01, 10.2);
  scene.add(prPad);
  // Forest entry path into Alas
  addRoad(15.2, -2.0, 6.5, 2.6, -0.18);

  // ==================== RIVER & BAMBOO BRIDGE ====================
  const waterMat = new THREE.MeshStandardMaterial({
    map: tex.water,
    color: 0x5cc4e4,
    roughness: 0.18,
    metalness: 0.12,
    transparent: true,
    opacity: 0.88
  });

  // Diagonal sunken river bed strip
  const riverGroup = new THREE.Group();
  const riverSegs = [
    { x: -19.5, z: 4.9, len: 12.5, rot: -0.05 },
    { x: -9.5, z: 4.9, len: 10.5, rot: 0.06 },
    { x: -4.2, z: 8.6, len: 10.2, rot: -1.18 },
    { x: -2.0, z: 15.2, len: 8.5, rot: -1.48 }
  ];
  for (const s of riverSegs) {
    const bed = new THREE.Mesh(new THREE.BoxGeometry(s.len, 0.05, 3.4), new THREE.MeshStandardMaterial({ color: 0x86744c, roughness: 0.96 }));
    bed.position.set(s.x, 0.01, s.z);
    bed.rotation.y = s.rot;
    riverGroup.add(bed);

    const water = new THREE.Mesh(new THREE.PlaneGeometry(s.len, 2.6), waterMat);
    water.rotation.x = -Math.PI / 2;
    water.rotation.z = s.rot;
    water.position.set(s.x, 0.05, s.z);
    riverGroup.add(water);
  }
  scene.add(riverGroup);

  // Stepping stones & river rocks
  [[-15.2, 4.4], [-13.4, 5.5], [-6.6, 5.2], [-5.2, 6.2], [-3.8, 9.2], [-6.0, 3.4]].forEach(([rx, rz], i) => {
    const rock = shadowify(new THREE.Mesh(new THREE.DodecahedronGeometry(0.45 + (i % 3) * 0.12, 0), stoneMat));
    rock.scale.set(1.2, 0.55, 0.95);
    rock.position.set(rx, 0.12, rz);
    scene.add(rock);
  });

  // Arched 3D Bamboo Bridge over the river
  const bridge = new THREE.Group();
  bridge.position.set(-10.2, 0.1, 4.9);
  for (let i = -5; i <= 5; i++) {
    const plank = shadowify(new THREE.Mesh(new THREE.BoxGeometry(2.7, 0.14, 0.34), woodMat));
    const archY = Math.cos((i / 6) * Math.PI * 0.5) * 0.42;
    plank.position.set(0, archY, i * 0.36);
    bridge.add(plank);
  }
  for (const sx of [-1.25, 1.25]) {
    const rail = shadowify(new THREE.Mesh(new THREE.BoxGeometry(0.12, 0.12, 3.8), darkWoodMat));
    rail.position.set(sx, 0.85, 0);
    bridge.add(rail);
    for (const pz of [-1.6, 0, 1.6]) {
      const post = shadowify(new THREE.Mesh(new THREE.CylinderGeometry(0.08, 0.09, 0.9, 6), darkWoodMat));
      post.position.set(sx, 0.45, pz);
      bridge.add(post);
    }
  }
  scene.add(bridge);

  // ==================== 1. RUMAH KELUARGA ====================
  const rumah = new THREE.Group();
  rumah.position.set(-11.5, 0, -6.2);
  // Porch base
  const rBase = shadowify(new THREE.Mesh(new THREE.BoxGeometry(6.8, 0.45, 5.1), woodMat));
  rBase.position.y = 0.22;
  // Walls
  const rBody = shadowify(new THREE.Mesh(new THREE.BoxGeometry(5.8, 2.7, 3.9), wallMat));
  rBody.position.set(0, 1.75, -0.35);
  // Door
  const rDoor = shadowify(new THREE.Mesh(new THREE.BoxGeometry(1.15, 1.85, 0.14), darkWoodMat));
  rDoor.position.set(0, 1.32, 1.62);
  // Warm windows
  const winMatL = new THREE.MeshStandardMaterial({ color: 0x7aa6bd, emissive: 0xffb845, emissiveIntensity: 0, roughness: 0.3 });
  emissiveWindows.push(winMatL);
  const wL = new THREE.Mesh(new THREE.BoxGeometry(1.05, 0.95, 0.12), winMatL);
  wL.position.set(-1.75, 1.85, 1.62);
  const wR = wL.clone(); wR.position.x = 1.75;
  // Porch posts
  for (const px of [-2.8, -1.1, 1.1, 2.8]) {
    const p = shadowify(new THREE.Mesh(new THREE.BoxGeometry(0.16, 2.3, 0.16), darkWoodMat));
    p.position.set(px, 1.55, 2.15);
    rumah.add(p);
  }
  // Roof
  const rRoof = createGableRoof(7.3, 5.8, 2.15, roofMat, ridgeMat);
  rRoof.position.set(0, 3.05, -0.05);
  // Front step
  const rStep = shadowify(new THREE.Mesh(new THREE.BoxGeometry(1.8, 0.24, 0.7), stoneMat));
  rStep.position.set(0, 0.12, 2.85);
  // Yard fences
  const f1 = createBambooFence(2.8, bambooMat); f1.position.set(-3.1, 0, 3.1);
  const f2 = createBambooFence(2.8, bambooMat); f2.position.set(3.1, 0, 3.1);
  // Porch light
  const rBulb = new THREE.Mesh(new THREE.SphereGeometry(0.14, 10, 10), new THREE.MeshBasicMaterial({ color: 0xfff0aa }));
  rBulb.position.set(0, 2.7, 2.15);
  lampBulbs.push(rBulb);
  const rLight = new THREE.PointLight(0xffb454, 0, 11, 1.5);
  rLight.position.set(0, 2.6, 2.6);
  lampLights.push(rLight);

  rumah.add(rBase, rBody, rDoor, wL, wR, rRoof, rStep, f1, f2, rBulb, rLight);
  scene.add(rumah);

  // ==================== 2. KEBUN & SUMUR ====================
  const kebun = new THREE.Group();
  kebun.position.set(-4.3, 0, -6.0);
  // Tilled raised garden bed
  const soilMat = new THREE.MeshStandardMaterial({ map: tex.soil, roughness: 0.96 });
  const bedFrame = shadowify(new THREE.Mesh(new THREE.BoxGeometry(4.4, 0.34, 3.3), darkWoodMat));
  bedFrame.position.y = 0.17;
  const bedSoil = shadowify(new THREE.Mesh(new THREE.BoxGeometry(4.0, 0.38, 2.9), soilMat));
  bedSoil.position.y = 0.19;
  kebun.add(bedFrame, bedSoil);

  // Dynamic 3D crop plants (12 plots!)
  const cropGroup = new THREE.Group();
  kebun.add(cropGroup);
  function updateGardenVisual(garden) {
    while (cropGroup.children.length) cropGroup.remove(cropGroup.children[0]);
    bedSoil.material.color.setHex(garden.wateredToday ? 0x907058 : 0xffffff);
    if (garden.stage === 0) return;
    const leafMat = new THREE.MeshStandardMaterial({ color: garden.stage === 1 ? 0x77d158 : 0x3b9931, roughness: 0.78 });
    const fruitColor = garden.crop === 'cabai' ? 0xe53c2a : 0xb2f060;
    const fruitMat = new THREE.MeshStandardMaterial({ color: fruitColor, roughness: 0.45 });
    for (let r = 0; r < 3; r++) {
      for (let c = 0; c < 4; c++) {
        const px = -1.35 + c * 0.9;
        const pz = -0.88 + r * 0.88;
        const size = garden.stage === 1 ? 0.14 : garden.stage === 2 ? 0.28 : 0.34;
        const plant = shadowify(new THREE.Mesh(new THREE.DodecahedronGeometry(size, 0), leafMat));
        plant.position.set(px, 0.38 + size * 0.85, pz);
        cropGroup.add(plant);
        if (garden.stage === 3) {
          const fruit = new THREE.Mesh(new THREE.SphereGeometry(0.11, 8, 8), fruitMat);
          fruit.position.set(px + 0.14, 0.76, pz + 0.12);
          cropGroup.add(fruit);
        }
      }
    }
  }
  scene.add(kebun);

  // Iconic Brick Well (SUMUR) next to garden
  const sumur = new THREE.Group();
  sumur.position.set(-1.2, 0, -6.6);
  const brickMat = new THREE.MeshStandardMaterial({ map: tex.brick, roughness: 0.88 });
  const wellWall = shadowify(new THREE.Mesh(new THREE.CylinderGeometry(0.75, 0.8, 0.95, 16), brickMat));
  wellWall.position.y = 0.48;
  const wellRim = shadowify(new THREE.Mesh(new THREE.TorusGeometry(0.75, 0.13, 8, 20), stoneMat));
  wellRim.rotation.x = Math.PI / 2;
  wellRim.position.y = 0.96;
  const wellWater = new THREE.Mesh(new THREE.CircleGeometry(0.64, 16), new THREE.MeshStandardMaterial({ color: 0x3b8eb8, roughness: 0.15 }));
  wellWater.rotation.x = -Math.PI / 2;
  wellWater.position.y = 0.78;
  for (const sx of [-0.72, 0.72]) {
    const wp = shadowify(new THREE.Mesh(new THREE.BoxGeometry(0.12, 1.55, 0.12), darkWoodMat));
    wp.position.set(sx, 1.5, 0);
    sumur.add(wp);
  }
  const wRoof = createGableRoof(1.9, 1.65, 0.75, roofMat, ridgeMat);
  wRoof.position.set(0, 2.22, 0);
  // Rope & bucket
  const rope = new THREE.Mesh(new THREE.CylinderGeometry(0.025, 0.025, 0.85, 6), bambooMat);
  rope.position.y = 1.65;
  const bucket = shadowify(new THREE.Mesh(new THREE.CylinderGeometry(0.18, 0.14, 0.28, 10), darkWoodMat));
  bucket.position.y = 1.2;
  sumur.add(wellWall, wellRim, wellWater, wRoof, rope, bucket);
  scene.add(sumur);

  // ==================== 3. SD NEGERI 01 ====================
  const school = new THREE.Group();
  school.position.set(6.2, 0, -10.5);
  const yard = shadowify(new THREE.Mesh(new THREE.BoxGeometry(11.6, 0.08, 6.2), new THREE.MeshStandardMaterial({ color: 0xd6cfc2, roughness: 0.92 })), false, true);
  yard.position.set(0, 0.02, 1.3);
  const sBody = shadowify(new THREE.Mesh(new THREE.BoxGeometry(9.6, 3.0, 4.4), wallMat));
  sBody.position.y = 1.5;
  const sTrim = new THREE.Mesh(new THREE.BoxGeometry(9.7, 0.45, 4.5), new THREE.MeshStandardMaterial({ color: 0x457d48, roughness: 0.85 }));
  sTrim.position.y = 0.23;
  const sDoor = shadowify(new THREE.Mesh(new THREE.BoxGeometry(1.4, 2.1, 0.16), new THREE.MeshStandardMaterial({ color: 0x3b6e3f, roughness: 0.8 })));
  sDoor.position.set(0, 1.05, 2.22);
  const sWinMat = new THREE.MeshStandardMaterial({ color: 0x7c9cb0, emissive: 0xffe48c, emissiveIntensity: 0, roughness: 0.35 });
  schoolWindows.push(sWinMat);
  for (const wx of [-3.5, -2.0, 2.0, 3.5]) {
    const sw = new THREE.Mesh(new THREE.BoxGeometry(1.05, 1.15, 0.12), sWinMat);
    sw.position.set(wx, 1.75, 2.22);
    school.add(sw);
  }
  const sRoof = createGableRoof(10.5, 5.4, 2.25, roofMat, ridgeMat);
  sRoof.position.y = 3.0;
  // Flagpole Merah Putih
  const pole = shadowify(new THREE.Mesh(new THREE.CylinderGeometry(0.06, 0.09, 5.4, 8), new THREE.MeshStandardMaterial({ color: 0xe6e6e6, metalness: 0.4, roughness: 0.4 })));
  pole.position.set(5.4, 2.7, 3.1);
  const flagGroup = new THREE.Group();
  flagGroup.position.set(5.45, 4.85, 3.1);
  const flagRed = new THREE.Mesh(new THREE.BoxGeometry(1.5, 0.42, 0.04), new THREE.MeshStandardMaterial({ color: 0xd93025, roughness: 0.6 }));
  flagRed.position.set(0.75, 0.21, 0);
  const flagWhite = new THREE.Mesh(new THREE.BoxGeometry(1.5, 0.42, 0.04), new THREE.MeshStandardMaterial({ color: 0xffffff, roughness: 0.6 }));
  flagWhite.position.set(0.75, -0.21, 0);
  flagGroup.add(flagRed, flagWhite);
  school.add(yard, sBody, sTrim, sDoor, sRoof, pole, flagGroup);
  scene.add(school);

  // ==================== 4. WARUNG BU SITI ====================
  const warung = new THREE.Group();
  warung.position.set(2.2, 0, 3.8);
  const wFloor = shadowify(new THREE.Mesh(new THREE.BoxGeometry(5.6, 0.3, 4.2), stoneMat));
  wFloor.position.y = 0.15;
  const wBody = shadowify(new THREE.Mesh(new THREE.BoxGeometry(4.8, 2.5, 3.2), new THREE.MeshStandardMaterial({ color: 0xeed9b4, roughness: 0.85 })));
  wBody.position.set(0, 1.45, 0.25);
  // Open counter recess facing street (-z)
  const wBack = new THREE.Mesh(new THREE.BoxGeometry(3.8, 1.35, 0.15), new THREE.MeshStandardMaterial({ color: 0x3b2414 }));
  wBack.position.set(0, 1.68, -1.33);
  const wCounter = shadowify(new THREE.Mesh(new THREE.BoxGeometry(4.2, 0.9, 0.55), woodMat));
  wCounter.position.set(0, 0.72, -1.5);
  // Colorful hanging snack sachets
  const sachetCols = [0xe8483c, 0xf6c343, 0x4db55c, 0x4a92d9, 0xdf6da1];
  for (let i = 0; i < 9; i++) {
    const sachet = new THREE.Mesh(new THREE.BoxGeometry(0.26, 0.55, 0.08), new THREE.MeshStandardMaterial({ color: sachetCols[i % sachetCols.length] }));
    sachet.position.set(-1.55 + i * 0.38, 1.98, -1.52);
    warung.add(sachet);
  }
  // Bench facing road
  const bench = shadowify(new THREE.Mesh(new THREE.BoxGeometry(2.6, 0.16, 0.65), woodMat));
  bench.position.set(-0.6, 0.45, -2.25);
  const wRoofW = createGableRoof(5.8, 4.6, 1.65, roofMat, ridgeMat);
  wRoofW.position.y = 2.65;
  // Warm hanging bulb
  const wBulb = new THREE.Mesh(new THREE.SphereGeometry(0.15, 10, 10), new THREE.MeshBasicMaterial({ color: 0xfff0a0 }));
  wBulb.position.set(0, 2.35, -1.55);
  lampBulbs.push(wBulb);
  const wLight = new THREE.PointLight(0xffb852, 0, 12, 1.4);
  wLight.position.set(0, 2.3, -1.8);
  lampLights.push(wLight);
  // Cute sleeping orange cat!
  const cat = new THREE.Group();
  cat.position.set(1.9, 0.25, -2.0);
  const catBody = shadowify(new THREE.Mesh(new THREE.SphereGeometry(0.28, 10, 8), new THREE.MeshStandardMaterial({ color: 0xe38c38, roughness: 0.85 })));
  catBody.scale.set(1.3, 0.65, 0.9);
  const catHead = shadowify(new THREE.Mesh(new THREE.SphereGeometry(0.18, 10, 8), new THREE.MeshStandardMaterial({ color: 0xd97d2a, roughness: 0.85 })));
  catHead.position.set(-0.28, 0.08, 0.08);
  cat.add(catBody, catHead);

  // Camera-facing south window + wooden awning + glowing warm interior!
  const wWinS = new THREE.Mesh(new THREE.BoxGeometry(1.55, 0.9, 0.14), winMatL);
  wWinS.position.set(0, 1.5, 1.88);
  const wWinFrame = shadowify(new THREE.Mesh(new THREE.BoxGeometry(1.75, 0.12, 0.25), darkWoodMat));
  wWinFrame.position.set(0, 1.0, 1.92);
  const wAwningS = shadowify(new THREE.Mesh(new THREE.BoxGeometry(2.1, 0.14, 0.65), roofMat));
  wAwningS.position.set(0, 2.08, 2.05);
  wAwningS.rotation.x = 0.28;
  warung.add(wFloor, wBody, wBack, wCounter, bench, wRoofW, wBulb, wLight, cat, wWinS, wWinFrame, wAwningS);
  scene.add(warung);

  // ==================== 5. RENTAL PS BANG JEKO ====================
  const ps = new THREE.Group();
  ps.position.set(10.6, 0, 3.8);
  const psBody = shadowify(new THREE.Mesh(new THREE.BoxGeometry(4.6, 2.7, 3.4), new THREE.MeshStandardMaterial({ color: 0xdce4ec, roughness: 0.82 })));
  psBody.position.set(0, 1.35, 0.2);
  // Glowing interior CRT room (visible when open 12:00–17:00!)
  const psInside = new THREE.Mesh(new THREE.BoxGeometry(3.4, 2.0, 0.2), new THREE.MeshStandardMaterial({ color: 0x202c42, emissive: 0x2268a8, emissiveIntensity: 0.5 }));
  psInside.position.set(0, 1.1, -1.42);
  const crt1 = new THREE.Mesh(new THREE.BoxGeometry(0.85, 0.6, 0.14), new THREE.MeshBasicMaterial({ color: 0x72d8ff }));
  crt1.position.set(-0.8, 1.25, -1.52);
  const crt2 = crt1.clone(); crt2.position.x = 0.8;
  // Rolling steel shutter door (animates up/down based on open/closed!)
  const psShutter = shadowify(new THREE.Mesh(new THREE.BoxGeometry(3.45, 2.05, 0.14), new THREE.MeshStandardMaterial({ color: 0x707e8c, metalness: 0.45, roughness: 0.5 })));
  psShutter.position.set(0, 1.1, -1.58);
  // Blue awning
  const psAwning = shadowify(new THREE.Mesh(new THREE.BoxGeometry(5.1, 0.25, 1.2), new THREE.MeshStandardMaterial({ color: 0x2867c7, roughness: 0.65 })));
  psAwning.position.set(0, 2.42, -1.85);
  psAwning.rotation.x = 0.22;
  const psRoof = createGableRoof(5.4, 4.4, 1.5, roofMat, ridgeMat);
  psRoof.position.y = 2.7;
  // Crisp "RENTAL PS" signboard facing the diorama camera too!
  const psCanvas = document.createElement('canvas');
  psCanvas.width = 256; psCanvas.height = 96;
  const pctx = psCanvas.getContext('2d');
  pctx.fillStyle = '#1d4ea6'; pctx.fillRect(0, 0, 256, 96);
  pctx.strokeStyle = '#ffd659'; pctx.lineWidth = 8; pctx.strokeRect(4, 4, 248, 88);
  pctx.fillStyle = '#ffffff'; pctx.font = 'bold 42px sans-serif';
  pctx.textAlign = 'center'; pctx.textBaseline = 'middle';
  pctx.fillText('PS RENTAL', 128, 50);
  const psSignTex = new THREE.CanvasTexture(psCanvas);
  psSignTex.colorSpace = THREE.SRGBColorSpace;
  const psSignMat = new THREE.MeshStandardMaterial({ map: psSignTex, emissive: 0x2c74e8, emissiveIntensity: 0.35 });
  const psSign = new THREE.Mesh(new THREE.BoxGeometry(2.1, 0.78, 0.16), psSignMat);
  psSign.position.set(0, 2.2, 1.98);
  const psWinS = new THREE.Mesh(new THREE.BoxGeometry(1.5, 0.85, 0.12), new THREE.MeshStandardMaterial({ color: 0x3f6f99, emissive: 0x4ca8ff, emissiveIntensity: 0.45 }));
  psWinS.position.set(0, 1.15, 1.93);
  const psSignTop = new THREE.Mesh(new THREE.BoxGeometry(1.5, 0.65, 0.18), new THREE.MeshStandardMaterial({ map: psSignTex, emissive: 0x3b8dff, emissiveIntensity: 0.5 }));
  psSignTop.position.set(0, 3.85, -1.25);
  const psLight = new THREE.PointLight(0x66b8ff, 0, 9, 1.5);
  psLight.position.set(0, 2.0, -2.1);
  ps.add(psBody, psInside, crt1, crt2, psShutter, psAwning, psRoof, psSign, psWinS, psSignTop, psLight);
  scene.add(ps);

  // ==================== 6. POS RONDA (SAUNG) ====================
  const pos = new THREE.Group();
  pos.position.set(2.6, 0, 10.2);
  const pFloor = shadowify(new THREE.Mesh(new THREE.BoxGeometry(3.0, 0.55, 2.8), woodMat));
  pFloor.position.y = 0.28;
  for (const px of [-1.25, 1.25]) {
    for (const pz of [-1.15, 1.15]) {
      const pp = shadowify(new THREE.Mesh(new THREE.BoxGeometry(0.18, 2.4, 0.18), darkWoodMat));
      pp.position.set(px, 1.45, pz);
      pos.add(pp);
    }
  }
  const pRailBack = shadowify(new THREE.Mesh(new THREE.BoxGeometry(2.6, 0.14, 0.12), bambooMat));
  pRailBack.position.set(0, 0.95, 1.15);
  // Kentongan!
  const kentongan = shadowify(new THREE.Mesh(new THREE.CylinderGeometry(0.11, 0.11, 0.75, 8), bambooMat));
  kentongan.position.set(1.05, 1.9, -1.15);
  // Pyramid terracotta roof
  const pRoof = shadowify(new THREE.Mesh(new THREE.ConeGeometry(2.65, 1.65, 4), roofMat));
  pRoof.rotation.y = Math.PI / 4;
  pRoof.position.y = 3.2;
  // Lantern
  const pBulb = new THREE.Mesh(new THREE.SphereGeometry(0.18, 10, 10), new THREE.MeshBasicMaterial({ color: 0xffd578 }));
  pBulb.position.set(0, 2.25, 0);
  lampBulbs.push(pBulb);
  const pLight = new THREE.PointLight(0xffad42, 0, 13, 1.4);
  pLight.position.set(0, 2.1, 0);
  lampLights.push(pLight);

  pos.add(pFloor, pRailBack, kentongan, pRoof, pBulb, pLight);
  scene.add(pos);

  // ==================== 7. LAPANGAN BOLA ====================
  const pitch = shadowify(new THREE.Mesh(new THREE.PlaneGeometry(11.2, 7.2), new THREE.MeshStandardMaterial({ map: tex.pitch, roughness: 0.95 })), false, true);
  pitch.rotation.x = -Math.PI / 2;
  pitch.position.set(-12.0, 0.025, 9.8);
  scene.add(pitch);

  function addGoal(x, z, rotY) {
    const g = new THREE.Group();
    g.position.set(x, 0, z);
    g.rotation.y = rotY;
    const gMat = new THREE.MeshStandardMaterial({ color: 0xfaf6ec, roughness: 0.5 });
    const postL = shadowify(new THREE.Mesh(new THREE.CylinderGeometry(0.08, 0.08, 1.8, 8), gMat));
    postL.position.set(0, 0.9, -1.15);
    const postR = postL.clone(); postR.position.z = 1.15;
    const bar = shadowify(new THREE.Mesh(new THREE.CylinderGeometry(0.08, 0.08, 2.4, 8), gMat));
    bar.rotation.x = Math.PI / 2;
    bar.position.set(0, 1.8, 0);
    const net = new THREE.Mesh(new THREE.BoxGeometry(0.75, 1.75, 2.25), new THREE.MeshBasicMaterial({ color: 0xffffff, wireframe: true, transparent: true, opacity: 0.45 }));
    net.position.set(-0.38, 0.9, 0);
    g.add(postL, postR, bar, net);
    scene.add(g);
  }
  addGoal(-17.1, 9.8, 0);
  addGoal(-6.9, 9.8, Math.PI);

  // Kickable 3D soccer ball
  const ballTex = document.createElement('canvas');
  ballTex.width = 64; ballTex.height = 32;
  const bctx = ballTex.getContext('2d');
  bctx.fillStyle = '#fff'; bctx.fillRect(0, 0, 64, 32);
  bctx.fillStyle = '#222';
  [[10, 10], [32, 8], [52, 12], [20, 24], [44, 24]].forEach(([x, y]) => {
    bctx.beginPath(); bctx.arc(x, y, 5, 0, Math.PI * 2); bctx.fill();
  });
  const ball = shadowify(new THREE.Mesh(
    new THREE.SphereGeometry(0.28, 14, 12),
    new THREE.MeshStandardMaterial({ map: new THREE.CanvasTexture(ballTex), roughness: 0.45 })
  ));
  ball.position.set(-12.0, 0.28, 9.8);
  scene.add(ball);

  // ==================== 8. STREETLAMPS (SIGNATURE NIGHT GLOW!) ====================
  const lampCoords = [
    [-7.8, -2.8], [-1.2, -2.8], [3.6, -2.8], [9.2, -2.8],
    [13.6, -2.2], [4.2, -6.4], [-9.0, 1.8], [-3.4, 6.2]
  ];
  const poleMat = new THREE.MeshStandardMaterial({ color: 0x3b3d42, metalness: 0.5, roughness: 0.55 });
  for (const [lx, lz] of lampCoords) {
    const lGroup = new THREE.Group();
    lGroup.position.set(lx, 0, lz);
    const poleL = shadowify(new THREE.Mesh(new THREE.CylinderGeometry(0.08, 0.12, 3.6, 8), poleMat));
    poleL.position.y = 1.8;
    const arm = shadowify(new THREE.Mesh(new THREE.BoxGeometry(0.1, 0.1, 0.85), poleMat));
    arm.position.set(0, 3.55, 0.35);
    const bulb = new THREE.Mesh(new THREE.SphereGeometry(0.2, 10, 10), new THREE.MeshBasicMaterial({ color: 0xe6edf2 }));
    bulb.position.set(0, 3.38, 0.7);
    lampBulbs.push(bulb);
    const light = new THREE.PointLight(0xffb44c, 0, 12.5, 1.45);
    light.position.set(0, 3.25, 0.7);
    lampLights.push(light);
    lGroup.add(poleL, arm, bulb, light);
    scene.add(lGroup);
  }

  // ==================== 9. TREES, PALMS, BANANAS & ALAS ====================
  function addPalm(x, z, s = 1) {
    const g = new THREE.Group();
    g.position.set(x, 0, z);
    g.scale.setScalar(s);
    const trunk = shadowify(new THREE.Mesh(new THREE.CylinderGeometry(0.18, 0.3, 4.4, 8), new THREE.MeshStandardMaterial({ color: 0x87603e, roughness: 0.9 })));
    trunk.position.y = 2.15;
    trunk.rotation.z = 0.08;
    const crown = new THREE.Group();
    crown.position.set(-0.18, 4.35, 0);
    const frondMat = new THREE.MeshStandardMaterial({ color: 0x3d8c37, roughness: 0.72 });
    for (let i = 0; i < 6; i++) {
      const frond = shadowify(new THREE.Mesh(new THREE.BoxGeometry(2.3, 0.12, 0.55), frondMat));
      const ang = (i / 6) * Math.PI * 2;
      frond.position.set(Math.cos(ang) * 1.05, -0.1, Math.sin(ang) * 1.05);
      frond.rotation.y = -ang;
      frond.rotation.z = -0.25;
      crown.add(frond);
    }
    // Coconuts!
    const cocoMat = new THREE.MeshStandardMaterial({ color: 0x6b4a26, roughness: 0.8 });
    for (let i = 0; i < 3; i++) {
      const c = new THREE.Mesh(new THREE.SphereGeometry(0.16, 8, 8), cocoMat);
      c.position.set(Math.cos(i * 2.1) * 0.28, -0.28, Math.sin(i * 2.1) * 0.28);
      crown.add(c);
    }
    g.add(trunk, crown);
    scene.add(g);
    swayObjects.push({ obj: crown, phase: x + z });
  }

  function addMangoTree(x, z, s = 1, dark = false) {
    const g = new THREE.Group();
    g.position.set(x, 0, z);
    g.scale.setScalar(s);
    const trunk = shadowify(new THREE.Mesh(new THREE.CylinderGeometry(0.24, 0.34, 2.2, 8), darkWoodMat));
    trunk.position.y = 1.1;
    const canopy = new THREE.Group();
    canopy.position.y = 2.6;
    const cMat = new THREE.MeshStandardMaterial({ color: dark ? 0x2a692f : 0x418f38, roughness: 0.82 });
    const cMat2 = new THREE.MeshStandardMaterial({ color: dark ? 0x3b843b : 0x5ca946, roughness: 0.82 });
    const main = shadowify(new THREE.Mesh(new THREE.DodecahedronGeometry(1.45, 1), cMat));
    const side1 = shadowify(new THREE.Mesh(new THREE.DodecahedronGeometry(0.95, 1), cMat2));
    side1.position.set(0.85, -0.2, 0.45);
    const side2 = shadowify(new THREE.Mesh(new THREE.DodecahedronGeometry(0.9, 1), cMat));
    side2.position.set(-0.8, -0.25, -0.35);
    canopy.add(main, side1, side2);
    g.add(trunk, canopy);
    scene.add(g);
    swayObjects.push({ obj: canopy, phase: x * 0.7 - z });
  }

  function addBush(x, z, s = 1) {
    const b = shadowify(new THREE.Mesh(new THREE.DodecahedronGeometry(0.65 * s, 1), new THREE.MeshStandardMaterial({ color: 0x4b993d, roughness: 0.88 })));
    b.scale.set(1.3, 0.78, 1.1);
    b.position.set(x, 0.32 * s, z);
    scene.add(b);
  }

  // Surrounding village palms & shade trees
  addPalm(-17.8, -8.5, 1.08);
  addPalm(-6.8, -11.8, 0.96);
  addPalm(13.5, -10.0, 1.1);
  addPalm(-19.5, 1.2, 1.02);
  addPalm(14.5, 10.2, 1.05);
  addPalm(-19.2, 12.2, 0.95);

  addMangoTree(-16.8, -3.6, 0.92);
  addMangoTree(-1.8, -11.8, 1.08);
  addMangoTree(1.2, -12.6, 0.88);
  addMangoTree(5.2, 11.4, 1.0);
  addMangoTree(11.8, 11.2, 0.94);

  // Dense Alas (Forest edge on the East side!)
  [
    [17.8, -11.5, 1.2], [20.5, -8.5, 1.3], [18.5, -5.8, 1.15],
    [21.2, -2.5, 1.35], [19.0, 1.5, 1.22], [20.8, 5.8, 1.28],
    [18.2, 8.8, 1.15], [21.0, 11.8, 1.25], [17.6, -14.2, 1.1], [22.0, -13.0, 1.3]
  ].forEach(([tx, tz, s]) => addMangoTree(tx, tz, s, true));

  // Entrance sign for Alas
  const alasPost = shadowify(new THREE.Mesh(new THREE.BoxGeometry(0.18, 1.8, 0.18), darkWoodMat));
  alasPost.position.set(16.0, 0.9, -4.0);
  const alasBoard = shadowify(new THREE.Mesh(new THREE.BoxGeometry(1.5, 0.55, 0.12), woodMat));
  alasBoard.position.set(16.0, 1.6, -4.0);
  scene.add(alasPost, alasBoard);

  // Cozy bushes around yards
  [[-15.6, -3.6], [-8.0, -3.6], [0.5, -10.0], [11.8, -8.2], [-4.8, 9.8], [6.0, 4.2], [14.5, 3.8]].forEach(([bx, bz]) => addBush(bx, bz, 0.95));

  // ==================== 10. CHARACTERS, CHICKENS & FIREFLIES ====================
  const player = createChibiCharacter(0xdc4f38, 0x2f5da8, true);
  player.root.position.set(-7.2, 0, -1.2);
  scene.add(player.root);

  const npcBudi = createChibiCharacter(0x3282d6, 0x2f3136, false);
  npcBudi.root.position.set(-10.8, 0, 10.4);
  npcBudi.root.rotation.y = Math.PI * 0.7;
  scene.add(npcBudi.root);

  const npcRaka = createChibiCharacter(0x41a354, 0x3b2c20, false);
  npcRaka.root.position.set(9.4, 0, 1.2);
  npcRaka.root.rotation.y = Math.PI;
  scene.add(npcRaka.root);

  // Chickens
  const chickens = [0xfff6e5, 0xa85b30].map((col, idx) => {
    const g = new THREE.Group();
    const cBody = shadowify(new THREE.Mesh(new THREE.SphereGeometry(0.24, 10, 8), new THREE.MeshStandardMaterial({ color: col, roughness: 0.85 })));
    cBody.scale.set(1.2, 0.9, 0.85);
    cBody.position.y = 0.28;
    const cHead = shadowify(new THREE.Mesh(new THREE.SphereGeometry(0.14, 8, 8), new THREE.MeshStandardMaterial({ color: col, roughness: 0.85 })));
    cHead.position.set(0.22, 0.45, 0);
    const comb = new THREE.Mesh(new THREE.BoxGeometry(0.08, 0.1, 0.06), new THREE.MeshBasicMaterial({ color: 0xd93829 }));
    comb.position.set(0.22, 0.6, 0);
    g.add(cBody, cHead, comb);
    g.position.set(idx === 0 ? -0.5 : 1.0, 0, idx === 0 ? 0.4 : -0.2);
    scene.add(g);
    return { mesh: g, tx: g.position.x, tz: g.position.z, wait: 1 + idx };
  });

  // Floating glowing fireflies (kunang-kunang)
  const fireflyCount = 34;
  const ffPositions = new Float32Array(fireflyCount * 3);
  const ffSeeds = [];
  for (let i = 0; i < fireflyCount; i++) {
    const fx = -16 + Math.random() * 34;
    const fy = 0.7 + Math.random() * 2.2;
    const fz = -10 + Math.random() * 23;
    ffPositions[i * 3] = fx;
    ffPositions[i * 3 + 1] = fy;
    ffPositions[i * 3 + 2] = fz;
    ffSeeds.push({ x: fx, y: fy, z: fz, phase: Math.random() * Math.PI * 2 });
  }
  const ffGeo = new THREE.BufferGeometry();
  ffGeo.setAttribute('position', new THREE.BufferAttribute(ffPositions, 3));
  const ffMat = new THREE.PointsMaterial({ color: 0xffe46b, size: 0.28, transparent: true, opacity: 0 });
  const fireflies = new THREE.Points(ffGeo, ffMat);
  scene.add(fireflies);

  // Tap target glowing ring
  const targetRing = new THREE.Mesh(
    new THREE.RingGeometry(0.32, 0.52, 24),
    new THREE.MeshBasicMaterial({ color: 0xfff3a0, side: THREE.DoubleSide, transparent: true, opacity: 0.85 })
  );
  targetRing.rotation.x = -Math.PI / 2;
  targetRing.position.y = 0.08;
  targetRing.visible = false;
  scene.add(targetRing);

  return {
    pickPlane,
    player,
    npcBudi,
    npcRaka,
    ball,
    chickens,
    waterTex: tex.water,
    flagGroup,
    psShutter,
    psLight,
    lampLights,
    lampBulbs,
    emissiveWindows,
    schoolWindows,
    swayObjects,
    fireflies,
    ffMat,
    ffSeeds,
    targetRing,
    updateGardenVisual
  };
}
