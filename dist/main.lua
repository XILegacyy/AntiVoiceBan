local Players = game:GetService("Players")
local CoreGuiService = game:GetService("CoreGui")
local VoiceChatService = game:GetService("VoiceChatService")
local VoiceChatInternalService = game:GetService("VoiceChatInternal")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer

local function clone(reference)
	if type(cloneref) == "function" then
		local ok, result = pcall(cloneref, reference)
		if ok then
			return result
		end
	end

	return reference
end

local CoreGui = clone(CoreGuiService)
local VoiceChat = clone(VoiceChatService)
local VoiceInternal = clone(VoiceChatInternalService)

local MIC_MUTED = "rbxasset://textures/ui/VoiceChat/MicLight/Muted.png"
local MIC_UNMUTED = "rbxasset://textures/ui/VoiceChat/MicLight/Unmuted0.png"

local PANEL_TOP = Color3.fromRGB(250, 251, 253)
local PANEL_BOTTOM = Color3.fromRGB(236, 239, 245)
local TILE = Color3.fromRGB(233, 237, 244)
local TILE_DEEP = Color3.fromRGB(223, 228, 237)
local TRACK = Color3.fromRGB(221, 226, 235)

local ACCENT = Color3.fromRGB(16, 172, 224)
local ACCENT_DEEP = Color3.fromRGB(8, 138, 186)
local ACCENT_BRIGHT = Color3.fromRGB(58, 206, 246)

local TITLE = Color3.fromRGB(24, 28, 38)
local TEXT = Color3.fromRGB(40, 46, 60)
local SUBTLE = Color3.fromRGB(96, 104, 122)
local MUTED = Color3.fromRGB(140, 147, 164)
local INK = Color3.fromRGB(250, 252, 255)

local GOOD = Color3.fromRGB(16, 172, 224)
local RED = Color3.fromRGB(220, 60, 70)
local RED_BG = Color3.fromRGB(252, 228, 230)
local BORDER = Color3.fromRGB(176, 184, 198)

local FONT = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium)
local FONT_BOLD = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)

local QUINT = TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local FADE = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local SESSION = tick()
_G.AntiVoiceBanSession = SESSION

local function reducedMotion()
	local on = false
	pcall(function()
		on = GuiService.ReducedMotionEnabled == true
	end)
	if not on then
		pcall(function()
			on = UserSettings():GetService("UserGameSettings").ReducedMotion == true
		end)
	end
	return on
end

local REDUCE = reducedMotion()

local function hiddenParent()
	local result

	if type(gethui) == "function" then
		pcall(function()
			result = gethui()
		end)
	end

	if typeof(result) ~= "Instance" and type(hui) == "function" then
		pcall(function()
			result = hui()
		end)
	end

	if typeof(result) ~= "Instance" and typeof(hui) == "Instance" then
		result = hui
	end

	return typeof(result) == "Instance" and result or CoreGui
end

local function protectGui(gui)
	pcall(function()
		if syn and type(syn.protect_gui) == "function" then
			syn.protect_gui(gui)
		elseif type(protect_gui) == "function" then
			protect_gui(gui)
		elseif type(protectgui) == "function" then
			protectgui(gui)
		end
	end)
end

local Host = hiddenParent()

for _, container in ipairs({
	Host,
	CoreGui,
	LocalPlayer:FindFirstChild("PlayerGui"),
}) do
	if typeof(container) == "Instance" then
		for _, name in ipairs({
			"AntiVoiceBanStandalone",
			"CustomVoiceController",
		}) do
			local old = container:FindFirstChild(name)
			if old then
				old:Destroy()
			end
		end
	end
end

local function new(className, properties, parent)
	local object = Instance.new(className)

	for key, value in pairs(properties or {}) do
		object[key] = value
	end

	object.Parent = parent
	return object
end

local function corner(object, radius)
	return new("UICorner", {
		CornerRadius = UDim.new(0, radius),
	}, object)
end

