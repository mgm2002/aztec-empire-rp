--!strict
-- Teams del juego. El orden de la lista es el orden de sucesión del trono
-- (después del Emperador). Team = nombre interno del Team en Roblox;
-- el nombre que ve el jugador sale de Strings con la clave Name.
-- Quota = nil significa sin límite.

export type RoleInfo = {
	Id: string,
	Team: string,
	Name: string, -- clave en Strings
	Quota: number?,
	Color: Color3, -- el Team usa el BrickColor más parecido
	SpawnTag: string?, -- etiqueta de los SpawnLocations del rol
}

local Roles: { RoleInfo } = {
	{ Id = "Emperor", Team = "Aztec Emperor", Name = "ROLE_EMPEROR", Quota = 1, Color = Color3.fromRGB(239, 184, 56), SpawnTag = "ThroneSpawn" },
	{ Id = "Noble", Team = "Nobles", Name = "ROLE_NOBLE", Quota = 5, Color = Color3.fromRGB(65, 105, 225), SpawnTag = "CitySpawn" },
	{ Id = "HighPriest", Team = "High Priests", Name = "ROLE_HIGH_PRIEST", Quota = 4, Color = Color3.fromRGB(75, 0, 130), SpawnTag = "CitySpawn" },
	{ Id = "General", Team = "Aztec Militia General", Name = "ROLE_GENERAL", Quota = 1, Color = Color3.fromRGB(151, 0, 0), SpawnTag = "CitySpawn" },
	{ Id = "Eagle", Team = "Eagle Warriors", Name = "ROLE_EAGLE", Quota = 10, Color = Color3.fromRGB(255, 140, 0), SpawnTag = "CitySpawn" },
	{ Id = "Jaguar", Team = "Jaguar Warriors", Name = "ROLE_JAGUAR", Quota = 15, Color = Color3.fromRGB(34, 139, 34), SpawnTag = "CitySpawn" },
	-- Guerrero raso (Max, 13-dic): sale en la v1; cuida al Emperador y la puerta y defiende en la Rebelión.
	{ Id = "Warrior", Team = "Warriors", Name = "ROLE_WARRIOR", Quota = 15, Color = Color3.fromRGB(160, 82, 45), SpawnTag = "CitySpawn" },
	{ Id = "Sage", Team = "Great Sages", Name = "ROLE_SAGE", Quota = 5, Color = Color3.fromRGB(4, 175, 236), SpawnTag = "CitySpawn" },
	{ Id = "Elite", Team = "Elite Citizens", Name = "ROLE_ELITE", Quota = nil, Color = Color3.fromRGB(30, 144, 255), SpawnTag = "CitySpawn" },
	{ Id = "Citizen", Team = "Citizens", Name = "ROLE_CITIZEN", Quota = nil, Color = Color3.fromRGB(242, 243, 243), SpawnTag = "CitySpawn" },
	{ Id = "Peasant", Team = "Peasants", Name = "ROLE_PEASANT", Quota = nil, Color = Color3.fromRGB(163, 162, 165), SpawnTag = "PeasantSpawn" },
	{ Id = "Criminal", Team = "Criminals", Name = "ROLE_CRIMINAL", Quota = nil, Color = Color3.fromRGB(99, 95, 98), SpawnTag = "PrisonSpawn" },
}

local byId: { [string]: RoleInfo } = {}
for _, role in Roles do
	byId[role.Id] = role
end

return {
	List = Roles,
	ById = byId,
	StartingRole = "Peasant",
}
