-- 測試 AnimalProductName_Flx／RecipeLiterature_Flx 以 CH／CN 生成端名稱反查回 key
-- 執行：lua scripts/test_source_language_names.lua（須在 repo 根目錄）
--
-- 兩檔的反查表收 EN／CH／CN 三種生成端語言的名稱。中文名以前直接寫在 Lua 字面值裡，
-- Kahlua 編譯時截成低位 byte（kahlua_load.lua 檔頭），實機永遠比不中：中文伺服器或
-- 舊存檔生成的動物屍體、肉品、食譜剪報，換語言後一直維持生成端的中文名。
-- 以 kahlua_load 載入待測檔，字面值照 Kahlua 的行為處理；直接 dofile 的話修前也會綠。

local kahluaDofile = dofile("scripts/kahlua_load.lua")
local ROOT = "MOD/MinidoracatLangFor42/Contents/mods/MinidoracatLangFor42/42/media/lua/shared/Items/"

-- ============ PZ global stubs（模擬 EN client） ============
local TEXT = {
    IGUI_Breed_leghorn = "Leghorn",
    IGUI_Breed_suffolk = "Suffolk",
    IGUI_Breed_largeblack = "Large Black",
    IGUI_AnimalType_hen = "Hen",
    IGUI_AnimalType_ram = "Ram",
    IGUI_AnimalType_boar = "Boar",
    IGUI_Animal_Wild = "Wild",
    IGUI_AnimalMeat = "%1 %2",
    IGUI_AnimalMeat_Beef = "Beef",
    IGUI_AnimalMeat_PrimeCut = "(Prime Cut)",
    IGUI_AnimalMeat_PoorCut = "(Poor Cut)",
    IGUI_MagazineNameNoIssue = "%1: %2",
}
local RECIPES = {
    MakeBreadDough = "Prepare Bread Dough",
    PrepareMuffins = "Prepare Muffins",
}

function getTextOrNull(key, a, b)
    local value = TEXT[key]
    if not value then return nil end
    if a ~= nil then value = value:gsub("%%1", function() return a end) end
    if b ~= nil then value = value:gsub("%%2", function() return b end) end
    return value
end
function getText(key, a, b) return getTextOrNull(key, a, b) or key end
local mpClient = true
function isServer() return false end
function isClient() return mpClient end
function instanceof() return true end
Translator = { getRecipeName = function(name) return RECIPES[name] or name end }

local handlers = {}
Events = setmetatable({}, { __index = function(_, name)
    return { Add = function(fn) handlers[name] = fn end }
end })

local deadBodyIndex = {
    getCustomName = function(self) return self.customName end,
    isAnimal = function() return true end,
    getAnimalType = function(self) return self.animalType end,
    getBreed = function(self) return self.breed end,
}
IsoAnimal = { class = "IsoAnimal" }
IsoDeadBody = { class = "IsoDeadBody" }
__classmetatables = {
    IsoAnimal = { __index = { getFullName = function() end, getCustomName = function() end } },
    IsoDeadBody = { __index = deadBodyIndex },
}

-- ============ stubs ============
local function makeItem(def)
    def.modData = def.modData or {}
    return {
        getFullType = function() return def.fullType end,
        getDisplayName = function() return def.name end,
        -- deco＝Food.getName() 加的狀態字
        getName = function() return def.deco and def.name .. " (" .. def.deco .. ")" or def.name end,
        setName = function(_, name) def.name, def.sets = name, (def.sets or 0) + 1 end,
        setCustomName = function() end,
        getModData = function() return def.modData end,
        getDeadBodyObject = function() return nil end,
        getLearnedRecipes = function()
            return { size = function() return 1 end, get = function() return def.recipe end }
        end,
        getScriptItem = function() return { getDisplayName = function() return def.display end } end,
        IsInventoryContainer = function() return false end,
    }
end

local function fillContainer(def)
    local item = makeItem(def)
    local container = { getItems = function()
        return { size = function() return 1 end, get = function() return item end }
    end }
    handlers.OnFillContainer(nil, nil, container)
    return def.name
end

