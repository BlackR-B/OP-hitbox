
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
            connection:Disconnect()
        end
    end

    for _, v in pairs(old.balls or {}) do
        pcall(function()
            if v.box then v.box:Destroy() end
            if v.ring then v.ring:Remove() end
            if v.landingRing then v.landingRing:Remove() end
            if v.landingH then v.landingH:Remove() end
            if v.landingV then v.landingV:Remove() end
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

-- Hitbox settings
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

    -- Landing prediction marker
    local landingRing = Drawing.new("Circle")
    landingRing.Color = Color3.fromRGB(255, 50, 50)
    landingRing.Radius = 12
    landingRing.NumSides = 32
    landingRing.Thickness = 2
    landingRing.Filled = false
    landingRing.Visible = false

    local landingH = Drawing.new("Line")
    landingH.Color = Color3.fromRGB(255, 50, 50)
    landingH.Thickness = 2
    landingH.Visible = false

    local landingV = Drawing.new("Line")
    landingV.Color = Color3.fromRGB(255, 50, 50)
    landingV.Thickness = 2
    landingV.Visible = false

    balls[ball] = {
        box = box,
        ring = ring,
        landingRing = landingRing,
        landingH = landingH,
        landingV = landingV
    }
end

local function killBall(ball)
    local d = balls[ball]

    if not d then return end

    pcall(function()
        d.box:Destroy()
        d.ring:Remove()
        d.landingRing:Remove()
        d.landingH:Remove()
        d.landingV:Remove()
    end)

    balls[ball] = nil
end

-- Predict ball landing position
local function predictLanding(ball, root)
    local velocity = root.AssemblyLinearVelocity
    local gravity = Vector3.new(0, -workspace.Gravity, 0)

    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude

    local excluded = {ball}

    for _, player in ipairs(Players:GetPlayers()) do
        if player.Character then
            table.insert(excluded, player.Character)
        end
    end

    params.FilterDescendantsInstances = excluded

    local previous = root.Position
    local step = 0.05
    local maxTime = 5

    for t = step, maxTime, step do
        local nextPos = root.Position
            + velocity * t
            + gravity * (0.5 * t * t)

        local direction = nextPos - previous
        local result = workspace:Raycast(previous, direction, params)

        if result then
            return result.Position
        end

        previous = nextPos
    end

    return nil
end

-- Ball connections
local added = CS:GetInstanceAddedSignal("Ball"):Connect(addBall)
local removed = CS:GetInstanceRemovedSignal("Ball"):Connect(killBall)

local render = RS.RenderStepped:Connect(function()
    cam = workspace.CurrentCamera

    for ball, d in pairs(balls) do
        local root = ball.PrimaryPart or ball:FindFirstChildWhichIsA("BasePart", true)

        if not root or not ball.Parent then
            killBall(ball)
        else
            d.box.CFrame = root.CFrame

            -- Original hitbox ring
            local pos, on = cam:WorldToViewportPoint(root.Position)

            if on and pos.Z > 0 then
                local edge = cam:WorldToViewportPoint(
                    root.Position + cam.CFrame.RightVector * rad
                )

                local r = math.abs(edge.X - pos.X)

                if r ~= r or r <= 0 then
                    d.ring.Visible = false
                else
                    d.ring.Position = vec2(pos.X, pos.Y)
                    d.ring.Radius = r
                    d.ring.Visible = true
                end
            else
                d.ring.Visible = false
            end

            -- Landing prediction
            local landingPos = predictLanding(ball, root)

            if landingPos then
                local screenPos, visible = cam:WorldToViewportPoint(landingPos)

                if visible and screenPos.Z > 0 then
                    local point = vec2(screenPos.X, screenPos.Y)

                    d.landingRing.Position = point
                    d.landingRing.Visible = true

                    d.landingH.From = vec2(point.X - 7, point.Y)
                    d.landingH.To = vec2(point.X + 7, point.Y)
                    d.landingH.Visible = true

                    d.landingV.From = vec2(point.X, point.Y - 7)
                    d.landingV.To = vec2(point.X, point.Y + 7)
                    d.landingV.Visible = true
                else
                    d.landingRing.Visible = false
                    d.landingH.Visible = false
                    d.landingV.Visible = false
                end
            else
                d.landingRing.Visible = false
                d.landingH.Visible = false
                d.landingV.Visible = false
            end
        end
    end
end)

for _, ball in ipairs(CS:GetTagged("Ball")) do
    addBall(ball)
end

-- Player Look Direction settings
local lookLines = {}

local lookColor = Color3.fromRGB(255, 255, 0)
local lookLength = 40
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

    lookLines[player] = line
end

local function removePlayer(player)
    local line = lookLines[player]

    if line then
        line:Remove()
        lookLines[player] = nil
    end
end

for _, player in ipairs(Players:GetPlayers()) do
    addPlayer(player)
end

local playerAdded = Players.PlayerAdded:Connect(addPlayer)
local playerRemoving = Players.PlayerRemoving:Connect(removePlayer)

-- Render Look Direction
local lookRender = RS.RenderStepped:Connect(function()
    cam = workspace.CurrentCamera

    for player, line in pairs(lookLines) do
        local character = player.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        local head = character and character:FindFirstChild("Head")

        if root then
            local direction = head and head.CFrame.LookVector
                or root.CFrame.LookVector

            local startPos = (head and head.Position or root.Position)
                + direction * 1.5

            local endPos = startPos + direction * lookLength

            local p1 = cam:WorldToViewportPoint(startPos)
            local p2 = cam:WorldToViewportPoint(endPos)

            if p1.Z > 0 and p2.Z > 0 then
                line.From = vec2(p1.X, p1.Y)
                line.To = vec2(p2.X, p2.Y)
                line.Visible = true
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
        text = "YELLOW - Player Look Direction",
        color = Color3.fromRGB(255, 255, 0)
    },
    {
        text = "RED - Physics Landing Prediction",
        color = Color3.fromRGB(255, 50, 50)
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

-- Save state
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
