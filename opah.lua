-- PEGASUS HUB - OWN REX
-- PEGASUS HUB ON TOP
-- PEGASUS HUB
-- JOIN DISCORD





local RexxzyLib = loadstring(game:HttpGet(
    "https://raw.githubusercontent.com/rexxmbutt-lang/Library-script/refs/heads/main/library.luau"
))()

assert(
    type(RexxzyLib) == "table" and RexxzyLib.Library,
    "Pegasus Hub Library failed to load"
)

local Library = RexxzyLib.Library

pcall(function()
    Library:SetLucideFallback(true)
end)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer

local DuitRequest = ReplicatedStorage
    :WaitForChild("DuitShared")
    :WaitForChild("DuitRequest")

if getgenv().VeloriaHub then
    local old = getgenv().VeloriaHub

    old.Alive = false
    old.AutoFarm = false
    old.AutoRole = false
    old.AutoSecret = false

    if old.Connections then
        for _, connection in pairs(old.Connections) do
            pcall(function()
                connection:Disconnect()
            end)
        end
    end

    if old.Tasks then
        for _, thread in pairs(old.Tasks) do
            pcall(task.cancel, thread)
        end
    end

    if old.ESPObjects then
        for _, bucket in pairs(old.ESPObjects) do
            for _, object in pairs(bucket) do
                pcall(function()
                    object:Destroy()
                end)
            end
        end
    end
end

local H = {
    Alive = true,

    AutoFarm    = false,
    AutoRole    = false,
    AutoSecret  = false,
    SecretPhase = 0,

    TargetRole = nil,

    VoidOpah     = false,
    VoidY        = -500,
    ShowDistance = true,
    InfStamina   = false,

    ESPEnabled = {
        Opah    = false,
        Players = false,
        Keys    = false,
        KeyName = false,
        Lamp    = false,
        Chest   = false,
        Note    = false,
    },

    ESPObjects = {
        Opah    = {},
        Players = {},
        Keys    = {},
        KeyName = {},
        Lamp    = {},
        Chest   = {},
        Note    = {},
    },

    Connections = {},
    Tasks       = {},
}

getgenv().VeloriaHub = H

local safezonePos = Vector3.new(
    301.94,
    9.59,
    -210.44
)

local rolePosition = Vector3.new(-16, 4, 59)

local ROLE_ROLL_DELAY = 0.6

local DAILY_RETRY_DELAY = 3

local currentCutsceneType = "Bus"

local function notify(title, message, ntype)
    pcall(function()
        Library:Notify({
            Title = tostring(title),
            Content = tostring(message),
            Type = ntype or "info",
            Delay = 4,
        })
    end)

    print(
        "[Pegasus Hub] ["
        .. tostring(title)
        .. "] "
        .. tostring(message)
    )
end

local function getCharacter()
    return player.Character
end

local function getRoot()
    local character = getCharacter()
    return character and character:FindFirstChild("HumanoidRootPart")
end

local function getObjectPosition(object)
    if not object then
        return nil
    end

    if object:IsA("BasePart") then
        return object.Position
    end

    if object:IsA("Model") then
        return object:GetPivot().Position
    end

    return nil
end

local function teleportToPosition(pos, offsetY)
    offsetY = offsetY or 3
    local character = getCharacter()
    local rootPart = character and character:FindFirstChild("HumanoidRootPart")

    if not rootPart then
        notify("Teleport", "Character / HumanoidRootPart tidak ditemukan.", "error")
        return false
    end

    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if humanoid and humanoid.Health <= 0 then
        notify("Teleport", "Karakter sedang mati.", "warning")
        return false
    end

    rootPart.Velocity = Vector3.zero
    rootPart.RotVelocity = Vector3.zero
    character:PivotTo(CFrame.new(pos + Vector3.new(0, offsetY, 0)))
    return true
end

local function getKeyColor(keyObj)
    local colorName = ""

    local keyColorProp = keyObj:FindFirstChild("KeyColor")

    if keyColorProp then
        colorName = tostring(keyColorProp.Value)
    elseif keyObj:GetAttribute("KeyColor") then
        colorName = tostring(keyObj:GetAttribute("KeyColor"))
    end

    return string.lower(colorName)
end

local function findSecretPrompt(root)
    for _, v in ipairs(root:GetDescendants()) do
        if v:IsA("ProximityPrompt") and v.Name == "SecretPrompt" then
            return v
        end
    end
end

local function fireSecretPrompt(prompt)
    if not prompt or not prompt:IsA("ProximityPrompt") or not prompt.Parent then
        return
    end

    local att  = prompt.Parent
    local root = att:IsA("Attachment") and att.Parent or att

    if root:IsA("BasePart") then
        local character = getCharacter()
        if character then
            character:PivotTo(CFrame.new(root.Position + Vector3.new(0, 4, 0)))
            task.wait(0.25)
        end
    end

    fireproximityprompt(prompt)
    task.wait(0.4)
end

local function secretWaitStage(n, timeout)
    local elapsed = 0
    while (workspace:GetAttribute("SecretStage") or 0) < n
        and elapsed < (timeout or 60)
        and H.Alive
        and H.AutoSecret do

        task.wait(0.5)
        elapsed += 0.5
    end

    return (workspace:GetAttribute("SecretStage") or 0) >= n
end

local function getPartScore(part)
    local c   = part.Color
    local lum = (c.R + c.G + c.B) / 3
    local vis = 1 - part.Transparency
    return lum * vis * (part.Material == Enum.Material.Neon and 20 or 1)
end

local function normalizeRole(value)
    return tostring(value or "")
        :gsub("^%s+", "")
        :gsub("%s+$", "")
        :lower()
end

local function getCurrentRole()
    local playerGui = player:FindFirstChildOfClass("PlayerGui")

    if not playerGui then
        return nil
    end

    local kelasGui = playerGui:FindFirstChild("KelasGui")
    local root = kelasGui and kelasGui:FindFirstChild("Root")
    local className = root and root:FindFirstChild("ClassName")

    if not className then
        return nil
    end

    if className:IsA("TextLabel")
        or className:IsA("TextButton")
        or className:IsA("TextBox") then

        return tostring(className.Text)
    end

    return nil
