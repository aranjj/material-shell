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
