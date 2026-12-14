# Aztec Empire RP

Juego de roleplay en Roblox ambientado en Tenochtitlan, capital del Imperio Azteca.

Este repositorio guarda el **código** del juego. El **mapa** (Terrain, edificios, modelos) vive en Roblox Studio y no se toca desde aquí.

## Estructura

| Carpeta en el repo | Dónde aparece en Studio | Para qué sirve |
|---|---|---|
| `src/server` | `ServerScriptService > Server` | Lógica del servidor (roles, economía, leyes) |
| `src/client` | `StarterPlayer > StarterPlayerScripts > Client` | Interfaz y controles del jugador |
| `src/shared` | `ReplicatedStorage > Shared` | Módulos que usan servidor y cliente |

- Archivos `*.server.luau` = Script (servidor)
- Archivos `*.client.luau` = LocalScript (cliente)
- Archivos `*.luau` = ModuleScript

`default.project.json` le dice a Rojo dónde va cada carpeta.

## Cómo conectar Rojo a Roblox Studio

### 1. Instalar (una sola vez)

1. Instala **Visual Studio Code**: https://code.visualstudio.com
2. En VS Code, abre Extensiones (`Ctrl+Shift+X`), busca **Rojo** (de *evaera*) e instálala.
3. Descarga este repositorio: en GitHub, botón verde **Code > Download ZIP** (o `git clone` si usas Git) y descomprímelo.
4. En VS Code: **File > Open Folder** y elige la carpeta `aztec-empire-rp`.
5. Pulsa el botón **Rojo** en la barra de abajo (o `Ctrl+Shift+P` → "Rojo: Open menu").
   - Si pide instalar Rojo, acepta.
   - Pulsa **Install Roblox Studio plugin**.

