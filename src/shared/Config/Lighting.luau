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
--   * amaneceres y atardeceres con hora azul, aurora, nubes teñidas y resplandor
--     después del ocaso (Max, 2026-12-10). El 2026-12-12 Max dijo que
--     quedaron muy intensos: "que haya atardeceres bonitos, pero no tan
--     intensos". Valores a medio camino: naranjas y rosas suaves, poca
--     saturación, menos destello y un sol algo más grande en el horizonte. Sky.SunAngularSize agranda el sol cerca
--     del horizonte y Clouds.Color tiñe las nubes (las aplica SkyController).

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
		{ -- aurora: rosa suave entre la bruma
			Hour = 5.75,
			Lighting = {
				Brightness = 1.0,
				ExposureCompensation = 0.15,
				Ambient = C(48, 44, 58),
				OutdoorAmbient = C(112, 100, 124),
				ColorShift_Top = C(215, 150, 172),
				ColorShift_Bottom = C(28, 24, 32),
			},
			Atmosphere = { Color = C(182, 122, 140), Decay = C(84, 56, 86), Density = 0.42, Offset = 0.22, Glare = 0.45, Haze = 2.3 },
			ColorCorrection = { Saturation = 0.03, TintColor = C(248, 226, 234), Contrast = 0.1, Brightness = 0 },
			Bloom = { Intensity = 0.4, Threshold = 1.3, Size = 28 },
			SunRays = { Intensity = 0.05, Spread = 0.65 },
			Sky = { SunAngularSize = 23 },
			Clouds = { Color = C(215, 165, 182) },
		},
		{ -- sale el sol: disco naranja con halo suave en la bruma del lago
			Hour = 6.3,
			Lighting = {
				Brightness = 1.6,
				ExposureCompensation = 0.1,
				Ambient = C(60, 50, 44),
				OutdoorAmbient = C(126, 104, 86),
				ColorShift_Top = C(248, 166, 98),
				ColorShift_Bottom = C(60, 46, 38),
			},
			Atmosphere = { Color = C(240, 160, 96), Decay = C(154, 92, 70), Density = 0.44, Offset = 0.28, Glare = 1.6, Haze = 2.7 },
			ColorCorrection = { Saturation = 0.08, TintColor = C(255, 230, 210), Contrast = 0.15, Brightness = 0 },
			Bloom = { Intensity = 0.44, Threshold = 1.3, Size = 28 },
			SunRays = { Intensity = 0.18, Spread = 0.7 },
			Sky = { SunAngularSize = 27 },
			Clouds = { Color = C(248, 194, 154) },
		},
		{ -- mañana dorada
			Hour = 7.2,
			Lighting = {
				Brightness = 2.2,
				ExposureCompensation = 0.05,
				Ambient = C(66, 56, 46),
				OutdoorAmbient = C(128, 108, 90),
				ColorShift_Top = C(255, 206, 146),
				ColorShift_Bottom = C(64, 54, 46),
			},
			Atmosphere = { Color = C(232, 192, 136), Decay = C(146, 118, 92), Density = 0.38, Offset = 0.24, Glare = 1.0, Haze = 2.1 },
			ColorCorrection = { Saturation = 0.03, TintColor = C(255, 236, 220), Contrast = 0.12, Brightness = 0 },
			Bloom = { Intensity = 0.3, Threshold = 1.8, Size = 26 },
			SunRays = { Intensity = 0.11, Spread = 0.65 },
			Sky = { SunAngularSize = 23 },
			Clouds = { Color = C(252, 230, 204) },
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
		{ -- hora dorada: todo se vuelve ámbar, sin exagerar
			Hour = 17.6,
			Lighting = {
				Brightness = 2.4,
				ExposureCompensation = 0.1,
				Ambient = C(64, 52, 44),
				OutdoorAmbient = C(134, 110, 92),
				ColorShift_Top = C(255, 188, 116),
				ColorShift_Bottom = C(70, 54, 44),
			},
			Atmosphere = { Color = C(242, 176, 110), Decay = C(160, 114, 88), Density = 0.34, Offset = 0.22, Glare = 1.3, Haze = 2.3 },
			ColorCorrection = { Saturation = 0.06, TintColor = C(255, 230, 208), Contrast = 0.14, Brightness = 0 },
			Bloom = { Intensity = 0.36, Threshold = 1.6, Size = 26 },
			SunRays = { Intensity = 0.15, Spread = 0.7 },
			Sky = { SunAngularSize = 24 },
			Clouds = { Color = C(252, 208, 166) },
		},
		{ -- ocaso: sol naranja con halo y cielo encendido, pero suave
			Hour = 18.3,
			Lighting = {
				Brightness = 1.5,
				ExposureCompensation = 0.12,
				Ambient = C(54, 42, 38),
				OutdoorAmbient = C(122, 88, 74),
				ColorShift_Top = C(250, 138, 78),
				ColorShift_Bottom = C(56, 40, 34),
			},
			Atmosphere = { Color = C(236, 134, 82), Decay = C(136, 66, 68), Density = 0.4, Offset = 0.24, Glare = 1.9, Haze = 2.7 },
			ColorCorrection = { Saturation = 0.1, TintColor = C(255, 222, 206), Contrast = 0.15, Brightness = 0 },
			Bloom = { Intensity = 0.46, Threshold = 1.25, Size = 28 },
			SunRays = { Intensity = 0.19, Spread = 0.75 },
			Sky = { SunAngularSize = 29 },
			Clouds = { Color = C(242, 156, 122) },
		},
		{ -- resplandor: rosa y morado suaves después de que se mete el sol
			Hour = 18.9,
			Lighting = {
				Brightness = 0.95,
				ExposureCompensation = 0.12,
				Ambient = C(46, 40, 52),
				OutdoorAmbient = C(108, 88, 116),
				ColorShift_Top = C(194, 122, 150),
				ColorShift_Bottom = C(30, 24, 34),
			},
			Atmosphere = { Color = C(170, 98, 122), Decay = C(72, 44, 76), Density = 0.4, Offset = 0.2, Glare = 0.6, Haze = 2.0 },
			ColorCorrection = { Saturation = 0.06, TintColor = C(248, 218, 236), Contrast = 0.11, Brightness = 0 },
			Bloom = { Intensity = 0.46, Threshold = 1.2, Size = 28 },
			SunRays = { Intensity = 0.045, Spread = 0.65 },
			Sky = { SunAngularSize = 24 },
			Clouds = { Color = C(186, 120, 150) },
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
		ShadowSoftness = 0.5, -- sombras suaves: el parpadeo de las hojas se nota menos (Max, 13-dic)
		EnvironmentDiffuseScale = 1,
		EnvironmentSpecularScale = 0.7,
		-- desenfoque lejano muy leve (antes se veía borroso a media distancia)
		DepthOfField = { FarIntensity = 0.04, FocusDistance = 120, InFocusRadius = 260, NearIntensity = 0 },
	},

	-- Agua del lago: turbia, verde-café (como en las reconstrucciones de Kole).
	-- Max (2026-12-13) la pidió más turbia: casi no se transparenta y refleja
	-- menos el cielo (con Reflectance 0.6 copiaba el azul y se veía limpia).
	-- Los aplica tools/mundo/MejorasMundo (Agua) una vez en el lugar.
	Water = {
		WaterColor = C(60, 68, 52),
		WaterTransparency = 0.05,
		WaterReflectance = 0.3,
		WaterWaveSize = 0.05,
		WaterWaveSpeed = 4,
	},

	-- Bajo el agua (UnderwaterController + SkyController): mientras la cámara
	-- está dentro del agua se ve poco, como en agua turbia. Max (2026-12-13).
	-- La transparencia del agua sola no alcanza: ya está casi en el mínimo.
	Underwater = {
		FadeSeconds = 0.25, -- entrar y salir del agua no es un corte seco
		-- Niebla espesa verde-café (se mezcla sobre la Atmosphere del momento).
		Atmosphere = {
			Density = 0.6,
			Offset = 0.6,
			Haze = 2,
			Glare = 0,
			Color = C(58, 66, 46),
			Decay = C(34, 40, 28),
		},
		-- Un poco más oscuro y verde turbio (ColorCorrection propio, en la cámara).
		ColorCorrection = {
			Brightness = -0.05,
			Contrast = 0.05,
			Saturation = -0.2,
			TintColor = C(200, 215, 180),
		},
		BlurSize = 4, -- desenfoque leve
	},

	-- Fuegos (FireService y FireFxController).
	Fires = {
		-- Se prenden solos al oscurecer y se apagan al amanecer. Las horas
		-- (18:40 y 6:20) están en Config.Time.LightsOnHour / LightsOffHour.
		AutoCycle = true,
		-- Un fuego con este atributo en true nunca se apaga solo (p. ej. el fuego del templo).
		AlwaysOnAttribute = "SiempreEncendido",
		-- Claves de Strings del aviso [E] (inglés: "Light fire" / "Put out fire").
		ActionOn = "FIRE_LIGHT",
		ActionOff = "FIRE_PUT_OUT",
		-- Titileo de la luz (solo en el cliente, solo fuegos cercanos).
		FlickerDistance = 160,
		FlickerAmount = 0.14, -- ±14 % del brillo
		-- Más allá de esta distancia (más el alcance de cada luz) el cliente quita
		-- los Fire y PointLight lejanos para subir los FPS de noche. 0 = apagado.
		CullDistance = 380,
	},
}

return Lighting