local function stroke(object, transparency, thickness, color)

	local tr = transparency
	if tr == nil or tr > 0.5 then
		tr = 0.2
	end
	return new("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = color or BORDER,
		Transparency = tr,
		Thickness = thickness or 1,
	}, object)
end

local function text(parent, value, size, position, dimensions, color, bold, alignment, zindex)
	return new("TextLabel", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		FontFace = bold and FONT_BOLD or FONT,
		TextSize = size,
		TextColor3 = color or TEXT,
		Text = value or "",
		Position = position,
		Size = dimensions,
		TextXAlignment = alignment or Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = zindex or 4,
	}, parent)
end

local steppers = {}
local stepConn

local function drive(fn)
	steppers[fn] = true
	if stepConn then
		return
	end
	stepConn = RunService.RenderStepped:Connect(function(dt)
		dt = math.min(dt, 1 / 20)
		for f in pairs(steppers) do
			local ok, keep = pcall(f, dt)
			if not ok or keep == false then
				steppers[f] = nil
			end
		end
		if next(steppers) == nil and stepConn then
			stepConn:Disconnect()
			stepConn = nil
		end
	end)
end

local function spring(s, goal, k, c, m, dt)
	local h = dt / 4
	for _ = 1, 4 do
		s.v += (-k * (s.x - goal) - c * s.v) / m * h
		s.x += s.v * h
	end
	return s.x
end

local function smooth(t)
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local WIDTH, HEIGHT = 300, 236

local ScreenGui = new("ScreenGui", {
	Name = "AntiVoiceBanStandalone",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 100000,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, Host)

protectGui(ScreenGui)

local Holder = new("Frame", {
	Name = "Holder",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 54),
	Size = UDim2.fromOffset(WIDTH, HEIGHT),
	BackgroundTransparency = 1,
	Active = true,
	ZIndex = 2,
}, ScreenGui)

local HolderScale = new("UIScale", {}, Holder)

local function fitPanel()
	local camera = workspace.CurrentCamera
	local viewport = camera and camera.ViewportSize or Vector2.new(1280, 720)
	HolderScale.Scale = math.max(0.65, math.min(1, (viewport.X - 24) / WIDTH))
end

fitPanel()
local camera = workspace.CurrentCamera
if camera then
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(fitPanel)
end

local shadowObject
pcall(function()
	shadowObject = new("UIShadow", {
		Name = "Glow",
		Color = Color3.new(0, 0, 0),
		BlurRadius = UDim.new(0, 26),
		Offset = UDim2.fromOffset(0, 10),
		Transparency = 1,
		ZIndex = -1,
	}, Holder)
end)
if not shadowObject then
	for depth = 2, 1, -1 do
		local s = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, depth * 7, 1, depth * 7),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = 0.72 + depth * 0.08,
			BorderSizePixel = 0,
			ZIndex = 1,
		}, Holder)
		corner(s, 20 + depth * 2)
	end
end

local Card = new("CanvasGroup", {
	Name = "Card",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = PANEL_TOP,
	BackgroundTransparency = 0,
	BorderSizePixel = 0,
	GroupTransparency = REDUCE and 0 or 1,
	ZIndex = 2,
}, Holder)

corner(Card, 18)
new("UIGradient", {
	Rotation = 90,
	Color = ColorSequence.new(PANEL_TOP, PANEL_BOTTOM),
}, Card)

local Rim = new("UIStroke", {
	ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	Color = BORDER,
	Thickness = 1.5,
}, Card)
new("UIGradient", {
	Rotation = 90,
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(0.5, 0.4),
		NumberSequenceKeypoint.new(1, 0.25),
	}),
}, Rim)

local Shine = new("Frame", {
	Name = "Shine",
	Size = UDim2.new(1, 0, 0, 64),
	BackgroundColor3 = Color3.new(1, 1, 1),
	BackgroundTransparency = 0.9,
	BorderSizePixel = 0,
	ZIndex = 2,
}, Card)
corner(Shine, 18)
new("UIGradient", {
	Rotation = 90,
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.86),
		NumberSequenceKeypoint.new(0.4, 0.95),
		NumberSequenceKeypoint.new(1, 1),
	}),
}, Shine)