> Alternativa sin VS Code: instala [Rokit](https://github.com/rojo-rbx/rokit), ejecuta `rokit install` dentro de la carpeta y luego `rojo plugin install`.

### 2. Conectar (cada vez que trabajes)

1. En VS Code, menú Rojo → pulsa `default.project.json` para iniciar el servidor (o en terminal: `rojo serve`).
2. Abre tu lugar en Roblox Studio (el que ya tiene el mapa).
3. Pestaña **Plugins** → **Rojo** → **Connect**.
4. Listo: lo que guardes en VS Code aparece al instante en Studio.

### Importante

- Edita los scripts en **VS Code**, no en Studio: Rojo sobrescribe en Studio lo que viene del repo.
- Rojo solo maneja las carpetas `Server`, `Client` y `Shared`. El Terrain y todo lo de `Workspace` quedan intactos.
- Guarda tu lugar en Studio como siempre (**File > Publish to Roblox**).
- No uses `rojo build` sobre tu lugar: crearía un archivo nuevo sin tu mapa.

## Cómo está organizado el código

```
src/shared/            ReplicatedStorage > Shared
  Config/              números del juego (roles, economía, necesidades, mundo, reloj, clima)
  Clock.luau           hora del mundo (5-22 h en 15 min, 22-5 h en 5 min), igual para todos
  Calendar.luau        nombres aztecas del día y del año ("4 Ehécatl · Año 2 Ácatl")
  Remotes.luau         lista única de RemoteEvents
  GameState.luau       estado global (salario, tributo, precios, emperador)
  PlayerState.luau     estado de cada jugador (atributos: cacao, edad, necesidades)
  Tags.luau            etiquetas que se ponen a las piezas del mapa
  Strings.luau         textos visibles por clave (para traducir después)
  Util/Signal.luau
src/server/            ServerScriptService > Server
  init.server.luau     carga los servicios (Init de todos, luego Start)
  Services/            un ModuleScript por sistema:
                         DataService (cacao y sabiduría guardados), TimeService (reloj y años),
                         WeatherService (clima), LifeService (edad, necesidades, enfermedad),
                         EconomyService (salario, tributo, inflación), DevService y DevWorldService (pruebas)
  Packages/            ProfileStore (guardado de datos, de loleris)
  Util/Net.luau        escuchar RemoteEvents con límite de frecuencia
src/client/            StarterPlayer > StarterPlayerScripts > Client
  init.client.luau     carga los controladores
  Controllers/         un ModuleScript por pantalla o control (HudController, SkyController
                         para la luz del día y el clima, WeatherController para lluvia y temblores, ...)
  UI/Theme.luau        colores y letra de todas las interfaces
  UI/Kit.luau          piezas de interfaz (panel de piedra, grecas, barras)
  UI/PlayerPanel.luau  panel del jugador (con la imagen de Max o dibujado)
  UI/Assets.luau       IDs de las imágenes subidas a Roblox
assets/ui/             imágenes originales de la interfaz (se suben a Roblox a mano)
```

Reglas:

- El servidor manda. El cliente solo pide cosas por RemoteEvent; nunca envía cantidades de cacao, daño ni rangos.
- Todo cambio de cacao pasa por `DataService` (`AddCacao`, `SpendCacao`, `TransferCacao`).
- Nada de texto escrito en el código: va en `Strings.luau` con una clave.
- El mapa se encuentra por etiquetas (`Tags.luau`), no por nombres.

### Datos guardados: el cacao y lo comprado con Robux nunca se pierden

Lo demás (inventario, necesidades, rol) se pierde al morir o salir, a propósito.
Para que una actualización nunca borre cacao ni compras:

1. **Nunca** cambiar `Config.Data.StoreName` (`PlayerData_v1`) ni la clave `Player_<UserId>`. Cambiarlas deja a todos en cero.
2. **Nunca** borrar ni renombrar un campo del `TEMPLATE` de `DataService` (el servidor se niega a arrancar si falta uno protegido). Agregar campos nuevos sí se puede.
3. Si algo guardado debe cambiar de forma, se agrega un paso en `src/server/Util/DataMigrations.luau` y se sube `TEMPLATE.Version`.
4. Las compras con Robux pasan solo por `PurchaseService` (único `ProcessReceipt`). Los Id van en `Config/Monetization.luau`; un producto que ya no se vende se marca `Retired = true`, no se borra, y su nombre nunca cambia.
5. Los gamepasses no se guardan: Roblox dice quién los tiene (`PurchaseService.HasPass`). El perfil solo guarda un respaldo por si Roblox no contesta.
6. Antes de publicar cambios a esos archivos, correr `tools/pruebas-datos/` (ver su README).
7. Al publicar, usar **Migrar a la última actualización** (no "Cerrar todos los servidores" a la fuerza): ProfileStore guarda a todos al cerrar cada servidor.

## Cómo probar en Studio

1. Conecta Rojo (arriba) y pulsa **Prueba > Jugar**.
2. En la ventana **Salida** deben salir: `Servidor listo con 2 servicios: DataService, DevService` y `Cliente listo con 2 controladores`.
3. En el chat escribe `/cacao 100`: el cacao del leaderboard sube a 100. `/cacao -30` lo baja a 70. `/estado` imprime el estado.
4. Aparece el HUD: barras del imperio arriba al centro, cacao arriba a la derecha y el panel del jugador abajo a la izquierda. Para moverlo a mano: `/set Hunger 20`, `/set Age 40`, `/vida 40`, `/rol Noble`, `/aviso`, `/dioses 40`, `/reputacion 40`.
5. Reloj, clima y vida: `/hora 18`, `/fecha`, `/año` (todos cumplen un año), `/clima Lluvia` (o Tormenta, Neblina, Granizo, Nieve, Tolvanera, Sequia, Inundacion, Eclipse, Terremoto), `/temblor`, `/enfermar`, `/curar`, `/salario 5`, `/tributo 20`, `/pagar`. Las barras bajan solas; comer, beber, lavarse y dormir en los muebles del lugar las rellenan.
6. Para que el cacao se guarde entre pruebas, activa **Archivo > Configuración del juego > Seguridad > Permitir acceso de Studio a los servicios de API**. Sin eso, ProfileStore avisa que no guarda y todo empieza en 0. Studio usa una tienda de datos aparte de la del juego publicado.

## Herramientas (`tools/`)

Rojo no sincroniza esta carpeta; nada de aquí entra al juego por sí solo.

- `tools/pruebas-datos/`: pruebas sin Studio del guardado de cacao y de las compras con Robux.
- `tools/terrain/`: generador del terreno de Tenochtitlan (heightmap y colormap a un ModuleScript que se corre una vez desde la barra de comandos de Studio). Sirve para rehacer o ajustar el terreno; los pasos están en su README.

Los edificios, casas y árboles se modelan en Blender y se acomodan a mano en el lugar de Studio (`MALLAS.rbxl`), no se generan por código.

## Diseño del juego

El documento maestro con todas las mecánicas está en Claude (enlace privado del proyecto).
