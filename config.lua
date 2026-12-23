-- English standalone raycast tester. Changes apply on resource restart.
NativeTarget = {
    Prefix = 'sn-native-target:',
    Locale = Locale,
    Labels = function() return LocaleTable('ui') end,
    Config = {
        Command = 'raycast',
        Permission = false, -- open for local testing, or set an ACE such as 'raycast.use'
        Highlight = true,     -- red in-world highlight on the current hit
        Distance = 150.0,     -- metres from the rendered camera
        Flags = -1,           -- all collision groups
        Options = 7,
        ResultFlag = false,   -- extra boolean expected by GetShapeTestResult on VI:MP
        Synchronous = true,   -- read immediately when supported
        IntervalMs = 25,      -- head projection while visible
        PanelMs = 100,        -- interval between probes
        TimeoutMs = 500,

        -- Use VI:MP keyboard names. Set an entry to false to unbind that key.
        -- Only toggle works while the panel is closed. NUI focus blocks all shortcuts.
        Keys = {
            toggle = 'F7',
            copy = 'PAGEUP',
            place = 'PAGEDOWN',
            clear = 'HOME',
            interact = 'DELETE', -- remove an object or toggle door access
            tintDown = 'COMMA',
            tintUp = 'PERIOD',
            tintReset = 'MINUS',
            scan = 'U',
            building = 'O',      -- lock, unlock, release a door override or test a window
            swing = 'P',         -- open or close an unlocked door
        },
        Tint = { Min = 0, Max = 7, Copy = true },
        BillboardRadius = 30.0,
        MaxPlacements = 24,
        DoorPassageMs = 10000, -- local collision override on the standard client, 0 to disable
        DoorCheckMs = 250,
        DoorMotionMs = 3000,
        HideRadius = 0.10,
        RemoveScriptProps = false, -- deleting another script's props cannot be undone
        HeadBones = { 21030, 31086 },
        HeadOffset = 0.50,
        Models = {
            -- [0x0123456789ABCDEF] = 'custom_prop',
        },
        -- Classify by name or 64-bit model key. Set false to exclude a false positive.
        Doors = {
            a_td_dcdoor_double_l = true,
            a_td_dcdoor_single_r = true,
            a_td_dcdoor_double_frame = false,
        },
        Windows = {
            -- [0x06648F13CD180775] = true, -- movement requires a working joint
            -- prop_am_window_washer_01a_slod = false,
        },
    }
}
