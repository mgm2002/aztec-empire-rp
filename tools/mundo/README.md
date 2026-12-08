# tools/mundo — mejoras al mapa de MALLAS (no lo sincroniza Rojo)

El mapa vive en Studio, así que estos cambios se aplican una vez con la barra de comandos.

1. En Studio: clic derecho en **ServerStorage > Insertar desde archivo** y elige `MejorasMundo.rbxmx`.
2. Barra de comandos (botón Ejecutar), un paso a la vez:

```lua
local M = require(game.ServerStorage.MejorasMundo)
M.Agua()        -- agua turbia verde-café (valores en src/shared/Config/Lighting.luau > Water)
M.Luz()         -- sombras suaves, desenfoque lejano leve
M.Fuegos()      -- llamas de partículas; quita el cono amarillo y el Fire de Roblox
M.Arboles()     -- quita árboles flotantes y acerca a la orilla los de la isla del recinto
M.Orilla()      -- orilla de la isla: piedra gris-café (Cobblestone) + lodo en la línea del agua
M.Antorchas()   -- antorchas de pared en las 14 casas (M.Antorchas({Letra="N"}) para probar una)
M.Fuegos()      -- otra vez, para darle llama de partículas a las antorchas nuevas
M.Casas()       -- CASA_A..CASA_N dentro de Workspace.Casas
```

Todo lo que se quita queda en `ServerStorage/_Respaldo_Mundo`, y cada paso se puede deshacer con Ctrl+Z.

## Planos de antorchas

`DatosAntorchas.luau` sale de los planos: `plano.py` lee un volcado del .rbxl (cajas de `Colisiones` = muros),
`antorchas.py` elige las posiciones (cobertura de luz con línea de vista, presupuesto por clase de casa) y dibuja
`planos_antorchas.png`, y `final_torches.py` calcula la posición exacta sobre el muro. Después `build_rbxmx.py`
vuelve a empaquetar el `.rbxmx`.
