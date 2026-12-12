-- MinidoracatLangFor42 — MP 的 MOD 物品名在畫面要畫之前補修（HARDCODE_REGISTRY A32；issue #7）。
--
-- 專用伺服器上沒寫 DisplayName 的 MOD 物品，名稱就是物品全名（"VFX.StuffedSeitanRoast"）。ItemStats 封包對食物一律帶
-- 伺服器名稱、客戶端照收 setName（ItemStatsPacket.java:212-213,611-612）：烹飪中每遊戲分鐘（Food.java:386-388）、
-- 配方 OnCreate、部分用掉、新鮮度變化都會送，名稱一再被蓋回全名。ItemNameFix_Flx 的遷移層每遊戲分鐘才掃，
-- 開著的容器還有 30 秒節流（OpenPageScanGate_Flx），烤箱裡烹飪中的食物修不住。
-- 這裡分兩段在畫之前修：
--   1. 每幀：物品欄／戰利品清單的可見列、物品提示框指著的那件（名稱不是全名時每列兩次呼叫）。
--   2. 每次重新分組（refreshContainer）後：群組名像全名的整組修，有改就再分組一次。捲出畫面的列、折疊群組裡
--      非第一件被改回全名時，重排會把它（全名是 ASCII，排最前）帶進畫面，第 1 段在那一幀看不到它
--      （lang7j-cui3：10 列只看得到 9 列，第 10 列的 CannedBlackBeansOpen 每約 5 秒跳到第 1 列閃 1–2 幀）。
--
-- 只在 MP 客戶端裝：單機的物品名都是本機組的，不會是全名。
-- OnGameStart 才包：CleanUI 等 MOD 用同路徑檔整份換掉 ISInventoryPane（不保存原函式），載入期包可能被蓋掉。
ItemNameDisplayFlx = ItemNameDisplayFlx or {}
local Fix = ItemNameDisplayFlx

--- 修 pane 上一幀畫過、這一幀仍在可見範圍的列。pane.items 是原版與 CleanUI renderdetails 每幀重建的列表：
--- 第 y+1 列是群組表（第一件在 items[1]）或物品本身，畫在 y * itemHgt + YScroll。
--- 改了名就標 drawDirty，讓 renderdetails 接著 refreshContainer 照新名稱重新分組（同組其餘幾件由 fixGroups 修）。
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
        local row = rows[i]
        if type(row) == "table" then row = row.items and row.items[1] end
        if row and fix(row) then fixed = true end
    end
    if fixed and pane.inventory then pane.inventory:setDrawDirty(true) end
end

--- 修 refreshContainer 剛建好的群組：itemindex 以顯示名稱（可能帶 "equipped:" 等前綴）分組，
--- 名稱含 "." 才逐件交給 fixFullTypeName 判定（全名是 module.type；"." 只用來篩候選，中文名不會因此被改）。
--- @param pane ISInventoryPane
--- @return boolean 有物品改了名（呼叫端要再分組一次）
function Fix.fixGroups(pane)
    local index = pane.itemindex
    if not index then return false end
    local fixed = false
    local fix = ItemNameFixFlx.fixFullTypeName
    for name, group in pairs(index) do
        local items = group.items
        if items and type(name) == "string" and name:find(".", 1, true) then
            for i = 1, #items do
                if fix(items[i]) then fixed = true end
            end
        end
    end
    return fixed
end

local function install()
    if Fix.installed or not isClient() then return end
    Fix.installed = true

    local origRenderDetails = ISInventoryPane.renderdetails
    function ISInventoryPane:renderdetails(doDragged)
        if not doDragged then Fix.fixVisibleRows(self) end
        return origRenderDetails(self, doDragged)
    end

    local origRefresh = ISInventoryPane.refreshContainer
    function ISInventoryPane:refreshContainer()
        origRefresh(self)
        if Fix.fixGroups(self) then origRefresh(self) end
    end

    local origTooltipRender = ISToolTipInv.render
    function ISToolTipInv:render()
        if self.item then ItemNameFixFlx.fixFullTypeName(self.item) end
        return origTooltipRender(self)
    end
end
Events.OnGameStart.Add(install)
