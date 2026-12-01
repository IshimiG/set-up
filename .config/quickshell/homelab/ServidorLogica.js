.pragma library
.import "TareasLogica.js" as Tareas

// Las reglas de ver el servidor en el cajón, sin nada de interfaz: qué dice
// cada contenedor según lo que informa Docker y cómo se escriben los bytes y
// los %. Solo se ve; las acciones de infraestructura se hacen por SSH.

function bytes(n) {
    if (!n)
        return "0";
    var u = ["B", "KiB", "MiB", "GiB", "TiB"];
    var i = 0;
    while (n >= 1024 && i < u.length - 1) {
        n /= 1024;
        i++;
    }
    return (n >= 10 || i === 0 ? n.toFixed(0) : n.toFixed(1)).replace(".", ",") + " " + u[i];
}

function pct(n) {
    return (n >= 10 ? n.toFixed(0) : n.toFixed(1)).replace(".", ",") + " %";
}

// El color de una barra de consumo: "mal" pasado el 90 %, "aviso" pasado el
// 75 %.
function nivelUso(frac) {
    return frac > 0.9 ? "mal" : frac > 0.75 ? "aviso" : "";
}

// Lo que enseña un contenedor: { punto ("ok", "aviso", "mal" o ""), texto }.
function vista(c) {
    var desde = Tareas.hace(c.desde);
    switch (c.estado) {
    case "running":
        if (c.salud === "starting")
            return {
                punto: "aviso",
                texto: "arrancando" + (desde ? " · " + desde : "")
            };
        if (c.salud === "unhealthy")
            return {
                punto: "mal",
                texto: "con fallos" + (desde ? " · arriba " + desde : "")
            };
        return {
            punto: "ok",
            texto: "arriba" + (desde ? " " + desde : "") + (c.salud === "healthy" ? " · sano" : "")
        };
    case "restarting":
        return {
            punto: "aviso",
            texto: "reiniciándose (" + c.reinicios + ")"
        };
    case "paused":
        return {
            punto: "aviso",
            texto: "en pausa"
        };
    case "created":
        return {
            punto: "",
            texto: "creado, sin arrancar"
        };
    case "dead":
        return {
            punto: "mal",
            texto: "muerto"
        };
    default:
        var parado = Tareas.hace(c.hasta);
        return {
            punto: "",
            texto: "parado" + (parado ? " " + parado : "") + (c.codigo ? " · código " + c.codigo : "")
        };
    }
}

function enMarcha(st) {
    return st.contenedores.filter(function (c) {
        return c.estado === "running";
    }).length;
}
