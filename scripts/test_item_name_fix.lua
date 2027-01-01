-- 測試 ItemNameFix_Flx.lua 的 fixItemName（A20 死碼修復回歸驗證）
-- 執行：lua scripts/test_item_name_fix.lua（須在 repo 根目錄，dofile 走相對路徑）
--
-- 情境前提：MP dedicated server 語言=EN、client 語言=CH。
-- server 端 setName 把英文烘進 InventoryItem.name 並經 flag 8 同步到 client，
-- 於是 client 的 this.name（＝getDisplayName()）是英文，但 script item 的
-- displayName（＝getScriptItem():getDisplayName()）仍是本機中文譯名。
--
-- 另含 A32（mod 物品 fullType fallback）與 A33（屠宰品質後綴）兩分支，
-- 以及 MP 食物被寫成別種中文譯名（卡 #528）的把關。
--
-- 修復前的三個死因（本測試逐條把關）：
--   (a) 寫入來源誤用 item:getDisplayName()（＝this.name，就是要被取代的英文本身）
--   (b) 比對基準誤用 item:getName()（會被 新鮮/染血 等狀態前綴包住而永不相等）
--   (c) 早退判準誤用 this.name == enName（正好攔掉「中文 client 被烘成英文」主場景）

-- ============ PZ global stubs（模擬 CH client） ============
local FAKE = {
    UI_foraging_WildFood = "野生",
    Stash_AnnotedMap = "註記地圖",
    IGUI_SurvivalistKey = "軍用品店",
    -- Translator.tryFillMapFromFile 在載入期把 %N 改寫成 %N$s，故此處比照運行期形態
    IGUI_KeyRingName = "%1$s %2$s的鑰匙圈",
    -- A33 屠宰品質後綴（官方 IGUI_AnimalMeat 檔案原文為 "%1 %2"）
    IGUI_AnimalMeat = "%1$s %2$s",
    IGUI_AnimalMeat_Beef = "牛肉",
    IGUI_AnimalMeat_BeefBrisket = "牛胸肉",
    IGUI_AnimalMeat_PrimeCut = "(上等肉塊)",
    IGUI_AnimalMeat_MediumCut = "(中等肉塊)",
    IGUI_AnimalMeat_PoorCut = "(劣質肉塊)",
    -- IGUI_AnimalMeat_Unknown 刻意缺席：測守衛 (c)「getText miss 回鍵名時不得重組」
}

-- A33：官方 AnimalPartsDefinitions.meat（vanilla 自帶 7 種，mod 自行 table.insert 註冊）
AnimalPartsDefinitions = {
    meat = {
        ["Base.Beef"] = { variants = {
            { item = "Base.Beef", baseName = "IGUI_AnimalMeat_Beef", extraName = "IGUI_AnimalMeat_PrimeCut" },
            { item = "Base.Beef", baseName = "IGUI_AnimalMeat_Beef", extraName = "IGUI_AnimalMeat_MediumCut" },
            { item = "Base.Beef", baseName = "IGUI_AnimalMeat_Beef", extraName = "IGUI_AnimalMeat_PoorCut" },
        } },
        ["VFX.BeefBrisket"] = { variants = {
            { baseName = "IGUI_AnimalMeat_BeefBrisket", extraName = "IGUI_AnimalMeat_PrimeCut" },
            { baseName = "IGUI_AnimalMeat_BeefBrisket", extraName = "IGUI_AnimalMeat_PoorCut" },
        } },
        ["VFX.Unknown"] = { variants = {
            { baseName = "IGUI_AnimalMeat_Unknown", extraName = "IGUI_AnimalMeat_PoorCut" },
        } },
    },
}

function getText(key, a, b)
    local value = FAKE[key]
    if not value then return key end
    if a ~= nil then value = value:gsub("%%1%$s", function() return tostring(a) end) end
    if b ~= nil then value = value:gsub("%%2%$s", function() return tostring(b) end) end
    return value
end

function getTextOrNull(key)
    if FAKE[key] then return getText(key) end
    return nil
end

function instanceof(obj, cls)
    if type(obj) ~= "table" then return false end
    return cls == "ItemContainer" and obj.__isContainer == true or cls == "Food" and obj.hasSpices ~= nil
end

function isServer() return false end
local mpClient = true
function isClient() return mpClient end
function getSpecificPlayer() return nil end
function getPlayer() return nil end

