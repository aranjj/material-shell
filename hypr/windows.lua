--------------------------------------------------------------------------------
-- WINDOW RULES (Omarchy-style smart floating defaults & global float toggle)
--------------------------------------------------------------------------------

local config_path = (os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")) .. "/hyprquickshell/config.json"
local default_floating = false
do
    local f = io.open(config_path, "r")
    if f then
        local raw = f:read("*a") or ""
        f:close()
        if raw:match('"defaultFloating"%s*:%s*true') then
            default_floating = true
        end
    end
end

if default_floating then
    hl.window_rule({
        name = "pixel-default-floating",
        match = { class = ".*", fullscreen = false },
        float = true,
        size = "(monitor_w*0.68) (monitor_h*0.74)",
        center = true,
    })
end

local centered_utils = {
    { name = "float-pavucontrol", class = "^(org\\.pulseaudio\\.pavucontrol|pavucontrol)$", size = "900 620" },
    { name = "float-nm-editor", class = "^(nm-connection-editor)$", size = "780 560" },
    { name = "float-blueman", class = "^(\\.?blueman-manager(-wrapped)?)$", size = "780 560" },
    { name = "float-calculator", class = "^(qalculate-gtk|org\\.gnome\\.Calculator)$" },
    { name = "float-portals", class = "^(zenity|xdg-desktop-portal-gtk|org\\.freedesktop\\.impl\\.portal\\.desktop\\.kde)$" },
    { name = "float-swappy", class = "^(swappy)$" },
}

for _, rule in ipairs(centered_utils) do
    local spec = {
        name = rule.name,
        match = { class = rule.class },
        float = true,
        center = true,
    }
    if rule.size then spec.size = rule.size end
    hl.window_rule(spec)
end

hl.window_rule({
    name = "float-dialogs",
    match = { title = "^(Open File|Open Folder|Save File|Save As|Choose Files|Properties)$" },
    float = true,
    center = true,
})

hl.window_rule({
    name = "float-pip",
    match = { title = "^(Picture-in-Picture|Picture in picture)$" },
    float = true,
    pin = true,
})

--------------------------------------------------------------------------------
-- FLOATING WINDOW STAGGER (prevent newly opened floating windows from stacking)
--------------------------------------------------------------------------------
local function is_fullscreen(w)
    return type(w.fullscreen) == "number" and w.fullscreen ~= 0 or w.fullscreen == true
end

local function place_floating_without_overlap(win)
    if not win or not win.floating or win.pinned or is_fullscreen(win) then return end
    local ws = win.workspace
    local mon = win.monitor
    if not ws or not mon then return end

    local others = {}
    for _, other in ipairs(hl.get_windows({ workspace = ws, floating = true })) do
        if other.address ~= win.address and other.mapped and not other.pinned and not is_fullscreen(other) then
            table.insert(others, other)
        end
    end
    if #others == 0 then return end

    local step = 34
    local pad_x = 24
    local pad_top = 56
    local pad_bottom = 72
    local min_x = mon.x + pad_x
    local min_y = mon.y + pad_top
    local max_x = math.max(min_x, mon.x + mon.width - win.size.x - pad_x)
    local max_y = math.max(min_y, mon.y + mon.height - win.size.y - pad_bottom)

    local function clamp(v, lo, hi)
        if v < lo then return lo end
        if v > hi then return hi end
        return v
    end

    local base_x = clamp(win.at.x, min_x, max_x)
    local base_y = clamp(win.at.y, min_y, max_y)

    local function collides(x, y)
        for _, other in ipairs(others) do
            if math.abs(other.at.x - x) < 26 and math.abs(other.at.y - y) < 26 then
                return true
            end
        end
        return false
    end

    if not collides(base_x, base_y) then return end

    local candidates = {}
    local function push_candidate(cx, cy)
        if cx >= min_x and cx <= max_x and cy >= min_y and cy <= max_y then
            table.insert(candidates, { x = cx, y = cy })
        end
    end

    -- Cascade down-right first, then up-left, then diagonal grid bands
    for k = 1, 8 do
        push_candidate(base_x + k * step, base_y + k * step)
    end
    for k = 1, 8 do
        push_candidate(base_x - k * step, base_y - k * step)
    end
    for row = -3, 3 do
        for col = -4, 4 do
            if row ~= 0 or col ~= 0 then
                push_candidate(clamp(base_x + col * step, min_x, max_x), clamp(base_y + row * step, min_y, max_y))
            end
        end
    end

    local chosen = nil
    for _, c in ipairs(candidates) do
        if not collides(c.x, c.y) then
            chosen = c
            break
        end
    end

    if chosen then
        local dx = math.floor(chosen.x - win.at.x + 0.5)
        local dy = math.floor(chosen.y - win.at.y + 0.5)
        if dx ~= 0 or dy ~= 0 then
            hl.dispatch(hl.dsp.window.move({ window = win, x = dx, y = dy, relative = true }))
        end
    end
end

hl.on("window.open", function(win)
    place_floating_without_overlap(win)
end)
