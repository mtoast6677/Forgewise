# Forgewise's own profession leveling routes, built from 1.12 recipe data
# (VMaNGOS world DB, GPL-2.0-or-later): trainer/starting recipes only, skill-up
# chance from each recipe's orange/yellow/grey thresholds, cost from vendor
# prices where a reagent is sold, else a market estimate (3x vendor sell value).
import pickle, math
from collections import defaultdict
R = pickle.load(open('/home/claude/routes/vm.pkl', 'rb'))
MAXB = 5875
def latest(rows, key, bk='build'):
    d = {}
    for r in rows:
        if r[bk] <= MAXB and (r[key] not in d or r[bk] > d[r[key]][bk]): d[r[key]] = r
    return d
ST = latest(R['spell_template'], 'entry')
ITEMS = {}
for r in R['item_template']:
    if r['patch'] <= 10 and (r['entry'] not in ITEMS or r['patch'] > ITEMS[r['entry']]['patch']): ITEMS[r['entry']] = r
SLA = {}
for r in R['skill_line_ability']:
    if r['build'] <= MAXB:
        k = (r['skill_id'], r['spell_id'])
        if k not in SLA or r['build'] > SLA[k]['build']: SLA[k] = r
trainer_rows = [r for r in R['npc_trainer_template'] + R['npc_trainer'] if (r['build_min'] or 0) <= MAXB <= (r['build_max'] or 99999)]
teach = defaultdict(list)
for r in trainer_rows:
    s = ST.get(r['spell'])
    if not s: continue
    tgt = s['effectTriggerSpell1'] if s['effect1'] == 36 else r['spell']
    teach[tgt].append(r['reqskillvalue'] or 0)
vendor_items = {r['item'] for r in R['npc_vendor'] + R['npc_vendor_template'] if not r['maxcount']}


import json, statistics
PDB = json.load(open('/home/claude/routes/pdb_forever.json'))
PTR = {int(k): v for k, v in json.load(open('/home/claude/routes/polestar_trainers.json')).items()}
PROFS = {197: 'Tailoring', 171: 'Alchemy', 164: 'Blacksmithing', 333: 'Enchanting', 202: 'Engineering',
         165: 'Leatherworking', 185: 'Cooking', 129: 'First Aid'}
def dif(r): return [r['difficulty'][k] for k in sorted(r['difficulty'], key=int)]
GAP = {}
for sk, t in PDB['core'].items():
    g = [dif(r)[1] - dif(r)[0] for sp, r in t.items() if 'requiredSkill' not in PDB['borrowed'].get(sp, {}) and r.get('requiredSkill') and dif(r)[0] > 1]
    GAP[int(sk)] = int(statistics.median(g)) if g else 15
ESTIMATED = set()
SEEN = json.load(open('/home/claude/routes/seen_trainer.json'))   # learn levels read off Forever trainers in game
SEEN_NAMES = {}
PNAME = {197: 'Tailoring', 171: 'Alchemy', 164: 'Blacksmithing', 333: 'Enchanting', 202: 'Engineering', 165: 'Leatherworking', 185: 'Cooking', 129: 'First Aid'}
for _n, (_req, _prof) in SEEN.items():
    for _k, _v in PNAME.items():
        if _v == _prof: SEEN_NAMES.setdefault(_k, set()).add(_n)
