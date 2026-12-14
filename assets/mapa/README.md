# Piezas del mapa (MapController)

Vista cenital en estilo de códice, norte (-Z) arriba. Cada pieza mide 1024 px
(Roblox baja toda imagen subida a 1024). Se generan en la nube con
`/mnt/project-files/mapa/gta/codigo/codice.py` + `tiles.py`.

| Capa | Piezas | Esquina sup. izq. (X, Z) | Lado | studs/px |
|---|---|---|---|---|
| Cuenca | `Mapa_Cuenca_<fila>_<col>` 2 x 2 | (-5376, -5376) | 10752 | 5.25 |
| Ciudad | `Mapa_Ciudad_<fila>_<col>` 3 x 3 | (-1450, -2000) | 5000 | 1.63 |

Los ids van en `src/shared/Config/Map.luau` (`Layers[i].Images`), en orden
fila por fila: 1_1, 1_2, ..., 2_1, ...
