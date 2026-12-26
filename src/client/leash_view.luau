--!strict
-- A leash as Beams: one attachment per rope point on the Terrain (whose
-- frame is the world's), one beam per segment, facing the camera.
local LeashView = {}

local WIDTH = 0.07
-- The sim clips the leash inside the dog, at one height for all of them.
-- Drawn, it ends at her own collar, and this many points ease up to it; so
-- does its other end to your human's hand (leash_arm.luau).
local EASED = 6

export type LeashView = { attachments: { Attachment }, beams: { Beam } }

function LeashView.new(points: number, color: Color3): LeashView
	local terrain = workspace.Terrain
	local view: LeashView = { attachments = {}, beams = {} }
	for i = 1, points do
		local a = Instance.new("Attachment")
		a.Name = `leash_{i}`
		a.Parent = terrain
		view.attachments[i] = a
	end
	for i = 1, points - 1 do
		local b = Instance.new("Beam")
		b.Attachment0 = view.attachments[i]
		b.Attachment1 = view.attachments[i + 1]
		b.Width0 = WIDTH
		b.Width1 = WIDTH
		b.FaceCamera = true
		b.Segments = 1
		b.LightInfluence = 0
		b.Transparency = NumberSequence.new(0) -- a new Beam is half see-through
		b.Color = ColorSequence.new(color)
		b.Parent = terrain
		view.beams[i] = b
	end
	return view
end

-- The pair's color, which her collar shares (docs/SERIES.md, The leash).
function LeashView.set_color(view: LeashView, color: Color3)
	for _, b in view.beams do
		b.Color = ColorSequence.new(color)
	end
end

-- clip: where it clips to her collar, on screen, and grip: the hand that
-- holds it; points are left alone.
function LeashView.update(view: LeashView, points: { Vector3 }, clip: Vector3, grip: Vector3)
	local last = #view.attachments
	local off, held = clip - points[1], grip - points[last]
	for i, a in view.attachments do
		local p = points[i]
		if i <= EASED then
			local t = 1 - (i - 1) / EASED
			p += off * (t * t * (3 - 2 * t))
		end
		if last - i < EASED then
			local t = 1 - (last - i) / EASED
			p += held * (t * t * (3 - 2 * t))
		end
		a.Position = p
	end
end

function LeashView.destroy(view: LeashView)
	for _, b in view.beams do
		b:Destroy()
	end
	for _, a in view.attachments do
		a:Destroy()
	end
end

return LeashView
