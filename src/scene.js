import * as THREE from '../vendor/three.module.js';

// Every visible surface is made in code. No remote fonts, models, or textures.
const TAU = Math.PI * 2;
const clamp = (x, a, b) => Math.max(a, Math.min(b, x));
const damp = (a, b, dt, speed = 3) => THREE.MathUtils.lerp(a, b, 1 - Math.exp(-speed * dt));
const rng = (seed = 1049) => () => {
  seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
  return seed / 4294967296;
};

const MODES = {
  menu: { day: 0, exposure: 1.03, ambient: .46, moon: 1.5, candle: 5.4 },
  night: { day: 0, exposure: .92, ambient: .32, moon: 1.15, candle: 4.8 },
  'long-night': { day: 0, exposure: 0, ambient: 0, moon: 0, candle: 0 },
  morning: { day: .76, exposure: 1.06, ambient: 1.2, moon: 1.8, candle: .9 },
  ending: { day: 1, exposure: 1.12, ambient: 1.5, moon: 2.2, candle: .65 },
};

export class WatchScene {
  constructor(canvas, { quality = 'high', reducedMotion = false, onError = () => {} } = {}) {
    this.canvas = canvas;
    this.available = false;
    this.quality = quality === 'low' ? 'low' : 'high';
    this.reducedMotion = reducedMotion;
    this.onError = onError;
    this.mode = 'menu';
    this.focus = null;
    this.night = 1;
    this.day = 0;
    this.lanternLevel = .5;
    this.drumHit = 0;
    this.pulses = [];
    this.resources = new Set();
    this.windowMeshes = [];
    this.disposed = false;
    this._errorReported = false;
    this._dirty = true;
    this.random = rng();
    this.cameraLook = new THREE.Vector3(0, 1.22, -10);
    this.lookTarget = new THREE.Vector3(0, 1.22, -10);
    this.nightFog = new THREE.Color('#07121d');
    this.dayFog = new THREE.Color('#92a5a6');
    this.tmpColor = new THREE.Color();

    try {
      this.renderer = new THREE.WebGLRenderer({ canvas, antialias: this.quality !== 'low', alpha: false, powerPreference: this.quality === 'low' ? 'low-power' : 'high-performance' });
      this.renderer.debug.onShaderError = () => {
        this._fail(new Error('当前显卡无法编译场景着色器，已切换文字与声音模式。'));
      };
      this.renderer.outputColorSpace = THREE.SRGBColorSpace;
      this.renderer.toneMapping = THREE.ACESFilmicToneMapping;
      this.renderer.toneMappingExposure = MODES.menu.exposure;
      this.renderer.setClearColor('#060d16', 1);
      this.renderer.shadowMap.enabled = this.quality !== 'low';
      this.renderer.shadowMap.type = THREE.PCFSoftShadowMap;
      this.scene = new THREE.Scene();
      this.scene.fog = new THREE.FogExp2(this.nightFog, .011);
      this.camera = new THREE.PerspectiveCamera(47, 1, .08, 850);
      this.camera.position.set(0, 2.8, 6.3);
      this.camera.lookAt(this.cameraLook);
      this._buildSky();
      this._buildSea();
      this._buildShore();
      this._buildTower();
      this._buildDrum();
      this._buildCandle();
      this._buildLights();
      this._buildDust();
      this.available = true;
      this._onResize = () => this.resize();
      this._onContextLost = (event) => {
        event.preventDefault();
        this._fail(new Error('WebGL 绘图上下文已丢失；文字与声音模式仍可继续。'));
      };
      window.addEventListener('resize', this._onResize, { passive: true });
      canvas.addEventListener('webglcontextlost', this._onContextLost);
      this.resize();
      this.update(0, 0);
    } catch (error) {
      this._fail(error);
    }
  }

  _fail(error) {
    if (this._errorReported || this.disposed) return;
    this._errorReported = true;
    this.available = false;
    this.onError(error);
    // Shader callbacks run inside render(); wait until that call has unwound.
    queueMicrotask(() => this.dispose());
  }

