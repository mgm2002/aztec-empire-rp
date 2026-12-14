-- Simulador mínimo de Roblox para probar DataService + PurchaseService
-- fuera de Studio. Uso: luau harness.luau -a <repo>
local REPO = REPO_PATH or "."

---------------------------------------------------------------- reloj y tareas
local now = 0
local queue = {} -- {time, co, args}
local function schedule(t, co, ...)
	table.insert(queue, { t = t, co = co, args = table.pack(...) })
end
local function resume(co, ...)
	local ok, err = coroutine.resume(co, ...)
	if not ok then
		error(debug.traceback(co, tostring(err)), 0)
	end
end
local task = {}
function task.spawn(f, ...)
	local co = if type(f) == "thread" then f else coroutine.create(f)
	resume(co, ...)
	return co
end
function task.defer(f, ...)
	local co = coroutine.create(f)
	schedule(now, co, ...)
	return co
end
function task.delay(t, f, ...)
	local co = coroutine.create(f)
	schedule(now + (t or 0), co, ...)
	return co
end
function task.wait(t)
	schedule(now + (t or 0.03), coroutine.running())
	return coroutine.yield()
end
local function runUntil(t)
	while true do
		table.sort(queue, function(a, b) return a.t < b.t end)
		local item = queue[1]
		if not item or item.t > t then break end
		table.remove(queue, 1)
		now = math.max(now, item.t)
		resume(item.co, table.unpack(item.args, 1, item.args.n))
	end
	now = t
end
local function advance(dt) runUntil(now + dt) end
local fakeOs = setmetatable({ clock = function() return now end }, { __index = os })

---------------------------------------------------------------- señales
local function Signal()
	local s = { list = {} }
	function s:Connect(f)
		local c = { f = f, on = true }
		table.insert(self.list, c)
		return { Disconnect = function() c.on = false end }
	end
	function s:Fire(...)
		for _, c in table.clone(self.list) do
			if c.on then task.spawn(c.f, ...) end
		end
	end
	function s:Wait()
		local co = coroutine.running()
		local conn
		conn = self:Connect(function(...)
			conn.Disconnect()
			resume(co, ...)
		end)
		return coroutine.yield()
	end
	return s
end

---------------------------------------------------------------- instancias
local function deepCopy(v)
	if type(v) ~= "table" then return v end
	local c = {}
	for k, x in v do c[k] = deepCopy(x) end
	return c
end
local Instance = {}
local function newInst(class, name)
	local o = { ClassName = class, Name = name or class, _children = {}, _attrs = {} }
	return setmetatable(o, {
		__index = function(self, k)
			if k == "Parent" then return rawget(self, "_parent") end
			if k == "IsA" then return function(_, c) return self.ClassName == c end end
			if k == "FindFirstChild" then
				return function(_, n) for _, ch in rawget(self, "_children") do if ch.Name == n then return ch end end return nil end
			end
			if k == "SetAttribute" then return function(_, a, v) rawget(self, "_attrs")[a] = v end end
			if k == "GetAttribute" then return function(_, a) return rawget(self, "_attrs")[a] end end
			return nil
		end,
		__newindex = function(self, k, v)
			if k == "Parent" then
				rawset(self, "_parent", v)
				if v and rawget(v, "_children") then table.insert(rawget(v, "_children"), self) end
				return
			end
			rawset(self, k, v)
		end,
	})
end
function Instance.new(class) return newInst(class) end

---------------------------------------------------------------- servicios
local Players = newInst("Players", "Players")
Players.PlayerAdded = Signal()
Players.PlayerRemoving = Signal()
local playerList = {}
function Players.GetPlayers() local t = {} for _, p in playerList do table.insert(t, p) end return t end
Players.GetPlayers = function(_) local t = {} for _, p in playerList do table.insert(t, p) end return t end
Players.GetPlayerByUserId = function(_, id) for _, p in playerList do if p.UserId == id then return p end end return nil end

local RunService = { studio = false }
function RunService.IsStudio(_) return RunService.studio end
function RunService.IsServer(_) return true end

local Marketplace = { owns = {}, ownsError = false, prompts = {} }
Marketplace.PromptGamePassPurchaseFinished = Signal()
function Marketplace.UserOwnsGamePassAsync(_, userId, passId)
	if Marketplace.ownsError then error("HTTP 500 (simulado)") end
	return Marketplace.owns[userId .. ":" .. passId] == true
end
function Marketplace.PromptGamePassPurchase(_, p, id) table.insert(Marketplace.prompts, id) end
function Marketplace.PromptProductPurchase(_, p, id) table.insert(Marketplace.prompts, id) end

---------------------------------------------------------------- ProfileStore falso
local DataStore = {} -- [store][key] = data guardada
local PS = { OnError = Signal(), OnOverwrite = Signal(), OnCriticalToggle = Signal(), failSaves = false, lastStoreName = nil }
local active = {}
local function reconcile(t, tpl)
	for k, v in tpl do
		if type(k) == "string" then
			if t[k] == nil then t[k] = deepCopy(v)
			elseif type(t[k]) == "table" and type(v) == "table" then reconcile(t[k], v) end
		end
	end