local passed, failed = 0, 0
local function check(label, got, expected)
    if got == expected then
        passed = passed + 1
    else
        failed = failed + 1
        print(string.format("FAIL %s\n  expected: %s\n  got:      %s", label, expected, tostring(got)))
    end
end

-- ============ AnimalProductName：屍體顯示名（IsoDeadBody:getCustomName 包裝）與肉品 ============
kahluaDofile(ROOT .. "AnimalProductName_Flx.lua")

local function corpseName(customName, animalType, breed)
    local corpse = setmetatable({ customName = customName, animalType = animalType, breed = breed },
        { __index = deadBodyIndex })
    return corpse:getCustomName()
end

check("CH 品種＋類型", corpseName("來亨雞 母雞", "hen", "leghorn"), "Leghorn Hen")
check("CN 品種＋類型", corpseName("萨福克羊 公绵羊", "ram", "suffolk"), "Suffolk Ram")
check("CH 野生後綴", corpseName("大黑豬 公豬 (野生)", "boar", "largeblack"), "Large Black Boar (Wild)")
check("EN 原名（修前即可達）", corpseName("Leghorn Hen", "hen", "leghorn"), "Leghorn Hen")
check("玩家自訂名不動", corpseName("小花", "hen", "leghorn"), "小花")

check("CH 肉品品質", fillContainer({ fullType = "Base.Beef", name = "牛肉 (上等肉塊)" }), "Beef (Prime Cut)")
check("CN 肉品品質", fillContainer({ fullType = "Base.Beef", name = "牛肉 (劣质肉块)" }), "Beef (Poor Cut)")

check("帶狀態字的肉品照樣認得", fillContainer({ fullType = "Base.Beef", name = "牛肉 (上等肉塊)", deco = "新鮮, 生" }), "Beef (Prime Cut)")
-- 名稱早就對了還重設，是比對用到 getName() 的狀態字（卡 #528）
local rightMeat = { fullType = "Base.Beef", name = "Beef (Prime Cut)", deco = "Fresh, Uncooked" }
fillContainer(rightMeat)
check("名稱已正確的肉品不重設", rightMeat.sets, nil)

-- ============ RecipeLiterature：食譜剪報的 learnedRecipes 存生成端語言的配方名 ============
handlers = {}
kahluaDofile(ROOT .. "RecipeLiterature_Flx.lua")

check("CH 配方名剪報",
    fillContainer({ fullType = "Base.RecipeClipping", name = "食譜剪報: 製作麵包麵糰",
        recipe = "製作麵包麵糰", display = "Recipe Clipping" }),
    "Recipe Clipping: Prepare Bread Dough")
check("CN 配方名剪報",
    fillContainer({ fullType = "Base.RecipeClipping", name = "食谱剪报: 准备玛芬蛋糕",
        recipe = "准备玛芬蛋糕", display = "Recipe Clipping" }),
    "Recipe Clipping: Prepare Muffins")