  _keep(resource) { this.resources.add(resource); return resource; }
  _mat(color, extra = {}) { return this._keep(new THREE.MeshStandardMaterial({ color, roughness: .9, ...extra })); }
  _mesh(geometry, material, parent = this.scene) {
    const mesh = new THREE.Mesh(this._keep(geometry), material);
    mesh.castShadow = true;
    mesh.receiveShadow = true;
    parent.add(mesh);
    return mesh;
  }
  _box(size, position, material, parent = this.scene) {
    const mesh = this._mesh(new THREE.BoxGeometry(...size), material, parent);
    mesh.position.set(...position);
    return mesh;
  }
  _beam(from, to, radius, material, parent = this.scene) {
    const a = new THREE.Vector3(...from), b = new THREE.Vector3(...to);
    const difference = b.clone().sub(a);
    const mesh = this._mesh(new THREE.CylinderGeometry(radius, radius * 1.04, difference.length(), 7), material, parent);
    mesh.position.copy(a.add(b).multiplyScalar(.5));
    mesh.quaternion.setFromUnitVectors(new THREE.Vector3(0, 1, 0), difference.normalize());
    return mesh;
  }
  _texture(kind) {
    const canvas = document.createElement('canvas');
    canvas.width = canvas.height = kind === 'glow' ? 128 : 256;
    const ctx = canvas.getContext('2d');
    const random = rng(kind === 'leather' ? 52 : 94);
    const size = canvas.width;
    if (kind === 'glow') {
      const glow = ctx.createRadialGradient(size / 2, size / 2, 0, size / 2, size / 2, size / 2);
      glow.addColorStop(0, 'rgba(255,235,173,.85)');
      glow.addColorStop(.12, 'rgba(255,190,90,.45)');
      glow.addColorStop(.34, 'rgba(244,132,52,.11)');
      glow.addColorStop(1, 'rgba(229,111,28,0)');
      ctx.fillStyle = glow;
      ctx.fillRect(0, 0, size, size);
    } else if (kind === 'leather') {
      const leather = ctx.createRadialGradient(117, 110, 4, 128, 128, 152);
      leather.addColorStop(0, '#d2ba87');
      leather.addColorStop(.5, '#bca374');
      leather.addColorStop(1, '#806549');
      ctx.fillStyle = leather;
      ctx.fillRect(0, 0, size, size);
      for (let i = 0; i < 5500; i++) {
        ctx.fillStyle = `rgba(${random() > .5 ? '45,29,17' : '239,218,173'},${random() * .065})`;
        ctx.fillRect(random() * size, random() * size, random() * 3 + .3, random() * 2 + .3);
      }
      ctx.strokeStyle = 'rgba(78,49,25,.13)';
      ctx.lineWidth = 1.5;
      [105, 111, 117].forEach((r) => { ctx.beginPath(); ctx.arc(128, 128, r, 0, TAU); ctx.stroke(); });
      // A worn central striking area, not an emblem or modern decal.
      const wear = ctx.createRadialGradient(129, 130, 0, 129, 130, 48);
      wear.addColorStop(0, 'rgba(70,47,26,.16)');
      wear.addColorStop(1, 'rgba(70,47,26,0)');
      ctx.fillStyle = wear; ctx.fillRect(0, 0, size, size);
    } else if (kind === 'wood') {
      ctx.fillStyle = '#514136'; ctx.fillRect(0, 0, size, size);
      for (let i = 0; i < 330; i++) {
        const y = random() * size;
        ctx.strokeStyle = `rgba(${random() > .5 ? '16,12,8' : '177,147,110'},${random() * .16})`;
        ctx.lineWidth = random() * 1.5 + .3;
        ctx.beginPath(); ctx.moveTo(0, y);
        ctx.bezierCurveTo(75, y + random() * 4, 166, y - random() * 5, size, y + random() * 3);
        ctx.stroke();
      }
    } else {
      ctx.fillStyle = '#737671'; ctx.fillRect(0, 0, size, size);
      for (let i = 0; i < 8000; i++) {
        const tone = random() > .5 ? '205,211,201' : '17,24,24';
        ctx.fillStyle = `rgba(${tone},${random() * .12})`;
        ctx.fillRect(random() * size, random() * size, random() * 5 + .5, random() * 3 + .5);
      }
      for (let i = 0; i < 9; i++) {
        ctx.strokeStyle = 'rgba(26,39,33,.12)';
        ctx.beginPath(); ctx.moveTo(random() * size, random() * size);
        ctx.lineTo(random() * size, random() * size); ctx.stroke();
      }
    }
    const texture = this._keep(new THREE.CanvasTexture(canvas));
    texture.colorSpace = THREE.SRGBColorSpace;
    texture.wrapS = texture.wrapT = THREE.RepeatWrapping;
    return texture;
  }

