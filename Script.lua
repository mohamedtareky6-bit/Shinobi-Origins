-- ZEZ - Shinobi Origins | Camera Aimbot + Auto-Face NPC
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local camera = Workspace.CurrentCamera

local ICON_SIZE = 44
local scriptUnloaded = false
local connections = {}
local function trackConn(c) connections[#connections + 1] = c; return c end

local state = {
	camAimbot = true,
	autoFace = true,
	targetPart = "Head", -- "Head" أو "HumanoidRootPart"
	maxDist = 350,
	smoothness = 0.25,
	scanInterval = 0.12
}

local lastScan = 0
local currentTarget = nil

local function getGuiParent()
	if type(gethui) == "function" then
		local ok, h = pcall(gethui)
		if ok and h then return h end
	end
	return player:FindFirstChildOfClass("PlayerGui") or player:WaitForChild("PlayerGui", 5)
end

local parentGui = getGuiParent()

pcall(function()
	local old = parentGui and parentGui:FindFirstChild("ZezShinobiGui")
	if old then old:Destroy() end
end)

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "ZezShinobiGui"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 999999
screenGui.Parent = parentGui

local function round(inst, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = inst
end

local function stroke(inst, col, th, tr)
	local s = Instance.new("UIStroke")
	s.Color, s.Thickness, s.Transparency = col, th, tr or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
end

local function bindClick(btn, fn)
	local busy = false
	btn.MouseButton1Click:Connect(function()
		if scriptUnloaded or busy then return end
		busy = true
		pcall(fn)
		task.defer(function() busy = false end)
	end)
end

-- أيقونة ZEZ
local zezButton = Instance.new("TextButton")
zezButton.Size = UDim2.fromOffset(ICON_SIZE, ICON_SIZE)
zezButton.Position = UDim2.fromOffset(16, 150)
zezButton.BackgroundColor3 = Color3.fromRGB(28, 6, 10)
zezButton.TextColor3 = Color3.fromRGB(255, 32, 48)
zezButton.Font = Enum.Font.SourceSansBold
zezButton.TextSize = 14
zezButton.Text = "ZEZ"
zezButton.BorderSizePixel = 0
zezButton.Parent = screenGui
round(zezButton, 7)
stroke(zezButton, Color3.fromRGB(255, 32, 48), 1.6, 0.05)

-- القائمة الرئيسية
local mainFrame = Instance.new("Frame")
mainFrame.Size = UDim2.fromOffset(290, 272)
mainFrame.Position = UDim2.fromOffset(70, 150)
mainFrame.BackgroundColor3 = Color3.fromRGB(12, 12, 12)
mainFrame.BorderSizePixel = 0
mainFrame.Active = true
mainFrame.Parent = screenGui
round(mainFrame, 10)
stroke(mainFrame, Color3.fromRGB(90, 20, 28), 1.2)

local titleLbl = Instance.new("TextLabel")
titleLbl.Size = UDim2.new(1, -54, 0, 32)
titleLbl.Position = UDim2.fromOffset(12, 4)
titleLbl.BackgroundTransparency = 1
titleLbl.Text = "SHINOBI ORIGINS | NPC AIM"
titleLbl.TextColor3 = Color3.fromRGB(255, 85, 100)
titleLbl.Font = Enum.Font.SourceSansBold
titleLbl.TextSize = 14
titleLbl.TextXAlignment = Enum.TextXAlignment.Left
titleLbl.Parent = mainFrame

local closeBtn = Instance.new("TextButton")
closeBtn.Size = UDim2.fromOffset(28, 28)
closeBtn.Position = UDim2.new(1, -36, 0, 6)
closeBtn.BackgroundColor3 = Color3.fromRGB(90, 16, 24)
closeBtn.TextColor3 = Color3.fromRGB(255, 130, 140)
closeBtn.Font = Enum.Font.SourceSansBold
closeBtn.TextSize = 16
closeBtn.Text = "X"
closeBtn.BorderSizePixel = 0
closeBtn.Parent = mainFrame
round(closeBtn, 7)

local function styleToggle(btn, active, label)
	btn.Text = label .. (active and ": ON" or ": OFF")
	btn.TextColor3 = active and Color3.fromRGB(90, 255, 140) or Color3.fromRGB(255, 90, 90)
	btn.BackgroundColor3 = active and Color3.fromRGB(20, 42, 28) or Color3.fromRGB(28, 28, 28)
end

local function makeToggle(parent, label, y, active, onClick)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, -24, 0, 34)
	b.Position = UDim2.fromOffset(12, y)
	b.Font = Enum.Font.SourceSansBold
	b.TextSize = 14
	b.BorderSizePixel = 0
	b.Parent = parent
	round(b, 8)
	styleToggle(b, active, label)
	bindClick(b, function() onClick(b) end)
	return b
end

local function makeSlider(parent, y, minVal, maxVal, step, initialVal, fmt, onChange)
	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, -24, 0, 56)
	card.Position = UDim2.fromOffset(12, y)
	card.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
	card.BorderSizePixel = 0
	card.Parent = parent
	round(card, 8)
	stroke(card, Color3.fromRGB(55, 55, 55), 1)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -16, 0, 20)
	lbl.Position = UDim2.fromOffset(8, 4)
	lbl.BackgroundTransparency = 1
	lbl.Text = fmt(initialVal)
	lbl.TextColor3 = Color3.fromRGB(245, 245, 245)
	lbl.Font = Enum.Font.SourceSansBold
	lbl.TextSize = 13
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = card

	local hitbox = Instance.new("TextButton")
	hitbox.Size = UDim2.new(1, -16, 0, 24)
	hitbox.Position = UDim2.fromOffset(8, 26)
	hitbox.BackgroundTransparency = 1
	hitbox.Text = ""
	hitbox.AutoButtonColor = false
	hitbox.Parent = card

	local bg = Instance.new("Frame")
	bg.Size = UDim2.new(1, 0, 0, 10)
	bg.Position = UDim2.new(0, 0, 0.5, -5)
	bg.BackgroundColor3 = Color3.fromRGB(38, 38, 38)
	bg.BorderSizePixel = 0
	bg.Parent = hitbox
	round(bg, 5)

	local ratio = math.clamp((initialVal - minVal) / (maxVal - minVal), 0, 1)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.new(ratio, 0, 1, 0)
	fill.BackgroundColor3 = Color3.fromRGB(255, 36, 54)
	fill.BorderSizePixel = 0
	fill.Parent = bg
	round(fill, 5)

	local knob = Instance.new("Frame")
	knob.Size = UDim2.fromOffset(16, 18)
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Position = UDim2.new(ratio, 0, 0.5, 0)
	knob.BackgroundColor3 = Color3.new(1, 1, 1)
	knob.BorderSizePixel = 0
	knob.Parent = bg
	round(knob, 5)

	local function setVal(v)
		local snapped = math.floor((v - minVal) / step + 0.5) * step + minVal
		snapped = math.clamp(tonumber(string.format("%.4f", snapped)), minVal, maxVal)
		local r = (snapped - minVal) / (maxVal - minVal)
		fill.Size = UDim2.new(r, 0, 1, 0)
		knob.Position = UDim2.new(r, 0, 0.5, 0)
		lbl.Text = fmt(snapped)
		onChange(snapped)
	end

	local sliding = false
	local function fromX(px)
		if bg.AbsoluteSize.X <= 0 then return end
		local r = math.clamp((px - bg.AbsolutePosition.X) / bg.AbsoluteSize.X, 0, 1)
		setVal(minVal + r * (maxVal - minVal))
	end

	hitbox.InputBegan:Connect(function(i)
		if not scriptUnloaded and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
			sliding = true
			fromX(i.Position.X)
		end
	end)
	trackConn(UserInputService.InputChanged:Connect(function(i)
		if not scriptUnloaded and sliding and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			fromX(i.Position.X)
		end
	end))
	trackConn(UserInputService.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			sliding = false
		end
	end))
