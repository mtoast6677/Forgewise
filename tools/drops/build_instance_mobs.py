"""Build Forgewise/InstanceMobs.lua: which mobs (with loot data) spawn in each dungeon/raid,
with creature type and spawn count, from a VMaNGOS world dump (GPL v3).

    python3 tools/drops/build_instance_mobs.py /path/to/world_full_14_june_2021.sql

Used in dungeons, where the game hides which mob you're targeting: Forgewise narrows the
instance's mobs down by the target's level, classification and creature type.

Also works out each instance's bosses (mobs with their own loot: an uncommon-or-better item
at 3%+ that only this instance drops) and its exclusive trash drops (blue+ or BoP green items
that only this instance's other mobs drop), for the drop window's Dungeon tab."""
import collections, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ADDON = os.path.join(HERE, "..", "..", "Forgewise")
INST = {33: "Shadowfang Keep", 34: "The Stockade", 36: "The Deadmines", 43: "Wailing Caverns", 47: "Razorfen Kraul",
        48: "Blackfathom Deeps", 70: "Uldaman", 90: "Gnomeregan", 109: "The Temple of Atal'Hakkar", 129: "Razorfen Downs",
        189: "Scarlet Monastery", 209: "Zul'Farrak", 229: "Blackrock Spire", 230: "Blackrock Depths", 249: "Onyxia's Lair",
        289: "Scholomance", 309: "Zul'Gurub", 329: "Stratholme", 349: "Maraudon", 389: "Ragefire Chasm", 409: "Molten Core",
        429: "Dire Maul", 469: "Blackwing Lair", 509: "Ruins of Ahn'Qiraj", 531: "Ahn'Qiraj Temple", 533: "Naxxramas"}

def tuples(s):
    out, i, n = [], 0, len(s)
    while i < n:
        if s[i] == "(":
            vals, cur, inq = [], "", False
            i += 1
            while i < n:
                c = s[i]
                if inq:
                    if c == "\\": cur += s[i + 1]; i += 2; continue
                    if c == "'": inq = False
                    else: cur += c
                elif c == "'": inq = True
                elif c == ",": vals.append(cur.strip()); cur = ""
                elif c == ")": vals.append(cur.strip()); break
                else: cur += c
                i += 1
            out.append(vals)
        i += 1
    return out


def parse_drops(src):
    N, R, I = {}, {}, {}
    for m in re.finditer(r'^N\[(\d+)\]="(.*)"$', src, re.M): N[int(m.group(1))] = m.group(2).split("\t")
    for m in re.finditer(r'^R\[(\d+)\]="(.*)"$', src, re.M): R[int(m.group(1))] = m.group(2)
    for m in re.finditer(r'^I\[(\d+)\]="(.*)"$', src, re.M):
        f = m.group(2).split("\t")
        I[int(m.group(1))] = (f[0], int(f[1] or 0), int(f[4]) if len(f) > 4 and f[4] else 0)
    def plist(s, scale=1.0, times=1):
        out = {}
        for tok in s.split("|"):
            mm = re.match(r"^(\d+):([\d.]+):?([a-z]*):?([\d.]*)$", tok)
            if mm:
                p = float(mm.group(2)) / 100 * scale
                if times > 1: p = 1 - (1 - p) ** times
                out[int(mm.group(1))] = (p, "q" in mm.group(3))
        return out
    D = {}
    for n, f in N.items():
        lst = f[6] if len(f) > 6 else ""
        out = plist(re.sub(r"\|R[^|]+", "", lst))
        for ref, pct, t in re.findall(r"\|R(\d+):([\d.]+):?(\d*)", lst):
            for i, (p, q) in plist(R.get(int(ref), ""), float(pct) / 100, int(t or 1)).items():
                out[i] = (1 - (1 - out[i][0]) * (1 - p), out[i][1]) if i in out else (p, q)
        D[n] = out
    src_of = collections.defaultdict(set)
    for n, d in D.items():
        for i in d: src_of[i].add(n)
    return N, I, D, src_of

def excl(srcs, ids):
    inside = len(srcs & ids); out = len(srcs) - inside
    return inside > 0 and (out == 0 or (inside / len(srcs) >= 0.6 and out <= 6))