local noopEvent = { Add = function() end }
Events = setmetatable({}, { __index = function() return noopEvent end })

-- 演化食譜成品（EvolvedRecipeName_Flx 建索引用）
local recipeResults = { "Base.PastaPot" }
function getScriptManager()
    return { getAllEvolvedRecipesList = function()
        return {
            size = function() return #recipeResults end,
            get = function(_, i) return {
                getFullResultItem = function() return recipeResults[i + 1] end,
                getUntranslatedName = function() return "PastaPot" end,
            } end,
        }
    end }
end

-- ============ 載入待測檔案（字面值照 Kahlua 的行為處理，見 kahlua_load.lua） ============
local ITEMS = "MOD/MinidoracatLangFor42/Contents/mods/MinidoracatLangFor42/42/media/lua/shared/Items/"
dofile("scripts/kahlua_load.lua")(ITEMS .. "EvolvedRecipeName_Flx.lua")
dofile("scripts/kahlua_load.lua")(ITEMS .. "ItemNameFix_Flx.lua")

local fixItemName = ItemNameFixFlx.fixItemName
assert(type(fixItemName) == "function", "fixItemName 未匯出")
assert(ItemNameFixFlx.EN_NAME["Base.Poppies"] == "Poppies", "AUTO-GEN 反查表未載入")
assert(ItemNameFixFlx.CUT_SUFFIX_EN["IGUI_AnimalMeat_PoorCut"] == " (Poor Cut)",
    "AUTO-GEN CUT_SUFFIX_EN 未載入（gen-item-name-map 需重跑）")

-- ============ item stub ============
-- name    = InventoryItem.name（getDisplayName 直接回傳此欄位，InventoryItem.java:3204）
-- display = script item 的 displayName（本機語言譯名，Item.java:493→:3053）
-- deco    = getName() 的狀態裝飾前綴（Food 新鮮/腐爛、Clothing 染血…）
local function makeItem(def)
    return {
        getFullType = function() return def.fullType end,
        getDisplayName = function() return def.name end,
        getName = function()
            -- 比照 InventoryItem.java:2478 / Food.java:1408 的 "%2 (%1)" 包法
            if def.deco then return def.name .. " (" .. def.deco .. ")" end
            return def.name
        end,
        setName = function(_, newName) def.name, def.sets = newName, (def.sets or 0) + 1 end,
        isCustomName = function() return def.custom == true end,
        hasOrigin = function() return def.origin == true end,
        haveExtraItems = function() return def.extra == true end,
        -- Food.java 才有；InventoryItem 沒有這個方法
        hasSpices = not def.notFood and function() return def.spices == true end or nil,
        getScriptItem = function()
            if def.noScript then return nil end
            return { getDisplayName = function() return def.display end }
        end,
    }
end

local passed, failed = 0, 0
local function check(label, def, expected)
    local item = makeItem(def)
    fixItemName(item)
    if def.name == expected then
        passed = passed + 1
    else
        failed = failed + 1
        print(string.format("FAIL %s\n  expected: %s\n  got:      %s", label, expected, def.name))
    end
end

-- ============ 修復目標：這四條在修復前全都不成立 ============

-- (1) 純烘死英文名。修前：早退 (c) 攔掉；就算進來 setName(this.name) 也是恆等式。
check("烘死英文名 → 中文",
    { fullType = "Base.Bacon", name = "Bacon", display = "培根" }, "培根")

-- (1) 帶狀態裝飾仍須命中：比對基準若用 getName() 會拿到 "Bacon (新鮮)" 而 miss。
check("烘死英文名＋新鮮前綴 → 中文",
    { fullType = "Base.Bacon", name = "Bacon", display = "培根", deco = "新鮮" }, "培根")

-- (2) 野採。Poppies 有 DaysFresh，getName() 恆帶前綴 → 修前 100% miss。
check("野採 Poppies（有 DaysFresh）→ 中文 (野生)",
    { fullType = "Base.Poppies", name = "Poppies (Wild)", display = "罌粟", deco = "新鮮" },
    "罌粟 (野生)")

-- (2) Peanuts 無 DaysFresh，修前唯一可達者——但輸出是 "Peanuts (Wild) (野生)"。
check("野採 Peanuts（無 DaysFresh）→ 中文 (野生)，英文須消失",
    { fullType = "Base.Peanuts", name = "Peanuts (Wild)", display = "花生" },
    "花生 (野生)")

