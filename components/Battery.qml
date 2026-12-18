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

    property string estadoTexto: {
        switch (estado) {
            case UPowerDeviceState.Charging:
                return "CARGANDO"
            case UPowerDeviceState.Discharging:
                return "DESCARGANDO"
            case UPowerDeviceState.FullyCharged:
                return "CARGA COMPLETA"
            case UPowerDeviceState.PendingCharge:
                return "CARGANDO"
            case UPowerDeviceState.PendingDischarge:
                return "DESCARGANDO"
            case UPowerDeviceState.Empty:
                return "VACÍA"
            default:
                return ""
        }
    }

    icono: !tieneBateria
        ? "brightness.svg"
        : cargando
            ? "battery-charging.svg"
            : porcentaje <= 20
                ? "battery-exclamation-point.svg"
                : porcentaje <= 33
                    ? "battery-low.svg"
                    : porcentaje <= 90
                        ? "battery-medium.svg"
                        : "battery-full.svg"

    tooltip: !tieneBateria
        ? "BRILLO Y ENERGÍA"
        : "BATERÍA " + Math.round(porcentaje) + "%"
            + (estadoTexto.length > 0 ? " · " + estadoTexto : "")

    visible: true
}
