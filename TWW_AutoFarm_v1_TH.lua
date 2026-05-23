--[[
    ╔══════════════════════════════════════════════════════╗
    ║   The Wild West — ฟาร์มแร่อัตโนมัติ + ขายอัตโนมัติ v1.0   ║
    ║   โดย cook45 สำหรับ clack                            ║
    ║   Executor: Seliware / UNC-compliant ทุกตัว          ║
    ╚══════════════════════════════════════════════════════╝
    
    ฟีเจอร์:
    - ฟาร์มแร่อัตโนมัติ (หาโหนดที่ใกล้สุด, เดินธรรมชาติ)
    - ขายอัตโนมัติที่ Bronze City
    - ESP แร่ (มองเห็นแร่ทะลุกำแพง)
    - ป้องกัน AFK
    - รีสปอว์นอัตโนมัติ + ฟาร์มต่อ
    - GUI เต็มรูปแบบ พร้อมปุ่มเปิด/ปิด
    - เคลื่อนไหวเนียนๆ เหมือนคนเล่น (ไม่ TP ทันที, มีดีเลย์)
    
    หมายเหตุ: ชื่อ RemoteEvent จะถูกค้นหาอัตโนมัติ
              ถ้าขุดไม่ทำงาน ให้ใช้ Remote Spy (Hydroxide/SimpleSpy)
              หา remote จริงๆ แล้วใส่ในตาราง REMOTES
]]

-- ═══════════════════════════════════════════
-- เซอร์วิส
-- ═══════════════════════════════════════════
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CoreGui = game:GetService("CoreGui")
local VirtualInputManager = game:GetService("VirtualInputManager")

local LP = Players.LocalPlayer
local Mouse = LP:GetMouse()

-- ═══════════════════════════════════════════
-- การตั้งค่า
-- ═══════════════════════════════════════════
local CFG = {
    -- สวิตช์เปิด/ปิด
    AutoFarm = false,
    AutoSell = true,
    OreESP = false,
    AntiAFK = true,
    AutoRespawn = true,
    
    -- ตั้งค่าฟาร์ม
    FarmRadius = 150,           -- ระยะสแกนหาแร่ (studs)
    WalkSpeed = 16,             -- ความเร็วเดินปกติ อย่าปรับสูง ไม่งั้นโดนจับ
    MineSwingDelay = 0.35,      -- วินาทีระหว่างการสวิงพิคแอกซ์ (เนียนๆ)
    MineSwings = 12,            -- จำนวนสวิงต่อแร่ 1 ก้อน
    LoopDelay = 0.8,            -- วินาทีระหว่างลูปหลัก
    NodeCooldown = 8,           -- วินาทีที่จะข้ามแร่ที่เพิ่งขุดไป
    
    -- ตั้งค่าขาย
    SellThreshold = 25,         -- ไปขายเมื่อแร่ในกระเป๋าถึงจำนวนนี้
    SellLocation = Vector3.new(394, 5, -1667), -- ตำแหน่ง Merchant ที่ Bronze City (ประมาณ)
    
    -- แร่เป้าหมาย — ชื่อต้องตรงกับชื่อ Folder ใน OreDeposits (ตัวเล็ก)
    -- รวม Vein ด้วย เช่น "coalvein", "coppervein" ฯลฯ
    TargetOres = {
        "gold", "silver", "iron", "copper", "zinc", "coal",
        "limestone", "quartz",
        "goldvein", "silvervein", "ironvein", "coppervein",
        "zincvein", "coalvein",
    },
    
    -- สี ESP ตามประเภทแร่
    ESPColors = {
        gold = Color3.fromRGB(255, 215, 0),
        silver = Color3.fromRGB(192, 192, 192),
        iron = Color3.fromRGB(139, 90, 43),
        copper = Color3.fromRGB(184, 115, 51),
        zinc = Color3.fromRGB(186, 196, 200),
        coal = Color3.fromRGB(50, 50, 50),
        limestone = Color3.fromRGB(200, 190, 160),
        quartz = Color3.fromRGB(230, 230, 250),
        goldvein = Color3.fromRGB(255, 215, 0),
        silvervein = Color3.fromRGB(192, 192, 192),
        ironvein = Color3.fromRGB(139, 90, 43),
        coppervein = Color3.fromRGB(184, 115, 51),
        zincvein = Color3.fromRGB(186, 196, 200),
        coalvein = Color3.fromRGB(50, 50, 50),
    },
    
    -- GUI
    ToggleKey = Enum.KeyCode.RightShift, -- กดเพื่อซ่อน/แสดง GUI
}