-- (3) 建築鑰匙。修前可達但只接尾巴："Key - Army Surplus Store - 軍用品店"。
check("建築鑰匙 → 中文 - 中文場所（不得殘留英文）",
    { fullType = "Base.Key1", name = "Key - Army Surplus Store", display = "鑰匙" },
    "鑰匙 - 軍用品店")

-- ============ 不得迴歸：(4) 鑰匙圈必須繼續用 this.name（人名只在裡面） ============

check("鑰匙圈 → 保留人名、只換後綴",
    { fullType = "Base.KeyRing", name = "John Smith's Key Ring", display = "鑰匙圈" },
    "John Smith的鑰匙圈")

check("鑰匙圈：玩家自訂名不得改動",
    { fullType = "Base.KeyRing", name = "My Stuff's Key Ring", display = "鑰匙環", custom = true },
    "My Stuff's Key Ring")

-- ============ 玩家自訂名一律不得改動（2026-08-04 codex review 抓到的迴歸） ============
-- 玩家可以把物品改名成剛好等於某個英文建構形。改動前這些情境是「意外」被擋住的：
-- 一般名靠早退判準恰好用 this.name、野採靠 Food 狀態前綴恰好讓比對 miss——
-- 兩個意外都隨死碼修復消失，故必須改用明確的 isCustomName 全域守衛。
check("自訂名剛好等於 EN 原名 → 不得改動",
    { fullType = "Base.Bacon", name = "Bacon", display = "培根", custom = true }, "Bacon")

check("自訂名剛好等於 EN 野採形 → 不得改動",
    { fullType = "Base.Poppies", name = "Poppies (Wild)", display = "罌粟", custom = true },
    "Poppies (Wild)")

check("自訂名剛好等於 EN 建築鑰匙形 → 不得改動",
    { fullType = "Base.Key1", name = "Key - Army Surplus Store", display = "鑰匙", custom = true },
    "Key - Army Surplus Store")

check("自訂名剛好等於 Annotated Map → 不得改動",
    { fullType = "Base.Map", name = "Annotated Map", display = "地圖", custom = true },
    "Annotated Map")

-- ============ 不得誤傷 ============

check("EN client（localName == enName）→ 完全不動",
    { fullType = "Base.Bacon", name = "Bacon", display = "Bacon" }, "Bacon")

check("CH client 未被烘過 → 完全不動",
    { fullType = "Base.Bacon", name = "培根", display = "培根" }, "培根")

check("不在反查表的第三方 MOD 物品 → 完全不動",
    { fullType = "SomeMod.Widget", name = "Widget", display = "小工具" }, "Widget")

check("場所名不在 KEY_SUFFIX → 完全不動",
    { fullType = "Base.Key1", name = "Key - Nonexistent Place", display = "鑰匙" },
    "Key - Nonexistent Place")

check("getScriptItem() 回 nil → 安全穿透，不得 crash",
    { fullType = "Base.Bacon", name = "Bacon", display = "培根", noScript = true }, "Bacon")

-- ============ 藏寶圖：比對基準改 rawName 後，帶裝飾也要命中 ============

check("藏寶圖 → 譯名",
    { fullType = "Base.Map", name = "Annotated Map", display = "地圖" }, "註記地圖")

check("藏寶圖＋染血（修前因 getName() 裝飾而 miss）",
    { fullType = "Base.Map", name = "Annotated Map", display = "地圖", deco = "染血" }, "註記地圖")

-- ============ A32：mod 物品的 fullType fallback ============
-- server 端翻譯 map 永遠不含 mod 鍵，故 Item.displayName 落到 getFullName()＝fullType。

check("mod 物品 name==fullType → script 譯名",
    { fullType = "VFX.SourdoughStarter", name = "VFX.SourdoughStarter", display = "酸種酵頭 (已餵養)" },
    "酸種酵頭 (已餵養)")

check("fullType 形＋狀態裝飾仍命中（比對基準為 rawName）",
    { fullType = "VFX.SourdoughStarter", name = "VFX.SourdoughStarter", display = "酸種酵頭 (已餵養)", deco = "新鮮" },
    "酸種酵頭 (已餵養)")

check("未收錄譯文（localName == fullType）→ 不動，不得無意義寫入",
    { fullType = "SomeMod.Widget", name = "SomeMod.Widget", display = "SomeMod.Widget" },
    "SomeMod.Widget")

