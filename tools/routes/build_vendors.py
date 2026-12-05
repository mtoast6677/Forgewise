# Recipe vendors for Forgewise, from the VMaNGOS world database (GPL-2.0-or-later):
# which vendors sell each recipe item, where they stand (world coords; the addon
# converts them to map coords in game), which faction can use them, and the price.
import pickle
from collections import defaultdict
R = pickle.load(open('/home/claude/routes/vm2.pkl', 'rb'))
MAXB, PATCH = 5875, 10
def latest(rows, key, bk):
    d = {}
    for r in rows:
        if r[bk] <= (MAXB if bk == 'build' else PATCH) and (r[key] not in d or r[bk] > d[r[key]][bk]): d[r[key]] = r
    return d
ST = latest(R['spell_template'], 'entry', 'build')
ITEMS = latest(R['item_template'], 'entry', 'patch')
CT = latest(R['creature_template'], 'entry', 'patch')
FT = latest(R['faction_template'], 'id', 'build')
PROFS = {197, 171, 164, 333, 202, 165, 185, 129}
ALLI, HORDE = 2, 4
def sides(fid):
    f = FT.get(fid)
    if not f: return ''
    out = ''
    for tag, m in (('A', ALLI), ('H', HORDE)):
        if f['hostile_mask'] & m: continue
        out += tag
    return out
# vendors -> items
sells = defaultdict(list)   # item -> [(npc, limited)]
for r in R['npc_vendor']:
    sells[r['item']].append((r['entry'], bool(r['maxcount'])))
tmpl = defaultdict(list)
for r in R['npc_vendor_template']:
    tmpl[r['entry']].append((r['item'], bool(r['maxcount'])))
for npc, c in CT.items():
    if c.get('vendor_id'):
        for item, lim in tmpl.get(c['vendor_id'], []):
            sells[item].append((npc, lim))
# spawns
spawn = {}
for r in R['creature']:
    if r['map'] not in (0, 1): continue
    if not ((r['patch_min'] or 0) <= PATCH <= (r['patch_max'] if r['patch_max'] is not None else 10)): continue
    for k in ('id', 'id2', 'id3', 'id4'):
        n = r.get(k)
        if n and n not in spawn: spawn[n] = (r['map'], round(r['position_x'], 1), round(r['position_y'], 1))
recipes, npcs = {}, {}
for iid, it in ITEMS.items():
    if it['class'] != 9 or it['required_skill'] not in PROFS: continue
    teach = ST.get(it['spellid_1'] or 0)
    if not teach: continue
    sp = teach['effectTriggerSpell1'] if teach['effect1'] == 36 and teach['effectTriggerSpell1'] else it['spellid_1']
    craft = ST.get(sp)
    if not craft or not craft['name']: continue
    vs = []
    seen = set()
    for npc, lim in sells.get(iid, []):
        c = CT.get(npc)
        if not c or npc in seen or npc not in spawn: continue
        seen.add(npc)
        sd = sides(c['faction'])
        if not sd: continue
        m, x, y = spawn[npc]
        vs.append('%d:%s:%d:%s:%s:%d:%d' % (npc, sd, m, x, y, it['buy_price'] or 0, 1 if lim else 0))
        npcs[npc] = c['name'] + ('\t' + c['subname'] if c.get('subname') else '')
    if not vs: continue
    name = craft['name']
    if name in recipes and len(recipes[name][3]) >= len(vs): continue
    recipes[name] = (iid, it['required_skill'], it['required_skill_rank'] or 0, vs)
def q(s): return '"' + s.replace('\\', '\\\\').replace('"', '\\"') + '"'
out = ['-- Forgewise recipe vendors. Generated from the VMaNGOS world database (GPL v2 or later),',
       '-- https://github.com/vmangos/core: classic (patch 1.12) vendor stock, spawn points and factions.',
       '-- World of Warcraft content (c) Blizzard Entertainment. WoW Forever may differ; see CREDITS.txt.',
       '-- recipe["Craft name"] = "recipeItemID\\tskillLine\\treqSkill\\tvendor;vendor"',
       '--   vendor = npcID:sides(A/H):continent(0 EK,1 Kalimdor):worldX:worldY:price(copper):limited(1)',
       'local _, ns = ...', 'local N, R = {}, {}', 'ns.RecipeVendorData = { npc = N, recipe = R }']
for npc in sorted(npcs): out.append('N[%d]=%s' % (npc, q(npcs[npc])))
for name in sorted(recipes):
    iid, sk, rank, vs = recipes[name]
    out.append('R[%s]="%d\\t%d\\t%d\\t%s"' % (q(name), iid, sk, rank, ';'.join(vs)))
open('/home/claude/WoWForDummies/RecipeVendorData.lua', 'w').write('\n'.join(out) + '\n')
print(len(recipes), 'recipes,', len(npcs), 'vendors')
for n in ('Elixir of Fortitude', 'Red Linen Bag', 'Mithril Head Trout'):
    print(n, recipes.get(n))
