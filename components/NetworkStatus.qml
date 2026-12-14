import QtQuick
import Quickshell.Networking

StatusIcon {
    id: network

    // Dispositivos disponibles
    property var dispositivos: Networking.devices.values

    // Estado de las conexiones
    property bool wifiConectado: dispositivos.some(
        d => d.type === DeviceType.Wifi && d.connected
    )

    property bool ethernetConectado: dispositivos.some(
        d => d.type === DeviceType.Wired && d.connected
    )

    // Icono según el tipo de conexión
    icono: ethernetConectado
        ? "ethernet-port.svg"
        : wifiConectado
            ? "wifi.svg"
            : "wifi-off.svg"
}
