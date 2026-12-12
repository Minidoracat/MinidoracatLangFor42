-- MinidoracatLangFor42 — MP 的 MOD 物品名在畫面要畫之前補修（HARDCODE_REGISTRY A32；issue #7）。
--
-- 專用伺服器上沒寫 DisplayName 的 MOD 物品，名稱就是物品全名（"VFX.StuffedSeitanRoast"）。ItemStats 封包對食物一律帶
-- 伺服器名稱、客戶端照收 setName（ItemStatsPacket.java:212-213,611-612）：烹飪中每遊戲分鐘（Food.java:386-388）、
-- 配方 OnCreate、部分用掉、新鮮度變化都會送，名稱一再被蓋回全名。ItemNameFix_Flx 的遷移層每遊戲分鐘才掃，
-- 開著的容器還有 30 秒節流（OpenPageScanGate_Flx），烤箱裡烹飪中的食物修不住。
-- 這裡在畫之前只修看得到的那幾件：物品欄／戰利品清單的可見列、物品提示框指著的那件。名稱不是全名時每件只花兩次呼叫。
--
-- 只在 MP 客戶端裝：單機的物品名都是本機組的，不會是全名。
-- OnGameStart 才包：CleanUI 等 MOD 用同路徑檔整份換掉 ISInventoryPane（不保存原函式），載入期包可能被蓋掉。
ItemNameDisplayFlx = ItemNameDisplayFlx or {}
local Fix = ItemNameDisplayFlx

--- 修 pane 上一幀畫過、這一幀仍在可見範圍的列。pane.items 是原版與 CleanUI renderdetails 每幀重建的列表：
--- 第 y+1 列是群組表（第一件在 items[1]）或物品本身，畫在 y * itemHgt + YScroll。
--- 群組照名稱分（ISInventoryPane:refreshContainer 的 itemindex），第一件是全名＝整組都是：整組一起修，
--- 否則只修第一件、標 drawDirty 重新分組後，其餘幾件會自成一列、帶著全名畫一幀（lang7d-green-a 44 幀）。
--- 改了名就標 drawDirty，讓原版 renderdetails 接著 refreshContainer 照新名稱重新分組。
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
        if type(row) == "table" then
            local group = row.items
            if group and group[1] and fix(group[1]) then
                fixed = true
                for j = 2, #group do fix(group[j]) end
            end
        elseif row and fix(row) then
            fixed = true
        end
    end
    if fixed and pane.inventory then pane.inventory:setDrawDirty(true) end
end

local function install()
    if Fix.installed or not isClient() then return end
    Fix.installed = true

    local origRenderDetails = ISInventoryPane.renderdetails
    function ISInventoryPane:renderdetails(doDragged)
        if not doDragged then Fix.fixVisibleRows(self) end
        return origRenderDetails(self, doDragged)
    end

    local origTooltipRender = ISToolTipInv.render
    function ISToolTipInv:render()
        if self.item then ItemNameFixFlx.fixFullTypeName(self.item) end
        return origTooltipRender(self)
    end
end
Events.OnGameStart.Add(install)
