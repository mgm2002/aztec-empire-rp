--!strict
-- Ayuda para escuchar RemoteEvents del cliente de forma segura.
--
-- Net.On("RequestAction", function(player, action, target) ... end)
--
-- Antes de llamar a la función revisa el límite de frecuencia del evento
-- (Config.RateLimits) y atrapa errores para que un cliente no pueda
-- tumbar el servidor. Cada función debe revisar sus propios argumentos:
-- todo lo que llega del cliente puede venir alterado.
--
-- Net.Fire(player, "Notify", ...) / Net.FireAll("Notify", ...) envían al cliente.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local Net = {}

type Bucket = { count: number, windowStart: number }
local buckets: { [Player]: { [string]: Bucket } } = {}

function Net.Allow(player: Player, key: string): boolean
	local rule = Config.RateLimits[key] or Config.RateLimits.Default
	local now = os.clock()
	local playerBuckets = buckets[player]
	if not playerBuckets then
		playerBuckets = {}
		buckets[player] = playerBuckets
	end
	local bucket = playerBuckets[key]
	if not bucket or now - bucket.windowStart >= rule.Window then
		playerBuckets[key] = { count = 1, windowStart = now }
		return true
	end
	if bucket.count >= rule.Max then
		return false
	end
	bucket.count += 1
	return true
end

function Net.On(remoteName: string, handler: (Player, ...any) -> ())
	local remote = Remotes.Get(remoteName)
	remote.OnServerEvent:Connect(function(player: Player, ...)
		if not Net.Allow(player, remoteName) then
			return
		end
		local ok, err = pcall(handler, player, ...)
		if not ok then
			warn(`[Net] Error en {remoteName} de {player.Name}: {err}`)
		end
	end)
end

function Net.Fire(player: Player, remoteName: string, ...: any)
	Remotes.Get(remoteName):FireClient(player, ...)
end

function Net.FireAll(remoteName: string, ...: any)
	Remotes.Get(remoteName):FireAllClients(...)
end

Players.PlayerRemoving:Connect(function(player)
	buckets[player] = nil
end)

return Net