end

local function setTargetRole(value)
    local role = tostring(value or "")
    role = role:gsub("^%s+", ""):gsub("%s+$", "")

    if role == "" then
        H.TargetRole = nil
        notify("Auto Role", "Target role dikosongkan.", "warning")
        return
    end

    H.TargetRole = role

    notify(
        "Auto Role",
        "Target role: " .. role,
        "success"
    )
end

H.SetTargetRole = setTargetRole

local function isTargetRoleObtained()
    local currentRole = getCurrentRole()

    if not currentRole or not H.TargetRole then
        return false
    end

    return normalizeRole(currentRole) == normalizeRole(H.TargetRole)
end

local function getPasscode()
    local puzzleItems = workspace:FindFirstChild("PuzzleItems")

    local passcodeNote = puzzleItems
        and puzzleItems:FindFirstChild("PasscodeNote")

    if not passcodeNote then
        passcodeNote = workspace:FindFirstChild("PasscodeNote", true)
    end

    if not passcodeNote then
        return nil
    end

    local paper = passcodeNote:FindFirstChild("Paper")
    local writing = paper and paper:FindFirstChild("Writing")
    local codeObj = writing and writing:FindFirstChild("Code")

    if codeObj and (
        codeObj:IsA("TextLabel")
        or codeObj:IsA("TextBox")
    ) then
        return string.gsub(tostring(codeObj.Text), "%s+", "")
    end

    return nil
end

local dailyBusy = false

local function claimDaily()
    if dailyBusy then
        return
    end

    dailyBusy = true

    
    task.wait(DAILY_RETRY_DELAY)

    local success, result = pcall(function()
        return DuitRequest:InvokeServer("ClaimDaily")
    end)

    dailyBusy = false

    if not success then
        notify(
            "Daily Claim",
            "Request gagal: " .. tostring(result),
            "error"
        )
        return
    end

    if result == false then
        notify(
            "Daily Claim",
            "Server tidak menerima claim.",
            "warning"
        )
        return
    end

    notify(
        "Daily Claim",
        "Request terkirim. Cek reward di game.",
        "success"
    )
end

local function teleportToRoleNPC()
    local character = player.Character

    if not character then
        return false
    end

    local rootPart = character:FindFirstChild("HumanoidRootPart")

    if not rootPart then
        return false
    end

    
    local humanoid = character:FindFirstChildOfClass("Humanoid")

    if humanoid and humanoid.Health <= 0 then
        return false
    end

    
    rootPart.Velocity = Vector3.zero
    rootPart.RotVelocity = Vector3.zero

    character:PivotTo(CFrame.new(rolePosition))

    return true
end

H.RoleTeleportDone = false

H.Tasks.AutoRole = task.spawn(function()
    local lastMissingTargetWarning = 0
    local wasActive = false

    while H.Alive do
        if not H.AutoRole then
            if wasActive then
                H.RoleTeleportDone = false
                wasActive = false
            end
            task.wait(0.25)
            continue
        end

        wasActive = true

        if not H.TargetRole then
            if os.clock() - lastMissingTargetWarning >= 5 then
                notify("Auto Role", "Pilih target role dari dropdown dulu.", "warning")
                lastMissingTargetWarning = os.clock()
            end
            task.wait(0.5)
            continue
        end

        local currentRole = getCurrentRole()
        if not currentRole then
            task.wait(1)
            continue
        end

        if isTargetRoleObtained() then
            if not H.RoleTeleportDone then
                local ok = teleportToRoleNPC()
                if ok then
                    H.RoleTeleportDone = true
                    notify("Auto Role", "Target obtained: " .. currentRole .. ". Teleport ke NPC.", "success")
                else
                    notify("Auto Role", "Target obtained: " .. currentRole .. ". Teleport gagal.", "warning")
                end
            end
            H.AutoRole = false
            wasActive = false
            continue
        end

        local character = player.Character
        local rootPart = character and character:FindFirstChild("HumanoidRootPart")

        if not rootPart then
            task.wait(1)
            continue
        end

        local humanoid = character:FindFirstChildOfClass("Humanoid")
        if not humanoid or humanoid.Health <= 0 then
            task.wait(1)
            continue
        end

        rootPart.Velocity = Vector3.zero
        rootPart.RotVelocity = Vector3.zero
        character:PivotTo(CFrame.new(rolePosition))

        task.wait(0.3)

        local success, result = pcall(function()
            return DuitRequest:InvokeServer("Roll", "normal")
        end)

        if not success then
            notify("Auto Role", "Roll gagal: " .. tostring(result), "error")
            task.wait(2)
            continue
        end

        local deadline = os.clock() + 2

        repeat
            task.wait(0.15)
            if not H.Alive or not H.AutoRole then break end

            currentRole = getCurrentRole()

            if isTargetRoleObtained() then
                if not H.RoleTeleportDone then
                    local ok = teleportToRoleNPC()
                    if ok then
                        H.RoleTeleportDone = true
                        notify("Auto Role", "Target obtained: " .. tostring(currentRole) .. ". Teleport ke NPC.", "success")
                    else
                        notify("Auto Role", "Target obtained: " .. tostring(currentRole) .. ". Teleport gagal.", "warning")
                    end
                end
                H.AutoRole = false
                wasActive = false
                break
            end
        until os.clock() >= deadline

        task.wait(ROLE_ROLL_DELAY)
    end
end)