  _buildSky() {
    this.skyMaterial = this._keep(new THREE.ShaderMaterial({
      side: THREE.BackSide,
      depthWrite: false,
      uniforms: { uDay: { value: 0 } },
      vertexShader: `varying vec3 vDirection; void main(){ vDirection=position; gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.); }`,
      fragmentShader: `
        varying vec3 vDirection; uniform float uDay;
        void main(){
          float y=normalize(vDirection).y;
          float h=smoothstep(-.06,.72,y);
          vec3 night=mix(vec3(.028,.060,.080),vec3(.003,.012,.029),h);
          vec3 dawn=mix(vec3(.63,.55,.43),vec3(.14,.26,.34),h);
          float band=exp(-pow((y-.035)*9.,2.));
          dawn+=vec3(.14,.085,.02)*band;
          gl_FragColor=vec4(mix(night,dawn,uDay),1.);
          #include <tonemapping_fragment>
          #include <colorspace_fragment>
        }`,
    }));
    const sky = this._mesh(new THREE.SphereGeometry(420, 32, 20), this.skyMaterial);
    sky.castShadow = false; sky.receiveShadow = false;
    const starVertices = [];
    for (let i = 0; i < 430; i++) {
      const angle = this.random() * TAU;
      const elevation = .12 + this.random() * 1.2;
      starVertices.push(Math.cos(angle) * Math.cos(elevation) * 320, Math.sin(elevation) * 320, Math.sin(angle) * Math.cos(elevation) * 320);
    }
    const starGeometry = this._keep(new THREE.BufferGeometry());
    starGeometry.setAttribute('position', new THREE.Float32BufferAttribute(starVertices, 3));
    this.starMaterial = this._keep(new THREE.PointsMaterial({ color: '#bed4df', size: .32, transparent: true, opacity: .55, fog: false, depthWrite: false, sizeAttenuation: true }));
    this.stars = new THREE.Points(starGeometry, this.starMaterial);
    this.scene.add(this.stars);
    this.moonMaterial = this._keep(new THREE.MeshBasicMaterial({ color: '#b8c6c7', fog: false, transparent: true, opacity: .88 }));
    this.moon = this._mesh(new THREE.SphereGeometry(3.9, 32, 24), this.moonMaterial);
    this.moon.position.set(42, 40, -210);
    this.moon.castShadow = false;
    this.moonHalo = new THREE.Sprite(this._keep(new THREE.SpriteMaterial({ map: this._texture('glow'), color: '#91adbd', transparent: true, opacity: .2, blending: THREE.AdditiveBlending, depthWrite: false, fog: false })));
    this.moonHalo.position.copy(this.moon.position);
    this.moonHalo.scale.set(29, 29, 1);
    this.scene.add(this.moonHalo);
  }

  _buildSea() {
    this.seaMaterial = this._keep(new THREE.ShaderMaterial({
      uniforms: {
        uTime: { value: 0 }, uDay: { value: 0 },
        uFog: { value: this.nightFog.clone() },
        uMoon: { value: new THREE.Vector3(42, 40, -210) },
      },
      vertexShader: `
        uniform float uTime; varying vec3 vWorld; varying float vHeight;
        void main(){
          vec3 p=position;
          p.z+=sin(p.x*.084+uTime*.48)*.23 + sin(p.y*.13-uTime*.54+p.x*.025)*.18;
          vec4 world=modelMatrix*vec4(p,1.); vWorld=world.xyz; vHeight=p.z;
          gl_Position=projectionMatrix*viewMatrix*world;
        }`,
      fragmentShader: `
        uniform float uTime; uniform float uDay; uniform vec3 uFog; uniform vec3 uMoon;
        varying vec3 vWorld; varying float vHeight;
        float wave(vec2 p){
          return sin(p.x*.42+p.y*.30+uTime*.70)*.40
            +sin(p.x*.81-p.y*.25-uTime*.96)*.24
            +sin(p.x*1.72+p.y*.68+uTime*.54)*.13
            +sin(p.x*3.61-p.y*1.17-uTime*.85)*.06;
        }
        void main(){
          vec2 p=vWorld.xz;
          float w=wave(p);
          vec3 normal=normalize(vec3(w-wave(p+vec2(.25,0.)),.82,w-wave(p+vec2(0.,.25))));
          vec3 view=normalize(cameraPosition-vWorld);
          vec3 light=normalize(uMoon-vWorld);
          float fresnel=pow(1.-max(dot(normal,view),0.),3.);
          float glint=pow(max(dot(normal,normalize(light+view)),0.),120.);
          float streak=pow(max(dot(normal,normalize(light+view)),0.),23.);
          vec3 night=mix(vec3(.008,.028,.041),vec3(.022,.068,.088),fresnel);
          night+=vec3(.17,.22,.23)*glint + vec3(.018,.037,.042)*streak;
          vec3 dawn=mix(vec3(.055,.13,.16),vec3(.24,.34,.35),fresnel);
          dawn+=vec3(.5,.34,.14)*glint + vec3(.08,.075,.045)*streak;
          vec3 color=mix(night,dawn,uDay);
          color+=max(0.,w-.43)*mix(vec3(.013,.022,.026),vec3(.032,.04,.037),uDay);
          float distanceToEye=length(cameraPosition-vWorld);
          float mist=1.-exp(-pow(distanceToEye*.007,1.65));
          color=mix(color,uFog,clamp(mist,0.,.95));
          gl_FragColor=vec4(color,1.);
          #include <tonemapping_fragment>
          #include <colorspace_fragment>
        }`,
    }));
    this.sea = this._mesh(new THREE.PlaneGeometry(900, 900, 96, 96), this.seaMaterial);
    this.sea.rotation.x = -Math.PI / 2;
    this.sea.position.set(0, -.9, -300);
    this.sea.castShadow = false; this.sea.receiveShadow = false;
    this.sea.frustumCulled = false;
  }

