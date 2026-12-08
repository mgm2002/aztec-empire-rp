# Puertas de 2 hojas de las casas

- `gen.py`: modela las 10 hojas en Blender 5.3 (estilos rústica, tallada y palaciega) y guarda `Puertas.blend`.
  `python gen.py -- carpeta_salida` con el módulo `bpy` (pip install bpy==5.3.0) o dentro de Blender.
- `export.py`: exporta `Puertas.fbx` (una hoja por tipo, mallas `<Material>__<tipo>` y marcas `Marca_Bisagra` / `Marca_Esquina`).
- `render.py`: fotos de vista previa de cada estilo, cerrada y abierta.
- `ColocarPuertas.luau`: se pega en la barra de comandos de Studio después de importar `Puertas.fbx`;
  pone la puerta en las 14 casas, quita la cortina de esa entrada y deja las plantillas en ServerStorage.

La lógica de abrir y cerrar con [E] está en `src/server/Services/DoorService.luau`,
`src/client/Controllers/DoorController.luau` y `src/shared/DoorRules.luau`. Sonidos y distancias en
`src/shared/Config/Doors.luau`.
