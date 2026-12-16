--!strict
-- Curva suave por tiempo para cámaras de cine (Catmull-Rom no uniforme,
-- forma de Barry y Goldman). Cada punto tiene un tiempo T; la curva pasa
-- por todos los puntos justo en su tiempo y la velocidad no da saltos al
-- cruzar un punto aunque los tramos duren distinto.
--
--   local path = Spline.new({
--     { T = 0, Position = ..., Look = ..., Extra = Vector3.new(fov, fog, roll) },
--     ...
--   })
--   local position, look, extra = path:At(3.5)
--
-- Look es un punto al que mira la cámara (no una dirección): se interpola
-- igual que la posición, así el giro también es suave.

export type Point = {
	T: number,
	Position: Vector3,
	Look: Vector3,
	Extra: Vector3, -- (Fov, Fog, Roll): números que también se suavizan
}

export type Path = {
	Points: { Point },
	StartTime: number,
	EndTime: number,
	At: (self: Path, t: number) -> (Vector3, Vector3, Vector3),
}

local Spline = {}
Spline.__index = Spline

-- Interpolación de Barry-Goldman entre p1 y p2 con vecinos p0 y p3.
local function barryGoldman(
	p0: Vector3,
	p1: Vector3,
	p2: Vector3,
	p3: Vector3,
	t0: number,
	t1: number,
	t2: number,
	t3: number,
	t: number
): Vector3
	local a1 = p0 * ((t1 - t) / (t1 - t0)) + p1 * ((t - t0) / (t1 - t0))
	local a2 = p1 * ((t2 - t) / (t2 - t1)) + p2 * ((t - t1) / (t2 - t1))
	local a3 = p2 * ((t3 - t) / (t3 - t2)) + p3 * ((t - t2) / (t3 - t2))
	local b1 = a1 * ((t2 - t) / (t2 - t0)) + a2 * ((t - t0) / (t2 - t0))
	local b2 = a2 * ((t3 - t) / (t3 - t1)) + a3 * ((t - t1) / (t3 - t1))
	return b1 * ((t2 - t) / (t2 - t1)) + b2 * ((t - t1) / (t2 - t1))
end

-- Punto fantasma antes del primero / después del último: sigue la línea
-- del primer / último tramo, así la cámara entra y sale en línea recta.
local function phantom(edge: Point, inner: Point): Point
	return {
		T = edge.T + (edge.T - inner.T),
		Position = edge.Position + (edge.Position - inner.Position),
		Look = edge.Look + (edge.Look - inner.Look),
		Extra = edge.Extra + (edge.Extra - inner.Extra),
	}
end

function Spline.new(points: { Point }): Path
	assert(#points >= 1, "Spline: hace falta al menos un punto")
	local sorted = table.clone(points)
	table.sort(sorted, function(a, b)
		return a.T < b.T
	end)
	-- Dos puntos con el mismo tiempo romperían la fórmula: se separan un poco.
	for index = 2, #sorted do
		if sorted[index].T <= sorted[index - 1].T then
			local copy = table.clone(sorted[index])
			copy.T = sorted[index - 1].T + 0.01
			sorted[index] = copy
		end
	end
	local self = setmetatable({
		Points = sorted,
		StartTime = sorted[1].T,
		EndTime = sorted[#sorted].T,
	}, Spline)
	return (self :: any) :: Path
end

function Spline.At(self: Path, t: number): (Vector3, Vector3, Vector3)
	local points = self.Points
	local count = #points
	if count == 1 or t <= points[1].T then
		local first = points[1]
		return first.Position, first.Look, first.Extra
	end
	if t >= points[count].T then
		local last = points[count]
		return last.Position, last.Look, last.Extra
	end
	-- Tramo [i, i + 1] que contiene a t (pocos puntos: búsqueda lineal).
	local i = 1
	while i < count - 1 and t > points[i + 1].T do
		i += 1
	end
	local p1, p2 = points[i], points[i + 1]
	local p0 = if i > 1 then points[i - 1] else phantom(p1, p2)
	local p3 = if i + 2 <= count then points[i + 2] else phantom(p2, p1)
	local position = barryGoldman(p0.Position, p1.Position, p2.Position, p3.Position, p0.T, p1.T, p2.T, p3.T, t)
	local look = barryGoldman(p0.Look, p1.Look, p2.Look, p3.Look, p0.T, p1.T, p2.T, p3.T, t)
	local extra = barryGoldman(p0.Extra, p1.Extra, p2.Extra, p3.Extra, p0.T, p1.T, p2.T, p3.T, t)
	return position, look, extra
end

-- Arranque y frenado suaves: convierte el tiempo real (0..total) en el
-- tiempo de la curva. Durante los primeros y los últimos `ease` segundos la
-- velocidad sube y baja en curva S; en medio va un poco más rápido para
-- llegar al mismo final a la misma hora.
function Spline.Ease(elapsed: number, total: number, ease: number, easeIn: boolean, easeOut: boolean): number
	if total <= 0 then
		return 0
	end
	local e = math.clamp(ease, 0, total / 2)
	local eIn = if easeIn then e else 0
	local eOut = if easeOut then e else 0
	if eIn <= 0 and eOut <= 0 then
		return math.clamp(elapsed, 0, total)
	end
	-- Velocidad máxima para que el área bajo la curva sea `total`.
	local c = total / (total - eIn / 2 - eOut / 2)
	local function integral(x: number): number -- ∫ smoothstep de 0 a x
		return x * x * x - x * x * x * x / 2
	end
	local t = math.clamp(elapsed, 0, total)
	if eIn > 0 and t < eIn then
		return c * eIn * integral(t / eIn)
	end
	if eOut > 0 and t > total - eOut then
		return total - c * eOut * integral((total - t) / eOut)
	end
	return c * (eIn / 2 + (t - eIn))
end

return Spline