-- ═══════════════════════════════════════════
-- REMOTES (ค้นหาอัตโนมัติ หรือ ใส่เองทับได้)
-- ═══════════════════════════════════════════
-- หลังจากใช้ Remote Spy แล้ว ให้เปลี่ยน nil เป็นพาธ remote จริง
local REMOTES = {
    Mine = nil,     -- เช่น ReplicatedStorage:WaitForChild("MineOre")
    Sell = nil,     -- เช่น ReplicatedStorage:WaitForChild("SellItem")
    Interact = nil, -- เช่น ReplicatedStorage:WaitForChild("Interact")
}

-- ค้นหา remote อัตโนมัติจากชื่อที่พบบ่อย
local function autoDetectRemotes()
    local searchNames = {
        Mine = {"MineOre", "Mine", "HitOre", "SwingPickaxe", "Pickaxe", "ToolSwing", "MineRock", "HitRock"},
        Sell = {"SellOre", "SellItem", "Sell", "SellAll", "SellInventory", "Trade"},
        Interact = {"Interact", "InteractNPC", "UseNPC", "NPCInteract", "ProximityInteract"},
    }
    
    local function searchIn(parent)
        for _, child in pairs(parent:GetChildren()) do
            if child:IsA("RemoteEvent") or child:IsA("RemoteFunction") then
                for remoteType, names in pairs(searchNames) do
                    if not REMOTES[remoteType] then
                        for _, name in ipairs(names) do
                            if child.Name:lower():find(name:lower()) then
                                REMOTES[remoteType] = child
                                print("[พบ REMOTE] " .. remoteType .. " = " .. child:GetFullName())
                            end
                        end
                    end
                end
            end
        end
    end
    
    searchIn(ReplicatedStorage)
    if ReplicatedStorage:FindFirstChild("Remotes") then
        searchIn(ReplicatedStorage.Remotes)
    end
    if ReplicatedStorage:FindFirstChild("Events") then
        searchIn(ReplicatedStorage.Events)
    end
    -- ค้นหา ReplicatedStorage ลึก 2 ชั้น
    for _, folder in pairs(ReplicatedStorage:GetChildren()) do
        if folder:IsA("Folder") or folder:IsA("Configuration") then
            searchIn(folder)
        end
    end
end

autoDetectRemotes()

-- ═══════════════════════════════════════════
-- สถานะ
-- ═══════════════════════════════════════════
local Character, HRP, Humanoid
local isMining = false
local isSelling = false
local isRunning = true  -- สวิตช์หลัก
local minedNodes = {}   -- ติดตามคูลดาวน์ {[node] = tick()}
local espObjects = {}   -- ติดตาม ESP สำหรับลบทิ้ง
local stats = {
    oresMined = 0,
    sellTrips = 0,
    totalEarned = 0,
    startTime = tick(),
}

-- ═══════════════════════════════════════════
-- จัดการตัวละคร
-- ═══════════════════════════════════════════
local function refreshCharacter(char)
    Character = char
    HRP = char:WaitForChild("HumanoidRootPart", 10)
    Humanoid = char:WaitForChild("Humanoid", 10)
    
    if Humanoid then
        Humanoid.Died:Connect(function()
            isMining = false
            isSelling = false
            if CFG.AutoRespawn then
                wait(3)
                -- TWW ปกติรีสปอว์นเอง แต่บังคับถ้าจำเป็น
                pcall(function()
                    local respawnRemote = ReplicatedStorage:FindFirstChild("Respawn") 
                        or ReplicatedStorage:FindFirstChild("RequestRespawn")
                    if respawnRemote and respawnRemote:IsA("RemoteEvent") then
                        respawnRemote:FireServer()
                    end
                end)
            end
        end)
    end
end

if LP.Character then
    refreshCharacter(LP.Character)
end
LP.CharacterAdded:Connect(function(char)
    refreshCharacter(char)
    wait(2) -- รอให้ตัวละครโหลดเสร็จ
    print("[ฟาร์มอัตโนมัติ] รีสปอว์นแล้ว กลับไปฟาร์มต่อ...")
end)

-- ═══════════════════════════════════════════
-- ฟังก์ชันอรรถประโยชน์
-- ═══════════════════════════════════════════
local function getPartPosition(obj)
    if obj:IsA("BasePart") then
        return obj.Position
    elseif obj:IsA("Model") then
        if obj.PrimaryPart then
            return obj.PrimaryPart.Position
        end
        local part = obj:FindFirstChildWhichIsA("BasePart", true)
        if part then return part.Position end
    end
    return nil
end

local function getPartCFrame(obj)
    if obj:IsA("BasePart") then
        return obj.CFrame
    elseif obj:IsA("Model") then
        if obj.PrimaryPart then
            return obj.PrimaryPart.CFrame
        end
        local part = obj:FindFirstChildWhichIsA("BasePart", true)
        if part then return part.CFrame end
    end
    return nil
end

local function distanceTo(obj)
    if not HRP then return math.huge end
    local pos = getPartPosition(obj)
    if not pos then return math.huge end
    return (HRP.Position - pos).Magnitude
end