def recipes_for(skill):
    out, byname = {}, {}
    core, names = PDB['core'][str(skill)], PDB['names'][str(skill)]
    for sp, r in core.items():
        spi = int(sp)
        if sp in PDB['hidden']: continue
        auto = PDB['acquire'].get(sp) == 1
        nm = names.get(sp, {}).get('name')
        listed = (spi in PTR) or ('t' in PDB['sources'].get(sp, {}))
        taught = listed or (nm in SEEN_NAMES.get(skill, set()))
        if not auto and not taught: continue   # trainers: Forever lists (Polestar Codex) + vanilla lists + seen in game
        reag = [(int(i), n) for i, n in r['reagents'].items()]
        if not reag: continue
        d = dif(r)
        if d[3] <= 1: continue
        borrowed = 'requiredSkill' in PDB['borrowed'].get(sp, {})
        if auto: learn, est = 1, False
        elif not borrowed and r.get('requiredSkill'): learn, est = r['requiredSkill'], False
        elif d[0] > 1: learn, est = d[0], False
        else:
            learn = max(1, (d[1] - GAP[skill]) // 5 * 5)
            if r.get('requiredSkill'): learn = min(learn, r['requiredSkill'])
            est = True
        name = names.get(sp, {}).get('name')
        if not name: continue
        sv = SEEN.get(name)
        if sv and sv[1] == PNAME[skill] and sv[0] and not auto:
            learn, est = sv[0], False
        rec = dict(id=spi, name=name, req=learn, yellow=d[1], grey=d[3], known=auto, reag=reag,
                   makes=r.get('craftedItemId') or 0, est=est, own=not borrowed, listed=listed or auto)
        # one recipe per name: prefer Forever's own data over a copied-from-vanilla twin
        prev = byname.get(name)
        # twins: the trainer-listed version wins (that is what trainers teach in game), then Forever's own data
        if prev and (prev['listed'], prev['own']) >= (rec['listed'], rec['own']): continue
        if prev: out.pop(prev['id'], None)
        byname[name] = rec
        out[spi] = rec
        if est: ESTIMATED.add((skill, name, learn))
    return out
# reagents with no known price (new in Forever) make a recipe unplannable
def build(skill):
    recs = recipes_for(skill)
    made_by = defaultdict(list)
    for r in recs.values():
        if r['makes']: made_by[r['makes']].append(r)
    memo = {}
    def item_cost(it, depth=0):
        if it in memo: return memo[it]
        row = ITEMS.get(it, {})
        if it in vendor_items and row.get('buy_price'):
            c = row['buy_price'] / max(1, row.get('buy_count') or 1)
        elif not row:
            c = 10 ** 7          # item unknown to the 1.12 data (new in Forever): don't plan on it
        else:
            c = max(3 * (row.get('sell_price') or 0), 5)
            if depth < 3:
                for r in made_by.get(it, []):
                    c = min(c, recipe_cost(r, depth + 1))
        memo[it] = c
        return c
    def recipe_cost(r, depth=0):
        return sum(item_cost(i, depth) * n for i, n in r['reag'])
    def chance(r, s):
        if s < r['req'] or s >= r['grey']: return 0
        if s < r['yellow']: return 1.0
        return (r['grey'] - s) / max(1, r['grey'] - r['yellow'])
    cap = 300
    best = []
    for s in range(1, cap):
        opts = []
        for r in recs.values():
            p = chance(r, s)
            if p >= 0.3:        # never plan on greenish odds below 30%
                opts.append((recipe_cost(r) / p, r['name'], r, p))
        if not opts:
            best.append(None); continue
        opts.sort(key=lambda o: (o[0], o[1]))
        best.append(opts[0])
    # merge into steps
    steps = []
    for i, o in enumerate(best):
        s = i + 1
        if o is None: continue
        r, p = o[2], o[3]
        if steps and steps[-1]['name'] == r['name'] and steps[-1]['to'] == s:
            steps[-1]['to'] = s + 1; steps[-1]['crafts'] += 1 / p
        else:
            steps.append(dict(frm=s, to=s + 1, name=r['name'], crafts=1 / p, r=r))
    # fold steps shorter than 3 points into a neighbour that can still make points there
    changed = True
    while changed:
        changed = False
        for i, st in enumerate(steps):
            if st['to'] - st['frm'] >= 3 or len(steps) == 1: continue
            for j in (i - 1, i + 1):
                if 0 <= j < len(steps):
                    nb = steps[j]
                    ok = all(chance(nb['r'], s) >= 0.3 for s in range(st['frm'], st['to']))
                    if ok:
                        extra = sum(1 / chance(nb['r'], s) for s in range(st['frm'], st['to']))
                        nb['frm'] = min(nb['frm'], st['frm']); nb['to'] = max(nb['to'], st['to']); nb['crafts'] += extra
                        steps.pop(i); changed = True
                        break
            if changed: break
    out = []
    for st in steps:
        out.append((st['frm'], st['to'], st['name'], int(math.ceil(st['crafts'])), 'K' if st['r']['known'] else 'T', st['r']))
    return out


def lua_str(s): return '"' + s.replace('\\', '\\\\').replace('"', '\\"') + '"'
lines, report = [], {}
for sk, name in PROFS.items():
    route = build(sk)
    report[name] = [(f, t, n, c, src, r['req'], r['yellow'], r['grey'], r['est']) for f, t, n, c, src, r in route]
    lines.append('R["%s"] = {' % name)
    for f, t, n, c, src, r in route:
        lines.append('    { %d, %d, %s, %d, "%s" },' % (f, t, lua_str(n), c, src))
    lines.append('}')
    print(name, len(route), 'steps; ends at', route[-1][1] if route else None)
open('/home/claude/routes/routes_forever.lua', 'w').write('\n'.join(lines) + '\n')
json.dump(report, open('/home/claude/routes/report_forever.json', 'w'))
