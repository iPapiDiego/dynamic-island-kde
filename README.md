# Dynamic Island para KDE Plasma

Una "isla dinámica" en la parte de arriba de la pantalla para **KDE Plasma 6 en Wayland**. Muestra lo que está sonando, reemplaza los avisos de volumen y las notificaciones de Plasma, y se abre en un panel con calendario, clima, temporizador y varias herramientas.

Demo de 16 segundos (del proyecto original, con datos de ejemplo):


https://github.com/user-attachments/assets/41d47ead-64d6-4dfa-99cd-7c2cd56dae01


> **Sobre esta versión.** Es una versión propia de [Alnyz/dynamic-island](https://github.com/Alnyz/dynamic-island) (licencia MIT), adaptada y probada en **Fedora con KDE Plasma 6.8 sobre Wayland**. Respecto al original:
>
> - Interfaz en **español** (sigue el idioma del sistema) y tamaños de letra que siguen los de Plasma.
> - Más ligera: ~0 % de CPU en reposo y menos memoria.
> - **Animación de apertura fluida**, con un resorte sincronizado a cada fotograma (se ve suave también en monitores de 144/240 Hz).
> - **Tamaño de la hora y del clima** ajustables por separado (Ajustes → En reposo).
> - Actualizaciones del sistema vía `dnf` y comprobación de internet de Fedora.
> - Sin horarios de oración ni alertas de sismos de Indonesia (BMKG).

## Requisitos

- **KDE Plasma 6 en Wayland.** Usa KWin y servicios de Plasma, así que **no funciona en X11 ni en otros escritorios** (GNOME, XFCE…). Para Plasma 5 con X11 existe la rama [`port/plasma5-x11`](https://github.com/Alnyz/dynamic-island/tree/port/plasma5-x11) del proyecto original.
- Probado en **Fedora** (Plasma 6.8, Qt 6.12). En otras distribuciones con Plasma 6 debería funcionar, pero los nombres de los paquetes cambian.
- Usa módulos internos de Plasma para la música y el volumen: una actualización grande de Plasma podría romper esas partes hasta que se ajusten.
- Las descargas del navegador solo aparecen si tienes instalada la extensión **Plasma Integration** en el navegador.

## Instalación (Fedora)

**1. Instala las dependencias:**

```sh
sudo dnf install git cmake ninja-build gcc-c++ \
    qt6-qtbase-devel qt6-qtdeclarative-devel qt6-qtshadertools-devel qt6-qttools-devel \
    layer-shell-qt-devel kf6-kirigami kf6-kcalendarcore-devel kf6-kguiaddons-devel kf6-kconfig-devel \
    kf6-kidletime-devel kf6-kglobalaccel-devel kf6-kwindowsystem-devel dbus-devel \
    plasma-pa wireplumber NetworkManager bluez spectacle
```

**2. Descarga y compila:**

```sh
git clone https://github.com/iPapiDiego/dynamic-island-kde.git
cd dynamic-island-kde
cmake -S . -B build -G Ninja -DCMAKE_INSTALL_PREFIX="$HOME/.local"
cmake --build build
```

**3. Instálalo** (queda en `~/.local/bin` y en el menú de aplicaciones, sin necesidad de `sudo`):

```sh
cmake --install build
```

**4. Ábrelo** desde el menú de aplicaciones (**Dynamic Island**) o con:

```sh
~/.local/bin/dynamic-island &
```

**5. Que arranque solo al iniciar sesión:** abre la isla → botón de engranaje (o clic derecho en la isla → Ajustes) → **General → Iniciar con la sesión**.

### Recomendado tras instalar

- La isla reemplaza el reloj del panel superior. Si quieres, quita el reloj de Plasma del panel: clic derecho en el reloj → *Eliminar*.
- Para usar **Meta+V** como historial del portapapeles, primero quítale ese atajo al portapapeles de Plasma en *Configuración del sistema → Atajos*.

### Menú Isla: el menú de inicio con el estilo de la isla (opcional)

`cmake --install build` ya lo deja instalado. Para usarlo:

1. Clic derecho en el icono del menú de inicio del panel → **Mostrar alternativas…**
2. Elige **Menú Isla**. Si no aparece, reinicia Plasma: `systemctl --user restart plasma-plasmashell`
3. Revisa tus favoritos: al ser un widget nuevo, puede que tengas que reordenarlos.

Para volver al menú de Plasma, repite los pasos y elige **Lanzador de aplicaciones**. Está hecho y probado sobre Plasma 6.8: una actualización de Plasma podría quitarle el desenfoque o la forma redondeada.

## Actualizar

Cuando haya cambios nuevos en el repo:

```sh
cd dynamic-island-kde
git pull
cmake --build build && cmake --install build
pkill -x dynamic-island; ~/.local/bin/dynamic-island &
systemctl --user restart plasma-plasmashell   # solo si usas Menú Isla
```

## Desinstalar

Si usas Menú Isla, vuelve antes al menú de Plasma (ver arriba).

```sh
cd dynamic-island-kde
xargs rm -f < build/install_manifest.txt
rm -f ~/.config/autostart/dynamic-island.desktop
```

Tus ajustes y datos quedan en `~/.config/dynamic-island.conf` y `~/.local/share/dynamic-island/`; bórralos también si no los quieres conservar.

## Cómo se usa

| Haz esto | Qué pasa |
|---|---|
| Clic en la isla, o **Meta+N** | Abre el panel |
| **Meta+N** otra vez, o **Esc** | Cierra el panel |
| Pasar el puntero por la isla | Muestra la canción y una barra para adelantar |
| Rueda del ratón sobre la isla | Cambia el volumen (o los minutos del temporizador) |
| Clic con la rueda | Reproduce o pausa |
| Deslizar en el touchpad | Cambia entre música y temporizador |
| Clic derecho | Menú rápido: silenciar notificaciones 1 h, temporizador de 5/10/25 min, ocultar la isla 1 h, Ajustes |
| **Meta+Shift+V** | Historial del portapapeles con el buscador listo |

Con el panel abierto por teclado: **1–9** o **Tab** cambian de pestaña, **Espacio** reproduce/pausa y **← →** adelantan o retroceden 5 s. Los atajos se cambian en *Configuración del sistema → Atajos → Dynamic Island*.

## Qué hace

### La isla

- **Música:** carátula, barras que se mueven con el sonido y letra sincronizada cuando la canción la tiene. Mientras suena, la isla sigue mostrando la hora y el clima.
- **Auriculares:** si se desconectan los auriculares o el Bluetooth, la música se pausa en vez de salir por los parlantes.
- **Temporizador** y **Pomodoro** (25 min de foco, 5 de descanso).
- **Descargas y copias** en curso, con porcentaje.
- **En reposo:** un vistazo a lo más útil (próximo evento, batería baja, siguiente tarea, hora, clima, actualizaciones pendientes) o una animación (aurora, ola, luciérnagas, gato pixelado o tu propio GIF/WebP).

### Avisos

Aparecen en la isla en lugar de las ventanas de Plasma:

- Volumen, brillo, Bloq Mayús y Bloq Num.
- Notificaciones, con los botones de la app (Marcar como leído, Aceptar…). Para responder escribiendo hay que abrir la app: con las notificaciones de la isla activadas, Plasma no muestra sus ventanas de aviso (se recuperan al desactivarlas o cerrar la isla).
- Descargas y copias terminadas o fallidas.
- Micrófono o cámara en uso, dispositivos Bluetooth, cargador conectado o desconectado.
- Caídas de internet, VPN (incluidos Tailscale y WireGuard), eventos del calendario 5 min antes (con botón para unirse a Meet/Zoom/Teams).
- Memoria al 90 %, procesador a 95 °C durante un minuto, disco al 90 %.

Sobre juegos o películas en pantalla completa no aparece ninguna notificación ni aviso automático, como en *No molestar*: las notificaciones esperan en el historial y la campana. El volumen y el brillo sí salen. Si se desactiva en *Ajustes → Avisos*, vuelven a aparecer las urgentes y los avisos que se elijan.

Para que Plasma no muestre sus propias ventanas, la isla apaga los avisos emergentes de cada app y servicio instalado, y los críticos y de baja prioridad durante *No molestar*. Al desactivar las notificaciones de la isla o cerrarla, todo vuelve como estaba.

### Pestañas del panel

- **Inicio:** música, calendario del mes, clima de las próximas horas, próximos eventos y temporizador.
- **Música:** carátula, letra sincronizada, aleatorio, repetir y volumen del reproductor.
- **Temporizador**, **Mezclador de sonido** (dispositivos y volumen por app) y **Notificaciones** guardadas de los últimos 7 días.
- **Tareas**, **Sistema** (CPU, temperatura, memoria, gráfica NVIDIA, disco, batería, red y las apps que más consumen).
- **Menú `⋯`:** historial del portapapeles, notas, estante de archivos, enlaces rápidos y selector de color.

### Botones rápidos

Batería, volumen, Wi-Fi, Bluetooth, no molestar, mantener la pantalla encendida, captura de pantalla y bloquear.

## Ajustes

Se abren con el engranaje del panel o con clic derecho en la isla → **Ajustes**. Incluyen:

- **Aspecto:** muesca pegada al borde o píldora flotante, colores, opacidad con desenfoque, tamaño del panel, altura y anchos de la isla.
- **En reposo:** qué mostrar y el **tamaño de la hora** y **del clima** (70–160 %).
- **Comportamiento, Avisos, Calendario, Tiempo, Botones rápidos, Enlaces rápidos y General** (inicio automático).

El menú de inicio «Menú Isla» (carpeta `menu/`) no tiene ajustes de aspecto propios: usa los de la isla (tema, color, acento, opacidad y desenfoque) y los aplica al volver a abrirlo. Su forma es siempre una caja flotante de esquinas redondeadas, aunque la isla esté en muesca.

Hay un buscador arriba a la izquierda: escribe, por ejemplo, "tamaño" y te lleva al ajuste.

### Calendario

- Los feriados vienen del calendario público de Google para tu país.
- Para tus propios eventos, pega la **dirección secreta en formato iCal** de tu calendario (Google Calendar → Configuración → tu calendario → Integrar el calendario). Se guarda solo en tu archivo de ajustes y nunca se muestra.

### Clima

El clima viene de [Open-Meteo](https://open-meteo.com) (gratis, sin cuenta). La ubicación se calcula por tu IP con geojs.io, lo que puede ubicarte en el centro de tu ciudad. Para más precisión, escribe tu ciudad o distrito en *Ajustes → Tiempo*.

### Letras y carátulas

- Las letras vienen de BetterLyrics, lrc.red, QQ Music y LRCLIB, y solo se piden mientras la letra está en pantalla.
- Si a una canción le falta la carátula, se busca en iTunes enviando solo artista y título. Ambas cosas se pueden desactivar en *Ajustes → Comportamiento*.

## Dónde se guardan las cosas

- Ajustes: `~/.config/dynamic-island.conf` (solo tú puedes leerlo)
- Portapapeles: `~/.local/share/dynamic-island/clipboard`
- Notas: `~/.local/share/dynamic-island/notes`
- Tareas: `~/.local/share/dynamic-island/todo.json`
- Notificaciones guardadas: `~/.local/share/dynamic-island/notifications.json`

## Para desarrollar

```sh
cmake --build build && ./build/dynamic-island     # probar sin instalar
cd build && ctest                                 # correr los tests
cmake --build build --target update_translations  # actualizar las traducciones tras cambiar textos
```

¿Ideas o algo que no funciona? Abre un *issue* en este repo.

## Créditos y licencia

Basado en [Dynamic Island for KDE Plasma](https://github.com/Alnyz/dynamic-island) de **Alnyz**. Licencia MIT: ver [LICENSE](LICENSE).

La carpeta `menu/` (el menú de inicio «Menú Isla») tiene otra licencia: es una copia del lanzador Kickoff de [plasma-desktop](https://invent.kde.org/plasma/plasma-desktop) v6.8.4, bajo GPL-2.0-or-later (algunos archivos, LGPL-2.0-or-later). Ver [menu/LICENSE](menu/LICENSE) y las cabeceras de cada archivo.
