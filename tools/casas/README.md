# Casa de clase baja

Este script construye con Parts la casa de clase baja de Aztec Empire RP, basada en la imagen de referencia de Max: solo la casa, sin vegetación, personas ni embarcadero. Queda en un Model `CasaClaseBaja` listo para clonarse.

![Vista desde el frente](preview/vista_frente.png)
![Patio](preview/vista_patio.png)

## Qué tiene

- **Plataforma de piedra** (59 x 44 studs, 2 de alto) con escalinata de 3 escalones y alfardas.
- **Casa en U** de muros encalados (11 studs de alto) con **zócalo rojo**, **cenefa de grecas** en rombo y **almenas escalonadas** sobre la azotea plana.
- **Pórtico de entrada** con dintel de madera, cenefa y cortinas.
- **Patio abierto** de tierra con **fogón** (piedras, comal, fuego y luz), metate, vasijas y **dos petates**: la familia duerme aquí, en el patio abierto.
- **4 cuartos abiertos** (sin puertas que cierren, solo cortinas recogidas a los lados), uno con pórtico de columnas de madera, bancas, repisa, vasijas y una canasta.
- **Granero** de tablas con techo de paja a dos aguas, a un lado de la casa.
- Ventanas con repisa y dintel de madera.

Medidas pensadas para un personaje de ~5 studs: puertas de 7.5 de alto, muro bajo del patio de 4. La plataforma ocupa unas 4 x 3 celdas de 14 studs del terreno a escala 3.5.

## Para el juego

- `Model.PrimaryPart` = la plataforma. El pivote del modelo queda en el suelo, en el centro de la casa, así que `casa:PivotTo(CFrame.new(x, ySuelo, z))` la asienta sobre la chinampa.
- El frente (la puerta) mira hacia `-Z` del pivote (la `LookVector`).
- Etiqueta de CollectionService `House` y atributo `Clase = "Baja"`.
- Piezas con nombre: `Entrada` (bloque invisible frente a la puerta, sin colisión), `Petate`, `Fogon` (con `Fire` y `PointLight`).
- Todas las partes ancladas, con `CanTouch = false`. Los adornos pequeños no tienen colisión ni sombra.
- **432 partes** con `Detalle = "Alto"` y **262** con `Detalle = "Bajo"` (quita grecas, el escalón de las almenas y algunas vasijas). Para llenar la ciudad con muchas copias conviene `"Bajo"` y `StreamingEnabled`.

## Cómo correrlo en Studio

1. Arrastra `CasaClaseBaja.rbxmx` a Studio y muévelo a **ServerStorage**. También puedes crear un ModuleScript llamado `CasaClaseBaja` en ServerStorage y pegarle el contenido de `CasaClaseBaja.luau`.
2. Mira con la cámara el lugar donde quieres la casa.
3. En la barra **Ejecutar un comando** (pestaña **Ver**) pega:

   ```lua
   require(game.ServerStorage.CasaClaseBaja)()
   ```

4. La salida dice `[CasaClaseBaja] Lista: 432 partes`. La casa aparece sobre el suelo, en el punto que mirabas.

Cada vez que lo corres crea una casa nueva (no borra las anteriores). Si cambias el script, cierra y abre el lugar antes de volver a correrlo, porque Studio guarda la versión anterior del módulo.

## Opciones

```lua
require(game.ServerStorage.CasaClaseBaja)({
	Posicion = CFrame.new(100, 52, 300), -- centro de la casa, a nivel del suelo
	Girar = 90,          -- grados alrededor de Y
	Detalle = "Alto",    -- o "Bajo"
	Fuego = true,
	Luz = true,
	Etiquetas = true,
	Parent = game.ServerStorage, -- para guardarla como plantilla y clonarla desde el código
})
```

## Cambiar la casa

`CasaClaseBaja.luau` se genera; la geometría vive en `generate.py`:

```bash
python3 tools/casas/generate.py
```

Escribe `CasaClaseBaja.luau`, `CasaClaseBaja.rbxmx` y `preview/casa.json`. Las vistas previas salen con three.js en Chromium:

```bash
npm install three   # en cualquier carpeta
ESCALA=2 node tools/casas/preview/render.js <carpeta donde instalaste three> tools/casas/preview
```
