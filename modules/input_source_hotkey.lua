-- 한영 전환용 시스템 단축키를 맞춘다.
-- macOS 시스템 단축키 "이전 입력 소스 선택"이 F19가 아니면 F19로 바꾸고 바로 반영한다.
-- 이미 F19면 아무것도 하지 않는다. F19를 다른 시스템 단축키가 쓰고 있으면 바꾸지 않고 알린다.
local M = {}

local DOMAIN = "com.apple.symbolichotkeys"
local PREVIOUS_INPUT_SOURCE = "60" -- "이전 입력 소스 선택"의 단축키 번호
local F19 = 80 -- kVK_F19
local FN = 8388608 -- macOS가 F-키 단축키에 붙이는 SecondaryFn 플래그
local ENTRY =
    "<dict><key>enabled</key><true/><key>value</key><dict><key>parameters</key><array>" ..
    "<integer>65535</integer><integer>" .. F19 .. "</integer><integer>" .. FN .. "</integer>" ..
    "</array><key>type</key><string>standard</string></dict></dict>"
-- -virtualSession이 없으면 마우스 가속 같은 물리 장치 설정까지 다시 적용된다.
local ACTIVATE =
    "/System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings -u -virtualSession"

-- 수정키 없이 F19만으로 동작하는, 켜져 있는 단축키인가
local function usesF19(entry)
    if type(entry) ~= "table" or not (entry.enabled == true or entry.enabled == 1) then
        return false
    end
    local parameters = type(entry.value) == "table" and entry.value.parameters
    return type(parameters) == "table" and parameters[2] == F19 and (parameters[3] == 0 or parameters[3] == FN)
end

-- "ok": 이미 F19, "apply": 바꿔야 함, "conflict": 다른 단축키가 F19를 씀(두 번째 값이 그 번호)
function M.decide(hotkeys)
    if usesF19(hotkeys[PREVIOUS_INPUT_SOURCE]) then
        return "ok"
    end
    for id, entry in pairs(hotkeys) do
        if tostring(id) ~= PREVIOUS_INPUT_SOURCE and usesF19(entry) then
            return "conflict", tostring(id)
        end
    end
    return "apply"
end

local function read()
    local output, ok = hs.execute("/usr/bin/defaults export " .. DOMAIN .. " -")
    local plist = ok and hs.plist.readString(output) or nil
    if type(plist) ~= "table" then
        return nil
    end
    -- 단축키를 한 번도 바꾸지 않은 기기에는 이 항목이 없다.
    return plist.AppleSymbolicHotKeys or {}
end

local function apply()
    local _, ok =
        hs.execute(
        string.format(
            "/usr/bin/defaults write %s AppleSymbolicHotKeys -dict-add %s '%s'",
            DOMAIN,
            PREVIOUS_INPUT_SOURCE,
            ENTRY
        )
    )
    if ok then
        _, ok = hs.execute(ACTIVATE)
    end
    return ok == true
end

function M.ensure()
    local hotkeys = read()
    if not hotkeys then
        hs.alert.show("한영 전환: 시스템 단축키를 읽지 못했습니다.")
        return
    end

    local decision, conflict = M.decide(hotkeys)
    if decision == "ok" then
        return
    end
    if decision == "conflict" then
        hs.alert.show("한영 전환: F19를 다른 시스템 단축키(" .. conflict .. "번)가 쓰고 있어 바꾸지 않았습니다.", 5)
        return
    end

    local applied = apply()
    local after = applied and read() or nil
    if after and M.decide(after) == "ok" then
        hs.alert.show("한영 전환: '이전 입력 소스 선택'을 F19로 설정했습니다.", 5)
    else
        hs.alert.show("한영 전환: F19 단축키를 설정하지 못했습니다. input-source.md를 참고해 직접 설정하세요.", 5)
    end
end

return M
