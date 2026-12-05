# Recinto sagrado de la plaza mayor

Este script construye con Parts el recinto sagrado de Tenochtitlan sobre la plaza mayor que deja el script de terreno (`tools/terrain`). Todo queda dentro del modelo `Workspace.RecintoSagrado` (unas 2,450 partes, todas ancladas).

![Vista previa](preview.jpg)

## Qué construye

La distribución sigue la maqueta del recinto: el Templo Mayor al este mirando al oeste, y el resto de los edificios en el mismo orden que en la maqueta.

- **Templo Mayor**: pirámide de 5 cuerpos sobre un basamento (130 studs hasta la cima y unos 195 con los templos), escalinata doble empinada al oeste, alfardas con cabezas de serpiente y dos templos arriba: Tláloc (blanco con franjas azules, al norte) y Huitzilopochtli (rojo, al sur). Al pie, la piedra de Coyolxauhqui.
- **Casa de las Águilas** (al norte del Templo Mayor) y **Casa de los Jaguares** (al sur): plataformas en L con sala de columnas y figuras al pie de las escaleras.
- **Coatepantli**: muro de serpientes de 800 x 800 studs y 15 de alto, con zócalo de piedra, almenas y cabezas de serpiente. Entradas al norte, al sur y al oeste; el este no tiene entrada, como en la maqueta.
- **Templo de Quetzalcóatl**: templo redondo con techo cónico de paja y puerta en forma de boca de serpiente.
- **Juego de pelota** en forma de I, con bancas inclinadas, aros de piedra, gradas y una pelota suelta para jugar.
- **Calmécac**: escuela grande con patio, columnas y aulas con petates.
- **Altar de ofrendas** (en lugar del tzompantli): flores de cempasúchil, canastas y una piedra de ofrendas.
- **Templos gemelos**, templos de Tonatiuh, Chalchiuhtlicue y Xiuhtecuhtli, dos adoratorios redondos, una plataforma y el **patio de ceremonias** con la Piedra del Sol.
- **Braseros** con fuego y luz, y **estandartes** de colores.
- **Palacio del Emperador**, fuera del muro al este: pórtico, patio con jardín y estanque, alas con cuartos y **sala del trono** con estrado, trono y penacho de plumas.
- Materiales con textura de Roblox: estuco (Plaster), piedra (Cobblestone), escalones de Slate, piso de Pavement, techos de paja y madera. Cada pieza sale un poco más clara u oscura para que no se vea plana (`VariacionColor`).
- Etiquetas del MVP:
  - `ThroneSpawn`: SpawnLocation frente al trono (solo para el equipo del Emperador).
  - `CitySpawn`: 3 SpawnLocations en la plaza, junto a las calzadas.
  - `JobBoard`: tablero de trabajos en la plaza, frente a la entrada oeste (atributo `Zone = "City"`), afuera del muro.
  - `JobSpot`: 6 lugares invisibles dentro del recinto (atributo `Job = "Templo"`).
  - `CityZone`: bloque invisible que cubre toda la isla de la plaza.

## Cómo correrlo

1. Primero corre el terreno (`tools/terrain`) si no lo has hecho.
2. Arrastra `RecintoSagrado.rbxmx` a Studio y muévelo a **ServerStorage**. También puedes crear un ModuleScript llamado `RecintoSagrado` en ServerStorage y pegarle el contenido de `RecintoSagrado.luau`.
3. En la barra **Ejecutar un comando** (pestaña **Ver**) pega:

   ```lua
   require(game.ServerStorage.RecintoSagrado)()
   ```

4. La salida dice `[Recinto] Listo` en un par de segundos. Guarda el lugar.

Si lo vuelves a correr, borra el modelo `RecintoSagrado` anterior y lo construye de nuevo. Si cambias el script, cierra y abre el lugar antes de volver a correrlo, porque Studio guarda la versión anterior del módulo.

## Versión realista con mallas y texturas

`mallas/RecintoMallas.glb` tiene todos los edificios como mallas 3D con texturas PBR (color, normales y rugosidad): estuco pintado con desgaste, piedra labrada, escalones, losas, basalto, madera, paja y petate. Los cuerpos de las pirámides salen con talud inclinado y los techos de los templos del Templo Mayor en trapecio. Son unos 47,000 triángulos en 118 mallas (la más grande tiene unos 4,000, debajo del límite de Roblox).

1. En Studio, pestaña **Inicio** > **Importar 3D**, elige `RecintoMallas.glb`. Deja las opciones como vienen (las texturas se suben solas con tu cuenta).
2. Mueve el modelo importado a **ServerStorage** y deja que se llame `RecintoMallas`.
3. Corre `require(game.ServerStorage.RecintoSagrado)()` como siempre. El script encuentra el modelo, lo acomoda y lo escala solo, quita las partes de los edificios y deja como partes los braseros (fuego y luz), los estandartes, los spawns, las etiquetas y la pelota.

Si no encuentra `RecintoMallas`, se queda la versión de partes. Para forzar la versión de partes: `require(game.ServerStorage.RecintoSagrado)({ Mallas = false })`.

Las texturas son procedurales (hechas por código en `mallas/texturas.py`), así que no tienen problemas de licencia. Para regenerar todo:

```bash
pip install lupa numpy pillow
python3 tools/recinto/mallas/generar.py
```

## Opciones

```lua
require(game.ServerStorage.RecintoSagrado)({
	-- Deben coincidir con las del terreno
	Escala = 3.5,
	Centro = Vector3.new(0, 0, 0),
	NivelAgua = 48,
	AlturaChinampas = 4,
	AlturaPlaza = 3,
	-- Qué construir
	Palacio = true,
	JuegoDePelota = true,
	Calmecac = true,
	TemplosMenores = true,
	Braseros = true,
	Luces = true,         -- PointLight en los braseros
	Fuego = true,         -- Fire en los braseros
	PelotaSuelta = true,
	Etiquetas = true,     -- etiquetas de CollectionService
	MitadMuro = 400,      -- del centro al muro de serpientes
	PuertaNS = 80,        -- las entradas norte y sur van 80 studs al este del centro
	VariacionColor = 0.05, -- 0 = colores parejos
})
```

Con la escala 3.5 la plaza mide 1,568 x 1,580 studs y el centro del recinto queda en (1218, 55, 558), sobre el cruce de las calzadas. Todo queda dentro de la parte de piedra: el recinto, el palacio, el tablero de trabajos y los spawns dejan libre la franja de pasto de 200 studs junto a la orilla de basalto.

## Regenerar el .rbxmx

```bash
python3 tools/recinto/build_rbxmx.py
```
