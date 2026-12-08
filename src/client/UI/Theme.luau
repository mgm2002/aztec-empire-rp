--!strict
-- Colores y letra de todas las interfaces del juego, para que el HUD,
-- los tableros y los paneles se vean iguales. Estilo: panel oscuro de
-- obsidiana con orilla dorada y acentos turquesa.

return {
	Panel = Color3.fromRGB(24, 19, 16), -- obsidiana
	PanelTransparency = 0.2,
	Track = Color3.fromRGB(58, 48, 40), -- fondo de las barras
	Gold = Color3.fromRGB(226, 172, 62),
	Turquoise = Color3.fromRGB(64, 190, 178),
	Text = Color3.fromRGB(246, 238, 220),
	TextDim = Color3.fromRGB(196, 182, 156),
	Cacao = Color3.fromRGB(150, 88, 46),
	Health = Color3.fromRGB(198, 52, 44),
	Good = Color3.fromRGB(120, 200, 96),
	Bad = Color3.fromRGB(232, 78, 62),

	Needs = {
		Hunger = Color3.fromRGB(236, 164, 52),
		Thirst = Color3.fromRGB(72, 150, 232),
		Energy = Color3.fromRGB(240, 214, 72),
		Cleanliness = Color3.fromRGB(64, 190, 178),
		Wisdom = Color3.fromRGB(168, 112, 224),
	},

	Font = Font.fromEnum(Enum.Font.GothamBold),
	FontRegular = Font.fromEnum(Enum.Font.GothamMedium),
	Corner = UDim.new(0, 10),
}
