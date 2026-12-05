# Terreno de Tenochtitlan por código

Este script construye el terreno del mapa en Studio sin usar el importador de heightmaps. El agua queda plana y a un nivel fijo, y las chinampas tienen orillas verticales.

![Vista previa](preview_clases.png)

## Qué construye

- Un mapa centrado en (0, 0, 0). Por defecto usa Escala 3.5, o sea 10,752 x 10,752 studs (con Escala 1 mide 3072 x 3072).
- El lago con el agua plana a 48 studs. El fondo es de lodo: los canales tienen unos 8 studs de hondo y el centro del lago hasta 28.
- Las chinampas en pasto (LeafyGrass), 4 studs sobre el agua, juntas y separadas por canales angostos. Tienen un borde de tablas y palos de madera, 1 o 2 embarcaderos al ras del agua con escalera y un marco de puerta de madera (sin dejar dos frente a frente en canales angostos), y una hilera de ahuejotes: copias al azar de los modelos `Ahuejote`, `Ahuejote2` y `Ahuejote3` de Workspace, de 30 a 60 studs de alto.
- Copias del modelo `Hojas` de Workspace flotando al ras del agua en lugares al azar, la mayoría en los canales de la ciudad.
- La isla de la plaza mayor, 3 studs más alta que las chinampas, con orilla de piedra volcánica (Basalt), una franja de pasto de 200 studs con una hilera de árboles en su orilla, y piso de piedra (Pavement) en el centro.
- Tres calzadas hacia el norte, el oeste y el sur, 8 studs sobre el agua, con puentes de madera 2.3 studs más altos que la calzada (con rampas) donde cruzan el lago y los canales, para que pasen botes por debajo, y pares de árboles a los lados cada 80 studs.
- La luz, la neblina del valle, las nubes y el color del agua.
- Los cerros y las orillas tomados del heightmap al 65% de su altura original: pasto, tierra, roca en las pendientes fuertes y arena junto al agua. Los ríos salen del colormap.

## Cómo correrlo

1. Abre tu lugar en Studio. No le des a Play.
2. Arrastra `TenochtitlanTerrain.rbxmx` a la ventana de Studio y muévelo a **ServerStorage**. También puedes crear un ModuleScript llamado `TenochtitlanTerrain` en ServerStorage y pegarle el contenido de `TenochtitlanTerrain.luau`.
3. Abre la Command Bar (pestaña **View** > **Command Bar**) y pega:

   ```lua
   require(game.ServerStorage.TenochtitlanTerrain)()
   ```

4. La Output muestra el progreso. Cuando diga `Detalles listos`, guarda el lugar.

El script borra primero el terreno que haya y el modelo `TenochtitlanDetalles` (estacas, embarcaderos, árboles y puentes) de una corrida anterior. Si no encuentra alguno de los modelos en Workspace, avisa en la Output y lo salta.

Con los valores por defecto, las estacas suman unas 17,000 partes y se ponen unos 3,900 árboles (cuántas partes son depende de tu modelo). Activa **StreamingEnabled** en Workspace para que los celulares solo carguen lo que está cerca del jugador.

## Opciones

```lua
require(game.ServerStorage.TenochtitlanTerrain)({
	Escala = 3.5,            -- 1 = 3072 studs por lado, 3.5 = 10752
	AlturaCerros = 0.65,     -- 1 = altura original del heightmap
	AlturaChinampas = 4,     -- studs sobre el agua (3.5 = 1 m)
	AlturaCalzadas = 8,      -- studs sobre el agua (espacio para botes bajo los puentes)
	Calzadas = true,
	Puentes = true,
	Estacas = true,          -- borde de madera en las chinampas
	EspacioEstacas = 8,      -- studs entre palos; más chico = más partes
	AlturaPuentes = 2.3,     -- los puentes suben sobre la calzada
	Embarcaderos = true,     -- 1 o 2 por chinampa
	Arboles = true,          -- clona el modelo de Workspace en los bordes
	-- { modelo, fracción de su altura que se entierra (para raíces que sobresalen) }
	ModelosArbol = { { "Ahuejote", 0 }, { "Ahuejote2", 0.18 }, { "Ahuejote3", 0 } },
	AlturaArbolMin = 30,     -- cada árbol mide al azar entre 30 y 60 studs
	AlturaArbolMax = 60,
	Hojas = true,            -- clona el modelo Hojas flotando en el agua
	ModeloHojas = "Hojas",
	CantidadHojas = 800,
	EspacioArboles = 32,     -- studs entre árboles; más chico = más partes
	MaterialPlaza = Enum.Material.Pavement,
	AlturaPlaza = 3,         -- studs sobre las chinampas
	MaterialOrillaPlaza = Enum.Material.Basalt,
	AnchoPastoPlaza = 200,   -- pasto desde la orilla de la plaza hacia adentro
	ArbolesPlaza = true,
	EspacioArbolesPlaza = 28,
	ArbolesCalzadas = true,
	EspacioArbolesCalzada = 80,
	MarcosEmbarcadero = true,
	Ambiente = true,         -- luz, neblina, nubes y agua
	SoloAmbiente = false,    -- true = solo cambia el ambiente, sin rehacer el terreno
	NivelAgua = 48,
	Centro = Vector3.new(0, 0, 0), -- usa múltiplos de 4
})
```

Pasar de unos 32,000 studs por lado (Escala 10) puede fallar en Roblox y dar problemas de física lejos del centro.

## Regenerar los datos

Si cambias `source/heightmap.png` o `source/colormap.png` (2000x2000, verde y azul):

```bash
pip install pillow numpy scipy
python3 tools/terrain/generate.py
```

Esto vuelve a escribir `TenochtitlanTerrain.luau`, `TenochtitlanTerrain.rbxmx` y `preview_clases.png`. La lógica del constructor está en `builder_template.luau`.
