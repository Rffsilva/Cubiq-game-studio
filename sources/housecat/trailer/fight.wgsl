// Lights what smooth_draw.wgsl saw, with the world's sun, sky, shadows and
// fog, and writes it over the world's picture and distance.

@group(1) @binding(0) var g_colour: texture_2d<f32>;
@group(1) @binding(1) var g_normal: texture_2d<f32>;
@group(1) @binding(2) var g_extra: texture_2d<f32>;
@group(1) @binding(3) var g_far: texture_2d<f32>;
@group(1) @binding(4) var smooth_shadow_map: texture_depth_2d;
@group(1) @binding(5) var<storage, read> people: People;
@group(1) @binding(6) var<storage, read> rods: array<vec4<f32>>;
@group(1) @binding(7) var<uniform> light: Light;
@group(1) @binding(8) var colour_out: texture_storage_2d<rgba16float, write>;
@group(1) @binding(9) var depth_out: texture_storage_2d<r32float, write>;
@group(1) @binding(10) var<storage, read> probes: array<vec4<f32>>;

const PI: f32 = 3.14159265;

fn un_oct(e: vec2<f32>) -> vec3<f32> {
    var n = vec3<f32>(e, 1.0 - abs(e.x) - abs(e.y));
    let t = max(-n.z, 0.0);
    n.x += select(t, -t, n.x >= 0.0);
    n.y += select(t, -t, n.y >= 0.0);
    return normalize(n);
}

fn ray_params(t: f32) -> RayParams {
    var p: RayParams;
    p.cone0 = frame.cone0 + frame.cone_slope * t;
    p.cone_slope = frame.cone_slope * 4.0;
    p.noise = 0.0;
    p.max_steps = frame.shadow_steps;
    p.crossfade = false;
    p.cone_lod = true;
    p.beam = false;
    p.bias = 1.5;
    return p;
}

// Light that comes to figure `who` from round about, for a surface facing
// n at height p (smooth_probe.wgsl).
fn around(p: vec3<f32>, n: vec3<f32>, who: i32) -> vec3<f32> {
    let f = people.figures[u32(max(who, 0))];
    let h = clamp((p.y - f.ball.y) / (PROBE_STEP * f.ball.w), -1.0, 1.0) + 1.0;
    let k = min(u32(h), 1u);
    let base = (f.probe & 0xffffu) * 18u + k * 6u;
    let side = select(vec3<u32>(0u), vec3<u32>(1u), n < vec3<f32>(0.0)) + vec3<u32>(0u, 2u, 4u);
    let w = n * n;
    let low = probes[base + side.x].xyz * w.x + probes[base + side.y].xyz * w.y + probes[base + side.z].xyz * w.z;
    let high = probes[base + 6u + side.x].xyz * w.x + probes[base + 6u + side.y].xyz * w.y + probes[base + 6u + side.z].xyz * w.z;
    let g = select(gi_ambient(n), mix(low, high, h - f32(k)), who >= 0);
    // What the body keeps off itself, from its rods; those the point is on
    // say nothing: the shape is finer there.
    var free = 1.0;
    for (var i = 0u; i < f.rods.y; i++) {
        let a = rods[(f.rods.x + i) * 2u];
        let ab = rods[(f.rods.x + i) * 2u + 1u].xyz - a.xyz;
        let c = a.xyz + ab * clamp(dot(p - a.xyz, ab) / max(dot(ab, ab), 1e-8), 0.0, 1.0) - p;
        let far = max(length(c), 1e-4);
        let near = smoothstep(1.25, 2.1, far / a.w);
        let solid = a.w * a.w / (far * far) * 1.5 * clamp(dot(c, n) / far * 0.8 + 0.2, 0.0, 1.0);
        free *= 1.0 - min(solid, 0.85) * near;
    }
    // Light through and off the body.
    return g * mix(vec3<f32>(0.24, 0.16, 0.13), vec3<f32>(1.0), free);
}