-- ============ RecipeLiterature：「不想要」的標記（卡 #528） ============
-- 照 InventoryItem.isUnwanted／setUnwanted：標記存在玩家 modData，鍵是物品的 collectibleKey。
IsoPlayer = { getUnwantedModDataString = function(key)
    assert(type(key) == "string", "Java 參數是 String，其他型別在 Kahlua 會丟錯")
    return "itemUnwanted:" .. key
end }
-- saved＝伺服器存檔那份：setUnwanted 送出整張表，但連線完成（伺服器配好線上編號）前送的進不去。
local online = {}
function getPlayerByOnlineID(id) return online[id] end
local function newPlayer(offline)
    local player = { modData = {}, saved = {}, id = #online + 1, sends = 0, inWorld = true }
    function player:getModData() return self.modData end
    function player:isUnwanted(key) return self.modData["itemUnwanted:" .. key] == true end
    function player:setUnwanted(key, value)
        self.modData["itemUnwanted:" .. key] = value
        self.sends = self.sends + 1
        if online[self.id] ~= self then return end
        for k, v in pairs(self.modData) do self.saved[k] = v end
    end
    function player:getOnlineID() return self.id end
    function player:isExistInTheWorld() return self.inWorld end
    if not offline then online[player.id] = player end
    return player
end
local players
function getSpecificPlayer(index) return players[index] end

local SOURCE = "食譜剪報: 製作麵包麵糰"
local LOCAL = "Recipe Clipping: Prepare Bread Dough"
local function clipping(key)
    return { fullType = "Base.RecipeClipping", name = SOURCE, recipe = "製作麵包麵糰", display = "Recipe Clipping",
        modData = { collectibleKey = key } }
end

players = { [0] = newPlayer(), [1] = newPlayer() }
players[0]:setUnwanted(SOURCE, true)
local clip = clipping(SOURCE)
check("換成本機語言的顯示名", fillContainer(clip), LOCAL)
check("記號不跟著換：換語言、裝本包前標的都認得到", players[0]:isUnwanted(clip.modData.collectibleKey), true)
check("記號維持生成時的名稱", clip.modData.collectibleKey, SOURCE)
check("沒標過的玩家不受影響", next(players[1].modData), nil)

players = { [0] = newPlayer(), [1] = newPlayer() }
players[1]:setUnwanted(LOCAL, true)
clip = clipping(SOURCE)
fillContainer(clip)
check("舊版標在本機語言名稱底下的，補記到物品的記號上", players[1]:isUnwanted(clip.modData.collectibleKey), true)
check("只補標過的那位玩家", next(players[0].modData), nil)
check("舊標記留著（同世界可能還有記號就是這個名稱的剪報）", players[1]:isUnwanted(LOCAL), true)
players[1]:setUnwanted(clip.modData.collectibleKey, false)
fillContainer(clip)
check("取消之後再掃描不會又標回來", players[1]:isUnwanted(clip.modData.collectibleKey), false)

players = { [0] = newPlayer() }
players[0]:setUnwanted(LOCAL, true)
clip = clipping(SOURCE)
clip.name = LOCAL
fillContainer(clip)
check("名稱早就是本機語言也會補記", players[0]:isUnwanted(clip.modData.collectibleKey), true)
check("名稱早就是本機語言不重設", clip.sets, nil)
clip = clipping(nil)
check("沒有記號的剪報照樣換名稱", fillContainer(clip), LOCAL)
check("沒有記號的不補一個", clip.modData.collectibleKey, nil)
check("記號不是文字的照樣換名稱、不中斷掃描", fillContainer(clipping(5)), LOCAL)

-- 登入：OnCreatePlayer／OnGameStart 早於連線完成，那時補記只留在本機、存檔裡沒有
players = { [0] = newPlayer(true) }
local me = players[0]
me.modData["itemUnwanted:" .. LOCAL] = true
clip = clipping(SOURCE)
local carried = makeItem(clip)
function me:getInventory()
    return { getItems = function()
        return { size = function() return 1 end, get = function() return carried end }
    end }
end
handlers.OnCreatePlayer(0, me)
handlers.OnGameStart()
check("連線完成前照樣換名稱", clip.name, LOCAL)
check("連線完成前不補記", me.sends, 0)
online[me.id] = newPlayer(true)
handlers.EveryOneMinute()
check("線上編號還是別人的時不補記", me.sends, 0)
online[me.id], me.inWorld = me, false
handlers.EveryOneMinute()
check("角色還沒進到世界時不補記", me.sends, 0)
me.inWorld = true
RecipeLiteratureFlx.fixItemName(carried)
check("給別的 MOD 用的改名不動玩家的標記", me.sends, 0)
handlers.EveryOneMinute()
check("連線完成後補記，伺服器存檔也有", me.saved["itemUnwanted:" .. SOURCE], true)
handlers.EveryOneMinute()
check("補過就不再送", me.sends, 1)

mpClient = false
players = { [0] = newPlayer(true) }
players[0].modData["itemUnwanted:" .. LOCAL] = true
fillContainer(clipping(SOURCE))
check("單機直接補記", players[0]:isUnwanted(SOURCE), true)

print(string.format("passed=%d failed=%d", passed, failed))
os.exit(failed == 0 and 0 or 1)