  _buildShore() {
    const rockMaterial = this._mat('#1c2a2c', { flatShading: true });
    const closeRockMaterial = this._mat('#303934', { flatShading: true });
    const distantRockMaterial = this._mat('#13242a', { flatShading: true });
    for (let i = 0; i < 24; i++) {
      const rock = this._mesh(new THREE.DodecahedronGeometry(1, 0), i < 7 ? closeRockMaterial : rockMaterial);
      const n = i / 24;
      rock.position.set(-11 - n * 25 + this.random() * 3, -.3 + this.random() * 1.1, -5 - n * 34);
      rock.scale.set(2.4 + this.random() * 2.5, 1.1 + this.random() * 1.6, 2.3 + this.random() * 4);
      rock.rotation.set(this.random(), this.random() * TAU, this.random() * .3);
      rock.castShadow = false;
    }
    for (let i = 0; i < 9; i++) {
      const island = this._mesh(new THREE.DodecahedronGeometry(1, 0), distantRockMaterial);
      island.position.set(42 + i * 8, -.8, -128 - this.random() * 18);
      island.scale.set(13 + this.random() * 13, 3 + this.random() * 6, 9 + this.random() * 10);
      island.castShadow = false;
    }
    const houseMat = this._mat('#48504a');
    const roofMat = this._mat('#172326');
    for (let i = 0; i < 14; i++) {
      const x = -18 - (i % 5) * 4.5 + this.random();
      const z = -15 - Math.floor(i / 5) * 5 - this.random() * 4;
      const y = .3 + this.random() * 1.3;
      this._box([2.4, 2.1, 2.1], [x, y + 1, z], houseMat);
      const roof = this._mesh(new THREE.CylinderGeometry(0, 1.95, 1.15, 4, 1), roofMat);
      roof.rotation.y = Math.PI / 4; roof.scale.z = 1.15;
      roof.position.set(x, y + 2.5, z);
      const windowMat = this._keep(new THREE.MeshBasicMaterial({ color: '#ba7b36', transparent: true, opacity: .6, fog: true }));
      const windowMesh = this._box([.34, .52, .025], [x - .4, y + 1.05, z + 1.065], windowMat);
      windowMesh.castShadow = false;
      this.windowMeshes.push(windowMesh);
    }
    // Sparse fishing lights never identify whether a night is safe.
    this.fishingLights = [];
    for (const [x, z] of [[-9, -85], [12, -112], [29, -76]]) {
      const light = this._mesh(new THREE.SphereGeometry(.075, 6, 4), this._keep(new THREE.MeshBasicMaterial({ color: '#c99852', transparent: true, opacity: .32, fog: false })));
      light.position.set(x, .15, z); light.castShadow = false;
      this.fishingLights.push(light);
    }
  }

