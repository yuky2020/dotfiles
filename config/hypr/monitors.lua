------------------
---- MONITORS ----
------------------

-- See https://wiki.hypr.land/Configuring/Basics/Monitors/
hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = "auto",
})

-- TWO monitor config
hl.monitor({
    output   = "desc:ASUSTek COMPUTER INC XG27UCS SBLMTF105743",
    mode     = "3840x2160@160",
    position = "0x0",
    scale    = "1.33",
})

hl.monitor({
    output   = "desc:BNQ BenQ EX2780Q 68M01740019",
    mode     = "2560x1440@144",
    position = "-2560x160",
    scale    = 1
})


-- Virtual display for Sunshine/Moonlight (created by sunshine-start.sh).
-- Static rule so `hyprctl reload` doesn't reset it to the catch-all
-- rule above (preferred/auto/auto -> scale 2, position next to DP).
hl.monitor({
    output   = "HEADLESS-1",
    mode     = "1920x1080@60.00",
    position = "9999x0",
    scale    = 1,
})

--------------------------------
---- WORKSPACE -> MONITOR ------
--------------------------------

-- Workspace 1-8 sempre su DP-1, 9-10 su HDMI-A-1.
-- Se c'e' solo DP-1, Hyprland apre 9 e 10 sul monitor disponibile
-- (DP-1), quindi in pratica tutti i workspace stanno su DP-1.
-- Quando HDMI-A-1 viene scollegato, Hyprland sposta da solo i suoi
-- workspace su DP-1.
local MAIN_MONITOR   = "desc:ASUSTek COMPUTER INC XG27UCS SBLMTF105743"
local SECOND_MONITOR = "desc:BNQ BenQ EX2780Q 68M01740019"

for i = 1, 8 do
    hl.workspace_rule({
        workspace = tostring(i),
        monitor   = MAIN_MONITOR,
        default   = (i == 1),
    })
end

for i = 9, 10 do
    hl.workspace_rule({
        workspace = tostring(i),
        monitor   = SECOND_MONITOR,
        default   = (i == 9),
    })
end

-- Quando HDMI-A-1 viene ricollegato, riporta 9 e 10 su di esso
-- (la regola vale solo per i workspace creati dopo, quelli gia'
-- esistenti restano su DP-1 senza questo spostamento esplicito).
hl.on("monitor.added", function(monitor)
    if not monitor or "desc:" .. (monitor.description or "") ~= SECOND_MONITOR then
        return
    end
    for i = 9, 10 do
        if hl.get_workspace(i) then
            hl.dispatch(hl.dsp.workspace.move({ workspace = i, monitor = SECOND_MONITOR }))
        end
    end
end)
