# Terreno de Tenochtitlan por código

Este script construye el terreno del mapa en Studio sin usar el importador de heightmaps. El agua queda plana y a un nivel fijo, y las chinampas tienen orillas verticales.

![Vista previa](preview_clases.png)

## Qué construye

- Un mapa de 3072 x 3072 studs centrado en (0, 0, 0), con altura máxima de 300 studs.
- El lago con el agua plana a 48 studs. El fondo es de lodo y se hace más hondo lejos de la orilla.
- Las chinampas en pasto (LeafyGrass), 7 studs (2 m) sobre el agua, separadas por canales.
- La plaza central plana para el Templo Mayor, en piedra caliza (Limestone).
- Tres calzadas de 24 studs de ancho, hacia el norte, el oeste y el sur.
- Los cerros y las orillas tomados del heightmap: pasto, tierra, roca en las pendientes fuertes y arena junto al agua. Los ríos salen del colormap.

## Cómo correrlo

1. Abre tu lugar en Studio. No le des a Play.
2. Arrastra `TenochtitlanTerrain.rbxmx` a la ventana de Studio y muévelo a **ServerStorage**. También puedes crear un ModuleScript llamado `TenochtitlanTerrain` en ServerStorage y pegarle el contenido de `TenochtitlanTerrain.luau`.
3. Abre la Command Bar (pestaña **View** > **Command Bar**) y pega:

   ```lua
   require(game.ServerStorage.TenochtitlanTerrain)()
   ```

4. La Output muestra el progreso. Cuando diga `Terreno listo`, guarda el lugar.

El script borra primero el terreno que haya. Para cambiar opciones:

```lua
require(game.ServerStorage.TenochtitlanTerrain)({
	Calzadas = false,        -- sin calzadas
	AlturaChinampas = 3.5,   -- 1 m sobre el agua
	NivelAgua = 48,
	Centro = Vector3.new(0, 0, 0),
})
```

## Regenerar los datos

Si cambias `source/heightmap.png` o `source/colormap.png` (2000x2000, verde y azul):

```bash
pip install pillow numpy scipy
python3 tools/terrain/generate.py
```

Esto vuelve a escribir `TenochtitlanTerrain.luau`, `TenochtitlanTerrain.rbxmx` y `preview_clases.png`. La lógica del constructor está en `builder_template.luau`.
