-- ZEZ - Shinobi Origins | Mini Boss-Only Camera Aimbot
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local camera = Workspace.CurrentCamera

local MAX_DIST = 600
local SMOOTHNESS = 0.25
local SCAN_INTERVAL = 0.15

local enabled = true
local unloaded = false
local lastScan = 0
local currentBossPart = nil
local connections = {}

local function trackConn(c)
	connections[#connections + 1] = c
	return c
end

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
box.Size = UDim2.fromOffset(108, 42)
box.Position = UDim2.fromOffset(20, 160)
box.BorderSizePixel = 0
box.Font = Enum.Font.SourceSansBold
box.TextSize = 14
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

local dragging, moved, dragStart, startPos = false, false, Vector2.zero, box.Position
box.InputBegan:Connect(function(i)
	if unloaded then return end
	if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
		dragging, moved = true, false
		dragStart = Vector2.new(i.Position.X, i.Position.Y)
		startPos = box.Position
	end
end)

trackConn(UserInputService.InputChanged:Connect(function(i)
	if unloaded or not dragging then return end
	if i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch then
		local d = Vector2.new(i.Position.X, i.Position.Y) - dragStart
		if d.Magnitude > 8 then moved = true end
		local vp = (camera and camera.ViewportSize) or Vector2.new(1280, 720)
		box.Position = UDim2.fromOffset(
			math.clamp(startPos.X.Offset + d.X, 6, math.max(6, vp.X - box.AbsoluteSize.X - 6)),
			math.clamp(startPos.Y.Offset + d.Y, 6, math.max(6, vp.Y - box.AbsoluteSize.Y - 6))
		)
	end
end))

trackConn(UserInputService.InputEnded:Connect(function(i)
	if dragging and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
		local wasTap = not moved
		dragging = false
		if wasTap then
			enabled = not enabled
			refreshBox()
		end
	end
end))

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
	local lowerName = string.lower(model.Name)
	if string.find(lowerName, "boss", 1, true) then
		return true
	end
	if hum.MaxHealth >= 5000 then
		return true
	end
	return false
end

local function findClosestBoss(originPos)
	local bestPart, bestDist = nil, MAX_DIST
	local containers = {}
	for _, n in ipairs({ "Bosses", "Boss", "Enemies", "NPCs", "Mobs" }) do
		local f = Workspace:FindFirstChild(n)
		if f then containers[#containers + 1] = f end
	end
	if #containers == 0 then containers[1] = Workspace end

	local function check(model)
		if not isBossModel(model) then return end
		local part = model:FindFirstChild("Head") or model:FindFirstChild("HumanoidRootPart")
		if not part or not part:IsA("BasePart") then return end
		local d = (part.Position - originPos).Magnitude
		if d < bestDist then
			bestDist = d
			bestPart = part
		end
	end

	for _, c in ipairs(containers) do
		if c == Workspace then
			for _, ch in ipairs(Workspace:GetChildren()) do check(ch) end
		else
			for _, desc in ipairs(c:GetDescendants()) do
				if desc:IsA("Model") then check(desc) end
			end
		end
	end
	return bestPart
end

trackConn(RunService.RenderStepped:Connect(function(dt)
	if unloaded or not enabled then return end
	camera = Workspace.CurrentCamera

	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then return end

	local now = os.clock()
	if now - lastScan >= SCAN_INTERVAL then
		lastScan = now
		currentBossPart = findClosestBoss(root.Position)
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
end))
