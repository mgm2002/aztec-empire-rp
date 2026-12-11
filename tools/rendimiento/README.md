# tools/rendimiento — FPS del mapa de MALLAS (11 dic)

Medido en el Studio de Max (modo Probar, ThinkPad) antes de los cambios:

| Lugar | Día | Día sin sombras | Noche |
|---|---|---|---|
| Plaza (Templo Mayor) | 21.6 | 27.3 | 19.5 |
| Tzompantli | 27.6 | 47.1 | 23.0 |
| Vista aérea | 12.6 (19.3 M triángulos) | 12.9 | 10.9 |

Triángulos de la vista aérea por carpeta: Casas 6.3 M (1,134 draw calls), Calmecac 2.8 M,
Muebles_Imperiales 2.5 M, árboles 1.5 M, Tzompantli 0.9 M, Casa_Jaguar 0.85 M, Recinto_Imperial 0.8 M.

## Qué se cambió (Max aprobó 1, 2, 3 y 5 del plan)

1. **Sombras** (`M.Sombras`): sin sombra los muebles (`Mobiliario`, `Muebles`, `Muebles_Imperiales`),
   hojas, estacas, embarcaderos, luces de los canales, las piezas chicas del tzompantli (< 20 studs) y
   cualquier pieza de menos de 4 studs. Edificios y árboles grandes conservan su sombra.
   De noche (19:00 a 5:30) cada cliente apaga `GlobalShadows` (`SkyController`, `Config.Performance.NightShadows`).
2. **Streaming** (`M.Streaming`): `StreamingTargetRadius` 1024 → 512 y `LevelOfDetail = StreamingMesh`
   en los modelos grandes (edificios, partes del Templo Mayor, casas) para que de lejos se vea una versión
   simple en vez de desaparecer. La versión simple la genera Roblox al publicar; en Studio no se ve.
3. **Interiores** (`InteriorCullController`): los muebles a más de 140 studs de la cámara se vuelven
   invisibles solo en ese cliente (`LocalTransparencyModifier`).
5. **Limpieza** (`M.Colisiones`, `M.Scripts`): estacas sin colisión, sin toque y sin rayos; adornos de menos
   de 2 studs sin colisión ni toque (los muebles no se tocan, tienen sus reglas). "Sprint on shift",
   `CicloDia` y `CicloDiaCliente` se van a `ServerStorage/_Respaldo_Rendimiento` apagados.

## Cómo se corre

Barra de comandos de Studio, en modo edición (Ctrl+Enter):

```lua
local H=game:GetService("HttpService") local was=H.HttpEnabled H.HttpEnabled=true
local src=H:GetAsync("https://raw.githubusercontent.com/mgm2002/aztec-empire-rp/<commit>/tools/rendimiento/Rendimiento.luau")
H.HttpEnabled=was
local M=loadstring(src)()
M.Todo({SoloRevisar=true})  -- cuenta sin cambiar
M.Todo()                    -- aplica
M.Revertir()                -- deshace todo
```

Cada pieza cambiada guarda lo que tenía en atributos (`PerfSombra`, `PerfCol`, `PerfLOD`,
`Workspace.PerfStreamingOrig`), así que `M.Revertir()` lo regresa exacto.
