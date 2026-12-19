--!strict
-- Textos de la creación de personaje al entrar (Max, 19-dic; Config.Onboarding).
-- Archivo aparte para no chocar con otros hilos que editan StringsEn y
-- StringsEs; Strings.luau los junta a las dos tablas al cargar.
-- Mismas claves en inglés y español; marcadores {name} idénticos.

local en: { [string]: string } = {
	ONB_GENDER_TITLE = "Select Gender",
	ONB_GENDER_HINT = "This only changes how your character looks.",
	ONB_SKIN_TITLE = "Select Skin Color",
	ONB_SKIN_HINT = "This choice is not important to gameplay.",
	ONB_FACE_TITLE = "Select Face",
	ONB_FACE_HINT = "Pick the face you like best.",
	ONB_ROLE_TITLE = "Select Role",
	ONB_ROLE_HINT = "Your clothes change with each role you pick.",
	ONB_TIP = "Tip: characters are not saved. Only your cacao is: you create a new character each time you play.",
	ONB_CONFIRM = "Confirm",
	ONB_BACK = "Back",
	ONB_START = "Start",
	ONB_WORKING = "Please wait...",
	ONB_CACAO = "Your cacao: {amount}",
	ONB_FREE = "Free",
	ONB_PRICE = "{price} cacao",
	ONB_LOCKED_PASS = "Coming soon (Game Pass)",
	ONB_LOCKED_LAW = "Closed by the Emperor's law",
	ONB_LOCKED_FULL = "Full ({quota} at most)",
	ONB_NEED_CACAO = "You need {missing} more cacao",
	ONB_THRONE_FREE = "The throne is empty. When you start, you will rule as Emperor.",
	ONB_CROWNED = "The throne was empty: you are the new Emperor!",
	ONB_ERR_INCOMPLETE = "Finish choosing your character first.",
	ONB_ERR_LOCKED = "That role is not available yet.",
	ONB_ERR_LAW = "The Emperor has closed that role by law.",
	ONB_ERR_FULL = "That role is full right now.",
	ONB_ERR_CACAO = "You don't have enough cacao for that role.",
	ONB_ERR_FAILED = "Something went wrong. Try again.",
}

local es: { [string]: string } = {
	ONB_GENDER_TITLE = "Elige tu género",
	ONB_GENDER_HINT = "Solo cambia cómo se ve tu personaje.",
	ONB_SKIN_TITLE = "Elige el color de tu piel",
	ONB_SKIN_HINT = "Esta elección no importa para jugar.",
	ONB_FACE_TITLE = "Elige tu rostro",
	ONB_FACE_HINT = "Escoge el rostro que más te guste.",
	ONB_ROLE_TITLE = "Elige tu rol",
	ONB_ROLE_HINT = "Tu ropa cambia con cada rol que escojas.",
	ONB_TIP = "Consejo: los personajes no se guardan. Solo se guarda tu cacao: cada vez que juegas creas un personaje nuevo.",
	ONB_CONFIRM = "Confirmar",
	ONB_BACK = "Atrás",
	ONB_START = "Empezar",
	ONB_WORKING = "Espera un momento...",
	ONB_CACAO = "Tu cacao: {amount}",
	ONB_FREE = "Gratis",
	ONB_PRICE = "{price} cacao",
	ONB_LOCKED_PASS = "Muy pronto (Game Pass)",
	ONB_LOCKED_LAW = "Cerrado por ley del Emperador",
	ONB_LOCKED_FULL = "Lleno (máximo {quota})",
	ONB_NEED_CACAO = "Te faltan {missing} cacao",
	ONB_THRONE_FREE = "El trono está vacío. Al empezar, gobernarás como Emperador.",
	ONB_CROWNED = "El trono estaba vacío: ¡eres el nuevo Emperador!",
	ONB_ERR_INCOMPLETE = "Primero termina de elegir tu personaje.",
	ONB_ERR_LOCKED = "Ese rol todavía no está disponible.",
	ONB_ERR_LAW = "El Emperador cerró ese rol por ley.",
	ONB_ERR_FULL = "Ese rol está lleno por ahora.",
	ONB_ERR_CACAO = "No tienes cacao suficiente para ese rol.",
	ONB_ERR_FAILED = "Algo salió mal. Inténtalo de nuevo.",
}

return { en = en, es = es }
