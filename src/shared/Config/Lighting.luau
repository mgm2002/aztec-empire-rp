--!strict
-- Luz del mundo por hora del día, agua del lago y fuegos.
-- (ReplicatedStorage > Shared > Config > Lighting)
--
-- Moments: momentos del día ordenados por Hour (0-24). El ciclo día-noche
-- interpola entre el anterior y el siguiente (smoothstep, números y Color3)
-- y aplica cada subtabla a Lighting o a su hijo de esa clase:
--   Lighting        -> Lighting
--   Atmosphere      -> Lighting.Atmosphere
--   ColorCorrection -> ColorCorrectionEffect
--   Bloom           -> BloomEffect
--   SunRays         -> SunRaysEffect
-- El clima suma encima (más bruma, menos brillo, etc.).
--
-- Base: los 10 momentos del script CicloDia del lugar (inspirados en las
-- reconstrucciones de Thomas Kole), con estos ajustes pedidos por Max:
--   * la luz de luna sube un 5 % (noche un poco menos oscura, sigue siendo noche)
--   * menos Bloom de día (el estuco blanco ya no "brilla") y más de noche (los fuegos sí)
--   * rayos de sol suaves en el amanecer y la tarde dorada

local C = Color3.fromRGB

-- Noche: azulada, con luz de luna. Max pidió (2026-12-08) que fuera más
-- clara: se ve por dónde caminas lejos de los fuegos, pero sigue siendo noche.
local NIGHT = {
	Lighting = {
		Brightness = 0.7,
		ExposureCompensation = 0.2,
		Ambient = C(36, 40, 58),
		OutdoorAmbient = C(96, 106, 145),
		ColorShift_Top = C(116, 131, 178),
		ColorShift_Bottom = C(10, 10, 16),
	},
	Atmosphere = { Color = C(44, 50, 70), Decay = C(16, 18, 28), Density = 0.3, Offset = 0.1, Glare = 0, Haze = 0.5 },
	ColorCorrection = { Saturation = -0.25, TintColor = C(208, 218, 255), Contrast = 0.1, Brightness = 0 },
	Bloom = { Intensity = 0.45, Threshold = 1.2, Size = 28 },
	SunRays = { Intensity = 0, Spread = 0.6 },
}

local function at(hour: number, moment: any)
	local copy = table.clone(moment)
	copy.Hour = hour
	return copy
end