-- เช็คว่า Model นี้เป็นก้อนแร่ที่ขุดได้หรือเปล่า
-- โครงสร้างจริง: OreDeposit/OreDepositBig/OreVein/OreVeinL (Model)
--   ├── RockOre (MeshPart) ← ตัวนี้คือเป้าหมาย
--   ├── RockBase / RockBaseL / RockBaseVein / RockBaseLVein (MeshPart)
--   └── DepositInfo (Folder)
--       ├── OreRemaining (NumberValue)
--       ├── MaxHealth (NumberValue)
--       ├── Progress (NumberValue)
--       └── IsVein (BoolValue)
local function isOreDeposit(model)
    if not model:IsA("Model") then return false end
    local n = model.Name
    return n == "OreDeposit" or n == "OreDepositBig" or n == "OreVein" or n == "OreVeinL"
end

-- เช็คว่ายังมีแร่เหลือหรือเปล่า
local function hasOreRemaining(model)
    local info = model:FindFirstChild("DepositInfo")
    if not info then return true end -- ถ้าไม่มี DepositInfo สมมุติว่ายังเหลือ
    local remaining = info:FindFirstChild("OreRemaining")
    if not remaining then return true end
    return remaining.Value > 0
end

-- หา RockOre MeshPart ในโมเดล (เป้าหมายที่ต้องขุด)
local function getRockOre(model)
    return model:FindFirstChild("RockOre")
end

-- แปลงชื่อโฟลเดอร์แร่เป็นชื่อที่ใช้แสดงผล ESP
local function getOreDisplayName(folderName)
    local n = folderName:lower()
    -- ตัด "vein" ออกสำหรับแสดงผล
    local base = n:gsub("vein", "")
    if base == "" then base = n end
    return base
end

local function isOnCooldown(node)
    if minedNodes[node] and (tick() - minedNodes[node]) < CFG.NodeCooldown then
        return true
    end
    return false
end

-- เดินเนียนๆ — ใช้ Humanoid:MoveTo พร้อมจังหวะธรรมชาติ
local function walkTo(targetPos, timeout)
    if not HRP or not Humanoid then return false end
    timeout = timeout or 15
    
    Humanoid.WalkSpeed = CFG.WalkSpeed
    Humanoid:MoveTo(targetPos)
    
    local startTick = tick()
    local lastMoveUpdate = tick()
    
    while isRunning do
        if not HRP or not HRP.Parent then return false end
        local dist = (HRP.Position - targetPos).Magnitude
        if dist < 6 then return true end
        if tick() - startTick > timeout then return false end
        
        -- สั่ง MoveTo ใหม่ทุก 2 วินาที (Roblox ยกเลิกอัตโนมัติหลัง 8 วิ)
        if tick() - lastMoveUpdate > 2 then
            Humanoid:MoveTo(targetPos)
            lastMoveUpdate = tick()
        end
        
        RunService.Heartbeat:Wait()
    end
    return false
end

-- เทเลพอร์ตแบบลื่น ผ่าน CFrame lerp (ดูน่าสงสัยน้อยกว่า TP ทันที)
-- ใช้เฉพาะระยะไกล เช่น ไปขายของ
local function smoothTeleport(targetCF, steps, stepDelay)
    if not HRP then return end
    steps = steps or 20
    stepDelay = stepDelay or 0.05
    
    local startCF = HRP.CFrame
    for i = 1, steps do
        if not HRP or not HRP.Parent then return end
        HRP.CFrame = startCF:Lerp(targetCF, i / steps)
        wait(stepDelay)
    end
end