  _buildTower() {
    const stoneTexture = this._texture('stone');
    const stoneMaterials = Array.from({ length: 6 }, (_, i) => this._mat(new THREE.Color().setHSL(.13, .045, .28 + i * .023), { map: stoneTexture }));
    const timber = this._mat('#493729', { map: this._texture('wood') });
    const iron = this._mat('#141b1c', { metalness: .62, roughness: .62 });
    this.timber = timber; this.iron = iron;
    for (let row = 0; row < 3; row++) {
      for (let column = -9; column < 10; column++) {
        const width = 1.18;
        const stone = this._box([width, .34, .94], [column * 1.21 + (row % 2) * .61, .17 + row * .36, -1.55], stoneMaterials[Math.floor(this.random() * stoneMaterials.length)]);
        stone.rotation.z = (this.random() - .5) * .01;
      }
    }
    for (let i = -7; i <= 7; i++) {
      if (i % 3 === 0) continue;
      this._box([1.11, .39, 1.03], [i * 1.6, 1.26, -1.55], stoneMaterials[(i + 12) % stoneMaterials.length]);
    }
    this._box([24, .12, 1.09], [0, 1.075, -1.55], stoneMaterials[2]);
    for (let i = -12; i <= 12; i++) {
      this._box([.66, .11, 8], [i * .685, -.075, 2.9], timber);
    }
    this._box([24, 3, 1], [0, -1.45, -1.65], stoneMaterials[1]);
    // Timber ends frame the view like the inside of a coastal watch shelter.
    for (const x of [-5.5, 5.5]) {
      this._box([.28, 5.1, .28], [x, 2.45, -.28], timber);
      this._box([.42, .34, .42], [x, .16, -.28], stoneMaterials[0]);
    }
    this._box([12, .23, .32], [0, 5, -.28], timber);
    // A low, roughly joined table supports the solitary candle.
    this._box([2.2, .13, 1.25], [-2.75, 1.05, 1.75], timber);
    for (const x of [-3.58, -1.92]) for (const z of [1.29, 2.21]) {
      this._box([.1, 1.05, .1], [x, .48, z], timber);
    }
    this._box([1.95, .08, .1], [-2.75, .35, 2.21], timber);
    // Closed record book and two water-darkened bamboo slips.
    const paper = this._mat('#98846a');
    const book = this._box([.65, .06, .43], [-2.11, 1.16, 1.74], paper);
    book.rotation.y = -.18;
    const cover = this._box([.68, .015, .46], [-2.11, 1.2, 1.74], this._mat('#3d4642'));
    cover.rotation.y = -.18;
    this._beam([-2.43, 1.21, 1.65], [-2.42, 1.21, 1.86], .008, timber);
  }

  _buildDrum() {
    this.drumRoot = new THREE.Group();
    this.drumRoot.position.set(2.22, 1.38, 1.03);
    this.drumRoot.rotation.set(-.19, -.29, -.025);
    this.scene.add(this.drumRoot);
    const lacquer = this._mat('#632f24', { roughness: .65 });
    const leather = this._mat('#e6d3a7', { map: this._texture('leather'), roughness: .94 });
    const edge = this._mat('#38251c', { roughness: .82 });
    const brass = this._mat('#927142', { metalness: .7, roughness: .55 });
    const rope = this._mat('#887450');
    const body = this._mesh(new THREE.CylinderGeometry(.86, .86, .81, 48, 1, true), lacquer, this.drumRoot);
    body.rotation.x = Math.PI / 2;
    for (const z of [-.415, .415]) {
      const skin = this._mesh(new THREE.CircleGeometry(.842, 64), leather, this.drumRoot);
      skin.position.z = z;
      if (z < 0) skin.rotation.y = Math.PI;
      const rim = this._mesh(new THREE.TorusGeometry(.85, .046, 8, 64), edge, this.drumRoot);
      rim.position.z = z;
      const seam = this._mesh(new THREE.TorusGeometry(.79, .011, 5, 64), rope, this.drumRoot);
      seam.position.z = z + Math.sign(z) * .009;
      for (let i = 0; i < 28; i++) {
        const angle = i / 28 * TAU;
        const nail = this._mesh(new THREE.SphereGeometry(.022, 6, 4), brass, this.drumRoot);
        nail.position.set(Math.cos(angle) * .834, Math.sin(angle) * .834, z + Math.sign(z) * .041);
        nail.scale.z = .55;
      }
    }
    for (let i = 0; i < 16; i++) {
      const a = i / 16 * TAU, b = (i + .6) / 16 * TAU;
      this._beam([Math.cos(a) * .867, Math.sin(a) * .867, -.34], [Math.cos(b) * .867, Math.sin(b) * .867, .34], .013, rope, this.drumRoot);
    }
    // The drum rests in a dark wooden trestle, not suspended in space.
    const stand = new THREE.Group();
    stand.position.set(2.22, 0, 1.03);
    stand.rotation.y = -.29;
    this.scene.add(stand);
    for (const x of [-.66, .66]) {
      this._beam([x, .04, -.53], [x, 1.2, .1], .078, this.timber, stand);
      this._beam([x, .04, .57], [x, 1.2, -.08], .078, this.timber, stand);
    }
    this._box([1.67, .13, .15], [0, .55, .36], this.timber, stand);
    this._box([1.67, .13, .15], [0, .55, -.36], this.timber, stand);
    this._beam([-.83, .45, .43], [.83, .9, .43], .028, this.timber, stand);
    const stickMat = this._mat('#a28458');
    this.stick = this._beam([1.23, 1.1, 2.05], [2.13, 1.4, 1.93], .027, stickMat);
    const mallet = this._mesh(new THREE.SphereGeometry(.064, 12, 8), stickMat);
    mallet.position.set(2.13, 1.4, 1.93); mallet.scale.set(1.2, .75, .8);
    this.secondStick = this._beam([1.32, 1.1, 1.99], [2.02, 1.25, 2.17], .023, stickMat);
  }

