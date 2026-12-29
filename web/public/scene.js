// Render the same landscape texture used by the static site. All lighting and
// water coordinates follow its crop, including the off-centre moon on phones.
const shoreline = .818;
const landscapeShader = `#version 300 es
precision highp float;
uniform sampler2D landscape;
uniform vec2 crop;       // left edge and visible fraction of the source
uniform float aspect;    // full image width in units of scene height
uniform float time;
uniform vec3 focus;      // pointer in image coordinates, response strength
uniform vec4 dusk;       // transition origin, progress toward midnight, direction
uniform vec4 pulses[4];  // centre, age in seconds, strength
in vec2 screen;
out vec4 pixel;
const float shore = ${shoreline};

float hash(float x) {
  x = fract(x * .1031);
  x *= x + 33.33;
  return fract(x * (x + x));
}
float noise(float x) {
  return mix(hash(floor(x)), hash(floor(x) + 1.), smoothstep(0., 1., fract(x)));
}
float bell(float x) { return exp2(-x * x); }

// Short, irregular wind waves. The water has more structure across the
// direction of travel than along the crests.
float surface(vec2 point) {
  float row = floor(point.y);
  return mix(noise(point.x + 31. * row), noise(point.x + 31. * (row + 1.)),
             smoothstep(0., 1., fract(point.y))) - .5;
}

// The lower folds are sharp, with taller diffuse violet rays above them.
// Project each sheet at a different depth so they part as the view moves.
vec3 aurora(vec2 uv) {
  vec3 radiance = vec3(0.);
  float dx = (uv.x - focus.x) * aspect;
  float pull = focus.z * bell(dx * 3.);
  for (int i = 0; i < 3; ++i) {
    float layer = float(i);
    float x = (uv.x - .5) * aspect + (.48 - uv.y) * (.05 + dx * .32);
    float phase = 7.3 + x * (2.5 + layer * .6) + layer * 13. + time * (.055 + layer * .016);
    phase += .14 * noise(phase * 2. - time * .13) + pull * dx * .38;
    float fold = sin(phase * 4. + 1.75 * noise(phase * 2.6));
    float base = .49 + layer * .085 + .062 * fold + (noise(phase * 4.7) - .5) * .048;
    base += pull * (focus.y - .55) * .52;
    float h = base - uv.y;
    float rays = .36 + .34 * noise(phase * 27.) + .30 * noise(phase * 110.);
    float density = (.28 + noise(phase * 4.)) * mix(rays, .58, smoothstep(.04, .28, h));
    float edge = smoothstep(-.026, .018, h) * exp(-max(0., h) * 9.);
    vec3 hue = mix(vec3(.06, 1., .82), vec3(.48, .28, 1.), smoothstep(-.02, .16, h + .035 * layer));
    radiance += hue * density * (edge + .21 * bell(h * 7.));
  }
  return radiance * (.22 + pull * 1.1);
}

// Stable star positions, with a few bright stars among faint pinpoints.
float stars(vec2 p, float scale) {
  vec2 cell = floor(p * scale);
  float seed = dot(cell, vec2(1., 263.));
  float brightness = hash(seed);
  vec2 center = .1 + .8 * vec2(hash(seed + 12.4), hash(seed - 49.8));
  float r = length(fract(p * scale) - center) / scale;
  return pow(brightness, 7.) * (.76 + .24 * sin(time * 1.55 + seed))
    * (bell(r * 1320.) + .14 * bell(r * 365.));
}

vec3 starfield(vec2 uv) {
  vec2 p = vec2((uv.x - .5) * aspect, uv.y);
  // Clouds of stars split by a winding dark dust lane.
  float dust = surface(p * 12.) + .54 * surface(p * 28.) + .30 * surface(p * 74.);
  float lane = p.x + .46 * p.y - .103 + .08 * dust;
  float band = bell(lane * 6.) * (1. - .8 * bell(lane * 30.));
  float glow = band * max(0., .6 + dust + .45 * surface(p * 218.));
  float points = stars(p, 33.) + stars(p, 124.) * (.23 + .58 * band);
  return vec3(.17, .19, .36) * glow + vec3(.88, .92, 1.) * points;
}

vec3 moonlight(vec3 color) {
  float silver = dot(color, vec3(.38, .36, .12));
  return vec3(.54, .75, 1.05) * silver + vec3(.0, .01, .07);
}

vec3 water(vec2 uv, vec3 original, float night) {
  // Preserve the dark trees, shoreline and rocks in front of the water.
  float lake = smoothstep(.135, .27, original.b) * smoothstep(shore, shore + .009, uv.y);
  vec3 still = mix(original, moonlight(original), night * smoothstep(.08, .25, original.b));
  if (lake < .001) return still;
  float depth = uv.y - shore;
  float x = uv.x * aspect;
  float wind = surface(vec2(x * 18. + time * .29, depth * 315. + time * .8));
  float chop = surface(vec2(x * 42. - time * .34, depth * 167. - time * 1.3));
  vec2 slope = vec2(wind * .08, wind * .26 + chop * .14);
  // Waves travel in the plane of the lake. Projecting depth into the distance
  // compresses the rings at the far shore. Their slopes steer reflected light.
  for (int i = 0; i < 4; ++i) {
    vec4 p = pulses[i];
    vec2 delta = vec2(x - p.x * aspect, (uv.y - p.y) / (.12 + depth * 2.));
    float radius = length(delta);
    float front = radius - p.z * .43;
    float packet = bell((front + .065) * 8.) * smoothstep(0., .13, p.z);
    float wave = sin(87. * front + .48 * chop) * packet * p.w;
    slope += 1.35 * wave * delta / max(.002, radius);
  }
  vec2 sampleUV = uv + slope * vec2(.009 / aspect, .0045) * lake;
  sampleUV.y = max(shore, sampleUV.y);
  vec3 color = mix(original, texture(landscape, sampleUV).rgb, .74);
  // Sample the sky in the reflected direction, broken up by short wind waves.
  vec2 sky = vec2(uv.x + slope.x * .025 / aspect, .74 - depth * 3. + slope.y * .12);
  // At midnight the sunset trail becomes a narrow silver reflection.
  color = mix(color, moonlight(color), night);
  vec3 reflected = aurora(sky);
  float crest = smoothstep(.18, .84, slope.y + .30 * wind);
  color *= .96 + crest * .22;
  color += (1. - color) * (1. - exp(-reflected * (.24 + crest * .48)));
  color += vec3(.09, .12, .20) * crest * crest;
  return mix(still, color, lake);
}

void main() {
  vec2 uv = vec2(crop.x + screen.x * crop.y, screen.y);
  vec3 base = texture(landscape, uv).rgb;
  float distance = length((uv - dusk.xy) * vec2(1. / crop.y, 1.));
  float delay = clamp(distance * .8 + .055 * surface(uv * 9.), 0., 1.);
  float night = smoothstep(0., .66, 1.66 * dusk.z - mix(1. - delay, delay, dusk.w));
  if (uv.y > shore) {
    pixel = vec4(water(uv, base, night), 1.);
    return;
  }

  // Key the warm dusk sky against the cooler ridges in the actual artwork.
  // The blue channel separates the needles of the foreground pines.
  float sky = 1. - smoothstep(.52, .64, uv.y) *
    (1. - smoothstep(-.005, .065, base.r - base.g - max(0., uv.y - .61) * 1.4));
  sky *= 1. - smoothstep(.705, .739, uv.y);
  float pine = mix(1., smoothstep(.105, .26, base.b), smoothstep(.36, .53, uv.y));
  vec3 emission = aurora(uv) * sky * pine;
  float clouds = smoothstep(.01, .17, base.r - base.g);
  emission *= 1. - clouds * .68;
  float sweep = focus.z * bell((uv.x - focus.x) * aspect * 3.4);
  // Bounce on the snow and atmospheric haze, leaving the forest in shadow.
  emission += vec3(.16, .53, .55) * base.r * sweep * (1. - sky) * pine;
  // Reserve the darkest sky for the copy in the two responsive layouts.
  float mobile = 1. - smoothstep(.55, .62, crop.y);
  float title = mix(1. - smoothstep(.35, .51, screen.x), 1., mobile);
  float shade = title * smoothstep(.13, .31, uv.y) * (1. - smoothstep(.51, .72, uv.y));
  if (night > .001) {
    vec3 mountains = mix(base * vec3(.39, .58, .79), moonlight(base) * .68, clouds);
    vec3 midnight = vec3(.004, .009, .055) + vec3(.09, .18, .34) * (base.r * .48 + base.b * .56);
    float clearSky = (1. - smoothstep(.39, .68, uv.y)) * (1. - clouds);
    midnight += starfield(uv) * clearSky * (1. - .58 * shade);
    // Keep the crescent, its halo and the brightest stars in the original sky.
    float moon = smoothstep(.04, .3, base.r) * (1. - smoothstep(.39, .53, uv.y));
    midnight = mix(midnight, base * vec3(.95, 1., 1.16), moon);
    base = mix(base, mix(mountains, midnight, sky * pine), night);
  }
  vec3 color = base + (1. - base) * (1. - exp(-emission)) * (1. - shade * .63);
  float starlight = smoothstep(.12, .55, base.r) * (1. - smoothstep(.36, .50, uv.y)) *
    (1. - smoothstep(.85, .97, base.r));
  float twinkle = sin(time * 2. + floor(uv.x * 46.) * 13.);
  color += starlight * (.09 * twinkle + .22 * sweep);
  pixel = vec4(color, 1.);
}`;

