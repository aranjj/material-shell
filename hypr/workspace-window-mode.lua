-- Workspace-wide floating/tiling mode toggle + native window_rule for new windows.
local state_dir = (os.getenv("XDG_STATE_HOME") or (os.getenv("HOME") .. "/.local/state")) .. "/pixel-shell"
local state_file = state_dir .. "/floating-workspaces.txt"

local function load_floating_map()
    local map = {}
    local f = io.open(state_file, "r")
    if not f then return map end
    for line in f:lines() do
        local id = tonumber(line)
        if id then map[id] = true end
    end
    f:close()
    return map
end

local function save_floating_map(map)
    os.execute("mkdir -p '" .. state_dir:gsub("'", "'\\''") .. "'")
    local f = io.open(state_file, "w")
    if not f then return end
    for id, enabled in pairs(map) do
        if enabled then f:write(tostring(id) .. "\n") end
    end
    f:close()
end

-- Apply native Hyprland window rules for all workspaces toggled to floating mode.
for id, enabled in pairs(load_floating_map()) do
    if enabled then
        hl.window_rule({
            name = "pixel-ws-float-" .. tostring(id),
            match = { workspace = tostring(id) },
            float = true,
            size = "(monitor_w*0.68) (monitor_h*0.74)",
            center = true,
        })
    end
end

local function toggle_workspace_mode()
    local workspace = hl.get_active_special_workspace() or hl.get_active_workspace()
    if not workspace then return end

    local map = load_floating_map()
    local windows = hl.get_windows({ workspace = workspace })
    local enable_float = false
    if #windows > 0 then
        for _, window in ipairs(windows) do
            if not window.floating then
                enable_float = true
                break
            end
        end
    else
        enable_float = not map[workspace.id]
    end

    map[workspace.id] = enable_float and true or nil
    save_floating_map(map)

    local action = enable_float and "set" or "unset"
    for _, window in ipairs(windows) do
        if window.floating ~= enable_float then
            hl.dispatch(hl.dsp.window.float({ window = window, action = action }))
        end
    end

    -- Reload rules so newly opened windows on this workspace immediately follow the new mode.
    hl.exec_cmd("hyprctl reload")
end

return toggle_workspace_mode
