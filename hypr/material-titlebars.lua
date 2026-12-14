-- Native floating-window decorations. Rebuild the plugin after Hyprland upgrades.
local home = os.getenv("HOME")
-- Loading a native plugin during initial config evaluation can interrupt
-- compositor initialization. Autostart loads it after hyprland.start; that
-- load triggers a config reload and this module then configures its controls.
hl.on("hyprland.start", function()
    hl.exec_cmd("python3 " .. home .. "/.config/quickshell/pixel/scripts/load-titlebars.py")
end)
if not (hl.plugin.hyprbars and hl.plugin.hyprbars.add_button) then return end
package.loaded["titlebar-colors"] = nil
local ok, colors = pcall(require, "titlebar-colors")
if not ok then colors = {surface="#202126", inactive="#18191d", text="#e4e2e6", muted="#8e9099"} end
local function read_glass()
    local cfg = (os.getenv("XDG_CONFIG_HOME") or (home .. "/.config")) .. "/hyprquickshell/config.json"
    local f = io.open(cfg, "r")
    if not f then return 0 end
    local raw = f:read("*a") or ""
    f:close()
    local val = tonumber(raw:match('"glass"%s*:%s*([0-9%.]+)'))
    if not val then return 0 end
    return math.max(0, math.min(1, val))
end

local glass = read_glass()
local alpha_hex = string.format("%02x", math.floor((1.0 - glass * 0.34) * 255 + 0.5))
local function rgb(value) return "rgb(" .. value:gsub("#", "") .. ")" end
local function rgba(value, aa) return "rgba(" .. value:gsub("#", "") .. aa .. ")" end
local script = "python3 " .. home .. "/.config/quickshell/pixel/scripts/window-action.py "
hl.config({ plugin = { hyprbars = {
    enabled = true,
    bar_blur = glass > 0,
    bar_height = 36,
    bar_color = rgba(colors.surface, alpha_hex),
    bar_color_inactive = rgba(colors.inactive, alpha_hex),
    col = { text = rgb(colors.text) },
    bar_text_font = "Inter",
    bar_text_size = 12,
    bar_text_weight = 500,
    bar_text_align = "center",
    bar_buttons_alignment = "left",
    bar_padding = 12,
    bar_button_padding = 8,
    bar_part_of_window = true,
    bar_precedence_over_border = true,
    button_rounding = -1,
    icon_on_hover = true,
    inactive_button_color = rgb(colors.muted),
    on_double_click = script .. "maximize %WINDOW%",
} } })
hl.window_rule({name="pixel-tiled-no-titlebar", match={float=false}, ["hyprbars:no_bar"]=true})
-- Follow each app's decoration mode so client-drawn headers never get a second bar.
hl.window_rule({name="pixel-client-decorations", match={float=true}, ["hyprbars:no_bar"]="csd"})
hl.window_rule({name="pixel-firefox-titlebar", match={class="^(firefox|firefox-esr|firefox-developer-edition|librewolf)$", float=true}, ["hyprbars:no_bar"]=false})
for _, button in ipairs({
    {"ff625a", "5c1712", "close", "×"},
    {"ffbd44", "5b3900", "minimize", "−"},
    {"31c94d", "083f16", "maximize", "+"},
}) do
    hl.plugin.hyprbars.add_button({bg_color="rgb("..button[1]..")", fg_color="rgb("..button[2]..")",size=14,icon=button[4],shape=button[3],action=script..button[3].." %WINDOW%"})
end
hl.bind("SUPER + ALT + M", hl.dsp.exec_cmd(script .. "minimize"))
hl.bind("SUPER + H", hl.dsp.exec_cmd(script .. "minimize"))
hl.bind("SUPER + SHIFT + H", hl.dsp.exec_cmd(script .. "restore-latest"))
