--!strict
-- Puesto de Códices de la plaza (Maxi, 17-dic; plan "Economía v2"): vende libros
-- que suben las MATERIAS del Calmécac.
--
--   * 5 materias (las aulas del Calmécac + la escuela de herbolaria). Cada
--     jugador tiene de 0 a 100 puntos por materia (atributo Materia_<Id> del
--     Player; DataService.GetSubject / SetSubject guardan al salir).
--   * 3 códices por materia (Tiers). Leer uno lo gasta y suma Gain puntos, pero
--     solo si ya sabes Min y sin pasar de Ceiling: los libros no llegan a 100,
--     el resto lo darán las clases del Calmécac (sin programar todavía).
--   * Al morir las materias vuelven a 0 (como la Sabiduría): se guardan al salir.
--   * El puesto copia los libros: existencias con tope por códice, se rellenan
--     solas (RestockSeconds) y los NPC compradores se llevan algunos
--     (MarketNpcService, nunca bajan de Floor). Precios fijos con la inflación;
--     el cacao gastado sale de la economía (no hay tributo: el jugador compra).
--   * Leer da además WisdomGain a la barra de Sabiduría.
--
-- Si Enabled = false el puesto dice "Coming soon".

export type Subject = { Id: string, Name: string, Short: string }
export type Tier = { Id: string, Gain: number, Min: number, Ceiling: number, Price: number }
export type Book = { Id: string, Subject: string, Tier: string, Gain: number, Min: number, Ceiling: number, Price: number }

local Subjects: { Subject } = {
	{ Id = "Estrellas", Name = "SUBJECT_ESTRELLAS", Short = "SUBJECT_ESTRELLAS_SHORT" },
	{ Id = "Palabra", Name = "SUBJECT_PALABRA", Short = "SUBJECT_PALABRA_SHORT" },
	{ Id = "Glifos", Name = "SUBJECT_GLIFOS", Short = "SUBJECT_GLIFOS_SHORT" },
	{ Id = "Leyes", Name = "SUBJECT_LEYES", Short = "SUBJECT_LEYES_SHORT" },
	{ Id = "Herbolaria", Name = "SUBJECT_HERBOLARIA", Short = "SUBJECT_HERBOLARIA_SHORT" },
}

local Tiers: { Tier } = {
	{ Id = "I", Gain = 10, Min = 0, Ceiling = 20, Price = 30 },
	{ Id = "II", Gain = 15, Min = 20, Ceiling = 45, Price = 80 },
	{ Id = "III", Gain = 25, Min = 45, Ceiling = 70, Price = 180 },
}

local SubjectsById: { [string]: Subject } = {}
for _, subject in Subjects do
	SubjectsById[subject.Id] = subject
end

local Books: { Book } = {}
local BooksById: { [string]: Book } = {}
local BooksBySubject: { [string]: { Book } } = {}
local Items: { any } = {}
for _, subject in Subjects do
	local list: { Book } = {}
	BooksBySubject[subject.Id] = list
	for _, tier in Tiers do
		local book: Book = {
			Id = `Codice_{subject.Id}_{tier.Id}`,
			Subject = subject.Id,
			Tier = tier.Id,
			Gain = tier.Gain,
			Min = tier.Min,
			Ceiling = tier.Ceiling,
			Price = tier.Price,
		}
		table.insert(Books, book)
		table.insert(list, book)
		BooksById[book.Id] = book
		table.insert(Items, {
			Id = book.Id, Name = `CODEX_{string.upper(subject.Id)}_{tier.Id}`, Short = `CODEX_{string.upper(subject.Id)}_{tier.Id}_SHORT`,
			Model = book.Id, Stack = 5, Kind = "Codex",
		})
	end
end

return {
	Enabled = true, -- false = el puesto dice "Coming soon"
	Subjects = Subjects,
	SubjectsById = SubjectsById,
	Tiers = Tiers,
	Books = Books,
	BooksById = BooksById,
	BooksBySubject = BooksBySubject,
	Items = Items,

	MaxPoints = 100,
	WisdomGain = 1, -- a la barra de Sabiduría por códice leído
	Attribute = "Materia_", -- atributo del Player: Materia_<Id> = puntos

	Tag = "PuestoCodices", -- Model o pieza del puesto; el [E] va en "Punto_E" o "Mostrador" (o la pieza más grande)
	CounterNames = { "Punto_E", "Mostrador" },
	PromptDistance = 12,
	MaxDistance = 18,
	Folder = "Codices", -- ReplicatedStorage.Codices: un atributo por códice = copias
	Cap = 6, -- copias de cada códice
	StartFraction = 0.5,
	RestockSeconds = 40, -- cada tanto el escriba copia 1 de cada códice que no esté lleno
	BuyForbiddenRoles = { Criminal = true },

	-- Puesto provisional si el mapa no lo tiene: (815, 866), acomodo v4.
	Placeholder = { Enabled = true, At = Vector3.new(815, 0, 866), Facing = Vector3.new(0, 0, 1) },
}
