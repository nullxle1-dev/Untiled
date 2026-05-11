local _version = "1.6.64-fix"
local WindUI = loadstring(game:HttpGet("https://github.com/Footagesus/WindUI/releases/download/" .. _version .. "/main.lua"))()

WindUI:SetFont("rbxassetid://12187375422")
WindUI:SetTheme("Dark")

local Window = WindUI:CreateWindow({
    Title = "ZeroByte",
    Icon = "rbxassetid://118984094934710",
    Author = "by Null",
})

-- // Services
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local currentCamera = Workspace.CurrentCamera

-- // Connection Manager
local conns = {}
local function addConn(name, conn)
    if conns[name] then conns[name]:Disconnect() end
    conns[name] = conn
end
local function remConn(name)
    if conns[name] then conns[name]:Disconnect() conns[name] = nil end
end
local function cleanConns()
    for n, _ in pairs(conns) do remConn(n) end
end

-- // Helpers
local function getChar()
    return player.Character or player.CharacterAdded:Wait()
end

local function getHum()
    local c = getChar()
    return c:FindFirstChildOfClass("Humanoid")
end

local function getRoot()
    local c = player.Character
    if not c then return nil end
    return c:FindFirstChild("HumanoidRootPart") or c:FindFirstChild("Torso") or c.PrimaryPart
end

local function isAlive()
    local h = getHum()
    return h and h.Health > 0
end

local function getTeam()
    return getChar():GetAttribute("Team")
end

-- // Game Structure Helpers (from reference)
local function getTasks()
    local map = Workspace:FindFirstChild("MAPS") and Workspace.MAPS:FindFirstChild("GAME MAP")
    return map and map:FindFirstChild("Tasks")
end

local function getGenerators()
    local tasks = getTasks()
    if not tasks then return {} end
    local folder = tasks:FindFirstChild("Generators")
    return folder and folder:GetChildren() or {}
end

local function getFuseBoxes()
    local tasks = getTasks()
    if not tasks then return {} end
    local folder = tasks:FindFirstChild("FuseBoxes")
    return folder and folder:GetChildren() or {}
end

local function getGenPrompts(generator)
    local prompts = {}
    local rootPart = generator:FindFirstChild("RootPart")
    if not rootPart then return prompts end
    for i = 1, 3 do
        local point = rootPart:FindFirstChild("Point" .. i)
        if point then
            local prompt = point:FindFirstChild("ProximityPrompt")
            if prompt then table.insert(prompts, prompt) end
        end
    end
    return prompts
end

-- // Safe Teleport (Always Enabled - no toggle needed)
local safeTeleporting = false

local function safeTp(targetCFrame, bypass)
    if safeTeleporting then return end
    if typeof(targetCFrame) ~= "CFrame" then return end
    
    local root = getRoot()
    if not root then return end
    
    local humanoid = getHum()
    if humanoid then humanoid.PlatformStand = true end
    
    safeTeleporting = true
    local wasAnchored = root.Anchored
    root.Anchored = true
    
    local startCF = root.CFrame
    local dist = (startCF.Position - targetCFrame.Position).Magnitude
    local duration = math.clamp(dist / 500, 0.15, 3)
    local step = 0
    
    while step < duration do
        step += RunService.Heartbeat:Wait()
        local alpha = math.clamp(step / duration, 0, 1)
        root.CFrame = startCF:Lerp(targetCFrame, alpha)
    end
    
    root.CFrame = targetCFrame
    root.Anchored = wasAnchored
    if humanoid then
        humanoid.PlatformStand = false
        humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
    end
    safeTeleporting = false
end

-- // Server Hop
local function serverHop()
    queue_on_teleport("task.wait(5) loadstring(game:HttpGet('https://raw.githubusercontent.com/nullxle1-dev/Jsiodkejeoejfoxnskse/refs/heads/main/ZeroByte.lua'))()")
    TeleportService:Teleport(game.PlaceId, player)
end

-- // Custom Fullbright (Player Tab)
local fbOrig = {}