local HeaderAccent = new("Frame", {
	Position = UDim2.fromOffset(16, 15),
	Size = UDim2.fromOffset(3, 18),
	BackgroundColor3 = ACCENT,
	BorderSizePixel = 0,
	ZIndex = 5,
}, Card)
corner(HeaderAccent, 2)

local TitleLabel = text(Card, "ANTI VOICEBAN", 14, UDim2.fromOffset(26, 13), UDim2.fromOffset(180, 20), TITLE, true, nil, 5)

local TitleGrad = new("UIGradient", {
	Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, TITLE),
		ColorSequenceKeypoint.new(0.5, ACCENT),
		ColorSequenceKeypoint.new(1, TITLE),
	}),
	Offset = Vector2.new(-1, 0),
}, TitleLabel)
TitleLabel.TextColor3 = Color3.new(1, 1, 1)

if not REDUCE then
	local clock = 0
	drive(function(dt)
		if not TitleLabel.Parent then
			return false
		end
		clock += dt
		TitleGrad.Offset = Vector2.new(((clock * 0.35) % 2) - 1, 0)
		return true
	end)
else
	TitleLabel.TextColor3 = TITLE
end

text(Card, "VOICE PROTECTION", 9, UDim2.fromOffset(186, 15), UDim2.fromOffset(66, 14), MUTED, true, Enum.TextXAlignment.Right, 5)

new("Frame", {
	Position = UDim2.fromOffset(16, 42),
	Size = UDim2.new(1, -32, 0, 1),
	BackgroundColor3 = BORDER,
	BackgroundTransparency = 0.4,
	BorderSizePixel = 0,
	ZIndex = 3,
}, Card)

local CloseButton = new("TextButton", {
	BackgroundColor3 = TILE_DEEP,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	FontFace = FONT_BOLD,
	TextSize = 12,
	TextColor3 = MUTED,
	Text = "X",
	Position = UDim2.fromOffset(WIDTH - 36, 10),
	Size = UDim2.fromOffset(24, 24),
	ZIndex = 6,
}, Card)
corner(CloseButton, 11)
stroke(CloseButton, 0.74)
CloseButton.MouseEnter:Connect(function()
	TweenService:Create(CloseButton, FADE, { TextColor3 = RED }):Play()
end)
CloseButton.MouseLeave:Connect(function()
	TweenService:Create(CloseButton, FADE, { TextColor3 = MUTED }):Play()
end)
CloseButton.MouseButton1Click:Connect(function()
	Holder.Visible = false
end)

local TitleDrag = new("TextButton", {
	Name = "TitleDrag",
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Text = "",
	AutoButtonColor = false,
	Position = UDim2.fromOffset(0, 0),
	Size = UDim2.new(1, -40, 0, 42),
	ZIndex = 4,
}, Card)

local dragging = false
local dragStart, startPosition
TitleDrag.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		dragStart = input.Position
		startPosition = Holder.Position
		input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				dragging = false
			end
		end)
	end
end)
UserInputService.InputChanged:Connect(function(input)
	if not dragging then
		return
	end
	if
		input.UserInputType ~= Enum.UserInputType.MouseMovement
		and input.UserInputType ~= Enum.UserInputType.Touch
	then
		return
	end
	local delta = (input.Position - dragStart) / HolderScale.Scale
	Holder.Position = UDim2.new(
		startPosition.X.Scale,
		startPosition.X.Offset + delta.X,
		startPosition.Y.Scale,
		startPosition.Y.Offset + delta.Y
	)
end)
UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed or _G.AntiVoiceBanSession ~= SESSION then
		return
	end
	if input.KeyCode == Enum.KeyCode.RightControl then
		Holder.Visible = not Holder.Visible
	end
end)