// The same light without what the body keeps off itself.
fn gi_flat(p: vec3<f32>, n: vec3<f32>, who: i32) -> vec3<f32> {
    let f = people.figures[u32(max(who, 0))];
    let h = clamp((p.y - f.ball.y) / (PROBE_STEP * f.ball.w), -1.0, 1.0) + 1.0;
    let k = min(u32(h), 1u);
    let base = (f.probe & 0xffffu) * 18u + k * 6u;
    let side = select(vec3<u32>(0u), vec3<u32>(1u), n < vec3<f32>(0.0)) + vec3<u32>(0u, 2u, 4u);
    let w = n * n;
    let low = probes[base + side.x].xyz * w.x + probes[base + side.y].xyz * w.y + probes[base + side.z].xyz * w.z;
    let high = probes[base + 6u + side.x].xyz * w.x + probes[base + 6u + side.y].xyz * w.y + probes[base + 6u + side.z].xyz * w.z;
    return select(gi_ambient(n), mix(low, high, h - f32(k)), who >= 0);
}

// Reflected highlight (GGX) times pi, for a light colour that already holds
// it, as the world's shading does.
fn gloss(n: vec3<f32>, v: vec3<f32>, l: vec3<f32>, rough: f32, f0: vec3<f32>) -> vec3<f32> {
    let h = normalize(v + l);
    let nl = max(dot(n, l), 0.0);
    let nv = max(dot(n, v), 1e-3);
    let nh = max(dot(n, h), 0.0);
    let a = max(rough * rough, 0.002);
    let a2 = a * a;
    let q = nh * nh * (a2 - 1.0) + 1.0;
    let dist = a2 / (q * q);
    let g = 0.5 / (nl * sqrt(nv * nv * (1.0 - a2) + a2) + nv * sqrt(nl * nl * (1.0 - a2) + a2) + 1e-4);
    let f = f0 + (1.0 - f0) * pow(1.0 - max(dot(h, v), 0.0), 5.0);
    return f * (dist * g * nl);
}

// Share of light from all round that a surface throws back (Karis's fit).
fn sheen_all(f0: vec3<f32>, rough: f32, nv: f32) -> vec3<f32> {
    let r = rough * vec4<f32>(-1.0, -0.0275, -0.572, 0.022) + vec4<f32>(1.0, 0.0425, 1.04, -0.04);
    let a = min(r.x * r.x, exp2(-9.28 * nv)) * r.x + r.y;
    return f0 * (-1.04 * a + r.z) + (1.04 * a + r.w);
}

// A strand's highlight round direction t, shifted along it.
fn strand(t: vec3<f32>, h: vec3<f32>, power: f32) -> f32 {
    let c = dot(t, h);
    return pow(max(1.0 - c * c, 0.0), power * 0.5);
}