local function startFB()
    fbOrig.brightness = Lighting.Brightness
    fbOrig.globalShadows = Lighting.GlobalShadows
    fbOrig.ambient = Lighting.Ambient
    fbOrig.outdoorAmbient = Lighting.OutdoorAmbient
    fbOrig.clockTime = Lighting.ClockTime
    fbOrig.fogEnd = Lighting.FogEnd
    fbOrig.fogStart = Lighting.FogStart
    
    Lighting.Brightness = 3
    Lighting.GlobalShadows = false
    Lighting.Ambient = Color3.fromRGB(120, 120, 120)
    Lighting.OutdoorAmbient = Color3.fromRGB(140, 140, 140)
    Lighting.ClockTime = 14
    Lighting.FogEnd = 100000
    Lighting.FogStart = 0
    
    addConn("FB", RunService.Heartbeat:Connect(function()
        if Lighting.Brightness < 2 then Lighting.Brightness = 3 end
        if Lighting.GlobalShadows then Lighting.GlobalShadows = false end
    end))
end

local function stopFB()
    remConn("FB")
    if fbOrig.brightness then
        Lighting.Brightness = fbOrig.brightness
        Lighting.GlobalShadows = fbOrig.globalShadows
        Lighting.Ambient = fbOrig.ambient
        Lighting.OutdoorAmbient = fbOrig.outdoorAmbient
        Lighting.ClockTime = fbOrig.clockTime
        Lighting.FogEnd = fbOrig.fogEnd
        Lighting.FogStart = fbOrig.fogStart
    end
end

-- // Custom Highlight ESP (using Roblox Highlight + BillboardGui)
-- Colors borrowed from reference: Survivor=green, Killer=red, Generator=blue, Battery=orange, Fusebox=yellow, Trap=purple-red
local espObjects = {}

local function createESP(target, color, label)
    if not target or not target.Parent then return nil end
    if target:FindFirstChild("ZeroByteESP") then return nil end
    
    local container = Instance.new("Folder")
    container.Name = "ZeroByteESP"
    container.Parent = target
    
    local highlight = Instance.new("Highlight")
    highlight.FillColor = color
    highlight.OutlineColor = color
    highlight.FillTransparency = 0.7
    highlight.OutlineTransparency = 0
    highlight.Parent = container
    
    local billboard = Instance.new("BillboardGui")
    billboard.Size = UDim2.new(0, 100, 0, 50)
    billboard.StudsOffset = Vector3.new(0, 3, 0)
    billboard.AlwaysOnTop = true
    billboard.Parent = container
    
    local textLabel = Instance.new("TextLabel")
    textLabel.Size = UDim2.new(1, 0, 1, 0)
    textLabel.BackgroundTransparency = 1
    textLabel.TextColor3 = color
    textLabel.TextStrokeTransparency = 0.5
    textLabel.TextScaled = true
    textLabel.Text = label
    textLabel.Parent = billboard
    
    local distLabel = Instance.new("TextLabel")
    distLabel.Size = UDim2.new(1, 0, 0.5, 0)
    distLabel.Position = UDim2.new(0, 0, 1, 0)
    distLabel.BackgroundTransparency = 1
    distLabel.TextColor3 = Color3.new(1, 1, 1)
    distLabel.TextStrokeTransparency = 0.5
    distLabel.TextScaled = true
    distLabel.Text = ""
    distLabel.Parent = billboard
    
    return {container = container, highlight = highlight, text = textLabel, dist = distLabel, target = target}
end

local function updateESP(espData)
    if not espData or not espData.target or not espData.target.Parent then return false end
    local root = getRoot()
    if not root then return false end
    
    local targetPart = espData.target:IsA("Model") and (espData.target:FindFirstChild("PrimaryPart") or espData.target:FindFirstChild("HumanoidRootPart") or espData.target:FindFirstChildWhichIsA("BasePart")) or espData.target
    if not targetPart then return false end
    
    local distance = (root.Position - targetPart.Position).Magnitude
    espData.dist.Text = string.format("[%.0fm]", distance)
    
    return true
end

local function clearESP(folderName)
    for target, data in pairs(espObjects) do
        if data.folder == folderName then
            if data.container then data.container:Destroy() end
            espObjects[target] = nil
        end
    end
end

local function cleanupAllESP()
    for target, data in pairs(espObjects) do
        if data.container then data.container:Destroy() end
    end
    espObjects = {}
end

-- // PLAYER FEATURES

-- Infinite Stamina
local function startStam()
    local function setup(c)
        c:SetAttribute("Running", true)
        c:SetAttribute("Stamina", math.huge)
    end
    if player.Character then setup(player.Character) end
    player.CharacterAdded:Connect(setup)
    
    addConn("Stam", RunService.Heartbeat:Connect(function()
        local c = player.Character
        if c then
            c:SetAttribute("Stamina", math.huge)
            c:SetAttribute("Running", true)
        end
    end))
