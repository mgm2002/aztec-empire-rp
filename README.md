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

## Diseño del juego

El documento maestro con todas las mecánicas está en Claude (enlace privado del proyecto).