@compute @workgroup_size(8, 8, 1)
fn main(@builtin(global_invocation_id) gid: vec3<u32>) {
    let c = vec2<i32>(gid.xy);
    var t = textureLoad(g_far, c, 0).x;
    // SEE-THROUGH FIGURE
    // Both buffers are read before the way out: software drivers read
    // through a null buffer where the first read is behind a branch.
    let nothing = people.count == 0u || people.figures[0].ball.w < 0.0 || rods[0].w < 0.0;
    if (gid.x >= frame.width || gid.y >= frame.height || nothing) { return; }
    let mode = i32(floor(asin(clamp(frame.sun.y, -1.0, 1.0)) * 57.29578 / 20.0));
    let tm = (atan2(frame.sun.x, frame.sun.z) / 6.2831853 + 0.5) * 12.0; let sd = floor(tm * 15.0 + 0.5);
    if (t <= 0.0) {
        let q = (vec2<f32>(gid.xy) + 0.5 - 0.5 * vec2<f32>(f32(frame.width), f32(frame.height))) / f32(frame.height) * vec2<f32>(1.0, -1.0);

        var o = q - vec2<f32>(0.12, 0.06); var small = 1e9;
        for (var i = 0u; i < people.count; i++) { let f = people.figures[i].ball; if (f.w < small) { small = f.w; let z = max(dot(f.xyz, frame.forward), 0.01);
            o = q - vec2<f32>(dot(f.xyz, frame.right) / dot(frame.right, frame.right) * f32(frame.width) / f32(frame.height), dot(f.xyz, frame.up) / dot(frame.up, frame.up)) * 0.5 / z; } }
        let rad = length(o); let ang = atan2(o.y, o.x) / 6.2831853 + 0.5; var out = vec3<f32>(0.0);
        if (mode <= 0) {
  let sw = mix(fb(vec2<f32>(ang * 26.0, rad * 1.4 - 2.0 - tm * 1.6)), fb(vec2<f32>(ang * 26.0 - 26.0, rad * 1.4 - 2.0 - tm * 1.6)), smoothstep(0.86, 1.0, ang)); let fl = fb(q * vec2<f32>(2.2, 3.4) - vec2<f32>(0.0, tm * 0.7) + vec2<f32>(sw, 0.0));
  let heat = 1.02 - rad * 1.05 + (sw - 0.5) * 0.9 + (fl - 0.5) * 0.5;
  var col = vec3<f32>(0.028, 0.004, 0.010);
  if (heat > 0.22) { col = vec3<f32>(0.13, 0.008, 0.012); }
  if (heat > 0.42) { col = vec3<f32>(0.42, 0.022, 0.012); }
  if (heat > 0.66) { col = vec3<f32>(0.85, 0.12, 0.012); }
  if (heat > 0.86) { col = vec3<f32>(1.0, 0.42, 0.03); }
  if (heat > 1.06) { col = vec3<f32>(1.0, 0.82, 0.30); }
  if (streak(ang, rad, 150.0, 4.0 + sd, 0.5, 0.35) > 0.5) { col *= 0.35; }
  // sparks
  let g = q * 17.0 + vec2<f32>(q.y * 3.0 + sin(q.y * 4.0 + tm * 2.0) * 0.7, 0.0) - o * tm * 9.0; let gi = floor(g); let gf = fract(g) - 0.5 - (vec2<f32>(h2(gi), h2(gi + 3.0)) - 0.5) * 0.6;
  if (h2(gi + 9.0) > 0.80 && abs(gf.x) + abs(gf.y) < 0.05 + 0.10 * h2(gi + 1.0)) { col = vec3<f32>(1.6, 1.05, 0.35); }
 out = col; } else {
  let paper = vec3<f32>(0.93, 0.90, 0.84); let ink = vec3<f32>(0.012, 0.01, 0.014);
  var col = paper;
  // a black burst behind the fight, speed lines cut out of it
  let edge = 0.50 + 0.30 * (h1(floor(ang * 96.0) + sd * 7.0) - 0.2) + 0.12 * vn(vec2<f32>(ang * 40.0, 1.0));
  let tri = abs(fract(ang * 96.0) - 0.5) * 2.0;
  if (rad > edge + tri * 0.28) { col = ink; }
  if (col.x > 0.5 && streak(ang, rad, 260.0, 3.0 + sd, 0.75, 0.1) > 0.5) { col = ink; }
  if (col.x < 0.5 && streak(ang, rad, 190.0, 9.0 + sd, 0.5, 0.7) > 0.5) { col = paper; }
  // splashes of ink
  let sp = vn(q * 34.0 + 5.0 + sd * 3.1) * smoothstep(0.35, 0.8, vn(q * 6.0 + 2.0 + sd * 1.7));
  if (sp > 0.68) { col = select(ink, paper, col.x < 0.5); }
  let near = halo(c, 0.03); if (near > 0.0) { col = paper; }
 out = col; }
        if (mode == 2) { let l = out.r; out = select(vec3<f32>(0.93, 0.90, 0.84), vec3<f32>(0.012, 0.01, 0.014), l > 0.5); }
        textureStore(colour_out, c, vec4<f32>(out, 60000.0));
        return;
    }
    let seen = textureLoad(g_colour, c, 0);
    let ns = textureLoad(g_normal, c, 0);
    let ex = textureLoad(g_extra, c, 0);
    let surface = u32(ex.x + 0.5) - 1u;
    // Metal, and light of its own in steps of an eighth above it.
    let own = floor(ex.y * 0.5) * 0.125;
    let metal = ex.y - floor(ex.y * 0.5) * 2.0;
    let open = ex.z;
    let dent = ex.w;
    let albedo = seen.rgb;
    var rough = seen.a;
    let size = vec2<f32>(f32(frame.width), f32(frame.height));
    let d = camera_dir(vec2<f32>(gid.xy) + 0.5 + frame.jitter, size);
    let v = -d;
    let p = d * t;
    var n = un_oct(ns.xy);
    var ng = un_oct(ns.zw);
    let hair = surface == 2u;
    let along = ng;
    if (hair) {
        ng = n;
    }
    // Which figure this is, for its rods.
    var who = -1;
    var best = 1e9;
    for (var i = 0u; i < people.count; i++) {
        let q = distance(people.figures[i].ball.xyz, p) / people.figures[i].ball.w;
        if (q < best && q < 1.05) {
            best = q;
            who = i32(i);
        }
    }
    let sun = frame.sun;
    let rnd = gi_random(gid.x, gid.y, 91u);
    let texel = select(0.004, people.figures[max(who, 0)].tile.w, who >= 0);
    let facing = dot(ng, sun);
    // Sun: past the figures (soft), then past the world.
    var lit = 0.0;
    if ((frame.flags & FLAG_SHADOWS) == 0u) {
        lit = 1.0;
    } else if (facing > -0.35 || hair) {
        let lift = texel * (1.6 + 2.5 * (1.0 - max(facing, 0.0)));
        let off = p + ng * lift + sun * (texel * select(1.0, 6.0, hair));
        lit = smooth_sun(off, rnd.x, texel * select(1.6, 3.0, hair));
        if (lit > 0.0) {
            let tang = normalize(cross(sun, vec3<f32>(0.0, 1.0, 0.0001)));
            let sd = normalize(sun + (tang * (rnd.y - 0.5) + cross(sun, tang) * (rnd.z - 0.5)) * 0.008);
            let o = p + ng * 0.02;
            if (trace(o, sd, 0.0, 4000.0, 0u, ray_params(t)).hit || trace_objects(o, sd, 4000.0, true).hit) {
                lit = 0.0;
            }
            // CLEAR FIGURE SUN
        }
    }
    // From round about.
    let amb = (around(p, normalize(mix(ng, n, 0.6)), who) + lamp_light(p, normalize(mix(ng, n, 0.6)))) * open * mix(1.0, dent, 0.7);
    let nl = dot(n, sun);
    let nv = max(dot(n, v), 0.0);
    let bounce = reflect(d, n);
    // The sky seen in it, dimmed where the way out is blocked.
    let mirror = mix(sky(bounce), around(p, bounce, who) * 1.4, smoothstep(0.15, 0.6, rough)) * clamp(1.0 + dot(bounce, ng) * 1.5, 0.0, 1.0) * open;
    var col = vec3<f32>(0.0);
    if (surface == 1u) {
        let albedo = pow(seen.rgb, vec3<f32>(1.04, 1.12, 1.10)) * vec3<f32>(0.70, 0.66, 0.70);
        // Skin: light goes in and comes out a little farther on, red the
        // farthest, so the edge of a shadow is soft and warm.
        let soft = vec3<f32>(0.32, 0.13, 0.08);
        let nr = normalize(mix(n, ng, 0.75));
        let nb = normalize(mix(n, ng, 0.35));
        let nls = vec3<f32>(dot(nr, sun), dot(nb, sun), dot(nb, sun));
        let w = max((nls + soft) / (1.0 + soft), vec3<f32>(0.0));
        let through = pow(vec3<f32>(lit), vec3<f32>(0.62, 0.9, 1.0));
        col = albedo * light.sun_colour * mix(max(nls, vec3<f32>(0.0)), w * w, soft * 1.6) * through;
        // Blocked light still tints: bounced inside the skin.
        let closed = 1.0 - open;
        col += albedo * amb * (1.0 + closed * vec3<f32>(0.35, 0.08, 0.0));
        let f0 = vec3<f32>(0.028);
        let shine = gloss(n, v, sun, rough, f0) * 0.75 + gloss(n, v, sun, rough * 0.62, f0) * 0.25;
        col += light.sun_colour * shine * (lit * dent);
        col += mirror * sheen_all(f0, rough, nv) * dent;
    } else if (hair) {
        let h = normalize(v + sun);
        let shift = (dent - 0.5) * 0.25;
        let t1 = normalize(along + n * (shift - 0.06));
        let t2 = normalize(along + n * (shift + 0.12));
        let side = sqrt(max(1.0 - dot(along, sun) * dot(along, sun), 0.0));
        let wrap = clamp(nl * 0.6 + 0.4, 0.0, 1.0);
        // What bounces from hair to hair is lighter than one strand.
        let many = albedo + sqrt(albedo) * 0.05;
        col = many * (light.sun_colour * (side * wrap * lit * 0.75) + amb);
        let s1 = strand(t1, h, 160.0) * 0.045;
        let s2 = strand(t2, h, 30.0) * 0.5;
        col += light.sun_colour * (vec3<f32>(s1) + albedo * s2) * (wrap * lit * open);
        col += mirror * (0.035 + albedo * 0.25) * 0.5;
    } else if (surface == 4u) {
        // A wet ball: soft white, a sharp glint.
        let w = clamp(nl * 0.7 + 0.3, 0.0, 1.0);
        col = albedo * (light.sun_colour * (w * lit * open) + amb);
        let nw = normalize(ng);
        let up = reflect(d, nw);
        let f = 0.03 + 0.5 * pow(1.0 - max(dot(nw, v), 0.0), 5.0);
        col += light.sun_colour * gloss(nw, v, sun, 0.12, vec3<f32>(0.035)) * lit;
        col += sky(up) * f * open * smoothstep(-0.2, 0.3, up.y);
    } else {
        let f0 = mix(vec3<f32>(0.04), albedo, metal);
        let diffuse = albedo * (1.0 - metal);
        col = diffuse * (light.sun_colour * (max(nl, 0.0) * lit) + amb);
        if (surface == 3u) {
            // Fuzz along the edges.
            let edge = pow(1.0 - nv, 4.0) * 0.35;
            col += (albedo * 0.7 + 0.08) * edge * (light.sun_colour * (clamp(nl + 0.3, 0.0, 1.0) * lit * 0.5) + amb);
            col += light.sun_colour * gloss(n, v, sun, max(rough, 0.55), vec3<f32>(0.02)) * lit;
        } else {
            col += light.sun_colour * gloss(n, v, sun, max(rough, 0.08), f0) * lit;
            col += mirror * sheen_all(f0, rough, nv) * dent;
        }
    }
    {
    let nn = normalize(mix(ng, n, 0.35)); let up = normalize(frame.up); let rt = normalize(frame.right);
    var wide = 2.0; var line = vec3<f32>(0.0);
    if (mode <= 0) {
    let key = normalize(-v * 0.35 + up * 0.75 - rt * 0.75); let back2 = normalize(-v * 0.55 + rt * 0.9 + up * 0.15);
    let k = dot(nn, key); let k2 = dot(nn, back2);
    col = albedo * vec3<f32>(0.09, 0.03, 0.045) + vec3<f32>(0.022, 0.002, 0.005);
    if (dot(nn, normalize(up * 0.6 - rt * 0.8 + v * 0.5)) > 0.56) { col = albedo * vec3<f32>(0.44, 0.17, 0.14); }
    if (k > 0.36) { col = albedo * vec3<f32>(1.35, 0.95, 0.55) + vec3<f32>(0.16, 0.06, 0.0); }
    if (k > 0.66) { col = vec3<f32>(1.5, 1.02, 0.42); }
    if (k2 > 0.42) { col = vec3<f32>(1.25, 0.26, 0.03); }
    if (k2 > 0.62) { col = vec3<f32>(1.5, 0.62, 0.10); }
    if (own > 0.5) { col = albedo * 1.7; }
    wide = 2.4; line = vec3<f32>(0.020, 0.002, 0.006);
    } else {
    let paper = vec3<f32>(0.93, 0.90, 0.84); let ink = vec3<f32>(0.012, 0.01, 0.014);
    let key = normalize(up * 0.75 - rt * 0.8 + v * 0.35);
    let k = dot(nn, key); let lum = dot(albedo, vec3<f32>(0.3, 0.6, 0.1));
    let orange = albedo.r > 0.45 && albedo.g < albedo.r * 0.55 && albedo.g > albedo.r * 0.12 && albedo.b < 0.12;
    var base = select(paper, vec3<f32>(1.0, 0.13, 0.006), orange);
    if (lum < 0.12) { base = ink; }
    if (albedo.r > 0.4 && albedo.g < 0.12) { base = vec3<f32>(0.70, 0.02, 0.03); }
    col = base;
    // hatching fills the way from light to black
    let h = f32(frame.height); let u = (f32(gid.x) * 0.8 + f32(gid.y) * 0.6) / h * 105.0 + vn(vec2<f32>(gid.xy) / h * 22.0) * 0.8;
    let need = clamp((0.30 - k) / 0.42, 0.0, 1.0);
    if (abs(fract(u) - 0.5) * 2.0 < need * 1.05 - 0.05) { col = ink; }
    if (k < -0.14) { col = ink; }
    if (own > 0.5 && !(albedo.r > 0.8 && albedo.b > 0.8)) { col = vec3<f32>(1.25, 0.72, 0.03); }
    let rimlit = 1.0 - nv; if (rimlit > 0.62 && dot(nn, normalize(rt * 0.9 + up * 0.3)) > 0.35) { col = paper; }
    if (own > 0.5 && albedo.r > 0.8 && albedo.b > 0.8) { col = vec3<f32>(0.80, 0.012, 0.02); }
    wide = 3.4; line = ink;
    }
    let hp = f32(frame.height) / 720.0; let wob = 0.55 + 0.9 * vn(vec2<f32>(gid.xy) / hp / 46.0 + sd * 2.3);
    var e = 0.0;
    for (var i = 0; i < 16; i++) { let a = f32(i) * 0.392699; let dr = vec2<f32>(cos(a), sin(a));
      let f1 = far_at(c + vec2<i32>(round(dr * wide * wob * hp))); if (f1 <= 0.0) { e = 1.0; }
      let f2 = far_at(c + vec2<i32>(round(dr * max(1.0, wide * 0.55 * wob * hp)))); if (f2 > t * 1.012 + 0.035) { e = 1.0; } }
    if (own <= 0.95 || mode > 0) { col = mix(col, line, e); }
    if (mode == 2) { let l = dot(col, vec3<f32>(0.3, 0.6, 0.1)); let red = col.r > 0.4 && col.g < 0.2; col = select(vec3<f32>(0.93, 0.90, 0.84) * (1.0 - smoothstep(0.1, 0.5, l)) + vec3<f32>(0.012, 0.01, 0.014), vec3<f32>(0.9, 0.02, 0.03), red); }
    }
    switch frame.debug_view {
        case 1u: { col = n * 0.5 + 0.5; }
        case 5u: { col = albedo; }
        case 6u: { col = vec3<f32>(open); }
        case 7u: { col = vec3<f32>(lit); }
        default: {}
    }
    // SEE-THROUGH OUT
    textureStore(colour_out, c, vec4<f32>(col, min(t, 65504.0)));
    textureStore(depth_out, c, vec4<f32>(t, 0.0, 0.0, 1.0));
}


