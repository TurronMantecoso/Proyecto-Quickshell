import QtQuick
import Quickshell.Services.UPower

StatusIcon {
    id: battery

    property var dispositivos: UPower.devices.values

    property var bateria: dispositivos.find(
        d => d.isLaptopBattery && d.ready
    ) ?? null

    property bool tieneBateria: dispositivos.some(
        d => d.isLaptopBattery && d.ready
    )

    property var estado: bateria?.state ?? null

    property real porcentaje: bateria?.percentage != null
        ? bateria.percentage * 100
        : 0

    property bool cargando: bateria?.state === UPowerDeviceState.Charging

    icono: cargando
        ? "battery-charging.svg"
        : porcentaje <= 33
            ? "battery-low.svg"
            : porcentaje <= 90
                ? "battery-medium.svg"
                : "battery-full.svg"

    visible: tieneBateria
}