check("fullType 形＋玩家自訂名 → 不動",
    { fullType = "VFX.SourdoughStarter", name = "VFX.SourdoughStarter", display = "酸種酵頭", custom = true },
    "VFX.SourdoughStarter")

check("fullType 形＋getScriptItem() 回 nil → 安全穿透",
    { fullType = "VFX.Ghost", name = "VFX.Ghost", display = "幽靈", noScript = true },
    "VFX.Ghost")

-- 顯示當下（ItemNameDisplay_Flx 每幀呼叫）：只修全名與野採名、回傳有沒有改
local fixFullTypeName = ItemNameFixFlx.fixFullTypeName
for _, c in ipairs({
    { "全名 → 本機譯名，回 true", { fullType = "VFX.StuffedSeitanRoast", name = "VFX.StuffedSeitanRoast", display = "填餡烤麵筋" }, "填餡烤麵筋", true },
    { "已是本機名 → 不動，回 false", { fullType = "VFX.StuffedSeitanRoast", name = "填餡烤麵筋", display = "填餡烤麵筋" }, "填餡烤麵筋", false },
    { "英文原名（A20 的事）→ 不碰", { fullType = "Base.Bacon", name = "Bacon", display = "培根" }, "Bacon", false },
    { "全名＋玩家自訂名 → 不動", { fullType = "VFX.StuffedSeitanRoast", name = "VFX.StuffedSeitanRoast", display = "填餡烤麵筋", custom = true }, "VFX.StuffedSeitanRoast", false },
    { "未收錄譯文 → 不寫，回 false", { fullType = "SomeMod.Widget", name = "SomeMod.Widget", display = "SomeMod.Widget" }, "SomeMod.Widget", false },
    { "野採混合名 → 本機名，回 true", { fullType = "Base.CommonMallow", name = "錦葵 (Wild)", display = "錦葵" }, "錦葵 (野生)", true },
    { "另一種混合名 → 本機名，回 true", { fullType = "Base.CommonMallow", name = "Common Mallow (野生)", display = "錦葵" }, "錦葵 (野生)", true },
    { "整串英文的野採名 → 本機名，回 true", { fullType = "Base.CommonMallow", name = "Common Mallow (Wild)", display = "錦葵" }, "錦葵 (野生)", true },
    { "野採名已正確 → 不動，回 false", { fullType = "Base.CommonMallow", name = "錦葵 (野生)", display = "錦葵" }, "錦葵 (野生)", false },
    { "野採混合名＋玩家自訂名 → 不動", { fullType = "Base.CommonMallow", name = "錦葵 (Wild)", display = "錦葵", custom = true }, "錦葵 (Wild)", false },
    { "別種括號結尾 → 不碰", { fullType = "Base.Beef", name = "Beef (Prime Cut)", display = "牛肉" }, "Beef (Prime Cut)", false },
}) do
    local label, def, expected, ret = c[1], c[2], c[3], c[4]
    local got = fixFullTypeName(makeItem(def))
    if def.name == expected and got == ret then
        passed = passed + 1
    else
        failed = failed + 1
        print(string.format("FAIL fixFullTypeName %s\n  expected: %s %s\n  got:      %s %s", label, expected, tostring(ret), def.name, tostring(got)))
    end
end

-- ============ A33：屠宰品質後綴 ============
-- 官方 ButcheringUtil.lua:394-395 setName + setCustomName(true)；vanilla 7 種肉同樣中招。

check("vanilla 肉品英文形 → 中文（本體自身 bug）",
    { fullType = "Base.Beef", name = "Beef (Prime Cut)", display = "牛肉" },
    "牛肉 (上等肉塊)")

check("vanilla 肉品英文形＋狀態裝飾仍命中",
    { fullType = "Base.Beef", name = "Beef (Poor Cut)", display = "牛肉", deco = "新鮮" },
    "牛肉 (劣質肉塊)")

check("mod 肉品英文形 → 中文（零 mod 資料，鍵取自官方 runtime 表）",
    { fullType = "VFX.BeefBrisket", name = "Beef Brisket (Poor Cut)", display = "牛胸肉" },
    "牛胸肉 (劣質肉塊)")

check("官方設的 customName 不得擋掉本分支（刻意置於守衛之前）",
    { fullType = "Base.Beef", name = "Beef (Prime Cut)", display = "牛肉", custom = true },
    "牛肉 (上等肉塊)")

