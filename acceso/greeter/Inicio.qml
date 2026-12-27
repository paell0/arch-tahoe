import QtQuick
Acceso {
    id: i
    siempre: true
    fondo: acceso.fondo
    usuario: acceso.nombre
    foto: acceso.foto
    bateria: acceso.bateria
    cargando: acceso.cargando
    teclado: "ES"
    ordenes: [{ id: "reposo", texto: "Reposo" }, { id: "reiniciar", texto: "Reiniciar" }, { id: "apagar", texto: "Apagar" }]
    onEnviar: clave => { ocupado = true; acceso.entrar(clave) }
    onOrden: id => { borrar(); acceso.energia(id) }
    // Salida de emergencia: F12 vuelve a la pantalla de KDE
    Shortcut { sequence: "F12"; onActivated: acceso.usarKde() }
    Connections {
        target: acceso
        function onFallo() { i.fallo("Contraseña incorrecta") }
        function onMensaje(t) { i.aviso = t }
        function onDentro() { i.borrar() }
    }
}
