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

    property var dispositivoActivo: dispositivos.find(d => d.connected) ?? null

    property string nombreRed: {
        if (ethernetConectado) {
            var eth = dispositivos.find(
                d => d.type === DeviceType.Wired && d.connected
            )
            return eth && eth.name ? "Ethernet · " + eth.name : "Ethernet"
        }

        if (wifiConectado) {
            var wifi = dispositivos.find(
                d => d.type === DeviceType.Wifi && d.connected
            )
            var redes = wifi?.networks?.values ?? []
            var activa = redes.find(n => n.connected)
            return activa && activa.name ? activa.name : "WiFi"
        }

        return "Sin conexión"
    }

    property string direccion: dispositivoActivo?.address ?? ""

    // Icono según el tipo de conexión
    icono: ethernetConectado
        ? "ethernet-port.svg"
        : wifiConectado
            ? "wifi.svg"
            : "wifi-off.svg"

    tooltip: "RED · " + nombreRed.toUpperCase()
        + (direccion.length > 0 ? " · " + direccion : "")
}
