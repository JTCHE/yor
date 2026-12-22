// Rise's first light on the home page (HomePowerUp.swift): a wash of the space's colours that climbs the page from the bottom, drawn
// at a quarter of its size and blurred, and a light that runs round the bar from the bottom's middle to the top's. The shaders are
// the Mac's, in WebGL's language. Coordinates: (0, 0) is the top left. Colours come out premultiplied.
export const seconds = 3.75, haloInset = 50;
const pageScale = 0.25, pageBlur = 24, haloScale = 2;

const head = `#version 300 es
precision highp float;
in vec2 uv_;
out vec4 colour;
uniform vec4 colours[8];
uniform float time;
const float speed = 1.0;
`;
const vertex = `#version 300 es
out vec2 uv_;
uniform float turned;
void main() {
  vec2 c = vec2(float(gl_VertexID & 1), float(gl_VertexID >> 1));
  gl_Position = vec4(c * 2.0 - 1.0, 0, 1);
  // What is drawn into a texture is read from it the same way up.
  uv_ = vec2(c.x, mix(1.0 - c.y, c.y, turned));
}`;
const wash = head + `
uniform int count;
const float delay = 0.0, fadeStart = 1.0, fadeLength = 2.0, origin = 0.5;
float outExpo(float t) { return t >= 1.0 ? 1.0 : 1.0 - pow(2.0, -10.0 * t); }
float inOutQuart(float t) { return t < 0.5 ? 8.0 * t * t * t * t : 1.0 - pow(-2.0 * t + 2.0, 4.0) * 0.5; }
// Moves the middle of [0, 1] to 1 - o, keeping the ends.
float recentre(float v, float o) {
    float middle = 1.0 - o;
    return v <= 0.5 ? v * 2.0 * middle : middle + o * 2.0 * (v - 0.5);
}
vec3 labToLinear(vec3 lab) {
    float l = lab.x + 0.3963377774 * lab.y + 0.2158037573 * lab.z;
    float m = lab.x - 0.1055613458 * lab.y - 0.0638541728 * lab.z;
    float s = lab.x - 0.0894841775 * lab.y - 1.2914855480 * lab.z;
    l = l * l * l; m = m * m * m; s = s * s * s;
    return vec3( 4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
                  -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
                  -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s);
}
float encode(float c) {
    float a = abs(c);
    return a <= 0.0031308 ? c * 12.92 : sign(c) * (1.055 * pow(a, 1.0 / 2.4) - 0.055);
}
vec4 colourAt(int last, float v) {
    float f = float(last) * v;
    int i = min(int(floor(f)), last);
    return mix(colours[i], colours[min(i + 1, last)], smoothstep(0.0, 1.0, f - float(i)));
}
// Soft at the sides (leaning in toward the top), the top and the bottom.
float edges(vec2 uv) {
    const float side = 0.45, top = 0.2, bottom = 0.15, lean = 0.25;
    float k = (uv.y - 0.5) * lean;
    return smoothstep(0.0, side, uv.x + k) * (1.0 - smoothstep(1.0 - side, 1.0, uv.x - k))
         * smoothstep(0.0, top, uv.y) * (1.0 - smoothstep(1.0 - bottom, 1.0, uv.y));
}
// The wash at uv (y down) when it has come so much of the way: a front climbs from the bottom, the middle
// columns a little behind the sides, the colours running along it, a fainter trail below.
vec4 wash(vec2 uv, int count, float progress) {
    float c = uv.x;
    float lag = (c >= 0.4 && c < 0.6) ? 0.05 : ((c >= 0.2 && c < 0.8) ? 0.025 : 0.0);
    float p = clamp(progress - lag, 0.0, 1.0);
    float front = 1.0 - inOutQuart(p) * 0.95;
    float along = uv.y * 0.4;
    float bow = (1.0 - pow(abs(uv.x - 0.5) + 0.5, 5.0)) * -0.05;
    int last = count - 1;
    bool behind = along > front;
    vec4 col = colourAt(last, behind ? 1.0 : max(bow + along / front, 0.0));
    col.a *= p * 0.5 + 0.5;
    if (behind) {
        vec4 trail = colourAt(last, max(bow + along, 0.0));
        trail.a *= p * 0.5;
        float edge = max(outExpo(1.0 - p) * 0.05, 1e-5);
        col = mix(col, trail, clamp((along - front) / edge, 0.0, 1.0));
    }
    vec3 lin = labToLinear(col.rgb);
    return vec4(encode(lin.r), encode(lin.g), encode(lin.b), col.a * 0.1);
}
void main() {
    float o = mix(origin, 0.5, clamp(time * 1.5, 0.0, 1.0));
    vec2 uv = vec2(recentre(uv_.x, o), clamp((uv_.y - 0.2) * 1.25, 0.0, 1.0));
    float t = time * 0.75 * speed + 0.45 - delay;
    vec4 col = wash(uv, count, t);
    col.a *= edges(uv) * clamp(time * 10.0, 0.0, 1.0);
    if (t > fadeStart) col.a *= 1.0 - clamp((t - fadeStart) / fadeLength, 0.0, 1.0);
    colour = vec4(col.rgb * col.a, col.a);
}`;
const halo = head + `
uniform vec2 resolution;
uniform bool dark;
const float delay = 0.18, fadeStart = 1.0, fadeLength = 0.2, inset = 50.0, cornerRadius = 14.0;
// Simplex noise in 3D, for the light's flicker.
vec3 hash3(vec3 p) {
    vec3 q = fract(p * vec3(0.1031, 0.11369, 0.13787));
    q += dot(q, q.yxz + 19.19);
    return -1.0 + 2.0 * fract((q.xxy + q.yzz) * q.zyx);
}
float simplex(vec3 p) {
    const float F = 1.0 / 3.0, G = 1.0 / 6.0;
    vec3 s = floor(p + (p.x + p.y + p.z) * F);
    vec3 x = p - s + (s.x + s.y + s.z) * G;
    vec3 e = step(vec3(0.0), x - x.yzx);
    vec3 i1 = e * (1.0 - e.zxy);
    vec3 i2 = 1.0 - e.zxy * (1.0 - e);
    vec3 x1 = x - i1 + G, x2 = x - i2 + 2.0 * G, x3 = x - 0.5;
    vec4 w = max(0.6 - vec4(dot(x, x), dot(x1, x1), dot(x2, x2), dot(x3, x3)), 0.0);
    w = w * w * w * w;
    vec4 d = vec4(dot(x, hash3(s)), dot(x1, hash3(s + i1)), dot(x2, hash3(s + i2)), dot(x3, hash3(s + 1.0)));
    return dot(vec4(31.316), d * w);
}
void main() {
    vec2 res = resolution;
    float aspect = res.x / res.y;
    vec2 p = (uv_ - 0.5) * 2.0;
    p.x *= aspect;
    float hx = 1.0 - inset * 2.0 / res.x, hy = 1.0 - inset * 2.0 / res.y;
    vec2 half_ = aspect > 1.0 ? vec2(hx * aspect, hy) : vec2(hx, hy / aspect);
    float r = cornerRadius / min(res.x - inset * 2.0, res.y - inset * 2.0);
    float dist = abs(length(max(abs(p) - half_ + r, 0.0)) - r);
    float t = speed * 0.8 * time - delay;
    float sweep = (1.0 - pow(2.0, -10.0 * t)) * 1.25;
    vec2 n = p / half_;
    float angle = atan(n.y, n.x);
    if (angle < 0.0) angle += 6.28318548;
    float around = mod(1.25 - mod(angle, 6.28318548) / 6.28318548, 1.0);
    if (around > 0.5) around = 1.0 - around;
    around *= 2.0;
    float arc = smoothstep(0.0, 1.0, clamp((abs(around - sweep) - 0.22) / -0.22, 0.0, 1.0));
    float line = smoothstep(0.0, 1.0, clamp((dist - 0.025) * -40.0, 0.0, 1.0)) * arc * (dark ? 0.4 : 1.0);
    float nz = simplex(vec3(p * 0.5, time)) + 0.5;
    float reach = mix(0.1, 0.2, nz);
    float shrink = (1.0 - t) * 0.95;
    float g1 = shrink == 0.0 ? 0.0 : clamp((dist - shrink) / -shrink, 0.0, 1.0);
    float g2 = clamp((dist - reach) / -reach, 0.0, 1.0);
    float g = g1 * g2;
    float glow = g * g * (dark ? 0.1 : 0.12) * arc * (3.0 - 2.0 * g1) * (3.0 - 2.0 * g2);
    float alpha = mix(colours[0].a, colours[1].a, nz) * clamp(glow + line, 0.0, 1.0);
    if (t > fadeStart) alpha *= 1.0 - clamp((t - fadeStart) / fadeLength, 0.0, 1.0);
    vec3 rgb = clamp(mix(colours[0].rgb, colours[1].rgb, nz) + line, 0.0, 1.0);
    colour = vec4(rgb * alpha, alpha);
}`;
const blur = `#version 300 es
precision highp float;
in vec2 uv_;
out vec4 colour;
uniform sampler2D drawn;
uniform vec2 stride;
uniform float sigma;
vec4 at(vec2 p) { return p == clamp(p, 0.0, 1.0) ? texture(drawn, p) : vec4(0); }
void main() {
    if (sigma <= 0.0) { colour = at(uv_); return; }
    int radius = int(ceil(sigma * 3.0));
    vec4 total4 = vec4(0.0);
    float total = 0.0;
    for (int i = -radius; i <= radius; i++) {
        float w = exp(-0.5 * float(i * i) / (sigma * sigma));
        total4 += at(uv_ + stride * float(i)) * w;
        total += w;
    }
    colour = total4 / max(total, 1e-6);
}`;