local StatusRing = new("Frame", {
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.fromOffset(16, HEIGHT - 20),
	Size = UDim2.fromOffset(12, 12),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ZIndex = 5,
}, Card)
corner(StatusRing, 6)
local StatusStroke = new("UIStroke", {
	ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	Color = MUTED,
	Thickness = 2,
	Transparency = 0,
}, StatusRing)
local StatusSweep = new("UIGradient", {
	Rotation = 0,
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.14, 0.28),
		NumberSequenceKeypoint.new(0.32, 0.86),
		NumberSequenceKeypoint.new(1, 0.86),
	}),
}, StatusStroke)

local StatusText = text(Card, "RightCtrl to show / hide", 10, UDim2.fromOffset(34, HEIGHT - 27), UDim2.fromOffset(WIDTH - 50, 14), MUTED, false, Enum.TextXAlignment.Left, 5)

local spinning = false
local executed = false

local function setRing(mode)

	if mode == "spin" then
		spinning = true
		StatusStroke.Color = ACCENT
		local angle = 0
		drive(function(dt)
			if not spinning or not StatusRing.Parent then
				return false
			end
			angle = (angle + dt * 360) % 360
			StatusSweep.Rotation = angle
			return true
		end)
	else
		spinning = false
		StatusSweep.Rotation = 90
		if mode == "active" then
			StatusStroke.Color = ACCENT
		elseif mode == "error" then
			StatusStroke.Color = RED
		else
			StatusStroke.Color = MUTED
		end
	end
end

local function setStatus(value, isError)
	StatusText.Text = value
	StatusText.TextColor3 = isError and RED or SUBTLE
	if isError then
		setRing("error")
	elseif executed then
		setRing("active")
	elseif not spinning then
		setRing("idle")
	end
end

setRing("idle")

local selectedVersion = 1
local activeMode
local busy = false
local muted = false
local customSetMuted

local VersionFrame = new("Frame", {
	Position = UDim2.fromOffset(16, 52),
	Size = UDim2.fromOffset(WIDTH - 32, 32),
	BackgroundColor3 = TRACK,
	BorderSizePixel = 0,
	ZIndex = 4,
}, Card)
corner(VersionFrame, 16)
stroke(VersionFrame, 0.74)

local VersionThumb = new("Frame", {
	Position = UDim2.new(0, 3, 0, 3),
	Size = UDim2.new(0.5, -4, 1, -6),
	BackgroundColor3 = ACCENT,
	BorderSizePixel = 0,
	ZIndex = 5,
}, VersionFrame)
corner(VersionThumb, 13)
new("UIGradient", {
	Rotation = 90,
	Color = ColorSequence.new(ACCENT_BRIGHT, ACCENT_DEEP),
}, VersionThumb)

local VersionButtons = {}
for index, label in ipairs({ "Bypass V1", "Bypass V2" }) do
	VersionButtons[index] = new("TextButton", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		FontFace = FONT_BOLD,
		TextSize = 12,
		TextColor3 = index == 1 and INK or SUBTLE,
		Text = label,
		Position = UDim2.new((index - 1) * 0.5, 0, 0, 0),
		Size = UDim2.new(0.5, 0, 1, 0),
		ZIndex = 6,
	}, VersionFrame)
end

local function selectVersion(index)
	if activeMode then
		setStatus("Rejoin to switch bypass versions", true)
		return
	end
	selectedVersion = index
	TweenService:Create(VersionThumb, QUINT, {
		Position = index == 1 and UDim2.new(0, 3, 0, 3) or UDim2.new(0.5, 1, 0, 3),
	}):Play()
	for number, VersionButton in ipairs(VersionButtons) do
		TweenService:Create(VersionButton, FADE, {
			TextColor3 = number == index and INK or SUBTLE,
		}):Play()
	end
end
for index, VersionButton in ipairs(VersionButtons) do
	VersionButton.MouseButton1Click:Connect(function()
		selectVersion(index)
	end)
end

local SLIDE_Y = 94
local SLIDE_H = 40
local PAD = 4
local GRIP = SLIDE_H - PAD * 2
local SLIDE_W = WIDTH - 32
local TRAVEL = SLIDE_W - PAD * 2 - GRIP

