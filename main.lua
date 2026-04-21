local Rayfield = loadstring(game:HttpGet('https://raw.githubusercontent.com/shlexware/Rayfield/main/source'))()
local Window = Rayfield:CreateWindow({
    Name = "HD Hub | V8 Edition",
    LoadingTitle = "HD Hub",
    LoadingSubtitle = "Optimized for Android",
    Configuration = "HDHubV8"
})

Rayfield:Notify({
    Title = "HD Hub",
    Content = "Script loaded successfully",
    Duration = 3,
    Image = 0
})

local Tabs = {
    Main = Window:CreateTab("Main", 4483362458),
    Builder = Window:CreateTab("Builder", 4483362458),
    ListBlocks = Window:CreateTab("List Blocks", 4483362458),
    Utilities = Window:CreateTab("Utilities", 4483362458)
}

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")
local Player = Players.LocalPlayer
local Character = Player.Character or Player.CharacterAdded:Wait()
local Humanoid = Character:WaitForChild("Humanoid")
local HRP = Character:WaitForChild("HumanoidRootPart")
local Camera = Workspace.CurrentCamera

local FolderPath = "workspace/"
local SelectedFiles = {}
local PreviewModel = nil
local AbortLoading = false
local DupeOffset = Vector3.new(0,0,0)
local Remote = game.ReplicatedStorage:WaitForChild("PlaceStructure")

local function PlaceBlock(id, x, y, z, rot)
    pcall(function()
        Remote:FireServer(id, Vector3.new(x, y, z), tonumber(rot) or 0)
    end)
end

local function CreatePreviewBlock(id, x, y, z, rot)
    pcall(function()
        local part = Instance.new("Part")
        part.Size = Vector3.new(1,1,1)
        part.Position = Vector3.new(x, y, z)
        part.CFrame = part.CFrame * CFrame.Angles(0, math.rad(rot or 0), 0)
        part.Transparency = 0.5
        part.CanCollide = false
        part.Anchored = true
        part.Color = Color3.new(0,1,0)
        part.Material = Enum.Material.Neon
        part.Parent = PreviewModel
    end)
end

local function LoadBuild(path, isPreview)
    if not isfile(path) then return end
    local content = readfile(path)
    local lines = string.split(content, "\n")
    local total = #lines
    for i, line in pairs(lines) do
        if AbortLoading then break end
        if line ~= "" and string.find(line, ",") then
            local data = string.split(line, ",")
            local id = data[1]
            local x = tonumber(data[2]) + DupeOffset.X
            local y = tonumber(data[3]) + DupeOffset.Y
            local z = tonumber(data[4]) + DupeOffset.Z
            local rot = tonumber(data[5]) or 0
            if isPreview then
                CreatePreviewBlock(id, x, y, z, rot)
            else
                PlaceBlock(id, x, y, z, rot)
            end
            ProgressLabel.Text = "Progress: "..math.floor((i/total)*100).."%"
            task.wait(0.001)
        end
    end
end

local BuildDropdown = Tabs.Builder:CreateDropdown({
    Name = "Select Builds",
    Options = {},
    Callback = function(Option)
        if not table.find(SelectedFiles, Option) then
            table.insert(SelectedFiles, Option)
        else
            table.remove(SelectedFiles, table.find(SelectedFiles, Option))
        end
    end
})

local function RefreshList()
    local files = listfiles(FolderPath)
    local names = {}
    for _, v in pairs(files) do
        if string.find(string.lower(v), ".build") or string.find(string.lower(v), ".txt") then
            table.insert(names, string.match(v, "[^/]+$"))
        end
    end
    BuildDropdown:Refresh(names)
end
RefreshList()

local ProgressLabel = Tabs.Builder:CreateLabel({
    Text = "Progress: 0%",
})

