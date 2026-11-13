// ~/.config/quickshell/services/NotificationService.qml
// =============================================================================
// SERVICIO CENTRAL DE NOTIFICACIONES (NotificationService.qml)
// =============================================================================
// CÓMO FUNCIONA (FLUJO COMPLETO):
//   1. Este Singleton escucha todas las notificaciones de Linux (D-Bus
//      `org.freedesktop.Notifications`) usando `NotificationServer`.
//   2. Cuando llega una notificación, la guarda en `historyList` y suma +1
//      a `unreadCount`.
//   3. Emite `newNotificationArrived(entry)` -> lo escucha `NotificationDropToast.qml`
//      para dibujar la gota desde el borde inferior hasta el reloj.
//   4. Al chocar en el reloj, `NotificationDropToast.qml` llama a
//      `clockDropletLanded()` -> lo escucha `TimeDateModule.qml` para hacer
//      el destello de agua y mostrar el contador `💧 N`.
//   5. Al hacer clic en la hora, `Bar.qml` abre `NotificationMenu.qml` que lee
//      `NotificationService.historyList`.
// =============================================================================
// DÓNDE CAMBIAR COSAS:
//   * Límite de notificaciones guardadas -> SOLO CAMBIA AQUÍ (`maxHistory`).
//   * Agregar un nuevo atributo de la notificación (ej. `urgency`, `actions`):
//       1) Agrégalo aquí dentro de `var entry = { ... }` (en `onNotification`).
//       2) Luego úsalo en `bar/modules/NotificationDropToast.qml` (tarjeta flotante)
//          y/o en `bar/modules/NotificationMenu.qml` (lista del historial).
//   * Tiempos de animación de la gota / tarjeta -> Cambia en `NotificationDropToast.qml`.
//   * Tamaño o colores del historial al hacer clic -> Cambia en `NotificationMenu.qml`.
// =============================================================================

pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

Singleton {
    id: root

    property int maxHistory: 30
    property int unreadCount: 0
    property var historyList: []

    // Señal emitida cuando llega una nueva notificación para animar la gota de agua
    signal newNotificationArrived(var entry)
    // Señal emitida cuando la gota cae en el reloj central
    signal clockDropletLanded()

    NotificationServer {
        id: server
        keepOnReload: true
        bodySupported: true
        bodyMarkupSupported: false
        actionsSupported: true
        imageSupported: true

        onNotification: notification => {
            if (!notification) return;
            notification.tracked = true;

            var now = new Date();
            var hh = String(now.getHours()).padStart(2, "0");
            var mm = String(now.getMinutes()).padStart(2, "0");

            var entry = {
                uid: Date.now() + "_" + Math.floor(Math.random() * 10000),
                appName: notification.appName || "Sistema",
                summary: notification.summary || "Notificación",
                body: notification.body || "",
                appIcon: notification.appIcon || "",
                image: notification.image || "",
                timeText: hh + ":" + mm,
                notifObj: notification
            };

            var next = [entry].concat(root.historyList);
            if (next.length > root.maxHistory) {
                next = next.slice(0, root.maxHistory);
            }
            root.historyList = next;
            root.unreadCount = root.unreadCount + 1;
            root.newNotificationArrived(entry);
        }
    }

    function markAllRead() {
        root.unreadCount = 0;
    }

    function dismissItem(uid) {
        var next = [];
        for (var i = 0; i < root.historyList.length; i++) {
            var item = root.historyList[i];
            if (item.uid === uid) {
                if (item.notifObj) {
                    try { item.notifObj.dismiss(); } catch (e) {}
                }
            } else {
                next.push(item);
            }
        }
        root.historyList = next;
        if (root.unreadCount > next.length) {
            root.unreadCount = next.length;
        }
    }

    function clearAll() {
        for (var i = 0; i < root.historyList.length; i++) {
            var item = root.historyList[i];
            if (item.notifObj) {
                try { item.notifObj.dismiss(); } catch (e) {}
            }
        }
        root.historyList = [];
        root.unreadCount = 0;
    }
}
