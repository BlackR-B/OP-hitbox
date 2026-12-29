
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
            if data.touchConnection then
                data.touchConnection:Disconnect()
            end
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

    if old.lastTouchHighlight then
        pcall(function()
            old.lastTouchHighlight:Destroy()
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

-- Last Touch Highlight Settings
local lastTouchPlayer = nil
local lastTouchHighlight = nil

local function setLastTouchPlayer(player)
    if not player or not player.Character then
        return
    end

    if lastTouchPlayer == player
        and lastTouchHighlight
        and lastTouchHighlight.Parent then
        return
    end

    if lastTouchHighlight then
        pcall(function()
            lastTouchHighlight:Destroy()
        end)
        lastTouchHighlight = nil
    end

    lastTouchPlayer = player

    local character = player.Character
    if not character then return end

    local highlight = Instance.new("Highlight")
    highlight.Name = "LastTouchHighlight"
    highlight.Adornee = character
    highlight.FillColor = Color3.fromRGB(0, 255, 0)
    highlight.OutlineColor = Color3.fromRGB(0, 255, 0)
    highlight.FillTransparency = 0.5
    highlight.OutlineTransparency = 0
    highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    highlight.Parent = character

    lastTouchHighlight = highlight
end

local function detectTouchPlayer(hit)
    if not hit then return end

    local current = hit

    while current and current ~= workspace do
        if current:IsA("Model") then
            local player = Players:GetPlayerFromCharacter(current)

            if player then
                setLastTouchPlayer(player)
                return
            end
        end

        current = current.Parent
    end
end

-- Ball Hitbox Settings
local rad = 4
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

    -- Detect latest player touching the ball
    local touchConnection = root.Touched:Connect(function(hit)
        detectTouchPlayer(hit)
    end)

    balls[ball] = {
        box = box,
        ring = ring,
        touchConnection = touchConnection
    }
end

local function killBall(ball)
    local data = balls[ball]
    if not data then return end

    pcall(function()
        if data.touchConnection then
            data.touchConnection:Disconnect()
        end
        if data.box then data.box:Destroy() end
        if data.ring then data.ring:Remove() end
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

    -- Clear highlight if highlighted player leaves
    if lastTouchPlayer == player then
        if lastTouchHighlight then
            pcall(function()
                lastTouchHighlight:Destroy()
            end)
        end

        lastTouchHighlight = nil
        lastTouchPlayer = nil
    end
end

for _, player in ipairs(Players:GetPlayers()) do
    addPlayer(player)
end

local playerAdded = Players.PlayerAdded:Connect(addPlayer)
local playerRemoving = Players.PlayerRemoving:Connect(removePlayer)

-- Viewport Line Clipping
local function clipLineToViewport(x1, y1, x2, y2, width, height)
    local dx = x2 - x1
    local dy = y2 - y1

    local tMin = 0
    local tMax = 1

    local function clip(p, q)
        if math.abs(p) < 0.000001 then
            return q >= 0
        end

        local r = q / p

        if p < 0 then
            if r > tMax then return false end
            if r > tMin then tMin = r end
        else
            if r < tMin then return false end
            if r < tMax then tMax = r end
        end

        return true
    end

    if not clip(-dx, x1) then return nil end
    if not clip(dx, width - x1) then return nil end
    if not clip(-dy, y1) then return nil end
    if not clip(dy, height - y1) then return nil end

    return
        Vector2.new(x1 + tMin * dx, y1 + tMin * dy),
        Vector2.new(x1 + tMax * dx, y1 + tMax * dy)
end

-- Near Plane Clipping
local function clipToNearPlane(startPos, endPos, camera)
    local cameraCF = camera.CFrame
    local near = 0.05

    local p1 = cameraCF:PointToObjectSpace(startPos)
    local p2 = cameraCF:PointToObjectSpace(endPos)

    local z1 = -p1.Z
    local z2 = -p2.Z

    if z1 < near and z2 < near then
        return nil
    end

    if z1 < near then
        local t = (near - z1) / (z2 - z1)
        p1 = p1:Lerp(p2, t)
    elseif z2 < near then
        local t = (near - z1) / (z2 - z1)
        p2 = p1:Lerp(p2, t)
    end

    return cameraCF:PointToWorldSpace(p1),
        cameraCF:PointToWorldSpace(p2)
end

-- Player Direction Render
local lookRender = RS.RenderStepped:Connect(function()
    cam = workspace.CurrentCamera
    if not cam then return end

    local viewport = cam.ViewportSize

    for player, line in pairs(lookLines) do
        local character = player.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")

        if player.Team ~= LocalPlayer.Team
            and root
            and humanoid
            and humanoid.Health > 0 then

            -- Character world facing direction
            local facing = root.CFrame.LookVector

            -- Ground plane direction
            local direction = Vector3.new(
                facing.X,
                0,
                facing.Z
            )

            if direction.Magnitude > 0.001 then
                direction = direction.Unit

                local startPos = root.Position
                local endPos = startPos + direction * lookLength

                -- Clip against camera near plane
                local clippedStart, clippedEnd =
                    clipToNearPlane(startPos, endPos, cam)

                if clippedStart and clippedEnd then
                    local p1 = cam:WorldToViewportPoint(clippedStart)
                    local p2 = cam:WorldToViewportPoint(clippedEnd)

                    local from, to = clipLineToViewport(
                        p1.X,
                        p1.Y,
                        p2.X,
                        p2.Y,
                        viewport.X,
                        viewport.Y
                    )

                    if from and to then
                        line.From = from
                        line.To = to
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
    },
    {
        text = "GREEN - Last Player Touch",
        color = Color3.fromRGB(0, 255, 0)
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

    legend = legend,

    lastTouchPlayer = lastTouchPlayer,
    lastTouchHighlight = lastTouchHighlight
}