local SlideTrack = new("Frame", {
	Name = "Slide",
	Position = UDim2.fromOffset(16, SLIDE_Y),
	Size = UDim2.fromOffset(SLIDE_W, SLIDE_H),
	BackgroundColor3 = TILE,
	BorderSizePixel = 0,
	ZIndex = 4,
}, Card)
corner(SlideTrack, 14)
stroke(SlideTrack, 0.74)

local SlideLabel = text(SlideTrack, "Slide to bypass", 13, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), SUBTLE, false, Enum.TextXAlignment.Center, 5)

local SlideTrail = new("Frame", {
	Name = "Trail",
	Position = UDim2.fromOffset(PAD, PAD),
	Size = UDim2.fromOffset(GRIP, GRIP),
	BackgroundColor3 = ACCENT,
	BackgroundTransparency = 0.78,
	BorderSizePixel = 0,
	ZIndex = 5,
}, SlideTrack)
corner(SlideTrail, 11)

local Handle = new("Frame", {
	Name = "Handle",
	Position = UDim2.fromOffset(PAD, PAD),
	Size = UDim2.fromOffset(GRIP, GRIP),
	BackgroundColor3 = ACCENT,
	BorderSizePixel = 0,
	ZIndex = 6,
}, SlideTrack)
corner(Handle, 11)
new("UIGradient", {
	Rotation = 90,
	Color = ColorSequence.new(ACCENT_BRIGHT, ACCENT_DEEP),
}, Handle)

local HandleIcon = text(Handle, ">", 18, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), INK, true, Enum.TextXAlignment.Center, 7)

local Grab = new("TextButton", {
	Name = "Grip",
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Text = "",
	Size = UDim2.fromScale(1, 1),
	ZIndex = 8,
}, Handle)

local slide = { phase = "idle", x = { x = 0, v = 0 } }
local K = 420
local MASS = 0.9
local CRIT = 2 * math.sqrt(K * MASS)
local shakeAt, shakeOrigin

local function renderSlide(now)
	local seen = math.max(slide.x.x, 0)
	Handle.Position = UDim2.fromOffset(PAD + seen, PAD)
	SlideTrail.Size = UDim2.fromOffset(math.max(GRIP, seen + GRIP), GRIP)
	local resting = slide.phase == "idle" or slide.phase == "drag" or slide.phase == "home"
	local lt = resting and math.clamp(seen / (TRAVEL * 0.55), 0, 1) or 1
	if SlideLabel.TextTransparency ~= lt then
		SlideLabel.TextTransparency = lt
	end
	if shakeAt then
		local t = (now - shakeAt) / 0.5
		if t >= 1 then
			shakeAt = nil
			SlideTrack.Position = UDim2.fromOffset(16, SLIDE_Y)
		else
			local keys = { 0, -3, 2.5, -1.5, 0.75, 0 }
			local f = t * 5
			local i = math.floor(f)
			SlideTrack.Position = UDim2.fromOffset(16 + keys[i + 1] + (keys[i + 2] - keys[i + 1]) * smooth(f - i), SLIDE_Y)
		end
	end
end

local function slideStep(dt)
	if not SlideTrack.Parent then
		return false
	end
	local now = os.clock()
	local X = slide.x
	if slide.phase == "home" then
		spring(X, 0, K, CRIT * 0.7, MASS, dt)
		if math.abs(X.x) < 0.05 and math.abs(X.v) < 0.05 then
			X.x, X.v, slide.phase = 0, 0, "idle"
		end
	elseif slide.phase == "fail" then
		spring(X, 0, K, CRIT, MASS, dt)
		if math.abs(X.x) < 0.3 and math.abs(X.v) < 0.3 then
			X.x, slide.phase = 0, "idle"
			SlideLabel.Text = "Slide to bypass"
			SlideLabel.TextColor3 = SUBTLE
			HandleIcon.Text = ">"
		end
	end
	renderSlide(now)
	local still = slide.phase == "idle" and X.x == 0 and not shakeAt
	return not still
end

local onConfirm

