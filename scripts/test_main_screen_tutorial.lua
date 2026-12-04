-- 測試 MainScreen_Flx.lua：教學入口包原版 startTutorial，只把原版清空的 currentGame 填回 default 清單
-- 執行：lua scripts/test_main_screen_tutorial.lua（須在 repo 根目錄，dofile 走相對路徑）
--
-- hook 留著的代價是之後讀檔時 requiresResetLua(currentGame) 會把存檔的 MOD 清單換成 default，
-- 所以每條路徑都要確認 hook 只作用一次、最後拿掉，而且不蓋掉別人後來換上的函式。
-- 實機（hook 有沒有真的在原版那一刻觸發、ResetLua 重入）由 E2E tutorial-sp 驗。

local function newList(mods)
    local l = { mods = mods or {} }
    function l:clear() self.mods = {} end
    function l:copyFrom(o)
        self.mods = {}
        for i, m in ipairs(o.mods) do self.mods[i] = m end
    end
    return l
end
local function same(a, b)
    if #a ~= #b then return false end
    for i = 1, #a do if a[i] ~= b[i] then return false end end
    return true
end

local lists, loaded
local hookAtAsk -- 原判斷函式收到 currentGame 的那一刻，ActiveMods.requiresResetLua 是哪個函式
local realRequiresResetLua
realRequiresResetLua = function(m)
    if m == lists.currentGame then hookAtAsk = ActiveMods.requiresResetLua end
    return not same(loaded, m.mods)
end
ActiveMods = {
    getById = function(id)
        lists[id] = lists[id] or newList()
        return lists[id]
    end,
}

-- 假原版：照 42.22.2／42.23 RC2 MainScreen.lua:992-1011 的順序；beforeAsk、afterAsk 讓各案插入行為
local vanilla = {}
local function vanillaStartTutorial()
    local currentMods = ActiveMods.getById("currentGame")
    if vanilla.beforeAsk then vanilla.beforeAsk() end
    currentMods:clear()
    if vanilla.askOther then ActiveMods.requiresResetLua(ActiveMods.getById("other")) end
    vanilla.reset = ActiveMods.requiresResetLua(currentMods)
    if vanilla.afterAsk then vanilla.afterAsk() end
end
MainScreen = { startTutorial = vanillaStartTutorial }
package.preload["OptionScreens/MainScreen"] = function() end
dofile("MOD/MinidoracatLangFor42/Contents/mods/MinidoracatLangFor42/42/media/lua/client/OptionScreens/MainScreen_Flx.lua")

local passed, failed = 0, 0
local function check(name, got, want)
    if got == want then
        passed = passed + 1
    else
        failed = failed + 1
        print(string.format("FAIL %s: got %s, want %s", name, tostring(got), tostring(want)))
    end
end
local function setup(opts)
    lists = { default = newList({ "CatLangFor42", "Other" }), currentGame = newList({ "Stale" }),
        other = newList({ "X" }) }
    loaded = opts.loaded or { "CatLangFor42", "Other" }
    vanilla = opts
    hookAtAsk = nil
    ActiveMods.requiresResetLua = realRequiresResetLua
end

setup({})
MainScreen.startTutorial()
check("一般：currentGame 填回 default", same(lists.currentGame.mods, { "CatLangFor42", "Other" }), true)
check("一般：清單沒變，原版不重載", vanilla.reset, false)
check("一般：原版問的當下 hook 已拿掉（只作用一次）", hookAtAsk, realRequiresResetLua)
check("一般：返回後是原函式", ActiveMods.requiresResetLua, realRequiresResetLua)

setup({ loaded = {} })
MainScreen.startTutorial()
check("要重載：原版拿到 true", vanilla.reset, true)
check("要重載：比的是填回後的清單", same(lists.currentGame.mods, { "CatLangFor42", "Other" }), true)
check("要重載：返回後是原函式", ActiveMods.requiresResetLua, realRequiresResetLua)

setup({ askOther = true })
MainScreen.startTutorial()
check("別的清單不被改", same(lists.other.mods, { "X" }), true)
check("別的清單之後 currentGame 仍填回", same(lists.currentGame.mods, { "CatLangFor42", "Other" }), true)
check("別的清單：返回後是原函式", ActiveMods.requiresResetLua, realRequiresResetLua)

setup({ beforeAsk = function() error("boom") end })
local ok, err = pcall(MainScreen.startTutorial)
check("hook 觸發前出錯：錯誤往外傳", not ok and tostring(err):find("boom", 1, true) ~= nil, true)
check("hook 觸發前出錯：hook 拿掉", ActiveMods.requiresResetLua, realRequiresResetLua)

local theirs = function(m) return realRequiresResetLua(m) end
setup({ afterAsk = function() ActiveMods.requiresResetLua = theirs end })
MainScreen.startTutorial()
check("別的 MOD 中途換上的函式不被蓋掉", ActiveMods.requiresResetLua, theirs)

-- 別的 MOD 在教學入口途中照慣例包了 requiresResetLua（留著當下的 hook）：教學結束後讀檔時，
-- 經它的包裝問 currentGame，存檔的 MOD 清單不能被換成 default。
local wrapper
setup({ beforeAsk = function()
    local saved = ActiveMods.requiresResetLua
    wrapper = function(m) return saved(m) end
    ActiveMods.requiresResetLua = wrapper
end })
MainScreen.startTutorial()
check("包裝留著 hook：教學仍填回 default", same(lists.currentGame.mods, { "CatLangFor42", "Other" }), true)
check("包裝留著 hook：包裝留在欄位上", ActiveMods.requiresResetLua, wrapper)
lists.currentGame.mods = { "SaveMod" }
ActiveMods.requiresResetLua(lists.currentGame)
check("包裝留著 hook：之後讀檔不改存檔清單", same(lists.currentGame.mods, { "SaveMod" }), true)

-- 原版沒問 currentGame 就結束（例如以後改了順序）：hook 也要失效，不能留到之後讀檔才觸發。
setup({ beforeAsk = function()
    local saved = ActiveMods.requiresResetLua
    wrapper = function(m) return saved(m) end
    ActiveMods.requiresResetLua = wrapper
    error("stop before ask")
end })
pcall(MainScreen.startTutorial)
lists.currentGame.mods = { "SaveMod" }
ActiveMods.requiresResetLua(lists.currentGame)
check("沒觸發就結束：之後讀檔不改存檔清單", same(lists.currentGame.mods, { "SaveMod" }), true)

print(string.format("passed=%d failed=%d", passed, failed))
os.exit(failed == 0 and 0 or 1)
