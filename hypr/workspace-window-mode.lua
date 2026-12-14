-- Toggle every window on the active workspace as one floating/tiled group.
return function()
    local workspace = hl.get_active_special_workspace() or hl.get_active_workspace()
    if not workspace then return end

    local windows = hl.get_windows({ workspace = workspace })
    if #windows == 0 then return end

    -- A mixed workspace becomes fully floating on the first press.
    local any_tiled = false
    for _, window in ipairs(windows) do
        if not window.floating then
            any_tiled = true
            break
        end
    end

    local action = any_tiled and "set" or "unset"
    for _, window in ipairs(windows) do
        if window.floating ~= any_tiled then
            hl.dispatch(hl.dsp.window.float({ window = window, action = action }))
        end
    end
end
