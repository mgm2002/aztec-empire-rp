--!strict
-- Migraciones del perfil guardado (DataService).
--
-- Cada perfil guarda Data.Version. Cuando una actualización necesita
-- CAMBIAR la forma de algo que ya está guardado (renombrar un campo,
-- convertir un número en tabla, juntar dos campos...), NO se cambia el
-- TEMPLATE a la fuerza: se agrega aquí un paso que pasa los datos viejos
-- a la forma nueva, y se sube TEMPLATE.Version en DataService.
--
--   Steps[1] convierte un perfil de la versión 1 a la 2
--   Steps[2] convierte un perfil de la versión 2 a la 3
--   ...
--
-- Reglas (para no perder cacao ni compras con Robux):
--   * Nunca borrar ni reescribir un paso que ya se publicó.
--   * Un paso nunca baja el cacao, nunca quita Passes ni Receipts.
--   * Si un campo viejo ya no se usa, se deja en el perfil (no estorba).
--   * Agregar un campo NUEVO no necesita migración: Reconcile lo pone
--     con el valor del TEMPLATE.
--
-- Ejemplo (si algún día el cacao se guardara en una tabla Monedas):
--   Steps[1] = function(data)
--       data.Monedas = { Cacao = data.Cacao or 0 }
--       -- data.Cacao se deja como estaba
--   end

local DataMigrations = {}

DataMigrations.Steps = {} :: { (data: { [string]: any }) -> () }

-- La versión que entiende este código: 1 + número de pasos.
function DataMigrations.CurrentVersion(): number
	return #DataMigrations.Steps + 1
end

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for k, v in value do
		copy[k] = deepCopy(v)
	end
	return copy
end

-- Lleva un perfil viejo a la versión actual. Trabaja sobre una COPIA:
-- si un paso falla, los datos originales quedan intactos. Devuelve:
--   "ok", datos      ya estaba al día o se migró bien (usar "datos")
--   "future", nil    el perfil lo guardó un servidor con código MÁS nuevo;
--                    no se toca nada (Reconcile no borra lo que no conoce)
--   "error", nil     un paso falló; el perfil no se usa (se saca al
--                    jugador sin cambiar lo que tenía guardado)
-- El tercer valor explica el problema para la consola.
function DataMigrations.Run(original: { [string]: any }): ("ok" | "future" | "error", { [string]: any }?, string?)
	local current = DataMigrations.CurrentVersion()
	local version = original.Version
	if type(version) ~= "number" then
		-- Perfiles creados antes de que existiera Version.
		version = 1
	end
	if version > current then
		return "future", nil, `perfil v{version}, código v{current}`
	end
	if version == current then
		return "ok", original, nil
	end
	local data = deepCopy(original)
	while version < current do
		local step = DataMigrations.Steps[version]
		local ok, err = pcall(step, data)
		if not ok then
			return "error", nil, `paso v{version}->v{version + 1}: {err}`
		end
		version += 1
		data.Version = version
	end
	return "ok", data, nil
end

return DataMigrations
