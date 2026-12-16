--!strict
-- Música de fondo de la intro y del menú de inicio (Config/Intro > Music).
--
--   local music = IntroMusic.start(Settings.Music)   -- nil si no hay SoundId
--   music:FadeOut(3)    al darle Jugar: baja sola y se borra
--   music:Destroy()     corta ya (si algo falla)
--
-- Suena igual para todos (no es un sonido 3D), entra con fundido, se repite
-- mientras el menú siga abierto y en cada vuelta baja y sube el volumen un
-- instante (SeamSeconds) para que el corte de la repetición no truene.
-- Si el audio no carga (moderación, sin internet) simplemente no suena.

local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local IntroMusic = {}
IntroMusic.__index = IntroMusic

export type Config = {
	SoundId: string,
	Volume: number,
	FadeInSeconds: number,
	FadeOutSeconds: number,
	SeamSeconds: number,
}

export type IntroMusic = typeof(setmetatable(
	{} :: {
		_sound: Sound,
		_config: Config,
		_connection: RBXScriptConnection?,
		_startedAt: number?,
		_fadeOutAt: number?,
		_fadeOutSeconds: number,
	},
	IntroMusic
))

-- "123456" o "rbxassetid://123456" -> "rbxassetid://123456"; vacío -> nil.
local function assetId(value: string): string?
	local trimmed = (string.gsub(value, "%s+", ""))
	if trimmed == "" then
		return nil
	end
	if string.match(trimmed, "^%d+$") then
		return "rbxassetid://" .. trimmed
	end
	return trimmed
end

function IntroMusic.start(config: Config): IntroMusic?
	local id = assetId(config.SoundId)
	if not id then
		return nil
	end
	local sound = Instance.new("Sound")
	sound.Name = "IntroMusica"
	sound.SoundId = id
	sound.Looped = true
	sound.Volume = 0
	sound.Parent = SoundService

	local self: IntroMusic = setmetatable({
		_sound = sound,
		_config = config,
		_connection = nil,
		_startedAt = nil,
		_fadeOutAt = nil,
		_fadeOutSeconds = config.FadeOutSeconds,
	}, IntroMusic)
	self._connection = RunService.Heartbeat:Connect(function()
		self:_step()
	end)
	sound:Play() -- si todavía no cargó, espera y suena al cargar
	return self
end

function IntroMusic._step(self: IntroMusic)
	local sound = self._sound
	local length = sound.TimeLength
	if not sound.IsLoaded or length <= 0 then
		return
	end
	local now = os.clock()
	local startedAt = self._startedAt
	if startedAt == nil then
		startedAt = now -- el fundido de entrada cuenta desde que ya suena
		self._startedAt = now
	end
	local master = math.clamp((now - startedAt :: number) / math.max(self._config.FadeInSeconds, 0.05), 0, 1)
	local fadeOutAt = self._fadeOutAt
	if fadeOutAt then
		local left = 1 - (now - fadeOutAt) / math.max(self._fadeOutSeconds, 0.05)
		if left <= 0 then
			self:Destroy()
			return
		end
		master = math.min(master, left)
	end
	-- Cerca del principio o del final de la pista baja el volumen (la vuelta).
	local time = sound.TimePosition
	local edge = math.min(time, length - time)
	local seam = math.clamp(edge / math.max(self._config.SeamSeconds, 0.05), 0, 1)
	sound.Volume = self._config.Volume * master * master * seam
end

function IntroMusic.FadeOut(self: IntroMusic, seconds: number?)
	if self._fadeOutAt then
		return
	end
	self._fadeOutSeconds = seconds or self._config.FadeOutSeconds
	self._fadeOutAt = os.clock()
end

function IntroMusic.Destroy(self: IntroMusic)
	local connection = self._connection
	if connection then
		connection:Disconnect()
		self._connection = nil
	end
	if self._sound.Parent then
		self._sound:Destroy()
	end
end

return IntroMusic