function createRenderer(canvas, image) {
  const gl = canvas.getContext('webgl2', { alpha: false, antialias: false, powerPreference: 'low-power' });
  if (!gl) return;
  const program = gl.createProgram();
  function compile(type, source) {
    const shader = gl.createShader(type);
    gl.shaderSource(shader, source);
    gl.compileShader(shader);
    gl.attachShader(program, shader);
    gl.deleteShader(shader);
  }
  compile(gl.VERTEX_SHADER, `#version 300 es
    out vec2 screen;
    void main() {
      vec2 corner = vec2((gl_VertexID << 1) & 2, gl_VertexID & 2);
      screen = vec2(corner.x, 1. - corner.y);
      gl_Position = vec4(corner * 2. - 1., 0., 1.);
    }`);
  compile(gl.FRAGMENT_SHADER, landscapeShader);
  gl.linkProgram(program);
  if (!gl.getProgramParameter(program, gl.LINK_STATUS)) {
    console.warn('Landscape renderer unavailable', gl.getProgramInfoLog(program));
    return;
  }
  gl.useProgram(program);
  gl.bindTexture(gl.TEXTURE_2D, gl.createTexture());
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
  gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, image);
  const uniform = key => gl.getUniformLocation(program, key);
  const crop = uniform('crop'), aspect = uniform('aspect');
  const clock = uniform('time'), focus = uniform('focus'), pulses = uniform('pulses[0]');
  const dusk = uniform('dusk');
  return {
    resize(view, art) {
      const scale = Math.min(devicePixelRatio, 1.5, Math.sqrt(1800000 / (view.width * view.height)));
      canvas.width = Math.round(view.width * scale);
      canvas.height = Math.round(view.height * scale);
      gl.viewport(0, 0, canvas.width, canvas.height);
      gl.uniform2f(crop, (view.left - art.left) / art.width, view.width / art.width);
      gl.uniform1f(aspect, art.width / art.height);
    },
    draw(time, pointer, waves, sky) {
      gl.uniform1f(clock, time);
      gl.uniform3fv(focus, pointer);
      gl.uniform4fv(pulses, waves);
      gl.uniform4fv(dusk, sky);
      gl.drawArrays(gl.TRIANGLES, 0, 3);
    }
  };
}

