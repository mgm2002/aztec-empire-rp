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

## Antorchas extra (10 dic)

`antorchas_extra.py` parte de `antorchas.json` (las que ya están) y agrega antorchas
hasta que cada casa quede alumbrada al menos 62% (pedido de Max: 60%), donde más zona oscura alumbran, solo del lado de adentro de los muros. Escribe
`DatosAntorchasExtra.luau` y `planos_antorchas_extra.png`.

En Studio: `require(game.ServerStorage.MejorasMundo).AntorchasExtra()`. Como las casas se
movieron después del 8 dic, usa una malla de referencia de cada casa (su posición del 8 dic viene en los datos) para
trasladar y girar las nuevas, revisa contra las antorchas de antes (`SoloRevisar = true`,
`Reacomodar = true` las regresa a su altura) y deja todas las antorchas de las casas en
rango 20 / brillo 0.75. Ya no correr
`M.Antorchas()`: usa las coordenadas de antes de mover las casas.

## Calmécac y mercado (11 dic)

`M.AntorchasEdificios()` pone en `Workspace.Calmecac.Antorchas` y `Workspace.Model.Mercado.Antorchas`:

- Calmécac: 57 antorchas de pared (45 en planta baja, 12 en el oratorio) y 8 tlecuilli de pedestal (1 por patio chico, 4 en el patio grande).
- Mercado: 35 antorchas de pared (28 en galerías, 7 en el edificio de la plataforma norte), 19 antorchas de ocote de pie alrededor de la plaza y 2 tlecuilli al centro.

Meta: al menos 60% del área techada alumbrada (salió 65-70%). Antorchas de pared a rango 20 / brillo 0.75; tlecuilli 24-28 / 0.9; ocote 22 / 0.8; ninguna con sombra. Antes de poner nada compara la caja de los `Colision` de cada edificio con la del plano; si se movió más de 2 studs no pone nada. `M.AntorchasEdificios({SoloRevisar=true})` solo revisa; `{Edificio="Mercado"}` hace uno solo.

Datos: `edificios/` (extract.py saca muros/pisos del volcado del .rbxl y del script de muros de 50 cm del Calmécac; run.py planea; libres.py pone los fuegos de pie; gen_datos.py escribe `DatosAntorchasEdificios.luau`; plano.py hace el plano).

## Luces tenues: templos, juego de pelota y coatepantli (11 dic)

`M.LucesTenues()` pone una carpeta `Luces_Noche` en Templo_Mayor, Templos_Gemelos, Templo_Quetzalcoatl, Juego_de_Pelota y Coatepantli. Fuegos de pie (tlecuilli y ocote) al pie y arriba de las escalinatas y en el juego de pelota, con rango 16-18 y brillo 0.5-0.55. En el coatepantli pone una antorcha de pared por tramo de muro, en la cara que da a la plaza, con rango 16 y brillo 0.45, y un pebetero frente a cada torre de puerta. El coatepantli se lee en vivo porque ya se cortó en el centro palaciego. Datos: `DatosLucesTenues.luau`.

## Canales de las chinampas (11 dic)

`M.LucesCanales()` pone en `TenochtitlanDetalles.Luces_Canales` una antorcha en el marco de cada embarcadero, mirando al agua (160), y una antorcha de ocote en la orilla donde no hay embarcadero en 170 studs (50). Rango 20-22 y brillo 0.7 (Max pidió un poco más de luz). Usa el Fire de Roblox (sin humo, cono amarillo oculto); `FuegoRoblox=false` lo cambia por partículas. Los canales salen de la misma rejilla de `tools/terrain/generate.py` (`edificios/canal.py`, `banks.py`).

`M.FuegoRoblox()` cambia las llamas de partículas por el `Fire` de Roblox en las antorchas del calmécac, el mercado, los templos, el juego de pelota, el coatepantli y el Templo Mayor (Max, 2026-12-10: "usar fuego de Roblox"). El Fire queda donde estaba la llama y las luces no cambian. `M.FuegoRoblox({Carpetas = {...}})` lo hace solo en esas carpetas y `M.FuegoRoblox({Todo = true})` en todo Workspace (casas y muebles). Solo toca las llamas que puso `M.Fuegos` (emisor `Llama` con su textura); el humo o vapor de otros muebles no se toca.

## Volcanes

`tools/mundo/volcanes/volcan.py` genera `Popocatepetl.glb` (2000 studs de alto, 16 piezas + `Fumarola_A/B`, ~38k triángulos) e `Iztaccihuatl.glb` (1700 de alto, 16 piezas, ~27k), con textura de 1024 (bosque, roca, nieve). El glb va en studs y cada pieza mide menos de 2048 (límite de MeshPart). Se importan con Importar 3D y luego `M.Volcanes()` los pone en `Workspace.Volcanes` al sureste (Popocatépetl en X 6800 Z 4900, Iztaccíhuatl en X 7800 Z 1000; más lejos la bruma los borra), sin colisión, sin sombras y siempre cargados. `M.Volcanes({Escala = 1.2, BaseY = 20, PopocatepetlX = ..., PopocatepetlZ = ...})` los ajusta.