end

-- Always Run (FIXED - uses attribute like reference)
local prevWalkSpeed = 12
local function startRun()
    local c = getChar()
    prevWalkSpeed = c:GetAttribute("WalkSpeed") or 12
    addConn("Run", RunService.Heartbeat:Connect(function()
        local char = getChar()
        local runSpeed = char:GetAttribute("RunSpeed")
        local newSpeed = (runSpeed and runSpeed ~= 0) and runSpeed or prevWalkSpeed
        char:SetAttribute("WalkSpeed", newSpeed)
    end))
end
local function stopRun()
    remConn("Run")
    local c = player.Character
    if c then c:SetAttribute("WalkSpeed", prevWalkSpeed) end
end

-- Enable Jump
local prevJumpHeight = 7.2
local function startJump()
    local h = getHum()
    if h then prevJumpHeight = h.JumpHeight end
    addConn("Jump", RunService.Heartbeat:Connect(function()
        local h = getHum()
        if h then h.JumpHeight = 5 end
    end))
end
local function stopJump()
    remConn("Jump")
    local h = getHum()
    if h then h.JumpHeight = prevJumpHeight end
end

-- Instant Prompts
local function startPrompt()
    addConn("Prompt", RunService.Heartbeat:Connect(function()
        for _, v in ipairs(Workspace:GetDescendants()) do
            if v:IsA("ProximityPrompt") then
                if not v:GetAttribute("OrigHold") then
                    v:SetAttribute("OrigHold", v.HoldDuration)
                end
                v.HoldDuration = 0.1
            end
        end
    end))
end
local function stopPrompt()
    remConn("Prompt")
    for _, v in ipairs(Workspace:GetDescendants()) do
        if v:IsA("ProximityPrompt") then
            v.HoldDuration = v:GetAttribute("OrigHold") or 1
        end
    end
end

-- // ESP FEATURES (Custom Highlight-based)

-- Survivor ESP
local function startSurvESP()
    addConn("SurvESP", RunService.RenderStepped:Connect(function()
        for _, char in ipairs(Workspace.PLAYERS.ALIVE:GetChildren()) do
            if char ~= getChar() and not espObjects[char] then
                local esp = createESP(char, Color3.fromRGB(0, 255, 0), char.Name or "Survivor")
                if esp then
                    esp.folder = "Survivor"
                    espObjects[char] = esp
                end
            end
        end
        for char, data in pairs(espObjects) do
            if data.folder == "Survivor" then
                if not char.Parent then
                    if data.container then data.container:Destroy() end
                    espObjects[char] = nil
                else
                    updateESP(data)
                end
            end
        end
    end))
end
local function stopSurvESP()
    remConn("SurvESP")
    clearESP("Survivor")
end

-- Killer ESP
local function startKillESP()
    addConn("KillESP", RunService.RenderStepped:Connect(function()
        for _, char in ipairs(Workspace.PLAYERS.KILLER:GetChildren()) do
            if char ~= getChar() and not espObjects[char] then
                local esp = createESP(char, Color3.fromRGB(255, 0, 0), char.Name or "Killer")
                if esp then
                    esp.folder = "Killer"
                    espObjects[char] = esp
                end
            end
        end
        for char, data in pairs(espObjects) do
            if data.folder == "Killer" then
                if not char.Parent then
                    if data.container then data.container:Destroy() end
                    espObjects[char] = nil
                else
                    updateESP(data)
                end
            end
        end
    end))
end
local function stopKillESP()
    remConn("KillESP")
    clearESP("Killer")
end

-- Generator ESP
local function startGenESP()
    addConn("GenESP", RunService.Heartbeat:Connect(function()
        if not Workspace.MAPS:FindFirstChild("GAME MAP") then return end
        local genFolder = getTasks().Generators
        for _, generator in ipairs(genFolder:GetChildren()) do
            if generator:GetAttribute("Progress") < 100 and not espObjects[generator] then
                local primary = generator:FindFirstChild("PrimaryPart") or generator:FindFirstChild("RootPart")
                if primary then
                    local esp = createESP(generator, Color3.fromRGB(0, 100, 255), "Generator")
                    if esp then
                        esp.folder = "Generator"
                        espObjects[generator] = esp
                    end
                end
            end
        end
        for generator, data in pairs(espObjects) do
            if data.folder == "Generator" then
                if not generator.Parent or (generator:GetAttribute("Progress") or 0) >= 100 then
                    if data.container then data.container:Destroy() end
                    espObjects[generator] = nil
                else
                    data.text.Text = string.format("Gen [%.0f%%]", generator:GetAttribute("Progress") or 0)
                    updateESP(data)
                end
            end
        end
    end))