async function setupScene(scene) {
  const image = scene.querySelector('.landscape');
  const hero = scene.closest('.hero');
  const motion = scene.querySelector('.motion');
  const reduced = matchMedia('(prefers-reduced-motion: reduce)');
  const canvas = document.createElement('canvas');
  canvas.setAttribute('aria-hidden', 'true');
  canvas.hidden = true;
  image.after(canvas);
  const pointer = [.5, .45, 0], target = [...pointer];
  const waves = new Float32Array(16);
  const sky = [.5, .5, 0, 1];
  let midnight = false;
  let renderer, frame, visible = false, paused = false, dirty = true;
  let last = 0, time = 0, next = 0;

  function tick(now) {
    frame = requestAnimationFrame(tick);
    const active = sky[2] !== Number(midnight) || pointer.some((v, i) => Math.abs(target[i] - v) > .002) ||
      waves.some((v, i) => i % 4 === 3 && v > .06);
    if (!dirty && now - last < (active ? 15 : 48)) return;
    const dt = Math.min((now - last) / 1000, .08);
    last = now;
    time += dt;
    sky[2] = Math.max(0, Math.min(1, sky[2] + (midnight ? dt : -dt) / 1.9));
    for (let i = 0; i < 3; i++) {
      const speed = i === 2 && !target[2] ? 2 : 9;
      pointer[i] += (target[i] - pointer[i]) * (1 - Math.exp(-dt * speed));
    }
    for (let i = 0; i < waves.length; i += 4) {
      waves[i + 2] += dt;
      waves[i + 3] *= Math.exp(-dt * 1.16);
    }
    render();
  }

  function render() {
    if (dirty) {
      renderer.resize(scene.getBoundingClientRect(), image.getBoundingClientRect());
      dirty = false;
    }
    renderer.draw(time, pointer, waves, sky);
    canvas.hidden = false;
  }

  function update() {
    cancelAnimationFrame(frame);
    if (reduced.matches) canvas.hidden = true;
    if (!visible || document.hidden || reduced.matches || paused) return;
    renderer ??= createRenderer(canvas, image);
    if (!renderer) return;
    motion.hidden = false;
    frame = requestAnimationFrame(tick);
  }

  function point(event) {
    if (paused || !renderer || reduced.matches || event.target.closest('a, button, .demo')) return;
    const rect = image.getBoundingClientRect();
    const x = (event.clientX - rect.left) / rect.width;
    const y = (event.clientY - rect.top) / rect.height;
    if (y >= 0 && y <= 1) return { x, y };
  }

  function follow({ x, y }) {
    if (pointer[2] < .02) {
      pointer[0] = x;
      pointer[1] = y;
    }
    target[0] = x;
    target[1] = Math.min(y, .74);
    target[2] = 1;
  }

  hero.addEventListener('pointerleave', () => target[2] = 0);
  hero.addEventListener('pointermove', event => {
    if (event.pointerType !== 'mouse') return;
    const p = point(event);
    if (!p) {
      target[2] = 0;
      return;
    }
    follow(p);
  });
  hero.addEventListener('click', event => {
    const p = point(event);
    if (!p || !event.detail || !getSelection().isCollapsed) return;
    if (p.y > shoreline) {
      waves.set([p.x, p.y, 0, 1.5], next);
      next = (next + 4) % waves.length;
      return;
    }
    midnight = !midnight;
    // A second click during the transition reverses it without a jump.
    if (sky[2] === 0 || sky[2] === 1) {
      sky[0] = p.x;
      sky[1] = p.y;
      sky[3] = Number(midnight);
    }
  });

  motion.onclick = () => {
    paused = !paused;
    // The styles stop the preview's own animations while the scene has this class.
    scene.classList.toggle('paused', paused);
    motion.setAttribute('aria-label', (paused ? 'Play' : 'Pause') + ' background animation');
    motion.querySelector('path').setAttribute('d', paused ? 'M6 4l13 8-13 8Z' : 'M8 5v14M16 5v14');
    update();
  };

  try { await image.decode(); } catch { return; }
  canvas.addEventListener('webglcontextlost', event => {
    event.preventDefault();
    cancelAnimationFrame(frame);
    canvas.hidden = motion.hidden = true;
    renderer = null;
  });
  canvas.addEventListener('webglcontextrestored', () => {
    dirty = true;
    // update() stops early while paused, and the button must come back.
    motion.hidden = false;
    update();
  });
  document.addEventListener('visibilitychange', update);
  reduced.addEventListener('change', update);
  new ResizeObserver(() => {
    dirty = true;
    // No frame runs while paused, so redraw the scene here at its new size.
    if (paused && renderer && !canvas.hidden) render();
  }).observe(scene);
  new IntersectionObserver(([entry]) => { visible = entry.isIntersecting; update(); }).observe(scene);
}

setupScene(document.querySelector('.scene'));
