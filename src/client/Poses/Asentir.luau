--!strict
-- Asentir con la cabeza dos veces (el vendedor cuando le compras o le vendes).

local rad = math.rad

return {
	FadeIn = 0.08,
	FadeOut = 0.15,
	Pose = function(t: number, set: (string, CFrame) -> (), _info: any)
		local nod = math.abs(math.sin(t * math.pi * 2.2))
		set("Neck", CFrame.Angles(rad(-16 * nod), 0, 0))
		set("Waist", CFrame.Angles(rad(-4 * nod), 0, 0))
	end,
}