  _buildCandle() {
    this.candle = new THREE.Group();
    this.candle.position.set(-3.08, 1.13, 1.62);
    this.scene.add(this.candle);
    const holder = this._mat('#63553e', { metalness: .76, roughness: .62 });
    const wax = this._mat('#c4ad78', { roughness: .94 });
    const base = this._mesh(new THREE.CylinderGeometry(.23, .2, .04, 24), holder, this.candle);
    base.position.y = .015;
    const cup = this._mesh(new THREE.TorusGeometry(.18, .026, 6, 24), holder, this.candle);
    cup.rotation.x = Math.PI / 2; cup.position.y = .058;
    const candle = this._mesh(new THREE.CylinderGeometry(.067, .085, .34, 16), wax, this.candle);
    candle.position.y = .2;
    for (let i = 0; i < 6; i++) {
      const drip = this._mesh(new THREE.SphereGeometry(.024, 6, 5), wax, this.candle);
      const a = i / 6 * TAU;
      drip.position.set(Math.cos(a) * .064, .24 + this.random() * .09, Math.sin(a) * .064);
      drip.scale.set(.6, 2 + this.random() * 2, .6);
    }
    this._beam([0, .37, 0], [0, .405, .005], .006, this.iron, this.candle);
    this.flame = this._mesh(new THREE.SphereGeometry(.04, 10, 10), this._keep(new THREE.MeshBasicMaterial({ color: '#ffb658' })), this.candle);
    this.flame.position.y = .44;
    this.flame.scale.set(.62, 1.9, .62);
    this.flame.castShadow = false;
    const core = this._mesh(new THREE.SphereGeometry(.018, 8, 6), this._keep(new THREE.MeshBasicMaterial({ color: '#fff3c1' })), this.flame);
    core.position.y = -.015;
    this.candleGlow = new THREE.Sprite(this._keep(new THREE.SpriteMaterial({ map: this._texture('glow'), color: '#ffd494', transparent: true, opacity: .75, blending: THREE.AdditiveBlending, depthWrite: false })));
    this.candleGlow.position.set(-3.08, 1.59, 1.62);
    this.candleGlow.scale.set(1.45, 1.45, 1);
    this.scene.add(this.candleGlow);
    // A curved iron wind guard lends the single flame a recognizable silhouette.
    this._beam([-.14, .04, -.13], [-.14, .7, -.13], .013, holder, this.candle);
    this._beam([.14, .04, -.13], [.14, .7, -.13], .013, holder, this.candle);
    this._beam([-.14, .7, -.13], [.14, .7, -.13], .013, holder, this.candle);
  }

  _buildLights() {
    this.hemisphere = new THREE.HemisphereLight('#87a9bf', '#31291f', MODES.menu.ambient);
    this.scene.add(this.hemisphere);
    this.moonLight = new THREE.DirectionalLight('#99b2c5', MODES.menu.moon);
    this.moonLight.position.set(15, 25, -35);
    this.scene.add(this.moonLight);
    this.candleLight = new THREE.PointLight('#ffac57', MODES.menu.candle, 10, 2);
    this.candleLight.position.set(-3.08, 1.7, 1.62);
    this.candleLight.castShadow = true;
    this.candleLight.shadow.mapSize.set(512, 512);
    this.candleLight.shadow.camera.near = .08;
    this.candleLight.shadow.camera.far = 10;
    this.candleLight.shadow.bias = -.002;
    this.candleLight.shadow.normalBias = .025;
    this.scene.add(this.candleLight);
    // Reflected candle light makes the leather and studs readable without a spotlight.
    this.bounceLight = new THREE.PointLight('#d19b5e', 2.1, 8, 2);
    this.bounceLight.position.set(.9, 2.8, 3.5);
    this.scene.add(this.bounceLight);
    this.dawnLight = new THREE.DirectionalLight('#e9bb7c', 0);
    this.dawnLight.position.set(-28, 9, -30);
    this.scene.add(this.dawnLight);
  }

