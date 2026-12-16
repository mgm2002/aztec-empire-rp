--!strict
-- Esperar con la cuerda de la red en las dos manos (pesca). Se mece un poco;
-- cuando pican (atributo PescaEstado = "pica" del personaje) los brazos dan
-- tirones. Sin fin: la para el servidor.

local rad = math.rad

return {
	FadeIn = 0.25,
	FadeOut = 0.2,
	Pose = function(t: number, set: (string, CFrame) -> (), info: any)
		local biting = info.Model:GetAttribute("PescaEstado") == "pica"
		local sway = math.sin(t * 1.6)
		local tug = if biting then math.abs(math.sin(t * 16)) else 0
		set("RightShoulder", CFrame.Angles(rad(42 + 3 * sway + 14 * tug), 0, rad(-6)))
		set("RightElbow", CFrame.Angles(rad(34 - 10 * tug), 0, 0))
		set("RightWrist", CFrame.Angles(rad(-8), 0, 0))
		set("LeftShoulder", CFrame.Angles(rad(38 + 3 * sway + 14 * tug), 0, rad(14)))
		set("LeftElbow", CFrame.Angles(rad(46 - 10 * tug), 0, 0))
		set("Waist", CFrame.Angles(rad(-6 - 6 * tug), 0, 0))
		set("Neck", CFrame.Angles(rad(-14), 0, 0))
	end,
}