check("baseName 鍵不存在（getText 回鍵名）→ 不動，不得產出裸鍵名",
    { fullType = "VFX.Unknown", name = "Whatever (Poor Cut)", display = "某物" },
    "Whatever (Poor Cut)")

check("已是本地形 → 不動",
    { fullType = "Base.Beef", name = "牛肉 (上等肉塊)", display = "牛肉" },
    "牛肉 (上等肉塊)")

check("fullType 不在官方肉品表 → 不動",
    { fullType = "Base.Bacon", name = "Bacon (Poor Cut)", display = "培根" },
    "Bacon (Poor Cut)")

check("後綴非 EN 品質形 → 不動",
    { fullType = "Base.Beef", name = "Beef (Something)", display = "牛肉" },
    "Beef (Something)")

-- ============ 冪等性：掃描每 tick 重跑，二次套用不得疊加 ============

local idem = { fullType = "Base.Key1", name = "Key - Army Surplus Store", display = "鑰匙" }
local it = makeItem(idem)
fixItemName(it); fixItemName(it); fixItemName(it)
if idem.name == "鑰匙 - 軍用品店" then
    passed = passed + 1
else
    failed = failed + 1
    print("FAIL 建築鑰匙三次套用不冪等\n  got: " .. idem.name)
end

local idem2 = { fullType = "Base.KeyRing", name = "John Smith's Key Ring", display = "鑰匙圈" }
local it2 = makeItem(idem2)
fixItemName(it2); fixItemName(it2); fixItemName(it2)
if idem2.name == "John Smith的鑰匙圈" then
    passed = passed + 1
else
    failed = failed + 1
    print("FAIL 鑰匙圈三次套用不冪等\n  got: " .. idem2.name)
end

local idem3 = { fullType = "Base.Beef", name = "Beef (Prime Cut)", display = "牛肉" }
local it3 = makeItem(idem3)
fixItemName(it3); fixItemName(it3); fixItemName(it3)
if idem3.name == "牛肉 (上等肉塊)" then
    passed = passed + 1
else
    failed = failed + 1
    print("FAIL 肉品品質後綴三次套用不冪等\n  got: " .. idem3.name)
end

local idem4 = { fullType = "VFX.SourdoughStarter", name = "VFX.SourdoughStarter", display = "酸種酵頭" }
local it4 = makeItem(idem4)
fixItemName(it4); fixItemName(it4); fixItemName(it4)
if idem4.name == "酸種酵頭" then
    passed = passed + 1
else
    failed = failed + 1
    print("FAIL mod fullType 形三次套用不冪等\n  got: " .. idem4.name)
end

-- ============ MP 食物的中文譯名（卡 #528） ============
-- 食物名會被別的玩家或中文伺服器寫成中文存檔；每個人的畫面都要換回自己的語言。

check("內建簡中食物名 → 繁中",
    { fullType = "Base.Cabbage", name = "卷心菜", display = "高麗菜", deco = "新鮮" }, "高麗菜")
check("野採食物：簡中 → 繁中，野生字尾保留",
    { fullType = "Base.Cabbage", name = "卷心菜 (野生)", display = "高麗菜" }, "高麗菜 (野生)")
check("沒有英文原名的食物也認得",
    { fullType = "Base.HotDrinkMetal", name = "饮料", display = "飲料" }, "飲料")
check("玩家自訂名剛好等於譯名 → 不動",
    { fullType = "Base.Cabbage", name = "卷心菜", display = "高麗菜", custom = true }, "卷心菜")
check("不是這件物品的譯名 → 不動",
    { fullType = "Base.Cabbage", name = "培根", display = "高麗菜" }, "培根")
check("像譯名但不完全一樣 → 不動",
    { fullType = "Base.Cabbage", name = "卷心菜湯", display = "高麗菜" }, "卷心菜湯")
check("本機沒有譯名（顯示名＝物品全名）→ 不動",
    { fullType = "Base.Cabbage", name = "卷心菜", display = "Base.Cabbage" }, "卷心菜")

-- 三種食物的內建繁中都叫「義大利麵」：各自回到自己的譯名
for fullType, display in pairs({ ["Base.PastaPot"] = "蒸煮鍋 (義大利麵)", ["Base.PastaPan"] = "平底煮鍋 (義大利麵)", ["Base.Pasta"] = "義大利麵" }) do
    check("共用譯名各回各的：" .. fullType, { fullType = fullType, name = "義大利麵", display = display }, display)