Grab.InputBegan:Connect(function(input)
	local kind = input.UserInputType
	if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then
		return
	end
	if slide.phase ~= "idle" and slide.phase ~= "home" then
		return
	end
	if executed or activeMode or busy then
		setStatus("Bypass is already active")
		return
	end

	slide.phase = "drag"
	local ratio = SlideTrack.AbsoluteSize.X / SLIDE_W
	if ratio <= 0 then
		ratio = 1
	end
	local startX = input.Position.X
	local from = math.max(slide.x.x, 0)

	local moveConn, endConn
	moveConn = UserInputService.InputChanged:Connect(function(i)
		if kind == Enum.UserInputType.Touch then
			if i ~= input then
				return
			end
		elseif i.UserInputType ~= Enum.UserInputType.MouseMovement then
			return
		end
		slide.x.x = math.clamp(from + (i.Position.X - startX) / ratio, 0, TRAVEL)
		slide.x.v = 0
	end)
	endConn = UserInputService.InputEnded:Connect(function(i)
		if i.UserInputType ~= kind then
			return
		end
		if moveConn then
			moveConn:Disconnect()
		end
		if endConn then
			endConn:Disconnect()
		end
		if slide.x.x >= TRAVEL - 0.5 then
			slide.phase = "pending"
			slide.x.x = TRAVEL
			SlideLabel.Text = ""
			HandleIcon.Text = ""
			setRing("spin")
			if onConfirm then
				onConfirm()
			end
		else
			slide.phase = "home"
		end
		drive(slideStep)
	end)

	drive(slideStep)
end)

if REDUCE then
	SlideLabel.Text = "Tap to bypass"
	Grab.MouseButton1Click:Connect(function()
		if slide.phase ~= "idle" or executed or activeMode or busy then
			return
		end
		slide.phase = "pending"
		slide.x.x = TRAVEL
		renderSlide(os.clock())
		SlideLabel.Text = ""
		HandleIcon.Text = ""
		setRing("spin")
		if onConfirm then
			onConfirm()
		end
	end)
end

local MIC_Y = 142
local MicPill = new("TextButton", {
	Name = "MicPill",
	Position = UDim2.fromOffset(16, MIC_Y),
	Size = UDim2.fromOffset(WIDTH - 32, 36),
	BackgroundColor3 = TILE_DEEP,
	BackgroundTransparency = 0.35,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	FontFace = FONT_BOLD,
	TextSize = 12,
	TextColor3 = MUTED,
	Text = "",
	ZIndex = 4,
}, Card)
corner(MicPill, 12)
stroke(MicPill, 0.74)

local MicIcon = new("ImageLabel", {
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 14, 0.5, 0),
	Size = UDim2.fromOffset(18, 18),
	BackgroundTransparency = 1,
	Image = MIC_UNMUTED,
	ImageColor3 = MUTED,
	ScaleType = Enum.ScaleType.Fit,
	ZIndex = 5,
}, MicPill)

local MicLabel = text(MicPill, "Mic locked until bypass", 12, UDim2.new(0, 40, 0, 0), UDim2.new(1, -52, 1, 0), MUTED, true, Enum.TextXAlignment.Left, 5)

local function paintMic()
	MicIcon.Image = muted and MIC_MUTED or MIC_UNMUTED
	if not executed then
		MicIcon.ImageColor3 = MUTED
		MicLabel.Text = "Mic locked until bypass"
		MicLabel.TextColor3 = MUTED
		MicPill.BackgroundColor3 = TILE_DEEP
		MicPill.BackgroundTransparency = 0.35
		return
	end
	if muted then
		MicIcon.ImageColor3 = RED
		MicLabel.Text = "Muted - tap to talk"
		MicLabel.TextColor3 = RED
		MicPill.BackgroundColor3 = RED_BG
		MicPill.BackgroundTransparency = 0
	else
		MicIcon.ImageColor3 = ACCENT_BRIGHT
		MicLabel.Text = "Live - tap to mute"
		MicLabel.TextColor3 = TEXT
		MicPill.BackgroundColor3 = TILE
		MicPill.BackgroundTransparency = 0
	end
end

