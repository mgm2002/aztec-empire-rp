--!strict
-- ApprovalService: aprobación del Emperador (pedido de Max).
--
-- Cada jugador (menos el propio Emperador) sube o baja su voto con los
-- botones - y + del HUD, en pasos de Config.Approval.Step. GameState.Approval
-- es el promedio de quienes ya votaron; si nadie ha votado queda en
-- Config.Approval.Start. Cuando cambia el Emperador los votos se borran.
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

local function recalculate()
	local total, count = 0, 0
	for player, value in votes do
		if player.Parent and not isEmperor(player) then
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
		recalculate()
	end)
	GameState.Changed("EmperorUserId"):Connect(resetVotes)
	recalculate()
end

return ApprovalService