fn h1(x: f32) -> f32 { return fract(sin(x * 127.1 + 11.7) * 43758.5453); }
fn h2(p: vec2<f32>) -> f32 { return fract(sin(dot(p, vec2<f32>(127.1, 311.7))) * 43758.5453); }
fn vn(p: vec2<f32>) -> f32 { let i = floor(p); let f = fract(p); let u = f * f * (3.0 - 2.0 * f);
  return mix(mix(h2(i), h2(i + vec2<f32>(1.0, 0.0)), u.x), mix(h2(i + vec2<f32>(0.0, 1.0)), h2(i + vec2<f32>(1.0, 1.0)), u.x), u.y); }
fn fb(p: vec2<f32>) -> f32 { return vn(p) * 0.55 + vn(p * 2.1 + 3.0) * 0.3 + vn(p * 4.3 + 7.0) * 0.15; }
fn far_at(q: vec2<i32>) -> f32 { return textureLoad(g_far, clamp(q, vec2<i32>(0), vec2<i32>(i32(frame.width) - 1, i32(frame.height) - 1)), 0).x; }
// How near the figures' outline is, 1 at it, 0 at `reach` (in heights) or beyond.
fn halo(c: vec2<i32>, reach: f32) -> f32 {
  var b = 0.0;
  for (var r = 1; r <= 10; r++) { for (var k = 0; k < 20; k++) {
    let a = (f32(k) + f32(r) * 0.37) * 0.314159; let d = f32(r) * 0.1;
    if (far_at(c + vec2<i32>(vec2<f32>(cos(a), sin(a)) * d * reach * f32(frame.height))) > 0.0) { b = max(b, 1.05 - d); }
  } }
  return b;
}
fn streak(ang: f32, rad: f32, n: f32, seed: f32, thick: f32, from_r: f32) -> f32 {
  let k = floor(ang * n); let f = abs(fract(ang * n) - 0.5) * 2.0; let r0 = from_r + h1(k + seed) * 0.55;
  let w = thick * h1(k * 1.7 + seed + 5.0) * smoothstep(r0, r0 + 0.9, rad);
  return select(0.0, 1.0, f < w);
}
fn bolt(p: vec2<f32>, a: vec2<f32>, b: vec2<f32>, seed: f32, w: f32) -> f32 {
  let ab = b - a; let l = length(ab); let d = ab / l; let u = dot(p - a, d); let s = dot(p - a, vec2<f32>(-d.y, d.x));
  if (u < 0.0 || u > l) { return -1.0; }
  let t = u * 8.0; let i = floor(t); let t2 = u * 27.0; let j = floor(t2);
  let off = mix(h1(i + seed) - 0.5, h1(i + 1.0 + seed) - 0.5, fract(t)) * 0.15 * min(1.0, u * 6.0) + mix(h1(j + seed * 3.0) - 0.5, h1(j + 1.0 + seed * 3.0) - 0.5, fract(t2)) * 0.05;
  return w * (1.0 - 0.8 * u / l) * (0.7 + 0.6 * h1(j + seed)) - abs(s - off);
}

fn gi_random(a: u32, b: u32, seed: u32) -> vec3<f32> {
    let h0 = hash3(i32(a), i32(b), i32(frame.frame_index), seed);
    let h1 = hash_u32(h0 ^ 0x68e31da4u);
    return vec3<f32>(f32(h0 & 0xffffu), f32(h0 >> 16u), f32(h1 & 0xffffu)) / 65536.0;
}
