--!strict
-- Colores y letra de todas las interfaces del juego, para que el HUD,
-- los tableros y los paneles se vean iguales. Estilo (referencia de Max):
-- marcos de piedra oscura con orilla dorada, esquinas y grecas turquesa.

return {
	Stone = Color3.fromRGB(44, 46, 48), -- piedra del panel
	StoneEdge = Color3.fromRGB(18, 18, 20), -- contorno
	PanelTransparency = 0.06,
	Track = Color3.fromRGB(20, 20, 22), -- fondo de las barras
	Gold = Color3.fromRGB(232, 178, 62),
	GoldDark = Color3.fromRGB(150, 108, 36),
	Turquoise = Color3.fromRGB(46, 176, 164),
	TurquoiseDark = Color3.fromRGB(24, 104, 100),
	Text = Color3.fromRGB(248, 242, 226),
	TextDim = Color3.fromRGB(206, 194, 168),
	Cacao = Color3.fromRGB(150, 88, 46),
	Health = Color3.fromRGB(86, 178, 60),
	Good = Color3.fromRGB(120, 214, 96),
	Bad = Color3.fromRGB(226, 70, 54),
	Gods = Color3.fromRGB(52, 178, 206), -- Alegría de los Dioses
	Reputation = Color3.fromRGB(88, 184, 66), -- Reputación del Imperio

	Needs = {
		Hunger = Color3.fromRGB(236, 150, 46),
		Thirst = Color3.fromRGB(72, 150, 232),
		Energy = Color3.fromRGB(240, 170, 40),
		Cleanliness = Color3.fromRGB(64, 196, 184),
		Wisdom = Color3.fromRGB(170, 116, 228),
	},

	Font = Font.fromEnum(Enum.Font.GothamBold),
	FontRegular = Font.fromEnum(Enum.Font.GothamMedium),
	-- Letra "histórica" solo para títulos como el rol sobre el panel.
	FontTitle = Font.new("rbxasset://fonts/families/Fondamento.json", Enum.FontWeight.Bold),
}
