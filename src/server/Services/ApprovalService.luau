--!strict
-- ApprovalService: aprobación del Emperador (pedido de Max).
--
-- Cada jugador (menos el propio Emperador) sube o baja su voto con los
-- botones - y + del HUD, en pasos de Config.Approval.Step. GameState.Approval
-- es el promedio de quienes ya votaron; si nadie ha votado queda en
-- Config.Approval.Start. Cuando cambia el Emperador los votos se borran.
--
-- Quien protesta (ProtestService.SetProtesting) cuenta con la aprobación
-- mínima mientras protesta.
--
-- Escribe: Player.ApprovalVote, GameState.Approval, GameState.ApprovalVoters.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GameState = require(Shared.GameState)
local Net = require(script.Parent.Parent.Util.Net)

local ApprovalService = {}

local EMPEROR_TEAM = Config.Roles.ById.Emperor.Team

local votes: { [Player]: number } = {}

local function isEmperor(player: Player): boolean
	local emperorId = GameState.Get("EmperorUserId")
	if emperorId ~= 0 and player.UserId == emperorId then
		return true
	end
	return player.Team ~= nil and player.Team.Name == EMPEROR_TEAM
end

-- Quien protesta (ley LegalProtest, ProtestService) cuenta con la aprobación
-- mínima mientras dure la protesta, aunque nunca haya votado.
local protesting: { [Player]: boolean } = {}

local function recalculate()
	local total, count = 0, 0
	for _, player in Players:GetPlayers() do
		local value = if protesting[player] then Config.Approval.Min else votes[player]
		if value and not isEmperor(player) then
			total += value
			count += 1
		end
	end
	GameState.Set("Approval", if count > 0 then math.floor(total / count + 0.5) else Config.Approval.Start)
	GameState.Set("ApprovalVoters", count)
end

local function resetVotes()
	table.clear(votes)
	for _, player in Players:GetPlayers() do
		player:SetAttribute("ApprovalVote", Config.Approval.Start)
	end
	recalculate()
end

-- ProtestService: true al empezar a protestar, false al terminar.
function ApprovalService.SetProtesting(player: Player, on: boolean)
	protesting[player] = if on then true else nil
	recalculate()
end

function ApprovalService.Init()
	Net.On("ApprovalVote", function(player: Player, direction: any)
		if direction ~= 1 and direction ~= -1 then
			return
		end
		if isEmperor(player) then
			return
		end
		local rules = Config.Approval
		local current = votes[player] or rules.Start
		local value = math.clamp(current + direction * rules.Step, rules.Min, rules.Max)
		votes[player] = value
		player:SetAttribute("ApprovalVote", value)
		recalculate()
	end)
end

function ApprovalService.Start()
	Players.PlayerAdded:Connect(function(player)
		player:SetAttribute("ApprovalVote", Config.Approval.Start)
	end)
	for _, player in Players:GetPlayers() do
		player:SetAttribute("ApprovalVote", Config.Approval.Start)
	end
	Players.PlayerRemoving:Connect(function(player)
		votes[player] = nil
		protesting[player] = nil
		recalculate()
	end)
	GameState.Changed("EmperorUserId"):Connect(resetVotes)
	recalculate()
end

return ApprovalService
