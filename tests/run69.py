# Disenchant tab lands after the last tab in the AH row (Blizzard + Auctionator), with Blizzard's gap
import lupa
src=open('run65.py').read()
head=src.split('res = L.execute')[0]
exec(head)
res = L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  ns.DEOption = function() return true end
  local function geo(f, l, r, t, b, sc)
    rawset(f, 'left', l); rawset(f, 'right', r); rawset(f, 'top', t); rawset(f, 'bottom', b)
    f.GetRight = function(s) return rawget(s, 'right') end
    f.GetTop = function(s) return rawget(s, 'top') end
    f.GetBottom = function(s) return rawget(s, 'bottom') end
    f.GetEffectiveScale = function() return sc or 1 end
    f.IsObjectType = function(_, k) return k == 'Button' end
    f:Show()
    return f
  end
  local ahf = geo(CreateFrame('Frame'), 100, 900, 700, 100)
  ahf.SetDisplayMode = function() end
  -- Blizzard: Buy 110-190, Sell 193-273, Auctions 276-356 (gap 3), row 70..100
  ahf.Tabs = { geo(CreateFrame('Button'), 110, 190, 100, 70), geo(CreateFrame('Button'), 193, 273, 100, 70), geo(CreateFrame('Button'), 276, 356, 100, 70) }
  -- Auctionator: 4 tabs after, the selected one raised by 4
  AuctionatorAHTabsContainer = CreateFrame('Frame')
  AuctionatorAHTabsContainer.Tabs = { geo(CreateFrame('Button'), 359, 439, 100, 70), geo(CreateFrame('Button'), 442, 522, 100, 70), geo(CreateFrame('Button'), 525, 605, 100, 70), geo(CreateFrame('Button'), 608, 700, 104, 74) }
  AuctionHouseFrame = ahf
  local real = C_Timer.After; C_Timer.After = function(d, fn) fn() end
  ns.Disenchant.AddTab()
  local tab = ns.Disenchant.tabButton
  local pt = tab and rawget(tab, 'lastPoint')
  check("tab made (" .. tostring(ns.Disenchant.tabStatus) .. ")", tab ~= nil)
  check(("after Auctionator's last tab with Blizzard's gap: x=%s (want 603)"):format(tostring(pt and pt[4])), pt and pt[1] == 'TOPLEFT' and pt[4] == 603)
  check(("same height as unselected tabs: y=%s (want -600)"):format(tostring(pt and pt[5])), pt and pt[5] == -600)
  -- another addon adds a tab later: re-placed
  local extra = geo(CreateFrame('Button', nil, ahf), 703, 783, 100, 70)
  rawset(ahf, 'kids', { extra })
  ahf.GetChildren = function(s) return table.unpack(rawget(s, 'kids')) end
  ns.Disenchant.PlaceTab()
  pt = rawget(tab, 'lastPoint')
  check(("moves past a tab added later: x=%s (want 686)"):format(tostring(pt and pt[4])), pt and pt[4] == 686)
  -- a button outside the tab row (e.g. a close button up top) is ignored
  local far = geo(CreateFrame('Button', nil, ahf), 850, 880, 690, 660)
  rawset(ahf, 'kids', { extra, far })
  ns.Disenchant.PlaceTab()
  pt = rawget(tab, 'lastPoint')
  check("ignores buttons outside the tab row", pt and pt[4] == 686)
  C_Timer.After = real
  return table.concat(out, "\n")
end""")(ns)
print(res); print("FAILS:", res.count("FAIL "))