-- ═══════════════════════════════════════════
-- สแกนหาแร่
-- โครงสร้าง: workspace > WORKSPACE_Interactables > Mining > OreDeposits > [Copper/Gold/CoalVein/...] > OreDeposit (Model)
-- ═══════════════════════════════════════════
local function scanForOres()
    local results = {}
    if not HRP or not HRP.Parent then return results end
    
    local interactables = workspace:FindFirstChild("WORKSPACE_Interactables")
    if not interactables then
        print("[DEBUG] ไม่เจอ WORKSPACE_Interactables")
        return results
    end
    
    local miningFolder = interactables:FindFirstChild("Mining")
    if not miningFolder then
        print("[DEBUG] ไม่เจอ Mining")
        return results
    end
    
    local oreDeposits = miningFolder:FindFirstChild("OreDeposits")
    if not oreDeposits then
        print("[DEBUG] ไม่เจอ OreDeposits")
        return results
    end
    
    -- วนทุกโฟลเดอร์ชนิดแร่ (Copper, Gold, CoalVein, ZincVein ฯลฯ)
    for _, oreTypeFolder in pairs(oreDeposits:GetChildren()) do
        if oreTypeFolder:IsA("Folder") then
            local folderName = oreTypeFolder.Name:lower()
            
            -- เช็คว่าเป็นแร่เป้าหมายหรือเปล่า
            local isTarget = false
            local matchedType = folderName
            for _, t in ipairs(CFG.TargetOres) do
                if folderName == t then
                    isTarget = true
                    matchedType = t
                    break
                end
            end
            
            if isTarget then
                -- วนหาทุก OreDeposit / OreDepositBig / OreVein / OreVeinL
                for _, deposit in pairs(oreTypeFolder:GetChildren()) do
                    if isOreDeposit(deposit) and not isOnCooldown(deposit) then
                        -- เช็คว่ายังมีแร่เหลือ
                        if hasOreRemaining(deposit) then
                            local rockOre = getRockOre(deposit)
                            local pos = rockOre and rockOre.Position or getPartPosition(deposit)
                            if pos then
                                local dist = (HRP.Position - pos).Magnitude
                                if dist <= CFG.FarmRadius then
                                    table.insert(results, {
                                        node = deposit,
                                        rockOre = rockOre, -- MeshPart ที่ต้องขุดจริงๆ
                                        oreType = matchedType,
                                        displayName = getOreDisplayName(matchedType),
                                        distance = dist,
                                        position = pos,
                                    })
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    
    -- เรียงตามระยะทาง (ใกล้สุดก่อน)
    table.sort(results, function(a, b)
        return a.distance < b.distance
    end)
    
    if #results > 0 then
        print("[สแกน] เจอแร่ " .. #results .. " ก้อน | ใกล้สุด: " .. results[1].displayName .. " (" .. math.floor(results[1].distance) .. " studs)")
    end
    
    return results
end

-- ═══════════════════════════════════════════
-- ขุดแร่
-- ═══════════════════════════════════════════
local function getPickaxe()
    -- เช็คตัวละครก่อน (ถือไว้), แล้วเช็คกระเป๋า
    if Character then
        for _, tool in pairs(Character:GetChildren()) do
            if tool:IsA("Tool") and tool.Name:lower():find("pick") then
                return tool, true -- tool, ถือไว้แล้ว
            end
        end
    end
    for _, tool in pairs(LP.Backpack:GetChildren()) do
        if tool:IsA("Tool") and tool.Name:lower():find("pick") then
            return tool, false
        end
    end
    return nil, false
end

local function equipPickaxe()
    local pick, equipped = getPickaxe()
    if not pick then
        return false
    end
    if not equipped and Humanoid then
        Humanoid:EquipTool(pick)
        wait(0.3)
    end
    return true
end

local function mineNode(oreData)
    if isMining or isSelling then return end
    if not oreData or not oreData.node or not oreData.node.Parent then return end
    
    isMining = true
    
    local node = oreData.node        -- Model (OreDeposit/OreVein)
    local rockOre = oreData.rockOre   -- MeshPart "RockOre"
    local pos = oreData.position
    
    print("[ขุดแร่] เดินไป " .. oreData.displayName:upper() .. " (" .. node.Name .. ") ระยะ=" .. math.floor(oreData.distance))
    
    -- เดินไปที่แร่
    local reached = walkTo(pos, 12)
    if not reached then
        print("[ขุดแร่] เดินไม่ถึง ข้ามไป")
        minedNodes[node] = tick()
        isMining = false
        return
    end
    
    -- หยิบพิคแอกซ์
    if not equipPickaxe() then
        print("[ขุดแร่] ไม่มีพิคแอกซ์!")
        isMining = false
        return
    end
    
    local pick = getPickaxe()
    
    -- หันหน้าไปทาง RockOre
    if HRP and pos then
        HRP.CFrame = CFrame.new(HRP.Position, Vector3.new(pos.X, HRP.Position.Y, pos.Z))
    end
    
    wait(0.2)
    
    -- สวิงพิคแอกซ์ — ขุดจนกว่าจะหมดหรือครบจำนวนสวิง
    for i = 1, CFG.MineSwings do
        if not isRunning or not CFG.AutoFarm then break end
        if not node or not node.Parent then break end
        
        -- เช็คว่ายังมีแร่เหลือไหม (realtime)
        if not hasOreRemaining(node) then
            print("[ขุดแร่] แร่หมดแล้ว ไปก้อนต่อไป")
            break
        end
        
        -- วิธีที่ 1: ใช้ remote ที่ตรวจพบ
        if REMOTES.Mine then
            pcall(function()
                if REMOTES.Mine:IsA("RemoteEvent") then
                    REMOTES.Mine:FireServer(node)
                elseif REMOTES.Mine:IsA("RemoteFunction") then
                    REMOTES.Mine:InvokeServer(node)
                end
            end)
        end
        
        -- วิธีที่ 2: Tool:Activate() — ใช้ได้กับ TWW ส่วนใหญ่
        if pick then
            pcall(function()
                -- เล็งไปที่ RockOre ก่อน Activate
                if rockOre and rockOre.Parent then
                    Mouse.Target = rockOre
                end
                pick:Activate()
            end)
        end
        
        -- วิธีที่ 3: ClickDetector (สำรอง)
        pcall(function()
            local clickDetector = node:FindFirstChildWhichIsA("ClickDetector", true)
            if clickDetector then
                fireclickdetector(clickDetector)
            end
        end)
        
        -- วิธีที่ 4: ProximityPrompt (บางแร่ใช้ตัวนี้)
        pcall(function()
            local prompt = node:FindFirstChildWhichIsA("ProximityPrompt", true)
            if prompt then
                fireproximityprompt(prompt)
            end
        end)
        
        -- ดีเลย์เนียนๆ
        local delay = CFG.MineSwingDelay + (math.random(-50, 50) / 1000)
        wait(delay)
    end
    
    -- บันทึกว่าขุดแล้ว (คูลดาวน์)
    minedNodes[node] = tick()
    stats.oresMined = stats.oresMined + 1
    
    print("[ขุดแร่] เสร็จ " .. oreData.displayName:upper() .. " | รวม: " .. stats.oresMined)
    
    wait(0.5 + math.random() * 0.5)
    isMining = false
end

-- ═══════════════════════════════════════════
-- ขายแร่
-- ═══════════════════════════════════════════
local function countOresInBackpack()
    local count = 0
    local oreList = {}
    for _, item in pairs(LP.Backpack:GetChildren()) do
        if item:IsA("Tool") then
            local isOre, oreType = isOreNode(item)
            if isOre then
                count = count + 1
                oreList[oreType] = (oreList[oreType] or 0) + 1
            end
        end
    end
    return count, oreList
end

local function sellOres()
    if isSelling then return end
    isSelling = true
    
    print("[ขาย] กำลังไป Bronze City หา Merchant...")
    
    -- เดิน (หรือ TP ลื่นๆ ถ้าไกลมาก)
    local dist = HRP and (HRP.Position - CFG.SellLocation).Magnitude or 0
    
    if dist > 500 then
        -- ระยะไกล: เทเลพอร์ตลื่นๆ (ยังดูค่อนข้างธรรมชาติ)
        smoothTeleport(CFrame.new(CFG.SellLocation), 40, 0.08)
    else
        walkTo(CFG.SellLocation, 30)
    end
    
    wait(1)
    
    -- พยายามโต้ตอบกับ Merchant
    -- วิธีที่ 1: ProximityPrompt
    local found = false
    for _, obj in pairs(workspace:GetDescendants()) do
        if obj:IsA("ProximityPrompt") and distanceTo(obj.Parent) < 15 then
            pcall(function()
                fireproximityprompt(obj)
                found = true
            end)
            if found then break end
        end
    end
    
    wait(0.5)
    
    -- วิธีที่ 2: ClickDetector บน Merchant
    if not found then
        for _, obj in pairs(workspace:GetDescendants()) do
            if obj:IsA("ClickDetector") then
                local parent = obj.Parent
                if parent and (parent.Name:lower():find("merchant") 
                    or parent.Name:lower():find("store")
                    or parent.Name:lower():find("shop")
                    or parent.Name:lower():find("sell")) then
                    if distanceTo(parent) < 20 then
                        pcall(function()
                            fireclickdetector(obj)
                            found = true
                        end)
                    end
                end
            end
        end
    end
    
    wait(1)
    
    -- วิธีที่ 3: ใช้ remote ขายตรงๆ
    if REMOTES.Sell then
        for _, item in pairs(LP.Backpack:GetChildren()) do
            if item:IsA("Tool") then
                local isOre = isOreNode(item)
                if isOre then
                    pcall(function()
                        if REMOTES.Sell:IsA("RemoteEvent") then
                            REMOTES.Sell:FireServer(item.Name)
                        elseif REMOTES.Sell:IsA("RemoteFunction") then
                            REMOTES.Sell:InvokeServer(item.Name)
                        end
                    end)
                    wait(0.15)
                end
            end
        end
    end
    
    -- วิธีที่ 4: ลองกดปุ่มขายใน GUI ที่เปิดอยู่
    pcall(function()
        local playerGui = LP:FindFirstChild("PlayerGui")
        if playerGui then
            for _, gui in pairs(playerGui:GetDescendants()) do
                if gui:IsA("TextButton") or gui:IsA("ImageButton") then
                    if gui.Name:lower():find("sell") and gui.Visible then
                        pcall(function()
                            gui.MouseButton1Click:Fire()
                        end)
                    end
                end
            end
        end
    end)
    
    stats.sellTrips = stats.sellTrips + 1
    print("[ขาย] รอบที่ " .. stats.sellTrips .. " เสร็จสิ้น!")
    
    wait(1)
    isSelling = false
end

-- ═══════════════════════════════════════════
-- ESP แร่ (มองเห็นทะลุกำแพง)
-- ═══════════════════════════════════════════
local function clearESP()
    for _, obj in pairs(espObjects) do
        pcall(function() obj:Destroy() end)
    end
    espObjects = {}
end

local function createESP(target, oreType, dist)
    local part = target:IsA("BasePart") and target or target:FindFirstChildWhichIsA("BasePart", true)
    if not part then return end
    
    -- เช็คว่ามี ESP อยู่แล้วหรือยัง
    if part:FindFirstChild("_OreESP") then return end
    
    local color = CFG.ESPColors[oreType] or Color3.fromRGB(255, 255, 255)
    
    local billboard = Instance.new("BillboardGui")
    billboard.Name = "_OreESP"
    billboard.Size = UDim2.new(0, 120, 0, 45)
    billboard.StudsOffset = Vector3.new(0, 3, 0)
    billboard.AlwaysOnTop = true
    billboard.MaxDistance = 200
    billboard.Parent = part
    
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(1, 0, 1, 0)
    frame.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
    frame.BackgroundTransparency = 0.3
    frame.BorderSizePixel = 0
    frame.Parent = billboard
    
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
    corner.Parent = frame
    
    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, 0, 0.6, 0)
    label.Position = UDim2.new(0, 0, 0, 0)
    label.BackgroundTransparency = 1
    label.Text = "⛏ " .. oreType:upper()
    label.TextColor3 = color
    label.TextStrokeTransparency = 0.3
    label.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
    label.TextScaled = true
    label.Font = Enum.Font.GothamBold
    label.Parent = frame
    
    local distLabel = Instance.new("TextLabel")
    distLabel.Name = "DistLabel"
    distLabel.Size = UDim2.new(1, 0, 0.4, 0)
    distLabel.Position = UDim2.new(0, 0, 0.6, 0)
    distLabel.BackgroundTransparency = 1
    distLabel.Text = math.floor(dist) .. " สตั๊ด"
    distLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
    distLabel.TextScaled = true
    distLabel.Font = Enum.Font.Gotham
    distLabel.Parent = frame
    
    -- เส้นขอบเรืองแสง
    pcall(function()
        local highlight = Instance.new("Highlight")
        highlight.Name = "_OreHighlight"
        highlight.FillColor = color
        highlight.FillTransparency = 0.7
        highlight.OutlineColor = color
        highlight.OutlineTransparency = 0.2
        highlight.Parent = target
        table.insert(espObjects, highlight)
    end)
    
    table.insert(espObjects, billboard)
    return billboard
