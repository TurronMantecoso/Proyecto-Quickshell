-- >>> quickshell-config >>>
-- Configuración y atajos de Quickshell (gestionado por scripts/install.sh)
hl.on("hyprland.start", function()
    hl.exec_cmd("pidof hypridle >/dev/null 2>&1 || hypridle")
    hl.exec_cmd("command -v waypaper >/dev/null 2>&1 && sleep 2 && $HOME/.config/quickshell/scripts/wallpaper-restore")
end)

local mainMod = "SUPER"

hl.bind(mainMod .. " + L", hl.dsp.exec_cmd("$HOME/.config/quickshell/scripts/lock-session"))
hl.bind(mainMod .. " + R", hl.dsp.exec_cmd("qs ipc call launcher toggle"))
hl.bind(mainMod .. " + SHIFT + V", hl.dsp.exec_cmd("qs ipc call clipboard toggle"))
hl.bind(mainMod .. " + A", hl.dsp.exec_cmd("qs ipc call quicksettings toggle"))
hl.bind(mainMod .. " + W", hl.dsp.exec_cmd("qs ipc call wallpaper toggle"))

hl.bind("Print", hl.dsp.exec_cmd("$HOME/.config/quickshell/scripts/screenshot region"))
hl.bind(mainMod .. " + Print", hl.dsp.exec_cmd("$HOME/.config/quickshell/scripts/screenshot full"))
hl.bind(mainMod .. " + SHIFT + Print", hl.dsp.exec_cmd("$HOME/.config/quickshell/scripts/screenshot window"))
-- <<< quickshell-config <<<