end
local function stopGenESP()
    remConn("GenESP")
    clearESP("Generator")
end

-- Battery ESP
local function startBatESP()
    addConn("BatESP", RunService.Heartbeat:Connect(function()
        for _, v in ipairs(Workspace.IGNORE:GetChildren()) do
            if v.Name == "Battery" and not espObjects[v] then
                local esp = createESP(v, Color3.fromRGB(255, 165, 0), "Battery")
                if esp then
                    esp.folder = "Battery"
                    espObjects[v] = esp
                end
            end
        end
        for battery, data in pairs(espObjects) do
            if data.folder == "Battery" then
                if not battery.Parent then
                    if data.container then data.container:Destroy() end
                    espObjects[battery] = nil
                else
                    updateESP(data)
                end
            end
        end
    end))
end
local function stopBatESP()
    remConn("BatESP")
    clearESP("Battery")
end

-- Fusebox ESP
local function startFuseESP()
    addConn("FuseESP", RunService.Heartbeat:Connect(function()
        if not Workspace.MAPS:FindFirstChild("GAME MAP") then return end
        if not getTasks().FuseBoxes then return end
        local fuseFolder = getTasks().FuseBoxes
        for _, fusebox in ipairs(fuseFolder:GetChildren()) do
            if not fusebox:GetAttribute("Inserted") and not espObjects[fusebox] then
                local primary = fusebox:FindFirstChild("PrimaryPart") or fusebox:FindFirstChildWhichIsA("BasePart")
                if primary then
                    local esp = createESP(fusebox, Color3.fromRGB(255, 255, 0), "Fusebox")
                    if esp then
                        esp.folder = "Fusebox"
                        espObjects[fusebox] = esp
                    end
                end
            end
        end
        for fusebox, data in pairs(espObjects) do
            if data.folder == "Fusebox" then
                if not fusebox.Parent or fusebox:GetAttribute("Inserted") then
                    if data.container then data.container:Destroy() end
                    espObjects[fusebox] = nil
                else
                    updateESP(data)
                end
            end
        end
    end))
end
local function stopFuseESP()
    remConn("FuseESP")
    clearESP("Fusebox")
end

-- Trap ESP
local function startTrapESP()
    addConn("TrapESP", RunService.Heartbeat:Connect(function()
        for _, v in ipairs(Workspace.IGNORE:GetChildren()) do
            if v.Name == "Trap" and not espObjects[v] then
                local primary = v:FindFirstChild("PrimaryPart") or v:FindFirstChildWhichIsA("BasePart")
                if primary then
                    local esp = createESP(v, Color3.fromRGB(128, 0, 128), "Trap")
                    if esp then
                        esp.folder = "Trap"
                        espObjects[v] = esp
                    end
                end
            end
        end
        for trap, data in pairs(espObjects) do
            if data.folder == "Trap" then
                if not trap.Parent then
                    if data.container then data.container:Destroy() end
                    espObjects[trap] = nil
                else
                    updateESP(data)
                end
            end
        end
    end))
end
local function stopTrapESP()
    remConn("TrapESP")
    clearESP("Trap")
end

-- // SURVIVOR FEATURES

-- Auto Generator
local function startAutoGen()
    addConn("AutoGen", RunService.Heartbeat:Connect(function()
        local genUi = playerGui:FindFirstChild("Gen")
        if not genUi then return end
        local main = genUi:FindFirstChild("GeneratorMain")
        local event = main and main:FindFirstChild("Event")
        if event then
            event:FireServer({Wires = true, Switches = true, Lever = true})
        end
    end))
end
local function stopAutoGen()
    remConn("AutoGen")
end

-- No Barriers
local function startNoBar()
    addConn("NoBar", RunService.Heartbeat:Connect(function()
        for _, v in ipairs(Workspace.IGNORE:GetChildren()) do
            if v.Name == "BARRIER" or v.Name == "BOUNDARY" then
                v.CanCollide = false
            end
        end
    end))
end
local function stopNoBar()
    remConn("NoBar")
    for _, v in ipairs(Workspace.IGNORE:GetChildren()) do
        if v.Name == "BARRIER" or v.Name == "BOUNDARY" then
            v.CanCollide = true
        end
    end
end

