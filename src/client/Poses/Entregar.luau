--!strict
-- Entregar o recibir algo con el brazo derecho (vender, comprar, pagar).
-- Dura lo que diga el servidor (0.9 s es lo normal); el brazo sube, espera y baja.

local rad = math.rad

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

return {
	FadeIn = 0.1,
	FadeOut = 0.2,
	Pose = function(t: number, set: (string, CFrame) -> (), info: any)
		local total = if info.Duration > 0 then info.Duration else 0.9
		local up = smooth(t / (total * 0.35))
		local down = smooth((t - total * 0.65) / (total * 0.35))
		local a = up * (1 - down)
		set("RightShoulder", CFrame.Angles(rad(72 * a), 0, rad(-6 * a)))
		set("RightElbow", CFrame.Angles(rad(18 * a), 0, 0))
		set("RightWrist", CFrame.Angles(rad(-10 * a), 0, 0))
		set("Waist", CFrame.Angles(rad(-8 * a), rad(-6 * a), 0))
		set("Neck", CFrame.Angles(rad(-8 * a), 0, 0))
	end,
}
