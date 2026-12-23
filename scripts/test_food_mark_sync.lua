-- 測試 FoodMarkSync_Flx.lua：MP 按「加入最愛」「能否用於製作」不把食物名稱送上伺服器（卡 #528）
-- 執行：lua scripts/test_food_mark_sync.lua（須在 repo 根目錄）
--
-- 物品 stub 照 InventoryItem.syncItemFields（只有本機玩家身上的東西會送 SyncItemFields）與
-- Food.syncItemFields（食物另送帶名稱的 ItemStats，箱子裡的不送、地上的照送）記下送出的封包。

local sent = {}
local mpClient = true
function isClient() return mpClient end
function instanceof(obj, cls) return type(obj) == "table" and obj.cls == cls end

local me = { cls = "IsoPlayer", isLocalPlayer = function() return true end, getFullName = function() return "Me" end }
local other = { cls = "IsoPlayer", isLocalPlayer = function() return false end }
local crate = { cls = "IsoObject" }

function syncItemFields(player, item)
    assert(player == me, "同步的對象必須是拿著物品的本機玩家")
    -- 封包在呼叫當下就把標記寫進去（SyncItemFieldsPacket.java:134），所以記的是當下的值
    sent[#sent + 1] = "SyncItemFields:" .. item.id
    item.sentFavorite, item.sentNoRecipes = item.favorite, item.modData.itemNoRecipes
end

local function makeItem(id, cls, holder, custom)
    local item = { id = id, cls = cls, modData = {} }
    function item:isCustomName() return custom == true end
    function item:getOutermostContainer()
        return holder and { getParent = function() return holder end } or nil -- 地上的物品是 nil
    end
    function item:getModData() return self.modData end
    function item:sync()
        if holder == me then syncItemFields(me, self) end
        if cls == "Food" and (holder == me or not holder) then sent[#sent + 1] = "ItemStats:" .. id end
    end
    function item:setFavorite(fav, sync)
        self.favorite = fav
        if sync then self:sync() end
    end
    function item:setNoRecipes(player, on)
        self.modData.itemNoRecipes = on and player:getFullName() or false
        self:sync()
    end
    return item
end

-- 原版 ISInventoryPaneContextMenu.lua 的兩個函式；CleanUI 在載入後整個表換掉，所以這裡也等 OnGameStart 前才放
local function vanillaMenu()
    return {
        onFavorite = function(items, _item2, fav, ...)
            assert(select("#", ...) == 0, "原版只有三個參數，多傳的會是殘值")
            for _, item in ipairs(items) do item:setFavorite(fav, true) end
        end,
        onNoRecipes = function(items, _item2, on, player)
            for _, item in ipairs(items) do item:setNoRecipes(player, on) end
        end,
    }
end

local onGameStart
Events = { OnGameStart = { Add = function(fn) onGameStart = fn end } }
ISInventoryPaneContextMenu = vanillaMenu()
dofile("scripts/kahlua_load.lua")("MOD/MinidoracatLangFor42/Contents/mods/MinidoracatLangFor42/42/media/lua/client/ISUI/FoodMarkSync_Flx.lua")

local passed, failed = 0, 0
local function check(label, got, expected)
    if got == expected then
        passed = passed + 1
    else
        failed = failed + 1
        print(string.format("FAIL %s\n  expected: %s\n  got:      %s", label, tostring(expected), tostring(got)))
    end
end
local function packets()
    local text = table.concat(sent, " ")
    sent = {}
    return text
end

-- 單機：不包
mpClient = false
ISInventoryPaneContextMenu = vanillaMenu()
local untouched = ISInventoryPaneContextMenu.onFavorite
onGameStart()
check("單機不包原函式", ISInventoryPaneContextMenu.onFavorite, untouched)

mpClient = true
onGameStart()
local wrapped = ISInventoryPaneContextMenu.onFavorite
onGameStart()
check("重複觸發不重複包", ISInventoryPaneContextMenu.onFavorite, wrapped)

local cabbage, bacon = makeItem("cabbage", "Food", me), makeItem("bacon", "Food", me)
local steak = makeItem("steak", "Food", me, true) -- 帶自訂名旗標（屠宰肉、玩家改過名）
local hammer = makeItem("hammer", "HandWeapon", me)
local boxed, theirs = makeItem("boxed", "Food", crate), makeItem("theirs", "Food", other)
local floor, floorSteak = makeItem("floor", "Food", nil), makeItem("floorSteak", "Food", nil, true)
local menu = ISInventoryPaneContextMenu

for _, value in ipairs({ true, false }) do
    menu.onFavorite({ cabbage }, nil, value)
    check("最愛：一般食物不送名稱", packets(), "SyncItemFields:cabbage")
    check("最愛：標記有設，送出時就是新值", cabbage.favorite == value and cabbage.sentFavorite == value, true)
    menu.onNoRecipes({ cabbage }, nil, value, me)
    check("禁止製作：一般食物不送名稱", packets(), "SyncItemFields:cabbage")
    check("禁止製作：標記有設", cabbage.modData.itemNoRecipes, value and "Me" or false)
    check("禁止製作：送出時就是新值", cabbage.sentNoRecipes, value and "Me" or false)
end

menu.onFavorite({ cabbage, steak, bacon, hammer }, nil, true)
check("多選：食物不帶名稱，自訂名食物與非食物走原路",
    packets(), "SyncItemFields:cabbage SyncItemFields:bacon SyncItemFields:steak ItemStats:steak SyncItemFields:hammer")
check("多選：四件都標到", cabbage.favorite and steak.favorite and bacon.favorite and hammer.favorite, true)

menu.onNoRecipes({ steak }, nil, true, me)
check("自訂名食物照原路", packets(), "SyncItemFields:steak ItemStats:steak")
menu.onNoRecipes({ boxed }, nil, true, me)
check("箱子裡的食物照原路（原版就不送）", packets(), "")
check("箱子裡的食物標記有設", boxed.modData.itemNoRecipes, "Me")
for _, value in ipairs({ true, false }) do
    menu.onNoRecipes({ floor, floorSteak }, nil, value, me)
    check("地上的食物什麼都不送（含帶自訂名旗標的）", packets(), "")
    check("地上的食物在自己畫面標記", floor.modData.itemNoRecipes, value and "Me" or false)
    check("地上帶自訂名旗標的也標記", floorSteak.modData.itemNoRecipes, value and "Me" or false)
end
menu.onNoRecipes({ floor, cabbage, hammer }, nil, true, me)
check("地上和身上一起選：只有身上的送標記", packets(), "SyncItemFields:cabbage SyncItemFields:hammer")
menu.onNoRecipes({ theirs }, nil, true, me)
check("別的玩家身上的食物照原路", packets(), "")

print(string.format("passed=%d failed=%d", passed, failed))
os.exit(failed == 0 and 0 or 1)