/** "rgb(1 2 3)" as 0…1 each. */
export const channels = (css: string) => (css.match(/[\d.]+/g) ?? []).slice(0, 3).map((v) => Number(v) / 255);
/** sRGB to OKLab, in which the wash blends. */
export function oklab(c: number[]): number[] {
  const [r, g, b] = c.map((x) => (x <= 0.04045 ? x / 12.92 : ((x + 0.055) / 1.055) ** 2.4)) as [number, number, number];
  const l = Math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b), m = Math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b), s = Math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
  return [0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s, 1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s, 0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s];
}

type Uniforms = Record<string, number | boolean | number[]>;
function painter(canvas: HTMLCanvasElement) {
  const gl = canvas.getContext("webgl2", { alpha: true, premultipliedAlpha: true, antialias: false, depth: false });
  if (!gl) return undefined;
  // The wash is a tenth of a colour: 8 bits would band.
  const deep = !!gl.getExtension("EXT_color_buffer_float") || !!gl.getExtension("EXT_color_buffer_half_float");
  const program = (fragment: string) => {
    const made = gl.createProgram();
    for (const [kind, source] of [[gl.VERTEX_SHADER, vertex], [gl.FRAGMENT_SHADER, fragment]] as const) {
      const shader = gl.createShader(kind)!;
      gl.shaderSource(shader, source);
      gl.compileShader(shader);
      gl.attachShader(made, shader);
    }
    gl.linkProgram(made);
    if (gl.getProgramParameter(made, gl.LINK_STATUS)) return made;
    console.error(`the home page's light: ${gl.getProgramInfoLog(made)}`);
    return undefined;
  };
  const target = (w: number, h: number) => {
    const texture = gl.createTexture(), frame = gl.createFramebuffer();
    gl.bindTexture(gl.TEXTURE_2D, texture);
    gl.texImage2D(gl.TEXTURE_2D, 0, deep ? gl.RGBA16F : gl.RGBA8, w, h, 0, gl.RGBA, deep ? gl.HALF_FLOAT : gl.UNSIGNED_BYTE, null);
    for (const [name, value] of [[gl.TEXTURE_MIN_FILTER, gl.LINEAR], [gl.TEXTURE_MAG_FILTER, gl.LINEAR], [gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE]] as const) gl.texParameteri(gl.TEXTURE_2D, name, value);
    gl.bindFramebuffer(gl.FRAMEBUFFER, frame);
    gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, texture, 0);
    return { texture, frame };
  };
  function pass(with_: WebGLProgram, into: WebGLFramebuffer | null, from: WebGLTexture | null, values: Uniforms) {
    gl!.bindFramebuffer(gl!.FRAMEBUFFER, into);
    gl!.viewport(0, 0, canvas.width, canvas.height);
    gl!.useProgram(with_);
    if (from) gl!.bindTexture(gl!.TEXTURE_2D, from);
    for (const [name, value] of Object.entries({ ...values, turned: into ? 1 : 0 })) {
      const at = gl!.getUniformLocation(with_, name);
      if (typeof value === "boolean" || name === "count") gl!.uniform1i(at, Number(value));
      else if (typeof value === "number") gl!.uniform1f(at, value);
      else if (name === "colours") gl!.uniform4fv(at, value); else gl!.uniform2fv(at, value);
    }
    gl!.drawArrays(gl!.TRIANGLE_STRIP, 0, 4);
  }
  return { gl, program, target, pass };
}