end
function PS.New(name, template)
	PS.lastStoreName = name
	DataStore[name] = DataStore[name] or {}
	local store = {}
	function store:StartSessionAsync(key, params)
		task.wait(0.2)
		local old = active[name .. key]
		if old then old:EndSession() task.wait(0.5) end
		if params and params.Cancel and params.Cancel() then return nil end
		local saved = DataStore[name][key]
		local profile = { Key = key, Data = deepCopy(saved or template), OnSessionEnd = Signal(), OnAfterSave = Signal(), _active = true }
		profile.LastSavedData = deepCopy(profile.Data)
		function profile:IsActive() return self._active end
		function profile:Reconcile() reconcile(self.Data, template) end
		function profile:AddUserId() end
		local function write()
			if PS.failSaves then return false end
			DataStore[name][key] = deepCopy(profile.Data)
			return true
		end
		function profile:Save()
			if not self._active then return end
			task.spawn(function()
				task.wait(0.5)
				if write() then
					self.LastSavedData = deepCopy(self.Data)
					self.OnAfterSave:Fire(self.LastSavedData)
				end
			end)
		end
		function profile:EndSession()
			if not self._active then return end
			self._active = false
			active[name .. key] = nil
			self.OnSessionEnd:Fire()
			if write() then
				self.LastSavedData = deepCopy(self.Data)
				self.OnAfterSave:Fire(self.LastSavedData)
			end
		end
		active[name .. key] = profile
		return profile
	end
	return store
end

---------------------------------------------------------------- módulos
local notified = {}
local NetStub = { Fire = function(p, remote, key, args) table.insert(notified, { p = p, key = key, args = args }) end, FireAll = function() end }

local cache = {}
local nodeOf
local game = {}
local Enum = { ProductPurchaseDecision = { PurchaseGranted = "PurchaseGranted", NotProcessedYet = "NotProcessedYet" } }

local SOURCES = require("./sources")
local function fileExists(p)
	if SOURCES[p] then return true end
	if p:sub(-2) == "/." then
		local dir = p:sub(1, -2)
		for k in SOURCES do if k:sub(1, #dir) == dir then return true end end
	end
	return false
end
local function readFile(p) return assert(SOURCES[p], p) end

local function customRequire(node)
	if type(node) ~= "table" or not node._path then error("require de algo que no es módulo") end
	local path = node._file
	if path:match("Util/Net%.luau$") then return NetStub end
	if path:match("Packages/ProfileStore%.luau$") then return PS end
	if cache[path] ~= nil then return cache[path] end
	local src = readFile(path)
	local fn, err = loadstring(src, "@" .. path)
	assert(fn, err)
	local env = setmetatable({ script = node, require = customRequire, game = game, Enum = Enum, task = task, os = fakeOs, Instance = Instance, warn = function(...) print("    [warn]", ...) end,
		Color3 = { fromRGB = function(r, g, b) return { r, g, b } end, new = function(r, g, b) return { r, g, b } end },
		Vector3 = { new = function(x, y, z) return { x, y, z } end } }, { __index = getfenv(0) })
	setfenv(fn, env)
	local result = fn()
	cache[path] = result
	return result
end

-- nodo = carpeta o archivo .luau (con init.luau para carpetas-módulo)
nodeOf = function(path, parentNode)
	local file = nil
	if fileExists(path .. ".luau") then file = path .. ".luau"
	elseif fileExists(path .. "/init.luau") then file = path .. "/init.luau" end
	local node = { _path = path, _file = file, Parent = parentNode }
	return setmetatable(node, {
		__index = function(self, k)
			if k == "WaitForChild" or k == "FindFirstChild" then
				return function(_, n) return self[n] end
			end
			local dir = if rawget(self, "_file") and rawget(self, "_file"):match("init%.luau$") then path else path
			local childPath = dir .. "/" .. k
			if fileExists(childPath .. ".luau") or fileExists(childPath .. "/init.luau") or fileExists(childPath .. "/.") then
				local child = nodeOf(childPath, self)
				rawset(self, k, child)
				return child
			end
			return nil
		end,
	})
end

local serverRoot = nodeOf(REPO .. "/src/server", nil)
local ReplicatedStorage = { Shared = nodeOf(REPO .. "/src/shared", nil) }
function ReplicatedStorage.WaitForChild(self, n) return self[n] end
local services = { Players = Players, RunService = RunService, MarketplaceService = Marketplace, ReplicatedStorage = ReplicatedStorage }
function game.GetService(_, n) return assert(services[n], "servicio " .. n) end
function game.BindToClose() end

---------------------------------------------------------------- utilidades para pruebas
local H = { task = task, advance = advance, DataStore = DataStore, PS = PS, Marketplace = Marketplace, RunService = RunService, notified = notified, Players = Players }
function H.load(name) return customRequire(serverRoot.Services[name]) end
function H.migrations() return customRequire(serverRoot.Util.DataMigrations) end
function H.config() return customRequire(ReplicatedStorage.Shared.Config) end
function H.monetization() return customRequire(ReplicatedStorage.Shared.Config.Monetization) end
function H.join(userId)
	local p = newInst("Player", "P" .. userId)
	p.UserId = userId
	p.Parent = Players
	p.kicked = nil
	p.Kick = function(self, msg) self.kicked = msg; for i, x in playerList do if x == self then table.remove(playerList, i) end end rawset(self, "_parent", nil) end
	table.insert(playerList, p)
	Players.PlayerAdded:Fire(p)
	return p
end
function H.leave(p)
	for i, x in playerList do if x == p then table.remove(playerList, i) end end
	Players.PlayerRemoving:Fire(p)
	rawset(p, "_parent", nil)
end
function H.reset()
	for k in cache do cache[k] = nil end
	table.clear(playerList)
	Players.PlayerAdded = Signal(); Players.PlayerRemoving = Signal()
	Marketplace.PromptGamePassPurchaseFinished = Signal()
	Marketplace.ProcessReceipt = nil
	table.clear(notified)
	table.clear(queue)
end
function H.receipt(userId, productId, purchaseId, robux)
	local result = nil
	task.spawn(function()
		result = Marketplace.ProcessReceipt({ PlayerId = userId, ProductId = productId, PurchaseId = purchaseId, CurrencySpent = robux or 0 })
	end)
	return function() return result end
end
return H
