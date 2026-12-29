-- ZEZ - Shinobi Origins | Fixed Mini Boss Camera Aimbot
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local camera = Workspace.CurrentCamera

local MAX_DIST = 900
local SMOOTHNESS = 0.30
local SCAN_INTERVAL = 0.20
local BOSS_HP_THRESHOLD = 2500
local FALLBACK_ANY_NPC = false -- خلّيها true لو عايزه يمسك أي NPC لو مفيش بوس ظاهر

local enabled = true
local unloaded = false
local lastScan = 0
local currentBossPart = nil
local activeInput = nil
local dragStartPos = Vector2.zero
local boxStartPos = UDim2.new()
local didDrag = false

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
end)

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "ZezBossAimMini"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 999999
screenGui.Parent = parentGui

local box = Instance.new("TextButton")
box.Size = UDim2.fromOffset(112, 42)
box.Position = UDim2.fromOffset(20, 160)
box.BorderSizePixel = 0
box.Font = Enum.Font.SourceSansBold
box.TextSize = 14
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
	end
end
refreshBox()

-- سحب مضبوط بدون تحرك عند مرور اليد أثناء المشي
box.InputBegan:Connect(function(input)
	if unloaded or activeInput then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		activeInput = input
		dragStartPos = Vector2.new(input.Position.X, input.Position.Y)
		boxStartPos = box.Position
		didDrag = false
	end
end)

box.InputChanged:Connect(function(input)
	if unloaded or input ~= activeInput then return end
	local delta = Vector2.new(input.Position.X, input.Position.Y) - dragStartPos
	if delta.Magnitude > 12 then
		didDrag = true
	end
	if didDrag then
		local vp = (camera and camera.ViewportSize) or Vector2.new(1280, 720)
		local newX = math.clamp(boxStartPos.X.Offset + delta.X, 6, math.max(6, vp.X - box.AbsoluteSize.X - 6))
		local newY = math.clamp(boxStartPos.Y.Offset + delta.Y, 6, math.max(6, vp.Y - box.AbsoluteSize.Y - 6))
		box.Position = UDim2.fromOffset(newX, newY)
	end
end)

box.InputEnded:Connect(function(input)
	if input ~= activeInput then return end
	local wasTap = not didDrag
	activeInput = nil
	didDrag = false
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
		or string.find(name, "king", 1, true) then
		return true
	end

	if hum.MaxHealth >= BOSS_HP_THRESHOLD then
		return true
	end
	return false
end

local function findTargetPart(originPos)
	local bestBoss, bestBossDist = nil, MAX_DIST
	local bestFallback, bestFallbackDist = nil, MAX_DIST

	local function evaluate(model)
		if not model or not model:IsA("Model") or isPlayerCharacter(model) then return end
		local hum = model:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then return end
		local part = model:FindFirstChild("Head") or model:FindFirstChild("HumanoidRootPart")
		if not part or not part:IsA("BasePart") then return end

		local dist = (part.Position - originPos).Magnitude
		if dist > MAX_DIST then return end

		if isBossModel(model) then
			if dist < bestBossDist then
				bestBossDist = dist
				bestBoss = part
			end
		elseif FALLBACK_ANY_NPC and dist < bestFallbackDist then
			bestFallbackDist = dist
			bestFallback = part
		end
	end

	local containers = {}
	for _, folderName in ipairs({ "Bosses", "Boss", "Enemies", "NPCs", "NPC", "Mobs", "Live" }) do
		local f = Workspace:FindFirstChild(folderName)
		if f then containers[#containers + 1] = f end
	end

	if #containers > 0 then
		for _, c in ipairs(containers) do
			for _, desc in ipairs(c:GetDescendants()) do
				if desc:IsA("Model") then evaluate(desc) end
			end
		end
	else
		for _, ch in ipairs(Workspace:GetChildren()) do
			if ch:IsA("Model") then evaluate(ch) end
		end
	end

	return bestBoss or bestFallback
end

local BIND_NAME = "ZezBossCameraAim"
pcall(function() RunService:UnbindFromRenderStep(BIND_NAME) end)

RunService:BindToRenderStep(BIND_NAME, Enum.RenderPriority.Camera.Value + 1, function(dt)
	if unloaded or not enabled then return end
	camera = Workspace.CurrentCamera

	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then return end

	local now = os.clock()
	if now - lastScan >= SCAN_INTERVAL then
		lastScan = now
		currentBossPart = findTargetPart(root.Position)
	end

	if not currentBossPart or not currentBossPart.Parent then return end
	local targetHum = currentBossPart.Parent:FindFirstChildOfClass("Humanoid")
	if not targetHum or targetHum.Health <= 0 then
		currentBossPart = nil
		return
	end

	local aimPos = currentBossPart.Position
	local alpha = math.clamp(SMOOTHNESS * dt * 60, 0, 1)

	if camera then
		camera.CFrame = camera.CFrame:Lerp(CFrame.new(camera.CFrame.Position, aimPos), alpha)
	end

	local lookPos = Vector3.new(aimPos.X, root.Position.Y, aimPos.Z)
	if (lookPos - root.Position).Magnitude > 0.05 then
		root.CFrame = root.CFrame:Lerp(CFrame.lookAt(root.Position, lookPos), alpha)
	end
end)
