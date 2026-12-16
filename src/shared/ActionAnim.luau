--!strict
-- ActionAnim: animaciones por código que ven todos los jugadores (Maxi, 15-dic:
-- "agrega animaciones a todo lo que se haga con estas mecánicas").
--
-- No se suben animaciones a Roblox. El servidor solo escribe en el personaje
-- (o en el modelo de un NPC) qué acción hace y desde cuándo; cada cliente
-- mueve las articulaciones R15 (Motor6D.Transform) de todos los que tiene
-- cerca con la pose de src/client/Poses/<Nombre>.luau (ActionAnimController).
-- Como los atributos se replican, todos ven lo mismo.
--
-- Servidor:
--   ActionAnim.Play(player o modelo, "Picar")       -- hasta que se pare
--   ActionAnim.Play(player o modelo, "Entregar", 1) -- dura 1 segundo
--   ActionAnim.Stop(player o modelo)                -- la que sea
--   ActionAnim.Stop(player o modelo, "Picar")       -- solo si sigue en "Picar"
--
-- En el modelo quedan los atributos Accion (nombre o ""), AccionDesde
-- (Workspace:GetServerTimeNow()) y AccionDura (segundos; 0 = sin fin), y la
-- etiqueta "AccionAnim" para que los clientes lo encuentren.
--
-- Una pose (ModuleScript en src/client/Poses) devuelve una función o una tabla:
--   return {
--       FadeIn = 0.15, FadeOut = 0.25, -- segundos para entrar y salir (opcional)
--       Pose = function(t, set, info)  -- cada cuadro; t = segundos desde que empezó
--           set("RightShoulder", CFrame.Angles(math.rad(80), 0, 0))
--       end,
--       Start = function(model, info) -- opcional: efectos; devuelve la limpieza
--           return function() end
--       end,
--   }
-- set(nombreDelMotor6D, CFrame) mezcla ese CFrame con lo que puso el Animator
-- (según el peso de entrada y salida). Ejes de los Motor6D R15: X = derecha,
-- Y = arriba, Z = atrás del torso. Angles(+a, 0, 0) en un hombro o cadera
-- sube el brazo o la pierna hacia el frente; en una rodilla o codo se dobla con
-- Angles(-a, 0, 0) y Angles(+a, 0, 0) respectivamente; en Waist, Angles(-a, 0, 0)
-- inclina el torso al frente; en Root, CFrame.new(0, -d, 0) baja el cuerpo.
-- info = { Model, Duration (0 = sin fin), Weight, State = {} (para guardar cosas) }.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ActionAnim = {}

ActionAnim.Tag = "AccionAnim"
ActionAnim.NameAttribute = "Accion"
ActionAnim.StartAttribute = "AccionDesde"
ActionAnim.DurationAttribute = "AccionDura"

local function modelOf(target: Player | Model): Model?
	if typeof(target) == "Instance" and target:IsA("Player") then
		return (target :: Player).Character
	end
	if typeof(target) == "Instance" and target:IsA("Model") then
		return target :: Model
	end
	return nil
end

-- Solo servidor. seconds = nil o 0: hasta que se llame Stop (o empiece otra).
function ActionAnim.Play(target: Player | Model, name: string, seconds: number?)
	assert(RunService:IsServer(), "ActionAnim.Play solo se llama en el servidor")
	local model = modelOf(target)
	if not model then
		return
	end
	if not CollectionService:HasTag(model, ActionAnim.Tag) then
		CollectionService:AddTag(model, ActionAnim.Tag)
	end
	model:SetAttribute(ActionAnim.DurationAttribute, if seconds and seconds > 0 then seconds else 0)
	model:SetAttribute(ActionAnim.StartAttribute, Workspace:GetServerTimeNow())
	model:SetAttribute(ActionAnim.NameAttribute, name)
end

-- Solo servidor. Con name, solo para si sigue en esa acción.
function ActionAnim.Stop(target: Player | Model, name: string?)
	assert(RunService:IsServer(), "ActionAnim.Stop solo se llama en el servidor")
	local model = modelOf(target)
	if not model then
		return
	end
	local current = model:GetAttribute(ActionAnim.NameAttribute)
	if current == nil or current == "" then
		return
	end
	if name and current ~= name then
		return
	end
	model:SetAttribute(ActionAnim.NameAttribute, "")
end

-- Ambos: la acción que hace ahora (o nil). Una acción con duración deja de
-- contar cuando se acaba su tiempo, aunque el atributo siga escrito.
function ActionAnim.Current(target: Player | Model): string?
	local model = modelOf(target)
	if not model then
		return nil
	end
	local current = model:GetAttribute(ActionAnim.NameAttribute)
	if type(current) ~= "string" or current == "" then
		return nil
	end
	local duration = model:GetAttribute(ActionAnim.DurationAttribute)
	local start = model:GetAttribute(ActionAnim.StartAttribute)
	if type(duration) == "number" and duration > 0 and type(start) == "number" then
		if Workspace:GetServerTimeNow() - start >= duration then
			return nil
		end
	end
	return current
end

-- Ambos: segundos que le quedan a la acción (nil si no tiene fin o no hay).
function ActionAnim.Remaining(target: Player | Model): number?
	local model = modelOf(target)
	if not model or not ActionAnim.Current(model) then
		return nil
	end
	local duration = model:GetAttribute(ActionAnim.DurationAttribute)
	local start = model:GetAttribute(ActionAnim.StartAttribute)
	if type(duration) == "number" and duration > 0 and type(start) == "number" then
		return math.max(0, duration - (Workspace:GetServerTimeNow() - start))
	end
	return nil
end

return ActionAnim
