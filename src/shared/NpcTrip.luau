--!strict
-- NpcTrip: dónde va un NPC de ambiente en cada momento (lo usan NpcService y NpcController).
--
-- Un tramo (Leg) es una línea de puntos sobre el piso. Un viaje (Trip) es una lista
-- de fases: caminar un tramo (de ida o al revés) o quedarse parado unos segundos.
-- Como todo sale del reloj del servidor (workspace:GetServerTimeNow()), todos los
-- jugadores ven al mismo NPC en el mismo lugar sin mandar posiciones por la red.
--
-- Por la red el viaje viaja así (Wire):
--   { i = id, m = molde, t = inicio, s = velocidad, l = carril, j = desvío,
--     a = aparece con desvanecido, b = se va con desvanecido, p = fases }
--   fase caminar = número del tramo (negativo = recorrido al revés)
--   fase parado  = { d = segundos, x = posición (si es la primera fase), f = punto al que mira }

local Config = require(script.Parent.Config)

local NpcTrip = {}

export type Leg = {
	points: { Vector3 },
	cum: { number }, -- distancia acumulada hasta cada punto
	length: number,
	wide: boolean, -- tramo de calzada: se camina por el carril (a la derecha)
	blend: boolean, -- último tramo de calzada: el carril se junta al centro al llegar a la isla
}

export type Phase = {
	start: number, -- segundos desde el inicio del viaje
	dur: number,
	leg: Leg?, -- nil = parado
	rev: boolean,
	pos: Vector3?, -- parado: dónde
	dir: Vector3?, -- parado: hacia dónde mira
}

export type Trip = {
	id: number,
	mold: string,
	t0: number,
	speed: number,
	lane: number,
	jitter: number,
	fadeIn: boolean,
	fadeOut: boolean,
	phases: { Phase },
	duration: number,
}

export type Wire = {
	i: number,
	m: string,
	t: number,
	s: number,
	l: number,
	j: number,
	a: boolean,
	b: boolean,
	p: { any },
}

export type LegWire = { i: number, w: boolean, e: boolean, p: { Vector3 } }

local FLAT = Vector3.new(1, 0, 1)
local LOOK_AHEAD = 2.5 -- studs: la dirección se mide entre un poco atrás y un poco adelante (giros suaves)

NpcTrip.BlendStuds = Config.Npcs.Network.CausewayBlend

function NpcTrip.MakeLeg(points: { Vector3 }, wide: boolean, blend: boolean): Leg
	local cum = { 0 }
	local total = 0
	for index = 2, #points do
		total += (points[index] - points[index - 1]).Magnitude
		cum[index] = total
	end
	return { points = points, cum = cum, length = total, wide = wide, blend = blend }
end

-- Punto del tramo a d studs de su primer punto.
local function pointAt(leg: Leg, d: number): Vector3
	local points, cum = leg.points, leg.cum
	local n = #points
	if d <= 0 or n == 1 then
		return points[1]
	end
	if d >= leg.length then
		return points[n]
	end
	local lo, hi = 1, n
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if cum[mid] <= d then
			lo = mid
		else
			hi = mid
		end
	end
	local span = cum[hi] - cum[lo]
	local alpha = if span > 0 then (d - cum[lo]) / span else 0
	return points[lo]:Lerp(points[hi], alpha)
end

local function flatUnit(v: Vector3): Vector3?
	local flat = v * FLAT
	if flat.Magnitude < 1e-3 then
		return nil
	end
	return flat.Unit
end

