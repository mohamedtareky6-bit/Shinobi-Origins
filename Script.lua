-- ZEZ - Shinobi Origins | Boss-Only Camera Aimbot (Strict <= 300m) + Tiny Red Circle
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local camera = Workspace.CurrentCamera

local MAX_DIST = 300
local SMOOTHNESS = 0.35
local SCAN_INTERVAL = 0.25
local BOSS_HP_THRESHOLD = 3000

local enabled = true
local unloaded = false
local lastScan = 0
local currentBossModel = nil
local currentBossPart = nil
local activeRingAdornee = nil

local activeDragInput = nil
local dragOrigin = Vector2.zero
local boxOrigin = UDim2.new()
local isDragging = false

local function getGuiParent()
	if type(gethui) == "function" then
		local ok, h = pcall(gethui)
		if ok and h then return h end
	end
	return player:FindFirstChildOfClass("PlayerGui") or player:WaitForChild("PlayerGui", 5)
end

local parentGui = getGuiParent()
pcall(function()
	local old = parentGui and parentGui:FindFirstChild("ZezBossAimMini")
	if old then old:Destroy() end
	local oldRing = parentGui and parentGui:FindFirstChild("ZezBossRedCircleGui")
	if oldRing then oldRing:Destroy() end
end)

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "ZezBossAimMini"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 999999
screenGui.Parent = parentGui

local box = Instance.new("TextButton")
box.Size = UDim2.fromOffset(124, 44)
box.Position = UDim2.fromOffset(66, 175)
box.BorderSizePixel = 0
box.Font = Enum.Font.SourceSansBold
box.TextSize = 13
box.AutoButtonColor = false
box.Active = true
box.Parent = screenGui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = box

local stroke = Instance.new("UIStroke")
stroke.Thickness = 1.6
stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
stroke.Parent = box

local distLabel = Instance.new("TextLabel")
distLabel.Size = UDim2.fromOffset(140, 18)
distLabel.Position = UDim2.new(0, 0, 1, 2)
distLabel.BackgroundTransparency = 1
distLabel.Font = Enum.Font.SourceSansBold
distLabel.TextSize = 12
distLabel.TextColor3 = Color3.fromRGB(235, 235, 235)
distLabel.TextXAlignment = Enum.TextXAlignment.Left
distLabel.Text = "NO BOSS (>300m)"
distLabel.Parent = box

-- دائرة حمراء صغيرة جداً على البوس وقت القفل (داخل 300 متر فقط)
local ringGui = Instance.new("BillboardGui")
ringGui.Name = "ZezBossRedCircleGui"
ringGui.Size = UDim2.fromOffset(30, 30)
ringGui.AlwaysOnTop = true
ringGui.MaxDistance = MAX_DIST
ringGui.Enabled = false
ringGui.Parent = parentGui

local ringFrame = Instance.new("Frame")
ringFrame.Size = UDim2.fromScale(1, 1)
ringFrame.BackgroundColor3 = Color3.fromRGB(255, 35, 55)
ringFrame.BackgroundTransparency = 0.92
ringFrame.BorderSizePixel = 0
ringFrame.Parent = ringGui

local ringCorner = Instance.new("UICorner")
ringCorner.CornerRadius = UDim.new(1, 0)
ringCorner.Parent = ringFrame

local ringStroke = Instance.new("UIStroke")
ringStroke.Color = Color3.fromRGB(255, 30, 50)
ringStroke.Thickness = 1.8
ringStroke.Transparency = 0.05
ringStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
ringStroke.Parent = ringFrame

local function setRedCircleTarget(part)
	if not part or not part.Parent or not enabled or unloaded then
		ringGui.Adornee = nil
		ringGui.Enabled = false
		activeRingAdornee = nil
		return
	end
	if activeRingAdornee ~= part then
		ringGui.Adornee = part
		activeRingAdornee = part
	end
	ringGui.Enabled = true
end

local function refreshBox()
	if enabled then
		box.Text = "BOSS AIM: ON"
		box.TextColor3 = Color3.fromRGB(90, 255, 140)
		box.BackgroundColor3 = Color3.fromRGB(18, 42, 26)
		stroke.Color = Color3.fromRGB(70, 235, 120)
	else
		box.Text = "BOSS AIM: OFF"
		box.TextColor3 = Color3.fromRGB(255, 95, 105)
		box.BackgroundColor3 = Color3.fromRGB(36, 14, 18)
		stroke.Color = Color3.fromRGB(255, 45, 65)
		setRedCircleTarget(nil)
	end
end
refreshBox()

