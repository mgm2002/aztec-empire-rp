# Borde ancho de las fuentes del recinto imperial

Borde de piedra tallada (cornisa que vuela 2.3 studs sobre el agua, greca escalonada, esquinas con rana,
pilares junto a los pasos y caños de serpiente con chorro) para tapar la orilla dentada del agua de Terrain.

- `Fuentes_Borde.glb`: 21 mallas `FT_<Pieza>_<Material>` (Tramo, Esquina, Pilar, Canio), ~1,060 tris en total.
- `ColocarFuentes.lua`: barra de comandos de Studio. Primero `SOLO_LISTAR = true` (mide pasto y agua de cada
  fuente, informe en `ServerStorage._Informe_Claude`), luego `false`. Coloca en `<Recinto_Imperial>.Fuentes_Borde`;
  plantillas en `ServerStorage.Fuentes_Plantillas`. `ACCION = "deshacer"` borra lo nuevo (no toca nada viejo).
- `fuente.py` (bpy 5.x): `MODO=fotos` (A, B, HUECO) o `MODO=exportar OUT=dir`. Texturas: `greca.py`; Sillares/Losas de `tools/puentes`.
- `sim.py`: reproduce los marcos del script en Blender para revisarlos (`F=EmpN|Kiosco|Altar`).
