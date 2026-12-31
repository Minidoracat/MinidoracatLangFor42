-- MinidoracatLangFor42 — MP 的 MOD 物品名與野採食物名在畫面要畫之前補修（HARDCODE_REGISTRY A32；issue #7、#9）。
--
-- 專用伺服器上沒寫 DisplayName 的 MOD 物品，名稱就是物品全名（"VFX.StuffedSeitanRoast"）。ItemStats 封包對食物一律帶
-- 伺服器名稱、客戶端照收 setName（ItemStatsPacket.java:212-213,611-612）：烹飪中每遊戲分鐘（Food.java:386-388）、
-- 配方 OnCreate、部分用掉、新鮮度變化都會送，名稱一再被蓋回全名。ItemNameFix_Flx 的遷移層每遊戲分鐘才掃，
-- 開著的容器還有 30 秒節流（OpenPageScanGate_Flx），烤箱裡烹飪中的食物修不住。
-- 加熱中的野採食物「馬鈴薯 (Wild)」也一樣被蓋回伺服器那份（A20）。
-- 這裡分兩段在畫之前修（一般名稱每件三次呼叫）：
--   1. 每幀：物品欄／戰利品清單的可見列、拖曳中的選取列、物品提示框指著的那件。
--   2. 每次重新分組（refreshContainer）前：容器裡每一件。捲出畫面的列、折疊群組裡非第一件被改回全名時，
--      照名稱重排會把它（全名是 ASCII，排最前）帶進畫面，第 1 段那一幀看不到它
--      （lang7j-cui3：10 列只看得到 9 列，第 10 列的 CannedBlackBeansOpen 每約 5 秒跳到第 1 列閃 1–2 幀）。
--      分組前修、只分組一次：分組後再修就得再分組，原函式跑兩次會弄丟選取（只還原群組第一件）與 CleanUI 的 Shift 錨點。
--
-- 只在 MP 客戶端裝：單機的物品名都是本機組的，不會是全名。
-- OnGameStart 才包：CleanUI 等 MOD 用同路徑檔整份換掉 ISInventoryPane（不保存原函式），載入期包可能被蓋掉。
-- 之後每 tick 看一次物品欄的兩個方法還是不是這裡包的，不是就重包：CleanUI 開著 Snake Utils 時在前幾個 tick 把
-- 自己的 renderdetails 寫回（CleanUI_SnakeUtilsRenderCompat.lua restoreCleanUIRenderer）；CleanUI 切換介面模式會把
-- ISInventoryPane 整個換成另一個類別（CleanUI_InventoryUIModeSwitcher.lua CleanUI_applyInventoryMode）。
ItemNameDisplayFlx = ItemNameDisplayFlx or {}
local Fix = ItemNameDisplayFlx

--- 列的代表物品：群組表取第一件（items[1]），否則就是物品本身。
local function rowItem(row)
    if type(row) == "table" then return row.items and row.items[1] end
    return row
end

--- 修 pane 上一幀畫過、這一幀仍在可見範圍的列。pane.items 是原版與 CleanUI renderdetails 每幀重建的列表：
--- 第 y+1 列畫在 y * itemHgt + YScroll。改了名就標 drawDirty，讓 renderdetails 接著 refreshContainer 照新名稱重新分組。
--- @param pane ISInventoryPane
function Fix.fixVisibleRows(pane)
    local rows = pane.items
    local n = rows and #rows or 0
    local h = pane.itemHgt
    if n == 0 or not h or h <= 0 then return end
    local scroll = pane:getYScroll()
    -- 第 y 列 top＝y*h+scroll，top+h<0 或 top>高度 就不畫（原版 ISInventoryPane.lua renderdetails 的 topOfItem 判斷）
    local first = math.max(1, math.ceil(-scroll / h))
    local last = math.min(n, math.floor((pane:getHeight() - scroll) / h) + 1)
    local fixed = false
    local fix = ItemNameFixFlx.fixFullTypeName
    for i = first, last do
        local it = rowItem(rows[i])
        if it and fix(it) then fixed = true end
    end
    if fixed and pane.inventory then pane.inventory:setDrawDirty(true) end
end

--- 拖曳中的選取列不管原位置在不在畫面裡都畫在游標旁（原版 renderdetails 的 isDragging）。只改名不標 dirty：
--- 拖曳途中重新分組會換掉 selected 的列號。
--- @param pane ISInventoryPane
function Fix.fixDraggedRows(pane)
    local rows, selected = pane.items, pane.selected
    if not (rows and selected and pane.dragging ~= nil and pane.dragStarted) then return end
    local fix = ItemNameFixFlx.fixFullTypeName
    for i in pairs(selected) do
        local it = rowItem(rows[i])
        if it then fix(it) end
    end
end

--- refreshContainer 分組前修容器裡每一件（原函式接著照 inventory:getItems() 的目前名稱分組）。
--- @param inventory ItemContainer|nil
function Fix.fixContainer(inventory)
    local items = inventory and inventory:getItems()
    if not items then return end
    local fix = ItemNameFixFlx.fixFullTypeName
    for i = 0, items:size() - 1 do fix(items:get(i)) end
end

local ours = {} -- 這裡做出來的包裝函式

--- 目前的 ISInventoryPane 類別上 renderdetails／refreshContainer 不是這裡包的就包一層（已包過只比對兩次）。
function Fix.wrapPane()
    local pane = ISInventoryPane
    local origRender = pane.renderdetails
    if origRender and not ours[origRender] then
        local w = function(self, doDragged)
            if doDragged then Fix.fixDraggedRows(self) else Fix.fixVisibleRows(self) end
            return origRender(self, doDragged)
        end
        ours[w] = true
        pane.renderdetails = w
    end
    local origRefresh = pane.refreshContainer
    if origRefresh and not ours[origRefresh] then
        local w = function(self)
            Fix.fixContainer(self.inventory)
            return origRefresh(self)
        end
        ours[w] = true
        pane.refreshContainer = w
    end
end

local function install()
    if Fix.installed or not isClient() then return end
    Fix.installed = true
    Fix.wrapPane()
    Events.OnTick.Add(Fix.wrapPane)

    -- ISToolTipInv 也拿 FluidContainer、ResourceFluid／ResourceEnergy 畫（Fluids/ISFluidBar.lua、ISEnergyBar.lua），它們沒有 getFullType
    local origTooltipRender = ISToolTipInv.render
    function ISToolTipInv:render()
        if instanceof(self.item, "InventoryItem") then ItemNameFixFlx.fixFullTypeName(self.item) end
        return origTooltipRender(self)
    end

    -- 採集當下角色頭上的提示，拿的是伺服器另外送來的一份物品（forageServer.lua showForageHalo），不在任何容器裡（issue #9）
    local origForageHalo = forageClient.showForageHalo
    function forageClient.showForageHalo(character, items)
        for _, item in ipairs(items or {}) do ItemNameFixFlx.fixItemName(item) end
        return origForageHalo(character, items)
    end
end
Events.OnGameStart.Add(install)
