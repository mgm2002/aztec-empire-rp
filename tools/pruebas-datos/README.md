# Pruebas del guardado (cacao y compras con Robux)

Simulan Roblox (jugadores, DataStore, MarketplaceService) para probar
`DataService` y `PurchaseService` sin abrir Studio: recibos repetidos,
DataStore caído a media compra, gamepasses cuando Roblox no contesta,
datos dañados, perfiles de una versión más nueva, migraciones y que
Studio nunca use la tienda de los jugadores.

Correr desde la raíz del repo, con el `luau` de
https://github.com/luau-lang/luau/releases:

```
python3 tools/pruebas-datos/bundle.py . tools/pruebas-datos/sources.luau
luau tools/pruebas-datos/tests.luau
```

Debe terminar en `N bien, 0 mal`. Correrlas antes de publicar cualquier
cambio a `DataService`, `PurchaseService`, `DataMigrations` o
`Config/Monetization`.