def instance_loot(ids, spawns, N, I, D, src_of):
    bosses = {}
    for a in ids:
        good = []
        for i, (p, q) in D[a].items():
            if q or i not in I: continue
            _, qual, bind = I[i]
            if qual >= 2 and p >= 0.03 and len(src_of[i]) <= 3 and excl(src_of[i], ids):
                good.append((i, p))
        if good and (spawns[a] <= 2 or (N[a][3] in ("R", "b"))):
            # the boss's whole table: its own items plus anything else uncommon+ it drops 2%+
            allg = {i: p for i, p in good}
            for i, (p, q) in D[a].items():
                if not q and i in I and I[i][1] >= 2 and p >= 0.02 and excl(src_of[i], ids): allg.setdefault(i, p)
            bosses[a] = sorted(allg.items(), key=lambda x: -x[1])
    bossitems = {i for g in bosses.values() for i, _ in g}
    trash = {}
    for a in ids - set(bosses):
        for i, (p, q) in D[a].items():
            if q or i not in I or i in bossitems: continue
            _, qual, bind = I[i]
            if (qual >= 3 or (qual == 2 and bind == 1)) and excl(src_of[i], ids) and p >= 0.0002:
                trash[i] = max(trash.get(i, 0), p)
    return bosses, trash

def main(sql):
    spawns = collections.defaultdict(collections.Counter)
    tmpl, cols, table = {}, None, None
    with open(sql, encoding="utf-8", errors="replace") as f:
        for ln in f:
            if ln.startswith("INSERT INTO `"):
                table = ln.split("`")[1]
                cols = re.findall(r"`(\w+)`", ln.split("VALUES")[0])[1:]
                body = ln.split("VALUES", 1)[1]
            elif table:
                body = ln
            else:
                continue
            if table == "creature":
                for t in tuples(body):
                    if len(t) != len(cols): continue
                    mp = int(t[cols.index("map")])
                    if mp in INST:
                        for k in ("id", "id2", "id3", "id4"):
                            v = int(t[cols.index(k)])
                            if v: spawns[mp][v] += 1
            elif table == "creature_template":
                for t in tuples(body):
                    if len(t) != len(cols): continue
                    e, p = int(t[0]), int(t[cols.index("patch")])
                    if e not in tmpl or p >= tmpl[e][0]: tmpl[e] = (p, int(t[cols.index("type")]))
            if ln.rstrip().endswith(";"): table = None
    src = open(os.path.join(ADDON, "DropData.lua"), encoding="utf-8").read()
    have = set(int(x) for x in re.findall(r"^N\[(\d+)\]=", src, re.M))
    out = ["-- Forgewise: mobs that spawn in each dungeon and raid, for drop lookup when the game hides",
           "-- your target's identity. Generated by tools/drops/build_instance_mobs.py from VMaNGOS (GPL v3).",
           "-- [mapID] = { name, \"npcID:creatureType:spawns,...\" } (most spawns first)",
           "local _, ns = ...", "ns.InstanceMobs = {"]
    total = 0
    for mp in sorted(INST):
        ids = [(i, c) for i, c in spawns[mp].items() if i in have]
        ids.sort(key=lambda x: (-x[1], x[0]))
        total += len(ids)
        enc = ",".join(f"{i}:{tmpl.get(i, (0, 0))[1]}:{c}" for i, c in ids)
        out.append(f'    [{mp}] = {{ "{INST[mp]}", "{enc}" }},')
    out.append("}")
    # bosses and exclusive trash drops
    N, I, D, src_of = parse_drops(src)
    out.append("-- [mapID] = { b = \"bossNPC=item@pct,...;...\" (by level), t = \"item@pct,...\" } (pct = chance per kill)")
    out.append("ns.InstanceLoot = {")
    nb = nt = 0
    for mp in sorted(INST):
        sp = {i: c for i, c in spawns[mp].items() if i in have}
        ids = set(sp)
        bosses, trash = instance_loot(ids, sp, N, I, D, src_of)
        order = sorted(bosses, key=lambda a: (int(N[a][1] or 0), a))
        b = ";".join(f"{a}=" + ",".join(f"{i}@{round(p * 100, 3):g}" for i, p in bosses[a]) for a in order)
        t = ",".join(f"{i}@{round(p * 100, 3):g}" for i, p in sorted(trash.items(), key=lambda x: (-I[x[0]][1], -x[1], x[0])))
        nb += len(bosses); nt += len(trash)
        out.append(f'    [{mp}] = {{ b = "{b}", t = "{t}" }},')
    out.append("}")
    open(os.path.join(ADDON, "InstanceMobs.lua"), "w", encoding="utf-8").write("\n".join(out) + "\n")
    print(f"{total} mobs across {len(INST)} instances; {nb} bosses, {nt} exclusive trash drops")

if __name__ == "__main__":
    main(sys.argv[1])