local Lighting = {
	Moments = {
		at(0.0, NIGHT),
		at(4.8, NIGHT),
		{ -- antes del alba: violeta y con bruma del lago
			Hour = 5.6,
			Lighting = {
				Brightness = 0.85,
				ExposureCompensation = 0.15,
				Ambient = C(40, 40, 54),
				OutdoorAmbient = C(98, 98, 126),
				ColorShift_Top = C(150, 140, 180),
				ColorShift_Bottom = C(20, 20, 28),
			},
			Atmosphere = { Color = C(70, 66, 84), Decay = C(26, 24, 34), Density = 0.42, Offset = 0.2, Glare = 0, Haze = 1.4 },
			ColorCorrection = { Saturation = -0.15, TintColor = C(235, 230, 255), Contrast = 0.1, Brightness = 0 },
			Bloom = { Intensity = 0.4, Threshold = 1.3, Size = 28 },
			SunRays = { Intensity = 0.02, Spread = 0.6 },
		},
		{ -- amanecer dorado con mucha bruma (como la foto del sol sobre la calzada)
			Hour = 6.4,
			Lighting = {
				Brightness = 1.8,
				ExposureCompensation = 0.05,
				Ambient = C(62, 50, 40),
				OutdoorAmbient = C(122, 98, 78),
				ColorShift_Top = C(255, 188, 116),
				ColorShift_Bottom = C(60, 48, 40),
			},
			Atmosphere = { Color = C(228, 188, 128), Decay = C(150, 110, 78), Density = 0.5, Offset = 0.3, Glare = 1.0, Haze = 2.6 },
			ColorCorrection = { Saturation = -0.04, TintColor = C(255, 236, 220), Contrast = 0.12, Brightness = 0 },
			Bloom = { Intensity = 0.35, Threshold = 1.6, Size = 26 },
			SunRays = { Intensity = 0.12, Spread = 0.65 },
		},
		{ -- mañana
			Hour = 8.5,
			Lighting = {
				Brightness = 2.6,
				ExposureCompensation = 0.05,
				Ambient = C(64, 56, 48),
				OutdoorAmbient = C(124, 112, 98),
				ColorShift_Top = C(255, 226, 184),
				ColorShift_Bottom = C(66, 58, 50),
			},
			Atmosphere = { Color = C(206, 184, 150), Decay = C(128, 120, 106), Density = 0.36, Offset = 0.22, Glare = 0.5, Haze = 1.6 },
			ColorCorrection = { Saturation = -0.04, TintColor = C(255, 236, 220), Contrast = 0.12, Brightness = 0 },
			Bloom = { Intensity = 0.25, Threshold = 2.0, Size = 24 },
			SunRays = { Intensity = 0.06, Spread = 0.6 },
		},
		{ -- mediodía: claro, la bruma se va a lo lejos
			Hour = 12.5,
			Lighting = {
				Brightness = 3.0,
				ExposureCompensation = 0,
				Ambient = C(68, 64, 60),
				OutdoorAmbient = C(128, 124, 118),
				ColorShift_Top = C(255, 244, 228),
				ColorShift_Bottom = C(70, 66, 60),
			},
			Atmosphere = { Color = C(192, 190, 180), Decay = C(108, 118, 126), Density = 0.28, Offset = 0.18, Glare = 0.2, Haze = 1.0 },
			ColorCorrection = { Saturation = -0.04, TintColor = C(255, 240, 228), Contrast = 0.12, Brightness = 0 },
			Bloom = { Intensity = 0.2, Threshold = 2.2, Size = 24 },
			SunRays = { Intensity = 0.04, Spread = 0.55 },
		},
		{ -- tarde dorada (la hora "bonita" del Templo Mayor)
			Hour = 16.9,
			Lighting = {
				Brightness = 2.7,
				ExposureCompensation = 0.08,
				Ambient = C(64, 54, 46),
				OutdoorAmbient = C(132, 112, 98),
				ColorShift_Top = C(255, 212, 158),
				ColorShift_Bottom = C(72, 56, 46),
			},
			Atmosphere = { Color = C(222, 190, 142), Decay = C(156, 132, 112), Density = 0.32, Offset = 0.2, Glare = 0.75, Haze = 2.0 },
			ColorCorrection = { Saturation = -0.04, TintColor = C(255, 236, 220), Contrast = 0.12, Brightness = 0 },
			Bloom = { Intensity = 0.3, Threshold = 1.8, Size = 26 },
			SunRays = { Intensity = 0.1, Spread = 0.65 },
		},
		{ -- ocaso naranja
			Hour = 18.4,
			Lighting = {
				Brightness = 1.6,
				ExposureCompensation = 0.1,
				Ambient = C(52, 40, 36),
				OutdoorAmbient = C(110, 84, 72),
				ColorShift_Top = C(255, 158, 90),
				ColorShift_Bottom = C(50, 38, 34),
			},
			Atmosphere = { Color = C(214, 146, 92), Decay = C(90, 64, 62), Density = 0.4, Offset = 0.24, Glare = 1.2, Haze = 2.2 },
			ColorCorrection = { Saturation = -0.04, TintColor = C(255, 232, 214), Contrast = 0.12, Brightness = 0 },
			Bloom = { Intensity = 0.35, Threshold = 1.5, Size = 28 },
			SunRays = { Intensity = 0.12, Spread = 0.7 },
		},
		{ -- crepúsculo
			Hour = 19.6,
			Lighting = {
				Brightness = 0.9,
				ExposureCompensation = 0.1,
				Ambient = C(42, 38, 50),
				OutdoorAmbient = C(96, 86, 110),
				ColorShift_Top = C(170, 120, 130),
				ColorShift_Bottom = C(26, 22, 28),
			},
			Atmosphere = { Color = C(86, 70, 80), Decay = C(34, 28, 38), Density = 0.38, Offset = 0.16, Glare = 0.3, Haze = 1.2 },
			ColorCorrection = { Saturation = -0.1, TintColor = C(245, 230, 240), Contrast = 0.1, Brightness = 0 },
			Bloom = { Intensity = 0.4, Threshold = 1.3, Size = 28 },
			SunRays = { Intensity = 0.03, Spread = 0.6 },
		},
		at(20.6, NIGHT),
	},

	-- Valores que no cambian con la hora. Los aplica una vez el script del lugar
	-- (tools/mundo); el ciclo día-noche no necesita tocarlos.
	Static = {
		GlobalShadows = true,
		ShadowSoftness = 0.2,
		EnvironmentDiffuseScale = 1,
		EnvironmentSpecularScale = 0.7,
		-- desenfoque lejano muy leve (antes se veía borroso a media distancia)
		DepthOfField = { FarIntensity = 0.04, FocusDistance = 120, InFocusRadius = 260, NearIntensity = 0 },
	},

	-- Agua del lago: turbia, verde-café (como en las reconstrucciones de Kole).
	Water = {
		WaterColor = C(52, 66, 48),
		WaterTransparency = 0.15,
		WaterReflectance = 0.6,
		WaterWaveSize = 0.06,
		WaterWaveSpeed = 4,
	},

	-- Fuegos (FireService y FireFxController).
	Fires = {
		-- Se prenden solos al oscurecer y se apagan al amanecer. Las horas
		-- (18:40 y 6:20) están en Config.Time.LightsOnHour / LightsOffHour.
		AutoCycle = true,
		-- Un fuego con este atributo en true nunca se apaga solo (p. ej. el fuego del templo).
		AlwaysOnAttribute = "SiempreEncendido",
		ActionOn = "Encender fuego",
		ActionOff = "Apagar fuego",
		-- Titileo de la luz (solo en el cliente, solo fuegos cercanos).
		FlickerDistance = 160,
		FlickerAmount = 0.14, -- ±14 % del brillo
		-- Más allá de esta distancia (más el alcance de cada luz) el cliente quita
		-- los Fire y PointLight lejanos para subir los FPS de noche. 0 = apagado.
		CullDistance = 380,
	},
}

return Lighting
