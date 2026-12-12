-- IdolosMurales.luau: convierte en "ídolos" los murales de los templos que ya están
-- colocados en Workspace.Arte_de_los_Dioses.Murales (sin volver a correr ColocarArte).
-- Les pone la etiqueta "Idolo", el atributo Dios y una Attachment "Aviso" abajo,
-- frente al mural. Al darle Play, IdolService les pone el aviso [E] Rezar.
-- Uso: pegar en la barra de comandos de Studio y ejecutar. Se puede repetir. Ctrl+Z deshace.

local CollectionService = game:GetService("CollectionService")
local ChangeHistoryService = game:GetService("ChangeHistoryService")

local DIOS = {
	Mural_TM_Tlaloc = "Tlaloc",
	Mural_TM_Huitzilopochtli = "Huitzilopochtli",
	Mural_Casita_Tlaloc = "Tlaloc",
	Mural_Casita_Huitzilopochtli = "Huitzilopochtli",
	Mural_Ehecatl_Fondo = "Quetzalcoatl",
	Mural_Ehecatl_Norte = "Serpiente",
	Mural_Ehecatl_Sur = "Serpiente",
	Mural_Calzada_Rojo = "Serpiente",
	Mural_Calzada_Azul = "Tlaloc",
	Mural_Calzada_Turquesa = "Quetzalcoatl",
	Mural_Calzada_Guinda = "Lucero",
	Mural_Templo_Aguilas = "Huitzilopochtli",
	Mural_Templo_Jaguar = "Guerrero",
}

local murales = workspace:FindFirstChild("Arte_de_los_Dioses")
murales = murales and murales:FindFirstChild("Murales")
if not murales then
	warn("[Ídolos] No encontré Workspace.Arte_de_los_Dioses.Murales")
	return
end
local grabacion = ChangeHistoryService:TryBeginRecording("Murales como ídolos")
local n = 0
for nombre, dios in DIOS do
	local c = murales:FindFirstChild(nombre)
	if c and c:IsA("BasePart") then
		c:SetAttribute("Dios", dios)
		CollectionService:AddTag(c, "Idolo")
		local aviso = c:FindFirstChild("Aviso")
		if not aviso then
			aviso = Instance.new("Attachment")
			aviso.Name = "Aviso"
			aviso.Parent = c
		end
		local mira = c.CFrame.LookVector -- el frente del mural (GIRO 180 de ColocarArte)
		aviso.Position = c.CFrame:PointToObjectSpace(c.Position + mira * 3 - Vector3.new(0, c.Size.Y / 2, 0))
		n += 1
	else
		warn(`[Ídolos] Falta el mural {nombre}`)
	end
end
if grabacion then
	ChangeHistoryService:FinishRecording(grabacion, Enum.FinishRecordingOperation.Commit)
end
print(`[Ídolos] {n} murales listos para rezar`)
