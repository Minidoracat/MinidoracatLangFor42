-- MinidoracatLangFor42 — MP 按「加入最愛」「能否用於製作」時，不把本機語言的食物名稱寫進伺服器存檔（HARDCODE_REGISTRY A34）。
--
-- 官方這兩個選單呼叫 setFavorite(fav, true)／setNoRecipes，都走 InventoryItem.syncItemFields。食物覆寫版另外送一個
-- ItemStats（Food.java:2236-2255），無條件帶 getDisplayName()（ItemStatsPacket.java:211-213），伺服器照收 setName
-- 並存檔（:553-554）：玩家畫面上的譯名就成了大家看到的名稱，重開伺服器也還在。沒裝本包一樣會發生。
-- 這裡改成先設本機欄位，再叫全域 syncItemFields（LuaManager.java:12230-12240）：它只送 SyncItemFields，最愛與 modData
-- 都在裡面，名稱只在 isCustomName 時才帶（SyncItemFieldsPacket.write）。
--
-- 本機玩家身上（含背包裡的背包）、沒有自訂名旗標的食物走這條。帶旗標的（屠宰肉、玩家改過名的菜）交給原函式：
-- SyncItemFields 帶的是含「新鮮、生」的 getName()，要靠後面那個 ItemStats 蓋回乾淨的名稱。
-- 地上的食物原版只送 ItemStats，名稱寫過去、標記不在裡面，所以什麼都不送，只在自己畫面標記（使用者 2026-12-23 選）。
-- 箱子、車廂、地上背包裡的食物原版在客戶端就不送（INetworkPacket.sendToRelative 只在伺服器動作），照走原函式。
--
-- OnGameStart 才包：CleanUI 用同路徑檔整份換掉 ISInventoryPaneContextMenu，載入期包會被蓋掉。
FoodMarkSyncFlx = FoodMarkSyncFlx or {}
local Fix = FoodMarkSyncFlx

--- 要不要自己處理（不走原函式）；第二個回傳值是要同步標記的本機玩家，地上的食物沒有。
local function namelessSync(item)
    if not instanceof(item, "Food") then return false end
    local outer = item:getOutermostContainer()
    if not outer then return true end -- 在地上
    local owner = outer:getParent()
    if not item:isCustomName() and owner and instanceof(owner, "IsoPlayer") and owner:isLocalPlayer() then
        return true, owner
    end
    return false
end

--- 包 ISInventoryPaneContextMenu[name](items, item2, value, ...)；mark 只設本機欄位。
--- 只有 onNoRecipes 多一個 player；Kahlua 少傳固定參數時不補 nil，所以放在 ... 裡。
local function wrap(name, mark)
    local orig = ISInventoryPaneContextMenu[name]
    ISInventoryPaneContextMenu[name] = function(items, item2, value, ...)
        local player = ...
        local rest = {}
        for _, item in ipairs(items) do
            local nameless, owner = namelessSync(item)
            if nameless then
                mark(item, value, player)
                if owner then syncItemFields(owner, item) end
            else
                rest[#rest + 1] = item
            end
        end
        if #rest > 0 then return orig(rest, item2, value, ...) end
    end
end

local function install()
    if Fix.installed or not isClient() then return end
    Fix.installed = true
    wrap("onFavorite", function(item, fav) item:setFavorite(fav) end)
    -- 同 InventoryItem.setNoRecipes（InventoryItem.java:5377-5386），少了最後的 syncItemFields
    wrap("onNoRecipes", function(item, on, player)
        item:getModData().itemNoRecipes = on and player:getFullName() or false
    end)
end
Events.OnGameStart.Add(install)