  _buildDust() {
    const positions = [];
    for (let i = 0; i < 45; i++) positions.push(-3.5 + this.random() * 4.8, .3 + this.random() * 3.2, -1 + this.random() * 4.5);
    const geometry = this._keep(new THREE.BufferGeometry());
    geometry.setAttribute('position', new THREE.Float32BufferAttribute(positions, 3));
    this.dustMaterial = this._keep(new THREE.PointsMaterial({ color: '#bfa177', size: .012, transparent: true, opacity: .3, depthWrite: false }));
    this.dust = new THREE.Points(geometry, this.dustMaterial);
    this.scene.add(this.dust);
  }

  setMode(mode) {
    if (!(mode in MODES)) return;
    this.mode = mode;
    this._dirty = true;
    if (mode !== 'night') {
      for (const pulse of this.pulses) this._removePulse(pulse);
      this.pulses.length = 0;
      this.drumHit = 0;
    }
    if (mode === 'long-night' && this.available) {
      this.renderer.setClearColor('#000000', 1);
      this.renderer.clear(true, true, true);
      this._dirty = false;
    }
    if (mode === 'menu') this.setFocus(null);
  }

  setFocus(direction = null) {
    this.focus = direction;
    this._dirty = true;
    const look = {
      sea: [0, 1.22, -10], east: [3.2, 1.25, -10],
      west: [-3.2, 1.18, -10], town: [-4.3, .82, -7],
    }[direction] || [0, 1.22, -10];
    this.lookTarget.set(...look);
    if (this.reducedMotion) this.cameraLook.copy(this.lookTarget);
  }

  setNight(number) {
    this.night = clamp(Number(number) || 1, 1, 9);
    this._dirty = true;
    if (this.fishingLights) this.fishingLights.forEach((light, i) => { light.material.opacity = .22 + ((this.night * 7 + i * 3) % 5) * .026; });
  }

  setLanterns(number = .5) { this.lanternLevel = clamp(Number(number) || 0, 0, 1); this._dirty = true; }

  setQuality(quality) {
    this.quality = quality === 'low' ? 'low' : 'high';
    this._dirty = true;
    if (!this.available) return;
    this.renderer.shadowMap.enabled = this.quality !== 'low';
    this.dust.visible = this.quality !== 'low';
    this.resize();
  }

  setReducedMotion(value) { this.reducedMotion = Boolean(value); this._dirty = true; }

  strikeDrum() {
    // A strike heard during the black long-night must not replay at dawn.
    this.drumHit = this.mode === 'long-night' ? 0 : 1;
    this._dirty = true;
  }

  pulse(direction, intensity = 1) {
    if (!this.available || this.mode !== 'night' || this.reducedMotion) return;
    const positions = { sea: [0, -.3, -32], east: [17, -.3, -25], west: [-15, -.3, -21], town: [-13, .7, -9] };
    const material = this._keep(new THREE.MeshBasicMaterial({ color: '#91a6b0', transparent: true, opacity: 0, depthWrite: false, fog: true, side: THREE.DoubleSide }));
    const ring = this._mesh(new THREE.RingGeometry(.8, .83, 48), material);
    ring.rotation.x = -Math.PI / 2;
    ring.position.set(...(positions[direction] || positions.sea));
    ring.castShadow = false;
    this.pulses.push({ ring, age: 0, strength: clamp(intensity, 0, 1) });
    if (this.pulses.length > 8) this._removePulse(this.pulses.shift());
  }

  _removePulse(pulse) {
    this.scene.remove(pulse.ring);
    this.resources.delete(pulse.ring.geometry);
    this.resources.delete(pulse.ring.material);
    pulse.ring.geometry.dispose(); pulse.ring.material.dispose();
  }

  resize() {
    if (!this.available) return;
    const rect = this.canvas.getBoundingClientRect();
    const width = Math.max(1, Math.round(rect.width || window.innerWidth));
    const height = Math.max(1, Math.round(rect.height || window.innerHeight));
    const aspect = width / height;
    const ratio = Math.min(window.devicePixelRatio || 1, this.quality === 'low' ? 1 : 1.65);
    const sizeKey = `${width}:${height}:${ratio}`;
    if (this._sizeKey === sizeKey) return;
    this._sizeKey = sizeKey;
    this._dirty = true;
    this.renderer.setPixelRatio(ratio);
    this.renderer.setSize(width, height, false);
    this.camera.aspect = aspect;
    this.camera.fov = aspect < .8 ? 61 : aspect < 1.1 ? 53 : 47;
    this.camera.position.z = aspect < .8 ? 8.6 : 6.3;
    this.camera.updateProjectionMatrix();
  }