-- Posición y dirección caminando: elapsed = segundos dentro de la fase.
local function walkAt(trip: Trip, phase: Phase, elapsed: number): (Vector3, Vector3)
	local leg = phase.leg :: Leg
	local travelled = math.clamp(elapsed * trip.speed, 0, leg.length)
	local d = if phase.rev then leg.length - travelled else travelled
	local sign = if phase.rev then -1 else 1
	local center = pointAt(leg, d)
	local ahead = pointAt(leg, d + LOOK_AHEAD * sign)
	local behind = pointAt(leg, d - LOOK_AHEAD * sign)
	local dir = flatUnit(ahead - behind) or Vector3.new(0, 0, -1)
	local right = dir:Cross(Vector3.yAxis)
	local offset = trip.jitter
	if leg.wide then
		local factor = 1
		if leg.blend then
			factor = math.clamp((leg.length - d) / NpcTrip.BlendStuds, 0, 1)
		end
		-- El desvío normal se queda aunque el carril se junte al centro.
		local lane = trip.lane * factor
		offset = if math.abs(trip.jitter) > lane then trip.jitter else lane
	end
	return center + right * offset, dir
end

-- Convierte lo que llegó por la red. Devuelve nil si falta algún tramo.
function NpcTrip.FromWire(wire: Wire, legs: { [number]: Leg }): Trip?
	local trip: Trip = {
		id = wire.i,
		mold = wire.m,
		t0 = wire.t,
		speed = math.max(wire.s, 0.5),
		lane = wire.l,
		jitter = wire.j,
		fadeIn = wire.a,
		fadeOut = wire.b,
		phases = {},
		duration = 0,
	}
	local t = 0
	local lastPos: Vector3? = nil
	local lastDir: Vector3? = nil
	for _, raw in wire.p do
		if type(raw) == "number" then
			local leg = legs[math.abs(raw)]
			if not leg then
				return nil
			end
			local phase: Phase = { start = t, dur = leg.length / trip.speed, leg = leg, rev = raw < 0 }
			table.insert(trip.phases, phase)
			t += phase.dur
			lastPos, lastDir = walkAt(trip, phase, phase.dur)
		elseif type(raw) == "table" then
			local seconds = tonumber(raw.d) or 0
			local pos = lastPos or (if typeof(raw.x) == "Vector3" then raw.x else nil)
			if not pos then
				return nil
			end
			local dir = lastDir or Vector3.new(0, 0, -1)
			if typeof(raw.f) == "Vector3" then
				dir = flatUnit((raw.f :: Vector3) - pos) or dir
			end
			table.insert(trip.phases, { start = t, dur = seconds, rev = false, pos = pos, dir = dir })
			t += seconds
			lastPos, lastDir = pos, dir
		end
	end
	if #trip.phases == 0 then
		return nil
	end
	trip.duration = t
	return trip
end

-- Dónde está el NPC a "now" (hora del servidor). Devuelve posición de los pies,
-- dirección (plana), si va caminando y la opacidad (0 = invisible, 1 = normal).
-- Devuelve nil si el viaje no ha empezado o ya terminó. hint = fase donde buscar primero.
function NpcTrip.Evaluate(trip: Trip, now: number, fade: number, hint: number?): (Vector3?, Vector3?, boolean, number, number)
	local t = now - trip.t0
	if t < 0 or t > trip.duration then
		return nil, nil, false, 0, 1
	end
	local phases = trip.phases
	local index = math.clamp(hint or 1, 1, #phases)
	if phases[index].start > t then
		index = 1
	end
	while index < #phases and phases[index].start + phases[index].dur < t do
		index += 1
	end
	local phase = phases[index]
	local alpha = 1
	if fade > 0 then
		if trip.fadeIn and t < fade then
			alpha = t / fade
		end
		if trip.fadeOut and trip.duration - t < fade then
			alpha = math.min(alpha, (trip.duration - t) / fade)
		end
	end
	if phase.leg then
		local pos, dir = walkAt(trip, phase, t - phase.start)
		return pos, dir, true, alpha, index
	end
	return phase.pos, phase.dir, false, alpha, index
end

function NpcTrip.LegToWire(id: number, leg: Leg): LegWire
	return { i = id, w = leg.wide, e = leg.blend, p = leg.points }
end

function NpcTrip.LegFromWire(wire: LegWire): Leg
	return NpcTrip.MakeLeg(wire.p, wire.w == true, wire.e == true)
end

return NpcTrip
