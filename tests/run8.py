import lupa
L = lupa.LuaRuntime(unpack_returned_tuples=True)
L.execute(open('stubs.lua').read())
L.execute('''
function FrameClass:GetStringWidth() local t = rawget(self, "text") or ""; return #t * 6 end
function FrameClass:SetWidth(w) rawset(self, "w", w) end
function FrameClass:GetWidth() return rawget(self, "w") or 80 end
''')
ns = L.table()
for f in ["Core","Theme","Integrations","Pricing","RecipeMarket","Scanner","Analysis","Gear","Glow","UI","Highlight","Trainer","Disenchant","Tooltip"]:
    L.execute("return function(src, ns, n) local fn = assert(load(src, n)); fn('WoWForDummies', ns) end")(open(f"/home/claude/WoWForDummies/{f}.lua").read(), ns, f)
L.execute("""return function(ns)
  for _,fn in ipairs(ns.handlers.ADDON_LOADED) do fn('WoWForDummies') end
  ns:ScanTradeSkill()   -- Blacksmithing (from stubs) becomes current
  -- add a second cached profession
  ns.char.professions['Tailoring'] = { name='Tailoring', skill=100, maxSkill=150, recipes={ [50] = { name='Linen Bag', learned=true, difficulty=0, numSkillUps=1, output=100, qMin=1, qMax=1, reagents={{id=2,qty=3}} } }, count=1 }
  local UI = ns.UI
  local function show(label)
    local tabs = {}
    for _, b in ipairs(UI.rows and {} or {}) do end
    local profs = {}
    for _, e in ipairs(UI.view or {}) do profs[e.prof.name] = (profs[e.prof.name] or 0) + 1 end
    local p = {} for k, v in pairs(profs) do p[#p+1] = k..'='..v end
    print(label, '| showing:', UI.prof or 'ALL', '| rows by prof:', table.concat(p, ' '))
  end
  UI:Show(); UI:SetTab(2); show('open with Blacksmithing up')
  -- click "Both" (last profession tab)
  local bar
  for _, f in ipairs(ALLFRAMES) do if rawget(f, 'buttons') then bar = f end end
  local labels = {} for _, b in ipairs(bar.buttons) do labels[#labels+1] = rawget(b.label,'text') end
  print('tabs:', table.concat(labels, ' | '))
  bar.buttons[3]:GetScript('OnClick')(bar.buttons[3]); show('clicked Both')
  UI:Hide(); UI:Show(); show('reopened (Both remembered)')
  bar.buttons[2]:GetScript('OnClick')(bar.buttons[2]); show('clicked Tailoring')
  -- switch profession window to Tailoring then back to Blacksmithing
  ns.currentProf = 'Tailoring'; UI:Refresh(); show('profession window -> Tailoring')
  ns.currentProf = 'Blacksmithing'; UI:Refresh(); show('profession window -> Blacksmithing')
end""")(ns)