Tabs.Builder:CreateButton({
    Name = "PREVIEW",
    Callback = function()
        if PreviewModel then PreviewModel:Destroy() end
        PreviewModel = Instance.new("Model")
        PreviewModel.Name = "PreviewGhost"
        PreviewModel.Parent = Workspace
        for _, filename in pairs(SelectedFiles) do
            LoadBuild(FolderPath .. filename, true)
        end
    end
})

Tabs.Builder:CreateButton({
    Name = "ABORT",
    Callback = function()
        AbortLoading = true
    end
})

Tabs.Builder:CreateToggle({
    Name = "DUPER MODE",
    CurrentState = false,
    Callback = function(state)
        if state then
            DupeOffset = Vector3.new(math.random(5,15), 0, math.random(5,15))
        else
            DupeOffset = Vector3.new(0,0,0)
        end
    end
})

Tabs.Builder:CreateButton({
    Name = "LOAD SELECTED",
    Callback = function()
        AbortLoading = false
        task.spawn(function()
            for _, filename in pairs(SelectedFiles) do
                LoadBuild(FolderPath .. filename, false)
                DupeOffset += Vector3.new(10,0,10)
            end
            ProgressLabel.Text = "Build Complete!"
        end)
    end
})

local CylinderInput = Tabs.Builder:CreateInput({
    Name = "Cylinder (RadiusXHeight)",
    PlaceholderText = "Example: 5x10",
    RemoveTextAfterFocusLost = true,
})

Tabs.Builder:CreateButton({
    Name = "GENERATE CYLINDER",
    Callback = function()
        local txt = CylinderInput:GetText()
        local r, h = string.match(txt, "(%d+)x(%d+)")
        r = tonumber(r) or 5
        h = tonumber(h) or 5
        local origin = HRP.Position
        for y = 0, h do
            for x = -r, r do
                for z = -r, r do
                    if x*x + z*z <= r*r then
                        PlaceBlock("wood_block", origin.X+x, origin.Y+y, origin.Z+z, 0)
                    end
                end
            end
        end
    end
})

-- LIST BLOCKS SYSTEM
local RequiredBlocks = {}
local MissingBlocks = {}

local function GetRequiredBlocks()
    RequiredBlocks = {}
    for _, filename in pairs(SelectedFiles) do
        local path = FolderPath .. filename
        if isfile(path) then
            local content = readfile(path)
            local lines = string.split(content, "\n")
            for _, line in pairs(lines) do
                if line ~= "" and string.find(line, ",") then
                    local data = string.split(line, ",")
                    local id = data[1]
                    RequiredBlocks[id] = (RequiredBlocks[id] or 0) + 1
                end
            end
        end
    end
end

local function CheckInventory()
    MissingBlocks = {}
    GetRequiredBlocks()
    for id, amount in pairs(RequiredBlocks) do
        local found = false
        for _, item in pairs(Player.Backpack:GetChildren()) do
            if item.Name == id then
                found = true
                break
            end
        end
        if not found then
            table.insert(MissingBlocks, id)
        end
    end
end

Tabs.ListBlocks:CreateButton({
    Name = "CHECK MISSING BLOCKS",
    Callback = function()
        CheckInventory()
        local msg = ""
        if #MissingBlocks > 0 then
            msg = "Missing: " .. table.concat(MissingBlocks, ", ")
        else
            msg = "You have all blocks!"
        end
        Rayfield:Notify({
            Title = "Inventory Check:",
            Content = msg,
            Duration = 5
        })
    end
})

Tabs.ListBlocks:CreateButton({
    Name = "BUY MISSING ITEMS",
    Callback = function()
        CheckInventory()
        for _, id in pairs(MissingBlocks) do
            pcall(function()
                game.ReplicatedStorage:WaitForChild("BuyBlock"):FireServer(id)
            end)
        end
        Rayfield:Notify({Title="System", Content="Trying to buy missing items", Duration=3})
    end
})