end

makeToggle(mainFrame, "Camera Aimbot", 42, state.camAimbot, function(b)
	state.camAimbot = not state.camAimbot
	styleToggle(b, state.camAimbot, "Camera Aimbot")
end)

makeToggle(mainFrame, "Auto-Face NPC", 82, state.autoFace, function(b)
	state.autoFace = not state.autoFace
	styleToggle(b, state.autoFace, "Auto-Face NPC")
end)

local partBtn = Instance.new("TextButton")
partBtn.Size = UDim2.new(1, -24, 0, 30)
partBtn.Position = UDim2.fromOffset(12, 122)
partBtn.BackgroundColor3 = Color3.fromRGB(24, 34, 48)
partBtn.TextColor3 = Color3.fromRGB(160, 220, 255)
partBtn.Font = Enum.Font.SourceSansBold
partBtn.TextSize = 13
partBtn.Text = "Target: Head"
partBtn.BorderSizePixel = 0
partBtn.Parent = mainFrame
round(partBtn, 8)
bindClick(partBtn, function()
	state.targetPart = (state.targetPart == "Head") and "HumanoidRootPart" or "Head"
	partBtn.Text = "Target: " .. (state.targetPart == "Head" and "Head" or "Body")
end)

makeSlider(mainFrame, 158, 30, 800, 10, state.maxDist,
	function(v) return string.format("Max Dist: %d", v) end,
	function(v) state.maxDist = v end)

makeSlider(mainFrame, 218, 0.05, 1.00, 0.05, state.smoothness,
	function(v) return string.format("Smoothness: %.2f", v) end,
	function(v) state.smoothness = v end)