-- Complete All Generators
local doingGens = false

local function doAllGens()
    if doingGens then
        WindUI:Notify({Title = "Complete All", Content = "Already running!", Duration = 2})
        return
    end
    
    doingGens = true
    task.spawn(function()
        autoGenToggle:Set(true)
        
        local genFolder = getTasks().Generators
        for _, generator in ipairs(genFolder:GetChildren()) do
            if generator:GetAttribute("Progress") < 100 then
                safeTp(CFrame.new(generator.PrimaryPart.Position + Vector3.new(0, 2, 0)))
                
                local points = {
                    generator.RootPart.Point1.ProximityPrompt,
                    generator.RootPart.Point2.ProximityPrompt,
                    generator.RootPart.Point3.ProximityPrompt
                }
                
                repeat
                    local foundPrompt = nil
                    for _, prompt in ipairs(points) do
                        if prompt and prompt.Enabled then
                            foundPrompt = prompt
                            break
                        end
                    end
                    
                    if foundPrompt then
                        fireproximityprompt(foundPrompt)
                        task.wait(1)
                    else
                        task.wait(0.2)
                    end
                until generator:GetAttribute("Progress") >= 100
            end
        end
        
        doingGens = false
        WindUI:Notify({Title = "Complete All", Content = "All generators done!", Duration = 3})
    end)
end

-- Auto Escape
local safePos = Workspace.Lobby["Player Position"].CFrame

local function escapeMap()
    if not Workspace.GAME.CAN_ESCAPE.Value then return end
    
    local escapes = {}
    local mapEscapes = Workspace.MAPS["GAME MAP"].Escapes:GetChildren()
    
    if #mapEscapes > 0 then
        escapes = mapEscapes
    else
        for _, v in ipairs(Workspace.IGNORE:GetChildren()) do
            if v.Name == "EscapePoint" then
                table.insert(escapes, v)
            end
        end
    end
    
    for _, v in ipairs(escapes) do
        if v:GetAttribute("Enabled") then
            safeTp(v.CFrame, true)
        end
    end
end

local function startAutoEscape()
    addConn("AutoEscape", RunService.Heartbeat:Connect(function()
        if getTeam() == "Survivor" then
            escapeMap()
        end
    end))
end
local function stopAutoEscape()
    remConn("AutoEscape")
end

-- Auto Farm
local farming = false
local prevRole = nil

local function toggleKiller(enabled)
    local remote = playerGui:WaitForChild("UI"):WaitForChild("Main"):WaitForChild("RemoteEvent")
    remote:FireServer("SettingChange", "DisableKiller", not enabled)
end

local function startFarm()
    if farming then return end
    farming = true
    autoEscapeToggle:Set(true)
    toggleKiller(false)
    
    addConn("Farm", RunService.Heartbeat:Connect(function()
        local role = getTeam()
        if role ~= prevRole then
            prevRole = role
            if role == "Survivor" then
                task.spawn(function()
                    task.wait(2)
                    doAllGens()
                    safeTp(safePos, true)
                end)
            end
        end
        if #Players:GetChildren() <= 3 then
            serverHop()
        end
    end))
end
local function stopFarm()
    farming = false
    prevRole = nil
    toggleKiller(true)
    remConn("Farm")
end

-- // UI Factory
local function notify(t, c)
    WindUI:Notify({Title = t, Content = c, Duration = 2})
end

local function makeToggle(tab, cfg)
    return tab:Toggle({
        Title = cfg.title,
        Desc = cfg.desc,
        Value = cfg.val or false,
        Callback = function(s)
            if s then
                cfg.on()
                notify(cfg.title, "Enabled.")
            else
                cfg.off()
                notify(cfg.title, "Disabled.")
            end
        end,
    })
end

-- // TABS

-- Discord Tab
local DiscordTab = Window:Tab({Title = "Discord", Icon = "badge-check"})

DiscordTab:Paragraph({
    Title = "ZeroByte Discord Server",
    Desc = "Join our server to be informed when an update is released",
    Thumbnail = "rbxassetid://118984094934710",
    ThumbnailSize = 100,
})

DiscordTab:Button({
    Title = "Click to Copy",
    Callback = function()
        setclipboard("https://discord.gg/eGXukxuF84")
        WindUI:Notify({Title = "Copied!", Content = "Discord link copied to clipboard.", Duration = 3})
    end,
})

-- Player Tab
local PlayerTab = Window:Tab({Title = "Player", Icon = "user-round"})

