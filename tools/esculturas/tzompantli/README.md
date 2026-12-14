# Tzompantli (entre el Mercado y el Juego de Pelota)

- `t5.py` calavera tallada, `t6.py` modelo completo (plataforma 36 x 14 m, 2 paredes de estacas, 2 torres), `ctx.py` render en su lugar.
- `hornear_tz.py` hornea las piezas para Roblox -> `Tzompantli_Piezas.glb` (Tramo_Calaveras, Torre_Sector, Brasero_Copal; 1 stud = 0.28 m).
- `ColocarTzompantli.lua` script de barra de comandos: primero con `SOLO_REVISAR = true` (mide el piso y busca estorbos), luego en `false` para colocar `Workspace.Tzompantli`. Plantillas en `ServerStorage.Recinto.Tzompantli_Plantillas`. Re-ejecutable.