  update(dt = 0, elapsed = 0) {
    if (!this.available || this.disposed) return;
    const step = clamp(dt, 0, .1);
    if (!step && !this._dirty) return;
    if (this.mode === 'long-night') {
      this.renderer.setClearColor('#000000', 1);
      this.renderer.clear(true, true, true);
      this._dirty = false;
      return;
    }
    const target = MODES[this.mode] || MODES.menu;
    const time = this.reducedMotion ? 0 : elapsed;
    this.day = damp(this.day, target.day, step, .85);
    this.renderer.toneMappingExposure = damp(this.renderer.toneMappingExposure, target.exposure, step, 2);
    this.skyMaterial.uniforms.uDay.value = this.day;
    this.seaMaterial.uniforms.uDay.value = this.day;
    this.seaMaterial.uniforms.uTime.value = time;
    this.scene.fog.color.copy(this.nightFog).lerp(this.dayFog, this.day);
    this.seaMaterial.uniforms.uFog.value.copy(this.scene.fog.color);
    this.hemisphere.intensity = damp(this.hemisphere.intensity, target.ambient, step);
    this.moonLight.intensity = damp(this.moonLight.intensity, target.moon, step);
    this.moonLight.color.set('#99b2c5').lerp(this.tmpColor.set('#d3d1b6'), this.day);
    this.dawnLight.intensity = this.day * 1.3;
    const flicker = this.reducedMotion ? 1 : 1 + Math.sin(time * 9.7) * .045 + Math.sin(time * 14.2 + 1) * .026;
    this.candleLight.intensity = damp(this.candleLight.intensity, target.candle * flicker, step, 12);
    this.bounceLight.intensity = damp(this.bounceLight.intensity, this.mode === 'night' ? 1.65 : 2.1, step);
    this.flame.scale.y = 1.9 * flicker;
    this.flame.rotation.z = Math.sin(time * 4.7) * .09;
    this.candleGlow.material.opacity = (.72 - this.day * .38) * flicker;
    this.moonMaterial.opacity = .88 * (1 - this.day);
    this.moonHalo.material.opacity = .2 * (1 - this.day);
    this.starMaterial.opacity = .55 * (1 - this.day);
    this.dustMaterial.opacity = .26 - this.day * .1;
    if (!this.reducedMotion) {
      this.dust.rotation.y = Math.sin(time * .025) * .04;
      this.dust.position.y = Math.sin(time * .1) * .08;
    }
    this.windowMeshes.forEach((mesh, i) => {
      const alive = this.lanternLevel > (i + .2) / this.windowMeshes.length;
      mesh.material.opacity = alive ? .44 + (1 - this.day) * .23 : .045;
      mesh.visible = alive || this.day < .4;
    });
    this.drumHit = Math.max(0, this.drumHit - step * 2.7);
    const shake = this.reducedMotion ? 0 : Math.sin(this.drumHit * 48) * this.drumHit * .015;
    this.drumRoot.rotation.x = -.19 + shake;
    this.drumRoot.position.z = 1.03 + shake * .5;
    this.cameraLook.lerp(this.lookTarget, this.reducedMotion ? 1 : 1 - Math.exp(-step * 2.5));
    this.camera.lookAt(this.cameraLook);
    for (let i = this.pulses.length - 1; i >= 0; i--) {
      const pulse = this.pulses[i];
      pulse.age += step;
      if (pulse.age > 2.8) { this._removePulse(pulse); this.pulses.splice(i, 1); continue; }
      pulse.ring.scale.setScalar(1 + pulse.age * 3.1);
      pulse.ring.material.opacity = Math.sin(pulse.age / 2.8 * Math.PI) * .12 * pulse.strength;
    }
    try {
      this.renderer.render(this.scene, this.camera);
      this._dirty = false;
    } catch (error) {
      this._fail(error);
    }
  }

  dispose() {
    if (this.disposed) return;
    this.disposed = true;
    window.removeEventListener('resize', this._onResize);
    if (this.canvas && this._onContextLost) this.canvas.removeEventListener('webglcontextlost', this._onContextLost);
    this.resources.forEach((resource) => { if (resource.dispose) resource.dispose(); });
    this.resources.clear();
    if (this.renderer) this.renderer.dispose();
    this.available = false;
  }
}
