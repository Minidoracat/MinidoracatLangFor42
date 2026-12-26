-- ISVehicleMechanics_Flx.lua
-- 車輛維修視窗把整車與零件的重量寫成「體重」（HARDCODE_REGISTRY A35）
--
-- 原版 render（整車）與 renderPartDetail（零件）借用角色資訊頁的 IGUI_char_Weight：
-- 英文 Weight 兩邊通用，中文不行。這裡只在本視窗畫字時換掉開頭的標籤，不碰原版那兩個
-- 函式，也不改 IGUI_char_Weight（角色資訊頁、管理員看玩家狀態要維持「體重」）。
-- 自有鍵只有 CH、CN 有，其他語言照原樣畫。

require "Vehicles/ISUI/ISVehicleMechanics"

local _orig_drawText = ISVehicleMechanics.drawText

function ISVehicleMechanics:drawText(str, ...)
    local label = getTextOrNull("IGUI_CatLangMechanics_Weight")
    if label and type(str) == "string" then
        local borrowed = getText("IGUI_char_Weight") .. ": "
        if string.sub(str, 1, #borrowed) == borrowed then
            str = label .. string.sub(str, #borrowed - 1)
        end
    end
    return _orig_drawText(self, str, ...)
end