makeToggle(PlayerTab, {title = "Infinite Stamina", on = startStam, off = function() remConn("Stam") end})
makeToggle(PlayerTab, {title = "Always Run", on = startRun, off = stopRun})
makeToggle(PlayerTab, {title = "Enable Jumping", on = startJump, off = stopJump})
makeToggle(PlayerTab, {title = "Instant Prompts", desc = "Allows instant ProximityPrompt triggers.", on = startPrompt, off = stopPrompt})
makeToggle(PlayerTab, {title = "Fullbright", desc = "Mildly lightens dark spots for better visibility.", on = startFB, off = stopFB})

-- ESP Tab
local ESPTab = Window:Tab({Title = "ESP", Icon = "glasses"})

makeToggle(ESPTab, {title = "Survivor ESP", on = startSurvESP, off = stopSurvESP})
makeToggle(ESPTab, {title = "Killer ESP", on = startKillESP, off = stopKillESP})
makeToggle(ESPTab, {title = "Generator ESP", on = startGenESP, off = stopGenESP})
makeToggle(ESPTab, {title = "Battery ESP", on = startBatESP, off = stopBatESP})
makeToggle(ESPTab, {title = "Fusebox ESP", on = startFuseESP, off = stopFuseESP})
makeToggle(ESPTab, {title = "Trap ESP", on = startTrapESP, off = stopTrapESP})

-- Survivor Tab
local SurvivorTab = Window:Tab({Title = "Survivor", Icon = "zap"})

autoGenToggle = makeToggle(SurvivorTab, {
    title = "Auto Generator",
    desc = "Instantly complete generator upon opening puzzle.",
    on = startAutoGen, off = stopAutoGen,
})

makeToggle(SurvivorTab, {
    title = "No Barriers",
    desc = "Walk through any designated barrier.",
    on = startNoBar, off = stopNoBar,
})

autoEscapeToggle = makeToggle(SurvivorTab, {
    title = "Auto Escape",
    desc = "Automatically escapes once exits are open.",
    on = startAutoEscape, off = stopAutoEscape,
})

autoFarmToggle = makeToggle(SurvivorTab, {
    title = "Auto Farm",
    desc = "AFK-able, does all generators when survivor, teleports to safe location, then escapes.",
    on = startFarm, off = stopFarm,
})

SurvivorTab:Button({
    Title = "Complete All Generators",
    Desc = "Auto-teleports to and completes all generators.",
    Icon = "zap",
    Color = Color3.fromHex("#10C550"),
    Callback = doAllGens,
})

-- Teleport Tab
local TeleportTab = Window:Tab({Title = "Teleport", Icon = "map"})

TeleportTab:Button({
    Title = "Lobby",
    Callback = function()
        safeTp(Workspace.Lobby["Player Position"].CFrame + Vector3.new(0, 3, 0))
    end,
})

TeleportTab:Button({
    Title = "Map",
    Callback = function()
        local gens = getTasks().Generators
        if #gens > 0 then
            local ran = gens[math.random(1, #gens)]
            safeTp(ran.PrimaryPart.CFrame + Vector3.new(0, 3, 0))
        end
    end,
})

TeleportTab:Button({
    Title = "Escape",
    Desc = "Only works when exits are open.",
    Callback = escapeMap,
})

-- Player Dropdown Teleport
local playerList = {}
for _, plr in ipairs(Players:GetPlayers()) do
    if plr ~= player then table.insert(playerList, plr.Name) end
end

local tpDropdown = TeleportTab:Dropdown({
    Title = "Teleport to Player",
    Values = playerList,
    Callback = function(selected)
        local target = Players:FindFirstChild(selected)
        if target and target.Character and target.Character:FindFirstChild("HumanoidRootPart") then
            safeTp(target.Character.HumanoidRootPart.CFrame + Vector3.new(0, 3, 0))
        end
    end,
})

Players.PlayerAdded:Connect(function(plr)
    if plr ~= player then
        table.insert(playerList, plr.Name)
        tpDropdown:Refresh(playerList)
    end
end)

Players.PlayerRemoving:Connect(function(plr)
    for i, name in ipairs(playerList) do
        if name == plr.Name then
            table.remove(playerList, i)
            break
        end
    end
    tpDropdown:Refresh(playerList)
end)

-- // Cleanup
game:GetService("CoreGui").ChildRemoved:Connect(function(c)
    if c.Name == "WindUI" then
        cleanConns()
        cleanupAllESP()
    end
end)