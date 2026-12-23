-- MinidoracatLangFor42 — MP 按「加入最愛」「能否用於製作」時，不把本機語言的食物名稱寫進伺服器存檔（HARDCODE_REGISTRY A34）。
--
-- 官方這兩個選單呼叫 setFavorite(fav, true)／setNoRecipes，都走 InventoryItem.syncItemFields。食物覆寫版另外送一個
-- ItemStats（Food.java:2236-2255），無條件帶 getDisplayName()（ItemStatsPacket.java:211-213），伺服器照收 setName
-- 並存檔（:553-554）：玩家畫面上的譯名就成了大家看到的名稱，重開伺服器也還在。沒裝本包一樣會發生。
-- 這裡改成先設本機欄位，再叫全域 syncItemFields（LuaManager.java:12230-12240）：它只送 SyncItemFields，最愛與 modData
-- 都在裡面，名稱只在 isCustomName 時才帶（SyncItemFieldsPacket.write）。
--
-- 只管本機玩家身上（含背包裡的背包）、沒有自訂名旗標的食物，其他一律交給原函式。帶旗標的（屠宰肉、玩家改過名的菜）
-- 不能走這條：SyncItemFields 帶的是含「新鮮、生」的 getName()，要靠後面那個 ItemStats 蓋回乾淨的名稱。
--
-- OnGameStart 才包：CleanUI 用同路徑檔整份換掉 ISInventoryPaneContextMenu，載入期包會被蓋掉。
FoodMarkSyncFlx = FoodMarkSyncFlx or {}
local Fix = FoodMarkSyncFlx

--- 這件物品能不帶名稱同步時，回傳拿著它的本機玩家；否則 nil（走原函式）。
local function namelessSyncOwner(item)
    if not instanceof(item, "Food") or item:isCustomName() then return nil end
    local outer = item:getOutermostContainer()
    local owner = outer and outer:getParent()
    if owner and instanceof(owner, "IsoPlayer") and owner:isLocalPlayer() then return owner end
    return nil
end

--- 包 ISInventoryPaneContextMenu[name](items, item2, value, player)；mark 只設本機欄位。
local function wrap(name, mark)
    local orig = ISInventoryPaneContextMenu[name]
    ISInventoryPaneContextMenu[name] = function(items, item2, value, player)
        local rest = {}
        for _, item in ipairs(items) do
            local owner = namelessSyncOwner(item)
            if owner then
                mark(item, value, player)
                syncItemFields(owner, item)
            else
                rest[#rest + 1] = item
            end
        end
        if #rest > 0 then return orig(rest, item2, value, player) end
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
