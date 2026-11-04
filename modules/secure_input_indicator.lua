-- Secure Input이 켜져 있으면 메뉴 막대에 빨간 SECURE 라벨을 표시한다.
-- Secure Input 중에는 수식키 없는 hotkey(F13/F14 모드)가 동작하지 않는다.
local M = {}

local POLL_SECONDS = 2
local FOCUS_DELAY_SECONDS = 0.5

local function holder_pid()
    local output = hs.execute("/usr/sbin/ioreg -d1 -k IOConsoleUsers -w 0")
    local pid = tonumber(output:match('"kCGSSessionSecureInputPID"=(%d+)'))
    if pid and pid ~= 0 then
        return pid
    end
end

local function describe(pid)
    local app = hs.application.applicationForPID(pid)
    return string.format("%s (PID %d)", app and app:name() or "알 수 없는 프로세스", pid)
end

-- 잡고 있는 앱을 잠깐 앞으로 가져와 스스로 해제하게 한 뒤 원래 앱으로 돌아온다.
local function dismiss()
    local pid = holder_pid()
    if not pid then
        hs.alert.show("Secure Input이 켜져 있지 않습니다.")
        return
    end

    local front = hs.application.frontmostApplication()
    if front:pid() == pid then
        hs.alert.show(describe(pid) .. "이(가) 맨 앞에 있어 해제할 수 없습니다.\n다른 앱으로 전환하세요.")
        return
    end

    local holder = hs.application.applicationForPID(pid)
    if not holder then
        hs.alert.show("앱을 찾을 수 없습니다: " .. describe(pid))
        return
    end

    holder:activate()
    M.dismissTimer = hs.timer.doAfter(FOCUS_DELAY_SECONDS, function()
        front:activate()
        M.dismissTimer = hs.timer.doAfter(FOCUS_DELAY_SECONDS, function()
            local remaining = holder_pid()
            if remaining then
                hs.alert.show("아직 해제되지 않았습니다: " .. describe(remaining) .. "\n해당 앱을 종료해 보세요.")
            else
                hs.alert.show("Secure Input이 해제되었습니다.")
            end
        end)
    end)
end

local function build_menu()
    local pid = holder_pid()
    return {
        { title = pid and ("점유: " .. describe(pid)) or "Secure Input 꺼짐", disabled = true },
        { title = "-" },
        { title = "해제 시도", fn = dismiss, disabled = not pid },
    }
end

-- 눈에 잘 띄도록 색이 고정된 이미지로 그린다.
local function build_icon()
    local canvas = hs.canvas.new({ x = 0, y = 0, w = 56, h = 18 })
    canvas[1] = {
        type = "rectangle",
        action = "fill",
        fillColor = { red = 0.85, green = 0.1, blue = 0.1, alpha = 1 },
        roundedRectRadii = { xRadius = 4, yRadius = 4 },
    }
    canvas[2] = {
        type = "text",
        text = "SECURE",
        textColor = { white = 1, alpha = 1 },
        textFont = ".AppleSystemUIFontBold",
        textSize = 11,
        textAlignment = "center",
        frame = { x = 0, y = 2, w = 56, h = 16 },
    }
    local image = canvas:imageFromCanvas()
    canvas:delete()
    return image
end

M.menubar = hs.menubar.new(false)
M.icon = build_icon()

local function refresh()
    local enabled = hs.eventtap.isSecureInputEnabled()
    if enabled ~= M.menubar:isInMenuBar() then
        if enabled then
            M.menubar:returnToMenuBar()
            -- 메뉴 막대에 다시 넣으면 이전 설정이 남지 않으므로 매번 다시 적용한다.
            M.menubar:setIcon(M.icon, false)
            M.menubar:setTooltip("Secure Input 켜짐: F13/F14 모드가 동작하지 않습니다")
            M.menubar:setMenu(build_menu)
        else
            M.menubar:removeFromMenuBar()
        end
    end
end

M.timer = hs.timer.doEvery(POLL_SECONDS, refresh)
refresh()

return M