/** Plays it once over a page `width` × `height` whose bar is `bar` (as haloInset says, the second canvas is that much round it). What
    ends it. Without WebGL nothing plays, as on a Mac without Metal. */
export function light(page: HTMLCanvasElement, round: HTMLCanvasElement, colours: string[], dark: boolean, ended: () => void): () => void {
  const own = colours.length ? colours.slice(0, 8).map(channels) : [[1, 0.5176, 0.3098]], flat = (list: number[][]) => list.flatMap((c) => [...c, 1]);
  const size = (c: HTMLCanvasElement, scale: number) => { const [w, h] = [c.clientWidth, c.clientHeight]; c.width = Math.max(1, Math.ceil(w * scale)); c.height = Math.max(1, Math.ceil(h * scale)); return [w, h]; };
  size(page, pageScale);
  const room = size(round, haloScale), a = painter(page), b = painter(round);
  const washes = a?.program(wash), blurs = a?.program(blur), halos = b?.program(halo);
  if (!a || !b || !washes || !blurs || !halos) { ended(); return () => {}; }
  const [one, two] = [a.target(page.width, page.height), a.target(page.width, page.height)], sigma = pageBlur * pageScale;
  const labs = flat(own.map(oklab)), pair = flat([own[0]!, own[1] ?? own[0]!]);
  let turn = 0, from: number | undefined;
  const frame = (now: number) => {
    from ??= now;
    const time = (now - from) / 1000;
    if (time >= seconds) return ended();
    a.pass(washes, one.frame, null, { colours: labs, count: own.length, time });
    a.pass(blurs, two.frame, one.texture, { stride: [1 / page.width, 0], sigma });
    a.pass(blurs, null, two.texture, { stride: [0, 1 / page.height], sigma });
    b.pass(halos, null, null, { colours: pair, time, resolution: room, dark });
    turn = requestAnimationFrame(frame);
  };
  turn = requestAnimationFrame(frame);
  return () => { cancelAnimationFrame(turn); for (const p of [a, b]) p.gl.getExtension("WEBGL_lose_context")?.loseContext(); };
}
