import QtQuick
import QtQuick.Layouts
import "shared"
import "ServidorLogica.js" as Logica

// El servidor en el cajón: el consumo del NUC arriba y, debajo, cada stack
// con sus contenedores y su salud, en vivo (api.stacks, que llega por los
// eventos). Solo se ve: reiniciar, parar o arrancar, los logs y el compose se
// hacen por SSH, y la máquina entera se mira en Glance (HOMELAB_GLANCE_URL).
//
// El consumo (/api/stats) solo se lee mientras esto se ve con el cajón
// abierto: api.verConsumo.
FocusScope {
    id: servidor

    required property var shell
    readonly property var api: servidor.shell.api

    // La línea de conexión de Contenido, si no está «conectado».
    property string lineaConexion: ""
    // Si hay a dónde mandar a «Ver en Glance» (Contenido lo sabe de api).
    property bool hayGlance: false

    readonly property var stacks: servidor.api ? servidor.api.stacks : []
    readonly property var consumo: servidor.api ? servidor.api.consumo : null
    readonly property bool mirando: servidor.visible && servidor.shell.abierto

    onMirandoChanged: if (servidor.api)
        servidor.api.verConsumo = servidor.mirando
    Component.onCompleted: if (servidor.api)
        servidor.api.verConsumo = servidor.mirando
    Component.onDestruction: if (servidor.api)
        servidor.api.verConsumo = false

    // Al volver se pone el foco en el sumidero, para que Escape llegue a Borde.
    onVisibleChanged: if (servidor.visible)
        Qt.callLater(() => sumidero.forceActiveFocus())

    Item {
        id: sumidero
        focus: true
    }

    component Etiqueta: Text {
        color: Theme.faint
        font.family: Theme.font
        font.pixelSize: 10
        font.letterSpacing: 1.2
    }

    // El color del punto de un contenedor (ServidorLogica.vista).
    function colorPunto(punto) {
        switch (punto) {
        case "ok":
            return Theme.ok;
        case "aviso":
            return Theme.warn;
        case "mal":
            return Theme.danger;
        default:
            return Theme.faint;
        }
    }

    // Un medidor del consumo: etiqueta, valor, una línea de más y la barra.
    component Medidor: ColumnLayout {
        id: medidor

        property string etiqueta: ""
        property string valor: ""
        property string sub: ""
        property real fraccion: 0
        property string nivel: Logica.nivelUso(medidor.fraccion)

        spacing: 3

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                Layout.fillWidth: true
                text: medidor.etiqueta
                color: Theme.muted
                font.family: Theme.font
                font.pixelSize: 10
                elide: Text.ElideRight
            }

            Text {
                text: medidor.valor
                color: medidor.nivel === "mal" ? Theme.danger : (medidor.nivel === "aviso" ? Theme.warn : Theme.strong)
                font.family: Theme.font
                font.pixelSize: 11
            }
        }

        Rectangle {
            id: pista

            Layout.fillWidth: true
            implicitHeight: 4
            radius: 2
            color: Theme.rule

            Rectangle {
                width: pista.width * Math.max(0, Math.min(1, medidor.fraccion))
                height: parent.height
                radius: 2
                color: medidor.nivel === "mal" ? Theme.danger : (medidor.nivel === "aviso" ? Theme.warn : Theme.text)

                Behavior on width {
                    NumberAnimation {
                        duration: 300
                        easing.type: Easing.OutCubic
                    }
                }
            }
        }

        Text {
            Layout.fillWidth: true
            visible: text !== ""
            text: medidor.sub
            color: Theme.faint
            font.family: Theme.font
            font.pixelSize: 9
            elide: Text.ElideRight
        }
    }

    // --- La interfaz ---

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            visible: servidor.lineaConexion !== ""
            spacing: 8

            Rectangle {
                implicitWidth: 6
                implicitHeight: 6
                radius: 3
                color: Theme.muted
            }

            Text {
                objectName: "lineaConexionServidor"
                Layout.fillWidth: true
                text: servidor.lineaConexion
                color: Theme.strong
                font.family: Theme.font
                font.pixelSize: 12
                wrapMode: Text.WordWrap
            }
        }

        Text {
            objectName: "errorDocker"
            Layout.fillWidth: true
            visible: servidor.api !== null && servidor.api.dockerError !== ""
            text: servidor.api ? "Sin datos nuevos de Docker: " + servidor.api.dockerError : ""
            color: Theme.warn
            font.family: Theme.font
            font.pixelSize: 11
            wrapMode: Text.WordWrap
        }

        Flickable {
            id: desplazable

            objectName: "desplazableServidor"
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: width
            contentHeight: columna.implicitHeight
            boundsBehavior: Flickable.StopAtBounds

            ColumnLayout {
                id: columna

                width: desplazable.width
                spacing: 14
                // Con la conexión caída, atenuado: no está al día.
                opacity: servidor.lineaConexion === "" ? 1 : 0.5

                // --- El consumo ---
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Etiqueta {
                        text: "CONSUMO"
                    }

                    Text {
                        objectName: "consumoEsperando"
                        visible: servidor.consumo === null
                        text: servidor.lineaConexion === "" ? "Midiendo…" : "Sin datos"
                        color: Theme.faint
                        font.family: Theme.font
                        font.pixelSize: 11
                    }

                    GridLayout {
                        objectName: "medidores"
                        Layout.fillWidth: true
                        visible: servidor.consumo !== null
                        columns: 2
                        columnSpacing: 14
                        rowSpacing: 8

                        Medidor {
                            objectName: "medidorCpu"
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            etiqueta: "CPU"
                            valor: servidor.consumo ? Logica.pct(servidor.consumo.host.cpu) : ""
                            fraccion: servidor.consumo ? servidor.consumo.host.cpu / 100 : 0
                            sub: servidor.consumo ? "carga " + servidor.consumo.host.carga.toFixed(2).replace(".", ",") : ""
                        }

                        Medidor {
                            objectName: "medidorRam"
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            readonly property var h: servidor.consumo ? servidor.consumo.host : null
                            etiqueta: "RAM"
                            valor: h ? Logica.bytes(h.memUsada) : ""
                            fraccion: h && h.memTotal ? h.memUsada / h.memTotal : 0
                            sub: h && h.memTotal ? Logica.pct(h.memUsada / h.memTotal * 100) + " de " + Logica.bytes(h.memTotal) : ""
                        }

                        Repeater {
                            model: servidor.consumo ? servidor.consumo.host.discos : []

                            delegate: Medidor {
                                required property var modelData

                                objectName: "medidorDisco"
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                etiqueta: modelData.ruta
                                valor: modelData.montado ? Logica.bytes(modelData.usado) : "sin montar"
                                fraccion: modelData.montado && modelData.total ? modelData.usado / modelData.total : 0
                                nivel: modelData.montado ? Logica.nivelUso(fraccion) : "aviso"
                                sub: modelData.montado ? (modelData.total ? Logica.pct(modelData.usado / modelData.total * 100) + " de " + Logica.bytes(modelData.total) : "") : "el disco no está montado"
                            }
                        }
                    }
                }

                Text {
                    objectName: "servidorSinDatos"
                    Layout.fillWidth: true
                    visible: servidor.stacks.length === 0
                    text: servidor.lineaConexion === "" ? "Esperando el estado de Docker…" : "Sin datos de Docker."
                    color: Theme.muted
                    font.family: Theme.font
                    font.pixelSize: 12
                }

                // --- Los stacks ---
                Repeater {
                    model: servidor.stacks

                    delegate: ColumnLayout {
                        id: bloque

                        required property var modelData
                        readonly property var st: bloque.modelData

                        objectName: "stack-" + bloque.st.nombre
                        Layout.fillWidth: true
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                text: bloque.st.nombre !== "" ? bloque.st.nombre : "sin stack"
                                color: Theme.strong
                                font.family: Theme.font
                                font.pixelSize: 12
                                font.italic: bloque.st.nombre === ""
                            }

                            Text {
                                text: Logica.enMarcha(bloque.st) + "/" + bloque.st.contenedores.length
                                color: Theme.muted
                                font.family: Theme.font
                                font.pixelSize: 10
                            }

                            Item {
                                Layout.fillWidth: true
                            }
                        }

                        Text {
                            visible: bloque.st.contenedores.length === 0
                            text: "Sin contenedores (el stack está bajado)."
                            color: Theme.faint
                            font.family: Theme.font
                            font.pixelSize: 11
                        }

                        Repeater {
                            model: bloque.st.contenedores

                            delegate: Rectangle {
                                id: tarjeta

                                required property var modelData
                                readonly property var c: tarjeta.modelData
                                readonly property var v: Logica.vista(tarjeta.c)
                                readonly property var uso: servidor.consumo ? servidor.consumo.contenedores[tarjeta.c.nombre] || null : null

                                objectName: "contenedor-" + tarjeta.c.nombre
                                Layout.fillWidth: true
                                implicitHeight: filas.implicitHeight + 16
                                radius: 10
                                color: Qt.rgba(1, 1, 1, 0.05)
                                border.width: 1
                                border.color: Theme.rule

                                ColumnLayout {
                                    id: filas

                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 8
                                    spacing: 4

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 7

                                        Rectangle {
                                            objectName: "puntoContenedor"
                                            implicitWidth: 7
                                            implicitHeight: 7
                                            radius: 3.5
                                            color: servidor.colorPunto(tarjeta.v.punto)
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            Layout.minimumWidth: 40
                                            text: tarjeta.c.servicio + (tarjeta.c.servicio !== tarjeta.c.nombre ? "  " + tarjeta.c.nombre : "")
                                            color: Theme.strong
                                            font.family: Theme.font
                                            font.pixelSize: 12
                                            elide: Text.ElideRight
                                        }
                                    }

                                    Text {
                                        objectName: "estadoContenedor"
                                        Layout.fillWidth: true
                                        text: tarjeta.v.texto + (tarjeta.uso ? "  ·  CPU " + Logica.pct(tarjeta.uso.cpu) + " · RAM " + Logica.bytes(tarjeta.uso.mem) : "")
                                        color: tarjeta.v.punto === "mal" ? Theme.danger : (tarjeta.v.punto === "aviso" ? Theme.warn : Theme.muted)
                                        font.family: Theme.font
                                        font.pixelSize: 10
                                        elide: Text.ElideRight
                                    }
                                }
                            }
                        }
                    }
                }

                // Lo demás de la máquina (logs, compose, rutas): en Glance.
                Item {
                    objectName: "verEnGlance"
                    Layout.fillWidth: true
                    visible: servidor.hayGlance
                    implicitHeight: textoGlance.implicitHeight + 6

                    Text {
                        id: textoGlance

                        y: 6
                        width: parent.width
                        text: "Ver en Glance"
                        color: sobreGlance.hovered ? Theme.text : Theme.faint
                        font.family: Theme.font
                        font.pixelSize: 10
                        font.underline: sobreGlance.hovered
                        wrapMode: Text.WordWrap
                    }

                    HoverHandler {
                        id: sobreGlance
                        cursorShape: Qt.PointingHandCursor
                    }

                    TapHandler {
                        gesturePolicy: TapHandler.ReleaseWithinBounds
                        onTapped: servidor.abrirGlance()
                    }
                }
            }
        }
    }

    signal abrirGlance
}