end

local function updateESP()
    clearESP()
    if not CFG.OreESP or not HRP then return end
    
    local interactables = workspace:FindFirstChild("WORKSPACE_Interactables")
    if not interactables then return end
    local miningFolder = interactables:FindFirstChild("Mining")
    if not miningFolder then return end
    local oreDeposits = miningFolder:FindFirstChild("OreDeposits")
    if not oreDeposits then return end
    
    for _, oreTypeFolder in pairs(oreDeposits:GetChildren()) do
        if oreTypeFolder:IsA("Folder") then
            local folderName = oreTypeFolder.Name:lower()
            local displayName = getOreDisplayName(folderName)
            
            for _, deposit in pairs(oreTypeFolder:GetChildren()) do
                if isOreDeposit(deposit) and hasOreRemaining(deposit) then
                    local rockOre = getRockOre(deposit)
                    local target = rockOre or deposit
                    local dist = distanceTo(target)
                    if dist < 300 then
                        createESP(deposit, displayName, dist)
                    end
                end
            end
        end
    end
end

-- ลูปอัปเดต ESP
spawn(function()
    while isRunning do
        if CFG.OreESP then
            updateESP()
        else
            clearESP()
        end
        wait(3) -- รีเฟรชทุก 3 วินาที
    end
end)