end
-- 放滿四類食材的鍋，原版直接取菜名「義大利麵」、不設自訂名旗標；改了會和 EvolvedRecipeName_Flx 每輪互蓋
check("有配料的菜剛好同名 → 不動",
    { fullType = "Base.PastaPot", name = "義大利麵", display = "蒸煮鍋 (義大利麵)", extra = true }, "義大利麵")
check("有配料但不是演化食譜成品（披薩片）→ 換回本機語言",
    { fullType = "Base.Pizza", name = "披萨片", display = "披薩片", extra = true }, "披薩片")
check("別的 MOD 把原版食物改成非食物 → 不動也不出錯",
    { fullType = "Base.Cabbage", name = "卷心菜", display = "高麗菜", notFood = true }, "卷心菜")
check("只有調味料的菜剛好同名 → 不動",
    { fullType = "Base.PastaPot", name = "義大利麵", display = "蒸煮鍋 (義大利麵)", spices = true }, "義大利麵")

-- 加泰隆尼亞語的四類食材菜名「Pasta」剛好等於鍋子的英文原名
for _, mode in ipairs({ "extra", "spices" }) do
    check("有配料的菜剛好等於英文原名 → 不動（" .. mode .. "）",
        { fullType = "Base.PastaPot", name = "Pasta", display = "Olla de pasta", [mode] = true }, "Pasta")
end
check("沒加料的鍋是英文原名 → 換成本機語言",
    { fullType = "Base.PastaPot", name = "Pasta", display = "Olla de pasta" }, "Olla de pasta")
check("有配料但不是演化食譜成品（披薩片）是英文原名 → 換成本機語言",
    { fullType = "Base.Pizza", name = ItemNameFixFlx.EN_NAME["Base.Pizza"], display = "披薩片", extra = true }, "披薩片")

mpClient = false
check("單機不換中文譯名（setName 會進存檔）",
    { fullType = "Base.Cabbage", name = "卷心菜", display = "高麗菜" }, "卷心菜")
mpClient = true

-- ============ 野採食物：物品名與字尾各是一種語言（issue #9） ============
-- 伺服器開機時的語言決定物品名，採集當下的語言決定字尾；三種客戶端都要看到整串自己的語言。
for _, c in ipairs({ { "錦葵", "野生" }, { "锦葵", "野生" }, { "Common Mallow", "Wild" } }) do
    local display, wild = c[1], c[2]
    FAKE.UI_foraging_WildFood = wild
    for _, name in ipairs({ "錦葵 (Wild)", "锦葵 (Wild)", "Common Mallow (野生)" }) do
        local def = { fullType = "Base.CommonMallow", name = name, display = display, deco = "新鮮" }
        check(name .. " → " .. display .. " (" .. wild .. ")", def, display .. " (" .. wild .. ")")
        check("再掃一次不變：" .. name .. " → " .. display, def, display .. " (" .. wild .. ")")
        if def.sets ~= 1 then failed = failed + 1; print("FAIL 混合名設定了 " .. tostring(def.sets) .. " 次：" .. name) end
    end
end
FAKE.UI_foraging_WildFood = "野生"

-- 不能動的：每一條對兩種混合名都成立
for _, c in ipairs({
    { "玩家自訂名", { custom = true } },
    { "別的 MOD 改成非食物", { notFood = true } },
    { "加過料的料理", { fullType = "Base.PastaPot", display = "蒸煮鍋 (義大利麵)", extra = true }, { "義大利麵 (Wild)", "Pasta (野生)" } },
    { "只有調味料的料理", { fullType = "Base.PastaPot", display = "蒸煮鍋 (義大利麵)", spices = true }, { "義大利麵 (Wild)", "Pasta (野生)" } },
    { "別種物品的名字", {}, { "高麗菜 (Wild)", "Cabbage (野生)" } },
    { "本機沒有譯名（顯示名＝物品全名）", { display = "Base.CommonMallow" } },
}) do
    for _, name in ipairs(c[3] or { "錦葵 (Wild)", "Common Mallow (野生)" }) do
        local def = { fullType = "Base.CommonMallow", name = name, display = "錦葵" }
        for k, v in pairs(c[2]) do def[k] = v end
        check(c[1] .. "：" .. name .. " → 不動", def, name)
    end
