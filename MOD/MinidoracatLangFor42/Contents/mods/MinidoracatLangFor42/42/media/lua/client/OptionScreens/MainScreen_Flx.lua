-- 教學保留玩家已啟用的 MOD：原版 startTutorial 會清空 currentGame、用空清單重載 Lua，教學就沒有本翻譯包。
-- 包原版而不整份複製：42.23 起 MOD 檔不能呼叫 deleteAllGameModeSaves／createWorld（LuaManager.disallowModCallers
-- 只看最近一層 Lua frame），要由原版自己呼叫；各版的 GameMode 參數（42.21 字串、42.22 起物件）也由各版原版處理。
require "OptionScreens/MainScreen"

local vanillaStartTutorial = MainScreen.startTutorial

MainScreen.startTutorial = function(...)
    local requiresResetLua = ActiveMods.requiresResetLua
    local hook
    -- active：hook 只作用一次、教學入口結束後失效；別的 MOD 中途包了它、留著它的參照，之後也只會轉交原函式。
    local active = true
    -- 只拿掉自己還掛著的 hook：呼叫期間別的 MOD 換上的函式不蓋掉。
    local function unhook()
        if ActiveMods.requiresResetLua == hook then ActiveMods.requiresResetLua = requiresResetLua end
    end
    -- 原版清空 currentGame 後緊接著問這一句：先拿掉 hook，照主選單「單人」的做法填回 default 清單，
    -- 再交給原版判斷要不要重載。
    hook = function(mods)
        if active and mods == ActiveMods.getById("currentGame") then
            active = false
            unhook()
            mods:copyFrom(ActiveMods.getById("default"))
        end
        return requiresResetLua(mods)
    end
    ActiveMods.requiresResetLua = hook
    -- pcall：原版出錯時也要拿掉 hook，否則之後讀檔（continueLatestSaveAux）的 requiresResetLua(currentGame)
    -- 會把存檔的 MOD 清單換成 default。原版中途 ResetLua 時舊執行緒直接停止、不會回到這裡，hook 隨舊 Lua 環境丟掉。
    -- Kahlua 的 pcall 第三個回傳值是原錯誤的堆疊，error 的第二個參數收它，重拋後才看得到出錯的原版那一行。
    local ok, err, stack = pcall(vanillaStartTutorial, ...)
    active = false
    unhook()
    if not ok then error(err, stack) end
end
