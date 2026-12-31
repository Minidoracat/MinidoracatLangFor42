-- 測試 client/ISUI/ItemNameDisplay_Flx.lua（A32 顯示當下補修，issue #7）
-- 執行：lua scripts/test_item_name_display.lua（須在 repo 根目錄）
-- 驗：每幀只修清單可見列（範圍與原版 renderdetails 的可見判斷一致）、每列只看第一件、改了才標 drawDirty；
--     拖曳中的選取列不管原位置都修；重新分組前修容器每一件、原函式只跑一次；
--     串起來（lang7j-cui3）：捲出畫面那列被改回全名，renderdetails 因 dirty 重新分組後畫出來的仍是本機名；
--     包裝只在 MP 客戶端裝一次，且先修再交給原函式畫；提示框畫之前修指著的那件（流體／能源提示框不是物品，不修）。

local passed, failed = 0, 0
local function check(cond, label)
    if cond then passed = passed + 1 else failed = failed + 1; print("FAIL " .. label) end
end

-- Kahlua 裡 Java 物品的 type() 是 "userdata"；純 Lua 用表模擬，登記在 STUB 讓 type() 照 Kahlua 回答
local STUB = setmetatable({}, { __mode = "k" })
local realType = type
type = function(v) if STUB[v] then return "userdata" end return realType(v) end