end
mpClient = false
for _, name in ipairs({ "錦葵 (Wild)", "Common Mallow (野生)" }) do
    check("單機不換混合名（setName 會進存檔）：" .. name, { fullType = "Base.CommonMallow", name = name, display = "錦葵" }, name)
end
mpClient = true

-- 莓果、蘑菇：物品欄分組時，遊戲照有沒有學草藥學、有沒有毒把名稱換成六種之一（ISInventoryPane.lua:2108-2126），換過的不再改回品種名
for _, c in ipairs({
    { "Base.WinterBerry", "冬季漿果", "未知的漿果" }, { "Base.WinterBerry", "冬季漿果", "漿果" }, { "Base.HollyBerry", "冬青漿果", "毒漿果" },
    { "Base.MushroomGeneric1", "蘑菇", "未知的蘑菇" }, { "Base.MushroomGeneric1", "蘑菇", "蘑菇" }, { "Base.MushroomGeneric1", "蘑菇", "毒蘑菇" },
}) do
    local def = { fullType = c[1], name = c[3], display = c[2] }
    check("遊戲改過名的莓果蘑菇 → 不動：" .. c[1] .. " " .. c[3], def, c[3])
    if def.sets then failed = failed + 1; print("FAIL 莓果蘑菇被重設：" .. c[1] .. " " .. c[3]) end
end

for _, name in ipairs({ "高麗菜", "高麗菜 (野生)" }) do
    local def = { fullType = "Base.Cabbage", name = name, display = "高麗菜", deco = "新鮮" }
    check("名稱已正確 → 維持", def, name)
    if def.sets then failed = failed + 1; print("FAIL 名稱已正確還重設：" .. name) end
end

-- ============ 建築鑰匙：物品名與場所名各是一種語言（issue #11） ============
-- 場所鍵與譯文直接讀本包 CH／CN 的 IG_UI.json：每個場所名在兩種中文客戶端都要換對，譯文改了沒重跑 gen-item-name-map 也會在這裡失敗。
local function readPlaceKeys(lang)
    local f = assert(io.open("MOD/MinidoracatLangFor42/Contents/mods/MinidoracatLangFor42/42/media/lua/shared/Translate/" .. lang .. "/IG_UI.json", "rb"))
    local places, count = {}, 0
    for key, value in f:read("a"):gmatch('"(IGUI_[%w_]*Key)"%s*:%s*"([^"\n]+)"') do places[key], count = value, count + 1 end
    f:close()
    assert(count > 170, lang .. " 場所鍵只讀到 " .. count .. " 個")
    return places
end
local savedFake = {}
for k, v in pairs(FAKE) do savedFake[k] = v end
local PLACES = { CH = readPlaceKeys("CH"), CN = readPlaceKeys("CN"), EN = { IGUI_ResidentialKey = "Residence", IGUI_BankKey = "Bank" } }
local KEY_NAME = { CH = "房屋鑰匙", CN = "房屋钥匙", EN = "Key" }
local function useClient(lang)
    for k in pairs(FAKE) do FAKE[k] = savedFake[k] end
    for k in pairs(PLACES.CH) do FAKE[k] = PLACES[lang][k] end
end

local keysChecked = 0
local function checkKey(name, lang, expected)
    local def = { fullType = "Base.Key1", name = name, display = KEY_NAME[lang], notFood = true, origin = true }
    check(name .. " → " .. lang, def, expected)
    local sets = def.sets
    check("再掃一次不變：" .. name .. " → " .. lang, def, expected)
    if def.sets ~= sets then failed = failed + 1; print("FAIL 再掃一次又設定名稱：" .. name .. " → " .. lang) end
    keysChecked = keysChecked + 1
end
for _, lang in ipairs({ "CH", "CN", "EN" }) do
    useClient(lang)
    -- 鑰匙、居民樓是遊戲內建繁中的寫法，和本包不同；伺服器多半用內建的命名
    for _, base in ipairs({ "鑰匙", "房屋鑰匙", "房屋钥匙", "Key" }) do
        for _, place in ipairs({ "Residence", "居民樓", "居民楼", "民宅" }) do
            checkKey(base .. " - " .. place, lang, KEY_NAME[lang] .. " - " .. PLACES[lang].IGUI_ResidentialKey)
        end
    end
    -- IGUI_BankKey 與本包多的 IGUI_bankKey 都是「銀行」
    checkKey("Key - 銀行", lang, KEY_NAME[lang] .. " - " .. PLACES[lang].IGUI_BankKey)
    for _, from in ipairs({ "CH", "CN" }) do
        for key, place in pairs(lang ~= "EN" and PLACES[from] or {}) do
            if not place:find("%", 1, true) then
                checkKey("Key - " .. place, lang, KEY_NAME[lang] .. " - " .. PLACES[lang][key])
            end
        end
    end