-- MAIN TAB
local FlySpeed = 50
local FlyEnabled = false
Tabs.Main:CreateSlider({
    Name = "Fly Speed",
    Range = {10, 200},
    Current = FlySpeed,
    Callback = function(Value)
        FlySpeed = Value
    end
})

Tabs.Main:CreateToggle({
    Name = "FLY V8",
    CurrentState = false,
    Callback = function(state)
        FlyEnabled = state
        Humanoid.PlatformStand = state
    end
})

RunService.RenderStepped:Connect(function()
    if FlyEnabled and Humanoid then
        local move = Humanoid.MoveDirection
        local height = Vector3.new(0,0,0)
        if UserInputService:IsKeyDown(Enum.KeyCode.Space) then height = Vector3.new(0,1,0) end
        if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then height = Vector3.new(0,-1,0) end
        HRP.Velocity = (move * FlySpeed) + (height * FlySpeed)
    end
end)

Tabs.Main:CreateButton({
    Name = "AUTO FARM AFK",
    Callback = function()
        task.spawn(function()
            for i = 1, 10 do
                local stage = Workspace:FindFirstChild("BoatStages") and Workspace.BoatStages:FindFirstChild("Stage"..i)
                if stage then
                    local part = stage:FindFirstChild("DarknessPart") or stage.PrimaryPart
                    if part then firetouchinterest(HRP, part, 0) end
                end
                task.wait(1.0)
            end
            local chest = Workspace:FindFirstChild("FinalChest")
            if chest then HRP.CFrame = chest.CFrame end
        end)
    end
})

local Teams = {"Red","Blue","Green","Yellow"}
Tabs.Main:CreateDropdown({
    Name = "Teleport To Team",
    Options = Teams,
    Callback = function(team)
        if team == "Red" then HRP.CFrame = CFrame.new(-250,50,0) end
        if team == "Blue" then HRP.CFrame = CFrame.new(250,50,0) end
        if team == "Green" then HRP.CFrame = CFrame.new(0,50,-250) end
    end
})

-- UTILITIES TAB
Tabs.Utilities:CreateToggle({
    Name = "NOCLIP",
    CurrentState = false,
    Callback = function(state)
        RunService.Heartbeat:Connect(function()
            if state and Humanoid then
                for _,p in pairs(Character:GetChildren()) do
                    if p:IsA("BasePart") then p.CanCollide = false end
                end
            end
        end)
    end
})

Tabs.Utilities:CreateToggle({
    Name = "FREECAM",
    CurrentState = false,
    Callback = function(state)
        if state then
            Camera.CameraType = Enum.CameraType.Scriptable
        else
            Camera.CameraType = Enum.CameraType.Custom
        end
    end
})

Tabs.Utilities:CreateToggle({
    Name = "TP TOOL",
    CurrentState = false,
    Callback = function(state)
        UserInputService.InputBegan:Connect(function(input)
            if state and input.UserInputType == Enum.UserInputType.MouseButton1 then
                local ray = Ray.new(Camera.CFrame.Position, Camera.CFrame.LookVector * 1000)
                local hit, pos = workspace:FindPartOnRay(ray, Character)
                HRP.CFrame = CFrame.new(pos + Vector3.new(0,3,0))
            end
        end)
    end
})

Tabs.Utilities:CreateSlider({Name = "Speed", Range={16,100}, Current=16, Callback=function(v) Humanoid.WalkSpeed = v end})
Tabs.Utilities:CreateSlider({Name = "Jump Power", Range={50,200}, Current=50, Callback=function(v) Humanoid.JumpPower = v end})
Tabs.Utilities:CreateToggle({Name = "Water Godmode", CurrentState = false})
Tabs.Utilities:CreateToggle({Name = "Infinite Oxygen", CurrentState = false})
Tabs.Utilities:CreateButton({Name = "DELETE WATER", Callback = function() for _,v in pairs(Workspace:GetChildren()) do if v.Name:lower():find("water") then v:Destroy() end end end})
