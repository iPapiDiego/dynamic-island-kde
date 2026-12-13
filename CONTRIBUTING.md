# Cómo contribuir

¡Gracias por ayudar con la isla! Reportes de errores, ideas y *pull requests* son bienvenidos.

Al participar aceptas seguir el [Código de conducta](CODE_OF_CONDUCT.md).

## Reportar un error

Abre un *issue* con:

- qué hiciste, qué esperabas que pasara y qué pasó en realidad
- tus versiones de Plasma, Qt y distribución (las ves en *Configuración del sistema → Acerca de este sistema*, o con `kinfo`)
- si es un problema de música o letras, qué reproductor usas (Spotify, un navegador, mpv…), porque cada uno informa las canciones de forma distinta
- una captura o un video corto si es algo que se ve

## Pedir una función o adaptación

¿Te gustaría que la isla hiciera algo distinto? Abre un *issue* contando qué necesitas y para qué. Así se puede ir adaptando a lo que cada uno usa.

## Antes de empezar un cambio

Para algo más grande que un arreglo pequeño, abre primero un *issue* y cuenta qué piensas hacer. Así evitas trabajar en algo que choque con otro cambio en curso.

## Compilar y probar

Los paquetes y pasos de instalación están en el [README](README.md#instalación-fedora). En resumen:

```sh
cmake -S . -B build -G Ninja
cmake --build build
./build/dynamic-island
cd build && ctest
```

Cierra la isla que usas normalmente (`pkill -x dynamic-island`) antes de abrir una desde la carpeta del código, o tendrás dos islas dibujadas una encima de otra.

Las pruebas de la interfaz están en `tests/`. Para correr solo un archivo mientras trabajas en él:

```sh
QT_QPA_PLATFORM=offscreen /usr/lib64/qt6/bin/qmltestrunner -input tests/tst_island.qml -import build
```

(`/usr/lib64/qt6/bin` en Fedora, `/usr/lib/qt6/bin` en Arch; otras distribuciones pueden usar otra carpeta.)

Todas las pruebas deben pasar antes de unir un *pull request*. Un cambio en cómo se comporta algo debería venir con una prueba que falle sin ese cambio.

## Textos y traducción

Los textos de la interfaz se escriben en inglés dentro de `qsTr("...")` y la traducción al español está en `i18n/dynamic-island_es.ts`. Si agregas o cambias un texto:

```sh
cmake --build build --target update_translations
```

y completa la traducción en el `.ts` (busca las entradas `type="unfinished"`). Hay una prueba que falla si queda algún texto sin traducir.

## Dónde está cada cosa

- `qml/`: la interfaz. `Island.qml` es la isla y el panel; `Main.qml` conecta las fuentes de datos con ella.
- `qml/logic.js`: funciones sin interfaz (cálculos de tamaño, lectura de datos, tiempos). Pon la lógica aquí cuando puedas: es lo más fácil de probar, en `tests/tst_logic.qml`.
- `qml/Spring.qml`: el resorte de las animaciones de tamaño, sincronizado con cada fotograma.
- `menu/`: el menú de inicio. Usa los ajustes de aspecto de la isla (`IslaStyle.qml` los lee y nunca los escribe); `logic.js` y `Spring.qml` los copia CMake, `menu/effects/` es su módulo C++ (desenfoque y ventana del cierre) y `menu/kwin-effect/` un efecto de KWin mínimo que el módulo carga para que KWin no le ponga sus fundidos.
- `src/`: pequeñas ayudas en C++ para lo que QML no puede hacer (D-Bus, archivos, la región de la ventana). Cada una es un tipo de QML; los archivos nuevos se agregan a `qt_add_qml_module` en `CMakeLists.txt`.
- El módulo privado de MPRIS de Plasma solo se usa en `qml/MprisPlayers.qml`. Mantenlo así, para que si una actualización de Plasma lo cambia se rompa un solo archivo y no muchos.

## Ten en cuenta

- **Privacidad.** Todo lo que envíe datos fuera del computador debe enviar lo mínimo posible, tener un interruptor en Ajustes y estar descrito en la sección de Ajustes del README: qué se envía, a quién y cómo desactivarlo.
- **Ligera.** La isla corre todo el día. Los adornos (barras de nivel, animaciones en reposo) no deben redibujarla cuando nada cambia. Si tu cambio anima algo, revisa el uso de CPU antes y después (`top -p $(pgrep -x dynamic-island)`), y que se vea fluido en monitores de más de 60 Hz.
- **Comentarios simples.** Los comentarios explican por qué se hace algo, con palabras sencillas. Sigue el estilo del código que rodea tu cambio.

## Commits y pull requests

Los mensajes de commit empiezan con un tipo en minúsculas y dicen qué cambia para quien usa la isla:

```
fix: el reloj de la canción no vuelve a 0:00 al reabrir la isla
feat: tamaño de la hora y del clima ajustables por separado
```

Tipos: `feat`, `fix`, `perf`, `refactor`, `test`, `docs`, `build`, `chore`.

Un tema por *pull request*. En la descripción cuenta:

- **Qué** cambia, tal como lo vería quien usa la isla
- **Por qué** hace falta
- **Pruebas:** cómo lo comprobaste, qué pruebas agregaste y capturas si es algo visual

## Licencia

Al contribuir aceptas que tu trabajo se publique bajo la [licencia MIT](LICENSE), igual que el resto del proyecto.
