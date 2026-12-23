// Asks the original's own code (next/src) what chests, camps, gods, bounties and the Gambler give: bun chests.ts KF DATA_JSON > answers.json. See golden.py.
const [kf, data] = process.argv.slice(2);
// The TypeScript port picks a jewel twice for `jewels[pick] += 1`; the GDScript (scripts/sim) picks once, as here. Mended in memory only.
Bun.plugin({ name: "one-pick", setup(b) {
  b.onLoad({ filter: /sim\/(chest_roller|world_loot)\.ts$/ }, async (f) => ({ loader: "ts", contents: (await Bun.file(f.path).text())
    .replace(/G\.setidx\(loot\.jewels, (\w+\.pick_weighted\(\w+\)), \(G\.at\(loot\.jewels, \1\) \+ 1\)\)/g, "{ const k = $1; G.setidx(loot.jewels, k, G.at(loot.jewels, k) + 1); }") }));
} });
const at = (p: string) => import(`${kf}/next/src/${p}.ts`);
const G = await at("gd/runtime"), { installData } = await at("gd/data"), { CLASSES } = await at("sim/_registry");
const { ChestRoller } = await at("sim/chest_roller"), { WorldLoot } = await at("sim/world_loot"), { FighterStats } = await at("sim/fighter_stats");
installData(data, CLASSES);
const cfg = G.res("res://data/loot/chest_config.tres"), pool = G.res("res://data/loot/gear_pool.tres"), uniques = G.res("res://data/loot/uniques.tres").uniques;
const KEYS = ["strength", "intelligence", "dexterity", "spirit", "carry_weight", "vitality"], regions = ["scrapmoor", "barrowfields", "warcamp", "deepmoss", "ember_marches", "cinderspine"];
let s = 7; const next = (n: number) => { s = (s * 48271) % 2147483647; return s % n; };
const id = (x: any) => String(x.resource_path).replace(/^res:\/\/data\/|\.tres$/g, "");
const piece = (x: any) => [id(x.item), Number(x.rarity), x.effective_cut(), [...x.attributes].map(Number)];
const out: any[] = [];
for (let i = 0; i < 400; i++) {
  const kind = i < 240 ? "chest" : i < 290 ? "camp" : i < 320 ? "god" : i < 340 ? "bounty" : "gamble", entry = pool.entries[next(pool.entries.length)], boss = () => uniques[next(uniques.length)].boss;
  const o: any = { kind, class: entry.archetype, level: 1 + next(30), depth: 1 + next(4), seed: next(1000000), seat: next(4), points: KEYS.map(() => next(4) ? next(40) : next(120)), worn: [] };
  const p = new FighterStats(); KEYS.forEach((k, n) => { p[k] = o.points[n]; });
  if (next(3)) { ["helm", "gloves", "chest", "pants"].forEach((k, n) => { p[k] = entry.armor.filter((a: any) => a.slot === n)[0] ?? null; }); o.worn = [...p.armor()].map(id); }
  const perks = new G.GDDict(), bonus = new G.GDDict(), by = new G.GDDict(); o.perks = {}; o.bonus = {}; o.misses = {};
  if (next(2)) for (const k of ["rare", "gold", "jewel", "unique"]) { const n = next(40); perks.set(k, n); o.perks[k] = n; }
  let r: any;
  if (kind === "chest") {
    if (next(3) === 0) { o.bonus = { gear: 1, jewels: 1, gold_percent: 150 }; bonus.set("gear_rolls", 1); bonus.set("jewel_rolls", 1); bonus.set("gold_percent", 150); }
    o.boss_cleared = next(2) === 0; o.boss = next(2) ? boss() : ""; o.fighters = next(3); o.deep = next(3) ? 0 : 1 + next(20); o.first = next(2) === 0; o.bosses = [];
    if (o.boss) o.misses[o.boss] = next(30);
    if (next(3) === 0) { o.bosses = [boss(), boss()]; for (const b of o.bosses) { o.misses[b] ??= next(30); by.set(b, o.misses[b]); } }
    r = ChestRoller.roll(cfg, pool, o.depth, o.level, o.class, o.seed, o.seat, o.boss_cleared, p, o.fighters, o.boss, o.misses[o.boss] ?? 0, o.bosses, by, o.bosses.length > 0, o.deep, o.first, perks, bonus);
  } else if (kind === "gamble") r = ChestRoller.gamble(cfg, pool, o.class, o.seat, o.level, o.seed, p, o.perks.rare ?? 0);
  else {
    o.region = regions[next(6)]; const g = G.res(`res://data/world/regions/${o.region}.tres`); o.camp = next(12); o.hard = next(3) === 0; o.fighter_camp = next(4) === 0; o.index = next(4);
    if (kind === "camp") { o.boss = next(2) ? boss() : ""; if (o.boss) o.misses[o.boss] = next(30); r = WorldLoot.camp_chest(g, cfg, pool, o.level, o.class, o.seed, o.camp, o.fighter_camp, p, o.boss !== "", o.boss, o.misses[o.boss] ?? 0, o.hard, perks); }
    else if (kind === "god") { const a = G.res(`res://data/world/regions/${["hoard_arena", "hollow_arena", "warcamp_arena", "ulgrim_arena", "ember_arena", "sky_roost"][regions.indexOf(o.region)]}.tres`); o.region = a.id; o.boss = a.god.unit; o.misses[o.boss] = next(30); r = WorldLoot.god_chest(a, cfg, pool, o.level, o.class, o.seed, p, o.misses[o.boss], perks); }
    else { o.gold = 25 * o.level; r = WorldLoot.bounty(g, cfg, o.level, o.gold, o.seed, o.index); }
  }
  out.push({ o, want: kind === "gamble" ? { gear: r ? [piece(r)] : [], jewels: [0, 0, 0, 0, 0], gold: 0 } : { gear: [...r.gear].map(piece), jewels: [...r.jewels].map(Number), gold: Number(r.gold) } });
}
console.log(JSON.stringify(out));
