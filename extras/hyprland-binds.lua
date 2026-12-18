-- >>> quickshell-config >>>
-- Configuración y atajos de Quickshell (gestionado por scripts/install.sh)
hl.env("QT_QPA_PLATFORMTHEME", "gtk3")

hl.on("hyprland.start", function()
    hl.exec_cmd("$HOME/.config/quickshell/scripts/brightness-step restore")
end)

local mainMod = "SUPER"

hl.bind(mainMod .. " + R", hl.dsp.exec_cmd("qs ipc call launcher toggle"))
hl.bind(mainMod .. " + SHIFT + V", hl.dsp.exec_cmd("qs ipc call clipboard toggle"))
hl.bind(mainMod .. " + A", hl.dsp.exec_cmd("qs ipc call quicksettings toggle"))

hl.bind("Print", hl.dsp.exec_cmd("$HOME/.config/quickshell/scripts/screenshot region"))
hl.bind(mainMod .. " + Print", hl.dsp.exec_cmd("$HOME/.config/quickshell/scripts/screenshot full"))
hl.bind(mainMod .. " + SHIFT + Print", hl.dsp.exec_cmd("$HOME/.config/quickshell/scripts/screenshot window"))
-- <<< quickshell-config <<<
