--!strict
-- Reglas de las casas que usan servidor y cliente. Leen los atributos que
-- escribe HouseService en cada casa (Workspace.Casas.Casa_NN_X) y en su
-- copia de ReplicatedStorage.CasasInfo (la ven todos aunque la casa esté
-- lejos y no haya cargado):
--
--   CasaId          número de la casa
--   Plantilla       "CASA_X" (la letra dice la clase y el precio)
--   OwnerUserId     quien vive ahí (dueño o quien la renta); nada = libre
--   OwnerName       su nombre, para el letrero
--   TitularUserId   dueño del título: el mismo que vive ahí si la compró,
--                   un Elite si se la renta, nada si se la renta la ciudad
--   Modo            "compra" | "renta" (de la ciudad) | "rentaElite"
--   RentaElite      cacao cada 10 min que cobra el Elite
--   EnRenta         cacao cada 10 min si el Elite la ofrece en renta (0 = no)
--   ProximoCobro    hora del servidor del siguiente cobro de renta
--   Llaves          "123,456": UserIds con llave
--   LlavesSiembra   "123": de ellos, los que pueden sembrar
--   LlavesComida    "123": de ellos, los que pueden comer de la casa
--   AbiertaTodos    true = cualquiera abre la puerta y usa los muebles
--   PrecioPagado    cacao que pagó el titular por la casa (para el reembolso)
--   Residencia      "Noble" en las residencias del recinto

local Workspace = game:GetService("Workspace")

local HouseRules = {}

-- Cacao que se le devuelve a userId si deja la casa ahora: una parte de lo
-- que pagó, solo si es el titular (la compró). Rentada o de Noble = 0.
function HouseRules.LeaveRefund(house: Instance, userId: number, fraction: number): number
	local titular = house:GetAttribute("TitularUserId")
	local paid = house:GetAttribute("PrecioPagado")
	if titular ~= userId or type(paid) ~= "number" or house:GetAttribute("Residencia") == "Noble" then
		return 0
	end
	return math.max(0, math.floor(paid * fraction))
end

local function parseIds(text: any): { number }
	local ids = {}
	if type(text) == "string" then
		for piece in string.gmatch(text, "%d+") do
			local id = tonumber(piece)
			if id then
				table.insert(ids, id)
			end
		end
	end
	return ids
end
HouseRules.ParseIds = parseIds

function HouseRules.JoinIds(ids: { number }): string
	local parts = {}
	for _, id in ids do
		table.insert(parts, tostring(id))
	end
	return table.concat(parts, ",")
end

-- Letra de la plantilla ("A".."N") o nil.
function HouseRules.Letter(house: Instance): string?
	local plantilla = house:GetAttribute("Plantilla")
	if type(plantilla) == "string" then
		local letter = string.match(plantilla, "_(%u)$")
		if letter then
			return letter
		end
	end
	local letra = house:GetAttribute("Letra")
	return if type(letra) == "string" then letra else nil
end

function HouseRules.Owner(house: Instance): number?
	local id = house:GetAttribute("OwnerUserId")
	if type(id) == "number" and id > 0 then
		return id
	end
	return nil
end

function HouseRules.Titular(house: Instance): number?
	local id = house:GetAttribute("TitularUserId")
	if type(id) == "number" and id > 0 then
		return id
	end
	return nil
end

function HouseRules.IsNobleResidence(house: Instance): boolean
	return house:GetAttribute("Residencia") == "Noble"
end

function HouseRules.HasKey(house: Instance, userId: number): boolean
	return table.find(parseIds(house:GetAttribute("Llaves")), userId) ~= nil
end

function HouseRules.KeyCanFarm(house: Instance, userId: number): boolean
	return table.find(parseIds(house:GetAttribute("LlavesSiembra")), userId) ~= nil
end

function HouseRules.KeyCanEat(house: Instance, userId: number): boolean
	return table.find(parseIds(house:GetAttribute("LlavesComida")), userId) ~= nil
end

-- Puede abrir la puerta y usar los muebles y petates.
function HouseRules.CanEnter(house: Instance, userId: number): boolean
	local owner = HouseRules.Owner(house)
	if owner == nil or owner == userId then
		return true
	end
	return house:GetAttribute("AbiertaTodos") == true or HouseRules.HasKey(house, userId)
end

-- Puede sembrar en los sembríos de la casa.
function HouseRules.CanFarm(house: Instance, userId: number): boolean
	local owner = HouseRules.Owner(house)
	if owner == nil then
		return false
	end
	return owner == userId or (HouseRules.HasKey(house, userId) and HouseRules.KeyCanFarm(house, userId))
end

-- Puede comer y beber de los muebles con comida de la casa (mesas, charolas,
-- jarras). El dueño siempre; las llaves solo con permiso de comer; si la
-- casa está "abierta para todos" (fiesta, tienda), cualquiera.
function HouseRules.CanEat(house: Instance, userId: number): boolean
	local owner = HouseRules.Owner(house)
	if owner == nil or owner == userId or house:GetAttribute("AbiertaTodos") == true then
		return true
	end
	return HouseRules.HasKey(house, userId) and HouseRules.KeyCanEat(house, userId)
end

-- La carpeta Workspace.Casas (o nil).
function HouseRules.Folder(): Instance?
	return Workspace:FindFirstChild("Casas")
end

-- La casa a la que pertenece una pieza (mueble, puerta...), o nil.
function HouseRules.HouseOf(instance: Instance): Model?
	local folder = HouseRules.Folder()
	if not folder then
		return nil
	end
	local current: Instance? = instance
	while current and current.Parent do
		if current.Parent == folder then
			return if current:IsA("Model") then current else nil
		end
		current = current.Parent
	end
	return nil
end

-- La casa donde vive un jugador (sin contar la residencia de Noble), o nil.
function HouseRules.ResidenceOf(userId: number, includeNoble: boolean?): Model?
	local folder = HouseRules.Folder()
	if not folder then
		return nil
	end
	for _, house in folder:GetChildren() do
		if house:IsA("Model") and HouseRules.Owner(house) == userId
			and (includeNoble or not HouseRules.IsNobleResidence(house))
		then
			return house
		end
	end
	return nil
end

return HouseRules
