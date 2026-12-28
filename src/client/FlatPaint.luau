--!strict
-- Sinks the road paint near the camera flush with the ground it's on (shared/FlatPaint says why).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Rules = require(ReplicatedStorage.Shared.FlatPaint)

local FlatPaint = {}

type Piece = { part: BasePart, at: CFrame, half: number, sink: number, share: number, index: number }

local list: { Piece } = {}
local byPart: { [BasePart]: Piece } = {}
local PER_FRAME = 300 -- pieces looked at each frame

local function set(piece: Piece, share: number)
	if share ~= piece.share then
		piece.share = share
		-- (Along its own up, so paint on a slope sinks straight into the slope.)
		piece.part.CFrame = piece.at * CFrame.new(0, -piece.sink * share, 0)
	end
end

local function look(piece: Piece, eye: Vector3)
	-- From its nearest end, near enough: a long line counts as near all along.
	set(piece, Rules.share(math.max(0, (piece.at.Position - eye).Magnitude - piece.half)))
end

local function eyeNow(): Vector3?
	local camera = workspace.CurrentCamera
	return if camera then camera.CFrame.Position else nil
end

local function add(part: Instance)
	local sink = part:GetAttribute("Sink")
	if not part:IsA("BasePart") or type(sink) ~= "number" or byPart[part] or not part:IsDescendantOf(workspace) then
		return
	end
	local piece = { part = part, at = part.CFrame, half = math.max(part.Size.X, part.Size.Z) / 2, sink = sink, share = 0, index = #list + 1 }
	list[piece.index] = piece
	byPart[part] = piece
	local eye = eyeNow()
	if eye then
		look(piece, eye)
	end
end

local function remove(part: Instance)
	local piece = byPart[part :: BasePart]
	if not piece then
		return
	end
	-- Back where it was built: a piece that streams out may come back as the same part.
	set(piece, 0)
	byPart[part :: BasePart] = nil
	local last = list[#list]
	list[piece.index] = last
	last.index = piece.index
	list[#list] = nil
end

local at = 0
-- One pass over some of them (all: every one, for the tests and pictures).
function FlatPaint.step(eye: Vector3, all: boolean?)
	for _ = 1, if all then #list else math.min(PER_FRAME, #list) do
		at = at % #list + 1
		look(list[at], eye)
	end
end

function FlatPaint.start()
	CollectionService:GetInstanceAddedSignal(Rules.TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(Rules.TAG):Connect(remove)
	for _, part in CollectionService:GetTagged(Rules.TAG) do
		add(part)
	end
	RunService.Heartbeat:Connect(function()
		local eye = eyeNow()
		if eye then
			FlatPaint.step(eye)
		end
	end)
end

return FlatPaint