H.Tasks.AutoSecret = task.spawn(function()
    while H.Alive do
        task.wait(0.5)

        if not H.AutoSecret then
            continue
        end
        
                
        notify("Auto Secret", "Nunggu door knock...", "info")

        local knockDone = false
        local knockDeadline = tick() + 60

        while not knockDone and tick() < knockDeadline and H.AutoSecret and H.Alive do
            local knockPrompt

            pcall(function()
                knockPrompt = workspace
                    .Cutscenes
                    .Markers
                    .DoorKnock
                    .KnockPrompt
                    .KnockPrompt
            end)

            if knockPrompt and knockPrompt:IsA("ProximityPrompt") then
                local character = getCharacter()
                local rootPart  = character and character:FindFirstChild("HumanoidRootPart")

                if rootPart then
                    local targetPosition = safezonePos

                    pcall(function()
                        local knockPart = knockPrompt.Parent
                        local position  = getObjectPosition(knockPart)
                        if position then targetPosition = position end
                    end)

                    rootPart.Velocity    = Vector3.zero

                    character:PivotTo(
                        CFrame.new(targetPosition + Vector3.new(0, 2, 0))
                    )

                    task.wait(0.25)
                    fireproximityprompt(knockPrompt)
                    currentCutsceneType = "Reveal"
                    knockDone = true
                end
            end

            if not knockDone then task.wait(0.5) end
        end

        if not knockDone then
            notify("Auto Secret", "Door knock timeout. Coba lagi.", "error")
            H.AutoSecret = false
            continue
        end

        task.wait(1.5)

        H.SecretPhase = 0

        local SE = workspace:FindFirstChild("SecretEnding")
        if not SE then
            notify("Auto Secret", "SecretEnding tidak ditemukan. Tunggu round.", "warning")
            task.wait(5)
            continue
        end

        local shared = ReplicatedStorage:FindFirstChild("SecretShared")
        local cfg    = shared and pcall(function() return require(shared:FindFirstChild("SecretConfig")) end)

        
        local cfgOk, cfgData = pcall(function()
            return require(
                ReplicatedStorage
                    :WaitForChild("SecretShared")
                    :WaitForChild("SecretConfig")
            )
        end)

        if not cfgOk then
            notify("Auto Secret", "SecretConfig gagal load.", "error")
            task.wait(5)
            continue
        end

        cfg = cfgData

        
        
        

        H.SecretPhase = 0
        notify("Auto Secret", "Phase 0 — Key + Photo", "info")

        for i = 1, 10 do
            if not H.AutoSecret or not H.Alive then break end

            local key = SE:FindFirstChild("Key_" .. i)
            if not key then break end

            local p = findSecretPrompt(key)
            if p then fireSecretPrompt(p) end
        end

        local photo = SE:FindFirstChild("PhotoClue")
        if photo then
            local spot = photo:FindFirstChild("Spot")
            if spot then
                local p = findSecretPrompt(spot)
                if p then fireSecretPrompt(p) end
            end
        end

        task.wait(1)

        
        
        

        if not H.AutoSecret or not H.Alive then continue end

        if not secretWaitStage(1, 30) then
            notify("Auto Secret", "Stage 1 timeout.", "error")
            H.AutoSecret = false
            continue
        end

        H.SecretPhase = 1
        notify("Auto Secret", "Phase 1 — Lampu", "info")

        local pelitaFolder = SE:FindFirstChild("Pelita")
        if not pelitaFolder then
            notify("Auto Secret", "Folder Pelita tidak ada.", "error")
            H.AutoSecret = false
            continue
        end

        local iconToPelita = {}
        for _, pelita in ipairs(pelitaFolder:GetChildren()) do
            for _, v in ipairs(pelita:GetDescendants()) do
                if v:IsA("TextLabel") and v.Name == "Icon" and v.Text ~= "" then
                    iconToPelita[v.Text] = pelita
                    break
                end
            end
        end

        local lampDeadline = tick() + 60
        while tick() < lampDeadline
            and H.AutoSecret
            and H.Alive
            and (workspace:GetAttribute("SecretStage") or 0) == 1 do

            local order = string.split(workspace:GetAttribute("SecretOrder") or "", " ")
            local lit   = workspace:GetAttribute("SecretLit") or 0

            if lit >= #order then break end

            local nextIcon = order[lit + 1]
            if not nextIcon or nextIcon == "" then
                task.wait(0.5)
                continue
            end

            local pelita = iconToPelita[nextIcon]
            if not pelita then
                task.wait(1)
                continue
            end

            local p = findSecretPrompt(pelita)
            if p then
                fireSecretPrompt(p)
                task.wait(0.8)
            end
        end

        
        
        

        if not H.AutoSecret or not H.Alive then continue end

        if not secretWaitStage(2, 30) then
            notify("Auto Secret", "Stage 2 timeout.", "error")
            H.AutoSecret = false
            continue
        end

                H.SecretPhase = 2
notify("Auto Secret", "Phase 2 — Kotak Muzik", "info")

local km = SE:FindFirstChild("KotakMuzik")
if not km then H.AutoSecret = false continue end

local keyParts = {}
for i = 1, 4 do
    local k = km:FindFirstChild("Key_" .. i)
    if not k then H.AutoSecret = false break end
    keyParts[i] = k
end
if not H.AutoSecret then continue end

local function findPromptDirect(part)
    for _, v in ipairs(part:GetDescendants()) do
        if v:IsA("ProximityPrompt") and v.Name == "SecretPrompt" then
            return v
        end
    end
end

local box = km:FindFirstChild("Box")
assert(box, "Box not found")

local baseline = {}
for i, k in pairs(keyParts) do baseline[i] = getPartScore(k) end

local chr = getCharacter()
if chr then
    chr:PivotTo(CFrame.new(box.Position + Vector3.new(0, 4, 0)))
    task.wait(0.2)
end
local boxPrompt = findPromptDirect(box)
if boxPrompt then fireproximityprompt(boxPrompt) end
task.wait(0.4)

for i, k in pairs(keyParts) do
    baseline[i] = getPartScore(k)
end

local recordedNotes = {}
local lastKey       = nil
local lastDetected  = tick()
local IDLE          = 1.2
local HARD_CAP      = tick() + 15

while tick() < HARD_CAP do
    local bestIdx   = nil
    local bestDelta = 0.03

    for i, k in pairs(keyParts) do
        local delta = getPartScore(k) - baseline[i]
        if delta > bestDelta then bestDelta = delta; bestIdx = i end
    end

    if bestIdx and bestIdx ~= lastKey then
        table.insert(recordedNotes, bestIdx)
        lastDetected = tick()
        lastKey      = bestIdx
    end

    if not bestIdx then lastKey = nil end

    if #recordedNotes > 0 and tick() - lastDetected > IDLE then break end

    task.wait(0.02)
end

assert(#recordedNotes > 0, "Melodi tidak terdeteksi")
notify("[Secret] Melodi: " .. table.concat(recordedNotes, "-"))

for _, idx in ipairs(recordedNotes) do
    local k = keyParts[idx]
    local p = findPromptDirect(k)
    if p then
        local c = getCharacter()
        if c then
            c:PivotTo(CFrame.new(k.Position + Vector3.new(0, 4, 0)))
            task.wait(0.15)
        end
        fireproximityprompt(p)
        task.wait(0.3)
    end
end

notify("[Secret] Phase 2 selesai — " .. #recordedNotes .. " note", "success")

        
        
        

        if not H.AutoSecret or not H.Alive then continue end

        if not secretWaitStage(3, 30) then
            notify("Auto Secret", "Stage 3 timeout.", "error")
            H.AutoSecret = false
            continue
        end

        H.SecretPhase = 3
        notify("Auto Secret", "Phase 3 — Ritual Circle", "info")

        local circlePos  = Vector3.new(313, 11, -226)
        local circleEnd  = tick() + 120

        while (workspace:GetAttribute("SecretStage") or 0) == 3
            and tick() < circleEnd
            and H.AutoSecret
            and H.Alive do

            local character = getCharacter()
            local hrp = character and character:FindFirstChild("HumanoidRootPart")

            if hrp and (hrp.Position - circlePos).Magnitude > 3 then
                character:PivotTo(CFrame.new(circlePos + Vector3.new(0, 4, 0)))
            end

            task.wait(0.5)
        end

        notify("Auto Secret", "Selesai!", "success")
        H.AutoSecret = false
    end
end)

local Window = Library:CreateWindow({
    Title = "Pegasus Hub",
    Description = "Malam Sama Opah",
    Icon = "Vh",
    Bubble = "hub",
    Keybind = Enum.KeyCode.RightControl,
})

pcall(function()
    Window:SetIcon("vh")
end)

local TabLobby = Window:AddTab({
    "Lobby",
    "users",
})

local TabMain = Window:AddTab({
    "Main",
    "house",
})

local TabTeleport = Window:AddTab({
    "Teleport",
    "map-pin",
})

local TabVisuals = Window:AddTab({
    "Visuals",
    "eye",
})

local SecFarm = TabMain:AddSection({
    "Automation",
    Opened = true,
})

SecFarm:AddToggle({
    "Auto Farm",
    false,
    function(value)
        H.AutoFarm = value

        notify(
            "Auto Farm",
            value and "Enabled." or "Disabled.",
            value and "success" or "info"
        )
    end,
    "BY REXX",
})

local SecSecret = TabMain:AddSection({
    "Secret Ending",
    Opened = true,
})

SecSecret:AddToggle({
    "Auto Secret",
    false,
    function(value)
        H.AutoSecret = value

        notify(
            "Auto Secret",
            value and "Enabled — mulai dari Phase 0." or "Disabled.",
            value and "success" or "info"
        )
    end,
    "BY REXX.",
})

SecSecret:AddButton({
    "Secret Phase",
    "Tampilkan phase secret yang sedang berjalan.",
    function()
        local phaseNames = {
            [0] = "Phase 0 — Key + Photo",
            [1] = "Phase 1 — Lampu",
            [2] = "Phase 2 — Kotak Muzik",
            [3] = "Phase 3 — Ritual Circle",
        }

        notify(
            "Secret Status",
            H.AutoSecret
                and (phaseNames[H.SecretPhase] or "Unknown")
                or "Auto Secret tidak aktif.",
            H.AutoSecret and "info" or "warning"
        )
    end,
    Icon = "flag",
})

local SecMisc = TabMain:AddSection({
    "Misc",
    Opened = true,
})

SecMisc:AddToggle({
    "Inf Stamina",
    false,
    function(value)
        H.InfStamina = value

        notify(
            "Inf Stamina",
            value and "Enabled — stamina dikunci penuh." or "Disabled.",
            value and "success" or "info"
        )
    end,
    "BY REXZ",
})

local SecParty = TabLobby:AddSection({
    "Party / Difficulty",
    Opened = true,
})

H.SelectedDifficulty = "Normal"

local DifficultyDropdown = SecParty:AddDropdown({
    Name = "Difficulty",
    Options = {
        "Easy",
        "Normal",
        "Nightmare",
    },
    Searchable = false,
    Multi = false,
    Default = "Normal",

    Callback = function(selected)
        local diff = type(selected) == "table" and selected[1] or selected
        H.SelectedDifficulty = tostring(diff or "Normal")
        notify("Party", "Difficulty: " .. H.SelectedDifficulty, "info")
    end,
})

SecParty:AddButton({
    "Create + Vote + Start",
    "BY REXZ",
    function()
        local difficulty = H.SelectedDifficulty or "Normal"

        task.spawn(function()
            local PartyRemote = ReplicatedStorage
                :WaitForChild("LobbyShared")
                :WaitForChild("PartyRemote")

            local ok1, err1 = pcall(function()
                PartyRemote:FireServer("Create")
            end)

            if not ok1 then
                notify("Party", "Create gagal: " .. tostring(err1), "error")
                return
            end

            notify("Party", "Party created. Voting " .. difficulty .. "...", "info")
            task.wait(1)

            local ok2, err2 = pcall(function()
                PartyRemote:FireServer("Vote", difficulty)
            end)

            if not ok2 then
                notify("Party", "Vote gagal: " .. tostring(err2), "error")
                return
            end

            notify("Party", "Voted: " .. difficulty, "success")
            task.wait(1)

            local ok3, err3 = pcall(function()
                PartyRemote:FireServer("Start")
            end)

            if not ok3 then
                notify("Party", "Start gagal: " .. tostring(err3), "error")
                return
            end

            notify("Party", "Game started! (" .. difficulty .. ")", "success")
        end)
    end,
    Icon = "play",
})

local SecDaily = TabLobby:AddSection({
    "Daily Reward",
    Opened = true,
})

SecDaily:AddButton({
    "Claim Daily",
    "Kirim request claim daily reward. (Manual)",
    function()
        task.spawn(claimDaily)
    end,
    Icon = "gift",
})

local SecRole = TabLobby:AddSection({
    "Auto Role",
    Opened = true,
})

local RoleOptions = {
    "UPING",
    "IPING",
    "MEY MEY",
    "MAEL",
    "FIZO",
    "SUSANTY",
    "EHSEN",
    "RAJO",
    "JARJOT",
    "KAK ROS",
    "DOCTOR BESAR",
}

local RoleDropdown = SecRole:AddDropdown({
    Name = "Target Role",
    Options = RoleOptions,
    Searchable = true,
    Multi = false,

    Callback = function(selected)
        local role = type(selected) == "table"
            and selected[1]
            or selected

        H.SetTargetRole(role)
    end,
})

SecRole:AddToggle({
    "Auto Role",
    false,
    function(value)
        H.AutoRole = value

        notify(
            "Auto Role",
            value and "Enabled." or "Disabled.",
            value and "success" or "info"
        )
    end,
    "Roll normal sampai target role keluar",
})

local SecSafeZone = TabTeleport:AddSection({
    "Safe Zone",
    Opened = true,
})

local SecSafeZone = TabTeleport:AddSection({
    "Safe Zone",
    Opened = true,
})

SecSafeZone:AddButton({
    "TP to Safe Zone",
    "Teleport ke safe zone game only bukan di lobby",
    function()
        local ok = teleportToPosition(Vector3.new(314, 11, -230), 3)
        if ok then
            notify("Teleport", "Teleported to Safe Zone.", "success")
        end
    end,
    Icon = "shield",
})

local SecESPTeleport = TabTeleport:AddSection({
    "ESP Teleport",
    Opened = true,
})

local function findKeys()
    local keys = {}
    local puzzleItems = workspace:FindFirstChild("PuzzleItems")
    if puzzleItems then
        for _, item in ipairs(puzzleItems:GetChildren()) do
            if item.Name == "Key" then
                table.insert(keys, item)
            end
        end
    end
    return keys
end

SecESPTeleport:AddButton({
    "TP to Nearest Key",
    "Teleport ke key terdekat yang terdeteksi.",
    function()
        local keys = findKeys()
        if #keys == 0 then
            notify("Teleport", "Tidak ada Key ditemukan.", "warning")
            return
        end

        local hrp = getRoot()
        if not hrp then return end

        local nearest, nearestDist = nil, math.huge
        for _, key in ipairs(keys) do
            local pos = getObjectPosition(key)
            if pos then
                local dist = (pos - hrp.Position).Magnitude
                if dist < nearestDist then
                    nearestDist = dist
                    nearest = key
                end
            end
        end

        if nearest then
            local pos = getObjectPosition(nearest)
            local color = getKeyColor(nearest)
            if teleportToPosition(pos, 3) then
                notify("Teleport", "TP ke Key (" .. (color ~= "" and color or "unknown") .. ") [" .. math.floor(nearestDist) .. "m]", "success")
            end
        end
    end,
    Icon = "key",
})

SecESPTeleport:AddButton({
    "TP to Opah / Monster",
    "Teleport ke Opah / Atok / Monster terdekat.",
    function()
        local hrp = getRoot()
        if not hrp then return end

        local nearest, nearestDist = nil, math.huge
        for _, obj in ipairs(workspace:GetChildren()) do
            local name = obj.Name:lower()
            if name:find("opah") or name:find("atok") or name:find("monster") then
                local pos = getObjectPosition(obj)
                if pos then
                    local dist = (pos - hrp.Position).Magnitude
                    if dist < nearestDist then
                        nearestDist = dist
                        nearest = obj
                    end
                end
            end
        end

        if nearest then
            local pos = getObjectPosition(nearest)
            if teleportToPosition(pos, 5) then
                notify("Teleport", "TP ke " .. nearest.Name .. " [" .. math.floor(nearestDist) .. "m]", "success")
            end
        else
            notify("Teleport", "Tidak ada Opah/Monster ditemukan.", "warning")
        end
    end,
    Icon = "skull",
})

SecESPTeleport:AddButton({
    "TP to Passcode Note",
    "Teleport ke Passcode Note.",
    function()
        local puzzleItems = workspace:FindFirstChild("PuzzleItems")
        local note = puzzleItems and puzzleItems:FindFirstChild("PasscodeNote")
            or workspace:FindFirstChild("PasscodeNote", true)

        if not note then
            notify("Teleport", "Passcode Note tidak ditemukan.", "warning")
            return
        end

        local pos = getObjectPosition(note)
        if pos and teleportToPosition(pos, 3) then
            local code = getPasscode()
            notify("Teleport", "TP ke Passcode Note" .. (code and (" | Code: " .. code) or ""), "success")
        end
    end,
    Icon = "file-text",
})

SecESPTeleport:AddButton({
    "TP to Nearest Chest",
    "Teleport ke Puzzle Chest terdekat.",
    function()
        local puzzleChests = workspace:FindFirstChild("PuzzleChests")
        if not puzzleChests then
            notify("Teleport", "PuzzleChests tidak ditemukan.", "warning")
            return
        end

        local hrp = getRoot()
        if not hrp then return end

        local nearest, nearestDist = nil, math.huge
        for _, chest in ipairs(puzzleChests:GetChildren()) do
            local pos = getObjectPosition(chest)
            if pos then
                local dist = (pos - hrp.Position).Magnitude
                if dist < nearestDist then
                    nearestDist = dist
                    nearest = chest
                end
            end
        end

        if nearest then
            local pos = getObjectPosition(nearest)
            if teleportToPosition(pos, 3) then
                notify("Teleport", "TP ke Chest [" .. math.floor(nearestDist) .. "m]", "success")
            end
        else
            notify("Teleport", "Tidak ada Chest ditemukan.", "warning")
        end
    end,
    Icon = "box",
})

SecESPTeleport:AddButton({
    "TP to Nearest Lamp",
    "Teleport ke Pelita / Lamp terdekat (Secret).",
    function()
        local SE = workspace:FindFirstChild("SecretEnding")
        local pelitaFolder = SE and SE:FindFirstChild("Pelita")
        if not pelitaFolder then
            notify("Teleport", "Folder Pelita tidak ditemukan.", "warning")
            return
        end

        local hrp = getRoot()
        if not hrp then return end

        local nearest, nearestDist, nearestIcon = nil, math.huge, ""
        for _, pelita in ipairs(pelitaFolder:GetChildren()) do
            local pos = getObjectPosition(pelita)
            if pos then
                local dist = (pos - hrp.Position).Magnitude
                if dist < nearestDist then
                    nearestDist = dist
                    nearest = pelita

                    for _, v in ipairs(pelita:GetDescendants()) do
                        if v:IsA("TextLabel") and v.Name == "Icon" and v.Text ~= "" then
                            nearestIcon = v.Text
                            break
                        end
                    end
                end
            end
        end

        if nearest then
            local pos = getObjectPosition(nearest)
            if teleportToPosition(pos, 3) then
                notify("Teleport", "TP ke Lamp" .. (nearestIcon ~= "" and (" (" .. nearestIcon .. ")") or "") .. " [" .. math.floor(nearestDist) .. "m]", "success")
            end
        else
            notify("Teleport", "Tidak ada Lamp ditemukan.", "warning")
        end
    end,
    Icon = "lightbulb",
})

SecESPTeleport:AddButton({
    "TP to Nearest Player",
    "Teleport ke player lain terdekat.",
    function()
        local hrp = getRoot()
        if not hrp then return end

        local nearest, nearestDist, nearestName = nil, math.huge, ""
        for _, targetPlayer in ipairs(Players:GetPlayers()) do
            if targetPlayer ~= player and targetPlayer.Character then
                local root = targetPlayer.Character:FindFirstChild("HumanoidRootPart")
                if root then
                    local dist = (root.Position - hrp.Position).Magnitude
                    if dist < nearestDist then
                        nearestDist = dist
                        nearest = root
                        nearestName = targetPlayer.Name
                    end
                end
            end
        end

        if nearest then
            if teleportToPosition(nearest.Position, 3) then
                notify("Teleport", "TP ke " .. nearestName .. " [" .. math.floor(nearestDist) .. "m]", "success")
            end
        else
            notify("Teleport", "Tidak ada player lain ditemukan.", "warning")
        end
    end,
    Icon = "user",
})

local SecESP = TabVisuals:AddSection({
    "ESP Settings",
    Opened = true,
})

local function clearESP(bucketName)
    local bucket = H.ESPObjects[bucketName]

    if not bucket then
        return
    end

    for _, object in pairs(bucket) do
        pcall(function()
            object:Destroy()
        end)
    end

    H.ESPObjects[bucketName] = {}
end

SecESP:AddToggle({
    "Opah ESP",
    false,
    function(value)
        H.ESPEnabled.Opah = value

        if not value then
            clearESP("Opah")
        end
    end,
    "Highlight Opah dan monster di workspace.",
})

SecESP:AddToggle({
    "Player ESP",
    false,
    function(value)
        H.ESPEnabled.Players = value

        if not value then
            clearESP("Players")
        end
    end,
    "Highlight karakter player lain.",
})

SecESP:AddToggle({
    "Key ESP",
    false,
    function(value)
        H.ESPEnabled.Keys = value
        H.ESPEnabled.KeyName = value

        if not value then
            clearESP("Keys")
            clearESP("KeyName")
        end
    end,
    "Highlight key dengan nama warnanya.",
})

SecESP:AddToggle({
    "Lamp ESP",
    false,
    function(value)
        H.ESPEnabled.Lamp = value

        if not value then
            clearESP("Lamp")
        end
    end,
    "Highlight lampu dan nama.",
})

SecESP:AddToggle({
    "Chest ESP",
    false,
    function(value)
        H.ESPEnabled.Chest = value
        if not value then clearESP("Chest") end
    end,
    "Highlight semua puzzle chest.",
})

SecESP:AddToggle({
    "Passcode Note ESP",
    false,
    function(value)
        H.ESPEnabled.Note = value
        if not value then clearESP("Note") end
    end,
    "Highlight passcode note + tampilkan kodenya.",
})

SecESP:AddToggle({
    "Show Distance",
    true,
    function(value)
        H.ShowDistance = value
    end,
    "Tampilkan jarak (meter) di semua ESP label.",
})

local function createHighlight(object, highlightName, fillColor, bucketName, label)
    if not object then return end

    if not object:FindFirstChild(highlightName) then
        local highlight = Instance.new("Highlight")
        highlight.Name         = highlightName
        highlight.FillColor    = fillColor
        highlight.OutlineColor = Color3.fromRGB(255, 255, 255)
        highlight.Parent       = object
        table.insert(H.ESPObjects[bucketName], highlight)
    end

    local billboardName = highlightName .. "_Label"
    local anchor = object:IsA("Model")
        and (object.PrimaryPart or object:FindFirstChildWhichIsA("BasePart"))
        or object

    if not anchor then return end
    if anchor:FindFirstChild(billboardName) then return end

    local bg = Instance.new("BillboardGui")
    bg.Name         = billboardName
    bg.Size         = UDim2.new(0, 160, 0, 32)
    bg.StudsOffset  = Vector3.new(0, 3, 0)
    bg.AlwaysOnTop  = true
    bg.Parent       = anchor

    local txt = Instance.new("TextLabel")
    txt.Size                   = UDim2.new(1, 0, 1, 0)
    txt.BackgroundTransparency = 1
    txt.TextColor3             = Color3.fromRGB(255, 255, 255)
    txt.TextStrokeTransparency = 0
    txt.TextStrokeColor3       = Color3.fromRGB(0, 0, 0)
    txt.Font                   = Enum.Font.GothamBold
    txt.TextScaled             = true
    txt.Text                   = label or ""
    txt.Name                   = "LabelText"
    txt.Parent                 = bg

    table.insert(H.ESPObjects[bucketName], bg)
end

local function updateESPLabels()
    local hrp = getRoot()
    if not hrp then return end

    local function refreshLabel(bucketName)
        for _, obj in pairs(H.ESPObjects[bucketName]) do
            if obj:IsA("BillboardGui") then
                local labelTxt = obj:FindFirstChild("LabelText")
                if labelTxt then
                    local anchor = obj.Parent
                    if anchor and anchor:IsA("BasePart") then
                        local dist = math.floor((anchor.Position - hrp.Position).Magnitude)
                        local base = labelTxt.Text:gsub("%s*%[%d+m%]", "")
                        labelTxt.Text = H.ShowDistance
                            and (base .. " [" .. dist .. "m]")
                            or base
                    end
                end
            end
        end
    end

    for bucketName in pairs(H.ESPObjects) do
        refreshLabel(bucketName)
    end
end

H.Connections.Render = RunService.RenderStepped:Connect(function()
    if not H.Alive then return end

    if H.ESPEnabled.KeyName then
        local puzzleItems = workspace:FindFirstChild("PuzzleItems")
        if puzzleItems then
            for _, item in ipairs(puzzleItems:GetChildren()) do
                if item.Name == "Key" then
                    local colorStr = getKeyColor(item)
                    local label    = (colorStr ~= "" and colorStr or "key") .. " key"
                    label = label:gsub("^%l", string.upper)

                    local fillColor = Color3.fromRGB(255, 215, 0)
                    if colorStr:find("red")                          then fillColor = Color3.fromRGB(255, 60,  60)  end
                    if colorStr:find("blue")                         then fillColor = Color3.fromRGB(60,  120, 255) end
                    if colorStr:find("green")                        then fillColor = Color3.fromRGB(60,  200, 60)  end
                    if colorStr:find("yellow") or colorStr:find("gold")   then fillColor = Color3.fromRGB(255, 215, 0)   end
                    if colorStr:find("purple") or colorStr:find("tulip")  then fillColor = Color3.fromRGB(160, 60,  255) end

                    createHighlight(item, "VeloriaKeyNameESP", fillColor, "KeyName", label)
                end
            end
        end
    end

    if H.ESPEnabled.Players then
        for _, targetPlayer in ipairs(Players:GetPlayers()) do
            if targetPlayer ~= player and targetPlayer.Character then
                createHighlight(
                    targetPlayer.Character,
                    "VeloriaPlayerESP",
                    Color3.fromRGB(0, 255, 0),
                    "Players",
                    targetPlayer.Name
                )
            end
        end
    end

    if H.ESPEnabled.Opah then
        for _, obj in ipairs(workspace:GetChildren()) do
            local name = obj.Name:lower()
            if name:find("opah") or name:find("atok") or name:find("monster") then
                createHighlight(
                    obj,
                    "VeloriaOpahESP",
                    Color3.fromRGB(255, 0, 0),
                    "Opah",
                    obj.Name
                )
            end
        end
    end

    if H.ESPEnabled.Lamp then
        local SE = workspace:FindFirstChild("SecretEnding")
        local pelitaFolder = SE and SE:FindFirstChild("Pelita")
        if pelitaFolder then
            for _, pelita in ipairs(pelitaFolder:GetChildren()) do
                local iconText = ""
                for _, v in ipairs(pelita:GetDescendants()) do
                    if v:IsA("TextLabel") and v.Name == "Icon" and v.Text ~= "" then
                        iconText = v.Text
                        break
                    end
                end
                local label = iconText ~= "" and (iconText .. " Lamp") or "Lamp"
                createHighlight(pelita, "VeloriaLampESP", Color3.fromRGB(255, 180, 50), "Lamp", label)
            end
        end
    end

    if H.ESPEnabled.Chest then
        local puzzleChests = workspace:FindFirstChild("PuzzleChests")
        if puzzleChests then
            for _, chest in ipairs(puzzleChests:GetChildren()) do
                createHighlight(
                    chest,
                    "VeloriaChestESP",
                    Color3.fromRGB(255, 140, 0),
                    "Chest",
                    "Chest"
                )
            end
        end
    end

    if H.ESPEnabled.Note then
        local puzzleItems = workspace:FindFirstChild("PuzzleItems")
        local note = puzzleItems and puzzleItems:FindFirstChild("PasscodeNote")
            or workspace:FindFirstChild("PasscodeNote", true)

        if note then
            local code = getPasscode()
            local label = code and ("Code: " .. code) or "PasscodeNote"
            createHighlight(note, "VeloriaPassNoteESP", Color3.fromRGB(0, 220, 255), "Note", label)
        end
    end

    updateESPLabels()
end)

H.InfStamina = false

H.Tasks.InfStamina = task.spawn(function()
    while H.Alive do
        task.wait(0.05)

        if H.InfStamina then
            player:SetAttribute("StaminaMultiplier", math.huge)

            player:SetAttribute("StaminaRegenMultiplier", math.huge)

            local character = getCharacter()
            if character then
                local cur = character:GetAttribute("Stamina") or 0
                if cur < 40 then
                    character:SetAttribute("SprintDisabled", nil)
                end
            end
        else
            player:SetAttribute("StaminaMultiplier", nil)
            player:SetAttribute("StaminaRegenMultiplier", nil)
        end
    end
end)

H.Tasks.VoidOpah = task.spawn(function()
    while H.Alive do
        task.wait(0.1)

        if not H.VoidOpah then continue end

        local character = getCharacter()
        local hrp       = character and character:FindFirstChild("HumanoidRootPart")
        if not hrp then continue end

        local playerPos = hrp.Position

        for _, obj in ipairs(workspace:GetChildren()) do
            local name = obj.Name:lower()

            if name:find("opah") or name:find("atok") or name:find("monster") then
                local objPos = getObjectPosition(obj)
                if not objPos then continue end

                if (objPos - playerPos).Magnitude <= 40 then
                    local targetHRP = obj:IsA("Model")
                        and (
                            obj:FindFirstChild("HumanoidRootPart")
                            or obj:FindFirstChildWhichIsA("BasePart")
                        )
                        or (obj:IsA("BasePart") and obj or nil)

                    if targetHRP then
                        pcall(function()
                            targetHRP.CFrame = CFrame.new(
                                targetHRP.Position.X,
                                H.VoidY,
                                targetHRP.Position.Z
                            )
                        end)
                    end
                end
            end
        end
    end
end)

H.Tasks.SkipCutscene = task.spawn(function()
    while H.Alive do
        task.wait(0.05)

        if H.AutoFarm or H.AutoSecret then
            pcall(function()
                local args = {
                    "SkipVote",
                    currentCutsceneType,
                }

                ReplicatedStorage
                    :WaitForChild("Cutscenes")
                    :WaitForChild("Remote")
                    :FireServer(unpack(args))
            end)
        end
    end
end)

H.Tasks.Farm = task.spawn(function()
    while H.Alive do
        task.wait(0.25)

        if not H.AutoFarm then
            continue
        end

        local character = getCharacter()
        local rootPart = character
            and character:FindFirstChild("HumanoidRootPart")

        if not rootPart then
            continue
        end

        
        local knockPrompt

        pcall(function()
            knockPrompt = workspace
                .Cutscenes
                .Markers
                .DoorKnock
                .KnockPrompt
                .KnockPrompt
        end)

        if knockPrompt and knockPrompt:IsA("ProximityPrompt") then
            local targetPosition = safezonePos

            pcall(function()
                local knockPart = knockPrompt.Parent
                local position = getObjectPosition(knockPart)

                if position then
                    targetPosition = position
                end
            end)

            rootPart.Velocity = Vector3.zero

            character:PivotTo(
                CFrame.new(targetPosition + Vector3.new(0, 2, 0))
            )

            task.wait(0.25)

            fireproximityprompt(knockPrompt)

            currentCutsceneType = "Reveal"

            continue
        end

        
        local puzzleItems = workspace:FindFirstChild("PuzzleItems")
        local keysList = {}

        if puzzleItems then
            for _, item in ipairs(puzzleItems:GetChildren()) do
                if item.Name == "Key" then
                    table.insert(keysList, item)
                end
            end
        end

        
        
        

        if #keysList > 0 then
            local targetKey = keysList[1]
            local targetPosition = getObjectPosition(targetKey)

            if not targetPosition then
                continue
            end

            local colorStr = getKeyColor(targetKey)

            rootPart.Velocity = Vector3.zero

            character:PivotTo(
                CFrame.new(targetPosition + Vector3.new(0, 2, 0))
            )

            task.wait(0.25)

            
            local puzzleChests = workspace:FindFirstChild("PuzzleChests")

            if puzzleChests then
                for _, chest in ipairs(puzzleChests:GetChildren()) do
                    local chestPosition = getObjectPosition(chest)

                    if chestPosition
                        and (targetPosition - chestPosition).Magnitude <= 8 then

                        for _, descendant in ipairs(chest:GetDescendants()) do
                            if descendant.Name == "PuzzlePrompt"
                                and descendant:IsA("ProximityPrompt") then

                                fireproximityprompt(descendant)
                            end
                        end
                    end
                end
            end

            
            local rootPartKey = targetKey:FindFirstChild("Root")
            local attachment = rootPartKey
                and rootPartKey:FindFirstChild("ItemPromptAttachment")

            local puzzlePrompt = attachment
                and attachment:FindFirstChild("PuzzlePrompt")

            if puzzlePrompt and puzzlePrompt:IsA("ProximityPrompt") then
                fireproximityprompt(puzzlePrompt)
            end

            
            local lockIndex = "1"

            if colorStr:find("red") then
                lockIndex = "1"

            elseif colorStr:find("blue") then
                lockIndex = "2"

            elseif colorStr:find("green") then
                lockIndex = "3"

            elseif colorStr:find("yellow")
                or colorStr:find("gold") then

                lockIndex = "4"

            elseif colorStr:find("purple")
                or colorStr:find("tulip") then

                lockIndex = "5"
            end

            
            local frontDoor = workspace:FindFirstChild("FrontDoor")

            local puzzleLocks = frontDoor
                and frontDoor:FindFirstChild("PuzzleLocks")

            local targetLockNode = puzzleLocks
                and (
                    puzzleLocks:FindFirstChild("Lock_" .. lockIndex)
                    or puzzleLocks:FindFirstChild("Lock_1")
                )

            if targetLockNode then
                local padlock = targetLockNode:FindFirstChild("Padlock")
                local padlockBody = padlock
                    and padlock:FindFirstChild("Body")

                if padlockBody then
                    local lockPosition = getObjectPosition(padlockBody)

                    if lockPosition then
                        rootPart.Velocity = Vector3.zero

                        character:PivotTo(
                            CFrame.new(lockPosition + Vector3.new(0, 0, 3))
                        )

                        task.wait(0.25)
                    end
                end

                for _, descendant in ipairs(targetLockNode:GetDescendants()) do
                    if descendant.Name == "PuzzlePrompt"
                        and descendant:IsA("ProximityPrompt") then

                        fireproximityprompt(descendant)
                        break
                    end
                end
            end

        else
            currentCutsceneType = "OutroOpening"

            task.wait(0.25)

            local code = getPasscode()

            if code and code ~= "" then
                pcall(function()
                    ReplicatedStorage
                        :WaitForChild("PuzzleShared")
                        :WaitForChild("Remotes")
                        :WaitForChild("SubmitPasscode")
                        :InvokeServer(code)
                end)
            end

            local cutsceneLocal = workspace:FindFirstChild("CutsceneLocal")

            local targetObj = cutsceneLocal
                and cutsceneLocal:FindFirstChild("Actor_AtokBelalang")

            if targetObj then
                local position = getObjectPosition(targetObj)

                if position then
                    rootPart.Velocity = Vector3.zero

                    character:PivotTo(
                        CFrame.new(position + Vector3.new(0, 3, 0))
                    )

                    task.wait(0.25)

                    currentCutsceneType = "OutroDrive"

                    for _, object in ipairs(targetObj:GetDescendants()) do
                        if object:IsA("ProximityPrompt") then
                            fireproximityprompt(object)
                        end
                    end
                end
            end

            task.wait(0.3)
        end
    end
end)

notify(
    "Pegasus Hub",
    "Loaded. Original By Rexx",
    "success"
)