-- ═══════════════════════════════════════════
-- ป้องกัน AFK
-- ═══════════════════════════════════════════
spawn(function()
    while isRunning do
        wait(55 + math.random(0, 10)) -- ~ทุกนาที สุ่มเล็กน้อย
        if CFG.AntiAFK then
            pcall(function()
                VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.Space, false, game)
                wait(0.1)
                VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.Space, false, game)
            end)
            
            -- สำรอง: ขยับตัวเล็กน้อย
            if HRP and Humanoid and not isMining and not isSelling then
                local offset = Vector3.new(math.random(-2, 2), 0, math.random(-2, 2))
                Humanoid:MoveTo(HRP.Position + offset)
            end
        end
    end
end)

-- ═══════════════════════════════════════════
-- GUI (หน้าเมนู)
-- ═══════════════════════════════════════════
-- ลบ GUI เก่าถ้ารันซ้ำ
pcall(function()
    CoreGui:FindFirstChild("TWW_AutoFarm_GUI"):Destroy()
end)

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "TWW_AutoFarm_GUI"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = CoreGui

-- เฟรมหลัก
local MainFrame = Instance.new("Frame")
MainFrame.Name = "Main"
MainFrame.Size = UDim2.new(0, 280, 0, 400)
MainFrame.Position = UDim2.new(0, 15, 0.5, -200)
MainFrame.BackgroundColor3 = Color3.fromRGB(18, 18, 24)
MainFrame.BackgroundTransparency = 0.05
MainFrame.BorderSizePixel = 0
MainFrame.Parent = ScreenGui
MainFrame.Active = true
MainFrame.Draggable = true

