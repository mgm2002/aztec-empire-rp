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
--   * amaneceres y atardeceres más impresionantes (Max, 2026-12-10): hora azul,
--     aurora rosa, sol grande y naranja con halo, nubes teñidas y resplandor
--     morado después del ocaso. Sky.SunAngularSize agranda el sol cerca del
--     horizonte y Clouds.Color tiñe las nubes (las aplica SkyController).

local C = Color3.fromRGB

-- Noche: azulada, con luz de luna. Max pidió (2026-12-08) que fuera más
-- clara: se ve por dónde caminas lejos de los fuegos, pero sigue siendo noche.
local NIGHT = {
	Sky = { SunAngularSize = 21 },
	Clouds = { Color = C(70, 78, 110) },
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
		{ -- hora azul antes del alba: el lago y el cielo azul profundo
			Hour = 5.2,
			Lighting = {
				Brightness = 0.8,
				ExposureCompensation = 0.15,
				Ambient = C(36, 40, 62),
				OutdoorAmbient = C(92, 100, 140),
				ColorShift_Top = C(120, 130, 190),
				ColorShift_Bottom = C(14, 14, 24),
			},
			Atmosphere = { Color = C(54, 62, 100), Decay = C(22, 24, 44), Density = 0.38, Offset = 0.15, Glare = 0, Haze = 1.2 },
			ColorCorrection = { Saturation = -0.1, TintColor = C(215, 222, 255), Contrast = 0.1, Brightness = 0 },
			Bloom = { Intensity = 0.4, Threshold = 1.3, Size = 28 },
			SunRays = { Intensity = 0, Spread = 0.6 },
			Sky = { SunAngularSize = 21 },
			Clouds = { Color = C(90, 100, 140) },
		},
		{ -- aurora: el horizonte se pinta de rosa y violeta
			Hour = 5.75,
			Lighting = {
				Brightness = 1.0,
				ExposureCompensation = 0.15,
				Ambient = C(52, 42, 58),
				OutdoorAmbient = C(120, 96, 128),
				ColorShift_Top = C(230, 140, 170),
				ColorShift_Bottom = C(30, 22, 32),
			},
			Atmosphere = { Color = C(214, 120, 150), Decay = C(96, 52, 92), Density = 0.44, Offset = 0.24, Glare = 0.6, Haze = 2.6 },
			ColorCorrection = { Saturation = 0.12, TintColor = C(255, 222, 232), Contrast = 0.12, Brightness = 0 },
			Bloom = { Intensity = 0.45, Threshold = 1.3, Size = 28 },
			SunRays = { Intensity = 0.06, Spread = 0.7 },
			Sky = { SunAngularSize = 24 },
			Clouds = { Color = C(235, 160, 185) },
		},
		{ -- sale el sol: disco grande y naranja, halo en la bruma del lago
			Hour = 6.3,
			Lighting = {
				Brightness = 1.6,
				ExposureCompensation = 0.1,
				Ambient = C(66, 48, 40),
				OutdoorAmbient = C(132, 96, 74),
				ColorShift_Top = C(255, 150, 70),
				ColorShift_Bottom = C(64, 44, 36),
			},
			Atmosphere = { Color = C(255, 150, 72), Decay = C(168, 82, 60), Density = 0.46, Offset = 0.3, Glare = 2.2, Haze = 3.0 },
			ColorCorrection = { Saturation = 0.2, TintColor = C(255, 226, 206), Contrast = 0.18, Brightness = 0 },
			Bloom = { Intensity = 0.5, Threshold = 1.2, Size = 30 },
			SunRays = { Intensity = 0.24, Spread = 0.85 },
			Sky = { SunAngularSize = 32 },
			Clouds = { Color = C(255, 180, 130) },
		},
		{ -- mañana dorada
			Hour = 7.2,
			Lighting = {
				Brightness = 2.2,
				ExposureCompensation = 0.05,
				Ambient = C(66, 54, 44),
				OutdoorAmbient = C(128, 106, 86),
				ColorShift_Top = C(255, 200, 130),
				ColorShift_Bottom = C(64, 52, 44),
			},
			Atmosphere = { Color = C(240, 192, 124), Decay = C(150, 112, 82), Density = 0.4, Offset = 0.26, Glare = 1.2, Haze = 2.2 },
			ColorCorrection = { Saturation = 0.08, TintColor = C(255, 234, 214), Contrast = 0.14, Brightness = 0 },
			Bloom = { Intensity = 0.35, Threshold = 1.6, Size = 26 },
			SunRays = { Intensity = 0.14, Spread = 0.7 },
			Sky = { SunAngularSize = 24 },
			Clouds = { Color = C(255, 225, 195) },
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
			Sky = { SunAngularSize = 21 },
			Clouds = { Color = C(255, 245, 230) },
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
			Sky = { SunAngularSize = 21 },
			Clouds = { Color = C(255, 255, 255) },
		},
		{ -- tarde dorada (la hora "bonita" del Templo Mayor)
			Hour = 16.6,
			Lighting = {
				Brightness = 2.7,
				ExposureCompensation = 0.08,
				Ambient = C(64, 54, 46),
				OutdoorAmbient = C(132, 112, 98),
				ColorShift_Top = C(255, 212, 158),
				ColorShift_Bottom = C(72, 56, 46),
			},
			Atmosphere = { Color = C(222, 190, 142), Decay = C(156, 132, 112), Density = 0.32, Offset = 0.2, Glare = 0.75, Haze = 2.0 },
			ColorCorrection = { Saturation = 0.0, TintColor = C(255, 236, 220), Contrast = 0.12, Brightness = 0 },
			Bloom = { Intensity = 0.3, Threshold = 1.8, Size = 26 },
			SunRays = { Intensity = 0.1, Spread = 0.65 },
			Sky = { SunAngularSize = 22 },
			Clouds = { Color = C(255, 235, 210) },
		},
		{ -- hora dorada intensa: todo se vuelve ámbar
			Hour = 17.6,
			Lighting = {
				Brightness = 2.3,
				ExposureCompensation = 0.1,
				Ambient = C(66, 50, 40),
				OutdoorAmbient = C(136, 104, 82),
				ColorShift_Top = C(255, 180, 100),
				ColorShift_Bottom = C(70, 50, 40),
			},
			Atmosphere = { Color = C(250, 172, 92), Decay = C(166, 108, 80), Density = 0.36, Offset = 0.22, Glare = 1.6, Haze = 2.4 },
			ColorCorrection = { Saturation = 0.14, TintColor = C(255, 228, 204), Contrast = 0.15, Brightness = 0 },
			Bloom = { Intensity = 0.4, Threshold = 1.5, Size = 28 },
			SunRays = { Intensity = 0.18, Spread = 0.75 },
			Sky = { SunAngularSize = 26 },
			Clouds = { Color = C(255, 200, 150) },
		},
		{ -- ocaso: sol enorme y rojo-naranja, cielo encendido
			Hour = 18.3,
			Lighting = {
				Brightness = 1.5,
				ExposureCompensation = 0.12,
				Ambient = C(60, 40, 36),
				OutdoorAmbient = C(128, 84, 70),
				ColorShift_Top = C(255, 118, 58),
				ColorShift_Bottom = C(58, 36, 32),
			},
			Atmosphere = { Color = C(255, 120, 62), Decay = C(160, 58, 70), Density = 0.44, Offset = 0.26, Glare = 2.6, Haze = 3.0 },
			ColorCorrection = { Saturation = 0.24, TintColor = C(255, 214, 198), Contrast = 0.18, Brightness = 0 },
			Bloom = { Intensity = 0.55, Threshold = 1.1, Size = 30 },
			SunRays = { Intensity = 0.26, Spread = 0.9 },
			Sky = { SunAngularSize = 34 },
			Clouds = { Color = C(255, 140, 100) },
		},
		{ -- resplandor: rosas y morados después de que se mete el sol
			Hour = 18.9,
			Lighting = {
				Brightness = 0.95,
				ExposureCompensation = 0.12,
				Ambient = C(50, 38, 54),
				OutdoorAmbient = C(112, 84, 118),
				ColorShift_Top = C(210, 110, 150),
				ColorShift_Bottom = C(34, 24, 36),
			},
			Atmosphere = { Color = C(200, 92, 124), Decay = C(80, 40, 80), Density = 0.42, Offset = 0.2, Glare = 0.8, Haze = 2.2 },
			ColorCorrection = { Saturation = 0.18, TintColor = C(255, 212, 236), Contrast = 0.14, Brightness = 0 },
			Bloom = { Intensity = 0.5, Threshold = 1.2, Size = 30 },
			SunRays = { Intensity = 0.06, Spread = 0.7 },
			Sky = { SunAngularSize = 26 },
			Clouds = { Color = C(220, 120, 160) },
		},
		{ -- crepúsculo azul
			Hour = 19.6,
			Lighting = {
				Brightness = 0.8,
				ExposureCompensation = 0.12,
				Ambient = C(40, 40, 58),
				OutdoorAmbient = C(92, 96, 130),
				ColorShift_Top = C(130, 130, 190),
				ColorShift_Bottom = C(20, 20, 30),
			},
			Atmosphere = { Color = C(70, 72, 112), Decay = C(28, 28, 50), Density = 0.36, Offset = 0.15, Glare = 0.2, Haze = 1.2 },
			ColorCorrection = { Saturation = -0.05, TintColor = C(222, 226, 255), Contrast = 0.1, Brightness = 0 },
			Bloom = { Intensity = 0.45, Threshold = 1.2, Size = 28 },
			SunRays = { Intensity = 0.02, Spread = 0.6 },
			Sky = { SunAngularSize = 21 },
			Clouds = { Color = C(80, 88, 125) },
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