-- 物品：code＝名稱是全名；分組用的顯示名稱全名時是 "VFX.<t>"（ASCII，排在本機名 "zh-<t>" 前面）
local fixedCalls = {}
ItemNameFixFlx = {
    fixFullTypeName = function(item)
        fixedCalls[#fixedCalls + 1] = item
        if item.code then item.code = false; return true end
        return false
    end,
    fixItemName = function(item) item.code = false end,
}
local function nameOf(it) return it.code and ("VFX." .. it.t) or ("zh-" .. it.t) end
local function item(i, code, t)
    local it = { id = i, code = code, t = t or tostring(i) }
    STUB[it] = true
    return it
end
-- 原版 instanceof 對 nil 回 false；這裡只有 item() 做出來的才是 InventoryItem
function instanceof(o, cls) return cls == "InventoryItem" and o ~= nil and STUB[o] == true end
local function javaList(arr)
    return { size = function() return #arr end, get = function(_, i) return arr[i + 1] end }
end

local client = true
function isClient() return client end
local onGameStart
local onTick = {}
Events = { OnGameStart = { Add = function(fn) onGameStart = fn end }, OnTick = { Add = function(fn) onTick[#onTick + 1] = fn end } }

-- 原版／CleanUI 的替身：refreshContainer 照 inventory:getItems() 目前名稱分組並排序（名稱升冪）；
-- renderdetails 容器 dirty 就先分組，再重建 self.items、記下畫得到的列（前 VISIBLE 列）與拖曳列畫出的名稱
local VISIBLE = 3
local refreshCount, drawLog = 0, {}
ISInventoryPane = {
    refreshContainer = function(self)
        refreshCount = refreshCount + 1
        local index, list = {}, {}
        local items = self.inventory:getItems()
        for i = 0, items:size() - 1 do
            local it = items:get(i)
            local key = nameOf(it)
            if not index[key] then index[key] = { name = key, items = {} }; list[#list + 1] = index[key] end
            table.insert(index[key].items, it)
        end
        for _, g in ipairs(list) do table.insert(g.items, 1, g.items[1]) end -- 表頭複本
        table.sort(list, function(a, b) return a.name < b.name end)
        self.itemslist = list
        self.inventory.dirty = false
    end,
    renderdetails = function(self, doDragged)
        local drawn = {}
        if doDragged then
            for i in pairs(self.selected or {}) do drawn[#drawn + 1] = nameOf(self.items[i].items[1]) end
        else
            if self.inventory.dirty then self:refreshContainer() end
            self.items = {}
            for i, g in ipairs(self.itemslist) do
                self.items[i] = g
                if i <= VISIBLE then drawn[#drawn + 1] = g.name end
            end
        end
        drawLog[#drawLog + 1] = { pane = self, dragged = doDragged, drawn = drawn }
    end,
}
local tipLog = {}
ISToolTipInv = { render = function(self) tipLog[#tipLog + 1] = { code = self.item and self.item.code } end }
local haloLog = {}
forageClient = { showForageHalo = function(character, items)
    haloLog[#haloLog + 1] = { character = character, names = {} }
    for i, it in ipairs(items or {}) do haloLog[#haloLog].names[i] = nameOf(it) end
end }

dofile("MOD/MinidoracatLangFor42/Contents/mods/MinidoracatLangFor42/42/media/lua/client/ISUI/ItemNameDisplay_Flx.lua")
check(realType(onGameStart) == "function", "install registered on OnGameStart")

-- 100 列，每列 20 高、pane 高 200；偶數列是群組（第一件在 items[1]），奇數列是物品本身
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
check(onlyFirst, "visible pass costs one call per row (the rest of a group is fixed before the regroup)")

fixedCalls = {}
pane, dirty = makePane(0, {})
ItemNameDisplayFlx.fixVisibleRows(pane)
check(dirty.n == 0, "nothing renamed, container not marked dirty")

fixedCalls = {}
ItemNameDisplayFlx.fixVisibleRows({ items = {}, itemHgt = 20, getYScroll = function() return 0 end, getHeight = function() return 200 end })
check(#fixedCalls == 0, "empty row list is a no-op")
ItemNameDisplayFlx.fixVisibleRows({ itemHgt = 20 })
check(#fixedCalls == 0, "pane without rows is a no-op")

-- 拖曳：選取列在畫面外也修，不標 dirty；沒在拖就不掃
fixedCalls = {}
pane, dirty = makePane(0, { [99] = true })
pane.selected = { [99] = pane.items[99] }
ItemNameDisplayFlx.fixDraggedRows(pane)
check(#fixedCalls == 0, "not dragging: selected rows are not scanned")
pane.dragging, pane.dragStarted = 1, true
ItemNameDisplayFlx.fixDraggedRows(pane)
check(pane.items[99].code == false and dirty.n == 0, "dragged off-screen selected row fixed without marking dirty")

-- 分組前修容器每一件：同組兩件不同物品都修（只修第一件的回歸會漏第二件）
fixedCalls = {}
local b1, b2, ok = item(21, true, "beans"), item(22, true, "beans"), item(23, false, "roast")
ItemNameDisplayFlx.fixContainer({ getItems = function() return javaList({ b1, b2, ok }) end })
check(b1.code == false and b2.code == false, "every item in the container is fixed, not only a group's first")
check(#fixedCalls == 3, "one fix call per item")
ItemNameDisplayFlx.fixContainer(nil)
check(#fixedCalls == 3, "pane without inventory is a no-op")

-- 單機不裝
client = false
onGameStart()
check(ItemNameDisplayFlx.installed ~= true and #onTick == 0, "single player: wrappers and tick check not installed")

client = true
local origRender, origRefresh = ISInventoryPane.renderdetails, ISInventoryPane.refreshContainer
onGameStart()
onGameStart()
check(ItemNameDisplayFlx.installed == true and ISInventoryPane.renderdetails ~= origRender
    and ISInventoryPane.refreshContainer ~= origRefresh and #onTick == 1, "MP client: renderdetails and refreshContainer wrapped, tick check added")
local wrappedRender = ISInventoryPane.renderdetails
onTick[1]()
check(ISInventoryPane.renderdetails == wrappedRender, "tick does not wrap its own wrapper again")

-- CleanUI＋Snake Utils 把自己的 renderdetails 寫回、CleanUI 切換模式換掉整個類別：下一個 tick 重包
local restoredRuns = 0
local realPane = ISInventoryPane
ISInventoryPane.renderdetails = function(self, doDragged) restoredRuns = restoredRuns + 1; return origRender(self, doDragged) end
onTick[1]()
fixedCalls = {}
local rp, rdirty = makePane(0, { [1] = true })
rp.itemslist, rp.inventory.dirty = {}, false
ISInventoryPane.renderdetails(rp, false)
check(restoredRuns == 1 and rdirty.n == 1 and #fixedCalls > 0, "renderer written back by another mod is wrapped again on the next tick")
local swapped = { renderdetails = function() end, refreshContainer = function() end }
local swappedRender, swappedRefresh = swapped.renderdetails, swapped.refreshContainer
ISInventoryPane = swapped
onTick[1]()
check(swapped.renderdetails ~= swappedRender and swapped.refreshContainer ~= swappedRefresh, "swapped pane class is wrapped on the next tick")
ISInventoryPane = realPane
ISInventoryPane.renderdetails = wrappedRender

-- 串起來（lang7j-cui3）：5 列只看得到 3 列。伺服器把可見的 a 和捲出畫面的 e、折疊群組裡的第二件 c2 改回全名；
-- 補修修好 a、標 dirty → renderdetails 重新分組（只一次）→ 畫出來的 3 列都是本機名
local a, bb, c1, c2, d, e = item(31, false, "a"), item(32, false, "b"), item(33, false, "c"), item(34, false, "c"), item(35, false, "d"), item(36, false, "e")
local inv = { items = { a, bb, c1, c2, d, e } }
inv.getItems = function(self) return javaList(self.items) end
inv.setDrawDirty = function(self, v) self.dirty = v end
local p = setmetatable({ inventory = inv, itemHgt = 20, getYScroll = function() return 0 end, getHeight = function() return 40 end },
    { __index = ISInventoryPane })
p:refreshContainer()
p:renderdetails(false)
a.code, e.code, c2.code = true, true, true
refreshCount, drawLog = 0, {}
p:renderdetails(false)
check(refreshCount == 1, "the regroup runs the original once")
local allLocal = true
for _, name in ipairs(drawLog[1].drawn) do if name:sub(1, 4) == "VFX." then allLocal = false end end
check(#drawLog == 1 and #drawLog[1].drawn == 3 and allLocal, "off-screen row and collapsed group member never drawn as full type after the regroup")
check(#p.items == 5 and #p.items[3].items == 3, "collapsed group stays one row (header + 2 items)")

fixedCalls, drawLog = {}, {}
p:renderdetails(true)
check(#fixedCalls == 0 and #drawLog == 1, "dragged pass without a drag scans nothing")

-- 拖曳中：捲出畫面的選取列 e 又被改回全名，拖曳那一遍畫在游標旁的是本機名，不重新分組
e.code = true
p.dragging, p.dragStarted, p.selected = 1, true, { [5] = p.items[5] }
refreshCount, drawLog, inv.dirty = 0, {}, nil
p:renderdetails(true)
check(drawLog[1].drawn[1] == "zh-e" and refreshCount == 0 and not inv.dirty, "dragged off-screen row drawn with the local name, no regroup")

local tipItem = item(7, true)
tipLog = {}
ISToolTipInv.render({ item = tipItem })
check(tipLog[1].code == false, "tooltip item fixed before the original renders")
ISToolTipInv.render({})
check(#tipLog == 2, "tooltip without item still renders")
-- 流體條／能源條的提示框：item 是 FluidContainer／Resource（沒有 getFullType），不修、照樣畫
fixedCalls = {}
local fluid = { DoTooltip = function() end }
ISToolTipInv.render({ item = fluid })
check(#fixedCalls == 0 and #tipLog == 3, "non-item tooltip (fluid/energy) skips the fix and still renders")

-- 採集當下的頭頂提示：伺服器另外送來的物品，畫之前先修
forageClient.showForageHalo("player", { item(8, true, "m"), item(9, true, "n") })
check(#haloLog == 1 and haloLog[1].character == "player" and haloLog[1].names[1] == "zh-m" and haloLog[1].names[2] == "zh-n",
    "forage halo items fixed before the original shows them")
forageClient.showForageHalo(nil, nil)
check(#haloLog == 2, "forage halo without items still reaches the original")

print(string.format("passed=%d failed=%d", passed, failed))
os.exit(failed == 0 and 0 or 1)
