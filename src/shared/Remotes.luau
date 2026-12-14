--!strict
-- Lista única de RemoteEvents (ver "Arquitectura de código").
-- El servidor los crea en ReplicatedStorage > Remotes al arrancar;
-- el cliente los obtiene con Remotes.Get(nombre).
--
-- Regla: el cliente solo PIDE cosas. Nunca envía cantidades de cacao,
-- daño ni rangos; el servidor revisa todo antes de actuar.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = {}

-- Nombre = descripción (cliente → servidor o servidor → cliente)
Remotes.Names = {
	RequestAction = "cliente → servidor: pedir una acción con nombre y objetivo (comprar, trabajo, casa, dormir)",
	Interact = "cliente → servidor: acción de la rueda hacia otro jugador",
	RespondRequest = "cliente → servidor: aceptar o rechazar una solicitud",
	ApprovalVote = "cliente → servidor: subir (+1) o bajar (-1) mi aprobación del Emperador",
	EmperorCommand = "cliente → servidor: salario, tributo, nombrar, decreto (solo el Emperador)",
	Notify = "servidor → cliente: aviso o decreto en pantalla",
	PromptRequest = "servidor → cliente: mostrar una solicitud con Aceptar y Rechazar",
	NeedGain = "servidor → cliente: letrero flotante \"+1% Alimentación\" cuando sube una necesidad",
	NpcSync = "ambos: el cliente dice hello; el servidor manda tramos y viajes de los NPC de ambiente",
}

local FOLDER_NAME = "Remotes"

-- Solo servidor: crea la carpeta y todos los RemoteEvents.
function Remotes.Setup(): Folder
	assert(RunService:IsServer(), "Remotes.Setup solo se llama en el servidor")
	local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME) :: Folder?
	if not folder then
		local newFolder = Instance.new("Folder")
		newFolder.Name = FOLDER_NAME
		newFolder.Parent = ReplicatedStorage
		folder = newFolder
	end
	assert(folder)
	for name in Remotes.Names do
		if not folder:FindFirstChild(name) then
			local remote = Instance.new("RemoteEvent")
			remote.Name = name
			remote.Parent = folder
		end
	end
	return folder
end

-- Servidor y cliente: devuelve el RemoteEvent (en el cliente espera a que exista).
function Remotes.Get(name: string): RemoteEvent
	assert(Remotes.Names[name], `RemoteEvent desconocido: {name}`)
	if RunService:IsServer() then
		local folder = Remotes.Setup()
		return folder:FindFirstChild(name) :: RemoteEvent
	end
	local folder = ReplicatedStorage:WaitForChild(FOLDER_NAME)
	return folder:WaitForChild(name) :: RemoteEvent
end

return Remotes