end
assert(keysChecked > 700, "建築鑰匙只測了 " .. keysChecked .. " 組")
checkKey("Key - 西餐廳", "EN", "Key - 西餐廳") -- 本包多的場所鍵沒有英文：英文玩家維持原樣，不能變成鍵名
-- 只有遊戲內建才這樣寫的場所名（伺服器多半用內建的命名）
useClient("CH")
checkKey("Key - 雷霆燃油", "CH", "房屋鑰匙 - " .. PLACES.CH.IGUI_ThunderGasKey)
checkKey("Key - 鐳射槍戰館", "CH", "房屋鑰匙 - " .. PLACES.CH.IGUI_LaserTagKey)

-- 不能動的
useClient("CH")
for _, c in ipairs({
    { "玩家自訂名", "鑰匙 - Residence", { custom = true } },
    { "管理員用 /addkey 指定的名字，沒有來源位置", "鑰匙 - 銀行", { origin = false } },
    { "場所不在清單", "鑰匙 - 我家", {} },
    { "場所後面多了字", "鑰匙 - Residence 2", {} },
    { "前段不是鑰匙的名字", "我的鑰匙 - Residence", {} },
    { "車鑰匙歸 VehicleKey_Flx 管", "車鑰匙 - Residence", { fullType = "Base.CarKey", display = "汽車鑰匙" } },
    { "別種物品", "鑰匙 - Residence", { fullType = "Base.KeyPadlock", display = "掛鎖鑰匙" } },
}) do
    local def = { fullType = "Base.Key1", name = c[2], display = "房屋鑰匙", notFood = true, origin = true }
    for k, v in pairs(c[3]) do def[k] = v end
    check("建築鑰匙不動（" .. c[1] .. "）：" .. c[2], def, c[2])
end
mpClient = false
check("單機不換建築鑰匙的混合名（setName 會進存檔）",
    { fullType = "Base.Key1", name = "鑰匙 - Residence", display = "房屋鑰匙", notFood = true, origin = true }, "鑰匙 - Residence")
check("單機的整串英文鑰匙名照舊換",
    { fullType = "Base.Key1", name = "Key - Residence", display = "房屋鑰匙", notFood = true }, "房屋鑰匙 - 民宅")
FAKE.IGUI_ResidentialKey = "*Residence" -- 除錯選項 Translation.Prefix 開著時 getText 會加星號，寫回去就進存檔
check("英文玩家的整串英文鑰匙名不重寫",
    { fullType = "Base.Key1", name = "Key - Residence", display = "Key", notFood = true }, "Key - Residence")
mpClient = true
for k in pairs(FAKE) do FAKE[k] = savedFake[k] end

-- 每種原版食物的每個譯名，在其他語言玩家的畫面上都換得回來，而且第二次掃描不再改
local pairsChecked = 0
FAKE.UI_foraging_WildFood = "Wild"
for fullType, names in pairs(ItemNameFixFlx.FOOD_ZH_NAMES) do
    local targets = { ItemNameFixFlx.EN_NAME[fullType] }
    for _, name in ipairs(names) do targets[#targets + 1] = name end
    for _, name in ipairs(names) do
        for _, target in ipairs(targets) do
            for suffix, wild in pairs({ [""] = "", [" (野生)"] = " (Wild)" }) do
                local def = { fullType = fullType, name = name .. suffix, display = target }
                local item = makeItem(def)
                fixItemName(item)
                local sets = def.sets
                fixItemName(item)
                pairsChecked = pairsChecked + 1
                if def.name ~= target .. wild or def.sets ~= sets then
                    failed = failed + 1
                    print(string.format("FAIL %s「%s」→「%s」 got: %s", fullType, name .. suffix, target .. wild, def.name))
                end
            end
        end
    end
end
FAKE.UI_foraging_WildFood = "野生"
assert(pairsChecked > 3000, "食物中文譯名表太小：" .. pairsChecked)
passed = passed + 1

print(string.format("passed=%d failed=%d（食物譯名互換 %d 組）", passed, failed, pairsChecked))
os.exit(failed == 0 and 0 or 1)