local NoteText = text(Card, "Unmute your mic before bypassing", 10, UDim2.fromOffset(16, MIC_Y + 42), UDim2.fromOffset(WIDTH - 32, 14), SUBTLE, false, nil, 4)

local function readMicImage()
	local toggle = CoreGui:FindFirstChild("toggle_mic_mute", true)
	if not toggle then
		return nil
	end
	local integrationIcon = toggle:FindFirstChild("IntegrationIcon", true)
	if integrationIcon then
		local first = integrationIcon:FindFirstChild("1")
		if first and (first:IsA("ImageLabel") or first:IsA("ImageButton")) then
			return first.Image
		end
		if integrationIcon:IsA("ImageLabel") or integrationIcon:IsA("ImageButton") then
			return integrationIcon.Image
		end
	end
	return nil
end

local function ensureMicButton()
	local toggle = CoreGui:FindFirstChild("toggle_mic_mute", true)
	if not toggle or not toggle:IsA("GuiObject") then
		task.spawn(function()
			VoiceChat:joinVoice()
		end)
		task.wait(1.5)
	end
end

local function waitForUnmutedMic()
	setStatus("Unmute your microphone to continue")
	while true do
		local image = readMicImage()
		if image and image ~= "" and image ~= MIC_MUTED then
			setStatus("Resetting voice session...")
			return image
		end
		local ok, paused = pcall(function()
			return VoiceInternal:IsPublishPaused()
		end)
		if ok and paused == false then
			setStatus("Resetting voice session...")
			return MIC_UNMUTED
		end
		task.wait(0.5)
	end
end

local function publishMute(value)
	muted = value
	paintMic()
	task.spawn(function()
		VoiceInternal:PublishPause(value)
	end)
end

local function runV1()
	if type(getconnections) ~= "function" then
		error("getconnections is unavailable. Use Bypass V2")
	end
	ensureMicButton()
	waitForUnmutedMic()
	VoiceChat:leaveVoice()
	task.wait(3)
	local connections = getconnections(VoiceInternal.StateChanged)
	for index = 7, #connections do
		if connections[index] then
			connections[index]:Disable()
		end
	end
	task.wait(3)
	VoiceChat:joinVoice()
	VoiceInternal:PublishPause(muted)
end

