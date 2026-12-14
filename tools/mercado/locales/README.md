# Locales del mercado (nave sur)

Herramientas | Granero | pasillo | Textiles | Cerámica, en la nave sur de `Workspace.Model.Mercado` (Max 14-dic).

- `atlas_locales.py OUT` hace `atlas_locales.png` (2048x1024) y `atlas_locales.json` (regiones).
- `OUT=... MODO=exportar python3 locales_v2.py` hace `Locales_Mercado.glb` (en studs) y `locales_datos.json`
  (colisiones y puntos). `MODO=render VIS=frente,corte_granero,...` hace fotos (usa `/home/claude/work/hall_boxes.json`
  y los módulos `plantas.py`, `objetos.py`, `chia.py` de agricultura solo para las fotos).
- `python3 gen_studio.py locales_datos.json ../LocalesStudio.luau` escribe el script de Studio desde
  `../LocalesStudio.luau.plantilla`.

Marco de Blender: X = -(x - 845.6), Y = z - 988, Z = y - 61.1. Cada malla se llama como su material; en Studio
las `Pintura_*` y `Estuco_Caliza` copian color y material de las mallas del mercado.
En el juego: `LocalesService` escribe los letreros (etiqueta LetreroLocal) y pone a los vendedores (VendedorLocal);
los letreros de "Próximamente" se quitan solos con `Config.Features.Talleres = true`.
