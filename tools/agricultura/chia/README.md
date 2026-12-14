# Chía (Blender)

Planta, parcela y objetos de la chía con el mismo estilo y escala que
`plantas_v3` y `objetos_v1` (carpeta del proyecto `agricultura/`). Usan su
propio atlas (`atlas_chia.png`), así no se tocan los atlas ya subidos.

- `atlas_chia.py OUT.png`: dibuja el atlas (hojas, espigas, relleno, bolsita, semillas, ixtle, jícara).
- `chia.py`: geometría. Necesita `plantas.py` (plantas_v3/codigo) y `objetos.py` (objetos_v1/codigo) en la misma carpeta.
- `exportar_chia.py`: `Chia.glb` con Planta_Chia, Parcela_Chia, Semillas_Chia, Costal_Chia y Chia_Remojada.
- `render_chia.py`: fotos junto a las otras plantas.

En Studio: importar `Chia.glb` y correr `tools/agricultura/ChiaStudio.luau` en la barra de comandos.