local mainCorner = Instance.new("UICorner")
mainCorner.CornerRadius = UDim.new(0, 12)
mainCorner.Parent = MainFrame

local mainStroke = Instance.new("UIStroke")
mainStroke.Color = Color3.fromRGB(100, 60, 200)
mainStroke.Thickness = 1.5
mainStroke.Transparency = 0.3
mainStroke.Parent = MainFrame

-- แถบหัวข้อ
local TitleBar = Instance.new("Frame")
TitleBar.Size = UDim2.new(1, 0, 0, 40)
TitleBar.BackgroundColor3 = Color3.fromRGB(100, 60, 200)
TitleBar.BackgroundTransparency = 0.15
TitleBar.BorderSizePixel = 0
TitleBar.Parent = MainFrame

local titleCorner = Instance.new("UICorner")
titleCorner.CornerRadius = UDim.new(0, 12)
titleCorner.Parent = TitleBar

-- แก้มุมล่างของแถบหัวข้อ
local titleFix = Instance.new("Frame")
titleFix.Size = UDim2.new(1, 0, 0, 12)
titleFix.Position = UDim2.new(0, 0, 1, -12)
titleFix.BackgroundColor3 = Color3.fromRGB(100, 60, 200)
titleFix.BackgroundTransparency = 0.15
titleFix.BorderSizePixel = 0
titleFix.Parent = TitleBar

local TitleLabel = Instance.new("TextLabel")
TitleLabel.Size = UDim2.new(1, -10, 1, 0)
TitleLabel.Position = UDim2.new(0, 10, 0, 0)
TitleLabel.BackgroundTransparency = 1
TitleLabel.Text = "⛏ TWW ฟาร์มแร่อัตโนมัติ v1.0"
TitleLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
TitleLabel.TextSize = 15
TitleLabel.Font = Enum.Font.GothamBold
TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
TitleLabel.Parent = TitleBar

-- สร้างปุ่มเปิด/ปิด
local buttonY = 50
local toggleButtons = {}

local function createToggle(name, configKey, yPos)
    local container = Instance.new("Frame")
    container.Size = UDim2.new(1, -20, 0, 35)
    container.Position = UDim2.new(0, 10, 0, yPos)
    container.BackgroundTransparency = 1
    container.Parent = MainFrame
    
    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(0.65, 0, 1, 0)
    label.BackgroundTransparency = 1
    label.Text = name
    label.TextColor3 = Color3.fromRGB(220, 220, 230)
    label.TextSize = 14
    label.Font = Enum.Font.Gotham
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Parent = container
    
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0, 65, 0, 26)
    btn.Position = UDim2.new(1, -65, 0.5, -13)
    btn.BackgroundColor3 = CFG[configKey] and Color3.fromRGB(80, 200, 80) or Color3.fromRGB(200, 60, 60)
    btn.Text = CFG[configKey] and "เปิด" or "ปิด"
    btn.TextColor3 = Color3.fromRGB(255, 255, 255)
    btn.TextSize = 13
    btn.Font = Enum.Font.GothamBold
    btn.BorderSizePixel = 0
    btn.Parent = container
    
    local btnCorner = Instance.new("UICorner")
    btnCorner.CornerRadius = UDim.new(0, 8)
    btnCorner.Parent = btn
    
    btn.MouseButton1Click:Connect(function()
        CFG[configKey] = not CFG[configKey]
        btn.Text = CFG[configKey] and "เปิด" or "ปิด"
        
        local targetColor = CFG[configKey] and Color3.fromRGB(80, 200, 80) or Color3.fromRGB(200, 60, 60)
        TweenService:Create(btn, TweenInfo.new(0.2), {BackgroundColor3 = targetColor}):Play()
        
        if configKey == "OreESP" and not CFG.OreESP then
            clearESP()
        end
    end)
    
    toggleButtons[configKey] = btn
    return container
end

createToggle("⛏  ฟาร์มอัตโนมัติ", "AutoFarm", 55)
createToggle("💰 ขายอัตโนมัติ", "AutoSell", 92)
createToggle("👁  ESP แร่", "OreESP", 129)
createToggle("🛡  ป้องกัน AFK", "AntiAFK", 166)
createToggle("♻  รีสปอว์นอัตโนมัติ", "AutoRespawn", 203)

