-- Secure Input이 켜져 있으면 메뉴 막대에 SECURE:ON 라벨을 표시하고, 꺼지면 SECURE:OFF를 잠깐 보여 준 뒤 지운다.
-- Secure Input 중에는 수식키 없는 hotkey(F13/F14 모드)가 동작하지 않는다.
local M = {}

local POLL_SECONDS = 1.2
local HOLDER_POLL_SECONDS = 2
local OFF_LABEL_SECONDS = 1.5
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
local function dismiss(pid)
    local front = hs.application.frontmostApplication()
    if front:pid() == pid then
        hs.alert.show(describe(pid) .. "이(가) 맨 앞에 있어 해제할 수 없습니다.\n다른 앱으로 전환하세요.")
        return
    end

    if not holder_pid() then
        hs.alert.show("Secure Input이 이미 해제되었습니다.")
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

-- 메뉴를 열면 Secure Input이 꺼진 것으로 보일 수 있어, 폴링 때 잡아 둔 점유 앱을 쓴다.
local function build_menu()
    local pid = M.holder
    return {
        { title = "Secure Event Input " .. (M.state == "on" and "켜짐" or "꺼짐"), disabled = true },
        { title = pid and ("점유: " .. describe(pid)) or "점유 앱을 찾지 못했습니다", disabled = true },
        { title = "-" },
        { title = "해제 시도", fn = function() dismiss(pid) end, disabled = not pid },
    }
end

-- 눈에 잘 띄도록 색이 고정된 이미지로 그린다.
local function build_icon(text, background)
    local canvas = hs.canvas.new({ x = 0, y = 0, w = 76, h = 18 })
    canvas[1] = {
        type = "rectangle",
        action = "fill",
        fillColor = background,
        roundedRectRadii = { xRadius = 4, yRadius = 4 },
    }
    canvas[2] = {
        type = "text",
        text = text,
        textColor = { white = 1, alpha = 1 },
        textFont = ".AppleSystemUIFontBold",
        textSize = 11,
        textAlignment = "center",
        frame = { x = 0, y = 2, w = 76, h = 16 },
    }
    local image = canvas:imageFromCanvas()
    canvas:delete()
    return image
end

M.menubar = hs.menubar.new(false)
M.onIcon = build_icon("SECURE:ON", { red = 0.85, green = 0.1, blue = 0.1, alpha = 1 })
M.offIcon = build_icon("SECURE:OFF", { white = 0.45, alpha = 1 })

local function show_on()
    if M.hideTimer then
        M.hideTimer:stop()
        M.hideTimer = nil
    end
    if M.state == "on" then
        return
    end
    -- 메뉴 막대에 다시 넣으면 이전 설정이 남지 않으므로 매번 다시 적용한다.
    if not M.menubar:isInMenuBar() then
        M.menubar:returnToMenuBar()
    end
    M.menubar:setIcon(M.onIcon, false)
    M.menubar:setTooltip("Secure Event Input 켜짐: F13/F14 모드가 동작하지 않습니다")
    M.menubar:setMenu(build_menu)
    M.state = "on"
end

-- 메뉴는 라벨에 붙어 있어, 라벨이 사라지면 함께 닫힌다.
local function show_off()
    if M.state ~= "on" then
        return
    end
    M.menubar:setIcon(M.offIcon, false)
    M.menubar:setTooltip("Secure Event Input 꺼짐")
    M.state = "off"
    M.hideTimer = hs.timer.doAfter(OFF_LABEL_SECONDS, function()
        M.menubar:removeFromMenuBar()
        M.state = nil
        M.hideTimer = nil
    end)
end

local function refresh()
    if hs.eventtap.isSecureInputEnabled() then
        if not M.holder then
            M.holder = holder_pid()
        end
        show_on()
    else
        M.holder = nil
        show_off()
    end
end

M.timer = hs.timer.doEvery(POLL_SECONDS, refresh)

-- 폴링 사이에 다른 앱으로 넘어가면 꺼진 순간이 보이지 않으므로, 켜져 있는 동안 점유 앱을 다시 확인한다.
M.holderTimer = hs.timer.doEvery(HOLDER_POLL_SECONDS, function()
    if hs.eventtap.isSecureInputEnabled() then
        M.holder = holder_pid() or M.holder
    end
end)
refresh()

return M
