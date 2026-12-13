# CLAUDE.md

Guía para agentes que trabajan en este repo (isla dinámica para KDE Plasma 6 en Wayland).

## Usar siempre codebase-memory

Este repo está indexado en el grafo de codebase-memory como **`home-diego-Proyectos-dynamic-island`**. Úsalo **siempre** antes que grep para entender el código:

1. Al empezar: `list_projects` / `index_status`. Si el índice es anterior a tus cambios o a los últimos commits, `index_repository(repo_path="/home/diego/Proyectos/dynamic-island")`.
2. Buscar: `search_graph(name_pattern=...)`. Relaciones: `trace_path(direction="both")`. Código exacto: `get_code_snippet`.
3. Antes de afirmar algo sobre un archivo: `check_index_coverage` con esos archivos. Si sale `partial`, `metadata_changed` o similar, lee el código fuente directamente. `i18n/dynamic-island_es.ts` no se parsea: léelo siempre directo.
4. Para revisar cambios: `detect_changes`, y después `trace_path` de lo modificado.
5. Tras cambios grandes, reindexa.
6. Al delegar trabajo a otro agente, pásale los hallazgos del grafo (símbolos, rutas, cobertura).

grep y read siguen siendo válidos para textos literales, configuración y los huecos de cobertura.

## Compilar y probar

```sh
cmake --build build                                    # compilar
cd build && QT_QPA_PLATFORM=offscreen ctest -j4        # todos los tests, deben quedar en verde
cmake --install build                                  # instala en ~/.local/bin
pkill -x dynamic-island; setsid ~/.local/bin/dynamic-island &   # reiniciar la isla instalada
```

Un archivo de tests suelto:
`QT_QPA_PLATFORM=offscreen /usr/lib64/qt6/bin/qmltestrunner -input tests/tst_island.qml -import build`

## Un solo ecosistema (obligatorio)

Regla del usuario: **todo lo que se cree o cambie tiene que ser igual a la isla dinámica** (temas, colores, efectos, animaciones, ajustes y rendimiento), como un solo producto. Vale para la isla, el Menú Isla (`menu/`) y cualquier pieza nueva. Si algo no puede igualarse, avisar al usuario antes de entregar, no después.

- **Una sola configuración:** `~/.config/dynamic-island.conf`. Nada de ajustes de aspecto propios: cada pieza lee de ahí `theme`, `color`, `accent`, `opacity` y `translucent` (desenfoque), al abrirse, y **nunca escribe** en él (solo la ventana de ajustes de la isla). Una opción nueva va en *Ajustes de la isla*, traducida.
- **Colores y medidas:** las fórmulas de `qml/logic.js` (`themeColors`, `islandOpacity`, `panelRadius`, `pillGap`). CMake copia el archivo; no duplicar fórmulas ni fijar colores a mano.
- **Formas:** redondeadas como la isla. El Menú Isla tiene siempre las cuatro esquinas redondeadas, aunque la isla esté en muesca (lo pidió el usuario).
- **Efectos:** el desenfoque sigue exactamente la forma, sin filos ni sombras ajenas.
- **Animaciones:** el mismo resorte (`qml/Spring.qml`) y el mismo fundido del contenido. **Abrir y cerrar se sienten igual que en la isla**, se cierre como se cierre.
- **Letra e idioma:** tamaños relativos a `Kirigami.Theme` y todo en español.
- **Comportamiento:** respetar *No molestar* y la pantalla completa como la isla.
- **Rendimiento:** la sección siguiente es parte de esta regla.
- **Antes de entregar:** cambiar color, opacidad y tema en los ajustes de la isla y ver que se aplica en todas las piezas; probar abrir y cerrar; entregar las medidas; tests en verde.

## Rendimiento (obligatorio)

Regla del usuario: **mantener siempre un buen rendimiento**. Vale para la isla y para el Menú Isla (`menu/`), que no puede rendir peor que la isla. Un cambio que no la cumpla no se une a `main`.

- **En reposo** (isla quieta, menú cerrado): ~0 % de CPU y ningún fotograma dibujado. Referencia de la isla: ~0,1 %. El menú vive dentro de `plasmashell`: comparar con el Kickoff original en las mismas condiciones.
- **Al animar:** un fotograma por refresco, sin saltos, también a 240 Hz (menos de ~4 ms). Se mide con `QT_LOGGING_RULES=qt.scenegraph.time.renderloop=true`.
- **Memoria:** lo que se carga al abrir se libera al cerrar; medir `VmRSS` antes, abierto y después.
- **Al abrir:** nada que bloquee la interfaz en mitad de una animación (cargar antes de empezar a moverse).
- **Desenfoque y sombras:** no recalcular ni reenviar la región si la forma no cambió.
- Todo cambio visual o de animación se entrega **con sus medidas** (antes y después).

## Convenciones

- **Textos:** en inglés dentro de `qsTr()`, con la traducción al español en `i18n/dynamic-island_es.ts` (`cmake --build build --target update_translations` y completar los `type="unfinished"`). El test `translations_complete` falla si falta alguna.
- **Tamaños de letra** relativos al sistema: `Math.round(N * Kirigami.Theme.defaultFont.pointSize / 10)`.
- **Animaciones de tamaño:** usar `qml/Spring.qml` (sincronizado con cada fotograma). **No usar `SpringAnimation`**: Qt la limita a ~62 fps y da tirones en monitores de 144/240 Hz.
- **Ligera:** en reposo, ~0 % de CPU. Nada debe redibujar cuando no cambia nada. Lo pesado se carga con `Loader` solo cuando se abre. Medir antes y después: ticks de `/proc/<pid>/stat` durante 10 s.
- **APIs privadas de Plasma** (MPRIS, kicker, plasma-pa): cada una aislada en un solo archivo QML (por ejemplo `qml/MprisPlayers.qml`).
- **Lógica sin interfaz** en `qml/logic.js`, probada en `tests/tst_logic.qml`.
- **Tests:** todo cambio de comportamiento lleva un test. Todo en verde antes de cada commit.
- **Commits:** `tipo: qué cambia para quien usa la isla` (`feat`, `fix`, `perf`, `refactor`, `test`, `docs`, `build`, `chore`).
- **Ramas:** `main` es la estable; el trabajo nuevo va en ramas propias (por ejemplo `lanzador`) y se une a `main` con el OK del usuario.

## No tocar

- **El dock de Plasma:** debe mantener su ancho fijo. Cualquier cambio de tamaño en vivo lo rompe.
- **`LICENSE`:** se queda tal cual, con el crédito a Alnyz (MIT).
- Los datos del usuario en `~/.config/dynamic-island.conf` (URLs de calendario) nunca van a git ni a los logs.
