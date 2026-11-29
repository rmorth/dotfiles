-- Laptop-specific overrides — sourced conditionally from hyprland.lua

hl.config({
    input = {
        touchpad = {
            natural_scroll  = true,
            tap_to_click    = true,
            drag_lock       = true,
            disable_while_typing = true,
        },
    },

    gestures = {
        workspace_swipe          = true,
        workspace_swipe_fingers  = 3,
        workspace_swipe_distance = 300,
        workspace_swipe_cancel_ratio = 0.3,
    },
})

-- Internal display (adjust output name and mode if needed)
hl.monitor({
    output   = "eDP-1",
    mode     = "preferred",
    position = "0x0",
    scale    = 1.5,
})

-- Backlight
hl.bind("SUPER + F5", hl.dsp.exec_cmd("brightnessctl set 5%-"))
hl.bind("SUPER + F6", hl.dsp.exec_cmd("brightnessctl set 5%+"))
hl.bind(", XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl set 5%-"))
hl.bind(", XF86MonBrightnessUp",   hl.dsp.exec_cmd("brightnessctl set 5%+"))

-- Lid switch: lock on close, dpms on when opened
hl.bindl(", switch:on:Lid Switch",  hl.dsp.exec_cmd("loginctl lock-session"))
hl.bindl(", switch:off:Lid Switch", hl.dsp.exec_cmd("hyprctl dispatch dpms on"))
