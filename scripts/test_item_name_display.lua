-- 測試 client/ISUI/ItemNameDisplay_Flx.lua（A32 顯示當下補修，issue #7）
-- 執行：lua scripts/test_item_name_display.lua（須在 repo 根目錄）
-- 驗：每幀只修清單可見列（範圍與原版 renderdetails 的可見判斷一致）、群組列取第一件、改了才標 drawDirty；
--     重新分組後群組名像全名的整組修、有改才再分組一次（捲出畫面的列、折疊群組非第一件，lang7j-cui3）；
--     包裝只在 MP 客戶端裝一次，且先修再交給原函式畫；提示框畫之前修指著的那件。

local passed, failed = 0, 0
local function check(cond, label)
    if cond then passed = passed + 1 else failed = failed + 1; print("FAIL " .. label) end
end

-- Kahlua 裡 Java 物品的 type() 是 "userdata"；純 Lua 用表模擬，登記在 STUB 讓 type() 照 Kahlua 回答
local STUB = setmetatable({}, { __mode = "k" })
local realType = type
type = function(v) if STUB[v] then return "userdata" end return realType(v) end

-- 物品：code＝名稱是全名；name 是清單分組用的顯示名稱（全名時是 "VFX.<t>"）
local fixedCalls = {}
ItemNameFixFlx = {
    fixFullTypeName = function(item)
        fixedCalls[#fixedCalls + 1] = item
        if item.code then item.code = false; return true end
        return false
    end,
}
local function nameOf(it) return it.code and ("VFX." .. it.t) or (it.local_ or ("zh-" .. it.t)) end

local client = true
function isClient() return client end
local onGameStart
Events = { OnGameStart = { Add = function(fn) onGameStart = fn end } }

local drawLog = {}
local refreshLog = {}
ISInventoryPane = {
    renderdetails = function(self, doDragged)
        local first = self.items and self.items[1]
        drawLog[#drawLog + 1] = { pane = self, dragged = doDragged, code = first and first.code }
    end,
    -- 原版／CleanUI：照目前名稱分組，itemindex[名稱].items 收全部成員
    refreshContainer = function(self)
        local index = {}
        for _, it in ipairs(self.inventory.items) do
            local key = (it.equipped and "equipped:" or "") .. nameOf(it)
            index[key] = index[key] or { items = {} }
            table.insert(index[key].items, it)
        end
        for _, g in pairs(index) do table.insert(g.items, 1, g.items[1]) end -- 表頭複本
        self.itemindex = index
        refreshLog[#refreshLog + 1] = index
    end,
}
local tipLog = {}
ISToolTipInv = { render = function(self) tipLog[#tipLog + 1] = { code = self.item and self.item.code } end }

dofile("MOD/MinidoracatLangFor42/Contents/mods/MinidoracatLangFor42/42/media/lua/client/ISUI/ItemNameDisplay_Flx.lua")
check(realType(onGameStart) == "function", "install registered on OnGameStart")

local function item(i, code, t)
    local it = { id = i, code = code, t = t or tostring(i) }
    STUB[it] = true
    return it
end

-- 100 列，每列 20 高、pane 高 200；偶數列是群組（第一件在 items[1]，同組名稱相同），奇數列是物品本身
local function makePane(scroll, codeRows)
    local rows, dirty = {}, { n = 0 }
    for i = 1, 100 do
        local code = codeRows[i] == true
        local it = item(i, code)
        rows[i] = (i % 2 == 0) and { items = { it, it, item(1000 + i, code), item(2000 + i, code) } } or it
    end
    return {
        items = rows, itemHgt = 20,
        getYScroll = function() return scroll end,
        getHeight = function() return 200 end,
        inventory = { setDrawDirty = function(_, v) dirty.n = dirty.n + 1; dirty.v = v end },
    }, dirty
end

local function ids()
    local t = {}
    for _, it in ipairs(fixedCalls) do t[#t + 1] = it.id end
    return t
end

-- 原版 renderdetails：第 y 列（0 起）畫在 y*h+scroll，top+h<0 或 top>HEIGHT 就不畫（ISInventoryPane.lua:2295-2298）
local function vanillaVisible(scroll, y) local top = y * 20 + scroll; return not (top + 20 < 0 or top > 200) end

for _, scroll in ipairs({ 0, -400, -1810, -5 }) do
    fixedCalls = {}
    local pane = makePane(scroll, {})
    ItemNameDisplayFlx.fixVisibleRows(pane)
    local got = {}
    for _, id in ipairs(ids()) do got[id] = true end
    local exact = true
    for i = 1, 100 do
        local visible = vanillaVisible(scroll, i - 1)
        if visible and not got[i] then exact = false end
        if got[i] and not visible then exact = false end
    end
    check(exact, "scroll " .. scroll .. ": fixes exactly the rows vanilla draws")
end

fixedCalls = {}
local pane, dirty = makePane(0, { [4] = true })
ItemNameDisplayFlx.fixVisibleRows(pane)
check(dirty.n == 1 and dirty.v == true, "a renamed row marks the container dirty once")
check(pane.items[4].items[1].code == false, "a group row's first item is fixed")
local onlyFirst = true
for _, it in ipairs(fixedCalls) do if it.id >= 1000 then onlyFirst = false end end
check(onlyFirst, "visible pass only costs one call per row (the rest of a group is left to the regroup)")

fixedCalls = {}
pane, dirty = makePane(0, {})
ItemNameDisplayFlx.fixVisibleRows(pane)
check(dirty.n == 0, "nothing renamed, container not marked dirty")

fixedCalls = {}
ItemNameDisplayFlx.fixVisibleRows({ items = {}, itemHgt = 20, getYScroll = function() return 0 end, getHeight = function() return 200 end })
check(#fixedCalls == 0, "empty row list is a no-op")
ItemNameDisplayFlx.fixVisibleRows({ itemHgt = 20 })
check(#fixedCalls == 0, "pane without rows is a no-op")

-- fixGroups：只碰名稱含 "." 的群組
fixedCalls = {}
check(ItemNameDisplayFlx.fixGroups({}) == false, "pane without itemindex is a no-op")
local a, b, dotted = item(1, false, "beans"), item(2, true, "beans"), item(3, false, "no2")
dotted.local_ = "No.2"
local idx = { ["zh-beans"] = { items = { a, a } }, ["VFX.beans"] = { items = { b, b } }, ["No.2"] = { items = { dotted, dotted } } }
check(ItemNameDisplayFlx.fixGroups({ itemindex = idx }) == true and b.code == false, "a group named like a full type is fixed")
local touchedA = false
for _, it in ipairs(fixedCalls) do if it == a then touchedA = true end end
check(not touchedA, "groups without a dot cost no Java call")
fixedCalls = {}
check(ItemNameDisplayFlx.fixGroups({ itemindex = { ["No.2"] = { items = { dotted, dotted } } } }) == false,
    "a dotted local name that is not a full type reports nothing fixed")

-- 單機不裝
client = false
onGameStart()
check(ItemNameDisplayFlx.installed ~= true, "single player: wrappers not installed")

client = true
local origRender, origRefresh = ISInventoryPane.renderdetails, ISInventoryPane.refreshContainer
onGameStart()
onGameStart()
check(ItemNameDisplayFlx.installed == true and ISInventoryPane.renderdetails ~= origRender
    and ISInventoryPane.refreshContainer ~= origRefresh, "MP client: renderdetails and refreshContainer wrapped")

fixedCalls, drawLog = {}, {}
pane = makePane(0, { [1] = true })
ISInventoryPane.renderdetails(pane, false)
check(#drawLog == 1 and drawLog[1].pane == pane and drawLog[1].dragged == false, "original renderdetails still draws (once, after a double install)")
check(drawLog[1].code == false, "visible row fixed before the original draws")

fixedCalls, drawLog = {}, {}
ISInventoryPane.renderdetails(pane, true)
check(#fixedCalls == 0 and #drawLog == 1, "dragged pass is not scanned")

-- lang7j-cui3：捲出畫面那列、折疊群組裡非第一件被改回全名；重新分組時就修好，再分組一次後沒有全名群組
local function noFullTypeGroup(index)
    for k in pairs(index) do if k:find("VFX.", 1, true) then return false end end
    return true
end
local first, second, hidden = item(11, false, "roast"), item(12, true, "roast"), item(13, true, "beans")
hidden.equipped = true
local p = { inventory = { items = { first, second, hidden } } }
refreshLog = {}
ISInventoryPane.refreshContainer(p)
check(#refreshLog == 2, "something renamed: regrouped once more")
check(noFullTypeGroup(p.itemindex) and p.itemindex["zh-roast"] and #p.itemindex["zh-roast"].items == 3,
    "collapsed group member and off-screen item are merged back under the local name")
refreshLog = {}
ISInventoryPane.refreshContainer(p)
check(#refreshLog == 1, "nothing to fix: grouped once")

local tipItem = item(7, true)
tipLog = {}
ISToolTipInv.render({ item = tipItem })
check(tipLog[1].code == false, "tooltip item fixed before the original renders")
ISToolTipInv.render({})
check(#tipLog == 2, "tooltip without item still renders")

print(string.format("passed=%d failed=%d", passed, failed))
os.exit(failed == 0 and 0 or 1)