local function positionMainNearIcon()
	local vp = (camera and camera.ViewportSize) or Vector2.new(1280, 720)
	local p, s = zezButton.AbsolutePosition, zezButton.AbsoluteSize
	local x = p.X + s.X + 10
	if x + mainFrame.Size.X.Offset > vp.X - 8 then
		x = math.max(8, p.X - mainFrame.Size.X.Offset - 10)
	end
	mainFrame.Position = UDim2.fromOffset(x, math.clamp(p.Y, 8, math.max(8, vp.Y - mainFrame.Size.Y.Offset - 8)))
end
task.defer(positionMainNearIcon)

-- سحب الأيقونة وإظهار/إخفاء القائمة
local dragging, moved, dragStart, startPos = false, false, Vector2.zero, zezButton.Position
zezButton.InputBegan:Connect(function(i)
	if not scriptUnloaded and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
		dragging, moved = true, false
		dragStart = Vector2.new(i.Position.X, i.Position.Y)
		startPos = zezButton.Position
	end
end)
trackConn(UserInputService.InputChanged:Connect(function(i)
	if scriptUnloaded or not dragging then return end
	if i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch then
		local d = Vector2.new(i.Position.X, i.Position.Y) - dragStart
		if d.Magnitude > 10 then moved = true end
		local vp = (camera and camera.ViewportSize) or Vector2.new(1280, 720)
		zezButton.Position = UDim2.fromOffset(
			math.clamp(startPos.X.Offset + d.X, 8, math.max(8, vp.X - ICON_SIZE - 8)),
			math.clamp(startPos.Y.Offset + d.Y, 8, math.max(8, vp.Y - ICON_SIZE - 8))
		)
		positionMainNearIcon()
	end
end))
trackConn(UserInputService.InputEnded:Connect(function(i)
	if dragging and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
		local wasTap = not moved
		dragging = false
		if wasTap then
			mainFrame.Visible = not mainFrame.Visible
			if mainFrame.Visible then positionMainNearIcon() end
		end
	end
end))

local function isPlayerCharacter(model)
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr.Character == model then return true end
	end
	return false
end

local function findClosestNpc(originPos)
	local bestPart, bestDist = nil, state.maxDist
	local searchContainers = {}

	for _, name in ipairs({ "Enemies", "NPCs", "NPC", "Mobs", "Bosses" }) do
		local folder = Workspace:FindFirstChild(name)
		if folder then searchContainers[#searchContainers + 1] = folder end
	end
	if #searchContainers == 0 then
		searchContainers[1] = Workspace
	end

	local function scanModel(model)
		if not model:IsA("Model") or isPlayerCharacter(model) then return end
		local hum = model:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then return end
		local part = model:FindFirstChild(state.targetPart)
			or model:FindFirstChild("Head")
			or model:FindFirstChild("HumanoidRootPart")
		if not part or not part:IsA("BasePart") then return end
		local d = (part.Position - originPos).Magnitude
		if d < bestDist then
			bestDist = d
			bestPart = part
		end
	end

	for _, container in ipairs(searchContainers) do
		if container == Workspace then
			for _, child in ipairs(Workspace:GetChildren()) do
				if child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") then
					scanModel(child)
				end
			end
		else
			for _, desc in ipairs(container:GetDescendants()) do
				if desc:IsA("Model") then
					scanModel(desc)
				end
			end
		end
	end

	return bestPart
end

-- إيم بوت الكاميرا + توجيه الشخصية نحو الـ NPC
trackConn(RunService.RenderStepped:Connect(function(dt)
	if scriptUnloaded then return end
	camera = Workspace.CurrentCamera

	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then
		currentTarget = nil
		return
	end

	local now = os.clock()
	if now - lastScan >= state.scanInterval then
		lastScan = now
		currentTarget = findClosestNpc(root.Position)
	end

	if not currentTarget or not currentTarget.Parent then return end
	local targetModel = currentTarget:FindFirstChildOfClass("Humanoid") or (currentTarget.Parent and currentTarget.Parent:FindFirstChildOfClass("Humanoid"))
	if targetModel and targetModel.Health <= 0 then
		currentTarget = nil
		return
	end

	local aimPos = currentTarget.Position
	local alpha = math.clamp(state.smoothness * dt * 60, 0, 1)

	if state.camAimbot and camera then
		local desiredCam = CFrame.new(camera.CFrame.Position, aimPos)
		camera.CFrame = camera.CFrame:Lerp(desiredCam, alpha)
	end

	if state.autoFace then
		local lookPos = Vector3.new(aimPos.X, root.Position.Y, aimPos.Z)
		if (lookPos - root.Position).Magnitude > 0.05 then
			local desiredRoot = CFrame.lookAt(root.Position, lookPos)
			root.CFrame = root.CFrame:Lerp(desiredRoot, alpha)
		end
	end
end))

bindClick(closeBtn, function()
	scriptUnloaded = true
	for _, c in ipairs(connections) do pcall(function() c:Disconnect() end) end
	table.clear(connections)
	pcall(function() screenGui:Destroy() end)
end)