local function runV2()
	ensureMicButton()
	local talkingImage = waitForUnmutedMic() or MIC_UNMUTED
	task.wait(1)
	task.spawn(function()
		VoiceChat:leaveVoice()
	end)
	task.wait(2)
	if type(getconnections) == "function" then
		local connections = getconnections(VoiceInternal.StateChanged)
		for index = 7, #connections do
			if connections[index] then
				connections[index]:Disable()
			end
		end
	end
	task.wait(2)
	task.spawn(function()
		VoiceChat:joinVoice()
	end)
	task.wait(1)

	local toggle = CoreGui:FindFirstChild("toggle_mic_mute", true)
	local redDot = CoreGui:FindFirstChild("RedVoiceDot", true)
	if toggle and not toggle:IsA("GuiObject") then
		toggle = nil
	end
	if redDot and not redDot:IsA("GuiObject") then
		redDot = nil
	end
	if toggle then
		for _, descendant in ipairs(toggle:GetDescendants()) do
			if descendant:IsA("ImageLabel") or descendant:IsA("ImageButton") then
				descendant.ImageTransparency = 1
			elseif descendant:IsA("TextLabel") or descendant:IsA("TextButton") then
				descendant.TextTransparency = 1
			end
		end
	end

	local oldController = Host:FindFirstChild("CustomVoiceController")
	if oldController then
		oldController:Destroy()
	end

	local ControllerGui = new("ScreenGui", {
		Name = "CustomVoiceController",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 999999,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, Host)
	protectGui(ControllerGui)

	local MicHitArea = new("TextButton", {
		Name = "MicHitArea",
		Size = UDim2.fromOffset(35, 35),
		Position = UDim2.fromOffset(164, 17),
		BackgroundTransparency = 1,
		Text = "",
		Active = true,
		ZIndex = 10000,
	}, ControllerGui)

	local ControllerIcon = new("ImageLabel", {
		Name = "MicIcon",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Image = MIC_MUTED,
		ScaleType = Enum.ScaleType.Fit,
		ZIndex = 10001,
	}, MicHitArea)

	local function applyMute(value)
		muted = value
		ControllerIcon.Image = value and MIC_MUTED or talkingImage
		if redDot and redDot.Parent and redDot:IsA("GuiObject") then
			redDot.Visible = not value
		end
		paintMic()
		task.spawn(function()
			VoiceInternal:PublishPause(value)
		end)
	end

	MicHitArea.MouseButton1Click:Connect(function()
		applyMute(not muted)
	end)

	customSetMuted = applyMute

	if toggle and toggle:IsA("GuiObject") then
		local position = toggle.AbsolutePosition
		if position.X > 50 then
			MicHitArea.Position = UDim2.fromOffset(position.X + 14, position.Y + 13)
		end
	end

	applyMute(true)

	VoiceInternal.StateChanged:Connect(function()
		local ok, current = pcall(function()
			return VoiceInternal:IsPublishPaused()
		end)
		if ok and type(current) == "boolean" then
			muted = current
			ControllerIcon.Image = current and MIC_MUTED or talkingImage
			paintMic()
			if redDot and redDot.Parent and redDot:IsA("GuiObject") then
				redDot.Visible = not current
			end
		end
	end)
end

onConfirm = function()
	if busy then
		return
	end
	busy = true
	activeMode = "v" .. tostring(selectedVersion)
	setStatus("Starting Bypass V" .. tostring(selectedVersion))

	task.spawn(function()
		local ok, err = pcall(function()
			if selectedVersion == 1 then
				runV1()
			else
				runV2()
			end
		end)

		busy = false

		if ok then
			executed = true
			slide.phase = "done"
			slide.x.x = TRAVEL
			renderSlide(os.clock())
			SlideLabel.Text = ""
			HandleIcon.Text = ""
			Handle.Position = UDim2.fromOffset(PAD + TRAVEL, PAD)
			SlideTrail.Size = UDim2.fromOffset(SLIDE_W, GRIP)
			SlideTrail.BackgroundTransparency = 0.25

			HandleIcon.Text = "\u{2713}"
			HandleIcon.Visible = true

			NoteText.Text = "Protection active - use the mic button"
			NoteText.TextColor3 = ACCENT_BRIGHT

			paintMic()
			setStatus("Bypass active")
			setRing("active")
		else
			activeMode = nil
			slide.phase = "fail"
			SlideLabel.Text = tostring(err)
			SlideLabel.TextColor3 = RED
			shakeAt = os.clock()
			setStatus(tostring(err), true)
			drive(slideStep)
		end
	end)
end

MicPill.MouseButton1Click:Connect(function()
	if not executed then
		setStatus("Bypass first", true)
		return
	end
	local nextValue = not muted
	if activeMode == "v2" and customSetMuted then
		customSetMuted(nextValue)
	else
		publishMute(nextValue)
	end
end)
MicPill.MouseEnter:Connect(function()
	if executed then
		TweenService:Create(MicPill, FADE, { BackgroundTransparency = 0.12 }):Play()
	end
end)
MicPill.MouseLeave:Connect(function()
	if executed and not muted then
		TweenService:Create(MicPill, FADE, { BackgroundTransparency = 0 }):Play()
	end
end)

selectVersion(1)
paintMic()

if not REDUCE then
	Holder.Position = UDim2.new(0.5, 0, 0, 64)
	TweenService:Create(Card, TweenInfo.new(0.42, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
		GroupTransparency = 0,
	}):Play()
	TweenService:Create(Holder, TweenInfo.new(0.42, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, 0, 0, 54),
	}):Play()
	if shadowObject then
		shadowObject.Transparency = 1
		TweenService:Create(shadowObject, TweenInfo.new(0.5), { Transparency = 0.45 }):Play()
	end
elseif shadowObject then
	shadowObject.Transparency = 0.45
end
