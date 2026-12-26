-- 測試 ISVehicleMechanics_Flx.lua：車輛維修視窗的「體重」換成「重量」，其他字、其他視窗、其他語言不動
-- 執行：lua scripts/test_vehicle_mechanics_weight.lua（須在 repo 根目錄，dofile 走相對路徑）
-- 引擎真的畫出什麼由 E2E mechweight-sp 驗。

local MEDIA = "MOD/MinidoracatLangFor42/Contents/mods/MinidoracatLangFor42/42/media/lua/"

local lang
local function value(code, key)
    local fh = assert(io.open(MEDIA .. "shared/Translate/" .. code .. "/IG_UI.json", "rb"))
    local v = fh:read("a"):match('"' .. key .. '": "([^"]*)"')
    fh:close()
    return assert(v, code .. " lacks " .. key)
end
local texts = { EN = { IGUI_char_Weight = "Weight" } }
for _, code in ipairs({ "CH", "CN" }) do
    texts[code] = {
        IGUI_char_Weight = value(code, "IGUI_char_Weight"),
        IGUI_CatLangMechanics_Weight = value(code, "IGUI_CatLangMechanics_Weight"),
    }
end
function getTextOrNull(key) return texts[lang][key] end
function getText(key) return texts[lang][key] or key end

-- 原版的繼承方式（ISBaseObject:derive）
local drawn
ISCollapsableWindow = { drawText = function(_, str, ...) drawn = { str, ... } end }
ISCollapsableWindow.__index = ISCollapsableWindow
ISVehicleMechanics = setmetatable({}, ISCollapsableWindow)
ISVehicleMechanics.__index = ISVehicleMechanics
package.preload["Vehicles/ISUI/ISVehicleMechanics"] = function() end
dofile("scripts/kahlua_load.lua")(MEDIA .. "client/Vehicles/ISUI/ISVehicleMechanics_Flx.lua")

local passed, failed = 0, 0
local function check(name, got, want)
    if got == want then
        passed = passed + 1
    else
        failed = failed + 1
        print(string.format("FAIL %s: got %s, want %s", name, tostring(got), tostring(want)))
    end
end
local panel = setmetatable({}, ISVehicleMechanics)
local function draw(ui, ...) drawn = nil; ui:drawText(...); return drawn[1] end

for _, code in ipairs({ "CH", "CN" }) do
    lang = code
    local body = texts[code].IGUI_char_Weight
    check(code .. " label", texts[code].IGUI_CatLangMechanics_Weight, "重量")
    check(code .. " vehicle", draw(panel, body .. ": 375", 5, 6, 1, 1, 1, 1, "Small"), "重量: 375")
    check(code .. " args kept", table.concat(drawn, ",", 2), "5,6,1,1,1,1,Small")
    check(code .. " part", draw(panel, body .. ": 2", 5, 6, 1, 1, 1, 1), "重量: 2")
    check(code .. " other line", draw(panel, "100%", 5, 6), "100%")
    check(code .. " not a label", draw(panel, body .. "計", 5, 6), body .. "計")
    check(code .. " other window", draw(setmetatable({}, ISCollapsableWindow), body .. ": 80", 5, 6), body .. ": 80")
end

lang = "EN"
check("EN untouched", draw(panel, "Weight: 375", 5, 6), "Weight: 375")

-- Tesla PartNames.lua 的包法：render 期間在實例上換 drawText，畫完還原
lang = "CH"
local own, inner = rawget(panel, "drawText"), panel.drawText
panel.drawText = function(me, text, ...) return inner(me, text, ...) end
check("instance wrapper", draw(panel, texts.CH.IGUI_char_Weight .. ": 9"), "重量: 9")
panel.drawText = own
check("instance restored", draw(panel, texts.CH.IGUI_char_Weight .. ": 9"), "重量: 9")

print(string.format("%s: %d passed, %d failed", failed == 0 and "PASS" or "FAIL", passed, failed))
os.exit(failed == 0 and 0 or 1)
