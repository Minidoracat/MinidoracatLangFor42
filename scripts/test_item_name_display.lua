-- 測試 client/ISUI/ItemNameDisplay_Flx.lua（A32 顯示當下補修，issue #7）
-- 執行：lua scripts/test_item_name_display.lua（須在 repo 根目錄）
-- 驗：只修清單可見列（範圍與原版 renderdetails 的可見判斷一致）、群組列取第一件、改了才標 drawDirty；
--     包裝只在 MP 客戶端裝一次，且先修再交給原函式畫；提示框畫之前修指著的那件。

local passed, failed = 0, 0
local function check(cond, label)
    if cond then passed = passed + 1 else failed = failed + 1; print("FAIL " .. label) end
end

-- Kahlua 裡 Java 物品的 type() 是 "userdata"；純 Lua 用表模擬，登記在 STUB 讓 type() 照 Kahlua 回答
local STUB = setmetatable({}, { __mode = "k" })
local realType = type
type = function(v) if STUB[v] then return "userdata" end return realType(v) end

local fixedCalls = {}
ItemNameFixFlx = {
    fixFullTypeName = function(item)
        fixedCalls[#fixedCalls + 1] = item
        if item.code then item.code = false; return true end
        return false
    end,
}

local client = true
function isClient() return client end
local onGameStart
Events = { OnGameStart = { Add = function(fn) onGameStart = fn end } }

local drawLog = {}
ISInventoryPane = { renderdetails = function(self, doDragged)
    local first = self.items and self.items[1]
    drawLog[#drawLog + 1] = { pane = self, dragged = doDragged, code = first and first.code }
end }
local tipLog = {}
ISToolTipInv = { render = function(self) tipLog[#tipLog + 1] = { code = self.item and self.item.code } end }

dofile("MOD/MinidoracatLangFor42/Contents/mods/MinidoracatLangFor42/42/media/lua/client/ISUI/ItemNameDisplay_Flx.lua")
check(realType(onGameStart) == "function", "install registered on OnGameStart")

local function item(i, code)
    local it = { id = i, code = code }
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
    local got, want = {}, {}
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
check(pane.items[4].items[3].code == false and pane.items[4].items[4].code == false,
    "a group whose first item had the full type is fixed whole")
local othersUntouched = true
for _, it in ipairs(fixedCalls) do if it.id >= 1000 and it.id ~= 1004 and it.id ~= 2004 then othersUntouched = false end end
check(othersUntouched, "groups whose first item is fine only cost one call")

fixedCalls = {}
pane, dirty = makePane(0, {})
ItemNameDisplayFlx.fixVisibleRows(pane)
check(dirty.n == 0, "nothing renamed, container not marked dirty")

fixedCalls = {}
ItemNameDisplayFlx.fixVisibleRows({ items = {}, itemHgt = 20, getYScroll = function() return 0 end, getHeight = function() return 200 end })
check(#fixedCalls == 0, "empty row list is a no-op")
ItemNameDisplayFlx.fixVisibleRows({ itemHgt = 20 })
check(#fixedCalls == 0, "pane without rows is a no-op")

-- 單機不裝
client = false
onGameStart()
check(ItemNameDisplayFlx.installed ~= true, "single player: wrappers not installed")

client = true
local origRender = ISInventoryPane.renderdetails
onGameStart()
onGameStart()
check(ItemNameDisplayFlx.installed == true and ISInventoryPane.renderdetails ~= origRender, "MP client: renderdetails wrapped")

fixedCalls, drawLog = {}, {}
pane = makePane(0, { [1] = true })
ISInventoryPane.renderdetails(pane, false)
check(#drawLog == 1 and drawLog[1].pane == pane and drawLog[1].dragged == false, "original renderdetails still draws (once, after a double install)")
check(drawLog[1].code == false, "visible row fixed before the original draws")

fixedCalls, drawLog = {}, {}
ISInventoryPane.renderdetails(pane, true)
check(#fixedCalls == 0 and #drawLog == 1, "dragged pass is not scanned")

local tipItem = item(7, true)
tipLog = {}
ISToolTipInv.render({ item = tipItem })
check(tipLog[1].code == false, "tooltip item fixed before the original renders")
ISToolTipInv.render({})
check(#tipLog == 2, "tooltip without item still renders")

print(string.format("passed=%d failed=%d", passed, failed))
os.exit(failed == 0 and 0 or 1)