-- سحب مضبوط للموبايل بدون تحرك عند مرور الجويستك
box.InputBegan:Connect(function(input)
	if unloaded or activeDragInput then return end
	if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
		activeDragInput = input
		dragOrigin = Vector2.new(input.Position.X, input.Position.Y)
		boxOrigin = box.Position
		isDragging = false
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if unloaded or input ~= activeDragInput then return end
	if input.UserInputState == Enum.UserInputState.Change then
		local delta = Vector2.new(input.Position.X, input.Position.Y) - dragOrigin
		if delta.Magnitude > 18 then
			isDragging = true
		end
		if isDragging then
			local vp = (camera and camera.ViewportSize) or Vector2.new(1280, 720)
			local x = math.clamp(boxOrigin.X.Offset + delta.X, 6, math.max(6, vp.X - box.AbsoluteSize.X - 6))
			local y = math.clamp(boxOrigin.Y.Offset + delta.Y, 6, math.max(6, vp.Y - box.AbsoluteSize.Y - 26))
			box.Position = UDim2.fromOffset(x, y)
		end
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input ~= activeDragInput then return end
	local wasTap = not isDragging
	activeDragInput = nil
	isDragging = false
	if not unloaded and wasTap then
		enabled = not enabled
		refreshBox()
	end
end)

local function isPlayerCharacter(model)
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr.Character == model then return true end
	end
	return false
end

local function getAimPart(model)
	return model:FindFirstChild("Head")
		or model:FindFirstChild("HumanoidRootPart")
		or model:FindFirstChild("UpperTorso")
		or model:FindFirstChild("Torso")
end

local function isBossModel(model)
	if not model or not model:IsA("Model") or isPlayerCharacter(model) then return false end
	local hum = model:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return false end

	if model:GetAttribute("IsBoss") == true or model:GetAttribute("Boss") == true then
		return true
	end

	local name = string.lower(model.Name)
	if string.find(name, "boss", 1, true)
		or string.find(name, "raid", 1, true)
		or string.find(name, "lord", 1, true)
		or string.find(name, "king", 1, true)
		or string.find(name, "minato", 1, true)
		or string.find(name, "obuto", 1, true)
		or string.find(name, "مينادو", 1, true) then
		return true
	end

	if hum.MaxHealth >= BOSS_HP_THRESHOLD then
		return true
	end
	return false
end

local function findClosestBoss(originPos)
	local bestModel, bestPart, bestDist = nil, nil, MAX_DIST

	local function checkModel(model)
		if not isBossModel(model) then return end
		local part = getAimPart(model)
		if not part or not part:IsA("BasePart") then return end
		local d = (part.Position - originPos).Magnitude
		if d <= MAX_DIST and d < bestDist then
			bestDist = d
			bestModel = model
			bestPart = part
		end
	end

	local folders = { "Bosses", "Boss", "Enemies", "NPCs", "NPC", "Mobs", "Living", "Characters" }
	local foundAnyFolder = false
	for _, fname in ipairs(folders) do
		local f = Workspace:FindFirstChild(fname)
		if f then
			foundAnyFolder = true
			for _, desc in ipairs(f:GetDescendants()) do
				if desc:IsA("Model") then checkModel(desc) end
			end
		end
	end

	if not foundAnyFolder or not bestPart then
		for _, desc in ipairs(Workspace:GetDescendants()) do
			if desc:IsA("Model") and desc:FindFirstChildOfClass("Humanoid") then
				checkModel(desc)
			end
		end
	end

	return bestModel, bestPart
end

local function applyAim(dt)
	if unloaded or not enabled then
		setRedCircleTarget(nil)
		return
	end
	camera = Workspace.CurrentCamera

	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then
		setRedCircleTarget(nil)
		return
	end

	local now = os.clock()
	if now - lastScan >= SCAN_INTERVAL then
		lastScan = now
		currentBossModel, currentBossPart = findClosestBoss(root.Position)
	end

	if not currentBossModel or not currentBossPart or not currentBossPart.Parent then
		distLabel.Text = "NO BOSS (>300m)"
		setRedCircleTarget(nil)
		return
	end

	local targetHum = currentBossModel:FindFirstChildOfClass("Humanoid")
	local d = (currentBossPart.Position - root.Position).Magnitude
	if not targetHum or targetHum.Health <= 0 or d > MAX_DIST then
		currentBossModel, currentBossPart = nil, nil
		distLabel.Text = "NO BOSS (>300m)"
		setRedCircleTarget(nil)
		return
	end

	setRedCircleTarget(currentBossPart)
	distLabel.Text = string.format("%s | %dm", currentBossModel.Name, math.floor(d))

	local aimPos = currentBossPart.Position
	local alpha = math.clamp(SMOOTHNESS * dt * 60, 0, 1)

	if camera then
		local camPos = camera.CFrame.Position
		camera.CFrame = camera.CFrame:Lerp(CFrame.lookAt(camPos, aimPos), alpha)
	end

	local lookPos = Vector3.new(aimPos.X, root.Position.Y, aimPos.Z)
	if (lookPos - root.Position).Magnitude > 0.05 then
		local prevAutoRotate = hum.AutoRotate
		hum.AutoRotate = false
		root.CFrame = root.CFrame:Lerp(CFrame.lookAt(root.Position, lookPos), alpha)
		hum.AutoRotate = prevAutoRotate
	end
end

local BIND_NAME = "ZezBossCameraAim"
pcall(function() RunService:UnbindFromRenderStep(BIND_NAME) end)
RunService:BindToRenderStep(BIND_NAME, Enum.RenderPriority.Camera.Value + 2, applyAim)

RunService.RenderStepped:Connect(function(dt)
	if unloaded or not enabled then return end
	applyAim(dt)
end)
