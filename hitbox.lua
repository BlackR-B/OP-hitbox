
local genv = getgenv()

-- Cleanup old version
if genv.VLHitbox then
    local old = genv.VLHitbox

    for _, connection in pairs({
        old.render,
        old.added,
        old.removed,
        old.lookRender,
        old.playerAdded,
        old.playerRemoving
    }) do
        if connection then
            pcall(function()
                connection:Disconnect()
            end)
        end
    end

    for _, data in pairs(old.balls or {}) do
        pcall(function()
            if data.box then data.box:Destroy() end
            if data.ring then data.ring:Remove() end
        end)
    end

    for _, line in pairs(old.lookLines or {}) do
        pcall(function()
            line:Remove()
        end)
    end

    for _, label in pairs(old.legend or {}) do
        pcall(function()
            label:Remove()
        end)
    end
end

if genv.VolleyballLegendsHitboxExpander then
    pcall(function()
        genv.VolleyballLegendsHitboxExpander.cleanup()
    end)
    genv.VolleyballLegendsHitboxExpander = nil
end

-- Services
local CS = game:GetService("CollectionService")
local RS = game:GetService("RunService")
local Players = game:GetService("Players")

local LocalPlayer = Players.LocalPlayer
local cam = workspace.CurrentCamera
local vec2 = Vector2.new

-- Ball Hitbox Settings
local rad = 6
local col = Color3.fromRGB(0, 255, 255)
local trans = 0.25
local thick = 2.5

local balls = {}

local function addBall(ball)
    if not ball:IsA("Model") or not ball:IsDescendantOf(workspace) then
        return
    end

    local root = ball.PrimaryPart or ball:FindFirstChildWhichIsA("BasePart", true)

    if not root or balls[ball] then
        return
    end

    local box = Instance.new("Part")
    box.Shape = Enum.PartType.Ball
    box.Size = Vector3.new(rad * 2, rad * 2, rad * 2)
    box.CFrame = root.CFrame
    box.Transparency = 1
    box.CanCollide = false
    box.CanTouch = false
    box.CanQuery = true
    box.Anchored = true
    box.CastShadow = false
    box.Massless = true
    box.Parent = ball

    local ring = Drawing.new("Circle")
    ring.Color = col
    ring.Filled = false
    ring.NumSides = 128
    ring.Thickness = thick
    ring.Transparency = trans
    ring.Visible = false

    balls[ball] = {
        box = box,
        ring = ring
    }
end

local function killBall(ball)
    local data = balls[ball]
    if not data then return end

    pcall(function()
        data.box:Destroy()
        data.ring:Remove()
    end)

    balls[ball] = nil
end

-- Ball Connections
local added = CS:GetInstanceAddedSignal("Ball"):Connect(addBall)
local removed = CS:GetInstanceRemovedSignal("Ball"):Connect(killBall)

local render = RS.RenderStepped:Connect(function()
    cam = workspace.CurrentCamera
    if not cam then return end

    for ball, data in pairs(balls) do
        local root = ball.PrimaryPart or ball:FindFirstChildWhichIsA("BasePart", true)

        if not root or not ball.Parent then
            killBall(ball)
        else
            data.box.CFrame = root.CFrame

            local pos, onScreen = cam:WorldToViewportPoint(root.Position)

            if onScreen and pos.Z > 0 then
                local edge = cam:WorldToViewportPoint(
                    root.Position + cam.CFrame.RightVector * rad
                )

                local radius = math.abs(edge.X - pos.X)

                if radius > 0 and radius == radius then
                    data.ring.Position = vec2(pos.X, pos.Y)
                    data.ring.Radius = radius
                    data.ring.Visible = true
                else
                    data.ring.Visible = false
                end
            else
                data.ring.Visible = false
            end
        end
    end
end)

for _, ball in ipairs(CS:GetTagged("Ball")) do
    addBall(ball)
end

-- Player Direction Settings
local lookLines = {}

local lookColor = Color3.fromRGB(255, 255, 0)
local lookLength = 100
local lookThickness = 2

local function addPlayer(player)
    if player == LocalPlayer or lookLines[player] then
        return
    end

    local line = Drawing.new("Line")
    line.Color = lookColor
    line.Thickness = lookThickness
    line.Transparency = 1
    line.Visible = false

    pcall(function()
        line.ZIndex = 2
    end)

    lookLines[player] = line
end

local function removePlayer(player)
    local line = lookLines[player]

    if line then
        pcall(function()
            line:Remove()
        end)

        lookLines[player] = nil
    end
end

for _, player in ipairs(Players:GetPlayers()) do
    addPlayer(player)
end

local playerAdded = Players.PlayerAdded:Connect(addPlayer)
local playerRemoving = Players.PlayerRemoving:Connect(removePlayer)

-- Player Direction Render (Ground Parallel)
local lookRender = RS.RenderStepped:Connect(function()
    cam = workspace.CurrentCamera
    if not cam then return end

    for player, line in pairs(lookLines) do
        local character = player.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")

        local isOpponent = player.Team ~= LocalPlayer.Team

        if isOpponent and root and humanoid and humanoid.Health > 0 then
            local rootPosition = root.Position
            local look = root.CFrame.LookVector

            -- Remove vertical component completely
            local direction = Vector3.new(look.X, 0, look.Z)

            if direction.Magnitude > 0.001 then
                direction = direction.Unit

                -- Same Y coordinate for both endpoints
                local startPos = Vector3.new(
                    rootPosition.X,
                    rootPosition.Y,
                    rootPosition.Z
                )

                local endPos = startPos + Vector3.new(
                    direction.X * lookLength,
                    0,
                    direction.Z * lookLength
                )

                local p1 = cam:WorldToViewportPoint(startPos)
                local p2 = cam:WorldToViewportPoint(endPos)

                if p1.Z > 0 then
                    line.From = vec2(p1.X, p1.Y)
                    line.To = vec2(p2.X, p2.Y)
                    line.Visible = true
                else
                    line.Visible = false
                end
            else
                line.Visible = false
            end
        else
            line.Visible = false
        end
    end
end)

-- Legend
local legend = {}

local legendItems = {
    {
        text = "CYAN - Ball Hitbox",
        color = Color3.fromRGB(0, 255, 255)
    },
    {
        text = "YELLOW - Opponent Direction (100 studs)",
        color = Color3.fromRGB(255, 255, 0)
    }
}

for i, item in ipairs(legendItems) do
    local label = Drawing.new("Text")
    label.Text = item.text
    label.Color = item.color
    label.Size = 16
    label.Position = Vector2.new(15, 100 + (i - 1) * 22)
    label.Outline = true
    label.Center = false
    label.Visible = true

    legend[i] = label
end

-- Save State
genv.VLHitbox = {
    render = render,
    added = added,
    removed = removed,
    balls = balls,

    lookRender = lookRender,
    playerAdded = playerAdded,
    playerRemoving = playerRemoving,
    lookLines = lookLines,

    legend = legend
}