-- เส้นแบ่ง
local sep = Instance.new("Frame")
sep.Size = UDim2.new(1, -30, 0, 1)
sep.Position = UDim2.new(0, 15, 0, 245)
sep.BackgroundColor3 = Color3.fromRGB(100, 60, 200)
sep.BackgroundTransparency = 0.5
sep.BorderSizePixel = 0
sep.Parent = MainFrame

-- ส่วนสถิติ
local function createStatLabel(text, yPos)
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -20, 0, 20)
    lbl.Position = UDim2.new(0, 10, 0, yPos)
    lbl.BackgroundTransparency = 1
    lbl.Text = text
    lbl.TextColor3 = Color3.fromRGB(170, 170, 190)
    lbl.TextSize = 12
    lbl.Font = Enum.Font.Gotham
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = MainFrame
    return lbl
end

local statsTitle = createStatLabel("📊 สถิติ", 255)
statsTitle.TextColor3 = Color3.fromRGB(100, 160, 255)
statsTitle.Font = Enum.Font.GothamBold
statsTitle.TextSize = 13

local statOres = createStatLabel("แร่ที่ขุด: 0", 278)
local statSells = createStatLabel("รอบขาย: 0", 298)
local statUptime = createStatLabel("เวลาทำงาน: 0 นาที", 318)
local statStatus = createStatLabel("สถานะ: รอคำสั่ง", 338)
statStatus.TextColor3 = Color3.fromRGB(255, 200, 50)

-- เครดิต
local credits = Instance.new("TextLabel")
credits.Size = UDim2.new(1, 0, 0, 20)
credits.Position = UDim2.new(0, 0, 1, -25)
credits.BackgroundTransparency = 1
credits.Text = "cook45 × clack"
credits.TextColor3 = Color3.fromRGB(80, 80, 100)
credits.TextSize = 11
credits.Font = Enum.Font.Gotham
credits.Parent = MainFrame

-- อัปเดตสถิติแสดงผล
spawn(function()
    while isRunning do
        local uptime = math.floor((tick() - stats.startTime) / 60)
        statOres.Text = "แร่ที่ขุด: " .. stats.oresMined
        statSells.Text = "รอบขาย: " .. stats.sellTrips
        statUptime.Text = "เวลาทำงาน: " .. uptime .. " นาที"
        
        if isMining then
            statStatus.Text = "สถานะ: ⛏ กำลังขุด..."
            statStatus.TextColor3 = Color3.fromRGB(80, 200, 80)
        elseif isSelling then
            statStatus.Text = "สถานะ: 💰 กำลังขาย..."
            statStatus.TextColor3 = Color3.fromRGB(255, 200, 50)
        elseif CFG.AutoFarm then
            statStatus.Text = "สถานะ: 🔍 กำลังสแกน..."
            statStatus.TextColor3 = Color3.fromRGB(100, 160, 255)
        else
            statStatus.Text = "สถานะ: ⏸ รอคำสั่ง"
            statStatus.TextColor3 = Color3.fromRGB(150, 150, 150)
        end
        
        wait(1)
    end
end)

-- กดปุ่มเพื่อซ่อน/แสดง GUI
UserInputService.InputBegan:Connect(function(input, processed)
    if processed then return end
    if input.KeyCode == CFG.ToggleKey then
        MainFrame.Visible = not MainFrame.Visible
    end
end)

-- ═══════════════════════════════════════════
-- ลูปหลัก
-- ═══════════════════════════════════════════
print("═══════════════════════════════════════")
print("  TWW ฟาร์มแร่อัตโนมัติ v1.0 — cook45 × clack")
print("  กด RightShift เพื่อซ่อน/แสดงเมนู")
print("═══════════════════════════════════════")

spawn(function()
    while isRunning do
        if CFG.AutoFarm and not isMining and not isSelling and HRP and HRP.Parent then
            -- เช็คว่าควรไปขายหรือยัง
            local oreCount = countOresInBackpack()
            
            if oreCount >= CFG.SellThreshold and CFG.AutoSell then
                sellOres()
            else
                -- หาแร่ที่ใกล้ที่สุด
                local ores = scanForOres()
                
                if #ores > 0 then
                    statStatus.Text = "สถานะ: ⛏ เจอแร่ " .. #ores .. " ก้อน"
                    mineNode(ores[1])
                else
                    -- ไม่เจอแร่ รอรีสปอว์น
                    statStatus.Text = "สถานะ: ❌ ไม่เจอแร่ใกล้ๆ (รอ)"
                    wait(3 + math.random() * 2)
                end
            end
        end
        
        wait(CFG.LoopDelay)
    end
end)

-- ทำความสะอาดเมื่อหยุดสคริปต์
game:GetService("Players").PlayerRemoving:Connect(function(player)
    if player == LP then
        isRunning = false
        clearESP()
    end
end)
