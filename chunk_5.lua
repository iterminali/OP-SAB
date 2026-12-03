
if _G.__crashduelsLoaded then return end
_G.__crashduelsLoaded = true

repeat task.wait() until game:IsLoaded()

do
    local lightingService = game:GetService("Lighting")
    local terrainService = workspace:FindFirstChildOfClass("Terrain") or workspace.Terrain

    pcall(function()
        lightingService.GlobalShadows = false
        lightingService.FogEnd = 10000000000
        lightingService.FogStart = 0
        lightingService.EnvironmentDiffuseScale = 0.5
        lightingService.EnvironmentSpecularScale = 0.5

        terrainService.Decoration = false
        terrainService.WaterWaveSize = 0
        terrainService.WaterWaveSpeed = 0
        terrainService.WaterReflectance = 0
    end)

    for _, effect in ipairs(lightingService:GetChildren()) do
        if effect:IsA("BlurEffect")
            or (effect:IsA("SunRaysEffect") and effect.Name ~= "AceShinySunRays")
            or effect:IsA("DepthOfFieldEffect") then
            pcall(function() effect.Enabled = false end)
        end
    end

    -- Also disable these effects if the game adds them after startup.
    lightingService.ChildAdded:Connect(function(effect)
        if effect:IsA("BlurEffect")
            or effect:IsA("SunRaysEffect")
            or effect:IsA("DepthOfFieldEffect") then
            pcall(function() effect.Enabled = false end)
        end
    end)

end


local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local LP = Players.LocalPlayer

local mt = getrawmetatable(game)
local oldIdx, oldNewIdx
local spoofedVelocity = Vector3.zero

-- =====================================================
--  LÓGICA: ANTI DROP (spoof velocidad)
-- =====================================================
local function startAntiDrop()
    if not mt then return end
    oldIdx = mt.__index
    oldNewIdx = mt.__newindex
    setreadonly(mt, false)
    mt.__index = newcclosure(function(self, key)
        if not checkcaller() and (key == "AssemblyLinearVelocity" or key == "Velocity") and
           typeof(self) == "Instance" and self:IsA("BasePart") and self.Name == "HumanoidRootPart" and
           self:IsDescendantOf(LP.Character) then
            return spoofedVelocity
        end
        return oldIdx(self, key)
    end)
    mt.__newindex = newcclosure(function(self, key, value)
        if not checkcaller() and (key == "AssemblyLinearVelocity" or key == "Velocity") and
           typeof(self) == "Instance" and self:IsA("BasePart") and self.Name == "HumanoidRootPart" and
           self:IsDescendantOf(LP.Character) then
            spoofedVelocity = value
            return
        end
        return oldNewIdx(self, key, value)
    end)
    setreadonly(mt, true)
end

-- =====================================================
--  INICIALIZAR (se activa solo)
-- =====================================================
-- Disabled: CrashDuels owns the single active speed controller.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local HS = game:GetService("HttpService")
local SoundService = game:GetService("SoundService")
local player = Players.LocalPlayer
local PlayerGui = player:WaitForChild("PlayerGui")

repeat task.wait() until game:IsLoaded()

local introEnabled = true
local INTRO_SONGS = {
    ["2pac"]         = {url="https://mp3tourl.com/audio/1794486859903-87d2f2a2-2e62-4aa5-bbe7-be97e38b971c.mp3", file="Crash DuelsIntro_2pac_v2.mp3", title="2PAC"},
    ["Phantom"]      = {url="https://files.catbox.moe/2a7jyx.mp3", file="Crash DuelsIntro_Phantom.mp3", title="PHANTOM"},
    ["Song 1"]       = {url="https://files.catbox.moe/zxqfnf.mp3", file="Crash DuelsIntro_Song1.mp3", title="SONG 1"},
    ["Song 2"]       = {url="https://files.catbox.moe/qhpfe5.mp3", file="Crash DuelsIntro_Song2.mp3", title="SONG 2"},
    ["Song 3"]       = {url="https://files.catbox.moe/o1sv1e.mp3", file="Crash DuelsIntro_Song3.mp3", title="SONG 3"},
    ["For my girl"] = {url="https://mp3tourl.com/audio/1794486837607-40ea6fe8-4395-4428-ba8d-fd251563545f.mp3", file="Crash DuelsIntro_ForMyGirl.mp3", title="FOR MY GIRL"},
    ["The kill"]    = {url="https://mp3tourl.com/audio/1794486782591-bc8d6a46-301a-4775-8d2f-b4e6ac45676f.mp3", file="Crash DuelsIntro_TheKill.mp3", title="THE KILL"},
}
local INTRO_SONG_ORDER = {"2pac", "Phantom", "Song 1", "Song 2", "Song 3", "For my girl", "The kill"}
local introSongName = "2pac"
_G._crashduelsIntroSongName = introSongName

_G._crashduelsIntroMusic = _G._crashduelsIntroMusic or {sound=nil, volume=0.75, status="READY"}
_G._crashduelsIntroSongCache = _G._crashduelsIntroSongCache or {}
_G._crashduelsIntroSongCache["2pac"] = nil -- force the replacement 2pac URL/file to load
_G._crashduelsIntroSongToken = _G._crashduelsIntroSongToken or 0

local function introGetAssetFunction()
    if type(getcustomasset) == "function" then return getcustomasset end
    if type(getsynasset) == "function" then return getsynasset end
    return nil
end

local function introFetchBytes(url)
    local body = nil

    -- First use the same HttpGet method as the supplied intro.
    local ok, result = pcall(function()
        return game:HttpGet(url)
    end)
    if ok and type(result) == "string" and #result > 1000 then
        body = result
    end

    -- Some executors handle Catbox redirects more reliably through request().
    if not body then
        local req = nil
        if type(request) == "function" then
            req = request
        elseif type(http_request) == "function" then
            req = http_request
        elseif type(syn) == "table" and type(syn.request) == "function" then
            req = syn.request
        end

        if req then
            local rok, response = pcall(function()
                return req({Url=url, Method="GET"})
            end)
            if rok and type(response) == "table" then
                local candidate = response.Body or response.body
                local status = tonumber(response.StatusCode or response.Status or 200)
                if type(candidate) == "string" and #candidate > 1000 and status >= 200 and status < 400 then
                    body = candidate
                end
            end
        end
    end

    return body
end

_G.crashduelsGetIntroSongAsset = function(songName)
    local entry = INTRO_SONGS[songName]
    if not entry then return nil, "Unknown song" end

    local assetFn = introGetAssetFunction()
    if not assetFn then
        return nil, "Executor missing getcustomasset/getsynasset"
    end

    local cached = _G._crashduelsIntroSongCache[songName]
    if cached then return cached end

    local asset = nil
    if type(isfile) == "function" then
        local exists = false
        pcall(function() exists = isfile(entry.file) end)
        if exists then
            local ok, value = pcall(function() return assetFn(entry.file) end)
            if ok and type(value) == "string" and value ~= "" then
                asset = value
            end
        end
    end

    if not asset then
        if type(writefile) ~= "function" then
            return nil, "Executor missing writefile"
        end

        local bytes = introFetchBytes(entry.url)
        if not bytes then
            return nil, "Download failed: HttpGet/request returned no MP3 data"
        end

        local wrote, writeErr = pcall(function()
            writefile(entry.file, bytes)
        end)
        if not wrote then
            return nil, "writefile failed: " .. tostring(writeErr)
        end

        local loaded, value = pcall(function()
            return assetFn(entry.file)
        end)
        if loaded and type(value) == "string" and value ~= "" then
            asset = value
        else
            return nil, "Could not create local audio asset: " .. tostring(value)
        end
    end

    _G._crashduelsIntroSongCache[songName] = asset
    return asset
end

_G.crashduelsStopIntroSong = function()
    _G._crashduelsIntroSongToken = (_G._crashduelsIntroSongToken or 0) + 1
    local state = _G._crashduelsIntroMusic
    local oldSound = state and state.sound
    if state then state.sound = nil end
    if oldSound then
        pcall(function() oldSound:Stop() end)
        pcall(function() oldSound:Destroy() end)
    end
end

_G.crashduelsPlayIntroSong = function(songName, preview)
    songName = songName or _G._crashduelsIntroSongName or "The kill"
    if not INTRO_SONGS[songName] then return false end

    _G.crashduelsStopIntroSong()
    local token = _G._crashduelsIntroSongToken
    local state = _G._crashduelsIntroMusic
    state.status = "DOWNLOADING"
    if _G.crashduelsIntroMusicStatus then
        pcall(_G.crashduelsIntroMusicStatus, state.status, songName)
    end

    task.spawn(function()
        local asset, assetErr = _G.crashduelsGetIntroSongAsset(songName)
        if token ~= _G._crashduelsIntroSongToken then return end
        if not asset then
            state.status = "ERROR: " .. tostring(assetErr)
            warn("[Crash Duels Intro Audio] " .. tostring(assetErr))
            if _G.crashduelsIntroMusicStatus then
                pcall(_G.crashduelsIntroMusicStatus, state.status, songName)
            end
            return
        end

        local snd
        local ok, err = pcall(function()
            snd = Instance.new("Sound")
            snd.Name = preview and "Crash DuelsIntroPreview" or "Crash DuelsIntroMusic"
            snd.SoundId = asset
            snd.Volume = 0
            snd.Looped = false
            snd.Parent = SoundService
            state.sound = snd

            -- Preload before playback so the first seconds are not silently skipped.
            local ContentProvider = game:GetService("ContentProvider")
            pcall(function() ContentProvider:PreloadAsync({snd}) end)
            if token ~= _G._crashduelsIntroSongToken then
                snd:Destroy()
                return
            end

            snd.Volume = state.volume or 0.75
            snd:Play()
        end)

        if not ok then
            state.status = "ERROR: " .. tostring(err)
            warn("[Crash Duels Intro Audio] Playback failed: " .. tostring(err))
            if snd then pcall(function() snd:Destroy() end) end
            if _G.crashduelsIntroMusicStatus then
                pcall(_G.crashduelsIntroMusicStatus, state.status, songName)
            end
            return
        end

        if token ~= _G._crashduelsIntroSongToken then
            if snd then pcall(function() snd:Stop(); snd:Destroy() end) end
            return
        end

        -- Wait briefly for Roblox to confirm that the local asset is playing.
        local deadline = os.clock() + 5
        while snd and snd.Parent and not snd.IsLoaded and os.clock() < deadline do
            task.wait(0.1)
        end

        if snd and snd.Parent and (snd.IsPlaying or snd.PlaybackState == Enum.PlaybackState.Playing) then
            state.status = "NOW PLAYING"
        elseif snd and snd.Parent then
            state.status = "PLAY REQUEST SENT"
        else
            state.status = "AUDIO STOPPED"
        end

        if _G.crashduelsIntroMusicStatus then
            pcall(_G.crashduelsIntroMusicStatus, state.status, songName)
        end

        if preview then
            task.delay(7, function()
                if token == _G._crashduelsIntroSongToken and state.sound == snd then
                    pcall(function()
                        TweenService:Create(snd, TweenInfo.new(0.65), {Volume=0}):Play()
                    end)
                    task.delay(0.7, function()
                        if state.sound == snd then
                            state.sound = nil
                            pcall(function() snd:Stop(); snd:Destroy() end)
                        end
                    end)
                end
            end)
        end
    end)

    return true
end

local function runIntro()
    if not introEnabled then return end

    local old = PlayerGui:FindFirstChild("Crash Duels")
    if old then old:Destroy() end

    local imageId = "rbxassetid://105126850840429"
    local introDuration = 7
    local introStartedAt = os.clock()

    local introActive, introFinished = true, false
    local skipAvailable, isFadingOut = false, false
    local introSound = nil
    local BPM = 100
    local BEAT = 60 / BPM

    local gui = Instance.new("ScreenGui")
    gui.Name = "Crash Duels"
    gui.IgnoreGuiInset = true
    gui.ResetOnSpawn = false
    gui.DisplayOrder = 999999
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.Parent = PlayerGui

    local background = Instance.new("Frame")
    background.Size = UDim2.fromScale(1, 1)
    background.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    background.BackgroundTransparency = 1
    background.BorderSizePixel = 0
    background.ClipsDescendants = true
    background.Parent = gui

    local image = Instance.new("ImageLabel")
    image.Size = UDim2.fromScale(1, 1)
    image.BackgroundTransparency = 1
    image.Image = imageId
    image.ImageTransparency = 1
    image.Visible = false
    image.ScaleType = Enum.ScaleType.Crop
    image.ZIndex = 1
    image.Parent = background

    local dark = Instance.new("Frame")
    dark.Size = UDim2.fromScale(1, 1)
    dark.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    dark.BackgroundTransparency = 1
    dark.BorderSizePixel = 0
    dark.ZIndex = 2
    dark.Parent = background

    local skipText = Instance.new("TextLabel")
    skipText.AnchorPoint = Vector2.new(0.5, 0.5)
    skipText.Position = UDim2.fromScale(0.5, 0.92)
    skipText.Size = UDim2.fromOffset(200, 30)
    skipText.BackgroundTransparency = 1
    skipText.Text = "CLICK TO SKIP"
    skipText.TextColor3 = Color3.fromRGB(255, 255, 255)
    skipText.TextTransparency = 1
    skipText.TextSize = 14
    skipText.Font = Enum.Font.GothamBold
    skipText.ZIndex = 500
    skipText.Visible = false
    skipText.Parent = background

    local flash = Instance.new("Frame")
    flash.Size = UDim2.fromScale(1, 1)
    flash.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    flash.BackgroundTransparency = 1
    flash.BorderSizePixel = 0
    flash.ZIndex = 400
    flash.Parent = background

    local introTitle = Instance.new("TextLabel")
    introTitle.AnchorPoint = Vector2.new(0.5, 0.5)
    introTitle.Position = UDim2.fromScale(0.5, 0.5)
    introTitle.Size = UDim2.fromScale(1.1, 0.22)
    introTitle.BackgroundTransparency = 1
    introTitle.Text = "CRASH DUELS"
    introTitle.TextColor3 = Color3.fromRGB(255, 145, 75)
    introTitle.TextTransparency = 0
    introTitle.TextScaled = true
    introTitle.Font = Enum.Font.GothamBlack
    introTitle.ZIndex = 20
    introTitle.Parent = background

    local titleStroke = Instance.new("UIStroke")
    titleStroke.Color = Color3.fromRGB(0, 0, 0)
    titleStroke.Thickness = 3
    titleStroke.Transparency = 0
    titleStroke.Parent = introTitle

    local introSubtitle = Instance.new("TextLabel")
    introSubtitle.AnchorPoint = Vector2.new(0.5, 0.5)
    introSubtitle.Position = UDim2.fromScale(0.5, 0.59)
    introSubtitle.Size = UDim2.fromScale(0.6, 0.05)
    introSubtitle.BackgroundTransparency = 1
    introSubtitle.Text = "DUELS"
    introSubtitle.TextColor3 = Color3.fromRGB(205, 205, 205)
    introSubtitle.TextTransparency = 1
    introSubtitle.TextScaled = true
    introSubtitle.Font = Enum.Font.GothamBold
    introSubtitle.ZIndex = 20
    introSubtitle.Parent = background

    -- Visible player card: selected song, actual playback status and live level bars.
    local musicCard = Instance.new("Frame")
    musicCard.AnchorPoint = Vector2.new(0.5, 0.5)
    musicCard.Position = UDim2.fromScale(0.5, 0.79)
    musicCard.Size = UDim2.fromOffset(310, 74)
    musicCard.BackgroundColor3 = Color3.fromRGB(12, 18, 28)
    musicCard.BackgroundTransparency = 0.18
    musicCard.BorderSizePixel = 0
    musicCard.ZIndex = 30
    musicCard.Parent = background
    Instance.new("UICorner", musicCard).CornerRadius = UDim.new(0, 12)
    local cardStroke = Instance.new("UIStroke")
    cardStroke.Color = Color3.fromRGB(255, 119, 42)
    cardStroke.Transparency = 0.35
    cardStroke.Thickness = 1
    cardStroke.Parent = musicCard

    local musicIcon = Instance.new("ImageLabel")
    musicIcon.Position = UDim2.fromOffset(10, 16)
    musicIcon.Size = UDim2.fromOffset(42, 42)
    musicIcon.BackgroundTransparency = 1
    musicIcon.Image = "rbxassetid://105126850840429"
    musicIcon.ImageTransparency = 0
    musicIcon.ScaleType = Enum.ScaleType.Crop
    musicIcon.ZIndex = 31
    musicIcon.Parent = musicCard
    Instance.new("UICorner", musicIcon).CornerRadius = UDim.new(0, 9)

    local musicName = Instance.new("TextLabel")
    musicName.Position = UDim2.fromOffset(62, 8)
    musicName.Size = UDim2.new(1, -74, 0, 24)
    musicName.BackgroundTransparency = 1
    musicName.Text = INTRO_SONGS[introSongName].title
    musicName.TextColor3 = Color3.fromRGB(255, 255, 255)
    musicName.Font = Enum.Font.GothamBlack
    musicName.TextSize = 14
    musicName.TextXAlignment = Enum.TextXAlignment.Left
    musicName.ZIndex = 31
    musicName.Parent = musicCard

    local musicStatus = Instance.new("TextLabel")
    musicStatus.Position = UDim2.fromOffset(62, 31)
    musicStatus.Size = UDim2.new(1, -142, 0, 18)
    musicStatus.BackgroundTransparency = 1
    musicStatus.Text = "PREPARING AUDIO..."
    musicStatus.TextColor3 = Color3.fromRGB(255, 174, 112)
    musicStatus.Font = Enum.Font.GothamBold
    musicStatus.TextSize = 10
    musicStatus.TextXAlignment = Enum.TextXAlignment.Left
    musicStatus.TextTruncate = Enum.TextTruncate.AtEnd
    musicStatus.ZIndex = 31
    musicStatus.Parent = musicCard

    local musicTime = Instance.new("TextLabel")
    musicTime.Position = UDim2.new(1, -72, 0, 31)
    musicTime.Size = UDim2.fromOffset(62, 18)
    musicTime.BackgroundTransparency = 1
    musicTime.Text = "0:07"
    musicTime.TextColor3 = Color3.fromRGB(225, 235, 245)
    musicTime.Font = Enum.Font.GothamBold
    musicTime.TextSize = 11
    musicTime.TextXAlignment = Enum.TextXAlignment.Right
    musicTime.ZIndex = 31
    musicTime.Parent = musicCard

    local levelBack = Instance.new("Frame")
    levelBack.Position = UDim2.new(0, 62, 1, -11)
    levelBack.Size = UDim2.new(1, -74, 0, 4)
    levelBack.BackgroundColor3 = Color3.fromRGB(80, 100, 120)
    levelBack.BackgroundTransparency = 0.35
    levelBack.BorderSizePixel = 0
    levelBack.ZIndex = 31
    levelBack.Parent = musicCard
    Instance.new("UICorner", levelBack).CornerRadius = UDim.new(1, 0)

    local levelFill = Instance.new("Frame")
    levelFill.Size = UDim2.new(1, 0, 1, 0)
    levelFill.BackgroundColor3 = Color3.fromRGB(255, 119, 42)
    levelFill.BorderSizePixel = 0
    levelFill.ZIndex = 32
    levelFill.Parent = levelBack
    Instance.new("UICorner", levelFill).CornerRadius = UDim.new(1, 0)

    local function updateMusicStatus(status, songName)
        if not musicStatus or not musicStatus.Parent then return end
        if songName and INTRO_SONGS[songName] then
            musicName.Text = INTRO_SONGS[songName].title
        end
        musicStatus.Text = tostring(status or "READY"):upper()
        if string.find(musicStatus.Text, "ERROR", 1, true) then
            musicStatus.TextColor3 = Color3.fromRGB(255, 110, 110)
        else
            musicStatus.TextColor3 = Color3.fromRGB(255, 174, 112)
        end
    end
    _G.crashduelsIntroMusicStatus = updateMusicStatus
    _G.crashduelsIntroSongRefresh = function()
        if musicName and musicName.Parent and INTRO_SONGS[introSongName] then
            musicName.Text = INTRO_SONGS[introSongName].title
        end
    end

    local function flashEffect()
        if not flash or not flash.Parent then return end
        flash.BackgroundTransparency = 0
        TweenService:Create(flash, TweenInfo.new(0.15, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
            BackgroundTransparency = 1
        }):Play()
    end

    local function fadeOutAndFinish()
        if isFadingOut then return end
        isFadingOut = true
        introActive = false
        flashEffect()
        task.wait(0.1)

        local fadeTime = 1.0
        local fadeTargets = {
            {introTitle, {TextTransparency=1}},
            {titleStroke, {Transparency=1}},
            {introSubtitle, {TextTransparency=1}},
            {skipText, {TextTransparency=1}},
            {image, {ImageTransparency=1}},
            {dark, {BackgroundTransparency=1}},
            {background, {BackgroundTransparency=1}},
            {musicCard, {BackgroundTransparency=1}},
            {musicIcon, {ImageTransparency=1}},
            {musicName, {TextTransparency=1}},
            {musicStatus, {TextTransparency=1}},
            {musicTime, {TextTransparency=1}},
            {levelBack, {BackgroundTransparency=1}},
            {levelFill, {BackgroundTransparency=1}},
            {cardStroke, {Transparency=1}},
        }
        for _, item in ipairs(fadeTargets) do
            pcall(function()
                TweenService:Create(item[1], TweenInfo.new(fadeTime, Enum.EasingStyle.Quint, Enum.EasingDirection.In), item[2]):Play()
            end)
        end

        local snd = _G._crashduelsIntroMusic and _G._crashduelsIntroMusic.sound
        if snd and snd.Parent then
            pcall(function()
                TweenService:Create(snd, TweenInfo.new(fadeTime), {Volume=0}):Play()
            end)
        end
        task.wait(fadeTime + 0.15)
        if _G.crashduelsStopIntroSong then _G.crashduelsStopIntroSong() end
        _G.crashduelsIntroMusicStatus = nil
        if gui and gui.Parent then gui:Destroy() end
        introFinished = true
    end

    local function onAnyInput()
        if skipAvailable and introActive and not isFadingOut then
            fadeOutAndFinish()
        end
    end

    task.spawn(function()
        _G.crashduelsPlayIntroSong(introSongName, false)
    end)

    task.spawn(function()
        task.wait(3)
        if introActive then
            skipText.Visible = true
            skipAvailable = true
            TweenService:Create(skipText, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
                TextTransparency=0
            }):Play()
        end
    end)

    local inputService = UIS
    local inputConnection = inputService.InputBegan:Connect(function(input, gameProcessed)
        if gameProcessed then return end
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch
            or input.UserInputType == Enum.UserInputType.Keyboard then
            onAnyInput()
        end
    end)

    -- No full-screen intro background/image: keep the intro transparent.
    TweenService:Create(musicCard, TweenInfo.new(0.6, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
        Position=UDim2.fromScale(0.5, 0.77)
    }):Play()

    task.spawn(function()
        while introActive and gui.Parent do
            local remaining = math.max(0, introDuration - (os.clock() - introStartedAt))
            local fraction = math.clamp(remaining / introDuration, 0, 1)
            levelFill.Size = UDim2.new(fraction, 0, 1, 0)
            musicTime.Text = string.format("0:%02d", math.ceil(remaining))
            if remaining <= 0 then break end
            task.wait(0.05)
        end
    end)

    task.spawn(function()
        while introActive and gui.Parent do
            flash.BackgroundTransparency = 0.82
            TweenService:Create(flash, TweenInfo.new(0.12, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
                BackgroundTransparency=1
            }):Play()
            local snd = _G._crashduelsIntroMusic and _G._crashduelsIntroMusic.sound
            if snd and snd.Parent then
                if snd.IsPlaying then
                    updateMusicStatus("NOW PLAYING", introSongName)
                end
            end
            task.wait(BEAT)
        end
    end)

    task.delay(1.5, function()
        if not introActive then return end
        TweenService:Create(introSubtitle, TweenInfo.new(0.6, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
            TextTransparency=0
        }):Play()
    end)

    task.delay(2.5, function()
        if not introActive then return end
        for _ = 1, 18 do
            if not introActive then return end
            introTitle.Position = UDim2.fromScale(
                0.5 + math.random(-8,8)/1000,
                0.5 + math.random(-8,8)/1000
            )
            task.wait(0.025)
        end
        if introTitle and introTitle.Parent then
            introTitle.Position = UDim2.fromScale(0.5, 0.5)
        end
    end)

    task.delay(introDuration, function()
        if introActive and not isFadingOut then fadeOutAndFinish() end
    end)

    while not introFinished do task.wait(0.1) end
    if inputConnection then pcall(function() inputConnection:Disconnect() end) end
end

local SKY_TAG = "crashduelsSkyTheme"
local currentSkyTheme = "Off"
local SKY_PRESETS = {
    ["Off"]={kind="off"},
    ["Night"]={clock=22,brightness=2,ambient={110,100,130},outAmb={120,110,140},sky={stars=4000,moon=18,sun=0,moonTex=true},atm={dens=0.45,color={120,60,180},decay={60,20,100},glare=0.5,haze=1.2}},
    ["Aurora"]={clock=14,brightness=3,ambient={150,120,150},outAmb={160,130,150},atm={dens=0.55,color={255,80,200},decay={255,20,150},glare=2.5,haze=3},clouds={cover=0.7,dens=0.7,color={255,240,250}}},
    ["Sunset"]={clock=17.2,brightness=2.5,ambient={170,120,100},outAmb={180,130,110},sky={stars=0,sun=25,moon=0},atm={dens=0.5,color={255,130,60},decay={255,80,30},glare=2,haze=2.5},clouds={cover=0.55,dens=0.55,color={255,200,140}}},
    ["Galaxy"]={clock=0,brightness=1.5,ambient={70,60,100},outAmb={80,70,110},sky={stars=10000,moon=30,sun=0},atm={dens=0.15,color={40,20,80},decay={20,10,50},glare=0.3,haze=0.5}},
    ["Cyber"]={clock=21,brightness=2.2,ambient={90,130,170},outAmb={100,140,180},sky={stars=2000,moon=12},atm={dens=0.4,color={0,200,255},decay={150,0,255},glare=2,haze=2},clouds={cover=0.4,dens=0.6,color={100,200,255}}},
    ["Candy"]={clock=12.5,brightness=3.4,ambient={220,170,210},outAmb={230,180,220},sky={sun=12,stars=0},atm={dens=0.35,color={255,170,230},decay={170,200,255},glare=1.8,haze=1.7},clouds={cover=0.65,dens=0.45,color={255,235,250}}},
    ["Sakura"]={clock=11,brightness=3.5,ambient={170,150,160},outAmb={180,160,170},sky={sun=8},atm={dens=0.3,color={255,200,220},decay={255,170,200},glare=1,haze=1.5},clouds={cover=0.6,dens=0.4,color={255,250,252}}},
    ["Pink Night"]={clock=23,brightness=2.2,ambient={120,60,110},outAmb={140,70,120},sky={stars=5000,moon=22,sun=0,moonTex=true},atm={dens=0.5,color={255,80,180},decay={140,30,100},glare=0.7,haze=1.4},clouds={cover=0.3,dens=0.5,color={180,90,150}}},
    ["Blood Moon"]={clock=22.5,brightness=1.6,ambient={130,40,40},outAmb={150,50,50},sky={stars=1500,moon=28,sun=0,moonTex=true},atm={dens=0.6,color={220,30,30},decay={120,10,10},glare=1.4,haze=2},clouds={cover=0.5,dens=0.7,color={120,30,30}}},
    ["Emerald Dawn"]={clock=6.5,brightness=2.8,ambient={130,170,140},outAmb={140,180,150},sky={sun=18,moon=0,stars=0},atm={dens=0.4,color={80,200,140},decay={40,150,90},glare=1.8,haze=2.2},clouds={cover=0.5,dens=0.5,color={200,255,220}}},
    ["Volcanic"]={clock=19,brightness=2,ambient={180,80,40},outAmb={200,90,50},sky={stars=200,sun=12,moon=0},atm={dens=0.75,color={255,60,0},decay={180,20,0},glare=3,haze=3.5},clouds={cover=0.8,dens=0.9,color={120,40,20}}},
    ["Arctic"]={clock=9,brightness=3.2,ambient={200,220,235},outAmb={210,230,245},sky={sun=10,stars=0,moon=0},atm={dens=0.3,color={180,220,255},decay={140,200,240},glare=1.5,haze=1.8},clouds={cover=0.7,dens=0.6,color={250,253,255}}},
    ["Midnight Ocean"]={clock=1.5,brightness=1.7,ambient={60,90,130},outAmb={70,100,140},sky={stars=6000,moon=24,sun=0,moonTex=true},atm={dens=0.5,color={20,60,140},decay={10,30,90},glare=0.6,haze=1.5}},
    ["Vaporwave"]={clock=19.5,brightness=2.4,ambient={180,120,200},outAmb={190,130,210},sky={stars=1000,moon=14},atm={dens=0.45,color={255,100,220},decay={120,60,255},glare=2.2,haze=2.4},clouds={cover=0.55,dens=0.55,color={200,150,255}}},
    ["Toxic"]={clock=13,brightness=2.5,ambient={140,180,80},outAmb={150,190,90},atm={dens=0.55,color={100,220,40},decay={60,150,20},glare=1.8,haze=2.6},clouds={cover=0.65,dens=0.7,color={180,255,120}}},
    ["Solar Eclipse"]={clock=12,brightness=0.9,ambient={50,40,60},outAmb={60,50,70},sky={stars=3500,sun=22,moon=0},atm={dens=0.5,color={255,140,40},decay={30,20,40},glare=2.8,haze=1.8}},
    ["Hellscape"]={clock=18,brightness=1.8,ambient={200,60,30},outAmb={220,70,40},sky={stars=100,sun=30,moon=0},atm={dens=0.85,color={255,30,0},decay={120,0,0},glare=3.5,haze=4},clouds={cover=0.95,dens=0.95,color={80,20,10}}},
    ["Heaven"]={clock=12,brightness=4,ambient={240,235,210},outAmb={250,245,220},sky={sun=16,moon=0,stars=0},atm={dens=0.25,color={255,250,220},decay={255,240,200},glare=3,haze=1.5},clouds={cover=0.85,dens=0.5,color={255,255,255}}},
    ["Storm"]={clock=15,brightness=1.4,ambient={90,90,110},outAmb={100,100,120},sky={stars=0,sun=6,moon=0},atm={dens=0.65,color={80,90,120},decay={40,50,80},glare=0.5,haze=3},clouds={cover=0.95,dens=0.95,color={60,65,80}}},
    ["Sunrise"]={clock=6.2,brightness=2.8,ambient={220,180,130},outAmb={230,190,140},sky={sun=22,stars=0,moon=0},atm={dens=0.45,color={255,180,100},decay={255,140,80},glare=2.4,haze=2.2},clouds={cover=0.4,dens=0.4,color={255,220,180}}},
    ["Deep Space"]={clock=0,brightness=1,ambient={30,25,50},outAmb={40,35,60},sky={stars=15000,moon=0,sun=0},atm={dens=0.08,color={15,5,40},decay={5,0,20},glare=0.2,haze=0.3}},
    ["Lavender Dream"]={clock=18.5,brightness=2.6,ambient={180,160,220},outAmb={190,170,230},sky={stars=800,moon=16,sun=0},atm={dens=0.4,color={200,160,255},decay={160,120,220},glare=1.4,haze=1.8},clouds={cover=0.55,dens=0.5,color={220,200,255}}},
    ["Inferno"]={clock=17.5,brightness=2.2,ambient={220,100,40},outAmb={235,110,50},sky={sun=26,moon=0,stars=0},atm={dens=0.6,color={255,90,20},decay={200,40,0},glare=3,haze=3.2},clouds={cover=0.7,dens=0.7,color={200,80,40}}},
    ["Mint Sky"]={clock=10,brightness=3.2,ambient={180,230,210},outAmb={190,240,220},sky={sun=10},atm={dens=0.32,color={150,255,210},decay={100,220,180},glare=1.6,haze=1.6},clouds={cover=0.55,dens=0.45,color={240,255,250}}},
}
local SkyOrder={"Off","Arctic","Solar Eclipse","Lavender Dream","Mint Sky","Cyber","Candy"}
local function candyColor(rgb) return Color3.fromRGB(rgb[1],rgb[2],rgb[3]) end
local function CandyApplyCustomSky(mode)
    for _,child in ipairs(Lighting:GetChildren()) do if child:GetAttribute(SKY_TAG) then pcall(function() child:Destroy() end) end end
    local terrain=workspace:FindFirstChildOfClass("Terrain")
    if terrain then for _,child in ipairs(terrain:GetChildren()) do if child:GetAttribute(SKY_TAG) then pcall(function() child:Destroy() end) end end end
    local preset=SKY_PRESETS[mode]
    if not preset or preset.kind=="off" then Lighting.ClockTime=14;Lighting.Brightness=2;Lighting.OutdoorAmbient=Color3.fromRGB(127,127,127);Lighting.Ambient=Color3.fromRGB(127,127,127);Lighting.FogEnd=100000;Lighting.GlobalShadows=true;return end
    Lighting.FogStart=0;Lighting.FogEnd=100000;Lighting.FogColor=Color3.fromRGB(200,200,200);Lighting.ColorShift_Top=Color3.fromRGB(0,0,0);Lighting.ColorShift_Bottom=Color3.fromRGB(0,0,0);Lighting.GlobalShadows=true
    Lighting.ClockTime=preset.clock or 14;Lighting.Brightness=preset.brightness or 2
    if preset.outAmb then Lighting.OutdoorAmbient=candyColor(preset.outAmb) end
    if preset.ambient then Lighting.Ambient=candyColor(preset.ambient) end
    if preset.sky then
        local skyInst=Instance.new("Sky");skyInst:SetAttribute(SKY_TAG,true)
        if preset.sky.stars then skyInst.StarCount=preset.sky.stars end
        if preset.sky.moon then skyInst.MoonAngularSize=preset.sky.moon end
        if preset.sky.sun then skyInst.SunAngularSize=preset.sky.sun end
        if preset.sky.moonTex then skyInst.MoonTextureId="rbxasset://sky/moon.jpg" end
        skyInst.Parent=Lighting
    end
    if preset.atm then
        local atm=Instance.new("Atmosphere");atm:SetAttribute(SKY_TAG,true)
        atm.Density=preset.atm.dens or 0.3;atm.Color=candyColor(preset.atm.color);atm.Decay=candyColor(preset.atm.decay);atm.Glare=preset.atm.glare or 1;atm.Haze=preset.atm.haze or 1;atm.Parent=Lighting
    end
    if preset.clouds and terrain then
        local clouds=Instance.new("Clouds");clouds:SetAttribute(SKY_TAG,true)
        clouds.Cover=preset.clouds.cover or 0.5;clouds.Density=preset.clouds.dens or 0.5;clouds.Color=candyColor(preset.clouds.color);clouds.Parent=terrain
    end
end

local function applyImpulseForVelocity(hrp, desiredVelocity)
    if not hrp then return end
    local mass = hrp.AssemblyMass
    local currentVel = hrp.Velocity
    local impulse = (desiredVelocity - currentVel) * mass
    hrp:ApplyImpulse(impulse)
end

local function applyImpulseZero(hrp)
    if not hrp then return end
    local mass = hrp.AssemblyMass
    local currentVel = hrp.Velocity
    hrp:ApplyImpulse(-currentVel * mass)
end

local TS=TweenService
local LP=Players.LocalPlayer

local NS = 59
local CS = 30
local LAGGER_SPEED = 15
local LAGGER_CARRY_SPEED = 24.5
local carrySpeedActive = false
local laggerModeEnabled = false
local autoCarryEnabled = false

local antiRagdollEnabled=false
local infJumpEnabled=false
local infJumpMode="HOLD"
local setInfJumpModeVisual=nil
local medusaCounterEnabled=false
local batCounterEnabled=false
local medusaDebounce=false
local medusaLastUsed=0
local dropActive=false
local autoLeftEnabled=false
local autoRightEnabled=false
local autoLeftSetVisual=nil
local autoRightSetVisual=nil
local speedLabel=nil
local autoBatEnabled=false
local autoSwingEnabled=false
local autoMedusaEnabled=false
local autoBatSetVisual=nil
local resetAutoBatMotion=nil
local setBatCounterVisual=nil
local startBatCounter,stopBatCounter
local antiLagEnabled=false
local fpsBoostApi={}
local fpsBoostEnabled=false
local fpsBoostWanted=false
local fpsBoostConn=nil
local fpsBoostLightingConn=nil
local fpsBoostOriginalObjects=setmetatable({}, {__mode="k"})
local fpsBoostOriginalLighting=nil
local fpsBoostOriginalTerrain=nil
local setFPSBoostVisual=nil
local removeAccessoriesEnabled=false
local shinyGraphicsEnabled=false
local antiLagDescConn=nil
local stretchRezEnabled=false
local stretchRezConn=nil
local setStretchRezVisual=nil
local setAutoMedusaVisual=nil
local setAutoSwingVisual=nil
local setShinyGraphicsVisual=nil
local _anyKeyListening=false
local autoTPEnabled=false
local autoTPHeight=20
local autoTPConn=nil
local setAutoTPVisual=nil
local cursedResetRemote=nil
local CURSED_RESET_GUID="f888ee6e-c86d-46e1-93d7-0639d6635d42"
local mobileButtonsEnabled=true
local mobileButtonsLocked=true
local mobileButtonsSize = 64
local statsBarSize = 100
local circleButtonsEnabled=false
local mobBtnRefs={}
local mobGuiRef=nil
local fovValue=80
local displayMode="DEFAULT"
local stretchRezValue=0.70
local fovOptions={80,120,180}
local fovIndex=1
local laggerModePillRef=nil
local carryModePillRef=nil
local editButtonsEnabled=false
local antiKickEnabled=false
local antiKickSetVisual=nil
local fontMode="DEFAULT"
local themeIndex=2
_G.crashduelsTestEnabled=false
_G.crashduelsTests={test1=false,test2=false,test3=false,test4=false,test5=false}
_G.crashduelsVisualTests={test4=false,test5=false}
local brainrotDetected=false
local activeBatBillboard=nil
local activeMedusaBillboard=nil
local ragdollGuiEnabled=true
local uiLocked=false
local refreshSpeedModeLabel = nil
local toggleCarryMode = nil
local toggleLaggerMode = nil
local saveConfig = nil
local setInfJumpVisual = nil
local setPlayerESPVisual=nil

local tpRagdollEnabled=false
local blurEnabled=false
local headlessEnabled=false
local korbloxEnabled=false
local kickWarningEnabled=false
local customToolsEnabled=false
local autoStealEnabled=false
local autoStealRadius=62
local autoStealRadiusBox=nil
local setAutoStealVisual=nil
local ultraTPDownEnabled=false
local setUltraTPDownVisual=nil


loadstring([==[
-- ============================================================
-- AUTO STEAL SYSTEM - LOGIC ONLY (من الكود الأصلي)
-- ============================================================

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TS = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local lp = Players.LocalPlayer

local Steal = {
    AutoStealEnabled = false,
    StealRadius = 62,
    StealDuration = 1.3,
    StealDelay = 0.25,
    Data = {}
}

local isStealing = false
local stealStartTime = nil
local autoConn = nil
local progressFill = nil
local progressPct = nil

local autoGrabSetDelayRadius = 9
local autoGrabStopTime = 0.96
local autoGrabStopEnabled = true

-- FPS Counter
local fps = 0
local frameCount = 0
local lastTime = tick()

-- ============================================================
-- STEAL LOGIC
-- ============================================================
local function isMyPlotByName(plotName)
    local plots = workspace:FindFirstChild("Plots")
    if not plots then return false end
    local plot = plots:FindFirstChild(plotName)
    if not plot then return false end
    local sign = plot:FindFirstChild("PlotSign")
    if sign then
        local yb = sign:FindFirstChild("YourBase")
        if yb and yb:IsA("BillboardGui") then
            return yb.Enabled == true
        end
    end
    return false
end

local function findNearestPrompt()
    local char = lp.Character
    if not char then return nil, nil end
    local root = char:FindFirstChild("HumanoidRootPart")
    if not root then return nil, nil end
    local plots = workspace:FindFirstChild("Plots")
    if not plots then return nil, nil end

    local nearestPrompt, nearestDist, nearestName = nil, math.huge, nil

    for _, plot in ipairs(plots:GetChildren()) do
        if isMyPlotByName(plot.Name) then continue end
        local pods = plot:FindFirstChild("AnimalPodiums")
        if not pods then continue end
        for _, pod in ipairs(pods:GetChildren()) do
            pcall(function()
                local base = pod:FindFirstChild("Base")
                local spawn = base and base:FindFirstChild("Spawn")
                if spawn then
                    local dist = (spawn.Position - root.Position).Magnitude
                    if dist < nearestDist and dist <= Steal.StealRadius then
                        local att = spawn:FindFirstChild("PromptAttachment")
                        if att then
                            for _, child in ipairs(att:GetChildren()) do
                                if child:IsA("ProximityPrompt") and child.ActionText and child.ActionText:find("Steal") then
                                    nearestPrompt = child
                                    nearestDist = dist
                                    nearestName = pod.Name
                                    break
                                end
                            end
                        end
                    end
                end
            end)
        end
    end

    return nearestPrompt, nearestName
end

local function executeSteal(prompt, podName)
    if isStealing then return end

    if not Steal.Data[prompt] then
        Steal.Data[prompt] = { hold = {}, trigger = {}, ready = true }
        pcall(function()
            if getconnections then
                for _, c in ipairs(getconnections(prompt.PromptButtonHoldBegan)) do
                    if c.Function then table.insert(Steal.Data[prompt].hold, c.Function) end
                end
                for _, c in ipairs(getconnections(prompt.Triggered)) do
                    if c.Function then table.insert(Steal.Data[prompt].trigger, c.Function) end
                end
            end
        end)
    end

    local data = Steal.Data[prompt]
    if not data.ready then return end
    data.ready = false
    isStealing = true
    stealStartTime = tick()
    if progressFill then progressFill.Size = UDim2.new(0, 0, 1, 0) end
    if progressPct then progressPct.Text = "0%" end

    task.spawn(function()
        for _, f in ipairs(data.hold) do task.spawn(f) end

        local startTime = tick()
        local duration = Steal.StealDuration
        local promptFired = false

        if autoGrabStopEnabled then
            while isStealing and Steal.AutoStealEnabled do
                local elapsed = tick() - startTime
                if elapsed >= autoGrabStopTime then break end
                if progressFill then
                    progressFill.Size = UDim2.new(math.clamp(elapsed / duration, 0, 1), 0, 1, 0)
                end
                if progressPct then
                    progressPct.Text = math.floor(math.clamp(elapsed / duration, 0, 1) * 100) .. "%"
                end
                if not prompt.Parent or not prompt.Parent.Parent then break end
                local char = lp.Character
                local hrp = char and char:FindFirstChild("HumanoidRootPart")
                if hrp and (hrp.Position - prompt.Parent.Parent.Position).Magnitude > Steal.StealRadius then
                    break
                end
                task.wait()
            end

            local stopProgress = math.clamp(autoGrabStopTime / duration, 0, 1)
            if progressFill then progressFill.Size = UDim2.new(stopProgress, 0, 1, 0) end
            if progressPct then progressPct.Text = math.floor(stopProgress * 100) .. "%" end

            local phase2Timeout = math.max(2.99 - autoGrabStopTime - math.max(duration - autoGrabStopTime, 0), 0.05)
            local phase2Start = tick()

            while isStealing and Steal.AutoStealEnabled do
                if tick() - phase2Start >= phase2Timeout then
                    if progressFill then progressFill.Size = UDim2.new(0, 0, 1, 0) end
                    if progressPct then progressPct.Text = "0%" end
                    data.ready = true
                    isStealing = false
                    task.wait()
                    local newPrompt, newName = findNearestPrompt()
                    if newPrompt then executeSteal(newPrompt, newName) end
                    return
                end
                if not prompt.Parent or not prompt.Parent.Parent then
                    isStealing = false
                    if progressFill then progressFill.Size = UDim2.new(0, 0, 1, 0) end
                    if progressPct then progressPct.Text = "0%" end
                    data.ready = true
                    return
                end
                local char = lp.Character
                local hrp = char and char:FindFirstChild("HumanoidRootPart")
                if hrp then
                    local dist = (hrp.Position - prompt.Parent.Parent.Position).Magnitude
                    if dist <= autoGrabSetDelayRadius then
                        break
                    elseif dist > Steal.StealRadius then
                        isStealing = false
                        if progressFill then progressFill.Size = UDim2.new(0, 0, 1, 0) end
                        if progressPct then progressPct.Text = "0%" end
                        data.ready = true
                        return
                    end
                end
                task.wait()
            end

            if isStealing and Steal.AutoStealEnabled then
                local fillStart = tick()
                local fillDuration = math.max(duration - autoGrabStopTime, 0.05)
                while true do
                    local fp = math.clamp((tick() - fillStart) / fillDuration, 0, 1)
                    if progressFill then
                        progressFill.Size = UDim2.new(stopProgress + fp * (1 - stopProgress), 0, 1, 0)
                    end
                    if progressPct then
                        progressPct.Text = math.floor((stopProgress + fp * (1 - stopProgress)) * 100) .. "%"
                    end
                    if fp >= 1 and not promptFired then
                        promptFired = true
                        pcall(function()
                            for _, f in ipairs(data.trigger) do task.spawn(f) end
                            local remote = ReplicatedStorage:FindFirstChild("StealAnimal")
                            if remote and podName then
                                remote:FireServer(podName)
                            end
                            if prompt then prompt:Fire() end
                        end)
                        break
                    end
                    task.wait()
                end
            end
        else
            while isStealing and Steal.AutoStealEnabled do
                local elapsed = tick() - startTime
                local progress = math.clamp(elapsed / duration, 0, 1)
                if progressFill then progressFill.Size = UDim2.new(progress, 0, 1, 0) end
                if progressPct then progressPct.Text = math.floor(progress * 100) .. "%" end
                if not prompt.Parent or not prompt.Parent.Parent then break end
                local char = lp.Character
                local hrp = char and char:FindFirstChild("HumanoidRootPart")
                if hrp and (hrp.Position - prompt.Parent.Parent.Position).Magnitude > Steal.StealRadius then
                    break
                end
                if elapsed >= duration and not promptFired then
                    promptFired = true
                    pcall(function()
                        for _, f in ipairs(data.trigger) do task.spawn(f) end
                        local remote = ReplicatedStorage:FindFirstChild("StealAnimal")
                        if remote and podName then remote:FireServer(podName) end
                        if prompt then prompt:Fire() end
                    end)
                    break
                end
                task.wait()
            end
        end

        if progressFill then progressFill.Size = UDim2.new(0, 0, 1, 0) end
        if progressPct then progressPct.Text = "0%" end
        data.ready = true
        isStealing = false
    end)
end

local function startAutoSteal()
    if autoConn then return end
    autoConn = RunService.Heartbeat:Connect(function()
        if not Steal.AutoStealEnabled or isStealing then return end
        local p, n = findNearestPrompt()
        if p then executeSteal(p, n) end
    end)
end

local function stopAutoSteal()
    if autoConn then
        autoConn:Disconnect()
        autoConn = nil
    end
    isStealing = false
    if progressFill then
        TS:Create(progressFill, TweenInfo.new(0.2), { Size = UDim2.new(0, 0, 1, 0) }):Play()
    end
    if progressPct then progressPct.Text = "0%" end
end

-- ============================================================
-- SIMPLE BAR UI (البار القديم)
-- ============================================================
local ui = {}

local function updateProgressBar(p)
    p = math.clamp(p, 0, 1)
    if ui.ProgressFill then ui.ProgressFill.Size = UDim2.new(p, 0, 1, 0) end
    if ui.PercentLabel then ui.PercentLabel.Text = math.floor(p * 100) .. "%" end
end

local function toggleAutoSteal()
    Steal.AutoStealEnabled = not Steal.AutoStealEnabled
    if Steal.AutoStealEnabled then
        startAutoSteal()
        if ui.StopButton then
            ui.StopButton.BackgroundColor3 = Color3.fromRGB(255, 119, 42)
            ui.StopButton.Text = "ON"
        end
        if ui.StealLabel then
            ui.StealLabel.Text = "Steal"
            ui.StealLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
        end
    else
        stopAutoSteal()
        if ui.StopButton then
            ui.StopButton.BackgroundColor3 = Color3.fromRGB(166, 64, 22)
            ui.StopButton.Text = "OFF"
        end
        if ui.StealLabel then
            ui.StealLabel.Text = "STOPPED"
            ui.StealLabel.TextColor3 = Color3.fromRGB(255, 174, 112)
        end
    end
end

local function createUI()
    local old1 = lp.PlayerGui:FindFirstChild("GalaxyUI")
    if old1 then old1:Destroy() end

    local sg = Instance.new("ScreenGui")
    sg.Name = "GalaxyUI_LegacyHidden"
    sg.ResetOnSpawn = false
    sg.Parent = nil -- legacy Auto Steal UI removed; progress is displayed in the FPS/PING bar

    local StealBar = Instance.new("Frame")
    StealBar.Size = UDim2.new(0.24, 0, 0, 46)
    StealBar.Position = UDim2.new(0.45, -((0.24 * 1000) / 2), 0.78, 0)
    StealBar.BackgroundColor3 = Color3.fromRGB(40, 20, 10)
    StealBar.BackgroundTransparency = 0.3
    StealBar.BorderSizePixel = 0
    StealBar.Parent = sg
    Instance.new("UICorner", StealBar).CornerRadius = UDim.new(0, 22)

    local ProgressFill = Instance.new("Frame")
    ProgressFill.Size = UDim2.new(0, 0, 1, 0)
    ProgressFill.BackgroundColor3 = Color3.fromRGB(255, 119, 42)
    ProgressFill.BackgroundTransparency = 0.2
    ProgressFill.Parent = StealBar
    Instance.new("UICorner", ProgressFill).CornerRadius = UDim.new(0, 22)

    local PercentLabel = Instance.new("TextLabel")
    PercentLabel.Size = UDim2.new(0.18, 0, 1, 0)
    PercentLabel.Position = UDim2.new(0.03, 0, 0, 0)
    PercentLabel.BackgroundTransparency = 1
    PercentLabel.Font = Enum.Font.GothamBold
    PercentLabel.TextSize = 18
    PercentLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
    PercentLabel.Text = "0%"
    PercentLabel.TextStrokeTransparency = 0.3
    PercentLabel.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
    PercentLabel.TextXAlignment = Enum.TextXAlignment.Left
    PercentLabel.Parent = StealBar

    local StealLabel = Instance.new("TextLabel")
    StealLabel.Size = UDim2.new(0.30, 0, 1, 0)
    StealLabel.Position = UDim2.new(0.20, 0, 0, 0)
    StealLabel.BackgroundTransparency = 1
    StealLabel.Font = Enum.Font.GothamBlack
    StealLabel.TextSize = 24
    StealLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
    StealLabel.Text = "Steal"
    StealLabel.TextStrokeTransparency = 0.2
    StealLabel.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
    StealLabel.TextXAlignment = Enum.TextXAlignment.Center
    StealLabel.Parent = StealBar

    local StopButton = Instance.new("TextButton")
    StopButton.Size = UDim2.new(0, 36, 0, 36)
    StopButton.Position = UDim2.new(0.47, 0, 0, 5)
    StopButton.BackgroundColor3 = Color3.fromRGB(255, 119, 42)
    StopButton.BackgroundTransparency = 0
    StopButton.BorderSizePixel = 2
    StopButton.BorderColor3 = Color3.fromRGB(255, 255, 255)
    StopButton.Font = Enum.Font.GothamBold
    StopButton.TextSize = 13
    StopButton.TextColor3 = Color3.fromRGB(255, 255, 255)
    StopButton.Text = "ON"
    StopButton.Parent = StealBar
    Instance.new("UICorner", StopButton).CornerRadius = UDim.new(0, 5)

    local FPSLabel = Instance.new("TextLabel")
    FPSLabel.Size = UDim2.new(0.20, 0, 1, 0)
    FPSLabel.Position = UDim2.new(0.77, 0, 0, 0)
    FPSLabel.BackgroundTransparency = 1
    FPSLabel.Font = Enum.Font.GothamBold
    FPSLabel.TextSize = 15
    FPSLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
    FPSLabel.Text = "FPS: 0"
    FPSLabel.TextStrokeTransparency = 0.3
    FPSLabel.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
    FPSLabel.TextXAlignment = Enum.TextXAlignment.Right
    FPSLabel.Parent = StealBar

    local RadiusLabel = Instance.new("TextLabel")
    RadiusLabel.Size = UDim2.new(0, 55, 0, 13)
    RadiusLabel.Position = UDim2.new(0.35, 0, 1, 5)
    RadiusLabel.BackgroundTransparency = 1
    RadiusLabel.Font = Enum.Font.Gotham
    RadiusLabel.TextSize = 10
    RadiusLabel.TextColor3 = Color3.fromRGB(255, 174, 112)
    RadiusLabel.Text = "R: " .. Steal.StealRadius
    RadiusLabel.TextXAlignment = Enum.TextXAlignment.Left
    RadiusLabel.Parent = sg

    ui.ProgressFill = ProgressFill
    ui.PercentLabel = PercentLabel
    ui.FPSLabel = FPSLabel
    ui.StopButton = StopButton
    ui.StealLabel = StealLabel
    ui.RadiusLabel = RadiusLabel

    -- ربط الـ logic بالـ UI
    progressFill = ProgressFill
    progressPct = PercentLabel
    _G.__crashduelsAutoStealProgressFill = ProgressFill
    _G.__crashduelsAutoStealProgressLabel = PercentLabel

    StopButton.MouseButton1Click:Connect(toggleAutoSteal)

    -- FPS updater
    task.spawn(function()
        while true do
            task.wait(1)
            if ui.FPSLabel then ui.FPSLabel.Text = "FPS: " .. fps end
        end
    end)

    RunService.RenderStepped:Connect(function()
        frameCount = frameCount + 1
        local currentTime = tick()
        if currentTime - lastTime >= 1 then
            fps = frameCount
            frameCount = 0
            lastTime = currentTime
        end
    end)

    -- Drag
    local dragging, dragInput, dragStart, startPos = false, nil, nil, nil

    StealBar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = StealBar.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then dragging = false end
            end)
        end
    end)

    StealBar.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if input == dragInput and dragging then
            local delta = input.Position - dragStart
            StealBar.Position = UDim2.new(
                startPos.X.Scale,
                startPos.X.Offset + delta.X,
                startPos.Y.Scale,
                startPos.Y.Offset + delta.Y
            )
            RadiusLabel.Position = UDim2.new(
                startPos.X.Scale,
                startPos.X.Offset + delta.X,
                startPos.Y.Scale + 1,
                startPos.Y.Offset + delta.Y + 5
            )
        end
    end)

    -- Main script controls the Auto Steal state.
end

-- CRASH DUELS MAIN SCRIPT BRIDGE
_G.crashduelsAutoStealSetEnabled = function(on)
    local enabled = on == true
    Steal.AutoStealEnabled = enabled

    if enabled then
        startAutoSteal()
    else
        stopAutoSteal()
    end

    if ui.StopButton then
        ui.StopButton.BackgroundColor3 = enabled and Color3.fromRGB(0,180,0) or Color3.fromRGB(200,0,0)
        ui.StopButton.Text = enabled and "ON" or "OFF"
    end

    if ui.StealLabel then
        ui.StealLabel.Text = enabled and "Steal" or "STOPPED"
        ui.StealLabel.TextColor3 = enabled and Color3.fromRGB(255,255,255) or Color3.fromRGB(255,50,50)
    end
end

_G.crashduelsAutoStealSetRadius = function(radius)
    local n = tonumber(radius)
    if n then
        Steal.StealRadius = math.clamp(n,5,200)
        if ui.RadiusLabel then
            ui.RadiusLabel.Text = "R: " .. tostring(Steal.StealRadius)
        end
    end
    return Steal.StealRadius
end

_G.crashduelsAutoStealGetRadius = function()
    return Steal.StealRadius
end

-- ============================================================
-- WAIT AND LAUNCH
-- ============================================================
local function waitForPlayer()
    while not lp or not lp.PlayerGui do
        task.wait()
    end
end

waitForPlayer()
createUI()
]==])()

local function getCurrentSpeedValue()
    local crashduelsGetter = _G.__CrashDuelsGetCurrentSpeed
    if type(crashduelsGetter) == "function" then
        local ok, value = pcall(crashduelsGetter)
        if ok and type(value) == "number" then return value end
    end
    if laggerModeEnabled and carrySpeedActive then return LAGGER_CARRY_SPEED
    elseif laggerModeEnabled then return LAGGER_SPEED
    elseif carrySpeedActive then return CS
    else return NS end
end

-- Speed billboard: show the configured script speed while moving, and 0 when stopped.
-- Isolated chunk to avoid adding locals to the main Luau register scope.
_G.crashduelsGetConfiguredSpeed = getCurrentSpeedValue
loadstring([==[
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local billboard, speedLabel, titleLabel
local accent = Color3.fromRGB(255, 119, 42)

local function createSpeedBillboard(character)
    if billboard then pcall(function() billboard:Destroy() end) end
    billboard, speedLabel, titleLabel = nil, nil, nil
    if not character then return end

    local head = character:FindFirstChild("Head") or character:WaitForChild("Head", 5)
    if not head then return end

    local old = head:FindFirstChild("Crash DuelsBillboard")
    if old then pcall(function() old:Destroy() end) end

    billboard = Instance.new("BillboardGui")
    billboard.Name = "Crash DuelsBillboard"
    billboard.Size = UDim2.new(0, 350, 0, 80)
    billboard.StudsOffset = Vector3.new(0, 2.2, 0)
    billboard.AlwaysOnTop = true
    billboard.LightInfluence = 0
    billboard.MaxDistance = 200
    billboard.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    billboard.Parent = head

    local function addLabel(name, text, position, size)
        local label = Instance.new("TextLabel")
        label.Name = name
        label.Size = size
        label.Position = position
        label.BackgroundTransparency = 1
        label.Text = text
        label.TextColor3 = accent
        label.Font = Enum.Font.GothamBold
        label.TextSize = name == "Text" and 30 or 28
        label.TextStrokeTransparency = 0
        label.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
        label.ZIndex = 10
        label.Parent = billboard

        local gradient = Instance.new("UIGradient")
        gradient.Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 119, 42)),
            ColorSequenceKeypoint.new(0.3, Color3.fromRGB(255, 174, 112)),
            ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 255, 255)),
            ColorSequenceKeypoint.new(0.7, Color3.fromRGB(255, 174, 112)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 119, 42))
        })
        gradient.Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.5),
            NumberSequenceKeypoint.new(0.3, 0.2),
            NumberSequenceKeypoint.new(0.5, 0),
            NumberSequenceKeypoint.new(0.7, 0.2),
            NumberSequenceKeypoint.new(1, 0.5)
        })
        gradient.Rotation = 45
        gradient.Parent = label
        return label
    end

    titleLabel = addLabel("Text", "Crash Duels", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 0.5, 0))
    speedLabel = addLabel("Speed", "0 speed", UDim2.new(0, 0, 0.5, 0), UDim2.new(1, 0, 0.5, 0))

    -- Expose a live theme updater so the Colors picker can recolor this
    -- BillboardGui even though it is created in an isolated loadstring chunk.
    _G._crashduelsBillboardApplyTheme = function(newA, newD, newL)
        if not billboard or not billboard.Parent then return end
        for _, obj in ipairs(billboard:GetDescendants()) do
            if obj:IsA("TextLabel") then
                obj.TextColor3 = newL or newA
                local grad = obj:FindFirstChildOfClass("UIGradient")
                if grad then
                    grad.Color = ColorSequence.new({
                        ColorSequenceKeypoint.new(0, newA),
                        ColorSequenceKeypoint.new(0.3, newL or newA),
                        ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255,255,255)),
                        ColorSequenceKeypoint.new(0.7, newL or newA),
                        ColorSequenceKeypoint.new(1, newA)
                    })
                end
            end
        end
    end
    local savedTheme = _G._crashduelsCurrentTheme
    if savedTheme then
        _G._crashduelsBillboardApplyTheme(savedTheme.accent, savedTheme.dark, savedTheme.light)
    end
end

if player.Character then task.spawn(function() task.wait(1); createSpeedBillboard(player.Character) end) end
player.CharacterAdded:Connect(function(character)
    task.wait(1)
    createSpeedBillboard(character)
end)

task.spawn(function()
    while true do
        task.wait(0.15)
        if speedLabel and speedLabel.Parent then
            local character = player.Character
            local humanoid = character and character:FindFirstChildOfClass("Humanoid")
            local root = character and character:FindFirstChild("HumanoidRootPart")
            local configuredSpeed = 0
            if humanoid and root and humanoid.Health > 0 and humanoid.MoveDirection.Magnitude > 0.05 then
                local getter = _G.crashduelsGetConfiguredSpeed
                if type(getter) == "function" then
                    local ok, value = pcall(getter)
                    if ok and type(value) == "number" then configuredSpeed = math.max(0, math.floor(value + 0.5)) end
                end
            end
            speedLabel.Text = tostring(configuredSpeed) .. " speed"
        end
    end
end)
]==])()

-- Auto Carry watcher is isolated in its own chunk to avoid Lua's 200-local register limit.
-- It works with both Normal and Lagger modes because it only switches carrySpeedActive;
-- getCurrentSpeedValue() then selects CS or LAGGER_CARRY_SPEED automatically.
_G._crashduelsAutoCarryGetState = function() return carrySpeedActive end

_G._crashduelsAutoCarryApply = function(holding)
    carrySpeedActive = holding == true
    if refreshSpeedModeLabel then pcall(refreshSpeedModeLabel) end
    if mobBtnRefs and mobBtnRefs.carrySpeed then pcall(mobBtnRefs.carrySpeed, carrySpeedActive) end
    if mobBtnRefs and mobBtnRefs.lagger then pcall(mobBtnRefs.lagger, laggerModeEnabled) end
end

loadstring([==[
local Players = game:GetService("Players")
local LP = Players.LocalPlayer
local enabled = false
local previousCarry = nil
local carryConn = nil

local function isCarrying()
    return LP:GetAttribute("Stealing") == true
end

local function apply(holding)
    if not enabled then return end
    if holding then
        if previousCarry == nil then
            local current = false
            if _G._crashduelsAutoCarryGetState then
                current = _G._crashduelsAutoCarryGetState() == true
            end
            previousCarry = current
        end
        if _G._crashduelsAutoCarryApply then
            pcall(_G._crashduelsAutoCarryApply, true)
        end
    else
        if previousCarry ~= nil then
            local restore = previousCarry
            previousCarry = nil
            if _G._crashduelsAutoCarryApply then
                pcall(_G._crashduelsAutoCarryApply, restore)
            end
        end
    end
end

local function sync()
    apply(isCarrying())
end

_G._crashduelsAutoCarrySetEnabled = function(value)
    enabled = value == true
    if carryConn then
        pcall(function() carryConn:Disconnect() end)
        carryConn = nil
    end
    previousCarry = nil
    if enabled then
        carryConn = LP:GetAttributeChangedSignal("Stealing"):Connect(sync)
        sync()
    else
        if _G._crashduelsAutoCarryApply then
            pcall(_G._crashduelsAutoCarryApply, false)
        end
    end
end

_G._crashduelsAutoCarryGetEnabled = function()
    return enabled
end

_G._crashduelsAutoCarrySetEnabled(enabled)
]==])()

local function setAutoCarryEnabled(enabled)
    autoCarryEnabled = enabled == true
    if _G._crashduelsAutoCarrySetEnabled then
        pcall(_G._crashduelsAutoCarrySetEnabled, autoCarryEnabled)
    end
    -- Auto Play manages carry speed internally; keep the CARRY SPD mobile
    -- button reflecting only the user's manual toggle. Auto Play has its own indicator.
    if mobBtnRefs and mobBtnRefs.carrySpeed then
        pcall(mobBtnRefs.carrySpeed, carrySpeedActive)
    end
end

local function getAutoPathSpeed(waypointIndex)
    -- Normal speed on approach; carry speed after the carry leg begins or
    -- immediately when the game reports Stealing=true. Use this script's values.
    local carryingLeg = (tonumber(waypointIndex) or 1) > 2
        or LP:GetAttribute("Stealing") == true
    if laggerModeEnabled then
        return carryingLeg and LAGGER_CARRY_SPEED or LAGGER_SPEED
    end
    return carryingLeg and CS or NS
end

function toggleCarryMode()
    carrySpeedActive = not carrySpeedActive
    if refreshSpeedModeLabel then refreshSpeedModeLabel() end
    if mobBtnRefs.carrySpeed then mobBtnRefs.carrySpeed(carrySpeedActive) end
    if mobBtnRefs.lagger then mobBtnRefs.lagger(laggerModeEnabled) end
end

function toggleLaggerMode()
    laggerModeEnabled = not laggerModeEnabled
    if refreshSpeedModeLabel then refreshSpeedModeLabel() end
    if mobBtnRefs.carrySpeed then mobBtnRefs.carrySpeed(carrySpeedActive) end
    if mobBtnRefs.lagger then mobBtnRefs.lagger(laggerModeEnabled) end
end


local uiScale = 0.80

local BACKGROUND_IMAGES = {
    "rbxassetid://104921212808233",
}
local currentBgIndex = 1
local backgroundImage = BACKGROUND_IMAGES[currentBgIndex]

local DROP_TIME = 0.18
local DROP_POWER = 155
local _dropConn = nil
local dropToken = 0
local dropMethod = "Jump Drop"
local dropRayParams = RaycastParams.new()
dropRayParams.FilterType = Enum.RaycastFilterType.Exclude
dropRayParams.RespectCanCollide = true

local function runJumpDrop()
    if dropActive then return end

    local character = LP.Character
    if not character then return end

    local hrp = character:FindFirstChild("HumanoidRootPart")
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if not hrp or not humanoid or humanoid.Health <= 0 then return end

    dropRayParams.FilterDescendantsInstances = { character }
    local hit = workspace:Raycast(hrp.Position + Vector3.new(0, 0.35, 0), Vector3.new(0, -2000, 0), dropRayParams)
    if not hit then return end

    dropToken = dropToken + 1
    local myToken = dropToken
    local savedRotation = hrp.CFrame.Rotation
    local savedX = hrp.Position.X
    local savedZ = hrp.Position.Z

    dropActive = true
    if mobBtnRefs and mobBtnRefs.drop then pcall(mobBtnRefs.drop, true) end
    local startTime = tick()

    if _dropConn then
        _dropConn:Disconnect()
        _dropConn = nil
    end

    _dropConn = RunService.Heartbeat:Connect(function()
        local char = LP.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")

        if myToken ~= dropToken or not root or not hum or hum.Health <= 0 then
            if _dropConn then _dropConn:Disconnect(); _dropConn = nil end
            dropActive = false
            if mobBtnRefs and mobBtnRefs.drop then pcall(mobBtnRefs.drop, false) end
            return
        end

        if tick() - startTime >= DROP_TIME then
            if _dropConn then _dropConn:Disconnect(); _dropConn = nil end

            pcall(function()
                dropRayParams.FilterDescendantsInstances = { char }
                local hit2 = workspace:Raycast(root.Position + Vector3.new(0, 0.35, 0), Vector3.new(0, -2000, 0), dropRayParams) or hit
                if hit2 then
                    root.CFrame = CFrame.new(savedX, hit2.Position.Y + hum.HipHeight + root.Size.Y * 0.5 + 0.2, savedZ) * savedRotation
                    root.AssemblyLinearVelocity = Vector3.zero
                    root.AssemblyAngularVelocity = Vector3.zero
                end
            end)

            dropActive = false
            if mobBtnRefs and mobBtnRefs.drop then pcall(mobBtnRefs.drop, false) end
            return
        end

        root.AssemblyLinearVelocity = Vector3.new(0, DROP_POWER, 0)
    end)
end

_G.dropActive = dropActive
_G.runJumpDrop = runJumpDrop
_G.runDrop = runJumpDrop

local FLING_DROP_CHUNK = [==[
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local LP = Players.LocalPlayer
local dropActive = false
local conns = {}

local function cleanup()
    dropActive = false
    for _,c in ipairs(conns) do
        if typeof(c)=="RBXScriptConnection" then pcall(function() c:Disconnect() end)
        elseif type(c)=="thread" then pcall(coroutine.close,c) end
    end
    table.clear(conns)
end

_G.crashduelsRunFlingDrop = function()
    if dropActive then return end
    dropActive = true

    local colConn = RunService.Stepped:Connect(function()
        if not dropActive then return end
        for _,plr in ipairs(Players:GetPlayers()) do
            if plr ~= LP and plr.Character then
                for _,part in ipairs(plr.Character:GetChildren()) do
                    if part:IsA("BasePart") then part.CanCollide=false end
                end
            end
        end
    end)
    table.insert(conns,colConn)

    local thread = coroutine.create(function()
        while dropActive do
            RunService.Heartbeat:Wait()
            local c=LP.Character
            local root=c and c:FindFirstChild("HumanoidRootPart")
            if not root then break end
            local vel=root.AssemblyLinearVelocity
            root.AssemblyLinearVelocity=vel*10000+Vector3.new(0,10000,0)
            RunService.RenderStepped:Wait()
            if root and root.Parent then root.AssemblyLinearVelocity=vel end
            RunService.Stepped:Wait()
            if root and root.Parent then root.AssemblyLinearVelocity=vel+Vector3.new(0,0.1,0) end
        end
    end)
    table.insert(conns,thread)
    coroutine.resume(thread)

    task.delay(0.1,function() cleanup() end)
end
]==]
pcall(function() loadstring(FLING_DROP_CHUNK)() end)

local function setDropMethod(mode)
    dropMethod = (mode == "Stand Drop" or mode == "Fling") and "Stand Drop" or "Jump Drop"
    if setDropMethodVisual then pcall(setDropMethodVisual,dropMethod) end
    return dropMethod
end

local function runDrop(manualRequest)
    -- Drop must only run from a deliberate button/key action, never as a side effect of Auto Steal.
    if manualRequest ~= true then return end
    if dropMethod == "Stand Drop" then
        if mobBtnRefs and mobBtnRefs.drop then mobBtnRefs.drop(true) end
        if _G.crashduelsRunFlingDrop then pcall(_G.crashduelsRunFlingDrop) end
        task.delay(0.12,function()
            if mobBtnRefs and mobBtnRefs.drop then mobBtnRefs.drop(false) end
        end)
    else
        runJumpDrop()
    end
end

local tpBatMode = "V1"
local tpBatActive = false
local setTpBatModeVisual = nil
local tpBatDist = 3
local tpBatSpamJump = false
local aimbotVersion = "Normal"
local aimbotMode = "V2"
local aimbotSpeed = 58
_G.crashduelsAimbotSpeed = aimbotSpeed
_G.crashduelsAimbotAutoSwing = false
_G.crashduelsAimbotAutoMedusa = false
local setAimbotVersionVisual = nil
local setAimbotModeVisual = nil

local TP_BAT_CHUNK = [[
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local LP = Players.LocalPlayer

local mode = "Off"

-- Shared TP Bat controls
local TPBAT_DIST = 3
local TPBAT_SPAM_JUMP = false

local function tpBatGetOffset(targetHRP)
    if not targetHRP then return nil end
    -- TP Bat body-lock: center directly on the target's HumanoidRootPart.
    -- This intentionally ignores Dist so all V1/V2/V3 stay inside the target.
    return targetHRP.CFrame
end

local function tpBatSpamJump(humanoid)
    if not TPBAT_SPAM_JUMP or not humanoid then return end
    pcall(function()
        humanoid.Jump = true
        humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
    end)
end

_G.crashduelsTPBatSetDist = function(value)
    local n = tonumber(value)
    if not n then return end
    TPBAT_DIST = math.clamp(n, 0, 3000)
end

_G.crashduelsTPBatSetSpamJump = function(on)
    TPBAT_SPAM_JUMP = (on == true)
end

local V1_CONFIG = {
    Range = 250,
    TPOffset = Vector3.new(0, 3.2, 0),
    LoopDelay = 0.02,
    SmartRotation = true,
    ResetVelocity = true,
    PredictMovement = true,
    PredictionFactor = 0.15,
    HealthCheck = true,
    TeamCheck = false,
    BehindTarget = false,
    BehindDistance = 4,
    AntiFling = true,
    SafeDistance = 3,
    SideOffset = 0,
    AutoBatEnabled = true,
    AutoBatDelay = 0.08,
    SpinSpeed = 32,
    OrbitRadius = 0.45,
    OrbitHeight = 1.0
}

local V1 = {
    Enabled = false,
    isRunning = false,
    tpLoopThread = nil,
    hittingCooldown = false,
    humanoid = nil,
    hrp = nil,
    oldWalkSpeed = nil,
    oldJumpPower = nil,
    oldAutoRotate = nil,
    oldCameraType = nil,
    oldCameraSubject = nil,
    cameraConn = nil,
    spin = 0
}

local function v1GetMyHRP()
    local char = LP.Character
    if not char then return nil end
    return char:FindFirstChild("HumanoidRootPart")
end

local function v1GetMyHumanoid()
    local char = LP.Character
    if not char then return nil end
    return char:FindFirstChildOfClass("Humanoid")
end

local function v1GetBat()
    local char = LP.Character
    if not char then return nil end

    local tool = char:FindFirstChild("Bat")
    if tool then return tool end

    local bp = LP:FindFirstChild("Backpack")
    if bp then
        tool = bp:FindFirstChild("Bat")
        if tool then
            tool.Parent = char
            return tool
        end
    end

    return nil
end

local function v1TryHitBat()
    if V1.hittingCooldown then return end
    V1.hittingCooldown = true

    pcall(function()
        local bat = v1GetBat()
        if bat then
            bat:Activate()
            local ev = bat:FindFirstChildWhichIsA("RemoteEvent")
            if ev then
                ev:FireServer()
            end
        end
    end)

    task.delay(V1_CONFIG.AutoBatDelay, function()
        V1.hittingCooldown = false
    end)
end

local function v1IsValidEnemy(player)
    if player == LP then return false end
    if not player.Character then return false end

    local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
    if not humanoid then return false end
    if V1_CONFIG.HealthCheck and humanoid.Health <= 0 then return false end

    if V1_CONFIG.TeamCheck then
        if player.Team == LP.Team and player.Team ~= nil then
            return false
        end
    end

    local hrp = player.Character:FindFirstChild("HumanoidRootPart")
    if not hrp then return false end

    return true, hrp, humanoid
end

local function v1PredictPosition(hrp)
    if not V1_CONFIG.PredictMovement then
        return hrp.Position
    end

    return hrp.Position + (hrp.AssemblyLinearVelocity * V1_CONFIG.PredictionFactor)
end

local function v1FindNearestEnemy()
    local myHRP = v1GetMyHRP()
    if not myHRP then return nil end

    local nearestHRP = nil
    local shortestDist = V1_CONFIG.Range

    for _, player in ipairs(Players:GetPlayers()) do
        local valid, hrp = v1IsValidEnemy(player)

        if valid then
            local dist = (hrp.Position - myHRP.Position).Magnitude

            if dist < shortestDist then
                shortestDist = dist
                nearestHRP = hrp
            end
        end
    end

    return nearestHRP
end

local function v1RestoreMovement()
    if V1.humanoid and V1.humanoid.Parent then
        pcall(function()
            if V1.oldWalkSpeed ~= nil then
                V1.humanoid.WalkSpeed = V1.oldWalkSpeed
            end

            if V1.oldJumpPower ~= nil then
                V1.humanoid.JumpPower = V1.oldJumpPower
            end

            if V1.oldAutoRotate ~= nil then
                V1.humanoid.AutoRotate = V1.oldAutoRotate
            end

            V1.humanoid.PlatformStand = false
            V1.humanoid.Sit = false
        end)
    end

    V1.oldWalkSpeed = nil
    V1.oldJumpPower = nil
    V1.oldAutoRotate = nil
end

local function v1TeleportTo(targetHRP)
    local myHRP = v1GetMyHRP()
    local myHumanoid = v1GetMyHumanoid()

    if not myHRP or not myHumanoid or not targetHRP then
        return
    end

    pcall(function()
        myHumanoid.WalkSpeed = 0
        myHumanoid.JumpPower = TPBAT_SPAM_JUMP and 50 or 0
        myHumanoid.AutoRotate = false
        myHumanoid:Move(Vector3.zero)
        tpBatSpamJump(myHumanoid)
        myHumanoid.PlatformStand = false
        myHumanoid.Sit = false

        -- Exact body lock: center directly on the target HumanoidRootPart.
        myHRP.CFrame = tpBatGetOffset(targetHRP)

        myHRP.Velocity = Vector3.zero
        myHRP.AssemblyLinearVelocity = Vector3.zero
        myHRP.RotVelocity = Vector3.zero
        myHRP.AssemblyAngularVelocity = Vector3.zero
    end)
end

local function v1UpdateCamera()
    local camera = workspace.CurrentCamera
    local character = LP.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if not camera or not humanoid then return end

    pcall(function()
        camera.CameraType = Enum.CameraType.Custom
        camera.CameraSubject = humanoid
    end)
end

local function v1Start()
    if V1.isRunning then return end

    local char = LP.Character
    if not char then return end

    local humanoid = char:FindFirstChildOfClass("Humanoid")
    local hrp = char:FindFirstChild("HumanoidRootPart")

    if not humanoid or not hrp then return end

    V1.humanoid = humanoid
    V1.hrp = hrp
    V1.oldWalkSpeed = humanoid.WalkSpeed
    V1.oldJumpPower = humanoid.JumpPower
    V1.oldAutoRotate = humanoid.AutoRotate
    V1.oldCameraType = workspace.CurrentCamera.CameraType
    V1.oldCameraSubject = workspace.CurrentCamera.CameraSubject
    V1.spin = 0

    V1.cameraConn = RunService.RenderStepped:Connect(function()
        if not V1.Enabled then return end

        local target = v1FindNearestEnemy()
        if target then
            v1UpdateCamera()
        end
    end)
    V1.Enabled = true
    V1.isRunning = true

    pcall(function()
        humanoid.WalkSpeed = 0
        humanoid.JumpPower = 0
        humanoid.AutoRotate = true
        humanoid:Move(Vector3.zero)
        hrp.Velocity = Vector3.zero
        hrp.AssemblyLinearVelocity = Vector3.zero
        hrp.RotVelocity = Vector3.zero
        hrp.AssemblyAngularVelocity = Vector3.zero
    end)

    V1.tpLoopThread = task.spawn(function()
        while V1.Enabled do
            local target = v1FindNearestEnemy()

            if target then
                v1TeleportTo(target)

                if V1_CONFIG.AutoBatEnabled then
                    v1TryHitBat()
                end
            else
                local currentHRP = v1GetMyHRP()
                local currentHumanoid = v1GetMyHumanoid()

                if currentHRP and currentHumanoid then
                    pcall(function()
                        currentHumanoid.WalkSpeed = 0
                        currentHumanoid.JumpPower = 0
                        currentHumanoid.AutoRotate = false
                        currentHumanoid:Move(Vector3.zero)
                        currentHRP.Velocity = Vector3.zero
                        currentHRP.AssemblyLinearVelocity = Vector3.zero
                        currentHRP.AssemblyAngularVelocity = Vector3.zero
                    end)
                end
            end

            task.wait(V1_CONFIG.LoopDelay)
        end
    end)
end

local function v1Stop()
    if not V1.isRunning then return end

    V1.Enabled = false
    V1.isRunning = false

    if V1.tpLoopThread then
        pcall(function()
            task.cancel(V1.tpLoopThread)
        end)
        V1.tpLoopThread = nil
    end

    if V1.cameraConn then
        V1.cameraConn:Disconnect()
        V1.cameraConn = nil
    end

    pcall(function()
        local camera = workspace.CurrentCamera
        if camera then
            if V1.oldCameraType then
                camera.CameraType = V1.oldCameraType
            else
                camera.CameraType = Enum.CameraType.Custom
            end

            if V1.oldCameraSubject then
                camera.CameraSubject = V1.oldCameraSubject
            end
        end
    end)

    v1RestoreMovement()

    V1.humanoid = nil
    V1.hrp = nil
    V1.hittingCooldown = false
    V1.spin = 0
end

local function v1Toggle()
    if V1.Enabled then
        v1Stop()
    else
        v1Start()
    end
end

_G.crashduelsTPBatV1Toggle = v1Toggle
_G.crashduelsTPBatV1Start = v1Start
_G.crashduelsTPBatV1Stop = v1Stop

local V2 = {
    enabled = false,
    cooldown = false,
    loop = nil
}

local V2_CONFIG = {
    Range = 250,
    TPOffset = Vector3.new(0, 3, 0),
    LoopDelay = 0.08,
    SmartRotation = false,
    ResetVelocity = true,
    PredictMovement = false,
    PredictionFactor = 0,
    HealthCheck = true,
    TeamCheck = false,
    BehindTarget = false,
    BehindDistance = 0,
    AntiFling = false,
    SafeDistance = 0,
    SideOffset = 0,
    AutoBatEnabled = true,
    AutoBatDelay = 0.08
}

local function v2GetHRP()
    local char = LP.Character
    if not char then return nil end
    return char:FindFirstChild("HumanoidRootPart")
end

local function v2GetHumanoid()
    local char = LP.Character
    if not char then return nil end
    return char:FindFirstChildOfClass("Humanoid")
end

local function v2GetBat()
    local char = LP.Character
    if not char then return nil end

    local tool = char:FindFirstChild("Bat")
    if tool then return tool end

    local bp = LP:FindFirstChild("Backpack")
    if bp then
        tool = bp:FindFirstChild("Bat")
        if tool then
            tool.Parent = char
            return tool
        end
    end

    return nil
end

local function v2TryHitBat()
    if V2.cooldown then return end
    V2.cooldown = true

    pcall(function()
        local bat = v2GetBat()
        if bat then
            bat:Activate()
            local ev = bat:FindFirstChildWhichIsA("RemoteEvent")
            if ev then
                ev:FireServer()
            end
        end
    end)

    task.delay(V2_CONFIG.AutoBatDelay, function()
        V2.cooldown = false
    end)
end

local function v2ValidEnemy(player)
    if player == LP then return false end
    if not player.Character then return false end

    local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
    if not humanoid then return false end

    if V2_CONFIG.HealthCheck and humanoid.Health <= 0 then
        return false
    end

    if V2_CONFIG.TeamCheck and player.Team == LP.Team and player.Team ~= nil then
        return false
    end

    local hrp = player.Character:FindFirstChild("HumanoidRootPart")
    if not hrp then return false end

    return true, hrp, humanoid
end

local function v2PredictPosition(hrp)
    if not V2_CONFIG.PredictMovement then
        return hrp.Position
    end

    return hrp.Position + hrp.AssemblyLinearVelocity * V2_CONFIG.PredictionFactor
end

local function v2FindNearestEnemy()
    local myHRP = v2GetHRP()
    if not myHRP then return nil end

    local nearestHRP
    local shortestDist = V2_CONFIG.Range

    for _, player in ipairs(Players:GetPlayers()) do
        local valid, hrp = v2ValidEnemy(player)

        if valid then
            local dist = (hrp.Position - myHRP.Position).Magnitude

            if dist < shortestDist then
                shortestDist = dist
                nearestHRP = hrp
            end
        end
    end

    return nearestHRP
end

local function v2TeleportTo(targetHRP)
    local myHRP = v2GetHRP()
    local myHumanoid = v2GetHumanoid()

    if not myHRP or not targetHRP then
        return
    end

    pcall(function()
        if myHumanoid then
            myHumanoid.WalkSpeed = 0
            myHumanoid.JumpPower = TPBAT_SPAM_JUMP and 50 or 0
            myHumanoid.AutoRotate = false
            myHumanoid:Move(Vector3.zero)
            tpBatSpamJump(myHumanoid)
            myHumanoid.PlatformStand = false
            myHumanoid.Sit = false
        end

        -- Exact body lock: center directly on the target HumanoidRootPart.
        myHRP.CFrame = tpBatGetOffset(targetHRP)

        myHRP.Velocity = Vector3.zero
        myHRP.AssemblyLinearVelocity = Vector3.zero
        myHRP.RotVelocity = Vector3.zero
        myHRP.AssemblyAngularVelocity = Vector3.zero
    end)
end

local function v2Stop()
    V2.enabled = false
    V2.cooldown = false

    if V2.loop then
        pcall(function()
            task.cancel(V2.loop)
        end)
        V2.loop = nil
    end
end

local function v2Start()
    v2Stop()
    V2.enabled = true

    V2.loop = task.spawn(function()
        while V2.enabled and mode == "V1" do
            local target = v2FindNearestEnemy()

            if target then
                v2TeleportTo(target)

                if V2_CONFIG.AutoBatEnabled then
                    v2TryHitBat()
                end
            end

            task.wait(V2_CONFIG.LoopDelay)
        end
    end)
end

-- ============================================================
-- V3
-- ============================================================
local V3 = {
    enabled = false,
    cooldown = false,
    loop = nil
}

local V3_CONFIG = {
    Range = 250,
    TPOffset = Vector3.new(0, 3.2, 0),
    LoopDelay = 0.02,
    SmartRotation = true,
    ResetVelocity = true,
    PredictMovement = true,
    PredictionFactor = 0.15,
    HealthCheck = true,
    TeamCheck = false,
    AntiFling = true,
    AutoBatEnabled = true,
    AutoBatDelay = 0.08
}

local function v3GetHRP()
    local char = LP.Character
    if not char then return nil end
    return char:FindFirstChild("HumanoidRootPart")
end

local function v3GetHumanoid()
    local char = LP.Character
    if not char then return nil end
    return char:FindFirstChildOfClass("Humanoid")
end

local function v3GetBat()
    local char = LP.Character
    if not char then return nil end

    local tool = char:FindFirstChild("Bat")
    if tool then return tool end

    local bp = LP:FindFirstChild("Backpack")
    if bp then
        tool = bp:FindFirstChild("Bat")
        if tool then
            tool.Parent = char
            return tool
        end
    end

    for _, t in ipairs(char:GetChildren()) do
        if t:IsA("Tool") then
            local n = t.Name:lower()
            if n:find("bat") or n:find("slap") then
                return t
            end
        end
    end

    return nil
end

local function v3TryHitBat()
    if V3.cooldown then return end
    V3.cooldown = true

    pcall(function()
        local bat = v3GetBat()
        if bat then
            bat:Activate()
            local ev = bat:FindFirstChildWhichIsA("RemoteEvent")
            if ev then
                ev:FireServer()
            end
        end
    end)

    task.delay(V3_CONFIG.AutoBatDelay, function()
        V3.cooldown = false
    end)
end

local function v3ValidEnemy(player)
    if player == LP then return false end
    if not player.Character then return false end

    local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
    if not humanoid then return false end

    if V3_CONFIG.HealthCheck and humanoid.Health <= 0 then
        return false
    end

    if V3_CONFIG.TeamCheck and player.Team == LP.Team and player.Team ~= nil then
        return false
    end

    local hrp = player.Character:FindFirstChild("HumanoidRootPart")
    if not hrp then return false end

    return true, hrp
end

local function v3PredictPosition(hrp)
    if not V3_CONFIG.PredictMovement then
        return hrp.Position
    end

    return hrp.Position + hrp.AssemblyLinearVelocity * V3_CONFIG.PredictionFactor
end

local function v3FindNearestEnemy()
    local myHRP = v3GetHRP()
    if not myHRP then return nil end

    local nearestHRP = nil
    local shortestDist = V3_CONFIG.Range

    for _, player in ipairs(Players:GetPlayers()) do
        local valid, hrp = v3ValidEnemy(player)

        if valid then
            local dist = (hrp.Position - myHRP.Position).Magnitude

            if dist < shortestDist then
                shortestDist = dist
                nearestHRP = hrp
            end
        end
    end

    return nearestHRP
end

local function v3TeleportTo(targetHRP)
    local myHRP = v3GetHRP()
    local myHumanoid = v3GetHumanoid()

    if not myHRP or not myHumanoid or not targetHRP then
        return
    end

    pcall(function()
        myHumanoid.WalkSpeed = 0
        myHumanoid.JumpPower = TPBAT_SPAM_JUMP and 50 or 0
        myHumanoid.AutoRotate = false
        myHumanoid:Move(Vector3.zero)
        tpBatSpamJump(myHumanoid)
        myHumanoid.PlatformStand = false
        myHumanoid.Sit = false

        -- Exact body lock: center directly on the target HumanoidRootPart.
        myHRP.CFrame = tpBatGetOffset(targetHRP)

        myHRP.Velocity = Vector3.zero
        myHRP.AssemblyLinearVelocity = Vector3.zero
        myHRP.RotVelocity = Vector3.zero
        myHRP.AssemblyAngularVelocity = Vector3.zero
    end)
end

local function v3Stop()
    V3.enabled = false
    V3.cooldown = false

    if V3.loop then
        pcall(function()
            task.cancel(V3.loop)
        end)
        V3.loop = nil
    end

    pcall(function()
        local camera = workspace.CurrentCamera
        local humanoid = v3GetHumanoid()

        if camera then
            camera.CameraType = Enum.CameraType.Custom
            if humanoid then
                camera.CameraSubject = humanoid
            end
        end
    end)
end

local function v3Start()
    v3Stop()
    V3.enabled = true

    V3.loop = task.spawn(function()
        while V3.enabled and mode == "V3" do
            local target = v3FindNearestEnemy()

            if target then
                v3TeleportTo(target)

                if V3_CONFIG.AutoBatEnabled then
                    v3TryHitBat()
                end
            end

            task.wait(V3_CONFIG.LoopDelay)
        end
    end)
end

-- V4: Adapt-style target lead + ground-clamped teleport + smooth approach + bat swing.
local V4 = { Enabled = false, loop = nil, lastTargetPos = nil, lastTick = nil, ghostPos = nil, lastSwing = 0 }
local V4_CONFIG = { Range = 250, TeleportDistance = 14, SwingDistance = 7, VelocitySpeed = 56, LeadFactor = 0.18, VelocityLerp = 0.28, LoopDelay = 0.02, SwingRate = 0.08, MaxFallVelocity = -110 }

local function v4Stop()
    V4.Enabled = false
    if V4.loop then pcall(task.cancel, V4.loop); V4.loop = nil end
    V4.lastTargetPos, V4.lastTick, V4.ghostPos = nil, nil, nil
end

local function v4GetRoot()
    local c = LP.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function v4GetHumanoid()
    local c = LP.Character
    return c and c:FindFirstChildOfClass("Humanoid")
end

local function v4FindNearest()
    local mine = v4GetRoot()
    if not mine then return nil end
    local nearest, best = nil, V4_CONFIG.Range
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LP and player.Character then
            local hrp = player.Character:FindFirstChild("HumanoidRootPart")
            local hum = player.Character:FindFirstChildOfClass("Humanoid")
            if hrp and hum and hum.Health > 0 then
                local d = (mine.Position - hrp.Position).Magnitude
                if d < best then nearest, best = player, d end
            end
        end
    end
    return nearest, best
end

local function v4TargetPosition(target)
    local char = target and target.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then return nil end
    local base = hrp.Position
    local now = tick()
    if V4.lastTargetPos and V4.lastTick then
        local dt = now - V4.lastTick
        if dt > 0 and dt < 0.5 then
            base = base + ((base - V4.lastTargetPos) / dt) * V4_CONFIG.LeadFactor
        end
    end
    V4.lastTargetPos, V4.lastTick = hrp.Position, now
    V4.ghostPos = V4.ghostPos and V4.ghostPos:Lerp(base, 0.45) or base
    return V4.ghostPos, hrp.CFrame.LookVector
end

local function v4ClampGround(pos)
    local params = RaycastParams.new()
    params.FilterDescendantsInstances = { LP.Character }
    params.FilterType = Enum.RaycastFilterType.Blacklist
    local hit = workspace:Raycast(pos + Vector3.new(0, 10, 0), Vector3.new(0, -25, 0), params)
    return hit and Vector3.new(pos.X, hit.Position.Y + 3, pos.Z) or pos
end

local function v4Swing()
    local now = tick()
    if now - V4.lastSwing < V4_CONFIG.SwingRate then return end
    V4.lastSwing = now
    pcall(function()
        local char = LP.Character
        local bat = char and char:FindFirstChild("Bat")
        if not bat then
            local bp = LP:FindFirstChild("Backpack")
            bat = bp and bp:FindFirstChild("Bat")
            local hum = v4GetHumanoid()
            if bat and hum then pcall(function() hum:EquipTool(bat) end) end
        end
        if bat then
            bat:Activate()
            local remote = bat:FindFirstChildWhichIsA("RemoteEvent")
            if remote then remote:FireServer() end
        end
    end)
end

local function v4Start()
    v4Stop()
    V4.Enabled = true
    V4.loop = task.spawn(function()
        while V4.Enabled and mode == "V4" do
            local root, hum = v4GetRoot(), v4GetHumanoid()
            if root and hum and hum.Health > 0 then
                local target = v4FindNearest()
                local targetPos, look = v4TargetPosition(target)
                if target and targetPos then
                    local offset = targetPos + (look or Vector3.new(0, 0, 1)) * 1.4
                    local gap = (root.Position - offset).Magnitude
                    if gap > V4_CONFIG.TeleportDistance then
                        local safe = v4ClampGround(offset)
                        root.CFrame = CFrame.new(safe)
                        root.AssemblyLinearVelocity = Vector3.zero
                        hum:MoveTo(safe)
                    else
                        local delta = offset - root.Position
                        local dir = delta.Magnitude > 0.01 and delta.Unit or Vector3.zero
                        local current = root.AssemblyLinearVelocity
                        local wanted = dir * V4_CONFIG.VelocitySpeed
                        root.AssemblyLinearVelocity = Vector3.new(
                            current.X + (wanted.X - current.X) * V4_CONFIG.VelocityLerp,
                            math.max(current.Y, V4_CONFIG.MaxFallVelocity),
                            current.Z + (wanted.Z - current.Z) * V4_CONFIG.VelocityLerp
                        )
                    end
                    if gap < V4_CONFIG.SwingDistance then v4Swing() end
                end
            end
            task.wait(V4_CONFIG.LoopDelay)
        end
    end)
end

local function stopAll()
    v1Stop()
    v2Stop()
    v3Stop()
    v4Stop()
    local api = _G.ZDuelsTPBat
    if api and api.Disable then pcall(api.Disable) end
    local api3 = _G.ZDuelsTPBatV3
    if api3 and api3.Disable then pcall(api3.Disable) end
end

_G.crashduelsTPBatSetMode = function(newMode)
    mode = newMode or "Off"
    stopAll()

    if mode == "V1" then
        v2Start()
    elseif mode == "V2" then
        local api = _G.crashduelsTPBatLoadV2 and _G.crashduelsTPBatLoadV2()
        if api and api.Enable then pcall(api.Enable) end
    elseif mode == "V3" then
        local api = _G.crashduelsTPBatLoadV3 and _G.crashduelsTPBatLoadV3()
        if api and api.Enable then pcall(api.Enable) end
    end

    _G.crashduelsTPBatMode = mode
end

_G.crashduelsTPBatMode = "Off"

LP.CharacterAdded:Connect(function()
    task.wait(0.5)

    if mode == "V1" then
        v2Start()
    elseif mode == "V2" then
        task.defer(function()
            local api = _G.crashduelsTPBatLoadV2 and _G.crashduelsTPBatLoadV2()
            if api and api.Enable then pcall(api.Enable) end
        end)
    elseif mode == "V3" then
        task.defer(function()
            local api = _G.crashduelsTPBatLoadV3 and _G.crashduelsTPBatLoadV3()
            if api and api.Enable then pcall(api.Enable) end
        end)
    end
end)

LP.CharacterRemoving:Connect(function()
    v1Stop()
    v2Stop()
    v3Stop()
    v4Stop()
    local api = _G.ZDuelsTPBat
    if api and api.Disable then pcall(api.Disable) end
    local api3 = _G.ZDuelsTPBatV3
    if api3 and api3.Disable then pcall(api3.Disable) end
end)
]]

local ok, fn = pcall(loadstring, TP_BAT_CHUNK)
if ok and fn then
    pcall(fn)
end

local TP_BAT_V2_CHUNK = [=[
-- ============================================================
--  التشغيل:  ZDuelsTPBat.Start()   /  .Enable()
--  الإيقاف:  ZDuelsTPBat.Stop()    /  .Disable()
--  التبديل:  ZDuelsTPBat.Toggle()
--  المسافة:  ZDuelsTPBat.SetDistance(studs)  -- 0..100
-- ============================================================

do
    local Players       = game:GetService("Players")
    local RunService    = game:GetService("RunService")
    local LocalPlayer   = Players.LocalPlayer

    -- إعدادات المحرك (من الكود الأصلي)
    local CONFIG = {
        Range            = 250,     -- أقصى مدى للبحث
        LoopDelay        = 0.08,    -- تأخير بين الدورات
        HealthCheck      = true,
        TeamCheck        = false,
        AutoBatDelay     = 0.08,    -- تأخير بين الضربات
        V2Distance       = 8,       -- مسافة التطاير في نسخة V2
    }
    -- نسخة المحرك: 1 = Body Lock كامل، 2 = مسافة محددة
    local batVersion = 2

    -- الحالة
    local Engine = {
        running       = false,
        thread        = nil,
        hittingCd     = false,
        humanoid      = nil,
        hrp           = nil,
        oldWalkSpeed  = nil,
        oldJumpPower  = nil,
        oldJumpHeight = nil,
        oldAutoRotate = nil,
    }

    -- ---------- مساعدات ----------
    local function getMyHRP()
        local char = LocalPlayer.Character
        return char and char:FindFirstChild("HumanoidRootPart")
    end
    local function getMyHumanoid()
        local char = LocalPlayer.Character
        return char and char:FindFirstChildOfClass("Humanoid")
    end

    local function getBat()
        local char = LocalPlayer.Character
        if not char then return nil end
        local tool = char:FindFirstChild("Bat")
        if tool then return tool end
        local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
        if bp then
            tool = bp:FindFirstChild("Bat")
            if tool and tool:IsA("Tool") then
                tool.Parent = char
                return tool
            end
        end
        return nil
    end

    local function tryHitBat()
        if Engine.hittingCd then return end
        Engine.hittingCd = true
        pcall(function()
            local bat = getBat()
            if bat then
                bat:Activate()
                local ev = bat:FindFirstChildWhichIsA("RemoteEvent")
                if ev then ev:FireServer() end
            end
        end)
        task.delay(CONFIG.AutoBatDelay, function()
            Engine.hittingCd = false
        end)
    end

    local function isValidEnemy(player)
        if player == LocalPlayer or not player.Character then return false end
        local hum = player.Character:FindFirstChildOfClass("Humanoid")
        if not hum or (CONFIG.HealthCheck and hum.Health <= 0) then return false end
        if CONFIG.TeamCheck and player.Team and player.Team == LocalPlayer.Team then return false end
        local hrp = player.Character:FindFirstChild("HumanoidRootPart")
        if not hrp then return false end
        return true, hrp, hum
    end

    local function findNearestEnemy()
        local myHRP = getMyHRP()
        if not myHRP then return nil end
        local best, bestDist = nil, CONFIG.Range
        for _, player in ipairs(Players:GetPlayers()) do
            local ok, hrp = isValidEnemy(player)
            if ok then
                local d = (hrp.Position - myHRP.Position).Magnitude
                if d < bestDist then
                    bestDist, best = d, hrp
                end
            end
        end
        return best
    end

    local function restoreMovement()
        local hum = Engine.humanoid or getMyHumanoid()
        if hum and hum.Parent then
            pcall(function()
                hum.WalkSpeed = (Engine.oldWalkSpeed and Engine.oldWalkSpeed > 0) and Engine.oldWalkSpeed or 16
                hum.JumpPower = (Engine.oldJumpPower and Engine.oldJumpPower > 0) and Engine.oldJumpPower or 50
                hum.JumpHeight = (Engine.oldJumpHeight and Engine.oldJumpHeight > 0) and Engine.oldJumpHeight or 7.2
                hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
                hum.AutoRotate = (Engine.oldAutoRotate ~= nil) and Engine.oldAutoRotate or true
                hum.PlatformStand = false
                hum.Sit = false
            end)
        end
        Engine.oldWalkSpeed  = nil
        Engine.oldJumpPower  = nil
        Engine.oldJumpHeight = nil
        Engine.oldAutoRotate = nil
        Engine.humanoid      = nil
        Engine.hrp           = nil
    end

    -- ---------- الحركة نحو الهدف ----------
    local function lookCFrame(from, to, dir, baseCF)
        local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
        if flat.Magnitude > 0.05 then
            return CFrame.lookAt(from, from + flat.Unit)
        end
        local d = dir and Vector3.new(dir.X, 0, dir.Z) or nil
        if d and d.Magnitude >= 0.01 then
            return CFrame.lookAt(from, from + d.Unit)
        end
        if baseCF then
            local _, yaw = baseCF:ToEulerAnglesYXZ()
            return CFrame.new(from) * CFrame.Angles(0, yaw, 0)
        end
        return CFrame.new(from)
    end

    local function teleportBodyLock(targetHRP)
        local myHRP = getMyHRP()
        local myHum = getMyHumanoid()
        if not myHRP or not myHum or not targetHRP then return end
        pcall(function()
            myHum.WalkSpeed = 0
            myHum.JumpPower = 0
            myHum.AutoRotate = false
            myHum:Move(Vector3.zero)
            myHum.PlatformStand = false
            myHum.Sit = false
            myHRP.CFrame = targetHRP.CFrame
            myHRP.Velocity = Vector3.zero
            myHRP.AssemblyLinearVelocity = Vector3.zero
            myHRP.RotVelocity = Vector3.zero
            myHRP.AssemblyAngularVelocity = Vector3.zero
        end)
    end

    local function teleportV2(targetHRP)
        local myHRP = getMyHRP()
        local myHum = getMyHumanoid()
        if not myHRP or not myHum or not targetHRP then return end
        pcall(function()
            myHum.WalkSpeed = 0
            myHum.JumpPower = 0
            myHum.AutoRotate = false
            myHum:Move(Vector3.zero)
            myHum.PlatformStand = false
            myHum.Sit = false

            local targetPos = targetHRP.Position
            local myPos = myHRP.Position
            local flat = Vector3.new(targetPos.X - myPos.X, 0, targetPos.Z - myPos.Z)
            local dist = math.clamp(tonumber(CONFIG.V2Distance) or 8, 0, 100)
            local goal
            if flat.Magnitude > dist then
                local scaled = myPos + flat.Unit * dist
                goal = CFrame.new(scaled.X, targetPos.Y + 0.9, scaled.Z)
            else
                goal = CFrame.new(targetPos.X, targetPos.Y + 0.9, targetPos.Z)
            end
            myHRP.CFrame = lookCFrame(goal.Position, targetPos, targetHRP.CFrame.LookVector, myHRP.CFrame)
            myHRP.Velocity = Vector3.zero
            myHRP.AssemblyLinearVelocity = Vector3.zero
            myHRP.AssemblyAngularVelocity = Vector3.zero
        end)
    end

    local function teleportToTarget(targetHRP)
        local myHRP = getMyHRP()
        local myHum = getMyHumanoid()
        if not myHRP or not myHum or not targetHRP or not targetHRP.Parent then return end

        local camera = workspace.CurrentCamera
        if camera then
            pcall(function()
                local camPos = camera.CFrame.Position
                camera.CFrame = CFrame.lookAt(camPos, targetHRP.Position)
            end)
        end

        pcall(function()
            myHum.WalkSpeed = 0
            myHum.JumpPower = 0
            myHum.AutoRotate = false
            myHum:Move(Vector3.zero)
            myHum.PlatformStand = false
            myHum.Sit = false
            myHRP.CFrame = targetHRP.CFrame
            myHRP.Velocity = Vector3.zero
            myHRP.AssemblyLinearVelocity = Vector3.zero
            myHRP.RotVelocity = Vector3.zero
            myHRP.AssemblyAngularVelocity = Vector3.zero
        end)
    end

    -- ---------- المحرك ----------
    local function startEngine()
        if Engine.running then return end
        local char = LocalPlayer.Character
        if not char then return end
        local hum = char:FindFirstChildOfClass("Humanoid")
        local hrp = char:FindFirstChild("HumanoidRootPart")
        if not hum or not hrp then return end

        Engine.humanoid      = hum
        Engine.hrp           = hrp
        Engine.oldWalkSpeed  = (hum.WalkSpeed > 0) and hum.WalkSpeed or 16
        Engine.oldJumpPower  = (hum.JumpPower > 0) and hum.JumpPower or 50
        Engine.oldJumpHeight = (hum.JumpHeight > 0) and hum.JumpHeight or 7.2
        Engine.oldAutoRotate = hum.AutoRotate
        Engine.running       = true

        pcall(function()
            hum.WalkSpeed = 0
            hum.JumpPower = 0
            hum.AutoRotate = true
            hum:Move(Vector3.zero)
            hrp.Velocity = Vector3.zero
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.RotVelocity = Vector3.zero
            hrp.AssemblyAngularVelocity = Vector3.zero
        end)

        Engine.thread = task.spawn(function()
            while Engine.running and Engine.running do
                local myHum = getMyHumanoid()
                local myHRP = getMyHRP()
                if not myHum or not myHRP or myHum.Health <= 0 then
                    break
                end
                local target = findNearestEnemy()
                if target then
                    teleportToTarget(target)
                    tryHitBat()
                else
                    pcall(function()
                        myHum.WalkSpeed = 0
                        myHum.JumpPower = 0
                        myHum.AutoRotate = false
                        myHum:Move(Vector3.zero)
                        myHRP.Velocity = Vector3.zero
                        myHRP.AssemblyLinearVelocity = Vector3.zero
                        myHRP.AssemblyAngularVelocity = Vector3.zero
                    end)
                end
                task.wait(CONFIG.LoopDelay)
            end
        end)
    end

    local function stopEngine()
        if not Engine.running then return end
        Engine.running = false
        if Engine.thread then
            pcall(function() task.cancel(Engine.thread) end)
            Engine.thread = nil
        end
        restoreMovement()
        Engine.hittingCd = false
    end

    -- ---------- الحوادث ----------
    LocalPlayer.CharacterRemoving:Connect(function()
        if Engine.running then stopEngine() end
    end)
    LocalPlayer.CharacterAdded:Connect(function(character)
        task.delay(0.5, function()
            if Engine.running and LocalPlayer.Character == character then
                startEngine()
            end
        end)
    end)

    -- ---------- API ----------
    local API = {}

    function API.Start()   startEngine()  end
    function API.Enable()  startEngine()  end
    function API.Stop()    stopEngine()   end
    function API.Disable() stopEngine()   end

    function API.Toggle()
        if Engine.running then stopEngine() else startEngine() end
        return Engine.running
    end

    function API.SetEnabled(on)
        on = on == true
        if on ~= Engine.running then
            if on then startEngine() else stopEngine() end
        end
        return Engine.running
    end

    function API.IsEnabled() return Engine.running end
    function API.IsRunning() return Engine.running end

    function API.SetVersion(v)
        batVersion = tonumber(v) == 1 and 1 or 2
        return batVersion
    end
    function API.GetVersion() return batVersion end

    function API.SetDistance(d)
        local n = tonumber((tostring(d):gsub(",", ".")))
        if n and n == n then
            CONFIG.V2Distance = math.clamp(n, 0, 100)
        end
        return CONFIG.V2Distance
    end
    function API.GetDistance() return CONFIG.V2Distance end

    -- تخزين عام
    _G.ZDuelsTPBat = API
    _G.TPBat       = API
    return API
end
]=]
local function loadTPBatV2()
    if _G.__crashduelsTPBatV2Loaded then return _G.ZDuelsTPBat end
    local okV5, fnV5 = pcall(loadstring, TP_BAT_V2_CHUNK)
    if not okV5 or type(fnV5) ~= "function" then
        warn("[Crash Duels TP Bat V2] Could not compile V2: " .. tostring(fnV5))
        return nil
    end
    local runOK, api = pcall(fnV5)
    if not runOK then
        warn("[Crash Duels TP Bat V2] Failed to load V2: " .. tostring(api))
        return nil
    end
    _G.__crashduelsTPBatV2Loaded = true
    return api or _G.ZDuelsTPBat
end
_G.crashduelsTPBatLoadV2 = loadTPBatV2

-- TP Bat V3: based on the newly supplied standalone engine (without its T hotkey/UI).
local TP_BAT_V3_CHUNK = [=[
local Players = game:GetService("Players")
local LP = Players.LocalPlayer
local CONFIG = {Range=250, LoopDelay=0.02, HealthCheck=true, TeamCheck=false, AutoBatDelay=0.08}
local Engine = {running=false, thread=nil, hittingCooldown=false, humanoid=nil, hrp=nil,
    oldWalkSpeed=nil, oldJumpPower=nil, oldJumpHeight=nil, oldAutoRotate=nil}
local savedCameraType, savedCameraSubject
local API = {alive=true}

local function getHRP()
    local c=LP.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end
local function getHumanoid()
    local c=LP.Character
    return c and c:FindFirstChildOfClass("Humanoid")
end
local function getBat()
    local c=LP.Character
    if not c then return nil end
    local tool=c:FindFirstChild("Bat")
    if tool then return tool end
    local bp=LP:FindFirstChildOfClass("Backpack") or LP:FindFirstChild("Backpack")
    if bp then
        tool=bp:FindFirstChild("Bat")
        if tool then tool.Parent=c; return tool end
    end
    return nil
end
local function tryHit()
    if Engine.hittingCooldown then return end
    Engine.hittingCooldown=true
    pcall(function()
        local bat=getBat()
        if bat then
            bat:Activate()
            local ev=bat:FindFirstChildWhichIsA("RemoteEvent")
            if ev then ev:FireServer() end
        end
    end)
    task.delay(CONFIG.AutoBatDelay,function() Engine.hittingCooldown=false end)
end
local function validEnemy(player)
    if player==LP or not player.Character then return false end
    local hum=player.Character:FindFirstChildOfClass("Humanoid")
    if not hum or (CONFIG.HealthCheck and hum.Health<=0) then return false end
    if CONFIG.TeamCheck and player.Team and player.Team==LP.Team then return false end
    local root=player.Character:FindFirstChild("HumanoidRootPart")
    if not root then return false end
    return true,root
end
local function nearestEnemy()
    local mine=getHRP()
    if not mine then return nil end
    local nearest,shortest=nil,CONFIG.Range
    for _,player in ipairs(Players:GetPlayers()) do
        local valid,root=validEnemy(player)
        if valid then
            local dist=(root.Position-mine.Position).Magnitude
            if dist<shortest then shortest=dist; nearest=root end
        end
    end
    return nearest
end
local function restoreMovement()
    local hum=Engine.humanoid or getHumanoid()
    if hum and hum.Parent then
        pcall(function()
            hum.WalkSpeed=(Engine.oldWalkSpeed and Engine.oldWalkSpeed>0) and Engine.oldWalkSpeed or 16
            hum.JumpPower=(Engine.oldJumpPower and Engine.oldJumpPower>0) and Engine.oldJumpPower or 50
            hum.JumpHeight=(Engine.oldJumpHeight and Engine.oldJumpHeight>0) and Engine.oldJumpHeight or 7.2
            hum:SetStateEnabled(Enum.HumanoidStateType.Jumping,true)
            hum.AutoRotate=(Engine.oldAutoRotate~=nil) and Engine.oldAutoRotate or true
            hum.PlatformStand=false
            hum.Sit=false
        end)
    end
    Engine.oldWalkSpeed=nil; Engine.oldJumpPower=nil; Engine.oldJumpHeight=nil; Engine.oldAutoRotate=nil
    Engine.humanoid=nil; Engine.hrp=nil
end
local function teleport(target)
    local mine,hum=getHRP(),getHumanoid()
    if not mine or not hum or not target or not target.Parent then return end
    local camera=workspace.CurrentCamera
    if camera then pcall(function() camera.CFrame=CFrame.lookAt(camera.CFrame.Position,target.Position) end) end
    pcall(function()
        hum.WalkSpeed=0; hum.JumpPower=0; hum.AutoRotate=false
        hum:Move(Vector3.zero); hum.PlatformStand=false; hum.Sit=false
        mine.CFrame=target.CFrame
        mine.Velocity=Vector3.zero; mine.AssemblyLinearVelocity=Vector3.zero
        mine.RotVelocity=Vector3.zero; mine.AssemblyAngularVelocity=Vector3.zero
    end)
end
local function stop()
    if not Engine.running then restoreMovement(); return end
    Engine.running=false
    if Engine.thread then pcall(function() task.cancel(Engine.thread) end); Engine.thread=nil end
    restoreMovement()
    local camera=workspace.CurrentCamera
    if camera then pcall(function()
        camera.CameraType=savedCameraType or Enum.CameraType.Custom
        camera.CameraSubject=getHumanoid() or savedCameraSubject
    end) end
    savedCameraType=nil; savedCameraSubject=nil; Engine.hittingCooldown=false
end
local function start()
    if not API.alive or Engine.running then return end
    local char=LP.Character
    if not char then return end
    local hum=char:FindFirstChildOfClass("Humanoid")
    local root=char:FindFirstChild("HumanoidRootPart")
    if not hum or not root or hum.Health<=0 then return end
    Engine.humanoid=hum; Engine.hrp=root
    Engine.oldWalkSpeed=hum.WalkSpeed>0 and hum.WalkSpeed or 16
    Engine.oldJumpPower=hum.JumpPower>0 and hum.JumpPower or 50
    Engine.oldJumpHeight=hum.JumpHeight>0 and hum.JumpHeight or 7.2
    Engine.oldAutoRotate=hum.AutoRotate
    local camera=workspace.CurrentCamera
    if camera then pcall(function()
        savedCameraType=camera.CameraType; savedCameraSubject=camera.CameraSubject
        camera.CameraType=Enum.CameraType.Custom; camera.CameraSubject=hum
    end) end
    Engine.running=true
    pcall(function()
        hum.WalkSpeed=0; hum.JumpPower=0; hum.AutoRotate=false; hum:Move(Vector3.zero)
        root.Velocity=Vector3.zero; root.AssemblyLinearVelocity=Vector3.zero
        root.RotVelocity=Vector3.zero; root.AssemblyAngularVelocity=Vector3.zero
    end)
    Engine.thread=task.spawn(function()
        while Engine.running and API.alive do
            local target=nearestEnemy()
            if target then
                teleport(target); tryHit()
            else
                local r,h=getHRP(),getHumanoid()
                if r and h then pcall(function()
                    h.WalkSpeed=0; h.JumpPower=0; h.AutoRotate=false; h:Move(Vector3.zero)
                    r.Velocity=Vector3.zero; r.AssemblyLinearVelocity=Vector3.zero; r.AssemblyAngularVelocity=Vector3.zero
                end) end
            end
            task.wait(CONFIG.LoopDelay)
        end
    end)
end
function API.Enable() start(); return Engine.running end
function API.Start() start(); return Engine.running end
function API.Disable() stop(); return true end
function API.Stop() stop(); return true end
function API.Toggle() if Engine.running then stop() else start() end; return Engine.running end
function API.Destroy() stop(); API.alive=false end
LP.CharacterRemoving:Connect(function() if Engine.running then stop() end end)
LP.CharacterAdded:Connect(function(character)
    task.delay(0.5,function() if API.alive and Engine.running and LP.Character==character then start() end end)
end)
return API
]=]
local function loadTPBatV3()
    if _G.__crashduelsTPBatV3Loaded and _G.ZDuelsTPBatV3 then return _G.ZDuelsTPBatV3 end
    local ok, chunk = pcall(loadstring, TP_BAT_V3_CHUNK)
    if not ok or type(chunk) ~= "function" then
        warn("[Crash Duels TP Bat V3] Could not compile V3: " .. tostring(chunk))
        return nil
    end
    local ran, api = pcall(chunk)
    if not ran then
        warn("[Crash Duels TP Bat V3] Failed to load V3: " .. tostring(api))
        return nil
    end
    _G.ZDuelsTPBatV3 = api
    _G.__crashduelsTPBatV3Loaded = true
    return api
end
_G.crashduelsTPBatLoadV3 = loadTPBatV3

local function selectTPBatMode(mode)
    if mode ~= "V1" and mode ~= "V2" and mode ~= "V3" then return end
    tpBatMode = mode
    if setTpBatModeVisual then
        pcall(setTpBatModeVisual, tpBatMode)
    end
    saveConfig()
end

local function setTPBatMode(mode)
    if mode == "Off" then
        tpBatActive = false
        if _G.crashduelsTPBatSetMode then pcall(_G.crashduelsTPBatSetMode, "Off") end
    elseif mode == "V1" or mode == "V2" or mode == "V3" then
        tpBatMode = mode
        tpBatActive = true
        if _G.crashduelsTPBatSetMode then pcall(_G.crashduelsTPBatSetMode, mode) end
    end
    if setTpBatModeVisual then pcall(setTpBatModeVisual, tpBatMode) end
    if mobBtnRefs and mobBtnRefs.tpBat then pcall(mobBtnRefs.tpBat, tpBatActive) end
end

local function toggleTPBat()
    if tpBatActive then
        setTPBatMode("Off")
    else
        setTPBatMode(tpBatMode)
    end
    saveConfig()
end

local MOB_POS_FILE="crashduels_btnpos.json"
local function loadBtnPositions()
    if not(isfile and isfile(MOB_POS_FILE)) then return {} end
    local ok,data=pcall(function() return HS:JSONDecode(readfile(MOB_POS_FILE)) end)
    if ok and type(data)=="table" then return data end; return {}
end
local function saveBtnPositions()
    if not writefile then return end; if not mobGuiRef then return end
    local out={}
    for _,child in ipairs(mobGuiRef:GetDescendants()) do
        if child:IsA("Frame") and child:GetAttribute("BtnKey") then
            local key=child:GetAttribute("BtnKey")
            out[key]={xs=child.Position.X.Scale,xo=child.Position.X.Offset,ys=child.Position.Y.Scale,yo=child.Position.Y.Offset}
        end
    end
    pcall(function() writefile(MOB_POS_FILE,HS:JSONEncode(out)) end)
end
local buildMobileButtons
local setMobileButtonsLockVisual

local function resetBtnPositions()
    if writefile then
        pcall(function() writefile(MOB_POS_FILE,HS:JSONEncode({})) end)
    end
    if mobileButtonsEnabled then
        buildMobileButtons()
    end
end
task.spawn(function() while true do task.wait(3);pcall(saveBtnPositions) end end)

local setupMedusa,stopMedusaCounter
local startAntiRagdoll,stopAntiRagdoll,startAutoLeft,stopAutoLeft,startAutoRight,stopAutoRight
local startAutoTP,stopAutoTP,enableAntiLag,disableAntiLag,enableStretchRez,disableStretchRez
local startBatAimbot,stopBatAimbot,queueAutoBatStart,runTPFloor
local enableAntiKick,disableAntiKick

local function addShimmerToLabel(lbl,color1,color2)
    local gr=Instance.new("UIGradient",lbl)
    gr.Color=ColorSequence.new({ColorSequenceKeypoint.new(0,color1 or Color3.fromRGB(255, 119, 42)),ColorSequenceKeypoint.new(0.5,color2 or Color3.fromRGB(255,255,255)),ColorSequenceKeypoint.new(1,color1 or Color3.fromRGB(255, 119, 42))})
    gr.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,0.3,0),NumberSequenceKeypoint.new(0.5,0,0),NumberSequenceKeypoint.new(1,0.3,0)})
    return gr
end
local fovConn=nil
local function applyFOV()
    if fovConn then fovConn:Disconnect();fovConn=nil end
    if displayMode~="FOV" then return end
    fovConn=RunService.RenderStepped:Connect(function()
        local cam=workspace.CurrentCamera
        if cam then cam.FieldOfView=fovValue end
    end)
end
applyFOV()

local function createRagdollBillboard(duration,labelText,color)
    if not ragdollGuiEnabled then return nil end
    local BLUE  = color or Color3.fromRGB(255, 119, 42)
    local BG    = Color3.fromRGB(10,5,12)
    local WHITE = Color3.fromRGB(255,255,255)
    local W,H   = 180,65
    local guiName="crashduelsRagdollTimer_"..labelText
    pcall(function()
        local cg=game:GetService("CoreGui");local old=cg:FindFirstChild(guiName);if old then old:Destroy() end
        local pg=LP:FindFirstChild("PlayerGui");if pg then local o=pg:FindFirstChild(guiName);if o then o:Destroy() end end
    end)
    local sg=Instance.new("ScreenGui")
    sg.Name=guiName;sg.ResetOnSpawn=false;sg.IgnoreGuiInset=true;sg.DisplayOrder=25
    pcall(function() if syn and syn.protect_gui then syn.protect_gui(sg) end end)
    if not pcall(function() sg.Parent=game:GetService("CoreGui") end) then sg.Parent=LP:WaitForChild("PlayerGui") end
    local card=Instance.new("Frame",sg)
    card.Size=UDim2.new(0,W,0,H);card.Position=UDim2.new(0.5,-W/2,0,40)
    card.BackgroundColor3=BG;card.BackgroundTransparency=0.05
    card.BorderSizePixel=0;card.ZIndex=30;card.Active=true
    Instance.new("UICorner",card).CornerRadius=UDim.new(0,10)
    local stroke=Instance.new("UIStroke",card)
    stroke.Color=BLUE;stroke.Thickness=2;stroke.Transparency=0.05
    task.spawn(function()
        local t=0
        while stroke and stroke.Parent do
            t=t+0.05
            stroke.Transparency=0.02+math.abs(math.sin(t*2.5))*0.25
            stroke.Color=Color3.fromRGB(0,math.clamp(math.floor(BLUE.G*255+math.abs(math.sin(t*1.5))*35),0,255),math.clamp(math.floor(BLUE.B*255+math.abs(math.sin(t*1.5))*25),0,255))
            task.wait(0.04)
        end
    end)
    local titleLbl=Instance.new("TextLabel",card)
    titleLbl.Size=UDim2.new(1,-12,0,22);titleLbl.Position=UDim2.new(0,6,0,4)
    titleLbl.BackgroundTransparency=1
    titleLbl.Text=(labelText=="RAGDOLL" and "RAGDOLL TIMER" or (labelText=="STONE" and "Fly TIMER" or labelText.." TIMER"))
    titleLbl.TextColor3=WHITE;titleLbl.Font=Enum.Font.GothamBlack;titleLbl.TextSize=10
    titleLbl.TextXAlignment=Enum.TextXAlignment.Center;titleLbl.ZIndex=32
    local divider=Instance.new("Frame",card)
    divider.Size=UDim2.new(1,-16,0,1);divider.Position=UDim2.new(0,8,0,28)
    divider.BackgroundColor3=BLUE;divider.BackgroundTransparency=0.5;divider.BorderSizePixel=0;divider.ZIndex=31
    local timerLbl=Instance.new("TextLabel",card)
    timerLbl.Size=UDim2.new(1,0,0,H-32);timerLbl.Position=UDim2.new(0,0,0,30)
    timerLbl.BackgroundTransparency=1;timerLbl.Text=string.format("%.1f",duration).."s"
    timerLbl.TextColor3=BLUE;timerLbl.Font=Enum.Font.GothamBlack;timerLbl.TextSize=18
    timerLbl.TextXAlignment=Enum.TextXAlignment.Center;timerLbl.ZIndex=32
    local shimmer=addShimmerToLabel(timerLbl,BLUE,WHITE)
    task.spawn(function() local t=0;while timerLbl and timerLbl.Parent do t=t+0.04;shimmer.Offset=Vector2.new(math.sin(t)*0.5,0);task.wait(0.04) end end)
    local dragStart,dragStartPos,dragging=nil,nil,false
    card.InputBegan:Connect(function(inp)
        if inp.UserInputType==Enum.UserInputType.MouseButton1 or inp.UserInputType==Enum.UserInputType.Touch then
            dragging=true;dragStart=inp.Position;dragStartPos=card.Position
            inp.Changed:Connect(function() if inp.UserInputState==Enum.UserInputState.End then dragging=false end end)
        end
    end)
    UIS.InputChanged:Connect(function(inp)
        if dragging and (inp.UserInputType==Enum.UserInputType.MouseMovement or inp.UserInputType==Enum.UserInputType.Touch) then
            local d=inp.Position-dragStart
            card.Position=UDim2.new(dragStartPos.X.Scale,dragStartPos.X.Offset+d.X,dragStartPos.Y.Scale,dragStartPos.Y.Offset+d.Y)
        end
    end)
    local startTime=tick();local conn
    conn=RunService.Heartbeat:Connect(function()
        local remaining=math.max(0,duration-(tick()-startTime))
        if remaining<=0 then conn:Disconnect();pcall(function() sg:Destroy() end)
        elseif timerLbl and timerLbl.Parent then timerLbl.Text=string.format("%.1f",remaining).."s" end
    end)
    return sg
end
local function onHumanoidStateChanged(old,new)
    local char=LP.Character;if not char then return end
    local hum=char:FindFirstChildOfClass("Humanoid");if not hum then return end
    local isRag=(new==Enum.HumanoidStateType.Physics or new==Enum.HumanoidStateType.Ragdoll or new==Enum.HumanoidStateType.FallingDown)
    if isRag and not hum.PlatformStand and not activeBatBillboard then
        activeBatBillboard=createRagdollBillboard(2.6,"RAGDOLL",Color3.fromRGB(255, 119, 42))
        task.delay(2.6,function() if activeBatBillboard then pcall(function() activeBatBillboard:Destroy() end);activeBatBillboard=nil end end)
    end
end
local function onMedusaStateChanged()
    local char=LP.Character;if not char then return end
    local hum=char:FindFirstChildOfClass("Humanoid")
    if hum and hum.PlatformStand and not activeMedusaBillboard then
        activeMedusaBillboard=createRagdollBillboard(4.5,"STONE",Color3.fromRGB(255,255,255))
        task.delay(4.5,function() if activeMedusaBillboard then pcall(function() activeMedusaBillboard:Destroy() end);activeMedusaBillboard=nil end end)
    end
end
local function setupRagdollTriggers()
    local char=LP.Character;if not char then return end
    local hum=char:FindFirstChildOfClass("Humanoid")
    if hum then hum.StateChanged:Connect(onHumanoidStateChanged);hum:GetPropertyChangedSignal("PlatformStand"):Connect(onMedusaStateChanged) end
end



local INF_JUMP_BOOST = 55
local INF_JUMP_HOLD_DELAY = 0.12
local infJumpHoldPressed = false
local infJumpHoldActive = false

UIS.JumpRequest:Connect(function()
    if not infJumpEnabled then return end
    if infJumpMode ~= "MANUAL" then return end
    local char = LP.Character
    if not char then return end
    local root = char:FindFirstChild("HumanoidRootPart")
    if root then
        root.Velocity = Vector3.new(root.Velocity.X, INF_JUMP_BOOST, root.Velocity.Z)
    end
end)

UIS.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end
    if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == Enum.KeyCode.Space then
        if infJumpMode ~= "HOLD" then return end
        infJumpHoldPressed = true
        task.delay(INF_JUMP_HOLD_DELAY, function()
            if infJumpHoldPressed and infJumpEnabled and infJumpMode == "HOLD" then
                infJumpHoldActive = true
                local char = LP.Character
                local root = char and char:FindFirstChild("HumanoidRootPart")
                if root then
                    root.Velocity = Vector3.new(root.Velocity.X, INF_JUMP_BOOST, root.Velocity.Z)
                end
            end
        end)
    end
end)

UIS.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == Enum.KeyCode.Space then
        infJumpHoldPressed = false
        infJumpHoldActive = false
    end
end)

RunService.Heartbeat:Connect(function()
    if not infJumpEnabled then return end
    local char = LP.Character
    if not char then return end
    local root = char:FindFirstChild("HumanoidRootPart")
    if not root then return end

    local hum = char:FindFirstChildOfClass("Humanoid")
    local jumpHeld = UIS:IsKeyDown(Enum.KeyCode.Space) or (hum and hum.Jump == true)
    if infJumpMode == "HOLD" and (infJumpHoldActive or jumpHeld) then
        if root.Velocity.Y < 30 then
            root.Velocity = Vector3.new(root.Velocity.X, INF_JUMP_BOOST, root.Velocity.Z)
        end
    end

    if root.Velocity.Y < -120 then
        root.Velocity = Vector3.new(root.Velocity.X, -120, root.Velocity.Z)
    end
end)

LP.CharacterAdded:Connect(function()
    infJumpHoldPressed = false
    infJumpHoldActive = false
end)

local _antiKickConns={}
enableAntiKick=function()
    antiKickEnabled=true
    task.spawn(function()
        while antiKickEnabled do
            task.wait(0.5);local char=LP.Character
            if char then
                for _,tool in ipairs(char:GetChildren()) do
                    if tool:IsA("Tool") then
                        local n=tool.Name:lower()
                        if n:find("brainrot") or n:find("skibidi") or n:find("toilet") then
                            brainrotDetected=true
                            if autoBatEnabled then autoBatEnabled=false;if resetAutoBatMotion then resetAutoBatMotion() end;if autoBatSetVisual then autoBatSetVisual(false) end end
                            if autoLeftEnabled then autoLeftEnabled=false;if autoLeftSetVisual then autoLeftSetVisual(false) end end
                            if autoRightEnabled then autoRightEnabled=false;if autoRightSetVisual then autoRightSetVisual(false) end end
                        else brainrotDetected=false end
                    end
                end
            end
        end
    end)
end
disableAntiKick=function()
    antiKickEnabled=false;brainrotDetected=false
    for _,c in ipairs(_antiKickConns) do pcall(function() c:Disconnect() end) end;_antiKickConns={}
end


_G.crashduelsMedusaCounterEnabled = medusaCounterEnabled
_G.crashduelsBatCounterEnabled = batCounterEnabled
loadstring([==[
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local LP = Players.LocalPlayer

_G.crashduelsIntegrated = _G.crashduelsIntegrated or {}
local S = _G.crashduelsIntegrated

S.antiDieEnabled = S.antiDieEnabled or false
S.antiDieHeartConn = S.antiDieHeartConn or nil
S.antiDieDeathConns = S.antiDieDeathConns or {}
S.antiDieCharAddedConn = S.antiDieCharAddedConn or nil
S.antiDieOriginal = S.antiDieOriginal or nil

function antiDieProtectChar(char)
    if not char then return end
    local hum = char:WaitForChild("Humanoid", 5)
    if not hum then return end

    if not S.antiDieOriginal or S.antiDieOriginal.hum ~= hum then
        S.antiDieOriginal = {
            hum = hum,
            maxHealth = hum.MaxHealth,
            health = hum.Health
        }
    end

    hum.MaxHealth = math.huge
    hum.Health = math.huge
    local sc = hum.StateChanged:Connect(function(_, new)
        if not S.antiDieEnabled then return end
        if new == Enum.HumanoidStateType.Dead then
            hum.Health = math.huge
            hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
        end
    end)
    table.insert(S.antiDieDeathConns, sc)
    hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
    local hc = hum:GetPropertyChangedSignal("Health"):Connect(function()
        if not S.antiDieEnabled then return end
        if hum.Health < hum.MaxHealth then hum.Health = math.huge end
    end)
    table.insert(S.antiDieDeathConns, hc)
    if S.antiDieHeartConn then S.antiDieHeartConn:Disconnect() end
    S.antiDieHeartConn = RunService.Heartbeat:Connect(function()
        if not S.antiDieEnabled then return end
        if hum and hum.Parent and hum.Health < hum.MaxHealth then hum.Health = math.huge end
    end)
end

function startAntiDie()
    if S.antiDieEnabled then return end
    S.antiDieEnabled = true
    for _, c in ipairs(S.antiDieDeathConns) do pcall(function() c:Disconnect() end) end
    S.antiDieDeathConns = {}
    if S.antiDieHeartConn then S.antiDieHeartConn:Disconnect(); S.antiDieHeartConn = nil end
    if S.antiDieCharAddedConn then S.antiDieCharAddedConn:Disconnect(); S.antiDieCharAddedConn = nil end
    if LP.Character then antiDieProtectChar(LP.Character) end
    S.antiDieCharAddedConn = LP.CharacterAdded:Connect(function(c)
        if not S.antiDieEnabled then return end
        task.wait(0.1)
        for _, c2 in ipairs(S.antiDieDeathConns) do pcall(function() c2:Disconnect() end) end
        S.antiDieDeathConns = {}
        antiDieProtectChar(c)
    end)
end

function stopAntiDie()
    S.antiDieEnabled = false

    for _, c in ipairs(S.antiDieDeathConns) do
        pcall(function() c:Disconnect() end)
    end
    S.antiDieDeathConns = {}

    if S.antiDieHeartConn then
        pcall(function() S.antiDieHeartConn:Disconnect() end)
        S.antiDieHeartConn = nil
    end

    if S.antiDieCharAddedConn then
        pcall(function() S.antiDieCharAddedConn:Disconnect() end)
        S.antiDieCharAddedConn = nil
    end

    local original = S.antiDieOriginal
    local hum = original and original.hum
    if hum and hum.Parent then
        pcall(function()
            hum:SetStateEnabled(Enum.HumanoidStateType.Dead, true)
        end)
        pcall(function()
            hum.MaxHealth = original.maxHealth or 100
        end)
        pcall(function()
            hum.Health = math.min(original.health or hum.MaxHealth, hum.MaxHealth)
        end)
    end

    S.antiDieOriginal = nil
end

S.BODY_LOCK_RANGE = 1000
S.BODY_LOCK_SPEED = 42
S.bodyLockEnabled = S.bodyLockEnabled or false
S.bodyLockConnection = S.bodyLockConnection or nil

function getBodyLockClosestTarget()
    local char = LP.Character
    if not char then return nil, math.huge end
    local root = char:FindFirstChild("HumanoidRootPart")
    if not root then return nil, math.huge end
    local myPos = root.Position
    local closest, minDist = nil, math.huge
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LP then
            local targetChar = plr.Character
            if targetChar then
                local tRoot = targetChar:FindFirstChild("HumanoidRootPart")
                local hum = targetChar:FindFirstChildOfClass("Humanoid")
                if tRoot and hum and hum.Health > 0 then
                    local dist = (tRoot.Position - myPos).Magnitude
                    if dist < minDist then minDist, closest = dist, tRoot end
                end
            end
        end
    end
    return closest, minDist
end

function bodyLockTick()
    local char = LP.Character
    if not char then return end
    local root = char:FindFirstChild("HumanoidRootPart")
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not root or not hum then return end
    local target, dist = getBodyLockClosestTarget()
    if not target or dist > S.BODY_LOCK_RANGE then
        hum.AutoRotate = true
        return
    end
    hum.AutoRotate = false
    local targetVel = target.AssemblyLinearVelocity
    local speed = targetVel.Magnitude
    local predictTime = math.clamp(speed / 80, 0.08, 0.35)
    local predictedPos = target.Position + targetVel * predictTime
    local targetHead = target.Parent and target.Parent:FindFirstChild("Head")
    local targetHeight = targetHead and targetHead.Position.Y or target.Position.Y
    local myHeight = root.Position.Y + (hum.HipHeight or 0)
    local heightDiff = targetHeight - myHeight
    local verticalCorrection = math.clamp(heightDiff * 0.15, -1.5, 1.5)
    local flatTarget = Vector3.new(predictedPos.X, root.Position.Y + verticalCorrection, predictedPos.Z)
    local toTarget = flatTarget - root.Position
    if toTarget.Magnitude > 0.1 then
        local goalCF = CFrame.lookAt(root.Position, flatTarget)
        local diffCF = root.CFrame:Inverse() * goalCF
        local _, ry, _ = diffCF:ToEulerAnglesXYZ()
        ry = math.clamp(ry, -2.5, 2.5)
        root.AssemblyAngularVelocity = root.CFrame:VectorToWorldSpace(Vector3.new(0, ry * S.BODY_LOCK_SPEED, 0))
    end
end

function startBodyLock()
    if S.bodyLockConnection then return end
    S.bodyLockEnabled = true
    S.bodyLockConnection = RunService.RenderStepped:Connect(function()
        if S.bodyLockEnabled then bodyLockTick() end
    end)
end

function stopBodyLock()
    S.bodyLockEnabled = false
    if S.bodyLockConnection then S.bodyLockConnection:Disconnect(); S.bodyLockConnection = nil end
    local char = LP.Character
    if char then
        local root = char:FindFirstChild("HumanoidRootPart")
        local hum = char:FindFirstChildOfClass("Humanoid")
        if root then root.AssemblyAngularVelocity = Vector3.zero end
        if hum then hum.AutoRotate = true end
    end
end

S.unwalkEnabled = S.unwalkEnabled or false
S.unwalkSavedAnimate = S.unwalkSavedAnimate or nil

function enableUnwalk()
    if S.unwalkEnabled then return end
    local char = LP.Character
    if not char then return end
    local animate = char:FindFirstChild("Animate")
    local humanoid = char:FindFirstChildOfClass("Humanoid")
    if animate then
        if not S.unwalkSavedAnimate then S.unwalkSavedAnimate = animate:Clone() end
        if humanoid then
            for _, track in ipairs(humanoid:GetPlayingAnimationTracks()) do
                pcall(function() track:Stop(0) end)
            end
        end
        animate:Destroy()
        S.unwalkEnabled = true
    end
end

function disableUnwalk()
    if not S.unwalkEnabled then return end
    local char = LP.Character
    if not char then S.unwalkEnabled = false; return end
    local humanoid = char:FindFirstChildOfClass("Humanoid")
    if not char:FindFirstChild("Animate") and S.unwalkSavedAnimate then
        local newAnimate = S.unwalkSavedAnimate:Clone()
        newAnimate.Parent = char
        task.wait()
        if humanoid then humanoid:ChangeState(Enum.HumanoidStateType.Running) end
        S.unwalkEnabled = false
    end
end

S.integratedCharacterConn = S.integratedCharacterConn or LP.CharacterAdded:Connect(function(char)
    task.wait(0.15)
    if S.antiDieEnabled then antiDieProtectChar(char) end
    if S.unwalkEnabled then
        S.unwalkEnabled = false
        task.wait()
        enableUnwalk()
    end
end)

function applyIntegratedTest(key, on)
    if key == "test1" then
        if on then startAntiDie() else stopAntiDie() end
    elseif key == "test2" then
        if on then startBodyLock() else stopBodyLock() end
    elseif key == "test3" then
        if on then enableUnwalk() else disableUnwalk() end
    end
end
_G.crashduelsApplyIntegratedTest = function(key, on)
    return applyIntegratedTest(key, on == true)
end
]==])()

local KB = {
    DropBrainrot = {kb = nil, gp = nil},
    AutoLeft = {kb = nil, gp = nil},
    AutoRight = {kb = nil, gp = nil},
    AutoBat = {kb = nil, gp = nil},
    AutoPlay = {kb = nil, gp = nil},
    TPDown = {kb = nil, gp = nil},
    GuiHide = {kb = nil, gp = nil},
    SpeedToggle = {kb = nil, gp = nil},
    LaggerToggle = {kb = nil, gp = nil},
    TPBat = {kb = nil, gp = nil}
}

local AP_L1,AP_L2=Vector3.new(-476.47,-6.28,92.73),Vector3.new(-483.12,-4.95,94.81)
local AP_R1,AP_R2=Vector3.new(-476.16,-6.52,25.62),Vector3.new(-483.06,-5.03,25.48)
local isStealing=false
local Conns={antiRag=nil,batCounter=nil,anchor={}}
local MEDUSA_COOLDOWN=25;local batCounterDebounce=false
local modeValLbl;local lastMoveDir=Vector3.new(0,0,0)
local MOVE_KEYS={[Enum.KeyCode.W]=true,[Enum.KeyCode.A]=true,[Enum.KeyCode.S]=true,[Enum.KeyCode.D]=true,[Enum.KeyCode.Up]=true,[Enum.KeyCode.Down]=true,[Enum.KeyCode.Left]=true,[Enum.KeyCode.Right]=true}
local function isRagdollState(hum)
    if not hum then return true end;local st=hum:GetState()
    return hum.PlatformStand or st==Enum.HumanoidStateType.Physics or st==Enum.HumanoidStateType.Ragdoll or st==Enum.HumanoidStateType.FallingDown
end
RunService.Stepped:Connect(function()
    for _,p in ipairs(Players:GetPlayers()) do if p~=LP and p.Character then for _,part in ipairs(p.Character:GetDescendants()) do if part:IsA("BasePart") then part.CanCollide=false end end end end
end)

local spoofedVelocity = Vector3.zero


local function getActiveMoveSpeed()
    return getCurrentSpeedValue()
end

local function applyVelocitySpeed(speed)
    local char = LP.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local root = char and char:FindFirstChild("HumanoidRootPart")

    if not char or not hum or not root or hum.Health <= 0 then return end
    if isRagdollState(hum) then
        lastMoveDir = Vector3.zero
        return
    end
    if autoBatEnabled or autoLeftEnabled or autoRightEnabled then return end

    local dir = hum.MoveDirection
    if dir.Magnitude > 0.05 then
        local unit = dir.Unit
        lastMoveDir = unit
        root.AssemblyLinearVelocity = Vector3.new(unit.X * speed, root.AssemblyLinearVelocity.Y, unit.Z * speed)
    end
end

-- Disabled duplicate Crash speed loop; use CrashDuels's speed controller only.
LP.CharacterAdded:Connect(function(char)
    task.wait(0.5)
    setupRagdollTriggers()
    if medusaCounterEnabled and _G.crashduelsSetupMedusa then _G.crashduelsSetupMedusa(char) end
    if batCounterEnabled and _G.crashduelsStartBatCounter then _G.crashduelsStartBatCounter() end
end)
if LP.Character then
    setupRagdollTriggers()
end
local alConn,arConn=nil,nil;local alPhase,arPhase=1,1
stopAutoLeft=function()
    if alConn then alConn:Disconnect();alConn=nil end;alPhase=1
    local char=LP.Character;if char then local h=char:FindFirstChildOfClass("Humanoid");if h then h:Move(Vector3.zero,false) end end
    if autoLeftSetVisual then autoLeftSetVisual(false) end
    if mobBtnRefs.autoLeft then mobBtnRefs.autoLeft(false) end
end
stopAutoRight=function()
    if arConn then arConn:Disconnect();arConn=nil end;arPhase=1
    local char=LP.Character;if char then local h=char:FindFirstChildOfClass("Humanoid");if h then h:Move(Vector3.zero,false) end end
    if autoRightSetVisual then autoRightSetVisual(false) end
    if mobBtnRefs.autoRight then mobBtnRefs.autoRight(false) end
end
startAutoLeft=function()
    if alConn then alConn:Disconnect() end;alPhase=1
    alConn=RunService.Heartbeat:Connect(function()
        if not autoLeftEnabled then return end
        local char=LP.Character;if not char then return end
        local hrp=char:FindFirstChild("HumanoidRootPart");local hum=char:FindFirstChildOfClass("Humanoid");if not hrp or not hum then return end
        if isRagdollState(hum) then hum:Move(Vector3.zero,false);return end
        local spd=getAutoPathSpeed()
        if alPhase==1 then
            local tgt=Vector3.new(AP_L1.X,hrp.Position.Y,AP_L1.Z)
            if (tgt-hrp.Position).Magnitude<1 then alPhase=2;local d=AP_L2-hrp.Position;local mv=Vector3.new(d.X,0,d.Z).Unit;hum:Move(mv,false)
            applyImpulseForVelocity(hrp, Vector3.new(mv.X*spd, hrp.Velocity.Y, mv.Z*spd));return end
            local d=AP_L1-hrp.Position;local mv=Vector3.new(d.X,0,d.Z).Unit;hum:Move(mv,false)
            applyImpulseForVelocity(hrp, Vector3.new(mv.X*spd, hrp.Velocity.Y, mv.Z*spd))
        elseif alPhase==2 then
            local tgt=Vector3.new(AP_L2.X,hrp.Position.Y,AP_L2.Z)
            if (tgt-hrp.Position).Magnitude<1 then hum:Move(Vector3.zero,false);applyImpulseZero(hrp);autoLeftEnabled=false;if alConn then alConn:Disconnect();alConn=nil end;alPhase=1;if autoLeftSetVisual then autoLeftSetVisual(false) end;if mobBtnRefs.autoLeft then mobBtnRefs.autoLeft(false) end;return end
            local d=AP_L2-hrp.Position;local mv=Vector3.new(d.X,0,d.Z).Unit;hum:Move(mv,false)
            applyImpulseForVelocity(hrp, Vector3.new(mv.X*spd, hrp.Velocity.Y, mv.Z*spd))
        end
    end)
end
startAutoRight=function()
    if arConn then arConn:Disconnect() end;arPhase=1
    arConn=RunService.Heartbeat:Connect(function()
        if not autoRightEnabled then return end
        local char=LP.Character;if not char then return end
        local hrp=char:FindFirstChild("HumanoidRootPart");local hum=char:FindFirstChildOfClass("Humanoid");if not hrp or not hum then return end
        if isRagdollState(hum) then hum:Move(Vector3.zero,false);return end
        local spd=getAutoPathSpeed()
        if arPhase==1 then
            local tgt=Vector3.new(AP_R1.X,hrp.Position.Y,AP_R1.Z)
            if (tgt-hrp.Position).Magnitude<1 then arPhase=2;local d=AP_R2-hrp.Position;local mv=Vector3.new(d.X,0,d.Z).Unit;hum:Move(mv,false)
            applyImpulseForVelocity(hrp, Vector3.new(mv.X*spd, hrp.Velocity.Y, mv.Z*spd));return end
            local d=AP_R1-hrp.Position;local mv=Vector3.new(d.X,0,d.Z).Unit;hum:Move(mv,false)
            applyImpulseForVelocity(hrp, Vector3.new(mv.X*spd, hrp.Velocity.Y, mv.Z*spd))
        elseif arPhase==2 then
            local tgt=Vector3.new(AP_R2.X,hrp.Position.Y,AP_R2.Z)
            if (tgt-hrp.Position).Magnitude<1 then hum:Move(Vector3.zero,false);applyImpulseZero(hrp);autoRightEnabled=false;if arConn then arConn:Disconnect();arConn=nil end;arPhase=1;if autoRightSetVisual then autoRightSetVisual(false) end;if mobBtnRefs.autoRight then mobBtnRefs.autoRight(false) end;return end
            local d=AP_R2-hrp.Position;local mv=Vector3.new(d.X,0,d.Z).Unit;hum:Move(mv,false)
            applyImpulseForVelocity(hrp, Vector3.new(mv.X*spd, hrp.Velocity.Y, mv.Z*spd))
        end
    end)
end


-- ==================== FULL AUTO PLAY (V1 route, no Semi mode) ====================
local autoPlayEnabled = false
local autoPlayConn = nil
local autoPlayWaypointIndex = 1
autoPlayWaypointsLeft = {
    Vector3.new(-475.86,-7,91.97),
    Vector3.new(-485.83,-7,97.37),
    Vector3.new(-475.86,-7,91.97),
    Vector3.new(-476.35,-7,27.88),
    Vector3.new(-477.09,-7,19.85),
}
autoPlayWaypointsRight = {
    Vector3.new(-475.84,-7,28.81),
    Vector3.new(-486.04,-7,23.32),
    Vector3.new(-475.51,-7,29.01),
    Vector3.new(-476.43,-7,91.61),
    Vector3.new(-476.27,-7,98.86),
}

getAutoPlayWaypoints = function()
    local plots = workspace:FindFirstChild("Plots")
    if plots then
        for _, plot in ipairs(plots:GetChildren()) do
            local sign = plot:FindFirstChild("PlotSign")
            local yourBase = sign and sign:FindFirstChild("YourBase")
            if yourBase and yourBase.Enabled then
                local target = plot:FindFirstChild("AnimalTarget", true)
                local refPos = target and target.Position
                if not refPos then
                    local delivery = plot:FindFirstChild("DeliveryHitbox")
                    refPos = delivery and delivery.Position
                end
                if refPos then
                    local leftDist = (refPos - autoPlayWaypointsLeft[1]).Magnitude
                    local rightDist = (refPos - autoPlayWaypointsRight[1]).Magnitude
                    -- The source route labels are reversed relative to the plot-side comparison.
                    return (leftDist <= rightDist) and autoPlayWaypointsRight or autoPlayWaypointsLeft
                end
                local pivotPos
                pcall(function()
                    local pivot = plot:GetPivot()
                    if pivot then pivotPos = pivot.Position end
                end)
                if pivotPos then
                    return (pivotPos.Z >= 60) and autoPlayWaypointsRight or autoPlayWaypointsLeft
                end
            end
        end
    end
    local char = LP.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    return (root and root.Position.Z >= 60) and autoPlayWaypointsRight or autoPlayWaypointsLeft
end

stopAutoPlay = function()
    autoPlayEnabled = false
    autoPlayWaypointIndex = 1
    if autoPlayConn then
        pcall(function() autoPlayConn:Disconnect() end)
        autoPlayConn = nil
    end
    local char = LP.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if root then
        local velocity = root.AssemblyLinearVelocity
        root.AssemblyLinearVelocity = Vector3.new(0, velocity.Y, 0)
    end
    if mobBtnRefs and mobBtnRefs.autoPlay then pcall(mobBtnRefs.autoPlay, false) end

    -- Turn Auto Carry off only if Auto Play enabled it; preserve a user's
    -- pre-existing Auto Carry setting.
    if _G.__crashduelsAutoPlayOwnsAutoCarry == true then
        _G.__crashduelsAutoPlayOwnsAutoCarry = nil
        if setAutoCarryEnabled then pcall(setAutoCarryEnabled, false) end
    else
        _G.__crashduelsAutoPlayOwnsAutoCarry = nil
    end
    if saveConfig then pcall(saveConfig) end
end

startAutoPlay = function()
    if autoPlayConn then pcall(function() autoPlayConn:Disconnect() end); autoPlayConn = nil end
    autoPlayEnabled = true
    autoPlayWaypointIndex = 1

    -- Match the source Auto Play behavior: enable Auto Carry Speed while
    -- Auto Play runs, but preserve it if the user already had it enabled.
    if _G.__crashduelsAutoPlayOwnsAutoCarry == nil then
        _G.__crashduelsAutoPlayOwnsAutoCarry = autoCarryEnabled ~= true
    end
    if not autoCarryEnabled then setAutoCarryEnabled(true) end

    -- Only one movement automation should control the character at a time.
    if autoLeftEnabled then
        autoLeftEnabled = false
        stopAutoLeft()
        if autoLeftSetVisual then pcall(autoLeftSetVisual, false) end
    end
    if autoRightEnabled then
        autoRightEnabled = false
        stopAutoRight()
        if autoRightSetVisual then pcall(autoRightSetVisual, false) end
    end
    if autoBatEnabled then
        stopBatAimbot()
        if autoBatSetVisual then pcall(autoBatSetVisual, false) end
    end
    if mobBtnRefs then
        if mobBtnRefs.autoLeft then pcall(mobBtnRefs.autoLeft, false) end
        if mobBtnRefs.autoRight then pcall(mobBtnRefs.autoRight, false) end
        if mobBtnRefs.autoBat then pcall(mobBtnRefs.autoBat, false) end
        if mobBtnRefs.autoPlay then pcall(mobBtnRefs.autoPlay, true) end
    end

    local waypoints = getAutoPlayWaypoints()
    autoPlayConn = RunService.Heartbeat:Connect(function(dt)
        if not autoPlayEnabled then return end
        if not autoCarryEnabled then setAutoCarryEnabled(true) end
        local char = LP.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not root or not hum or hum.Health <= 0 then return end
        if isRagdollState and isRagdollState(hum) then
            hum:Move(Vector3.zero, false)
            return
        end

        local wp = waypoints[autoPlayWaypointIndex]
        if not wp then return end
        local pos = root.Position
        local targetXZ = Vector3.new(wp.X, 0, wp.Z)
        local currentXZ = Vector3.new(pos.X, 0, pos.Z)
        local delta = targetXZ - currentXZ
        local distance = delta.Magnitude

        if distance <= 1.1 then
            local velocity = root.AssemblyLinearVelocity
            root.AssemblyLinearVelocity = Vector3.new(0, velocity.Y, 0)
            if autoPlayWaypointIndex >= #waypoints then
                -- Full mode waits at the final point until the steal is complete.
                if LP:GetAttribute("Stealing") ~= true then
                    stopAutoPlay()
                end
                return
            end
            autoPlayWaypointIndex = autoPlayWaypointIndex + 1
            return
        end

        local direction = delta.Magnitude > 0.001 and delta.Unit or Vector3.zero
        -- Source-style path speed selection, adapted to this script's settings.
        local speed = (getAutoPathSpeed and getAutoPathSpeed(autoPlayWaypointIndex) or NS or 59) + 1
        if distance < 1.5 then
            speed = speed * math.clamp(distance / 1.5, 0.6, 1)
        end
        speed = math.min(speed, distance / math.max(dt or 1/60, 1/240))
        local currentVelocity = root.AssemblyLinearVelocity
        applyImpulseForVelocity(root, Vector3.new(direction.X * speed, currentVelocity.Y, direction.Z * speed))
        hum:Move(direction, false)
    end)
end

toggleAutoPlay = function()
    if autoPlayEnabled then
        stopAutoPlay()
    else
        startAutoPlay()
        if saveConfig then pcall(saveConfig) end
    end
end

_G.crashduelsAutoPlaySetEnabled = function(on)
    if on then
        if not autoPlayEnabled then startAutoPlay() end
    elseif autoPlayEnabled then
        stopAutoPlay()
    end
end

LP.CharacterAdded:Connect(function()
    task.wait(0.5)
    if autoPlayEnabled then startAutoPlay() end
end)

_G.crashduelsDoAutoTPDown = function(force)
    local char=LP.Character;if not char then return end;local hrp=char:FindFirstChild("HumanoidRootPart");if not hrp then return end
    local hum2=char:FindFirstChildOfClass("Humanoid");if not hum2 then return end
    if not force then if hum2.FloorMaterial~=Enum.Material.Air then return end;if not(hrp.Position.Y>=autoTPHeight) then return end end
    hrp.CFrame=CFrame.new(hrp.Position.X,-7.00,hrp.Position.Z)*CFrame.Angles(0,select(2,hrp.CFrame:ToEulerAnglesYXZ()),0)
    applyImpulseZero(hrp)
end

startAutoTP=function()
    if autoTPConn then task.cancel(autoTPConn);autoTPConn=nil end
    autoTPConn=task.spawn(function() while autoTPEnabled do task.wait(0.1);pcall(function() _G.crashduelsDoAutoTPDown(false) end) end end)
end

stopAutoTP=function() autoTPEnabled=false;if autoTPConn then task.cancel(autoTPConn);autoTPConn=nil end end

_G.crashduelsDoUltraTPDown = function()
    local character=LP.Character
    if not character then return end
    local hrp=character:FindFirstChild("HumanoidRootPart")
    local humanoid=character:FindFirstChildOfClass("Humanoid")
    if not hrp or not humanoid or humanoid.Health<=0 then return end

    local origin=hrp.Position+Vector3.new(0,2,0)
    local direction=Vector3.new(0,-1000,0)
    local params=RaycastParams.new()
    params.FilterType=Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances={character}
    params.IgnoreWater=true

    local hit=workspace:Raycast(origin,direction,params)
    if not hit then return end

    local rootHalfY=hrp.Size.Y*0.5
    local hip=humanoid.HipHeight or 0
    local targetY=hit.Position.Y+rootHalfY+hip+0.15
    local _,yaw,_=hrp.CFrame:ToEulerAnglesYXZ()

    hrp.CFrame=CFrame.new(hrp.Position.X,targetY,hrp.Position.Z)*CFrame.Angles(0,yaw,0)
    hrp.AssemblyLinearVelocity=Vector3.zero
    hrp.AssemblyAngularVelocity=Vector3.zero
end

-- TP DOWN - Standalone behavior
-- Keybind: G (the existing UI/keybind system calls this function)
-- Teleports player to Y = -7 and clears momentum.
runTPFloor=function()
    local char=LP.Character
    if not char then return end

    local hrp=char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end

    -- Keep current Y rotation, teleport to TP_HEIGHT (-7).
    local _,yaw=hrp.CFrame:ToEulerAnglesYXZ()
    hrp.CFrame=CFrame.new(hrp.Position.X,-7,hrp.Position.Z)
        *CFrame.Angles(0,yaw,0)

    -- Kill all momentum so it drops clean.
    hrp.AssemblyLinearVelocity=Vector3.zero
    hrp.AssemblyAngularVelocity=Vector3.zero
end

_G.__crashduelsStretchName="crashduels_Stretch"
enableStretchRez=function()
    stretchRezEnabled=true;if stretchRezConn then stretchRezConn:Disconnect() end
    pcall(function() RunService:UnbindFromRenderStep(_G.__crashduelsStretchName) end)
    pcall(function() RunService:BindToRenderStep(_G.__crashduelsStretchName,Enum.RenderPriority.Last.Value-1,function()
        local cam=workspace.CurrentCamera
        if cam then cam.CFrame=cam.CFrame*CFrame.new(0,0,0,1,0,0,0,stretchRezValue,0,0,0,1) end
    end) end)
end
disableStretchRez=function() stretchRezEnabled=false;pcall(function() RunService:UnbindFromRenderStep(_G.__crashduelsStretchName) end) end

-- Reference Anti Lag implementation: incremental scanning and queued DescendantAdded work.
local _adaptAntiLagActive=false
local _adaptAntiLagDescConn=nil
local _adaptAntiLagQueueToken=0
local _adaptAntiLagDefaults={}
local _adaptAntiLagTerrainDefaults={}
local _adaptAntiLagHiddenObstacleVolumes={}
local function _adaptIsBaseObstacleVolume(obj)
    if not obj or not obj:IsA("BasePart") then return false end
    local events=workspace:FindFirstChild("Events")
    if not events or not obj:IsDescendantOf(events) then return false end
    local parent=obj.Parent
    while parent and parent~=events do
        if parent.Name=="ObstacleVolumes" then return true end
        parent=parent.Parent
    end
    return false
end
local function _adaptApplyAntiLag(obj)
    pcall(function()
        if obj:IsA("BasePart") then
            if _adaptIsBaseObstacleVolume(obj) then
                if _adaptAntiLagHiddenObstacleVolumes[obj]==nil then
                    _adaptAntiLagHiddenObstacleVolumes[obj]=obj.LocalTransparencyModifier
                end
                obj.LocalTransparencyModifier=1
            end
            obj.Material=Enum.Material.Plastic
            obj.Reflectance=0
            obj.CastShadow=false
        elseif obj:IsA("Decal") or obj:IsA("Texture") then
            obj.Transparency=1
        elseif obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam")
            or obj:IsA("Fire") or obj:IsA("Smoke") or obj:IsA("Sparkles") then
            obj.Enabled=false
        elseif obj:IsA("PointLight") or obj:IsA("SpotLight") or obj:IsA("SurfaceLight") then
            obj.Enabled=false
        elseif obj:IsA("AnimationController") or obj:IsA("Animator") then
            for _,track in ipairs(obj:GetPlayingAnimationTracks()) do
                pcall(function() track:Stop(0) end)
            end
        end
    end)
end
_G._AdaptStartAntiLag=function()
    if _adaptAntiLagActive then return end
    _adaptAntiLagActive=true
    _adaptAntiLagQueueToken+=1
    local token=_adaptAntiLagQueueToken
    _adaptAntiLagDefaults={
        Brightness=Lighting.Brightness,
        FogEnd=Lighting.FogEnd,
        FogStart=Lighting.FogStart,
        Diffuse=Lighting.EnvironmentDiffuseScale,
        Specular=Lighting.EnvironmentSpecularScale,
        Ambient=Lighting.Ambient,
        GlobalShadows=Lighting.GlobalShadows,
    }
    pcall(function()
        Lighting.GlobalShadows=false
        Lighting.FogEnd=1e10
        Lighting.FogStart=1e10
        Lighting.EnvironmentDiffuseScale=0
        Lighting.EnvironmentSpecularScale=0
        Lighting.Brightness=1.5
        Lighting.Ambient=Color3.fromRGB(60,60,60)
    end)
    pcall(function()
        local terrain=workspace.Terrain
        _adaptAntiLagTerrainDefaults={
            Decoration=terrain.Decoration,
            WaterWaveSize=terrain.WaterWaveSize,
            WaterWaveSpeed=terrain.WaterWaveSpeed,
            WaterReflectance=terrain.WaterReflectance,
            WaterTransparency=terrain.WaterTransparency,
        }
        terrain.Decoration=false
        terrain.WaterWaveSize=0
        terrain.WaterWaveSpeed=0
        terrain.WaterReflectance=0
        terrain.WaterTransparency=1
    end)
    pcall(function()
        settings().Rendering.QualityLevel=Enum.QualityLevel.Level01
        settings().Rendering.MeshPartDetailLevel=Enum.MeshPartDetailLevel.Level01
    end)
    for _,effect in ipairs(Lighting:GetChildren()) do
        pcall(function()
            if effect:IsA("BlurEffect") or effect:IsA("SunRaysEffect") or effect:IsA("ColorCorrectionEffect")
                or effect:IsA("BloomEffect") or effect:IsA("DepthOfFieldEffect") then
                effect.Enabled=false
            end
        end)
    end

    local queue,head,tail={},1,0
    local queueRunning=false
    local function queueObject(obj)
        if not _adaptAntiLagActive or token~=_adaptAntiLagQueueToken or not obj then return end
        tail+=1;queue[tail]=obj
        if queueRunning then return end
        queueRunning=true
        task.spawn(function()
            while _adaptAntiLagActive and token==_adaptAntiLagQueueToken and head<=tail do
                local count=math.min(80,tail-head+1)
                for _=1,count do
                    local nextObject=queue[head]
                    queue[head]=nil;head+=1
                    if nextObject then _adaptApplyAntiLag(nextObject) end
                end
                task.wait()
            end
            queueRunning=false
        end)
    end
    task.spawn(function()
        local descendants=workspace:GetDescendants()
        for index,obj in ipairs(descendants) do
            if not _adaptAntiLagActive or token~=_adaptAntiLagQueueToken then return end
            _adaptApplyAntiLag(obj)
            if index%200==0 then task.wait() end
        end
    end)
    if _adaptAntiLagDescConn then _adaptAntiLagDescConn:Disconnect() end
    _adaptAntiLagDescConn=workspace.DescendantAdded:Connect(queueObject)
    _G._AdaptAntiLagDescConn=_adaptAntiLagDescConn
end
_G._AdaptStopAntiLag=function()
    _adaptAntiLagActive=false
    _adaptAntiLagQueueToken+=1
    if _adaptAntiLagDescConn then _adaptAntiLagDescConn:Disconnect();_adaptAntiLagDescConn=nil end
    _G._AdaptAntiLagDescConn=nil
    for part,originalTransparency in pairs(_adaptAntiLagHiddenObstacleVolumes) do
        pcall(function() if part and part.Parent then part.LocalTransparencyModifier=originalTransparency end end)
    end
    table.clear(_adaptAntiLagHiddenObstacleVolumes)
    pcall(function()
        for key,value in pairs(_adaptAntiLagDefaults) do
            if key=="GlobalShadows" then Lighting.GlobalShadows=value
            elseif key=="Brightness" then Lighting.Brightness=value
            elseif key=="FogEnd" then Lighting.FogEnd=value
            elseif key=="FogStart" then Lighting.FogStart=value
            elseif key=="Diffuse" then Lighting.EnvironmentDiffuseScale=value
            elseif key=="Specular" then Lighting.EnvironmentSpecularScale=value
            elseif key=="Ambient" then Lighting.Ambient=value end
        end
        local terrain=workspace.Terrain
        for key,value in pairs(_adaptAntiLagTerrainDefaults) do pcall(function() terrain[key]=value end) end
        for _,effect in ipairs(Lighting:GetChildren()) do
            if effect:IsA("BlurEffect") or effect:IsA("SunRaysEffect") or effect:IsA("ColorCorrectionEffect")
                or effect:IsA("BloomEffect") or effect:IsA("DepthOfFieldEffect") then
                pcall(function() effect.Enabled=true end)
            end
        end
    end)
end

enableAntiLag=function()
    if antiLagEnabled then return end
    antiLagEnabled=true
    removeAccessoriesEnabled=true
    pcall(_G._AdaptStartAntiLag)
    if setAntiLagVisual then pcall(setAntiLagVisual,true) end
end
disableAntiLag=function()
    antiLagEnabled=false
    removeAccessoriesEnabled=false
    pcall(_G._AdaptStopAntiLag)
    if setAntiLagVisual then pcall(setAntiLagVisual,false) end
end

-- Shiny Graphic (adapted from the supplied reference script).
_G.AceShinyGraphics=_G.AceShinyGraphics or {shinyEnabled=false,runtimeOn=false,shinyConns={},shinyOriginals={}}
local _shinyState=_G.AceShinyGraphics
_shinyState.shinePart = function(obj)
    pcall(function()
        if obj:IsA("BasePart") then
            _shinyState.shinyOriginals[obj]=_shinyState.shinyOriginals[obj]
                or {Material=obj.Material,Reflectance=obj.Reflectance,CastShadow=obj.CastShadow}
            obj.Material=Enum.Material.SmoothPlastic
            obj.Reflectance=0.75
            obj.CastShadow=false
        end
    end)
end
_shinyState.shinyEffect = function(class,name)
    local inst=Lighting:FindFirstChild(name)
    if inst and not inst:IsA(class) then pcall(function() inst:Destroy() end);inst=nil end
    if not inst then inst=Instance.new(class);inst.Name=name;inst.Parent=Lighting end
    return inst
end
_shinyState.start = function()
    shinyGraphicsEnabled=true
    _shinyState.shinyEnabled=true
    if _shinyState.runtimeOn then return end
    _shinyState.runtimeOn=true
    for _,obj in ipairs(workspace:GetDescendants()) do _shinyState.shinePart(obj) end
    for _,conn in ipairs(_shinyState.shinyConns or {}) do pcall(function() conn:Disconnect() end) end
    _shinyState.shinyConns={}
    table.insert(_shinyState.shinyConns,workspace.DescendantAdded:Connect(function(obj)
        if _shinyState.shinyEnabled then _shinyState.shinePart(obj) end
    end))
    pcall(function()
        local bloom=_shinyState.shinyEffect("BloomEffect","AceShinyBloom")
        bloom.Intensity,bloom.Size,bloom.Threshold,bloom.Enabled=1.6,52,0.75,true
        local rays=_shinyState.shinyEffect("SunRaysEffect","AceShinySunRays")
        rays.Intensity,rays.Spread,rays.Enabled=0.55,1,true
        local cc=_shinyState.shinyEffect("ColorCorrectionEffect","AceShinyColorCorrection")
        cc.Saturation,cc.Contrast,cc.Brightness,cc.Enabled=0.9,0.22,0.07,true
    end)
end
_shinyState.stop = function()
    shinyGraphicsEnabled=false
    _shinyState.shinyEnabled=false
    _shinyState.runtimeOn=false
    for _,conn in ipairs(_shinyState.shinyConns or {}) do pcall(function() conn:Disconnect() end) end
    _shinyState.shinyConns={}
    for obj,saved in pairs(_shinyState.shinyOriginals or {}) do
        pcall(function() if obj and obj.Parent then obj.Material=saved.Material;obj.Reflectance=saved.Reflectance;obj.CastShadow=saved.CastShadow end end)
    end
    _shinyState.shinyOriginals={}
    for _,name in ipairs({"AceShinyBloom","AceShinySunRays","AceShinyColorCorrection"}) do
        local inst=Lighting:FindFirstChild(name)
        if inst then pcall(function() inst:Destroy() end) end
    end
end

-- FPS Boost (Visual toggle). Reversible where Roblox exposes writable properties.
fpsBoostApi.isLocalAsset=function(obj)
    local character=player and player.Character
    if not character or not obj then return false end
    local ok,inside=pcall(function() return obj==character or obj:IsDescendantOf(character) end)
    return ok and inside==true
end

fpsBoostApi.remember=function(obj, props)
    if fpsBoostOriginalObjects[obj] then return end
    local saved={}
    for _,prop in ipairs(props) do
        pcall(function() saved[prop]=obj[prop] end)
    end
    fpsBoostOriginalObjects[obj]=saved
end

fpsBoostApi.optimize=function(obj)
    if not fpsBoostEnabled or not obj or fpsBoostApi.isLocalAsset(obj) then return end
    pcall(function()
        if obj:IsA("Model") then
            fpsBoostApi.remember(obj,{"LevelOfDetail"})
            obj.LevelOfDetail=Enum.ModelLevelOfDetail.Disabled
        elseif obj:IsA("MeshPart") then
            fpsBoostApi.remember(obj,{"CastShadow","DoubleSided","RenderFidelity"})
            obj.CastShadow=false
            obj.DoubleSided=false
            obj.RenderFidelity=Enum.RenderFidelity.Performance
        elseif obj:IsA("BasePart") then
            fpsBoostApi.remember(obj,{"CastShadow","Material","Reflectance"})
            obj.CastShadow=false
            obj.Material=Enum.Material.Plastic
            obj.Reflectance=0
        elseif obj:IsA("Decal") or obj:IsA("Texture") then
            fpsBoostApi.remember(obj,{"Transparency"})
            obj.Transparency=1
        elseif obj:IsA("SpecialMesh") then
            fpsBoostApi.remember(obj,{"TextureId"})
            obj.TextureId=""
        elseif obj:IsA("Fire") or obj:IsA("SpotLight") or obj:IsA("Smoke")
            or obj:IsA("Sparkles") or obj:IsA("ParticleEmitter")
            or obj:IsA("Trail") or obj:IsA("Beam") then
            fpsBoostApi.remember(obj,{"Enabled"})
            obj.Enabled=false
        end
    end)
end

fpsBoostApi.enable=function()
    if fpsBoostEnabled then return end
    fpsBoostEnabled=true
    if not fpsBoostOriginalLighting then
        pcall(function()
            fpsBoostOriginalLighting={
                GlobalShadows=Lighting.GlobalShadows, FogEnd=Lighting.FogEnd,
                FogStart=Lighting.FogStart, Diffuse=Lighting.EnvironmentDiffuseScale,
                Specular=Lighting.EnvironmentSpecularScale, Brightness=Lighting.Brightness,
                Ambient=Lighting.Ambient,
            }
            local terrain=workspace:FindFirstChildOfClass("Terrain") or workspace.Terrain
            fpsBoostOriginalTerrain={
                Decoration=terrain.Decoration, WaterWaveSize=terrain.WaterWaveSize,
                WaterWaveSpeed=terrain.WaterWaveSpeed, WaterReflectance=terrain.WaterReflectance,
                WaterTransparency=terrain.WaterTransparency,
            }
        end)
    end
    pcall(function() if type(setfpscap)=="function" then setfpscap(999999) end end)
    for _,obj in ipairs(workspace:GetDescendants()) do fpsBoostApi.optimize(obj) end
    pcall(function()
        Lighting.GlobalShadows=false
        Lighting.FogEnd=10000000000
        Lighting.FogStart=0
        Lighting.EnvironmentDiffuseScale=0.5
        Lighting.EnvironmentSpecularScale=0.5
        local terrain=workspace:FindFirstChildOfClass("Terrain") or workspace.Terrain
        terrain.Decoration=false
        terrain.WaterWaveSize=0
        terrain.WaterWaveSpeed=0
        terrain.WaterReflectance=0
        terrain.WaterTransparency=0.7
    end)
    for _,effect in ipairs(Lighting:GetChildren()) do
        if effect:IsA("BlurEffect") or effect:IsA("SunRaysEffect") or effect:IsA("DepthOfFieldEffect") then
            fpsBoostApi.remember(effect,{"Enabled"})
            pcall(function() effect.Enabled=false end)
        end
    end
    if fpsBoostConn then fpsBoostConn:Disconnect() end
    fpsBoostConn=workspace.DescendantAdded:Connect(function(obj)
        if fpsBoostEnabled then task.spawn(fpsBoostApi.optimize,obj) end
    end)
    if fpsBoostLightingConn then fpsBoostLightingConn:Disconnect() end
    fpsBoostLightingConn=Lighting.ChildAdded:Connect(function(effect)
        if fpsBoostEnabled and (effect:IsA("BlurEffect") or effect:IsA("SunRaysEffect") or effect:IsA("DepthOfFieldEffect")) then
            fpsBoostApi.remember(effect,{"Enabled"})
            pcall(function() effect.Enabled=false end)
        end
    end)
end

fpsBoostApi.disable=function()
    if not fpsBoostEnabled then return end
    fpsBoostEnabled=false
    if fpsBoostConn then fpsBoostConn:Disconnect(); fpsBoostConn=nil end
    if fpsBoostLightingConn then fpsBoostLightingConn:Disconnect(); fpsBoostLightingConn=nil end
    for obj,props in pairs(fpsBoostOriginalObjects) do
        if obj and obj.Parent then
            for prop,value in pairs(props) do pcall(function() obj[prop]=value end) end
        end
        fpsBoostOriginalObjects[obj]=nil
    end
    pcall(function()
        local saved=fpsBoostOriginalLighting
        if saved then
            Lighting.GlobalShadows=saved.GlobalShadows
            Lighting.FogEnd=saved.FogEnd
            Lighting.FogStart=saved.FogStart
            Lighting.EnvironmentDiffuseScale=saved.Diffuse
            Lighting.EnvironmentSpecularScale=saved.Specular
            Lighting.Brightness=saved.Brightness
            Lighting.Ambient=saved.Ambient
        end
        local terrain=workspace:FindFirstChildOfClass("Terrain") or workspace.Terrain
        local savedTerrain=fpsBoostOriginalTerrain
        if savedTerrain then
            terrain.Decoration=savedTerrain.Decoration
            terrain.WaterWaveSize=savedTerrain.WaterWaveSize
            terrain.WaterWaveSpeed=savedTerrain.WaterWaveSpeed
            terrain.WaterReflectance=savedTerrain.WaterReflectance
            terrain.WaterTransparency=savedTerrain.WaterTransparency
        end
    end)
    pcall(function() if type(setfpscap)=="function" then setfpscap(60) end end)
end

fpsBoostApi.setEnabled=function(on)
    fpsBoostWanted=(on==true)
    if fpsBoostWanted then fpsBoostApi.enable() else fpsBoostApi.disable() end
end

loadstring([==[
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local LP = Players.LocalPlayer
local Conns = _G.crashduelsConns or {antiRag=nil,batCounter=nil,anchor={}}
_G.crashduelsConns = Conns
local function findMedusa()
    local c=LP.Character;if not c then return nil end
    for _,t in ipairs(c:GetChildren()) do if t:IsA("Tool") then local n=t.Name:lower();if n:find("medusa") or n:find("head") or n:find("stone") then return t end end end
    local bp=LP:FindFirstChild("Backpack");if bp then for _,t in ipairs(bp:GetChildren()) do if t:IsA("Tool") then local n=t.Name:lower();if n:find("medusa") or n:find("head") or n:find("stone") then return t end end end end
    return nil
end
local function useMedusaCounter()
    if medusaDebounce then return end;if MEDUSA_COOLDOWN>(tick()-medusaLastUsed) then return end
    local c=LP.Character;if not c then return end;medusaDebounce=true
    local med=findMedusa();if not med then medusaDebounce=false;return end
    if med.Parent~=c then local hum2=c:FindFirstChildOfClass("Humanoid");if hum2 then hum2:EquipTool(med) end end
    pcall(function() med:Activate() end);medusaLastUsed=tick();medusaDebounce=false
end
local function onAnchorChanged(part)
    return part:GetPropertyChangedSignal("Anchored"):Connect(function()
        if part.Anchored and part.Transparency==1 then
            if medusaCounterEnabled then
                useMedusaCounter()
            end
        end
    end)
end
local function setupMedusa(char)
    for _,c in pairs(Conns.anchor) do pcall(function() c:Disconnect() end) end;Conns.anchor={}
    if not char then return end
    for _,part in ipairs(char:GetDescendants()) do if part:IsA("BasePart") then table.insert(Conns.anchor,onAnchorChanged(part)) end end
    table.insert(Conns.anchor,char.DescendantAdded:Connect(function(part) if part:IsA("BasePart") then table.insert(Conns.anchor,onAnchorChanged(part)) end end))
end
local function stopMedusaCounter() for _,c in pairs(Conns.anchor) do pcall(function() c:Disconnect() end) end;Conns.anchor={} end
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local localPlayer = Players.LocalPlayer

local BatCounter = {
    on = false,
    mode = "V1",
    connection = nil,
    debounce = false,
    hitCooldown = false,
    lastV2 = 0,
}

local BAT_NAMES = {
    "Bat", "Slap", "Iron Slap", "Gold Slap", "Diamond Slap",
    "Emerald Slap", "Ruby Slap", "Dark Matter Slap", "Flame Slap",
    "Nuclear Slap", "Galaxy Slap", "Glitched Slap",
}

BatCounter.isRagdolled = function(character, includeGettingUp)
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if not humanoid then return false end
    local state = humanoid:GetState()
    if state == Enum.HumanoidStateType.Physics
        or state == Enum.HumanoidStateType.Ragdoll
        or state == Enum.HumanoidStateType.FallingDown then
        return true
    end
    if includeGettingUp and state == Enum.HumanoidStateType.GettingUp then
        return true
    end
    return false
end

BatCounter.getBat = function(character)
    local backpack = localPlayer:FindFirstChildOfClass("Backpack")
    for _, container in ipairs({character, backpack}) do
        if container then
            for _, child in ipairs(container:GetChildren()) do
                if child:IsA("Tool") then
                    local name = child.Name:lower()
                    if name:find("bat")
                        or name:find("slap")
                        or name:find("sword")
                        or name:find("knife") then
                        return child
                    end
                end
            end
        end
    end
    return nil
end

BatCounter.hit = function(character)
    if BatCounter.hitCooldown then return end
    BatCounter.hitCooldown = true
    pcall(function()
        local bat = BatCounter.getBat(character)
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        if not bat or not humanoid then return end
        if bat.Parent ~= character then
            humanoid:EquipTool(bat)
        end
        bat:Activate()
        local remote = bat:FindFirstChildWhichIsA("RemoteEvent")
        if remote then
            remote:FireServer()
        end
    end)
    task.delay(0.08, function()
        BatCounter.hitCooldown = false
    end)
end

BatCounter.closestAnimalCarrier = function()
    local character = localPlayer.Character
    local hrp = character and character:FindFirstChild("HumanoidRootPart")
    if not hrp then return nil end
    local closest, minDist = nil, 12
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= localPlayer and player.Character then
            local targetHrp = player.Character:FindFirstChild("HumanoidRootPart")
            local targetHum = player.Character:FindFirstChildOfClass("Humanoid")
            if targetHrp and targetHum and targetHum.Health > 0 then
                local carrying = false
                for _, child in ipairs(player.Character:GetChildren()) do
                    if child:IsA("Tool") then
                        if child:FindFirstChild("Handle")
                            or child.Name:find("Animal")
                            or child.Name:find("Pet") then
                            carrying = true
                            break
                        end
                    end
                end
                local dist = (targetHrp.Position - hrp.Position).Magnitude
                if carrying and dist < minDist then
                    minDist = dist
                    closest = player
                end
            end
        end
    end
    return closest
end

BatCounter.runV2 = function(character)
    if BatCounter.debounce or (tick() - BatCounter.lastV2 < 0.01) then return end
    local target = BatCounter.closestAnimalCarrier()
    if not target or BatCounter.isRagdolled(target.Character, false) then return end
    local hrp = character:FindFirstChild("HumanoidRootPart")
    local targetHrp = target.Character and target.Character:FindFirstChild("HumanoidRootPart")
    if not hrp or not targetHrp then return end
    BatCounter.debounce = true
    BatCounter.lastV2 = tick()
    pcall(function()
        local goal = targetHrp.Position + Vector3.new(0, 0.9, 0)
        if (hrp.Position - goal).Magnitude > 6 then
            hrp.CFrame = CFrame.new(goal)
        end
        BatCounter.hit(character)
        task.delay(0.05, function() BatCounter.hit(character) end)
        task.delay(0.15, function() BatCounter.hit(character) end)
    end)
    task.delay(0.2, function()
        BatCounter.debounce = false
    end)
end

BatCounter.start = function()
    if BatCounter.connection then return end
    BatCounter.connection = RunService.Heartbeat:Connect(function()
        if not BatCounter.on or BatCounter.debounce then return end
        local character = localPlayer.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        if not character or not humanoid or humanoid.Health <= 0 then return end
        if BatCounter.mode == "V2" then
            if BatCounter.isRagdolled(character, true) then
                BatCounter.runV2(character)
            end
            return
        end
        if BatCounter.isRagdolled(character, false) then
            BatCounter.debounce = true
            task.spawn(function()
                task.wait(0.15)
                BatCounter.hit(character)
                task.wait(0.3)
                BatCounter.debounce = false
            end)
        end
    end)
end

BatCounter.stop = function()
    if BatCounter.connection then
        BatCounter.connection:Disconnect()
        BatCounter.connection = nil
    end
    BatCounter.debounce = false
    BatCounter.hitCooldown = false
end

BatCounter.toggle = function()
    BatCounter.on = not BatCounter.on
    batCounterEnabled = BatCounter.on
    if BatCounter.on then
        BatCounter.start()
    else
        BatCounter.stop()
    end
    if setBatCounterVisual then pcall(setBatCounterVisual, BatCounter.on) end
end

_G.crashduelsSetBatCounter = function(on)
    BatCounter.on = on == true
    batCounterEnabled = BatCounter.on
    if BatCounter.on then BatCounter.start() else BatCounter.stop() end
    if setBatCounterVisual then pcall(setBatCounterVisual, BatCounter.on) end
end
_G.crashduelsBatCounterEnabled = function() return BatCounter.on end
_G.crashduelsStartBatCounter = BatCounter.start
_G.crashduelsStopBatCounter = BatCounter.stop
_G.crashduelsBatCounter = BatCounter

_G.crashduelsSetupMedusa = setupMedusa
_G.crashduelsStopMedusaCounter = stopMedusaCounter

]==])()
_G._crashduelsGetBackground = function() return backgroundImage end

loadstring([==[

local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local LP = Players.LocalPlayer

local CONFIG = {
    NORMAL_SPEED      = 58,
    LAGGER_SPEED      = 40,

    HEIGHT_OFFSET     = 3.7,    -- ← V1 يطلع فوق العدو
    YVEL_MULTIPLIER   = 19.5,   -- مضاعف السرعة العمودية
    MIN_GROUND_LIFT   = 13,     -- أقل رفع على الأرض
    YVEL_MAX_UP       = 110,    -- أقصى Y إيجابي
    YVEL_MAX_DOWN     = -70,    -- أقصى Y سلبي

    PREDICT_MULT      = 0.14,   -- مضاعف توقع السرعة
    LOOK_AHEAD        = 0.3,    -- تقدم في اتجاه النظر

    ROTATION_SPEED    = 42,

    CHASE_LERP        = 0.8,

    SWING_COOLDOWN    = 0.08,
    SWING_DISTANCE    = 5,      -- مسافة أقل من هذه → يضرب
}

local enabled       = false
local chaseConn     = nil
local swingCooldown = 0

local function getSpeed()
    if _G.AmbitiousGetCurrentSpeedValue then
        local spd = _G.AmbitiousGetCurrentSpeedValue()
        if spd and spd < 45 then
            return CONFIG.LAGGER_SPEED
        end
    end
    return CONFIG.NORMAL_SPEED
end

local function getClosestEnemy()
    local char = LP.Character
    local myRoot = char and char:FindFirstChild("HumanoidRootPart")
    if not myRoot then return nil, math.huge end

    local closest, minDist = nil, math.huge

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LP and plr.Character then
            local tRoot = plr.Character:FindFirstChild("HumanoidRootPart")
            local hum = plr.Character:FindFirstChildOfClass("Humanoid")
            if tRoot and hum and hum.Health > 0 then
                local dist = (tRoot.Position - myRoot.Position).Magnitude
                if dist < minDist then
                    minDist = dist
                    closest = tRoot
                end
            end
        end
    end

    return closest, minDist
end

local function getBat()
    local char = LP.Character
    if not char then return nil end

    for _, tool in ipairs(char:GetChildren()) do
        if tool:IsA("Tool") then
            local n = tool.Name:lower()
            if n:find("bat") or n:find("slap") then
                return tool
            end
        end
    end

    local bp = LP:FindFirstChildOfClass("Backpack")
    if bp then
        for _, tool in ipairs(bp:GetChildren()) do
            if tool:IsA("Tool") then
                local n = tool.Name:lower()
                if n:find("bat") or n:find("slap") then
                    return tool
                end
            end
        end
    end

    return nil
end

local function trySwing()
    if tick() - swingCooldown < CONFIG.SWING_COOLDOWN then return end

    local bat = getBat()
    if not bat then return end

    if bat.Parent ~= LP.Character then
        local hum = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
        if hum then pcall(function() hum:EquipTool(bat) end) end
    end

    pcall(function() bat:Activate() end)
    swingCooldown = tick()
end

local function startChase()
    if chaseConn then chaseConn:Disconnect() end

    chaseConn = RunService.RenderStepped:Connect(function()
        if not enabled then return end

        local char = LP.Character
        if not char then return end

        local root = char:FindFirstChild("HumanoidRootPart")
        local hum  = char:FindFirstChildOfClass("Humanoid")
        if not root or not hum then return end

        local st = hum:GetState()
        if hum.PlatformStand or st == Enum.HumanoidStateType.Physics
           or st == Enum.HumanoidStateType.Ragdoll then
            return
        end

        local bat = getBat()
        if bat and bat.Parent ~= char then
            pcall(function() hum:EquipTool(bat) end)
        end

        local target, dist = getClosestEnemy()
        if not target then return end

        hum.AutoRotate = false

        local myPos     = root.Position
        local targetPos = target.Position
        local targetVel = target.AssemblyLinearVelocity

        local predictPos = targetPos
            + targetVel * CONFIG.PREDICT_MULT
            + target.CFrame.LookVector * CONFIG.LOOK_AHEAD

        local direction = predictPos - myPos
        if direction.Magnitude < 0.01 then return end

        local flatDir = Vector3.new(direction.X, 0, direction.Z)
        if flatDir.Magnitude < 0.01 then return end
        flatDir = flatDir.Unit

        local chaseSpeed = getSpeed()

        local desiredHeight = targetPos.Y + CONFIG.HEIGHT_OFFSET
        local yVel = (desiredHeight - myPos.Y) * CONFIG.YVEL_MULTIPLIER

        yVel = yVel + targetVel.Y * 0.8

        if hum.FloorMaterial ~= Enum.Material.Air then
            yVel = math.max(yVel, CONFIG.MIN_GROUND_LIFT)
        end

        yVel = math.clamp(yVel, CONFIG.YVEL_MAX_DOWN, CONFIG.YVEL_MAX_UP)

        local desiredVel = Vector3.new(
            flatDir.X * chaseSpeed,
            yVel,
            flatDir.Z * chaseSpeed
        )
        root.AssemblyLinearVelocity = root.AssemblyLinearVelocity:Lerp(desiredVel, CONFIG.CHASE_LERP)

        local predictTime = math.clamp(targetVel.Magnitude / 150, 0.05, 0.2)
        local predictedPos = targetPos + targetVel * predictTime

        local toPredict = predictedPos - myPos
        if toPredict.Magnitude > 0.1 then
            local goalCF = CFrame.lookAt(myPos, predictedPos)
            local diffCF = root.CFrame:Inverse() * goalCF
            local rx, ry, rz = diffCF:ToEulerAnglesXYZ()
            rx = math.clamp(rx, -2.5, 2.5)
            ry = math.clamp(ry, -2.5, 2.5)
            rz = math.clamp(rz, -2.5, 2.5)
            root.AssemblyAngularVelocity = root.CFrame:VectorToWorldSpace(
                Vector3.new(
                    rx * CONFIG.ROTATION_SPEED,
                    ry * CONFIG.ROTATION_SPEED,
                    rz * CONFIG.ROTATION_SPEED
                )
            )
        end

        if dist <= CONFIG.SWING_DISTANCE then
            trySwing()
        end
    end)
end

local function setEnabled(on)
    enabled = on and true or false

    if enabled then
        local hum = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
        if hum then hum.AutoRotate = false end

        startChase()

    else
        if chaseConn then chaseConn:Disconnect(); chaseConn = nil end

        local char = LP.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        local hum  = char and char:FindFirstChildOfClass("Humanoid")

        if root then
            pcall(function()
                root.AssemblyLinearVelocity = Vector3.zero
                root.AssemblyAngularVelocity = Vector3.zero
            end)
        end
        if hum then hum.AutoRotate = true end

    end
end

LP.CharacterAdded:Connect(function()
    if enabled then
        task.wait(0.5)
        setEnabled(false)
        task.wait(0.1)
        setEnabled(true)
    end
end)

_G.crashduelsNewBatAimbotSetEnabled = setEnabled

]==])()
startNormalBatAimbot=function()
    autoBatEnabled=true
    if _G.crashduelsNewBatAimbotSetEnabled then
        pcall(_G.crashduelsNewBatAimbotSetEnabled,true)
    end
end
stopNormalBatAimbot=function()
    autoBatEnabled=false
    if _G.crashduelsNewBatAimbotSetEnabled then
        pcall(_G.crashduelsNewBatAimbotSetEnabled,false)
    end
end

queueAutoBatStart=function()
    startBatAimbot()
end



-- Aimbot Bypass implementation (selectable from Combat)
do
    pcall(function()
        loadstring([==[
-- ============================================================

-- BYPASS AIMBOT - STANDALONE

-- Chase mode: BYPASS (يستخدم Pathfinding لتجاوز العوائق)

-- بدون UI - يشتغل بحرف E

-- ============================================================

local Players          = game:GetService("Players")

local RunService       = game:GetService("RunService")

local UserInputService = game:GetService("UserInputService")

local LP = Players.LocalPlayer

-- ============================================================

-- الإعدادات

-- ============================================================

local CONFIG = {

    ToggleKey  = Enum.KeyCode.E,

    Speed      = 58,        -- سرعة المطاردة

    LaggerSpeed = 40,       -- سرعة المطاردة في وضع Lagger

    AutoSwing  = false,      -- يضرب تلقائياً

    SwingCD    = 0.08,      -- cooldown بين كل ضربة

}

-- ============================================================

-- الحالة

-- ============================================================

local State = {

    Enabled = false,

    Conn    = nil,

    Target  = nil,

    SwingCD = false,

}

-- ============================================================

-- دوال مساعدة

-- ============================================================

local function getRoot()

    local char = LP.Character

    return char and char:FindFirstChild("HumanoidRootPart")

end

local function getHumanoid()

    local char = LP.Character

    return char and char:FindFirstChildOfClass("Humanoid")

end

local function findBat()

    local char = LP.Character

    if not char then return nil end
    if _G.crashduelsAimbotAutoMedusa ~= false then
        for _,tool in ipairs(char:GetChildren()) do
            if tool:IsA("Tool") and tool.Name:lower():find("medusa",1,true) then return tool end
        end
        local bp=LP:FindFirstChild("Backpack")
        if bp then for _,tool in ipairs(bp:GetChildren()) do
            if tool:IsA("Tool") and tool.Name:lower():find("medusa",1,true) then return tool end
        end end
    end

    for _, tool in ipairs(char:GetChildren()) do

        if tool:IsA("Tool") and (tool.Name:lower():find("bat") or tool.Name:lower():find("slap")) then

            return tool

        end

    end

    local bp = LP:FindFirstChild("Backpack") or LP:FindFirstChildOfClass("Backpack")

    if bp then

        for _, tool in ipairs(bp:GetChildren()) do

            if tool:IsA("Tool") and (tool.Name:lower():find("bat") or tool.Name:lower():find("slap")) then

                return tool

            end

        end

    end

    return nil

end

-- ============================================================

-- PATHFINDING MODULE (نسخة مصغّرة من AmbitiousPathfind)

-- ============================================================

local Pathfind = {}

Pathfind.cfg = {

    PROBE      = 14,

    ANGLES     = {18, 36, 54, 72, 90},

    WALL_Y     = 0.6,

    WP_REACH   = 4,

    RECOMPUTE  = 1.25,

    GOAL_DRIFT = 6,

}

Pathfind.paths = {}

Pathfind.svc = nil

function Pathfind.rayParams()

    local params = RaycastParams.new()

    local ignore = {}

    local ch = LP.Character

    if ch then ignore[#ignore + 1] = ch end

    for _, plr in ipairs(Players:GetPlayers()) do

        if plr ~= LP and plr.Character then ignore[#ignore + 1] = plr.Character end

    end

    params.FilterDescendantsInstances = ignore

    params.FilterType = Enum.RaycastFilterType.Exclude

    params.IgnoreWater = true

    return params

end

function Pathfind.blocked(origin, dir, dist, params)

    local res = workspace:Raycast(origin, dir * dist, params)

    if not res then return false end

    if math.abs(res.Normal.Y) > Pathfind.cfg.WALL_Y then return false end

    return true

end

function Pathfind.steer(origin, dir, dist)

    if dir.Magnitude < 0.01 then return dir end

    dir = dir.Unit

    local C = Pathfind.cfg

    dist = dist or C.PROBE

    local params = Pathfind.rayParams()

    local low = origin - Vector3.new(0, 2, 0)

    if not Pathfind.blocked(origin, dir, dist, params)

       and not Pathfind.blocked(low, dir, dist, params) then

        return dir

    end

    for _, deg in ipairs(C.ANGLES) do

        for _, sign in ipairs({1, -1}) do

            local rot = CFrame.Angles(0, math.rad(deg * sign), 0)

            local cand = rot:VectorToWorldSpace(dir)

            cand = Vector3.new(cand.X, 0, cand.Z)

            if cand.Magnitude > 0.01 then

                cand = cand.Unit

                if not Pathfind.blocked(origin, cand, dist, params)

                   and not Pathfind.blocked(low, cand, dist, params) then

                    return cand

                end

            end

        end

    end

    return dir

end

function Pathfind.reset(key)

    Pathfind.paths[key] = nil

end

function Pathfind.dirTo(key, from, goal, opts)

    local C = Pathfind.cfg

    local st = Pathfind.paths[key]

    local now = os.clock()

    local recompute = (opts and tonumber(opts.recompute)) or C.RECOMPUTE

    local drift     = (opts and tonumber(opts.drift))     or C.GOAL_DRIFT

    if st and st.goal and (st.goal - goal).Magnitude > drift then

        st = nil

    end

    if not st then

        st = {goal = goal, wp = nil, i = 1, computing = false, last = 0}

        Pathfind.paths[key] = st

    end

    if not st.computing and (not st.wp or (now - st.last) > recompute) then

        st.computing = true

        st.last = now

        st.goal = goal

        local origin = from

        task.spawn(function()

            local ok, path = pcall(function()

                Pathfind.svc = Pathfind.svc or game:GetService("PathfindingService")

                local p = Pathfind.svc:CreatePath({

                    AgentRadius = 2.5,

                    AgentHeight = 5,

                    AgentCanJump = true,

                    WaypointSpacing = 6,

                })

                p:ComputeAsync(origin, goal)

                return p

            end)

            local cur = Pathfind.paths[key]

            if cur ~= st then return end

            st.computing = false

            if ok and path and path.Status == Enum.PathStatus.Success then

                local pts = path:GetWaypoints()

                st.wp = pts

                st.i = math.min(2, #pts)

            else

                st.wp = nil

            end

        end)

    end

    local wp = st.wp

    if not wp or #wp == 0 then return nil end

    while st.i <= #wp do

        local p = wp[st.i].Position

        local d = Vector3.new(p.X - from.X, 0, p.Z - from.Z)

        if d.Magnitude > C.WP_REACH then

            if d.Magnitude < 0.01 then return nil end

            return d.Unit

        end

        st.i = st.i + 1

    end

    return nil

end

-- ============================================================

-- إيجاد أقرب عدو

-- ============================================================

local function getClosestEnemy()

    local root = getRoot()

    if not root then return nil end

    local closest, minDist = nil, math.huge

    for _, plr in ipairs(Players:GetPlayers()) do

        if plr ~= LP and plr.Character then

            local tRoot = plr.Character:FindFirstChild("HumanoidRootPart")

            local hum   = plr.Character:FindFirstChildOfClass("Humanoid")

            if tRoot and hum and hum.Health > 0 then

                local dist = (tRoot.Position - root.Position).Magnitude

                if dist < minDist then

                    minDist = dist

                    closest = tRoot

                end

            end

        end

    end

    return closest

end

-- ============================================================

-- Chase Speed

-- ============================================================

local function getChaseSpeed()
    return math.clamp(tonumber(_G.crashduelsAimbotSpeed) or CONFIG.Speed,1,200)
end

-- ============================================================

-- BYPASS CHASE LOOP (القلب - نفس منطق الكود الأصلي)

-- ============================================================

local function startBypass()

    if State.Conn then

        State.Conn:Disconnect()

        State.Conn = nil

    end

    local hum0 = getHumanoid()

    if hum0 then hum0.AutoRotate = false end

    State.Conn = RunService.RenderStepped:Connect(function()

        if not State.Enabled then return end

        local char = LP.Character

        if not char then return end

        local root = char:FindFirstChild("HumanoidRootPart")

        if not root then return end

        local hum = char:FindFirstChildOfClass("Humanoid")

        if not hum or hum.Health <= 0 then return end

        -- اجعل الـ Bat في اليد

        local bat = char:FindFirstChildOfClass("Tool") or findBat()

        if bat and bat.Parent ~= char then

            pcall(function() hum:EquipTool(bat) end)

        end

        local target = getClosestEnemy()

        if not target then return end

        State.Target = target

        -- ============================================

        -- BYPASS CHASE LOGIC (من الكود الأصلي حرفياً)

        -- ============================================

        local myPos     = root.Position

        local targetPos = target.Position

        local direction = targetPos - myPos

        local flatDir   = Vector3.new(direction.X, 0, direction.Z)

        if flatDir.Magnitude > 0 then flatDir = flatDir.Unit else flatDir = Vector3.zero end

        -- Pathfinding: احسب اتجاه جديد لتجاوز العوائق

        if flatDir.Magnitude > 0 then

            local pd = Pathfind.dirTo("aimbot", myPos, targetPos,

                         {recompute = 0.35, drift = 4})

            if pd then flatDir = pd end

        end

        local chaseSpeed = getChaseSpeed()

        -- الـ BYPASS يستخدم +3.7 فوق العدو (هذا هو السلوك الأصلي)

        local desiredHeight = targetPos.Y + 3.7

        local yVel = (desiredHeight - myPos.Y) * 19.5

        if hum.FloorMaterial ~= Enum.Material.Air then

            yVel = math.max(yVel, 13)

        end

        yVel = math.clamp(yVel, -70, 110)

        local desiredVel = Vector3.new(flatDir.X * chaseSpeed, yVel, flatDir.Z * chaseSpeed)

        root.AssemblyLinearVelocity = root.AssemblyLinearVelocity:Lerp(desiredVel, 0.8)

        -- الدوران نحو العدو (بدون prediction - النقطة الحقيقية)

        local toTarget = targetPos - myPos

        if toTarget.Magnitude > 0.1 then

            local goalCF = CFrame.lookAt(myPos, targetPos)

            local diffCF = root.CFrame:Inverse() * goalCF

            local rx, ry, rz = diffCF:ToEulerAnglesXYZ()

            rx = math.clamp(rx, -2.5, 2.5)

            ry = math.clamp(ry, -2.5, 2.5)

            rz = math.clamp(rz, -2.5, 2.5)

            root.AssemblyAngularVelocity = root.CFrame:VectorToWorldSpace(Vector3.new(rx * 42, ry * 42, rz * 42))

        end

        -- Auto Swing (بدون شرط المسافة - يضرب من بعيد)

        if CONFIG.AutoSwing and _G.crashduelsAimbotAutoSwing ~= false and not (_G.crashduelsHasHeldMedusa and _G.crashduelsHasHeldMedusa()) and bat and not State.SwingCD then

            State.SwingCD = true

            pcall(function() bat:Activate() end)

            task.delay(CONFIG.SwingCD, function()

                State.SwingCD = false

            end)

        end

    end)

end

-- ============================================================

-- START / STOP

-- ============================================================

local function startAimbot()

    if State.Enabled then return end

    State.Enabled = true

    startBypass()


end

local function stopAimbot()

    if not State.Enabled then return end

    State.Enabled = false

    if State.Conn then

        State.Conn:Disconnect()

        State.Conn = nil

    end

    Pathfind.reset("aimbot")

    local c = LP.Character

    local root = c and c:FindFirstChild("HumanoidRootPart")

    if root then

        root.AssemblyLinearVelocity  = Vector3.zero

        root.AssemblyAngularVelocity = Vector3.zero

    end

    local hum = c and c:FindFirstChildOfClass("Humanoid")

    if hum then hum.AutoRotate = true end


end

local function toggleAimbot()

    if State.Enabled then stopAimbot() else startAimbot() end

end

-- ============================================================


_G.crashduelsBypassAimbotSetEnabled = function(on)
    if on == true then
        startAimbot()
    else
        stopAimbot()
    end
end

]==])()
    end)
end



-- Aimbot V1 implementation (replaced with the supplied Bypass Aimbot)
do
    pcall(function()
        loadstring([==[
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local LocalPlayer = Players.LocalPlayer

local CONFIG = {
    AIMBOT_SPEED = 60,
    ATTACK_RANGE = 8,
    MAX_RANGE = 200,
    STEER_STRENGTH = 0.9,
}

local state = {
    enabled = false,
    heartbeat = nil,
    safety = nil,
    target = nil,
    lastSwing = 0,
    swingCooldown = 0.08,
    oldAutoRotate = nil,
}

local function getWeapon()
    local character = LocalPlayer.Character
    if not character then return nil end
    if _G.crashduelsAimbotAutoMedusa ~= false then
        for _,item in ipairs(character:GetChildren()) do
            if item:IsA("Tool") and item.Name:lower():find("medusa",1,true) then return item end
        end
        local bp=LocalPlayer:FindFirstChild("Backpack")
        if bp then for _,item in ipairs(bp:GetChildren()) do
            if item:IsA("Tool") and item.Name:lower():find("medusa",1,true) then return item end
        end end
    end
    for _, item in ipairs(character:GetChildren()) do
        if item:IsA("Tool") then
            local name = item.Name:lower()
            if name:find("bat") or name:find("slap") or name:find("sword") or name:find("knife") or name:find("weapon") then
                return item
            end
        end
    end
    local backpack = LocalPlayer:FindFirstChild("Backpack")
    if backpack then
        for _, item in ipairs(backpack:GetChildren()) do
            if item:IsA("Tool") then
                local name = item.Name:lower()
                if name:find("bat") or name:find("slap") or name:find("sword") or name:find("knife") or name:find("weapon") then
                    return item
                end
            end
        end
    end
    return nil
end

local function findClosestEnemy()
    local character = LocalPlayer.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")
    if not root then return nil, math.huge end
    local closest, closestDistance = nil, math.huge
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer and player.Character then
            local enemyRoot = player.Character:FindFirstChild("HumanoidRootPart")
            local enemyHumanoid = player.Character:FindFirstChildOfClass("Humanoid")
            if enemyRoot and enemyHumanoid and enemyHumanoid.Health > 0 then
                local distance = (enemyRoot.Position - root.Position).Magnitude
                if distance < closestDistance and distance <= CONFIG.MAX_RANGE then
                    closest, closestDistance = enemyRoot, distance
                end
            end
        end
    end
    return closest, closestDistance
end

local function ensurePhysicsControl(root)
    if not root then return end
    pcall(function() root:SetNetworkOwner(LocalPlayer) end)
    pcall(function()
        if type(sethiddenproperty) == "function" then
            sethiddenproperty(root, "PhysicsRepRootPart", root)
        end
    end)
end

local function start()
    if state.enabled then return end
    state.enabled = true
    state.lastSwing = 0
    local character = LocalPlayer.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if humanoid then state.oldAutoRotate = humanoid.AutoRotate end
    local root = character and character:FindFirstChild("HumanoidRootPart")
    if root then ensurePhysicsControl(root) end

    state.heartbeat = RunService.Heartbeat:Connect(function()
        if not state.enabled then return end
        CONFIG.AIMBOT_SPEED = math.clamp(tonumber(_G.crashduelsAimbotSpeed) or CONFIG.AIMBOT_SPEED,1,200)
        local currentCharacter = LocalPlayer.Character
        local currentRoot = currentCharacter and currentCharacter:FindFirstChild("HumanoidRootPart")
        local currentHumanoid = currentCharacter and currentCharacter:FindFirstChildOfClass("Humanoid")
        if not currentRoot or not currentHumanoid or currentHumanoid.Health <= 0 then return end
        ensurePhysicsControl(currentRoot)

        local weapon = getWeapon()
        if weapon and weapon.Parent ~= currentCharacter then
            pcall(function() currentHumanoid:EquipTool(weapon) end)
        end

        local enemy, distance = findClosestEnemy()
        state.target = enemy
        if not enemy then
            currentHumanoid.AutoRotate = true
            return
        end
        currentHumanoid.AutoRotate = false
        local myPosition = currentRoot.Position
        local targetPosition = enemy.Position
        local flat = Vector3.new(targetPosition.X - myPosition.X, 0, targetPosition.Z - myPosition.Z)

        if flat.Magnitude > 0.1 then
            local lookAt = CFrame.lookAt(myPosition, Vector3.new(targetPosition.X, myPosition.Y, targetPosition.Z))
            local blended = currentRoot.CFrame:Lerp(lookAt, CONFIG.STEER_STRENGTH)
            currentRoot.CFrame = CFrame.new(myPosition) * (blended - blended.Position)
            currentRoot.Velocity = Vector3.new(
                flat.Unit.X * CONFIG.AIMBOT_SPEED,
                currentRoot.Velocity.Y,
                flat.Unit.Z * CONFIG.AIMBOT_SPEED
            )
        end

        local now = tick()
        if distance <= CONFIG.ATTACK_RANGE and now - state.lastSwing >= state.swingCooldown then
            state.lastSwing = now
            local tool = currentCharacter:FindFirstChildOfClass("Tool") or getWeapon()
            if tool and tool.Parent == currentCharacter and _G.crashduelsAimbotAutoSwing ~= false and not (_G.crashduelsHasHeldMedusa and _G.crashduelsHasHeldMedusa()) then
                pcall(function()
                    tool:Activate()
                    local event = tool:FindFirstChildWhichIsA("RemoteEvent")
                    if event then event:FireServer() end
                    local remoteFunction = tool:FindFirstChildWhichIsA("RemoteFunction")
                    if remoteFunction then remoteFunction:InvokeServer() end
                end)
            elseif tool then
                pcall(function() currentHumanoid:EquipTool(tool) end)
            end
        end
    end)

    state.safety = RunService.RenderStepped:Connect(function()
        if not state.enabled then return end
        local characterNow = LocalPlayer.Character
        local rootNow = characterNow and characterNow:FindFirstChild("HumanoidRootPart")
        if not rootNow then return end
        local velocity = rootNow.Velocity
        if math.abs(velocity.X) > 400 or math.abs(velocity.Z) > 400 then
            rootNow.Velocity = Vector3.new(
                math.clamp(velocity.X, -CONFIG.AIMBOT_SPEED * 1.5, CONFIG.AIMBOT_SPEED * 1.5),
                velocity.Y,
                math.clamp(velocity.Z, -CONFIG.AIMBOT_SPEED * 1.5, CONFIG.AIMBOT_SPEED * 1.5)
            )
        end
    end)
end

local function stop()
    state.enabled = false
    if state.heartbeat then state.heartbeat:Disconnect(); state.heartbeat = nil end
    if state.safety then state.safety:Disconnect(); state.safety = nil end
    state.target = nil
    local character = LocalPlayer.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if root then
        pcall(function() root.Velocity = root.Velocity * 0.2 end)
        pcall(function()
            if type(sethiddenproperty) == "function" then
                sethiddenproperty(root, "PhysicsRepRootPart", nil)
            end
        end)
    end
    if humanoid then
        pcall(function()
            humanoid.AutoRotate = state.oldAutoRotate == nil and true or state.oldAutoRotate
            humanoid.PlatformStand = false
        end)
    end
    state.oldAutoRotate = nil
end

local function setEnabled(on)
    if on == true then start() else stop() end
end

_G.crashduelsAimbotV1SetEnabled = setEnabled

LocalPlayer.CharacterAdded:Connect(function()
    if state.enabled then
        task.wait(0.5)
        if state.enabled then
            stop()
            task.wait(0.1)
            start()
        end
    end
end)
]==])()
    end)
end

-- Aimbot V2 implementation (selectable from Combat)
do
    pcall(function()
        loadstring([==[
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local localPlayer = Players.LocalPlayer

-- ===== الإعدادات =====
local AIM_SPEED = 58          -- سرعة الطيران باتجاه العدو
local SWING_DELAY = 0.15      -- وقت بين كل ضربة
local HIT_RANGE = 10          -- مسافة الضرب
local AUTO_SWING = true       -- يضرب تلقائي لما يقرب
-- =====================

local State = {
    enabled = false,
    equipped = false,
    target = nil,
    intendedVelocity = Vector3.zero,
    angularVelocity = nil,
    attachment = nil,
    swingCooldown = false,
}

local Conn = {
    heartbeat = nil,
    safety = nil,
    character = nil,
}

-- تنظيف أي شيء قديم على السلاح
local OLD_NAMES = {
    "LockBAV","LockAngVel","LockBodyAtt","BatLock","LockBAVAtt",
    "AutoBatAtt","AutoBatAV","AntiBatDet","AntiAim","VelocityLock",
    "_GB_AngV","_GB_Att"
}

local function cleanOld(part)
    if not part then return end
    pcall(function()
        for _, n in ipairs(OLD_NAMES) do
            local c = part:FindFirstChild(n)
            if c then c:Destroy() end
        end
        for _, child in ipairs(part:GetChildren()) do
            local low = child.Name:lower()
            if low:find("lockb") or low:find("lockangv") or low:find("batlock")
               or low:find("antiaim") or low:find("velocitylock") then
                child:Destroy()
            end
        end
    end)
end

-- إنشاء AngularVelocity
local function setupAV(part)
    pcall(function()
        local a = part:FindFirstChild("_GB_AngV")
        local b = part:FindFirstChild("_GB_Att")
        if a then a:Destroy() end
        if b then b:Destroy() end
    end)

    local att = Instance.new("Attachment")
    att.Name = "_GB_Att"
    att.Parent = part

    local av = Instance.new("AngularVelocity")
    av.Name = "_GB_AngV"
    av.Attachment0 = att
    av.RelativeTo = Enum.ActuatorRelativeTo.World
    av.MaxTorque = math.huge
    av.AngularVelocity = Vector3.zero
    av.Parent = part

    State.attachment = att
    State.angularVelocity = av
end

local function clearAV()
    pcall(function()
        if State.angularVelocity and State.angularVelocity.Parent then
            State.angularVelocity:Destroy()
        end
    end)
    pcall(function()
        if State.attachment and State.attachment.Parent then
            State.attachment:Destroy()
        end
    end)
    State.angularVelocity = nil
    State.attachment = nil
end

-- أقرب عدو
local function getClosest(fromPos)
    local closest, dist = nil, math.huge
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= localPlayer and p.Character then
            local hrp = p.Character:FindFirstChild("HumanoidRootPart")
            local hum = p.Character:FindFirstChildOfClass("Humanoid")
            if hrp and hum and hum.Health > 0 then
                local d = (hrp.Position - fromPos).Magnitude
                if d < dist then
                    dist = d
                    closest = hrp
                end
            end
        end
    end
    return closest, dist
end

-- الحصول على السلاح
local function getBat()
    local char = localPlayer.Character
    if not char then return nil end
    if _G.crashduelsAimbotAutoMedusa ~= false then
        for _,tool in ipairs(char:GetChildren()) do
            if tool:IsA("Tool") and tool.Name:lower():find("medusa",1,true) then return tool end
        end
        local bp=localPlayer:FindFirstChild("Backpack")
        if bp then for _,tool in ipairs(bp:GetChildren()) do
            if tool:IsA("Tool") and tool.Name:lower():find("medusa",1,true) then return tool end
        end end
    end
    for _, c in ipairs(char:GetChildren()) do
        if c:IsA("Tool") then
            local n = c.Name:lower()
            if n:find("bat") or n:find("slap") then
                return c
            end
        end
    end
    local bp = localPlayer:FindFirstChild("Backpack")
    if bp then
        for _, c in ipairs(bp:GetChildren()) do
            if c:IsA("Tool") then
                local n = c.Name:lower()
                if n:find("bat") or n:find("slap") then
                    return c
                end
            end
        end
    end
    return nil
end

local function swingBat()
    if _G.crashduelsAimbotAutoSwing == false or (_G.crashduelsHasHeldMedusa and _G.crashduelsHasHeldMedusa()) then return end
    if State.swingCooldown then return end
    State.swingCooldown = true

    local char = localPlayer.Character
    if char then
        local bat = getBat()
        if bat then
            local hum = char:FindFirstChildOfClass("Humanoid")
            if bat.Parent ~= char and hum then
                pcall(function() hum:EquipTool(bat) end)
            end
            if bat.Parent == char then
                pcall(function() bat:Activate() end)
                local re = bat:FindFirstChildWhichIsA("RemoteEvent")
                if re then pcall(function() re:FireServer() end) end
            end
        end
    end

    task.delay(SWING_DELAY, function()
        State.swingCooldown = false
    end)
end

-- ===== التشغيل =====
function StartBypassAimbot()
    if State.enabled then return end
    State.enabled = true

    local char = localPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if hrp then
        cleanOld(hrp)
        setupAV(hrp)
    end

    -- Heartbeat الرئيسي
    Conn.heartbeat = RunService.Heartbeat:Connect(function()
        if not State.enabled then return end

        local char = localPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if not hrp or not hum or hum.Health <= 0 then return end

        cleanOld(hrp)
        if not State.angularVelocity or not State.angularVelocity.Parent then
            setupAV(hrp)
        end

        -- تجهيز السلاح
        if not State.equipped then
            State.equipped = true
            if not char:FindFirstChildOfClass("Tool") then
                local bat = getBat()
                if bat then
                    pcall(function() hum:EquipTool(bat) end)
                end
            end
        end

        local target, dist = getClosest(hrp.Position)

        if not target then
            State.target = nil
            hum.AutoRotate = true
            if State.angularVelocity then
                State.angularVelocity.AngularVelocity = Vector3.zero
            end
            return
        end

        State.target = target

        -- النقطة اللي بنطير لها (قدام العدو شوي)
        local aimPos = target.Position + target.CFrame.LookVector * (target.Velocity.Magnitude < 0.1 and 1.5 or 5)
        local diff = aimPos - hrp.Position
        local flat = Vector3.new(diff.X, 0, diff.Z)

        hum.AutoRotate = false

        -- لف الشخصية بـ AngularVelocity
        if diff.Magnitude > 0.01 and flat.Magnitude > 0.01 then
            local curY = hrp.Orientation.Y
            local curX = hrp.Orientation.X
            local wantY = (math.deg(math.atan2(-flat.X, -flat.Z)) - curY + 180) % 360 - 180
            local wantX = (math.deg(math.atan2(diff.Y, flat.Magnitude)) - curX + 180) % 360 - 180

            local yaw = math.clamp(math.rad(wantY) * 40, -28, 28)
            local pitch = math.clamp(math.rad(wantX) * 40, -28, 28)

            local yRad = math.rad(hrp.Orientation.Y)
            local forward = Vector3.new(math.cos(yRad), 0, -math.sin(yRad))

            State.angularVelocity.AngularVelocity =
                Vector3.new(0, yaw, 0) + forward * pitch
        else
            State.angularVelocity.AngularVelocity = Vector3.zero
        end

        -- الطيران باتجاه العدو
        local liveAimSpeed=math.clamp(tonumber(_G.crashduelsAimbotSpeed) or AIM_SPEED,1,200)
        local moveDir = (flat.Magnitude > 0.1) and flat.Unit * liveAimSpeed or Vector3.zero
        local vertical = math.abs(diff.Y) > 0.8
            and Vector3.new(0, math.sign(diff.Y) * liveAimSpeed, 0)
            or Vector3.new(0, -2, 0)

        State.intendedVelocity = moveDir + vertical
        hrp.Velocity = State.intendedVelocity

        if flat.Magnitude > 0.5 then
            hum:Move(flat.Unit, false)
        end

        -- ضرب
        if AUTO_SWING and _G.crashduelsAimbotAutoSwing ~= false and dist <= HIT_RANGE then
            swingBat()
        end
    end)

    -- حماية ضد الطيران السريع
    Conn.safety = RunService.RenderStepped:Connect(function()
        if not State.enabled then return end
        local hrp = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
        if not hrp then return end
        local v = hrp.Velocity
        if math.abs(v.X) > 350 or math.abs(v.Z) > 350 then
            hrp.Velocity = State.intendedVelocity
        end
        cleanOld(hrp)
    end)
end

function StopBypassAimbot()
    State.enabled = false
    State.equipped = false
    State.target = nil

    if Conn.heartbeat then Conn.heartbeat:Disconnect(); Conn.heartbeat = nil end
    if Conn.safety then Conn.safety:Disconnect(); Conn.safety = nil end

    local char = localPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")

    if hrp then hrp.Velocity = hrp.Velocity * 0.3 end
    if hum then hum.AutoRotate = true end
    if State.angularVelocity then
        pcall(function() State.angularVelocity.AngularVelocity = Vector3.zero end)
    end

    clearAV()
end

-- إعادة التشغيل بعد الموت
localPlayer.CharacterAdded:Connect(function(character)
    task.wait(0.5)
    State.equipped = false
    State.target = nil
    if State.enabled then
        local hrp = character:WaitForChild("HumanoidRootPart", 5)
        if hrp then
            cleanOld(hrp)
            setupAV(hrp)
        end
    end
end)


local function setEnabled(on)
    if on then
        StartBypassAimbot()
    else
        StopBypassAimbot()
    end
end

_G.crashduelsAimbotV2SetEnabled = setEnabled
    ]==])()
    end)
end


-- ==================== AIMBOT V3 / V4 (ported from SleepyDuels source) ====================
-- V3 follows the source V1 movement style without target-velocity prediction.
-- V4 follows the source V2 predictive movement style.
do
    _G.__crashduelsAimStates = {
        V3 = {enabled = false, connection = nil, previousAutoRotate = nil, nextSwingAt = 0},
        V4 = {enabled = false, connection = nil, previousAutoRotate = nil, nextSwingAt = 0},
    }

    _G.__crashduels_findAimBat = function(character)
        if not character then return nil end
        if _G.crashduelsAimbotAutoMedusa ~= false then
            for _,tool in ipairs(character:GetChildren()) do
                if tool:IsA("Tool") and tool.Name:lower():find("medusa",1,true) then return tool end
            end
            local bp=LP:FindFirstChildOfClass("Backpack")
            if bp then for _,tool in ipairs(bp:GetChildren()) do
                if tool:IsA("Tool") and tool.Name:lower():find("medusa",1,true) then return tool end
            end end
        end
        local equipped = character:FindFirstChildOfClass("Tool")
        if equipped then
            local n = equipped.Name:lower()
            if n:find("bat", 1, true) or n:find("slap", 1, true) then return equipped end
        end
        local backpack = LP:FindFirstChildOfClass("Backpack")
        if backpack then
            for _, tool in ipairs(backpack:GetChildren()) do
                if tool:IsA("Tool") then
                    local n = tool.Name:lower()
                    if n:find("bat", 1, true) or n:find("slap", 1, true) then return tool end
                end
            end
        end
        return nil
    end

    _G.__crashduels_findNearestAimTarget = function(root)
        if not root then return nil, math.huge end
        local closest, closestDistance = nil, math.huge
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= LP and player.Character then
                local targetRoot = player.Character:FindFirstChild("HumanoidRootPart")
                local targetHumanoid = player.Character:FindFirstChildOfClass("Humanoid")
                if targetRoot and targetHumanoid and targetHumanoid.Health > 0 then
                    local distance = (targetRoot.Position - root.Position).Magnitude
                    if distance < closestDistance then
                        closest, closestDistance = targetRoot, distance
                    end
                end
            end
        end
        return closest, closestDistance
    end

    _G.__crashduels_stopAimState = function(state)
        state.enabled = false
        if state.connection then
            pcall(function() state.connection:Disconnect() end)
            state.connection = nil
        end
        local character = LP.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        if humanoid then
            humanoid.AutoRotate = state.previousAutoRotate == nil and true or state.previousAutoRotate
        end
        if root then
            root.AssemblyAngularVelocity = Vector3.zero
            root.AssemblyLinearVelocity = Vector3.zero
        end
        state.previousAutoRotate = nil
        state.nextSwingAt = 0
    end

    _G.__crashduels_startAimState = function(version)
        local state = _G.__crashduelsAimStates[version]
        if not state then return end
        _G.__crashduels_stopAimState(_G.__crashduelsAimStates.V3)
        _G.__crashduels_stopAimState(_G.__crashduelsAimStates.V4)
        state.enabled = true

        local char0 = LP.Character
        local hum0 = char0 and char0:FindFirstChildOfClass("Humanoid")
        if hum0 then state.previousAutoRotate = hum0.AutoRotate; hum0.AutoRotate = false end

        state.connection = RunService.RenderStepped:Connect(function()
            if not state.enabled or not autoBatEnabled then return end
            local character = LP.Character
            local root = character and character:FindFirstChild("HumanoidRootPart")
            local humanoid = character and character:FindFirstChildOfClass("Humanoid")
            if not root or not humanoid or humanoid.Health <= 0 then return end
            if humanoid.AutoRotate then humanoid.AutoRotate = false end

            local target, distance = _G.__crashduels_findNearestAimTarget(root)
            if not target then return end

            local bat = _G.__crashduels_findAimBat(character)
            if bat and bat.Parent ~= character then
                pcall(function() humanoid:EquipTool(bat) end)
            end

            local liveAimSpeed=math.clamp(tonumber(_G.crashduelsAimbotSpeed) or 58,1,200)
            local targetPosition = target.Position
            local targetVelocity = target.AssemblyLinearVelocity
            local desiredPosition
            local desiredVelocity
            -- V3: keep a small gap in front of the target and aim at torso/belly height.
            local v3StandOff = 15.0
            local v3BellyAim = targetPosition + Vector3.new(0, -0.65, 0)
            local v3FrontPosition = targetPosition + target.CFrame.LookVector * v3StandOff + Vector3.new(0, -0.35, 0)

            local bypassSelected = (_G.crashduelsAimbotMode == "Bypass")
            if bypassSelected then
                -- V3 keeps a short stand-off in front of the target; V4 retains its existing chase.
                local movePosition = (version == "V3") and v3FrontPosition or (targetPosition + Vector3.new(0, 3.7, 0))
                local aimPosition = (version == "V3") and v3BellyAim or targetPosition
                local delta = movePosition - root.Position
                local flat = Vector3.new(delta.X, 0, delta.Z)
                local unit = flat.Magnitude > 0.01 and flat.Unit or Vector3.zero
                local yVelocity = math.clamp((movePosition.Y - root.Position.Y) * 19.5, -70, 110)
                if humanoid.FloorMaterial ~= Enum.Material.Air and version ~= "V3" then
                    yVelocity = math.max(yVelocity, 13)
                end
                root.AssemblyLinearVelocity = root.AssemblyLinearVelocity:Lerp(
                    Vector3.new(unit.X * liveAimSpeed, yVelocity, unit.Z * liveAimSpeed), 0.75
                )
                if (aimPosition - root.Position).Magnitude > 0.1 then
                    local rx, ry, rz =
                        (root.CFrame:Inverse() * CFrame.lookAt(root.Position, aimPosition)):ToEulerAnglesXYZ()
                    root.AssemblyAngularVelocity = root.CFrame:VectorToWorldSpace(Vector3.new(
                        math.clamp(rx, -2.5, 2.5) * 42,
                        math.clamp(ry, -1.6, 2.5) * 42,
                        math.clamp(rz, -2.5, 2.5) * 42
                    ))
                end
                local now = tick()
                local swingDelay = version == "V3" and 0.08 or 0.15
                if bat and _G.crashduelsAimbotAutoSwing ~= false and not (_G.crashduelsHasHeldMedusa and _G.crashduelsHasHeldMedusa()) and now >= state.nextSwingAt then
                    state.nextSwingAt = now + swingDelay
                    pcall(function() bat:Activate() end)
                end
                return
            elseif version == "V3" then
                -- V3 normal mode: approach the target's front, not their HRP center.
                desiredPosition = v3FrontPosition
                local delta = desiredPosition - root.Position
                local flat = Vector3.new(delta.X, 0, delta.Z)
                local horizontal = flat.Magnitude > 0.01 and flat.Unit * liveAimSpeed or Vector3.zero
                local vertical = math.clamp((desiredPosition.Y - root.Position.Y) * 19.5, -70, 70)
                desiredVelocity = Vector3.new(horizontal.X, vertical, horizontal.Z)
                root.AssemblyLinearVelocity = desiredVelocity
            else
                -- V4 normal mode: predictive chase.
                desiredPosition = targetPosition + targetVelocity * 0.14 + target.CFrame.LookVector * 0.3
                local delta = desiredPosition - root.Position
                local flat = Vector3.new(delta.X, 0, delta.Z)
                local horizontal = flat.Magnitude > 0.01 and flat.Unit * liveAimSpeed or Vector3.zero
                local vertical = (targetPosition.Y + 3.7 - root.Position.Y) * 19.5 + targetVelocity.Y * 0.8
                if humanoid.FloorMaterial ~= Enum.Material.Air then vertical = math.max(vertical, 13) end
                vertical = math.clamp(vertical, -70, 110)
                local wanted = Vector3.new(horizontal.X, vertical, horizontal.Z)
                root.AssemblyLinearVelocity = root.AssemblyLinearVelocity:Lerp(wanted, 0.8)
            end

            local aimAt = (version == "V3") and v3BellyAim or targetPosition
            if version == "V4" then
                local predictTime = math.clamp(targetVelocity.Magnitude / 150, 0.05, 0.2)
                aimAt = targetPosition + targetVelocity * predictTime
            end
            local toAim = aimAt - root.Position
            if toAim.Magnitude > 0.1 then
                local goal = CFrame.lookAt(root.Position, aimAt)
                local rx, ry, rz = (root.CFrame:Inverse() * goal):ToEulerAnglesXYZ()
                root.AssemblyAngularVelocity = root.CFrame:VectorToWorldSpace(Vector3.new(
                    math.clamp(rx, -2.5, 2.5) * 42,
                    math.clamp(ry, -2.5, 2.5) * 42,
                    math.clamp(rz, -2.5, 2.5) * 42
                ))
            end

            local now = tick()
            local shouldSwing = version == "V3" or distance <= 8
            local swingDelay = version == "V3" and 0.08 or 0.15
            if bat and shouldSwing and _G.crashduelsAimbotAutoSwing ~= false and not (_G.crashduelsHasHeldMedusa and _G.crashduelsHasHeldMedusa()) and now >= state.nextSwingAt then
                state.nextSwingAt = now + swingDelay
                pcall(function() bat:Activate() end)
            end
        end)
    end

    _G.crashduelsAimbotV3SetEnabled = function(on)
        if on then _G.__crashduels_startAimState("V3") else _G.__crashduels_stopAimState(_G.__crashduelsAimStates.V3) end
    end
    _G.crashduelsAimbotV4SetEnabled = function(on)
        if on then _G.__crashduels_startAimState("V4") else _G.__crashduels_stopAimState(_G.__crashduelsAimStates.V4) end
    end
end

startBatAimbot=function()
    if autoPlayEnabled then stopAutoPlay() end
    autoBatEnabled=true
    _G.crashduelsAimbotSpeed=aimbotSpeed
    _G.crashduelsAimbotAutoSwing=false
    _G.crashduelsAimbotAutoMedusa=false

    _G.crashduelsAimbotMode = aimbotVersion

    if _G.crashduelsNewBatAimbotSetEnabled then
        pcall(_G.crashduelsNewBatAimbotSetEnabled,false)
    end
    if _G.crashduelsBypassAimbotSetEnabled then
        pcall(_G.crashduelsBypassAimbotSetEnabled,false)
    end
    if _G.crashduelsAimbotV1SetEnabled then
        pcall(_G.crashduelsAimbotV1SetEnabled,false)
    end
    if _G.crashduelsAimbotV2SetEnabled then
        pcall(_G.crashduelsAimbotV2SetEnabled,false)
    end
    if _G.crashduelsAimbotV3SetEnabled then pcall(_G.crashduelsAimbotV3SetEnabled,false) end
    if _G.crashduelsAimbotV4SetEnabled then pcall(_G.crashduelsAimbotV4SetEnabled,false) end

    if aimbotMode=="V1" then
        if _G.crashduelsAimbotV1SetEnabled then pcall(_G.crashduelsAimbotV1SetEnabled,true) end
    elseif aimbotMode=="V2" then
        if _G.crashduelsAimbotV2SetEnabled then pcall(_G.crashduelsAimbotV2SetEnabled,true) end
    elseif aimbotMode=="V3" then
        if _G.crashduelsAimbotV3SetEnabled then pcall(_G.crashduelsAimbotV3SetEnabled,true) end
    else
        if _G.crashduelsAimbotV4SetEnabled then pcall(_G.crashduelsAimbotV4SetEnabled,true) end
    end
end

stopBatAimbot=function()
    autoBatEnabled=false
    if _G.crashduelsAimbotV1SetEnabled then pcall(_G.crashduelsAimbotV1SetEnabled,false) end
    if _G.crashduelsNewBatAimbotSetEnabled then pcall(_G.crashduelsNewBatAimbotSetEnabled,false) end
    if _G.crashduelsBypassAimbotSetEnabled then pcall(_G.crashduelsBypassAimbotSetEnabled,false) end
    if _G.crashduelsAimbotV2SetEnabled then pcall(_G.crashduelsAimbotV2SetEnabled,false) end
    if _G.crashduelsAimbotV3SetEnabled then pcall(_G.crashduelsAimbotV3SetEnabled,false) end
    if _G.crashduelsAimbotV4SetEnabled then pcall(_G.crashduelsAimbotV4SetEnabled,false) end
end

_G.crashduelsHasHeldMedusa=function()
    local char=LP.Character
    if not char then return false end
    for _,tool in ipairs(char:GetChildren()) do
        if tool:IsA("Tool") and tool.Name:lower():find("medusa",1,true) then return true end
    end
    return false
end
_G.__crashduelsMedusaLast = _G.__crashduelsMedusaLast or 0
RunService.Heartbeat:Connect(function()
    if not autoBatEnabled or not autoMedusaEnabled or _G.crashduelsAimbotAutoMedusa==false then return end
    if not _G.crashduelsHasHeldMedusa() then return end
    local char=LP.Character
    local root=char and char:FindFirstChild("HumanoidRootPart")
    if not root then return end
    local nearest,dist=nil,math.huge
    for _,plr in ipairs(Players:GetPlayers()) do
        if plr~=LP and plr.Character then
            local targetRoot=plr.Character:FindFirstChild("HumanoidRootPart")
            local hum=plr.Character:FindFirstChildOfClass("Humanoid")
            if targetRoot and hum and hum.Health>0 then
                local d=(targetRoot.Position-root.Position).Magnitude
                if d<dist then nearest,dist=targetRoot,d end
            end
        end
    end
    if nearest and dist<=30 and tick()-_G.__crashduelsMedusaLast>=0.45 then
        _G.__crashduelsMedusaLast=tick()
        local medusa
        for _,tool in ipairs(char:GetChildren()) do
            if tool:IsA("Tool") and tool.Name:lower():find("medusa",1,true) then medusa=tool;break end
        end
        if medusa then pcall(function() medusa:Activate() end) end
    end
end)


loadstring([==[
local Players = game:GetService("Players")
local player = Players.LocalPlayer

local PACKS = {
	["Adidas Sports"] = {
		Walk = 18537392113,
		Run  = 18537384940,
		Jump = 18537380791,
		Fall = 18537367238,
		SwimIdle = 18537387180,
		Swim = 18537389531,
		Idle1 = 18537376492,
		Idle2 = 18537371272,
		Climb = 18537363391,
	},
	["Adidas Community"] = {
		Walk = 122150855457006,
		Run  = 82598234841035,
		Jump = 75290611992385,
		Fall = 98600215928904,
		SwimIdle = 109346520324160,
		Swim = 133308483266208,
		Idle1 = 122257458498464,
		Idle2 = 102357151005774,
		Climb = 88763136693023,
	},
	["Adidas Aura"] = {
		Walk = 83842218823011,
		Run  = 118320322718866,
		Jump = 109996626521204,
		Fall = 95603166884636,
		SwimIdle = 94922130551805,
		Swim = 134530128383903,
		Idle1 = 110211186840347,
		Idle2 = 114191137265065,
		Climb = 97824616490448,
	},
	["Wicked Popular"] = {
		Walk = 92072849924640,
		Run = 72301599441680,
		Jump = 104325245285198,
		Fall = 121152442762481,
		Idle1 = 118832222982049,
		Climb = 131326830509784,
		SwimIdle = 113199415118199,
		Swim = 99384245425157,
		Idle2 = 76049494037641,
	},
	Elder = {
		Walk = 10921111375,
		Run  = 10921104374,
		Jump = 10921107367,
		Fall = 10921105765,
		SwimIdle = 10921110146,
		Swim = 10921108971,
		Climb = 10921100400,
		Idle1 = 10921101664,
		Idle2 = 10921102574,
	},
	Zombie = {
		Walk = 10921355261,
		Run  = 616163682,
		Jump = 10921351278,
		Fall = 10921350320,
		SwimIdle = 10921353442,
		Swim = 10921352344,
		Idle1 = 10921344533,
		Idle2 = 10921345304,
		Climb = 10921343576,
	},
	Mage = {
		Walk = 10921152678,
		Run  = 10921148209,
		Jump = 10921149743,
		Fall = 10921148939,
		SwimIdle = 10921151661,
		Swim = 10921150788,
		Climb = 10921143404,
		Idle1 = 10921144709,
		Idle2 = 10921145797,
	},
	["Catwalk Glam"] = {
		Walk = 109168724482748,
		Run  = 81024476153754,
		Jump = 116936326516985,
		Fall = 92294537340807,
		SwimIdle = 98854111361360,
		Swim = 134591743181628,
		Climb = 119377220967554,
		Idle1 = 133806214992291,
		Idle2 = 94970088341563,
	},
	Astronaut = {
		Walk = 10921046031,
		Run  = 10921039308,
		Jump = 10921042494,
		Fall = 10921040576,
		SwimIdle = 10921045006,
		Swim = 10921044000,
		Climb = 10921032124,
		Idle1 = 10921034824,
		Idle2 = 10921036806,
	},
	['Wicked "Dancing Through Life"'] = {
		Walk = 73718308412641,
		Run  = 135515454877967,
		Jump = 78508480717326,
		Fall = 78147885297412,
		SwimIdle = 129183123083281,
		Swim = 110657013921774,
		Climb = 129447497744818,
		Idle1 = 92849173543269,
		Idle2 = 132238900951109,
	},
	Werewolf = {
		Walk = 10921342074,
		Run  = 10921336997,
		Jump = nil,
		Fall = 10921337907,
		SwimIdle = 10921341319,
		Swim = 10921340419,
		Climb = 10921329322,
		Idle1 = 10921330408,
		Idle2 = 10921333667,
	},
	Superhero = {
		Walk = 10921298616,
		Run  = 10921291831,
		Jump = 10921294559,
		Fall = 10921293373,
		SwimIdle = 10921297391,
		Swim = 10921295495,
		Climb = 10921286911,
		Idle1 = 10921288909,
		Idle2 = 10921290167,
	},
	Toy = {
		Walk = 10921312010,
		Run  = 10921306285,
		Jump = 10921308158,
		Fall = 10921307241,
		SwimIdle = 10921310341,
		Swim = 10921309319,
		Climb = 10921300839,
		Idle1 = 10921301576,
		Idle2 = nil,
	},
	["No Boundaries"] = {
		Walk = 18747074203,
		Run  = 18747070484,
		Jump = 18747069148,
		Fall = 18747062535,
		SwimIdle = 18747071682,
		Swim = 18747073181,
		Climb = 18747060903,
		Idle1 = 18747067405,
		Idle2 = 18747063918,
	},
	NFL = {
		Walk = 110358958299415,
		Run  = 117333533048078,
		Jump = 119846112151352,
		Fall = 129773241321032,
		SwimIdle = 79090109939093,
		Swim = 132697394189921,
		Climb = 134630013742019,
		Idle1 = 92080889861410,
		Idle2 = 74451233229259,
	},
	["Amazon Unboxed"] = {
		Walk = 90478085024465,
		Run  = 134824450619865,
		Jump = 121454505477205,
		Fall = 94788218468396,
		SwimIdle = 129126268464847,
		Swim = 105962919001086,
		Climb = 121145883950231,
		Idle1 = 98281136301627,
		Idle2 = nil,
	},
	Vampire = {
		Walk = 10921326949,
		Run  = 10921320299,
		Jump = 10921322186,
		Fall = 10921321317,
		SwimIdle = 10921325443,
		Swim = 10921324408,
		Climb = 10921314188,
		Idle1 = 10921315373,
		Idle2 = nil,
	},
	Ninja = {
		Run = 656118852,
		Walk = 656121766,
		Jump = 656117878,
		Fall = 656115606,
		Swim = 656119721,
		SwimIdle = 656121397,
		Climb = 656114359,
		Idle1 = 656117400,
		Idle2 = 656118341,
		Idle3 = 886742569
	},
	Robot = {
		Run = 616091570,
		Walk = 616095330,
		Jump = 616090535,
		Fall = 616087089,
		Swim = 616092998,
		SwimIdle = 616094091,
		Climb = 616086039,
		Idle1 = 616088211,
		Idle2 = 616089559,
		Idle3 = 885531463
	},
	Levitation = {
		Run = 616010382,
		Walk = 616013216,
		Jump = 616008936,
		Fall = 616005863,
		Swim = 616011509,
		SwimIdle = 616012453,
		Climb = 616003713,
		Idle1 = 616006778,
		Idle2 = 616008087,
		Idle3 = 886862142
	},
	Stylish = {
		Run = 616140816,
		Walk = 616146177,
		Jump = 616139451,
		Fall = 616134815,
		Swim = 616143378,
		SwimIdle = 616144772,
		Climb = 616133594,
		Idle1 = 616136790,
		Idle2 = 616138447,
		Idle3 = 886888594
	},
	Bubbly = {
		Run = 910025107,
		Walk = 910034870,
		Jump = 910016857,
		Fall = 910001910,
		Swim = 910028158,
		SwimIdle = 910030921,
		Climb = 909997997,
		Idle1 = 910004836,
		Idle2 = 910009958,
		Idle3 = 1018536639
	},
	Cartoon = {
		Run = 742638842,
		Walk = 742640026,
		Jump = 742637942,
		Fall = 742637151,
		Swim = 742639220,
		SwimIdle = 742639812,
		Climb = 742636889,
		Idle1 = 742637544,
		Idle2 = 742638445,
		Idle3 = 885477856
	},
}

local selectedAnimations = {Walk=nil,Run=nil,Idle=nil,Jump=nil,Fall=nil,Swim=nil,Climb=nil}

local function waitForAnimate(char)
    for _=1,40 do
        local a=char:FindFirstChild("Animate")
        if a and a:FindFirstChild("idle") then return a end
        task.wait(0.1)
    end
    return nil
end
local function setAnim(obj,id) if obj and id then obj.AnimationId="rbxassetid://"..tostring(id) end end
local function stopAllTracks(hum)
    if not hum then return end
    for _,t in ipairs(hum:GetPlayingAnimationTracks()) do pcall(function() t:Stop(0) end) end
end
local function ensureAnim(folder,name)
    if not folder then return nil end
    local x=folder:FindFirstChild(name)
    if not x then x=Instance.new("Animation");x.Name=name;x.Parent=folder end
    return x
end
local function applyPack(packData)
    local char=player.Character or player.CharacterAdded:Wait()
    local animate=waitForAnimate(char)
    if not animate then return false end
    local hum=char:FindFirstChildOfClass("Humanoid")
    stopAllTracks(hum)
    local maps={
        Walk={"walk","WalkAnim"},Run={"run","RunAnim"},Jump={"jump","JumpAnim"},
        Fall={"fall","FallAnim"},Climb={"climb","ClimbAnim"},Swim={"swim","Swim"}
    }
    for k,m in pairs(maps) do
        local id=packData[k]
        if id then
            local folder=animate:FindFirstChild(m[1]) or Instance.new("Folder",animate)
            folder.Name=m[1]
            setAnim(ensureAnim(folder,m[2]),id)
            selectedAnimations[k]=id
        end
    end
    local idle=animate:FindFirstChild("idle") or Instance.new("Folder",animate)
    idle.Name="idle"
    if packData.Idle1 then
        setAnim(ensureAnim(idle,"Animation1"),packData.Idle1)
        selectedAnimations.Idle=packData.Idle1
    end
    if packData.Idle2 then setAnim(ensureAnim(idle,"Animation2"),packData.Idle2) end
    if packData.Idle3 then setAnim(ensureAnim(idle,"Animation3"),packData.Idle3) end
    animate.Disabled=true
    task.wait(0.06)
    animate.Disabled=false
    if hum then pcall(function() hum:ChangeState(Enum.HumanoidStateType.Landed);task.wait(0.03);hum:ChangeState(Enum.HumanoidStateType.Running) end) end
    return true
end

local names={"Off"}
do
    local packList={}
    for n in pairs(PACKS) do packList[#packList+1]=n end
    table.sort(packList)
    for _,n in ipairs(packList) do names[#names+1]=n end
end
local index=1
local currentName="Off"
local defaultAnimIds={}
_G.crashduelsAnimationsState=_G.crashduelsAnimationsState or {name="Off"}

local function captureCurrentDefaults()
    local char=player.Character
    local animate=char and char:FindFirstChild("Animate")
    if not animate then return end
    local paths={
        {"walk","WalkAnim","Walk"},{"run","RunAnim","Run"},{"jump","JumpAnim","Jump"},
        {"fall","FallAnim","Fall"},{"climb","ClimbAnim","Climb"},{"swim","Swim","Swim"},
        {"idle","Animation1","Idle"},{"idle","Animation2","Idle2"},{"idle","Animation3","Idle3"}
    }
    defaultAnimIds={}
    for _,v in ipairs(paths) do
        local folder=animate:FindFirstChild(v[1])
        local obj=folder and folder:FindFirstChild(v[2])
        if obj and obj:IsA("Animation") then defaultAnimIds[v[3]]=obj.AnimationId end
    end
end

local function restoreDefaults()
    local char=player.Character
    local animate=char and char:FindFirstChild("Animate")
    if not animate then return end
    for _,v in ipairs({
        {"walk","WalkAnim","Walk"},{"run","RunAnim","Run"},{"jump","JumpAnim","Jump"},
        {"fall","FallAnim","Fall"},{"climb","ClimbAnim","Climb"},{"swim","Swim","Swim"},
        {"idle","Animation1","Idle"},{"idle","Animation2","Idle2"},{"idle","Animation3","Idle3"}
    }) do
        local id=defaultAnimIds[v[3]]
        local folder=animate:FindFirstChild(v[1])
        local obj=folder and folder:FindFirstChild(v[2])
        if obj and id then obj.AnimationId=id end
    end
    local hum=char:FindFirstChildOfClass("Humanoid")
    if hum then pcall(function() hum:ChangeState(Enum.HumanoidStateType.Landed);task.wait(0.03);hum:ChangeState(Enum.HumanoidStateType.Running) end) end
end

if next(defaultAnimIds)==nil then
    pcall(captureCurrentDefaults)
end

_G.crashduelsAnimations={
    names=names,
    get=function() return currentName end,
    setByName=function(name,applyNow)
        for i,n in ipairs(names) do
            if n==name then
                index=i
                currentName=n
                _G.crashduelsAnimationsState.name=n
                if n=="Off" then
                    restoreDefaults()
                elseif applyNow~=false then
                    applyPack(PACKS[n])
                end
                return true
            end
        end
        return false
    end,
    next=function()
        index=index+1;if index>#names then index=1 end
        currentName=names[index]
        _G.crashduelsAnimationsState.name=currentName
        if currentName=="Off" then restoreDefaults() else applyPack(PACKS[currentName]) end
        return currentName
    end,
    prev=function()
        index=index-1;if index<1 then index=#names end
        currentName=names[index]
        _G.crashduelsAnimationsState.name=currentName
        if currentName=="Off" then restoreDefaults() else applyPack(PACKS[currentName]) end
        return currentName
    end,
    apply=function() if currentName=="Off" then restoreDefaults();return true elseif currentName then return applyPack(PACKS[currentName]) end end
}

player.CharacterAdded:Connect(function()
    task.wait(1)
    defaultAnimIds={}
    pcall(captureCurrentDefaults)
    if currentName and currentName~="Off" then pcall(function() applyPack(PACKS[currentName]) end) end
end)
]==])()

loadstring([==[
local Players=game:GetService("Players")
local LP=Players.LocalPlayer

local SKIN_PACKS={
    ["skin1"]={
        accessory=nil,
        offset=Vector3.new(0.0000,0.3000,0.0000),
        headMesh="http://www.roblox.com/asset/?id=134079402",
        shirt="http://www.roblox.com/asset/?id=11849088376",
        pants="http://www.roblox.com/asset/?id=123161592384863",
        korblox="right",
    },
    ["skin2"]={
        accessory=1744060292,
        offset=Vector3.new(0.0000,1.4000,-0.2000),
        headMesh="http://www.roblox.com/asset/?id=134079402",
        headTexture="http://www.roblox.com/asset/?id=133940918",
        shirt="http://www.roblox.com/asset/?id=10632503795",
        pants="http://www.roblox.com/asset/?id=93710523210027",
    },
    ["skin3"]={
        accessory=112564966849233,
        offset=Vector3.new(0.0000,0.6000,0.0000),
        headMesh="http://www.roblox.com/asset/?id=134079402",
        headTexture="http://www.roblox.com/asset/?id=133940918",
        shirt="http://www.roblox.com/asset/?id=11849088376",
        pants="http://www.roblox.com/asset/?id=16534673928",
    },
}

local names={"Off","skin1","skin2","skin3"}
local index=1
local currentName="Off"
_G.crashduelsSkinsState=_G.crashduelsSkinsState or {name="Off"}

local function clearAllAccessories(char)
    if not char then return end
    for _,child in ipairs(char:GetChildren()) do
        if child:IsA("Accessory") or child:IsA("Hat") or child.Name=="AuFfitAccessory" then pcall(function() child:Destroy() end) end
        if child.Name:find("Korblox_") or child.Name:find("Headless_") then pcall(function() child:Destroy() end) end
    end
    for _,partName in ipairs({"Head","LeftUpperLeg","LeftLowerLeg","LeftFoot","RightUpperLeg","RightLowerLeg","RightFoot"}) do
        local part=char:FindFirstChild(partName)
        if part and part:IsA("BasePart") then part.Transparency=0 end
    end
    local head=char:FindFirstChild("Head")
    if head and head:IsA("MeshPart") then head.Transparency=0 end
end

local function clearAllOutfit(char)
    if not char then return end
    for _,obj in ipairs(char:GetChildren()) do
        if obj:IsA("Shirt") or obj:IsA("Pants") then pcall(function() obj:Destroy() end) end
    end
end

local function applySkinPack(packName)
    local config=SKIN_PACKS[packName]
    local char=LP.Character
    if not config or not char then return false end
    char:WaitForChild("Head",10)
    local head=char:FindFirstChild("Head")
    if not head then return false end

    if config.headMesh then
        for _,d in ipairs(char:GetChildren()) do
            if d:IsA("CharacterMesh") and d.BodyPart==Enum.BodyPart.Head then pcall(function() d:Destroy() end) end
        end
        local done=false
        if head:IsA("MeshPart") then
            done=pcall(function()
                head.MeshId=config.headMesh
                if config.headTexture then head.TextureID=config.headTexture end
            end)
        end
        if not done then
            local sm=head:FindFirstChildWhichIsA("SpecialMesh") or Instance.new("SpecialMesh")
            sm.Parent=head;sm.MeshType=Enum.MeshType.FileMesh;sm.MeshId=config.headMesh;sm.TextureId=config.headTexture or ""
        end
    end

    if config.shirt then
        local sh=char:FindFirstChildWhichIsA("Shirt") or Instance.new("Shirt")
        sh.Name="Shirt";sh.ShirtTemplate=config.shirt;sh.Parent=char
    end
    if config.pants then
        local pa=char:FindFirstChildWhichIsA("Pants") or Instance.new("Pants")
        pa.Name="Pants";pa.PantsTemplate=config.pants;pa.Parent=char
    end

    if config.accessory and head then
        local old=char:FindFirstChild("AuFfitAccessory")
        if old then pcall(function() old:Destroy() end) end
        local objs=nil
        local ok,res=pcall(function() return game:GetObjects("rbxassetid://"..tostring(config.accessory)) end)
        if ok and typeof(res)=="table" and #res>0 then objs=res else
            ok,res=pcall(function() return game:GetService("InsertService"):LoadAsset(config.accessory) end)
            if ok and res then objs={res} end
        end
        if objs then
            local handle
            for _,o in ipairs(objs) do
                if o:IsA("BasePart") then handle=o;break end
                local f=o:FindFirstChildWhichIsA("BasePart",true)
                if f then handle=f;break end
            end
            if handle then
                local h=handle:Clone();h.Name="AuFfitAccessory";h.CanCollide=false;h.Anchored=false;h.Massless=true;h.Parent=char
                local weld=Instance.new("Weld");weld.Part0=head;weld.Part1=h;weld.C0=CFrame.new(config.offset or Vector3.zero);weld.Parent=h
            end
            for _,o in ipairs(objs) do pcall(function() o:Destroy() end) end
        end
    end

    if config.korblox and config.korblox~="none" then
        local side=config.korblox
        local ids={left=139607673,right=139607718}
        local targets={left="LeftUpperLeg",right="RightUpperLeg"}
        local hides={left={"LeftUpperLeg","LeftLowerLeg","LeftFoot"},right={"RightUpperLeg","RightLowerLeg","RightFoot"}}
        local targetPart=char:FindFirstChild(targets[side])
        if targetPart then
            for _,partName in ipairs(hides[side]) do local limb=char:FindFirstChild(partName);if limb and limb:IsA("BasePart") then limb.Transparency=1 end end
            local success,objects=pcall(function() return game:GetObjects("rbxassetid://"..ids[side]) end)
            if success and objects and #objects>0 then
                local assetModel=objects[1]
                local mainMesh=assetModel:IsA("BasePart") and assetModel or assetModel:FindFirstChildWhichIsA("BasePart",true)
                if mainMesh then
                    mainMesh.CanCollide=false;mainMesh.Massless=true;mainMesh.CFrame=targetPart.CFrame
                    local weld=Instance.new("WeldConstraint");weld.Part0=targetPart;weld.Part1=mainMesh;weld.Parent=mainMesh
                    assetModel.Parent=char
                else pcall(function() assetModel:Destroy() end) end
            end
        end
    end
    return true
end

local function applyCurrent()
    local char=LP.Character
    if not char then return false end
    if currentName=="Off" then
        clearAllAccessories(char);clearAllOutfit(char)
        local head=char:FindFirstChild("Head")
        if head then
            if head:IsA("MeshPart") then pcall(function() head.MeshId="";head.TextureID="" end) end
            for _,d in ipairs(char:GetChildren()) do if d:IsA("CharacterMesh") and d.BodyPart==Enum.BodyPart.Head then pcall(function() d:Destroy() end) end end
            head.Transparency=0
        end
        return true
    end
    clearAllAccessories(char);clearAllOutfit(char)
    return applySkinPack(currentName)
end

_G.crashduelsSkins={
    names=names,
    get=function() return currentName end,
    setByName=function(name,applyNow)
        for i,n in ipairs(names) do
            if n==name then
                index=i;currentName=n;_G.crashduelsSkinsState.name=n
                if applyNow~=false then applyCurrent() end
                return true
            end
        end
        return false
    end,
    next=function()
        index=index+1;if index>#names then index=1 end
        currentName=names[index];_G.crashduelsSkinsState.name=currentName;applyCurrent();return currentName
    end,
    prev=function()
        index=index-1;if index<1 then index=#names end
        currentName=names[index];_G.crashduelsSkinsState.name=currentName;applyCurrent();return currentName
    end,
    apply=applyCurrent
}

LP.CharacterAdded:Connect(function()
    task.wait(0.5)
    if currentName~="Off" then pcall(applyCurrent) end
end)
]==])()


loadstring([==[

local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local UserInputService  = game:GetService("UserInputService")

local LP = Players.LocalPlayer

local CONFIG = {
    BLOCK_DELAY = 1.15,
    PIVOT_DELAY = 1.25,
    STEP_DELAY  = 0.095,

    POINTS_R = {
        {x = -461.00, z =  62.58},
        {x = -459.24, z = -11.13},
        {x = -484.88, z =  24.08},
    },
    POINTS_L = {
        {x = -461.00, z =  62.58},
        {x = -468.65, z = 133.95},
        {x = -484.88, z =  96.05},
    },

    SIDE = "R",
}

local enabled   = false
local running   = false
local conn      = nil
local gen       = 0
local wasDown   = false

local function runTPRagdoll()
    local side = CONFIG.SIDE
    local pts  = (side == "L") and CONFIG.POINTS_L or CONFIG.POINTS_R

    gen = gen + 1
    local myGen = gen

    task.delay(CONFIG.BLOCK_DELAY, function()
        if myGen ~= gen then return end
        running = true
    end)

    task.delay(CONFIG.PIVOT_DELAY, function()
        if myGen ~= gen then return end

        local char = LP.Character
        if not char then
            running = false
            return
        end

        for _, pos in ipairs(pts) do
            if myGen ~= gen then return end
            pcall(function()
                local here = char:GetPivot().Position
                char:PivotTo(CFrame.new(pos.x, here.Y, pos.z))
            end)
            task.wait(CONFIG.STEP_DELAY)
        end

        running = false
    end)
end

local function startWatcher()
    if conn then conn:Disconnect() end
    wasDown = false

    conn = RunService.Heartbeat:Connect(function()
        if not enabled then return end

        local char = LP.Character
        local hum  = char and char:FindFirstChildOfClass("Humanoid")

        if not hum or hum.Health <= 0 then
            wasDown = false
            return
        end

        local st = hum:GetState()
        local down = (st == Enum.HumanoidStateType.Physics)
                  or (st == Enum.HumanoidStateType.Ragdoll)

        if down and not wasDown then
            wasDown = true
            runTPRagdoll()
        elseif not down then
            wasDown = false
        end
    end)
end

local function stopWatcher()
    if conn then
        conn:Disconnect()
        conn = nil
    end
    gen = gen + 1     -- يلغي أي عملية جارية
    running = false
    wasDown = false
end

local function setEnabled(on)
    enabled = on and true or false
    if enabled then
        startWatcher()
    else
        stopWatcher()
    end
end

_G.crashduelsTPRagdollSetEnabled = setEnabled

]==])()

loadstring([==[

local Players      = game:GetService("Players")
local RunService   = game:GetService("RunService")
local Lighting     = game:GetService("Lighting")

local LP = Players.LocalPlayer

local CONFIG = {
    MAX_BLUR       = 7,      -- أقصى قوة blur
    SENSITIVITY    = 20,     -- حساسية الحركة (كل ما زاد، يشتغل أسرع)
    SMOOTHNESS     = 10,     -- نعومة التغيير (كل ما زاد، أسرع)
    FADE_SPEED     = 8,      -- سرعة fade out لما تسكن
    ENABLED        = false,
}

local blurEffect = nil
local lastCFrame = nil
local currentValue = 0

local function createBlur()
    local existing = Lighting:FindFirstChild("AmbitiousMotionBlur")
    if existing then existing:Destroy() end

    blurEffect = Instance.new("BlurEffect")
    blurEffect.Name = "AmbitiousMotionBlur"
    blurEffect.Size = 0
    blurEffect.Enabled = true
    blurEffect.Parent = Lighting
end

local function removeBlur()
    if blurEffect and blurEffect.Parent then
        pcall(function() blurEffect:Destroy() end)
    end
    blurEffect = nil
    currentValue = 0
end

local function startLoop()
    createBlur()

    local camera = workspace.CurrentCamera
    if camera then
        lastCFrame = camera.CFrame
    end

    RunService.RenderStepped:Connect(function(dt)
        if not CONFIG.ENABLED then
            if blurEffect and blurEffect.Parent then
                blurEffect.Size = 0
            end
            return
        end

        local cam = workspace.CurrentCamera
        if not cam or not blurEffect or not blurEffect.Parent then return end

        local currentCF = cam.CFrame
        local dot = currentCF.LookVector:Dot(lastCFrame.LookVector)
        local angleRad = math.acos(math.clamp(dot, -1, 1))
        local angleDeg = math.deg(angleRad)

        local speed = angleDeg * CONFIG.SENSITIVITY
        local targetBlur = math.min(speed, CONFIG.MAX_BLUR)

        currentValue = currentValue + (targetBlur - currentValue) * math.min(1, dt * CONFIG.SMOOTHNESS)

        if targetBlur < currentValue then
            currentValue = currentValue - (currentValue - targetBlur) * math.min(1, dt * CONFIG.FADE_SPEED)
        end

        blurEffect.Size = math.max(0, currentValue)

        lastCFrame = currentCF
    end)
end

startLoop()

workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
    local cam = workspace.CurrentCamera
    if cam then
        lastCFrame = cam.CFrame
    end
end)
_G.crashduelsBlurSetEnabled = function(on)
    CONFIG.ENABLED = on == true
    if not CONFIG.ENABLED and blurEffect then blurEffect.Size = 0 end
end

]==])()

loadstring([==[

local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local LP = Players.LocalPlayer

local CONFIG = {
    MESH_SCALE = Vector3.new(0.001, 0.001, 0.001),
    MESH_ID    = "rbxassetid://1095708",
}

local enabled   = false
local conns     = {}   -- اتصالات الـ transparency watcher
local charConn  = nil  -- اتصال CharacterAdded

local function cleanConns()
    for _, c in ipairs(conns) do
        pcall(function() c:Disconnect() end)
    end
    conns = {}
end

local function removeFace(head)
    local face = head:FindFirstChild("face")
    if face then face:Destroy() end
end

local function applyHeadlessMesh(head)
    if not head then return end

    if head:FindFirstChild("HeadlessMesh") then return end

    head.Transparency = 1
    head.CanCollide   = false

    removeFace(head)

    local mesh = Instance.new("SpecialMesh")
    mesh.Name     = "HeadlessMesh"
    mesh.MeshType = Enum.MeshType.FileMesh
    mesh.MeshId   = CONFIG.MESH_ID
    mesh.Scale    = CONFIG.MESH_SCALE
    mesh.Parent   = head

    local transConn = head:GetPropertyChangedSignal("Transparency"):Connect(function()
        if head.Transparency ~= 1 then
            head.Transparency = 1
        end
    end)
    table.insert(conns, transConn)

    local childConn = head.ChildAdded:Connect(function(child)
        if child.Name == "face" and child:IsA("Decal") then
            child:Destroy()
        end
    end)
    table.insert(conns, childConn)
end

local function applyToCharacter(character)
    if not character then return end

    cleanConns()

    local head = character:FindFirstChild("Head")
    if not head then
        head = character:WaitForChild("Head", 5)
    end

    if head and enabled then
        applyHeadlessMesh(head)
    end
end

local function removeHeadless()
    cleanConns()

    pcall(function()
        local char = LP.Character
        if not char then return end

        local head = char:FindFirstChild("Head")
        if not head then return end

        local m = head:FindFirstChild("HeadlessMesh")
        if m then m:Destroy() end

        head.Transparency = 0
        head.CanCollide   = true
    end)
end

local function setEnabled(on)
    enabled = on and true or false

    if enabled then
        if LP.Character then
            applyToCharacter(LP.Character)
        end

        if charConn then charConn:Disconnect() end
        charConn = LP.CharacterAdded:Connect(function(char)
            task.wait(0.1)   -- ننتظر لين الرأس يكتمل
            if enabled then
                applyToCharacter(char)
            end
        end)

    else
        removeHeadless()

        if charConn then
            charConn:Disconnect()
            charConn = nil
        end

    end
end

_G.crashduelsHeadlessSetEnabled = setEnabled

]==])()

loadstring([==[

local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local LP = Players.LocalPlayer

local CONFIG = {
    MESH_ID    = "rbxassetid://101851696",   -- mesh الرجل
    TEXTURE_ID = "rbxassetid://101851254",   -- texture الرجل
    COLOR      = Color3.fromRGB(64, 64, 64), -- لون الرجل الداكن
}

local enabled  = false
local conns    = {}    -- اتصالات الحماية
local charConn = nil   -- اتصال CharacterAdded

local function cleanConns()
    for _, c in ipairs(conns) do
        pcall(function() c:Disconnect() end)
    end
    conns = {}
end

local function applyKorbloxR6(character)
    local rightLeg = character:FindFirstChild("Right Leg")
    if not rightLeg then return end
    if rightLeg:FindFirstChild("KorbloxMesh") then return end

    for _, child in ipairs(rightLeg:GetChildren()) do
        if child:IsA("SpecialMesh") or child:IsA("CharacterMesh") then
            child:Destroy()
        end
    end

    rightLeg.Color = CONFIG.COLOR

    local colorConn = rightLeg:GetPropertyChangedSignal("Color"):Connect(function()
        if rightLeg.Color ~= CONFIG.COLOR then
            rightLeg.Color = CONFIG.COLOR
        end
    end)
    table.insert(conns, colorConn)

    local mesh = Instance.new("SpecialMesh")
    mesh.Name      = "KorbloxMesh"
    mesh.MeshType  = Enum.MeshType.FileMesh
    mesh.MeshId    = CONFIG.MESH_ID
    mesh.TextureId = CONFIG.TEXTURE_ID
    mesh.Scale     = Vector3.new(1, 1, 1)
    mesh.Parent    = rightLeg
end

local function applyKorbloxR15(character)
    local rightUpperLeg = character:FindFirstChild("RightUpperLeg")
    if not rightUpperLeg then return end
    if character:FindFirstChild("KorbloxLeg") then return end

    rightUpperLeg.Transparency = 1

    local rightLowerLeg = character:FindFirstChild("RightLowerLeg")
    local rightFoot     = character:FindFirstChild("RightFoot")
    if rightLowerLeg then rightLowerLeg.Transparency = 1 end
    if rightFoot     then rightFoot.Transparency     = 1 end

    local korbloxLeg = Instance.new("Part")
    korbloxLeg.Name       = "KorbloxLeg"
    korbloxLeg.Size       = Vector3.new(1, 2, 1)
    korbloxLeg.Anchored   = false
    korbloxLeg.CanCollide = false
    korbloxLeg.Color      = CONFIG.COLOR
    korbloxLeg.Parent     = character

    local mesh = Instance.new("SpecialMesh")
    mesh.MeshType  = Enum.MeshType.FileMesh
    mesh.MeshId    = CONFIG.MESH_ID
    mesh.TextureId = CONFIG.TEXTURE_ID
    mesh.Scale     = Vector3.new(1, 1, 1)
    mesh.Parent    = korbloxLeg

    local weld = Instance.new("Weld")
    weld.Part0 = rightUpperLeg
    weld.Part1 = korbloxLeg
    weld.C0    = CFrame.new(0, -0.45, 0)
    weld.Parent = korbloxLeg
end

local function applyToCharacter(character)
    if not character then return end

    cleanConns()

    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if not humanoid then
        humanoid = character:WaitForChild("Humanoid", 5)
    end
    if not humanoid then return end

    task.wait(0.1)  -- ننتظر لين الأجزاء تكتمل

    if not enabled then return end

    if humanoid.RigType == Enum.HumanoidRigType.R6 then
        applyKorbloxR6(character)
    elseif humanoid.RigType == Enum.HumanoidRigType.R15 then
        applyKorbloxR15(character)
    end
end

local function removeKorblox()
    cleanConns()

    pcall(function()
        local char = LP.Character
        if not char then return end

        local rightLeg = char:FindFirstChild("Right Leg")
        if rightLeg then
            local m = rightLeg:FindFirstChild("KorbloxMesh")
            if m then m:Destroy() end
        end

        local korbloxLeg = char:FindFirstChild("KorbloxLeg")
        if korbloxLeg then korbloxLeg:Destroy() end

        local rul = char:FindFirstChild("RightUpperLeg")
        local rll = char:FindFirstChild("RightLowerLeg")
        local rf  = char:FindFirstChild("RightFoot")
        if rul then rul.Transparency = 0 end
        if rll then rll.Transparency = 0 end
        if rf  then rf.Transparency  = 0 end
    end)
end

local function setEnabled(on)
    enabled = on and true or false

    if enabled then
        if LP.Character then
            applyToCharacter(LP.Character)
        end

        if charConn then charConn:Disconnect() end
        charConn = LP.CharacterAdded:Connect(function(char)
            task.wait(0.1)
            if enabled then
                applyToCharacter(char)
            end
        end)

    else
        removeKorblox()

        if charConn then
            charConn:Disconnect()
            charConn = nil
        end

    end
end

_G.crashduelsKorbloxSetEnabled = setEnabled

]==])()

loadstring([==[

local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local TweenService     = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local LP = Players.LocalPlayer

local CONFIG = {
    FRAME_W  = 420,
    FRAME_H  = 52,
    DURATION = 2.35,          -- مدة البار
    THRESHOLD = 25,           -- walkspeed أقل من هذا = تشيل
    POS_Y    = 18,            -- مكان الظهور من فوق
}

local COL_RED   = Color3.fromRGB(180, 30, 30)
local COL_GREEN = Color3.fromRGB(255, 145, 75)

local enabled  = false
local active   = false
local wasLow   = false
local gen      = 0
local gui      = nil

local function isLow()
    local char = LP.Character
    local hum  = char and char:FindFirstChildOfClass("Humanoid")
    if not hum then return false end
    return hum.WalkSpeed < CONFIG.THRESHOLD
end

local function closeWarning()
    if not gui or not gui.Parent then return end
    local frame = gui:FindFirstChild("WarningFrame")
    local g = gui
    gui = nil
    active = false

    if frame then
        TweenService:Create(frame, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
            Position = UDim2.new(0.5, -CONFIG.FRAME_W/2, 0, -60)
        }):Play()
    end

    task.delay(0.35, function()
        pcall(function() g:Destroy() end)
    end)
end

local function showWarning()
    if active then return end
    if gui and gui.Parent then return end

    active = true
    gen = gen + 1
    local myGen = gen

    gui = Instance.new("ScreenGui")
    gui.Name = "AmbitiousHubKickWarning"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.DisplayOrder = 99999
    gui.Parent = game:GetService("CoreGui")

    local frame = Instance.new("Frame")
    frame.Name = "WarningFrame"
    frame.Size = UDim2.new(0, CONFIG.FRAME_W, 0, CONFIG.FRAME_H)
    frame.Position = UDim2.new(0.5, -CONFIG.FRAME_W/2, 0, -60)
    frame.BackgroundColor3 = COL_RED
    frame.BackgroundTransparency = 0
    frame.BorderSizePixel = 0
    frame.ClipsDescendants = true
    frame.ZIndex = 1
    frame.Parent = gui

    local corner1 = Instance.new("UICorner", frame)
    corner1.CornerRadius = UDim.new(0, 12)

    local fillFrame = Instance.new("Frame")
    fillFrame.Name = "FillFrame"
    fillFrame.Size = UDim2.new(0, 0, 1, 0)
    fillFrame.Position = UDim2.new(0, 0, 0, 0)
    fillFrame.BackgroundColor3 = COL_GREEN
    fillFrame.BackgroundTransparency = 0
    fillFrame.BorderSizePixel = 0
    fillFrame.ZIndex = 2
    fillFrame.Parent = frame

    local corner2 = Instance.new("UICorner", fillFrame)
    corner2.CornerRadius = UDim.new(0, 12)

    local warnText = Instance.new("TextLabel")
    warnText.Name = "WarningText"
    warnText.Size = UDim2.new(1, -24, 1, 0)
    warnText.Position = UDim2.new(0, 12, 0, 0)
    warnText.BackgroundTransparency = 1
    warnText.Text = "DONT COLLECT"
    warnText.TextColor3 = Color3.fromRGB(255, 255, 255)
    warnText.Font = Enum.Font.GothamBlack
    warnText.TextSize = 16
    warnText.TextXAlignment = Enum.TextXAlignment.Center
    warnText.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
    warnText.TextStrokeTransparency = 0.25
    warnText.ZIndex = 3
    warnText.Parent = frame

    TweenService:Create(frame, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
        Position = UDim2.new(0.5, -CONFIG.FRAME_W/2, 0, CONFIG.POS_Y)
    }):Play()

    task.spawn(function()
        local t0 = tick()

        while true do
            if gen ~= myGen or not gui or not gui.Parent then
                active = false
                return
            end

            if not isLow() then
                closeWarning()
                return
            end

            local elapsed = tick() - t0
            local p = math.clamp(elapsed / CONFIG.DURATION, 0, 1)
            fillFrame.Size = UDim2.new(0, math.floor(p * CONFIG.FRAME_W), 1, 0)

            if p >= 1 then break end
            RunService.Heartbeat:Wait()
        end

        if gen ~= myGen or not gui or not gui.Parent then
            active = false
            return
        end

        warnText.Text = "COLLECT NOW"

        while true do
            if gen ~= myGen or not gui or not gui.Parent then
                active = false
                return
            end
            if not isLow() then break end
            task.wait(0.05)
        end

        if gen ~= myGen or not gui or not gui.Parent then
            active = false
            return
        end
        closeWarning()
    end)
end

RunService.Heartbeat:Connect(function()
    if not enabled then
        if active then closeWarning() end
        wasLow = false
        return
    end
    local low = isLow()

    if low == wasLow then return end
    wasLow = low

    if low then
        showWarning()
    end
end)
_G.crashduelsKickWarningSetEnabled = function(on) enabled = on == true end

]==])()

loadstring([==[

local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local LP = Players.LocalPlayer

local BAT_SKIN_NAME    = "BlueSaber"     -- DiamondSword / Katana / BlueSaber
local MEDUSA_SKIN_NAME = "MagicOrb"      -- DesertEagle / Skull / BlueOrb / MagicOrb

local BLUE      = Color3.fromRGB(255, 119, 42)
local BLUE_NEON = Color3.fromRGB(255, 174, 112)

local SKINS = {
    DiamondSword = {
        mesh    = "rbxassetid://8827558932",
        texture = "rbxassetid://8827558969",
        scale   = Vector3.new(0.2, 0.2, 0.2),
        c0      = CFrame.new(-0.05, -0.1, -0.12) * CFrame.Angles(math.rad(90), math.rad(180), 300),
    },
    Katana = {
        mesh    = "rbxassetid://13528902482",
        texture = "rbxassetid://13528902373",
        scale   = Vector3.new(1.4, 1.4, 1.4),
        c0      = CFrame.new(0, 0.6, 0) * CFrame.Angles(math.rad(270), math.rad(180), math.rad(180)),
    },
    BlueSaber = {
        mesh    = "rbxassetid://8827558932",
        texture = "",
        scale   = Vector3.new(0.22, 0.35, 0.22),
        c0      = CFrame.new(-0.05, -0.1, -0.12) * CFrame.Angles(math.rad(90), math.rad(180), 300),
        color   = BLUE,
        material = Enum.Material.Neon,
        addTrail = true,
    },

    DesertEagle = {
        mesh    = "rbxassetid://430251413",
        texture = "rbxassetid://435840335",
        scale   = Vector3.new(0.01, 0.01, 0.01),
        c0      = CFrame.new(0, 0, -0.8) * CFrame.Angles(math.rad(330), math.rad(180), 0),
    },
    Skull = {
        mesh    = "rbxassetid://2050312704",
        texture = "rbxassetid://2050313393",
        scale   = Vector3.new(1, 1, 1),
        c0      = CFrame.new(0, 0.65, -0.4) * CFrame.Angles(math.rad(330), 0, 0),
    },
    BlueOrb = {
        mesh    = "rbxassetid://430251413",
        texture = "",
        scale   = Vector3.new(0.02, 0.02, 0.02),
        c0      = CFrame.new(0, 0, -0.8) * CFrame.Angles(math.rad(330), math.rad(180), 0),
        color   = BLUE,
        material = Enum.Material.Neon,
        addTrail = true,
    },

    MagicOrb = {
        shape    = Enum.PartType.Ball,
        size     = 0.75,                       -- حجم الكرة (صغير نسبياً)
        c0       = CFrame.new(0, -0.05, 0),    -- داخل الـ Handle
        color    = BLUE,
        material = Enum.Material.Neon,
        transparency = 0.1,
        addTrail = true,
        addLight = true,
        addParticles = true,
        addCore = true,
        coreSize = 0.35,                       -- حجم الكرة الداخلية البيضاء
    },
}

local SOUNDS = {
    Bat    = { id = "rbxassetid://5713085119", skip = 0.2 },
    Medusa = { id = "rbxassetid://3102797479", doublePlay = true, delay = 0.5 },
}

local enabled       = false
local tracked       = setmetatable({}, {__mode = "k"})
local watchers      = setmetatable({}, {__mode = "k"})
local pendingHandle = setmetatable({}, {__mode = "k"})
local crashduelsedSounds  = setmetatable({}, {__mode = "k"})

local function isReplica(d)
    if d.Name == "LocalReplica" then return true end
    return d:FindFirstAncestor("LocalReplica") ~= nil
end

local function matchItem(tool)
    if not tool:IsA("Tool") then return nil end
    local n = tool.Name:lower()
    if n:find("bat") or n:find("slap") then return "Bat" end
    if n:find("medusa") then return "Medusa" end
    return nil
end

local function hidePart(entry, d)
    if isReplica(d) then return end
    if d:IsA("BasePart") or d:IsA("Decal") or d:IsA("Texture") then
        if entry.hidden[d] ~= nil then return end
        entry.hidden[d] = d.Transparency
        pcall(function() d.Transparency = 1 end)
    end
end

local function buildReplica(handle, skinData)
    local existing = handle:FindFirstChild("LocalReplica")
    if existing then pcall(function() existing:Destroy() end) end

    local m = Instance.new("Model")
    m.Name = "LocalReplica"

    local p = Instance.new("Part")
    p.Name        = "MainPart"
    p.CanCollide  = false
    p.CanQuery    = false
    p.CanTouch    = false
    p.Massless    = true
    p.Anchored    = false
    p.Locked      = true

    if skinData.shape == Enum.PartType.Ball then
        p.Shape = Enum.PartType.Ball
        local s = skinData.size or 0.75
        p.Size = Vector3.new(s, s, s)
    else
        p.Size = Vector3.new(1, 1, 1)
    end

    if skinData.color then
        p.Color        = skinData.color
        p.Material     = skinData.material or Enum.Material.Neon
        p.Transparency = skinData.transparency or 0.1
    else
        p.Transparency = 0
    end

    p.Parent = m

    if skinData.mesh and skinData.mesh ~= "" then
        pcall(function()
            local mesh = Instance.new("SpecialMesh")
            mesh.MeshType  = Enum.MeshType.FileMesh
            mesh.MeshId    = skinData.mesh
            if skinData.texture and skinData.texture ~= "" then
                mesh.TextureId = skinData.texture
            end
            mesh.Scale = skinData.scale or Vector3.new(1, 1, 1)
            mesh.Parent = p
        end)
    end

    local ok, err = pcall(function()
        local w = Instance.new("Weld")
        w.Name   = "ReplicaWeld"
        w.Part0  = handle
        w.Part1  = p
        w.C0     = skinData.c0
        w.Parent = p
    end)

    if not ok then
        warn("[Custom Tools] Weld failed:", err)
        pcall(function() m:Destroy() end)
        return nil
    end

    if skinData.addCore then
        pcall(function()
            local core = Instance.new("Part")
            core.Name        = "OrbCore"
            core.Shape       = Enum.PartType.Ball
            local cs = skinData.coreSize or 0.35
            core.Size        = Vector3.new(cs, cs, cs)
            core.Color       = Color3.fromRGB(255, 255, 255)
            core.Material    = Enum.Material.Neon
            core.Transparency = 0
            core.CanCollide  = false
            core.CanQuery    = false
            core.CanTouch    = false
            core.Massless    = true
            core.Anchored    = false
            core.Locked      = true

            local coreW = Instance.new("Weld")
            coreW.Name   = "CoreWeld"
            coreW.Part0  = p
            coreW.Part1  = core
            coreW.C0     = CFrame.new(0, 0, 0)
            coreW.Parent = core

            core.Parent = m

            local coreLight = Instance.new("PointLight")
            coreLight.Color      = skinData.color or BLUE
            coreLight.Range      = 10
            coreLight.Brightness = 5
            coreLight.Shadows    = false
            coreLight.Parent     = core
        end)
    end

    if skinData.addLight and not skinData.addCore then
        pcall(function()
            local light = Instance.new("PointLight")
            light.Color      = skinData.color or BLUE
            light.Range      = 10
            light.Brightness = 4
            light.Shadows    = false
            light.Parent     = p
        end)
    end

    if skinData.addTrail then
        pcall(function()
            local a0 = Instance.new("Attachment")
            a0.Name = "TrailA0"
            a0.Position = Vector3.new(0, 0.3, 0)
            a0.Parent = p

            local a1 = Instance.new("Attachment")
            a1.Name = "TrailA1"
            a1.Position = Vector3.new(0, -0.3, 0)
            a1.Parent = p

            local trail = Instance.new("Trail")
            trail.Attachment0 = a0
            trail.Attachment1 = a1
            trail.Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, skinData.color or BLUE),
                ColorSequenceKeypoint.new(1, BLUE_NEON),
            })
            trail.Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 0.2),
                NumberSequenceKeypoint.new(1, 1),
            })
            trail.Lifetime      = 0.4
            trail.LightEmission = 0.9
            trail.Parent        = p
        end)
    end

    if skinData.addParticles then
        pcall(function()
            local emitter = Instance.new("ParticleEmitter")
            emitter.Name = "MagicParticles"
            emitter.Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, skinData.color or BLUE),
                ColorSequenceKeypoint.new(1, BLUE_NEON),
            })
            emitter.LightEmission = 1
            emitter.Size = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 0.1),
                NumberSequenceKeypoint.new(1, 0),
            })
            emitter.Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 0),
                NumberSequenceKeypoint.new(1, 1),
            })
            emitter.Lifetime  = NumberRange.new(0.5, 0.9)
            emitter.Rate      = 15
            emitter.Speed     = NumberRange.new(0.5, 1.5)
            emitter.SpreadAngle = Vector2.new(180, 180)
            emitter.EmissionDirection = Enum.NormalId.Top
            emitter.Parent = p
        end)
    end

    m.Parent = handle
    return m
end

local function crashduelsSound(entry, snd)
    if not snd:IsA("Sound") then return end
    if snd.Name == "CustomSound" then return end
    if crashduelsedSounds[snd] then return end
    if entry.muted[snd] ~= nil then return end

    entry.muted[snd] = snd.Volume
    crashduelsedSounds[snd] = true

    local function trigger()
        if not enabled then return end
        if snd.Playing or snd.TimePosition > 0 then
            pcall(function()
                snd.Volume = 0
                snd:Stop()
            end)
            local cs = entry.sound
            if cs and cs.Parent then
                local d = entry.soundData
                if entry.timer then
                    pcall(task.cancel, entry.timer)
                    entry.timer = nil
                end
                pcall(function()
                    cs:Stop()
                    cs.TimePosition = d.skip or 0
                    cs.Volume = 1
                    cs:Play()
                end)
                if d.doublePlay and d.delay then
                    entry.timer = task.delay(d.delay, function()
                        entry.timer = nil
                        if enabled and cs and cs.Parent then
                            pcall(function()
                                cs:Stop()
                                cs.TimePosition = d.skip or 0
                                cs.Volume = 1
                                cs:Play()
                            end)
                        end
                    end)
                end
            end
        end
    end

    local c1 = snd:GetPropertyChangedSignal("Playing"):Connect(trigger)
    local c2 = snd:GetPropertyChangedSignal("TimePosition"):Connect(trigger)
    table.insert(entry.conns, c1)
    table.insert(entry.conns, c2)

    local c3
    c3 = snd.AncestryChanged:Connect(function(_, parent)
        if parent then return end
        pcall(function() c1:Disconnect() end)
        pcall(function() c2:Disconnect() end)
        pcall(function() c3:Disconnect() end)
        crashduelsedSounds[snd] = nil
        entry.muted[snd] = nil
    end)
    table.insert(entry.conns, c3)

    if snd.Playing then trigger() end
end

local function setupTool(tool)
    if tracked[tool] then return end

    local kind = matchItem(tool)
    if not kind then return end

    local handle = tool:FindFirstChild("Handle")
    if not handle then
        if pendingHandle[tool] then return end
        local c
        c = tool.ChildAdded:Connect(function(child)
            if child.Name == "Handle" then
                pcall(function() c:Disconnect() end)
                pendingHandle[tool] = nil
                if enabled then setupTool(tool) end
            end
        end)
        pendingHandle[tool] = c
        return
    end

    local entry = { hidden = {}, conns = {}, muted = {}, kind = kind }
    tracked[tool] = entry

    for _, d in ipairs(tool:GetDescendants()) do
        pcall(hidePart, entry, d)
    end

    local skinData
    if kind == "Bat" then
        skinData = SKINS[BAT_SKIN_NAME] or SKINS.DiamondSword
    else
        skinData = SKINS[MEDUSA_SKIN_NAME] or SKINS.DesertEagle
    end

    local ok, err = pcall(buildReplica, handle, skinData)
    if not ok then
        warn("[Custom Tools] buildReplica failed:", err)
    end

    local soundData = SOUNDS[kind]
    if soundData then
        pcall(function()
            local old = handle:FindFirstChild("CustomSound")
            if old then old:Destroy() end

            local cs = Instance.new("Sound")
            cs.Name        = "CustomSound"
            cs.SoundId     = soundData.id
            cs.Volume      = 1
            cs.Looped      = false
            cs.RollOffMode = Enum.RollOffMode.Inverse
            cs.MaxDistance = 1000
            cs.MinDistance = 1000
            cs.Parent      = handle

            entry.sound     = cs
            entry.soundData = soundData

            for _, d in ipairs(tool:GetDescendants()) do
                pcall(crashduelsSound, entry, d)
            end

            table.insert(entry.conns, tool.DescendantAdded:Connect(function(d)
                if tracked[tool] then pcall(crashduelsSound, entry, d) end
            end))
        end)
    end

    table.insert(entry.conns, tool.DescendantAdded:Connect(function(d)
        if tracked[tool] then pcall(hidePart, entry, d) end
    end))

    table.insert(entry.conns, tool.AncestryChanged:Connect(function(_, parent)
        if not parent then teardown(tool) end
    end))
end

function teardown(tool)
    local entry = tracked[tool]
    if not entry then return end

    if entry.timer then
        pcall(task.cancel, entry.timer)
        entry.timer = nil
    end

    for _, conn in ipairs(entry.conns) do
        pcall(function() conn:Disconnect() end)
    end

    local handle = tool:FindFirstChild("Handle")
    if handle then
        local rep = handle:FindFirstChild("LocalReplica")
        if rep then pcall(function() rep:Destroy() end) end
    end

    if entry.sound then
        pcall(function() entry.sound:Destroy() end)
    end

    for obj, orig in pairs(entry.hidden) do
        if obj and obj.Parent then
            pcall(function() obj.Transparency = orig end)
        end
    end

    for snd, vol in pairs(entry.muted) do
        crashduelsedSounds[snd] = nil
        if snd and snd.Parent then
            pcall(function() snd.Volume = vol end)
        end
    end

    tracked[tool] = nil
end

local function tryRegister(inst)
    if not enabled then return end
    if inst:IsA("Tool") and matchItem(inst) then
        pcall(setupTool, inst)
    end
end

local function unwatch(container)
    local conns = watchers[container]
    if not conns then return end
    for _, c in ipairs(conns) do
        pcall(function() c:Disconnect() end)
    end
    watchers[container] = nil
end

local function watch(container)
    if not container or watchers[container] then return end
    watchers[container] = { container.ChildAdded:Connect(tryRegister) }
    for _, child in ipairs(container:GetChildren()) do
        pcall(tryRegister, child)
    end
end

local function watchAll()
    watch(LP:FindFirstChildOfClass("Backpack"))
    watch(LP.Character)
end

LP.ChildAdded:Connect(function(child)
    if enabled and child:IsA("Backpack") then
        watch(child)
    end
end)

LP.CharacterAdded:Connect(function(char)
    task.wait(0.1)
    for tool in pairs(tracked) do
        pcall(teardown, tool)
    end
    for _, c in pairs(pendingHandle) do
        pcall(function() c:Disconnect() end)
    end
    table.clear(pendingHandle)
    for container in pairs(watchers) do
        unwatch(container)
    end
    if not enabled then return end
    watch(char)
    task.defer(function()
        if enabled then watchAll() end
    end)
end)

local function setEnabled(on)
    enabled = on and true or false

    if enabled then
        watchAll()
    else
        for tool in pairs(tracked) do
            pcall(teardown, tool)
        end
        for _, c in pairs(pendingHandle) do
            pcall(function() c:Disconnect() end)
        end
        table.clear(pendingHandle)
        for container in pairs(watchers) do
            unwatch(container)
        end
    end
end

_G.crashduelsCustomToolsSetEnabled = setEnabled

]==])()


-- Duplicate Crash Auto Steal engine removed; the single shared engine is defined above.

saveConfig = function()
    local function ks(e)
        if e.kb then return {kb=e.kb.Name,gp=e.gp and e.gp.Name}
        elseif e.gp then return {gp=e.gp.Name}
        else return {kb=nil,gp=nil} end
    end

    local cfg = {
        normalSpeed=NS,
        carrySpeed=CS,
        laggerSpeed=LAGGER_SPEED,
        laggerCarrySpeed=LAGGER_CARRY_SPEED,
        carrySpeedActive=carrySpeedActive,
        laggerModeEnabled=laggerModeEnabled,
        autoCarry=autoCarryEnabled,
        autoLeft=autoLeftEnabled,
        autoRight=autoRightEnabled,
        autoBat=autoBatEnabled,
        autoPlay=autoPlayEnabled,
        autoSwing=autoSwingEnabled,
        autoMedusa=autoMedusaEnabled,
        aimbotSpeed=aimbotSpeed,
        shinyGraphics=shinyGraphicsEnabled,
        displayMode=displayMode,
        stretchRezValue=stretchRezValue,
        introSong="2pac",
        dropActive=dropActive,
        dropMethod=dropMethod,

        antiRagdoll=antiRagdollEnabled,
        infiniteJump=infJumpEnabled,
        infiniteJumpMode=infJumpMode,
        medusaCounter=medusaCounterEnabled,
        batCounter=batCounterEnabled,
        batCounterMode="V1",
        themeIndex=themeIndex,
        antiKick=antiKickEnabled,
        tpRagdoll=tpRagdollEnabled,
        antiLag=antiLagEnabled,
        fpsBoost=fpsBoostWanted,
        stretchRez=stretchRezEnabled,
        antiDie=_G.crashduelsTests.test1,
        bodylock=_G.crashduelsTests.test2,
        unwalk=_G.crashduelsTests.test3,

        autoTPEnabled=autoTPEnabled,
        autoTPHeight=autoTPHeight,
        tpBatMode=tpBatMode,
        tpBatActive=tpBatActive,
        tpBatDist=tpBatDist,
        tpBatSpamJump=tpBatSpamJump,
        -- Save both Aimbot selectors separately:
        -- aimbotVersion = Normal/Bypass
        -- aimbotMode = V1/V2
        aimbotVersion=aimbotVersion,
        aimbotMode=aimbotMode,

        playerESP=_G.crashduelsVisualTests.test4,
        blur=blurEnabled,
        headless=headlessEnabled,
        korblox=korbloxEnabled,
        kickWarning=kickWarningEnabled,
        autoSteal=autoStealEnabled,
        autoStealRadius=autoStealRadius,
        ultraTPDown=ultraTPDownEnabled,
        antiBat=(_G._crashduelsAntiBatSaved==true),
        ragdollGui=ragdollGuiEnabled,
        skyTheme=currentSkyTheme,
        animationsPack=_G.crashduelsAnimations and _G.crashduelsAnimations.get and _G.crashduelsAnimations.get() or "Off",
        skinsPack=(function()
            local skinName=_G._KawatanSkinColor
            if not _G._KawatanSkinLoaded then
                local saved=_G.crashduelsSavedCfg and _G.crashduelsSavedCfg.skinsPack
                if type(saved)=="string" and saved~="" then skinName=saved end
            end
            return skinName or "Off"
        end)(),
        skinsEnabled=(_G._KawatanSkinChanger and _G._KawatanSkinChanger.IsEnabled and _G._KawatanSkinChanger.IsEnabled())==true,
        fovValue=fovValue,

        mobileButtonsEnabled=mobileButtonsEnabled,
        mobileButtonsLocked=mobileButtonsLocked,
        mobileButtonsSize=mobileButtonsSize,
        statsBarSize=statsBarSize,
        circleButtonsEnabled=circleButtonsEnabled,
        editButtonsEnabled=editButtonsEnabled,
        uiScale=uiScale,
        backgroundImage=backgroundImage,
        currentBgIndex=currentBgIndex,
        introEnabled=introEnabled,
        uiLocked=uiLocked,

        test=_G.crashduelsTestEnabled,
        test1=_G.crashduelsTests.test1,
        test2=_G.crashduelsTests.test2,
        test3=_G.crashduelsTests.test3,
        test4=_G.crashduelsTests.test4,
        test5=_G.crashduelsTests.test5,
        visualTest4=_G.crashduelsVisualTests.test4,

        dropBrainrotKey=ks(KB.DropBrainrot),
        autoLeftKey=ks(KB.AutoLeft),
        autoRightKey=ks(KB.AutoRight),
        autoBatKey=ks(KB.AutoBat),
        autoPlayKey=ks(KB.AutoPlay),
        laggerToggleKey=ks(KB.LaggerToggle),
        tpDownKey=ks(KB.TPDown),
        guiHideKey=ks(KB.GuiHide),
        speedToggleKey=ks(KB.SpeedToggle),
        tpBatKey=ks(KB.TPBat),
    }

    if writefile then
        pcall(function()
            writefile("Crash Duels_duelspc.jsom",HS:JSONEncode(cfg))
        end)
    end
end

_G.crashduelsSaveConfig = saveConfig

task.spawn(function() while task.wait(5) do saveConfig() end end)

_G.crashduelsResetAllSettings = function()
    NS=59;CS=30;LAGGER_SPEED=15;LAGGER_CARRY_SPEED=24.5;carrySpeedActive=false;laggerModeEnabled=false;autoCarryEnabled=false;autoCarryPrevious=nil
    antiRagdollEnabled=false;infJumpEnabled=false;infJumpMode="HOLD"
    tpRagdollEnabled=false
    tpBatDist=3;tpBatSpamJump=false;aimbotVersion="Normal";aimbotMode="V2";aimbotSpeed=58;autoMedusaEnabled=true;_G.crashduelsAimbotSpeed=58;_G.crashduelsAimbotAutoSwing=true;_G.crashduelsAimbotAutoMedusa=true
    _G.crashduelsAimbotMode=aimbotVersion
    if setAimbotVersionVisual then pcall(setAimbotVersionVisual,aimbotVersion) end
    if setAimbotModeVisual then pcall(setAimbotModeVisual,aimbotMode) end
    if _G.crashduelsTPBatSetDist then pcall(_G.crashduelsTPBatSetDist,3) end
    if _G.crashduelsTPBatSetSpamJump then pcall(_G.crashduelsTPBatSetSpamJump,false) end
    medusaCounterEnabled=false;batCounterEnabled=false
    _G.crashduelsMedusaCounterEnabled=false;_G.crashduelsBatCounterEnabled=false
    autoLeftEnabled=false;autoRightEnabled=false;autoBatEnabled=false;autoPlayEnabled=false;autoSwingEnabled=true;autoMedusaEnabled=true;_G.crashduelsAimbotAutoSwing=true;_G.crashduelsAimbotAutoMedusa=true
    if antiLagEnabled then pcall(disableAntiLag) end
    autoTPEnabled=false;autoTPHeight=20;antiLagEnabled=false;stretchRezEnabled=false;displayMode="DEFAULT";stretchRezValue=0.70;shinyGraphicsEnabled=false;introSongName="2pac";_G._crashduelsIntroSongName="2pac"
    pcall(_shinyState.stop)
    pcall(disableStretchRez)
    if fovConn then pcall(function() fovConn:Disconnect() end);fovConn=nil end
    pcall(function() local cam=workspace.CurrentCamera;if cam then cam.FieldOfView=70 end end)
    if _G.crashduelsAimbotSpeedBox then _G.crashduelsAimbotSpeedBox.Text="58" end
    if setAutoMedusaVisual then pcall(setAutoMedusaVisual,true) end
    if setAutoSwingVisual then pcall(setAutoSwingVisual,true) end
    if setShinyGraphicsVisual then pcall(setShinyGraphicsVisual,false) end
    if setAntiLagVisual then pcall(setAntiLagVisual,false) end
    if setInfJumpModeVisual then pcall(setInfJumpModeVisual,"HOLD") end
    if setStretchRezVisual then pcall(setStretchRezVisual,false) end
    if _G.crashduelsIntroSongRefresh then pcall(_G.crashduelsIntroSongRefresh) end
    if _G.crashduelsFovRefresh then pcall(_G.crashduelsFovRefresh) end
    if _G.crashduelsStretchRefresh then pcall(_G.crashduelsStretchRefresh) end
    if _G.crashduelsApplyCamMode then pcall(_G.crashduelsApplyCamMode,"DEFAULT",true) end
    fpsBoostWanted=false
    if fpsBoostEnabled then pcall(disableFPSBoost) end
    if setFPSBoostVisual then pcall(setFPSBoostVisual,false) end
    dropMethod="Jump Drop"
    if setDropMethodVisual then pcall(setDropMethodVisual,"Jump") end
    mobileButtonsEnabled=true;mobileButtonsSize=64;statsBarSize=100
    circleButtonsEnabled=false;antiKickEnabled=false
    blurEnabled=false;headlessEnabled=false;korbloxEnabled=false;kickWarningEnabled=false;customToolsEnabled=false
    autoStealEnabled=false;autoStealRadius=62;ultraTPDownEnabled=false
    if _G.crashduelsAutoStealSetEnabled then pcall(_G.crashduelsAutoStealSetEnabled,false) end
    if _G.crashduelsAutoStealSetRadius then pcall(_G.crashduelsAutoStealSetRadius,62) end
    if setAutoStealVisual then pcall(setAutoStealVisual,false) end
    if autoStealRadiusBox then autoStealRadiusBox.Text="62" end
    _G.crashduelsTestEnabled=false;_G.crashduelsTests={test1=false,test2=false,test3=false,test4=false,test5=false};_G.crashduelsVisualTests={test4=false,test5=false};uiLocked=false;fovValue=80;fovIndex=1
    editButtonsEnabled=false
    uiScale=0.85
    if _G.crashduelsAnimations and _G.crashduelsAnimations.setByName then pcall(function() _G.crashduelsAnimations.setByName("Off",true) end) end
    if _G.crashduelsSkins and _G.crashduelsSkins.setByName then pcall(function() _G.crashduelsSkins.setByName("Off",true) end) end
    backgroundImage="rbxassetid://104921212808233"
    currentBgIndex=1
    introEnabled = true
    tpBatMode = "V1"
    tpBatActive = false
    KB.DropBrainrot={kb=Enum.KeyCode.F,gp=nil};KB.AutoLeft={kb=nil,gp=nil};KB.AutoRight={kb=nil,gp=nil}
    KB.AutoBat={kb=nil,gp=nil};KB.AutoPlay={kb=nil,gp=nil};KB.TPDown={kb=Enum.KeyCode.E,gp=nil};KB.TPBat={kb=nil,gp=nil}
    KB.GuiHide={kb=nil,gp=nil};KB.SpeedToggle={kb=nil,gp=nil};KB.LaggerToggle={kb=nil,gp=nil}
    if autoCarryConn then pcall(function() autoCarryConn:Disconnect() end); autoCarryConn=nil end
    if refreshSpeedModeLabel then refreshSpeedModeLabel() end
    if mobBtnRefs.carrySpeed then mobBtnRefs.carrySpeed(carrySpeedActive) end
    if mobBtnRefs.lagger then mobBtnRefs.lagger(laggerModeEnabled) end
    if mobBtnRefs.autoLeft then mobBtnRefs.autoLeft(false) end
    if mobBtnRefs.autoRight then mobBtnRefs.autoRight(false) end
    if mobBtnRefs.autoBat then mobBtnRefs.autoBat(false) end
    if mobBtnRefs.tpBat then mobBtnRefs.tpBat(false) end
    stopBatAimbot();stopAutoLeft();stopAutoRight();stopAutoPlay();stopAntiRagdoll();stopAutoTP();setTPBatMode("Off")
    pcall(function() if _G.crashduelsTPRagdollSetEnabled then _G.crashduelsTPRagdollSetEnabled(false) end end)
    pcall(function() if _G.crashduelsBlurSetEnabled then _G.crashduelsBlurSetEnabled(false) end end)
    pcall(function() if _G.crashduelsHeadlessSetEnabled then _G.crashduelsHeadlessSetEnabled(false) end end)
    pcall(function() if _G.crashduelsKorbloxSetEnabled then _G.crashduelsKorbloxSetEnabled(false) end end)
    pcall(function() if _G.crashduelsKickWarningSetEnabled then _G.crashduelsKickWarningSetEnabled(false) end end)
    pcall(function() if _G.crashduelsCustomToolsSetEnabled then _G.crashduelsCustomToolsSetEnabled(false) end end)
    if stretchRezEnabled then disableStretchRez() end;if antiLagEnabled then disableAntiLag() end
    pcall(function()
        if mainFrame then
            local sc=mainFrame:FindFirstChild("crashduelsUIScale")
            if sc then sc.Scale=uiScale end
            local bg=mainFrame:FindFirstChild("crashduelsBackground")
            if bg then bg.Image=backgroundImage end
        end
    end)
    pcall(function()
        local bgPanel=gui and gui:FindFirstChild("crashduelsBackgroundPanel")
        if bgPanel then
            bgPanel.Size=UDim2.fromOffset(190*1.17,math.min(255*1.17,420*1.17))
        end
    end)
    saveConfig()
end

setAntiRagVisual,setMedusaVisual,setAntiLagVisual = nil,nil,nil
setMobVisual,setCircleBtnsVisual = nil,nil
_G.setEditButtonsVisual = nil
normalBox,carryBox,laggerBox,autoTPHeightBox = nil,nil,nil,nil
mainFrame=nil
_persistentConns={}
function trackConn(conn) table.insert(_persistentConns,conn);return conn end
function clearPersistentConns() for _,c in ipairs(_persistentConns) do pcall(function() c:Disconnect() end) end;_persistentConns={} end

refreshSpeedModeLabel = function()
    if modeValLbl then
        if laggerModeEnabled and carrySpeedActive then modeValLbl.Text="Lagger Carry"
        elseif laggerModeEnabled then modeValLbl.Text="Lagger"
        elseif carrySpeedActive then modeValLbl.Text="Carry"
        else modeValLbl.Text="Normal" end
    end
    if laggerModePillRef and laggerModePillRef.pill and laggerModePillRef.dot then
        local pill=laggerModePillRef.pill;local dot=laggerModePillRef.dot;local on=laggerModeEnabled
        local BLUE2=Color3.fromRGB(166,64,22);local OFF=Color3.fromRGB(24,24,46);local WHITE=Color3.fromRGB(255,255,255);local GRAY=Color3.fromRGB(150,165,180)
        TweenService:Create(pill,TweenInfo.new(0.16,Enum.EasingStyle.Quad),{BackgroundColor3=on and BLUE2 or OFF}):Play()
        TweenService:Create(dot,TweenInfo.new(0.16,Enum.EasingStyle.Back),{Position=on and UDim2.new(1,-13,0.5,-5) or UDim2.new(0,3,0.5,-5),BackgroundColor3=on and WHITE or GRAY}):Play()
    end
    if carryModePillRef and carryModePillRef.pill and carryModePillRef.dot then
        local pill=carryModePillRef.pill;local dot=carryModePillRef.dot;local on=carrySpeedActive
        local BLUE2=Color3.fromRGB(166,64,22);local OFF=Color3.fromRGB(24,24,46);local WHITE=Color3.fromRGB(255,255,255);local GRAY=Color3.fromRGB(150,165,180)
        TweenService:Create(pill,TweenInfo.new(0.16,Enum.EasingStyle.Quad),{BackgroundColor3=on and BLUE2 or OFF}):Play()
        TweenService:Create(dot,TweenInfo.new(0.16,Enum.EasingStyle.Back),{Position=on and UDim2.new(1,-13,0.5,-5) or UDim2.new(0,3,0.5,-5),BackgroundColor3=on and WHITE or GRAY}):Play()
    end
end

_G.crashduelsResetAntiRagdoll = _G.crashduelsResetAntiRagdoll or (function()
    local ok, fn = pcall(function()
        return loadstring([==[
            return function(LP, char)
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                local root = char and char:FindFirstChild("HumanoidRootPart")
                if not hum or not root or hum.Health <= 0 then return end
                pcall(function()
                    hum:ChangeState(Enum.HumanoidStateType.GettingUp)
                    hum:ChangeState(Enum.HumanoidStateType.Running)
                    root.Velocity = Vector3.zero
                    root.RotVelocity = Vector3.zero
                    root.AssemblyLinearVelocity = Vector3.zero
                    root.AssemblyAngularVelocity = Vector3.zero
                    hum.PlatformStand = false
                    hum.Sit = false
                    hum.AutoRotate = true
                    hum.JumpPower = hum.JumpPower > 0 and hum.JumpPower or 50
                    hum.WalkSpeed = hum.WalkSpeed > 0 and hum.WalkSpeed or 16
                    for _, obj in ipairs(char:GetDescendants()) do
                        if obj:IsA("Motor6D") then
                            obj.Enabled = true
                        elseif obj:IsA("Constraint") or obj:IsA("BallSocketConstraint") or obj:IsA("HingeConstraint") then
                            obj.Enabled = true
                        elseif obj:IsA("BasePart") then
                            obj.CanCollide = true
                            obj.AssemblyLinearVelocity = Vector3.zero
                            obj.AssemblyAngularVelocity = Vector3.zero
                        end
                    end
                    if workspace.CurrentCamera then
                        workspace.CurrentCamera.CameraSubject = hum
                    end
                    local PM = LP.PlayerScripts and LP.PlayerScripts:FindFirstChild("PlayerModule")
                    if PM then
                        local CM = PM:FindFirstChild("ControlModule")
                        if CM then
                            local success, module = pcall(require, CM)
                            if success and module and module.Enable then module:Enable() end
                        end
                    end
                end)
            end
        ]==])
    end)
    if not ok or type(fn) ~= "function" then return nil end
    local ok2, reset = pcall(fn)
    if not ok2 or type(reset) ~= "function" then return nil end
    return reset
end)()

startAntiRagdoll = function()
    if Conns.antiRag then return end
    Conns.antiRag = RunService.Heartbeat:Connect(function()
        if not antiRagdollEnabled then return end
        local char = LP.Character
        if not char then return end
        local hum = char:FindFirstChildOfClass("Humanoid")
        if not hum then return end
        local state = hum:GetState()
        if state == Enum.HumanoidStateType.Physics or
           state == Enum.HumanoidStateType.Ragdoll or
           state == Enum.HumanoidStateType.FallingDown or
           state == Enum.HumanoidStateType.Dead or
           hum.PlatformStand == true or
           hum.Sit == true then
            if state ~= Enum.HumanoidStateType.Dead and _G.crashduelsResetAntiRagdoll then
                _G.crashduelsResetAntiRagdoll(LP, char)
            end
        end
    end)
end

stopAntiRagdoll = function()
    if Conns.antiRag then
        Conns.antiRag:Disconnect()
        Conns.antiRag = nil
    end
end

_G.crashduelsAntiRagdollCharacterConn = _G.crashduelsAntiRagdollCharacterConn or LP.CharacterAdded:Connect(function(char)
    task.wait(0.5)
    if antiRagdollEnabled then startAntiRagdoll() end
end)

function destroyMobileButtons()
    if mobGuiRef then pcall(function() mobGuiRef:Destroy() end);mobGuiRef=nil end
    for _,n in ipairs({"crashduelsMobileButtons"}) do
        local old=game:GetService("CoreGui"):FindFirstChild(n);if old then old:Destroy() end
        local pgui=LP:FindFirstChild("PlayerGui");if pgui then local o=pgui:FindFirstChild(n);if o then o:Destroy() end end
    end
    mobBtnRefs={}
end

function buildMobileButtons()
    if not mobileButtonsEnabled then
        destroyMobileButtons()
        return
    end
    destroyMobileButtons()
    local savedPositions=loadBtnPositions()

    local BTN_SIZE = math.clamp(math.floor((tonumber(mobileButtonsSize) or 64) + 0.5), 40, 100)
    local BTN_GAP = 9
    local CORNER_R=circleButtonsEnabled and BTN_SIZE or math.max(6,math.floor(BTN_SIZE*0.15))
    local fontSize=math.max(12,math.floor(BTN_SIZE*0.2))

    local buttons={
        {key="drop",       label="DROP\nBR",      toggle=false, exclusive=false},
        {key="autoLeft",   label="AUTO\nLEFT",    toggle=true,  exclusive=true},
        {key="autoBat",    label="BAT\nAIMBOT",   toggle=true,  exclusive=true},
        {key="autoRight",  label="AUTO\nRIGHT",   toggle=true,  exclusive=true},
        {key="tpDown",     label="TP\nDOWN",      toggle=false, exclusive=false},
        {key="carrySpeed", label="CARRY\nSPD",    toggle=true,  exclusive=false},
        {key="lagger",     label="LAGGER\nMODE",  toggle=true,  exclusive=false},
        {key="tpBat",      label="TP\nBAT",       toggle=true,  exclusive=false},
        {key="autoPlay",   label="AUTO\nPLAY",    toggle=true,  exclusive=false},
    }

    local COLS=2
    local totalW=(COLS*(BTN_SIZE+BTN_GAP))-BTN_GAP
    local totalH=(math.ceil(#buttons/COLS)*(BTN_SIZE+BTN_GAP))-BTN_GAP

    local PAD=8

    local vp=workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(800,600)
    local savedPanel=savedPositions["_panel"]
    local defPanelX=vp.X-totalW-PAD*2-14
    local defPanelY=math.max(8,vp.Y/2-(totalH+PAD*2)/2)
    local panelXO=savedPanel and savedPanel.xo or defPanelX
    local panelYO=savedPanel and savedPanel.yo or defPanelY

    local mobGui=Instance.new("ScreenGui")
    mobGui.Name="crashduelsMobileButtons"
    mobGui.ResetOnSpawn=false
    mobGui.DisplayOrder=15
    mobGui.IgnoreGuiInset=true
    mobGui.Enabled = true
    pcall(function() if syn and syn.protect_gui then syn.protect_gui(mobGui) end end)
    if not pcall(function() mobGui.Parent=game:GetService("CoreGui") end) then
        mobGui.Parent=LP:WaitForChild("PlayerGui")
    end
    mobGuiRef=mobGui

    local BLUE_ON      = Color3.fromRGB(255, 119, 42)
    local BTN_BG_OFF   = Color3.fromRGB(54, 30, 19)
    local BORDER_OFF   = Color3.fromRGB(190, 83, 35)
    local BORDER_ON    = Color3.fromRGB(255, 119, 42)
    local TEXT_OFF     = Color3.fromRGB(255, 177, 121)
    local TEXT_ON      = Color3.fromRGB(255,255,255)
    local STROKE_W     = math.max(2,math.floor(BTN_SIZE*0.05))

    for i,def in ipairs(buttons) do
        local col=(i-1)%COLS
        local rowN=math.floor((i-1)/COLS)
        local localX=PAD+col*(BTN_SIZE+BTN_GAP)
        local localY=PAD+rowN*(BTN_SIZE+BTN_GAP)

        local initXO,initYO
        local sp=savedPositions[def.key]
        initXO=sp and tonumber(sp.xo) or (panelXO+localX)
        initYO=sp and tonumber(sp.yo) or (panelYO+localY)


        local frame=Instance.new("Frame",mobGui)
        frame.Name="crashduelsMobBtn_"..def.key
        frame.Size=UDim2.new(0,BTN_SIZE,0,BTN_SIZE)
        frame.Position=UDim2.new(0,initXO,0,initYO)
        frame.BackgroundColor3=Color3.fromRGB(20, 12, 8)
        frame.BackgroundTransparency=0.5
        frame.BorderSizePixel=0

        local mobBg=Instance.new("ImageLabel",frame)
        mobBg.Name="crashduelsMobileButtonBackground"
        mobBg.Size=UDim2.new(1,0,1,0)
        mobBg.Position=UDim2.new(0,0,0,0)
        mobBg.BackgroundTransparency=1
        mobBg.Image="rbxassetid://139643547201710"
        mobBg.ImageTransparency=0.6
        mobBg.ImageColor3=Color3.fromRGB(255, 255, 255)
        mobBg.ScaleType=Enum.ScaleType.Stretch
        mobBg.ZIndex=103
        local mobBgCorner=Instance.new("UICorner",mobBg)
        mobBgCorner.CornerRadius=circleButtonsEnabled and UDim.new(1,0) or UDim.new(0,CORNER_R)
        frame.Active=true
        frame.ZIndex=102
        frame:SetAttribute("BtnKey",def.key)

        local shadow = Instance.new("ImageLabel", frame)
        shadow.Size = UDim2.new(1, 6, 1, 6)
        shadow.Position = UDim2.new(0, -3, 0, -3)
        shadow.BackgroundTransparency = 1
        shadow.Image = "rbxassetid://1316044817"
        shadow.ImageTransparency = 0.5
        shadow.ImageColor3 = Color3.fromRGB(255, 119, 42)
        shadow.ZIndex = 102
        shadow.ScaleType = Enum.ScaleType.Fit

        local uic=Instance.new("UICorner",frame)
        uic.CornerRadius=circleButtonsEnabled and UDim.new(1,0) or UDim.new(0,CORNER_R)

        local fstroke=Instance.new("UIStroke",frame)
        fstroke.Color=BORDER_OFF
        fstroke.Thickness=STROKE_W
        fstroke.Transparency=0

        local btn=Instance.new("TextButton",frame)
        btn.Size=UDim2.new(1,0,1,0)
        btn.BackgroundTransparency=1
        btn.Text=def.label
        btn.TextColor3=TEXT_OFF
        btn.TextTransparency=0
        btn.Font=Enum.Font.GothamBlack
        btn.TextSize=fontSize
        btn.LineHeight=1.1
        btn.TextWrapped=true
        btn.AutoButtonColor=false
        btn.ZIndex=105
        btn.TextStrokeTransparency=1

        local isOn=false

        local function setOn(v)
            isOn=v
            if v then
                frame:SetAttribute("BtnIsOn",true)
                TweenService:Create(frame,TweenInfo.new(0.12,Enum.EasingStyle.Quad),{BackgroundColor3=BLUE_ON}):Play()
                TweenService:Create(fstroke,TweenInfo.new(0.12),{Color=BORDER_ON,Thickness=STROKE_W+1}):Play()
                TweenService:Create(btn,TweenInfo.new(0.12),{TextColor3=TEXT_ON}):Play()
            else
                frame:SetAttribute("BtnIsOn",false)
                TweenService:Create(frame,TweenInfo.new(0.12,Enum.EasingStyle.Quad),{BackgroundColor3=BTN_BG_OFF}):Play()
                TweenService:Create(fstroke,TweenInfo.new(0.12),{Color=BORDER_OFF,Thickness=STROKE_W}):Play()
                TweenService:Create(btn,TweenInfo.new(0.12),{TextColor3=TEXT_OFF}):Play()
            end
        end

        mobBtnRefs[def.key]=setOn

        local function flash()
            TweenService:Create(frame,TweenInfo.new(0.06),{BackgroundColor3=Color3.fromRGB(255, 145, 75)}):Play()
            task.delay(0.18,function()
                TweenService:Create(frame,TweenInfo.new(0.1),{BackgroundColor3=BTN_BG_OFF}):Play()
            end)
        end

        local dragStart2,dragStartPos2,dragMoved,dragDown=nil,nil,false,false
        if editButtonsEnabled then
            btn.InputBegan:Connect(function(input)
                if uiLocked or mobileButtonsLocked then return end
                if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
                    dragMoved=false
                    dragDown=true
                    dragStart2=input.Position
                    dragStartPos2=frame.Position
                    input.Changed:Connect(function()
                        if input.UserInputState==Enum.UserInputState.End then
                            dragDown=false
                            if dragMoved then pcall(saveBtnPositions) end
                        end
                    end)
                end
            end)
            btn.InputChanged:Connect(function(input)
                if dragDown and not uiLocked and not mobileButtonsLocked and (input.UserInputType==Enum.UserInputType.MouseMovement or input.UserInputType==Enum.UserInputType.Touch) then
                    local delta=input.Position-dragStart2
                    if delta.Magnitude>4 then dragMoved=true end
                    if dragMoved then
                        frame.Position=UDim2.new(dragStartPos2.X.Scale,dragStartPos2.X.Offset+delta.X,dragStartPos2.Y.Scale,dragStartPos2.Y.Offset+delta.Y)
                    end
                end
            end)
        end

        btn.Activated:Connect(function()
            if dragMoved then return end

            if def.key=="tpDown" then
                runTPFloor()
                if mobBtnRefs.tpDown then
                    mobBtnRefs.tpDown(true)
                    mobBtnRefs.tpDown(false)
                end
                return
            end
            if def.key=="drop" then runDrop(true);flash();return end
            if def.key=="tpBat" then
                toggleTPBat()
                setOn(tpBatActive)
                return
            end

            if def.key=="autoPlay" then
                toggleAutoPlay()
                setOn(autoPlayEnabled)
                if saveConfig then saveConfig() end
                return
            end

            if def.exclusive then
                if autoPlayEnabled then stopAutoPlay() end
                local alreadyOn=(def.key=="autoLeft" and autoLeftEnabled) or (def.key=="autoRight" and autoRightEnabled) or (def.key=="autoBat" and autoBatEnabled)
                if alreadyOn then
                    if def.key=="autoLeft" then autoLeftEnabled=false;stopAutoLeft();if autoLeftSetVisual then autoLeftSetVisual(false) end;setOn(false)
                    elseif def.key=="autoRight" then autoRightEnabled=false;stopAutoRight();if autoRightSetVisual then autoRightSetVisual(false) end;setOn(false)
                    elseif def.key=="autoBat" then stopBatAimbot();if autoBatSetVisual then autoBatSetVisual(false) end;setOn(false) end
                    return
                end
                if autoLeftEnabled and def.key~="autoLeft" then autoLeftEnabled=false;stopAutoLeft();if autoLeftSetVisual then autoLeftSetVisual(false) end;if mobBtnRefs.autoLeft then mobBtnRefs.autoLeft(false) end end
                if autoRightEnabled and def.key~="autoRight" then autoRightEnabled=false;stopAutoRight();if autoRightSetVisual then autoRightSetVisual(false) end;if mobBtnRefs.autoRight then mobBtnRefs.autoRight(false) end end
                if autoBatEnabled and def.key~="autoBat" then stopBatAimbot();if autoBatSetVisual then autoBatSetVisual(false) end;if mobBtnRefs.autoBat then mobBtnRefs.autoBat(false) end end
                if def.key=="autoLeft" then autoLeftEnabled=true;startAutoLeft();if autoLeftSetVisual then autoLeftSetVisual(true) end;setOn(true)
                elseif def.key=="autoRight" then autoRightEnabled=true;startAutoRight();if autoRightSetVisual then autoRightSetVisual(true) end;setOn(true)
                elseif def.key=="autoBat" then queueAutoBatStart();if autoBatSetVisual then autoBatSetVisual(true) end;setOn(true) end
                return
            end

            if def.key=="carrySpeed" then
                toggleCarryMode()
                setOn(carrySpeedActive)
                if mobBtnRefs.lagger then
                    mobBtnRefs.lagger(laggerModeEnabled)
                end
                saveConfig()
                return
            end

            if def.key=="lagger" then
                toggleLaggerMode()
                setOn(laggerModeEnabled)
                if mobBtnRefs.carrySpeed then
                    mobBtnRefs.carrySpeed(carrySpeedActive)
                end
                saveConfig()
                return
            end
        end)
    end

    if mobBtnRefs.autoLeft then mobBtnRefs.autoLeft(autoLeftEnabled) end
    if mobBtnRefs.autoRight then mobBtnRefs.autoRight(autoRightEnabled) end
    if mobBtnRefs.autoBat then mobBtnRefs.autoBat(autoBatEnabled) end
    if mobBtnRefs.autoPlay then mobBtnRefs.autoPlay(autoPlayEnabled) end
    if mobBtnRefs.carrySpeed then mobBtnRefs.carrySpeed(carrySpeedActive) end
    if mobBtnRefs.lagger then mobBtnRefs.lagger(laggerModeEnabled) end
    if mobBtnRefs.tpBat then mobBtnRefs.tpBat(tpBatActive) end
end

loadstring([==[
HS = game:GetService("HttpService")
_G.crashduelsSavedCfg = nil
if isfile and isfile("Crash Duels_duelspc.jsom") then
    local ok, data = pcall(function()
        return HS:JSONDecode(readfile("Crash Duels_duelspc.jsom"))
    end)
    if ok and data then _G.crashduelsSavedCfg = data end
end
]==])()

_G._crashduelsMobileButtonsApplyTheme = function(accent, dark, light)
    accent = accent or Color3.fromRGB(255, 119, 42)
    dark = dark or Color3.fromRGB(8,24,65)
    light = light or accent:Lerp(Color3.fromRGB(255,255,255),0.30)
    _G._crashduelsCurrentTheme = {accent=accent,dark=dark,light=light}
    if not mobGuiRef then return end
    -- Mobile Buttons: theme only the button text; keep the button backgrounds/strokes unchanged.
    for _,obj in ipairs(mobGuiRef:GetDescendants()) do
        pcall(function()
            if obj:IsA("TextButton") then
                obj.TextColor3 = light
            end
        end)
    end
end


pcall(function()
    local th = _G._crashduelsCurrentTheme
    if th and _G._crashduelsMobileButtonsApplyTheme then
        _G._crashduelsMobileButtonsApplyTheme(th.accent, th.dark, th.light)
    end
end)

function loadConfigState()
    local cfg=_G.crashduelsSavedCfg
    if not cfg then return end

    if normalBox then normalBox.Text=tostring(NS) end
    if carryBox then carryBox.Text=tostring(CS) end
    if laggerBox then laggerBox.Text=tostring(LAGGER_SPEED) end
    if autoTPHeightBox then autoTPHeightBox.Text=tostring(autoTPHeight) end
    if autoStealRadiusBox then autoStealRadiusBox.Text=tostring(autoStealRadius) end

    task.spawn(function()
        task.wait(0.15)

        if fpsBoostWanted then
            pcall(enableFPSBoost)
            if setFPSBoostVisual then pcall(setFPSBoostVisual,true) end
        else
            if setFPSBoostVisual then pcall(setFPSBoostVisual,false) end
        end
        if tpRagdollEnabled and _G.crashduelsTPRagdollSetEnabled then pcall(_G.crashduelsTPRagdollSetEnabled,true) end
        if blurEnabled and _G.crashduelsBlurSetEnabled then pcall(_G.crashduelsBlurSetEnabled,true) end
        if headlessEnabled and _G.crashduelsHeadlessSetEnabled then pcall(_G.crashduelsHeadlessSetEnabled,true) end
        if korbloxEnabled and _G.crashduelsKorbloxSetEnabled then pcall(_G.crashduelsKorbloxSetEnabled,true) end
        if kickWarningEnabled and _G.crashduelsKickWarningSetEnabled then pcall(_G.crashduelsKickWarningSetEnabled,true) end
        if _G.crashduelsAutoStealSetRadius then pcall(_G.crashduelsAutoStealSetRadius,autoStealRadius) end
        if autoStealRadiusBox then autoStealRadiusBox.Text=tostring(autoStealRadius) end
        if _G.crashduelsAutoStealSetEnabled then pcall(_G.crashduelsAutoStealSetEnabled,autoStealEnabled) end
        if setAutoStealVisual then pcall(setAutoStealVisual,autoStealEnabled) end
        if setDropMethodVisual then setDropMethodVisual(dropMethod) end

        if antiRagdollEnabled then
            if setAntiRagVisual then setAntiRagVisual(true) end
            if startAntiRagdoll then
                pcall(startAntiRagdoll)
            end
        end
        _G.crashduelsBatCounterEnabled=batCounterEnabled
        _G.crashduelsMedusaCounterEnabled=medusaCounterEnabled
        if batCounterEnabled and setBatCounterVisual then setBatCounterVisual(true) end
        if medusaCounterEnabled and setMedusaVisual then setMedusaVisual(true) end
        if autoTPEnabled then
            if setAutoTPVisual then pcall(setAutoTPVisual,true) end
            pcall(startAutoTP)
        end
        if setUltraTPDownVisual then pcall(setUltraTPDownVisual,ultraTPDownEnabled) end
        if infJumpEnabled and setInfJumpVisual then setInfJumpVisual(true) end
        if setInfJumpModeVisual then setInfJumpModeVisual(infJumpMode) end
        if setTpBatModeVisual then setTpBatModeVisual(tpBatMode) end
        if setAimbotVersionVisual then setAimbotVersionVisual(aimbotVersion) end
        if setAimbotModeVisual then setAimbotModeVisual(aimbotMode) end
        if tpBatActive then
            setTPBatMode(tpBatMode)
        else
            if _G.crashduelsTPBatSetMode then pcall(_G.crashduelsTPBatSetMode, "Off") end
            if mobBtnRefs and mobBtnRefs.tpBat then pcall(mobBtnRefs.tpBat, false) end
        end
        if antiLagEnabled and setAntiLagVisual then setAntiLagVisual(true) end
        if stretchRezEnabled and setStretchRezVisual then setStretchRezVisual(true) end
        if editButtonsEnabled and _G.setEditButtonsVisual then _G.setEditButtonsVisual(true) end
        if mobileButtonsEnabled and setMobVisual then setMobVisual(true) end

        if antiKickEnabled then
            if antiKickSetVisual then antiKickSetVisual(true) end
            if enableAntiKick then pcall(enableAntiKick) end
        else
            if antiKickSetVisual then antiKickSetVisual(false) end
        end

        if _G.crashduelsTests.test1 then applyIntegratedTest("test1",true) end
        if _G.crashduelsTests.test2 then applyIntegratedTest("test2",true) end
        if _G.crashduelsTests.test3 then applyIntegratedTest("test3",true) end

        if _G.crashduelsVisualTests.test4 and _G.crashduelsPlayerESP and _G.crashduelsPlayerESP.start then
            pcall(function() _G.crashduelsPlayerESP.start() end)
        end
        if autoLeftEnabled then startAutoLeft() end
        if autoRightEnabled then startAutoRight() end
        if autoBatEnabled then queueAutoBatStart() end

        if fovValue then applyFOV() end
        refreshSpeedModeLabel()
    end)
end

function buildGui()
    clearPersistentConns()

    -- CRASH DUELS: fixed orange / dark graphite identity.
    local BG_PRIMARY    = Color3.fromRGB(17, 13, 11)
    local BG_SECONDARY  = Color3.fromRGB(25, 18, 14)
    local BG_ROW        = Color3.fromRGB(34, 24, 18)
    local BORDER_COLOR  = Color3.fromRGB(255, 119, 42)
    local WHITE         = Color3.fromRGB(255, 247, 240)
    local GRAY          = Color3.fromRGB(190, 171, 157)
    local INPUT_BG      = Color3.fromRGB(12, 10, 9)
    local ACCENT_BLUE   = Color3.fromRGB(255, 119, 42)
    local ACCENT_DARK   = Color3.fromRGB(166, 64, 22)
    local ACCENT_LIGHT  = Color3.fromRGB(255, 174, 112)
    local OFF_COLOR     = Color3.fromRGB(27, 19, 15)
    local TAB_ACTIVE    = Color3.fromRGB(255, 119, 42)
    local TAB_INACT     = Color3.fromRGB(181, 161, 145)
    local SECT_LBL      = Color3.fromRGB(255, 145, 75)

    local THEME_LIST = {
        {name="CRASH ORANGE",accent=Color3.fromRGB(255,119,42),dark=Color3.fromRGB(166,64,22)},
    }
    themeIndex=1
    local selectedTheme=THEME_LIST[1]
    ACCENT_BLUE=selectedTheme.accent
    ACCENT_DARK=selectedTheme.dark
    ACCENT_LIGHT=selectedTheme.accent:Lerp(Color3.fromRGB(255,255,255),0.32)
    BORDER_COLOR=selectedTheme.accent
    TAB_ACTIVE=selectedTheme.accent
    SECT_LBL=selectedTheme.accent

    for _,n in ipairs({"crashduelsUI"}) do
        local old=game:GetService("CoreGui"):FindFirstChild(n);if old then old:Destroy() end
        local pg=LP:FindFirstChild("PlayerGui");if pg then local o=pg:FindFirstChild(n);if o then o:Destroy() end end
    end

    local gui=Instance.new("ScreenGui")
    gui.Name="CrashDuelsUI"
    gui.ResetOnSpawn=false
    gui.DisplayOrder=10
    gui.IgnoreGuiInset=true
    pcall(function() if syn and syn.protect_gui then syn.protect_gui(gui) end end)

    local function applycrashduelsFont(root)
        local usePixel=(fontMode=="PIXEL")
        local pixelFont=nil
        if usePixel then
            pcall(function() pixelFont=Font.new(Font.fromEnum(Enum.Font.Arcade).Family,Enum.FontWeight.Bold,Enum.FontStyle.Normal) end)
        end
        local function apply(obj)
            if not (obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox")) then return end
            pcall(function()
                if obj:GetAttribute("crashduelsOriginalFont") == nil then obj:SetAttribute("crashduelsOriginalFont",obj.Font.Name) end
                if obj:GetAttribute("crashduelsOriginalFontFace") == nil then obj:SetAttribute("crashduelsOriginalFontFace",obj.FontFace.Family) end
                if usePixel and pixelFont then
                    obj.FontFace=pixelFont
                else
                    local original=obj:GetAttribute("crashduelsOriginalFont")
                    local enumFont=Enum.Font[original]
                    if enumFont then obj.Font=enumFont end
                end
            end)
        end
        if root then
            apply(root)
            for _,d in ipairs(root:GetDescendants()) do apply(d) end
        end
    end

    if not pcall(function() gui.Parent=game:GetService("CoreGui") end) then
        gui.Parent=LP:WaitForChild("PlayerGui")
    end

    local W, H = 420, 470
    local finalScale = 1.08
    mainFrame=Instance.new("Frame",gui)
    mainFrame.Name="crashduelsMain"
    mainFrame.Size=UDim2.new(0, W * finalScale, 0, H * finalScale)
    mainFrame.Position=UDim2.new(0, 10, 0.01, 0)
    mainFrame.BackgroundColor3=BG_PRIMARY
    mainFrame.BackgroundTransparency=1
    mainFrame.BorderSizePixel=0
    mainFrame.ClipsDescendants=true
    mainFrame.ZIndex=5

    local mainUIScale = Instance.new("UIScale")
    mainUIScale.Name = "crashduelsUIScale"
    mainUIScale.Scale = uiScale
    mainUIScale.Parent = mainFrame
    mainFrame:SetAttribute("UIScaleController", true)

    Instance.new("UICorner",mainFrame).CornerRadius=UDim.new(0,13)

    if backgroundImage and backgroundImage ~= "" then
        local bgImg = Instance.new("ImageLabel", mainFrame)
        bgImg.Name = "crashduelsBackground"
        bgImg.Size = UDim2.new(1, 0, 1, 0)
        bgImg.Position = UDim2.new(0, 0, 0, 0)
        bgImg.Image = backgroundImage
        bgImg.BackgroundTransparency = 1
        bgImg.ImageTransparency = 0
        bgImg.ZIndex = 0
        bgImg.ScaleType = Enum.ScaleType.Stretch
        Instance.new("UICorner", bgImg).CornerRadius = UDim.new(0, 13)

        mainFrame.BackgroundTransparency = 1.0
    end

    local blur = Instance.new("BlurEffect",mainFrame)
    blur.Size = 8
    blur.Enabled = true

    local mfStroke=Instance.new("UIStroke",mainFrame)
    mfStroke.Color=ACCENT_BLUE
    mfStroke.Thickness=1.5
    mfStroke.Transparency=0.08

    task.spawn(function()
        pcall(function()
            local glow = Instance.new("UIStroke")
            glow.Name = "crashduelsBlueGlow"
            glow.Color = ACCENT_LIGHT
            glow.Thickness = 5
            glow.Transparency = 0.72
            glow.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
            glow.Parent = mainFrame

            local glowTween = TweenService:Create(
                glow,
                TweenInfo.new(1.35, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
                {Transparency = 0.48, Thickness = 7}
            )
            glowTween:Play()

            local shine = Instance.new("Frame")
            shine.Name = "crashduelsBlueShine"
            shine.Size = UDim2.new(0, 85, 0, 2)
            shine.Position = UDim2.new(0, -90, 0, 1)
            shine.BackgroundColor3 = ACCENT_LIGHT
            shine.BackgroundTransparency = 0.12
            shine.BorderSizePixel = 0
            shine.ZIndex = 20
            shine.Parent = mainFrame
            Instance.new("UICorner", shine).CornerRadius = UDim.new(1, 0)

            local shineGrad = Instance.new("UIGradient", shine)
            shineGrad.Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 1),
                NumberSequenceKeypoint.new(0.5, 0),
                NumberSequenceKeypoint.new(1, 1)
            })

            task.spawn(function()
                while shine.Parent and mainFrame.Parent do
                    shine.Position = UDim2.new(0, -90, 0, 1)
                    local tw = TweenService:Create(
                        shine,
                        TweenInfo.new(2.4, Enum.EasingStyle.Linear),
                        {Position = UDim2.new(1, 10, 0, 1)}
                    )
                    tw:Play()
                    tw.Completed:Wait()
                    task.wait(1.1)
                end
            end)

            local particleLayer = Instance.new("Frame")
            particleLayer.Name = "crashduelsBlueParticles"
            particleLayer.Size = UDim2.new(1, 0, 1, 0)
            particleLayer.BackgroundTransparency = 1
            particleLayer.BorderSizePixel = 0
            particleLayer.ClipsDescendants = true
            particleLayer.ZIndex = 3
            particleLayer.Parent = mainFrame

            task.spawn(function()
                local rng = Random.new()
                while particleLayer.Parent and mainFrame.Parent do
                    for _ = 1, 5 do
                        if not (particleLayer.Parent and mainFrame.Parent) then break end
                        local dot = Instance.new("Frame")
                    local size = rng:NextInteger(2, 4)
                    dot.Size = UDim2.new(0, size, 0, size)
                    dot.Position = UDim2.new(rng:NextNumber(0.03, 0.97), 0, rng:NextNumber(0.2, 0.96), 0)
                    dot.BackgroundColor3 = (rng:NextNumber() > 0.5) and ACCENT_LIGHT or ACCENT_BLUE
                    dot.BackgroundTransparency = 0.12
                    dot.BorderSizePixel = 0
                    dot.ZIndex = 3
                    dot.Parent = particleLayer
                    Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)

                    local endY = math.clamp(dot.Position.Y.Scale - rng:NextNumber(0.08, 0.18), 0.05, 0.95)
                    local tw = TweenService:Create(
                        dot,
                        TweenInfo.new(rng:NextNumber(1.5, 2.8), Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
                        {
                            Position = UDim2.new(dot.Position.X.Scale, 0, endY, 0),
                            BackgroundTransparency = 1
                        }
                    )
                    tw:Play()
                    tw.Completed:Connect(function()
                        if dot then dot:Destroy() end
                    end)
                                        end
                    task.wait(0.16)
                end
            end)
        end)
    end)

    local bgGrad=Instance.new("Frame",mainFrame)
    bgGrad.Name = "crashduelsBgGrad"
    bgGrad.Size=UDim2.new(1,0,1,0)
    bgGrad.BackgroundColor3=BG_SECONDARY
    bgGrad.BackgroundTransparency=1
    bgGrad.BorderSizePixel=0
    bgGrad.ZIndex=1
    local grad=Instance.new("UIGradient",bgGrad)
    grad.Color=ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(45, 23, 13)),
        ColorSequenceKeypoint.new(0.5, Color3.fromRGB(16, 12, 10)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(45, 23, 13))
    })
    grad.Rotation = 30

    local function dragHandle(handle)
        local dn,ds,sp,di=false
        handle.InputBegan:Connect(function(i)
            if uiLocked then return end
            if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then
                dn=true;ds=i.Position;sp=mainFrame.Position
                i.Changed:Connect(function() if i.UserInputState==Enum.UserInputState.End then dn=false end end)
            end
        end)
        handle.InputChanged:Connect(function(i) if i.UserInputType==Enum.UserInputType.MouseMovement or i.UserInputType==Enum.UserInputType.Touch then di=i end end)
        trackConn(UIS.InputChanged:Connect(function(i)
            if i==di and dn and not uiLocked then
                mainFrame.Position=UDim2.new(sp.X.Scale,sp.X.Offset+(i.Position.X-ds.X),sp.Y.Scale,sp.Y.Offset+(i.Position.Y-ds.Y))
            end
        end))
    end

    local headerH = 78 * finalScale
    local header=Instance.new("Frame",mainFrame)
    header.Name = "crashduelsHeader"
    header.Size=UDim2.new(1,0,0,headerH)
    header.BackgroundColor3=Color3.fromRGB(28, 17, 12)
    header.BackgroundTransparency=0.1
    header.BorderSizePixel=0
    header.ZIndex=6
    Instance.new("UICorner",header).CornerRadius=UDim.new(0,13)
    header.BackgroundTransparency = 0.8

    local glowLine=Instance.new("Frame",header)
    glowLine.Size=UDim2.new(1,0,0,2)
    glowLine.Position=UDim2.new(0,0,1,-2)
    glowLine.BackgroundColor3=ACCENT_BLUE
    glowLine.BackgroundTransparency=0.08
    glowLine.BorderSizePixel=0
    glowLine.ZIndex=7

    dragHandle(header)

    local titleImage=Instance.new("ImageLabel",header)
    titleImage.Name="CrashDuelsLogo"
    titleImage.Size=UDim2.new(0,400 * finalScale,0,76 * finalScale)
    titleImage.Position=UDim2.new(0.5,-200 * finalScale,0.5,-38 * finalScale)
    titleImage.BackgroundTransparency=1
    titleImage.Image="rbxassetid://116482023824802"
    titleImage.ScaleType=Enum.ScaleType.Fit
    titleImage.ZIndex=8

    local discordSub=Instance.new("TextLabel",header)
    discordSub.Size=UDim2.new(1,0,0,14)
    discordSub.Position=UDim2.new(0,0,1,-16)
    discordSub.BackgroundTransparency=1
    discordSub.Text=""
    discordSub.TextColor3=Color3.fromRGB(255, 159, 96)
    discordSub.Font=Enum.Font.GothamBold
    discordSub.TextSize=math.max(8, 10 * finalScale)
    discordSub.TextXAlignment=Enum.TextXAlignment.Center
    discordSub.ZIndex=8
    discordSub.TextTransparency=0.3

    local miniBtn=Instance.new("Frame",gui)
    miniBtn.Size=UDim2.new(0,190 * finalScale,0,42 * finalScale)
    miniBtn.Position=UDim2.new(0,10,0,10)
    miniBtn.BackgroundColor3=Color3.fromRGB(27, 17, 12)
    miniBtn.BackgroundTransparency=0.1
    miniBtn.BorderSizePixel=0
    miniBtn.ZIndex=20
    miniBtn.Visible=false
    Instance.new("UICorner",miniBtn).CornerRadius=UDim.new(0,9)

    local miniStroke = Instance.new("UIStroke", miniBtn)
    miniStroke.Name = "crashduelsMiniBlueBorder"
    miniStroke.Color = ACCENT_BLUE
    miniStroke.Thickness = math.max(1, 1.6 * finalScale)
    miniStroke.Transparency = 0.08
    miniStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border

    local miniGlow = Instance.new("UIStroke", miniBtn)
    miniGlow.Name = "crashduelsMiniBlueGlow"
    miniGlow.Color = Color3.fromRGB(255, 119, 42)
    miniGlow.Thickness = math.max(2, 3.2 * finalScale)
    miniGlow.Transparency = 0.72
    miniGlow.ApplyStrokeMode = Enum.ApplyStrokeMode.Border

    task.spawn(function()
        local t = 0
        while miniBtn and miniBtn.Parent do
            local dt = RunService.RenderStepped:Wait()
            if miniBtn.Visible then
                t += dt
                local pulse = (math.sin(t * 3.2) + 1) * 0.5
                miniStroke.Transparency = 0.03 + pulse * 0.16
                miniGlow.Transparency = 0.58 + pulse * 0.18
                miniGlow.Thickness = math.max(2, (2.8 + pulse * 1.2) * finalScale)
            else
                miniStroke.Transparency = 0.08
                miniGlow.Transparency = 0.72
            end
        end
    end)

    local miniTitle=Instance.new("TextLabel",miniBtn)
    miniTitle.Size=UDim2.new(1,-62 * finalScale,1,0)
    miniTitle.Position=UDim2.new(0,10 * finalScale,0,0)
    miniTitle.BackgroundTransparency=1
    miniTitle.Text="Crash Duels"
    miniTitle.TextColor3=ACCENT_BLUE
    miniTitle.Font=Enum.Font.GothamBlack
    miniTitle.TextSize=math.max(18, 25 * finalScale)
    miniTitle.TextXAlignment=Enum.TextXAlignment.Left
    miniTitle.ZIndex=21

    local openBtn=Instance.new("TextButton",miniBtn)
    openBtn.Size=UDim2.new(0,48 * finalScale,0,28 * finalScale)
    openBtn.Position=UDim2.new(1,-54 * finalScale,0.5,-14 * finalScale)
    openBtn.BackgroundColor3=Color3.fromRGB(166,64,22)
    openBtn.BackgroundTransparency=0.15
    openBtn.BorderSizePixel=0
    openBtn.Text="OPEN"
    openBtn.TextColor3=WHITE
    openBtn.Font=Enum.Font.GothamBlack
    openBtn.TextSize=math.max(8, 10 * finalScale)
    openBtn.ZIndex=22
    Instance.new("UICorner",openBtn).CornerRadius=UDim.new(0,6)

    local minBtn = Instance.new("TextButton",header)
    minBtn.Size=UDim2.new(0,26 * finalScale,0,26 * finalScale)
    minBtn.Position=UDim2.new(1,-32 * finalScale,0.5,-13 * finalScale)
    minBtn.BackgroundColor3=Color3.fromRGB(100, 40, 12)
    minBtn.BackgroundTransparency=0.2
    minBtn.BorderSizePixel=0
    minBtn.Text="-"
    minBtn.TextColor3=WHITE
    minBtn.Font=Enum.Font.GothamBlack
    minBtn.TextSize=math.max(10, 15 * finalScale)
    minBtn.ZIndex=10
    Instance.new("UICorner",minBtn).CornerRadius=UDim.new(0,5)

    local uiNormalPos = mainFrame.Position
    local uiNormalSize = mainFrame.Size
    local uiBaseBgTransparency = (backgroundImage and backgroundImage ~= "") and 1 or 0.08
    local uiAnimBusy = false

    local function hideMainUI()
        if uiAnimBusy or not mainFrame.Visible then return end
        uiAnimBusy = true
        miniBtn.Visible = true

        local miniPos = miniBtn.Position
        local miniSize = miniBtn.Size
        local tween = TweenService:Create(
            mainFrame,
            TweenInfo.new(0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.In),
            {
                Position = miniPos,
                Size = miniSize,
                BackgroundTransparency = 1
            }
        )
        tween:Play()
        tween.Completed:Connect(function()
            if mainFrame then
                mainFrame.Visible = false
                mainFrame.Position = uiNormalPos
                mainFrame.Size = uiNormalSize
                mainFrame.BackgroundTransparency = uiBaseBgTransparency
            end
            uiAnimBusy = false
        end)
    end

    local function showMainUI()
        if uiAnimBusy or mainFrame.Visible then return end
        uiAnimBusy = true
        mainFrame.Position = miniBtn.Position
        mainFrame.Size = miniBtn.Size
        mainFrame.BackgroundTransparency = 1
        mainFrame.Visible = true
        miniBtn.Visible = false

        local tween = TweenService:Create(
            mainFrame,
            TweenInfo.new(0.38, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
            {
                Position = uiNormalPos,
                Size = uiNormalSize,
                BackgroundTransparency = uiBaseBgTransparency
            }
        )
        tween:Play()
        tween.Completed:Connect(function()
            uiAnimBusy = false
        end)
    end

    minBtn.MouseButton1Click:Connect(hideMainUI)
    openBtn.MouseButton1Click:Connect(showMainUI)

    -- Left-side navigation; the content remains on the right.
    local TAB_SIDE_W = 132 * finalScale
    local TABS={"Speed","Combat","Visual","Interface","Keybinds"}
    local tabPages={}
    local tabBtnRefs={}
    local activeTab=nil

    local bodyY=headerH + 8 * finalScale
    local bodyH=H * finalScale - bodyY - 10 * finalScale
    local contentW=W * finalScale - TAB_SIDE_W - 14 * finalScale

    local tabBar=Instance.new("Frame",mainFrame)
    tabBar.Name = "crashduelsTabBar"
    tabBar.Size=UDim2.new(0,TAB_SIDE_W,0,bodyH)
    tabBar.Position=UDim2.new(0,5*finalScale,0,bodyY)
    tabBar.BackgroundTransparency=1
    tabBar.BorderSizePixel=0
    tabBar.ZIndex=6

    for _,name in ipairs(TABS) do
        local sf=Instance.new("ScrollingFrame",mainFrame)
        sf.Size=UDim2.new(0,contentW,0,bodyH)
        sf.Position=UDim2.new(0,TAB_SIDE_W+14*finalScale,0,bodyY)
        sf.BackgroundTransparency=1
        sf.BorderSizePixel=0
        sf.ScrollBarThickness=3
        sf.ScrollBarImageColor3=ACCENT_DARK
        sf.CanvasSize=UDim2.new(0,0,0,0)
        sf.AutomaticCanvasSize=Enum.AutomaticSize.Y
        sf.ScrollingDirection=Enum.ScrollingDirection.Y
        sf.Visible=false
        sf.ZIndex=3
        local ll=Instance.new("UIListLayout",sf)
        ll.SortOrder=Enum.SortOrder.LayoutOrder
        ll.Padding=UDim.new(0,6 * finalScale)
        local pd=Instance.new("UIPadding",sf)
        pd.PaddingLeft=UDim.new(0,6 * finalScale)
        pd.PaddingRight=UDim.new(0,6 * finalScale)
        pd.PaddingTop=UDim.new(0,4 * finalScale)
        pd.PaddingBottom=UDim.new(0,4 * finalScale)
        tabPages[name]=sf
    end

    local tabLayout=Instance.new("UIListLayout",tabBar)
    tabLayout.FillDirection=Enum.FillDirection.Vertical
    tabLayout.SortOrder=Enum.SortOrder.LayoutOrder
    tabLayout.HorizontalAlignment=Enum.HorizontalAlignment.Center
    tabLayout.VerticalAlignment=Enum.VerticalAlignment.Center
    tabLayout.Padding=UDim.new(0,9 * finalScale)

    local tabPad=Instance.new("UIPadding",tabBar)
    tabPad.PaddingTop=UDim.new(0,15 * finalScale)
    tabPad.PaddingBottom=UDim.new(0,15 * finalScale)
    tabPad.PaddingLeft=UDim.new(0,7 * finalScale)
    tabPad.PaddingRight=UDim.new(0,7 * finalScale)

    local tabSwitchId = 0
    local tabSwitching = false
    local TAB_TWEEN = TweenInfo.new(0.28, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
    local TAB_OFFSET = 28 * finalScale

    local function switchTab(name)
        if activeTab==name and not tabSwitching then return end
        tabSwitchId = tabSwitchId + 1
        local mySwitch = tabSwitchId
        local oldName = activeTab

        for _,t in ipairs(TABS) do
            local bd=tabBtnRefs[t]
            if bd then
                local isActive=(t==name)
                TweenService:Create(bd.lbl,TweenInfo.new(0.2,Enum.EasingStyle.Quart,Enum.EasingDirection.Out),{
                    TextColor3=isActive and ACCENT_LIGHT or Color3.fromRGB(210,195,185)
                }):Play()
                bd.lbl.Font=isActive and Enum.Font.GothamBlack or Enum.Font.GothamSemibold
                bd.frame.BackgroundTransparency=isActive and 0.10 or 0.16
                bd.stroke.Thickness=isActive and 2.1 or 1.35
                bd.stroke.Transparency=isActive and 0.02 or 0.18
                bd.underline.Visible=isActive
                bd.underline.BackgroundColor3=ACCENT_LIGHT
            end
        end

        local newPage = tabPages[name]
        local basePos = UDim2.new(0,TAB_SIDE_W+14*finalScale,0,bodyY)
        local direction = 1
        if oldName then
            local oldIndex, newIndex = 1, 1
            for i,t in ipairs(TABS) do
                if t==oldName then oldIndex=i end
                if t==name then newIndex=i end
            end
            direction = newIndex >= oldIndex and 1 or -1
        end

        if oldName and tabPages[oldName] and tabPages[oldName] ~= newPage then
            local oldPage = tabPages[oldName]
            tabSwitching = true

            oldPage.Position = basePos
            oldPage.Visible = false

            newPage.Visible = true
            newPage.Position = UDim2.new(0,TAB_SIDE_W+14*finalScale + direction * TAB_OFFSET,0,bodyY)

            local inTween = TweenService:Create(newPage,TAB_TWEEN,{
                Position = basePos
            })
            inTween:Play()

            task.delay(0.31,function()
                if mySwitch ~= tabSwitchId then return end
                newPage.Position = basePos
                newPage.Visible = true
                tabSwitching = false
            end)
        else
            newPage.Position = basePos
            newPage.Visible = true
            tabSwitching = false
        end

        activeTab=name
    end

    local tabH = 52 * finalScale
    for index,name in ipairs(TABS) do
        local tabItem=Instance.new("Frame",tabBar)
        tabItem.Name="Nav_"..name
        tabItem.Size=UDim2.new(1,-4 * finalScale,0,tabH)
        tabItem.BackgroundColor3=Color3.fromRGB(7,7,7)
        tabItem.BackgroundTransparency=0.16
        tabItem.BorderSizePixel=0
        tabItem.LayoutOrder=index
        tabItem.ZIndex=7
        Instance.new("UICorner",tabItem).CornerRadius=UDim.new(0,12*finalScale)

        local tabStroke=Instance.new("UIStroke",tabItem)
        tabStroke.Name="AnimatedOrangeBorder"
        tabStroke.Color=Color3.fromRGB(255,255,255)
        tabStroke.Thickness=1.35
        tabStroke.Transparency=0.18
        tabStroke.ApplyStrokeMode=Enum.ApplyStrokeMode.Border

        local tabGradient=Instance.new("UIGradient",tabStroke)
        tabGradient.Name="MovingOrangeGradient"
        tabGradient.Rotation=0
        tabGradient.Offset=Vector2.new(-1,0)
        tabGradient.Color=ColorSequence.new({
            ColorSequenceKeypoint.new(0.00,Color3.fromRGB(125,43,8)),
            ColorSequenceKeypoint.new(0.22,Color3.fromRGB(255,112,18)),
            ColorSequenceKeypoint.new(0.48,Color3.fromRGB(255,205,116)),
            ColorSequenceKeypoint.new(0.68,Color3.fromRGB(255,132,25)),
            ColorSequenceKeypoint.new(1.00,Color3.fromRGB(125,43,8))
        })
        TweenService:Create(
            tabGradient,
            TweenInfo.new(2.4,Enum.EasingStyle.Linear,Enum.EasingDirection.InOut,-1,false),
            {Offset=Vector2.new(1,0)}
        ):Play()

        local lbl=Instance.new("TextButton",tabItem)
        lbl.Name="TabLabel"
        lbl.Position=UDim2.new(0,0,0,0)
        lbl.Size=UDim2.new(1,0,1,0)
        lbl.BackgroundTransparency=1
        lbl.Text=name
        lbl.TextColor3=Color3.fromRGB(210,195,185)
        lbl.Font=Enum.Font.GothamSemibold
        lbl.TextSize=math.max(12,15*finalScale)
        lbl.TextXAlignment=Enum.TextXAlignment.Center
        lbl.AutoButtonColor=false
        lbl.ZIndex=10

        local underline=Instance.new("Frame",tabItem)
        underline.Name="ActiveIndicator"
        underline.Size=UDim2.new(0,3*finalScale,0,27*finalScale)
        underline.Position=UDim2.new(1,-5*finalScale,0.5,-13.5*finalScale)
        underline.BackgroundColor3=ACCENT_LIGHT
        underline.BorderSizePixel=0
        underline.Visible=false
        underline.ZIndex=11
        Instance.new("UICorner",underline).CornerRadius=UDim.new(1,0)

        lbl.MouseEnter:Connect(function()
            if activeTab~=name then
                TweenService:Create(lbl,TweenInfo.new(0.14),{
                    TextColor3=ACCENT_LIGHT
                }):Play()
            end
        end)
        lbl.MouseLeave:Connect(function()
            if activeTab~=name then
                TweenService:Create(lbl,TweenInfo.new(0.14),{
                    TextColor3=Color3.fromRGB(210,195,185)
                }):Play()
            end
        end)

        tabBtnRefs[name]={
            lbl=lbl,underline=underline,frame=tabItem,stroke=tabStroke
        }
        local capName=name
        lbl.Activated:Connect(function() switchTab(capName) end)
    end
    local function mkSectionLbl(parent, txt)
        local spacer=Instance.new("Frame",parent)
        spacer.Size=UDim2.new(1,0,0,5 * finalScale)
        spacer.BackgroundTransparency=1
        spacer.LayoutOrder=#parent:GetChildren()

        local row=Instance.new("Frame",parent)
        row.Size=UDim2.new(1,0,0,22 * finalScale)
        row.BackgroundTransparency=1
        row.LayoutOrder=#parent:GetChildren()
        local l=Instance.new("TextLabel",row)
        l.Size=UDim2.new(1,0,1,0)
        l.BackgroundTransparency=1
        l.Text=""..txt:upper()
        l.TextColor3=SECT_LBL
        l.Font=Enum.Font.GothamBlack
        l.TextSize=math.max(8, 12 * finalScale)
        l.TextXAlignment=Enum.TextXAlignment.Left
        l.TextWrapped=false
        l.TextTruncate=Enum.TextTruncate.AtEnd
        l.ZIndex=9

        local div=Instance.new("Frame",parent)
        div.Size=UDim2.new(1,0,0,1)
        div.BackgroundColor3=ACCENT_BLUE
        div.BackgroundTransparency=0.08
        div.BorderSizePixel=0
        div.LayoutOrder=#parent:GetChildren()
        local sp2=Instance.new("Frame",parent)
        sp2.Size=UDim2.new(1,0,0,3 * finalScale)
        sp2.BackgroundTransparency=1
        sp2.LayoutOrder=#parent:GetChildren()
    end

    local optionEffectGradients = {}
    local optionPulseObjects = {}

    local function makeRipple(target, input)
        if not target or not target.Parent then return end
        local p=input.Position
        local x=p.X-target.AbsolutePosition.X
        local y=p.Y-target.AbsolutePosition.Y
        local ripple=Instance.new("Frame",target)
        ripple.Name="crashduelsRipple"
        ripple.BackgroundColor3=ACCENT_LIGHT
        ripple.BackgroundTransparency=0.68
        ripple.BorderSizePixel=0
        ripple.AnchorPoint=Vector2.new(0.5,0.5)
        ripple.Position=UDim2.fromOffset(x,y)
        ripple.Size=UDim2.fromOffset(0,0)
        ripple.ZIndex=40
        Instance.new("UICorner",ripple).CornerRadius=UDim.new(1,0)
        local tw=TweenService:Create(ripple,TweenInfo.new(0.48,Enum.EasingStyle.Quart,Enum.EasingDirection.Out),{
            Size=UDim2.fromOffset(math.max(target.AbsoluteSize.X,target.AbsoluteSize.Y)*2.2,math.max(target.AbsoluteSize.X,target.AbsoluteSize.Y)*2.2),
            BackgroundTransparency=1
        })
        tw:Play()
        tw.Completed:Connect(function() if ripple and ripple.Parent then ripple:Destroy() end end)
    end

    local function addControlEffects(target, opts)
        opts=opts or {}
        if not target or not target:IsA("GuiObject") then return end
        local stroke=Instance.new("UIStroke",target)
        stroke.Name="crashduelsControlGlow"
        stroke.Color=ACCENT_BLUE
        stroke.Thickness=opts.thickness or 1.15
        stroke.Transparency=opts.transparency or 0.30
        stroke.ApplyStrokeMode=Enum.ApplyStrokeMode.Border
        local grad=Instance.new("UIGradient",stroke)
        grad.Color=ColorSequence.new({
            ColorSequenceKeypoint.new(0,ACCENT_BLUE),
            ColorSequenceKeypoint.new(0.3,ACCENT_LIGHT),
            ColorSequenceKeypoint.new(0.5,Color3.fromRGB(255,174,112)),
            ColorSequenceKeypoint.new(0.7,ACCENT_LIGHT),
            ColorSequenceKeypoint.new(1,ACCENT_BLUE)
        })
        grad.Transparency=NumberSequence.new({
            NumberSequenceKeypoint.new(0,0),
            NumberSequenceKeypoint.new(0.5,0.35),
            NumberSequenceKeypoint.new(1,0)
        })
        table.insert(optionEffectGradients,grad)

        local glow=Instance.new("Frame",target)
        glow.Name="crashduelsControlGlowFill"
        glow.Size=UDim2.new(1,-2,1,-2)
        glow.Position=UDim2.fromOffset(1,1)
        glow.BackgroundColor3=ACCENT_BLUE
        glow.BackgroundTransparency=opts.noBackground and 0.93 or 0.91
        glow.BorderSizePixel=0
        glow.ZIndex=math.max(1,target.ZIndex-1)
        glow.Active=false
        Instance.new("UICorner",glow).CornerRadius=UDim.new(0,math.max(3,6*finalScale))

        local baseTransparency=target.BackgroundTransparency
        local hoverTransparency=math.max(0,baseTransparency-0.18)
        local baseThickness=opts.thickness or 0.9
        target.MouseEnter:Connect(function()
            TweenService:Create(stroke,TweenInfo.new(0.16,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{
                Transparency=0.0,Thickness=baseThickness+1.0
            }):Play()
            TweenService:Create(glow,TweenInfo.new(0.16,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{
                BackgroundTransparency=opts.noBackground and 0.82 or 0.82
            }):Play()
            if not opts.noBackground then
                TweenService:Create(target,TweenInfo.new(0.16,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{
                    BackgroundTransparency=hoverTransparency
                }):Play()
            end
        end)
        target.MouseLeave:Connect(function()
            TweenService:Create(stroke,TweenInfo.new(0.22,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{
                Transparency=opts.transparency or 0.30,Thickness=baseThickness
            }):Play()
            TweenService:Create(glow,TweenInfo.new(0.22,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{
                BackgroundTransparency=opts.noBackground and 0.93 or 0.91
            }):Play()
            if not opts.noBackground then
                TweenService:Create(target,TweenInfo.new(0.22,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{
                    BackgroundTransparency=baseTransparency
                }):Play()
            end
        end)
        target.InputBegan:Connect(function(input)
            if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
                makeRipple(target,input)
                TweenService:Create(target,TweenInfo.new(0.06,Enum.EasingStyle.Quad),{
                    Size=UDim2.new(target.Size.X.Scale,target.Size.X.Offset-1,target.Size.Y.Scale,target.Size.Y.Offset-1)
                }):Play()
                task.delay(0.07,function()
                    if target and target.Parent then
                        TweenService:Create(target,TweenInfo.new(0.16,Enum.EasingStyle.Back,Enum.EasingDirection.Out),{
                            Size=UDim2.new(target.Size.X.Scale,target.Size.X.Offset,target.Size.Y.Scale,target.Size.Y.Offset)
                        }):Play()
                    end
                end)
            end
        end)
    end

    local function addOptionEffects(f)
        local stroke=Instance.new("UIStroke",f)
        stroke.Name="crashduelsOptionAnimatedBorder"
        stroke.Color=ACCENT_BLUE
        stroke.Thickness=3.2
        stroke.Transparency=0.0
        local grad=Instance.new("UIGradient",stroke)
        grad.Color=ColorSequence.new({
            ColorSequenceKeypoint.new(0,ACCENT_BLUE),
            ColorSequenceKeypoint.new(0.35,ACCENT_LIGHT),
            ColorSequenceKeypoint.new(0.7,Color3.fromRGB(168,85,247)),
            ColorSequenceKeypoint.new(1,ACCENT_BLUE)
        })
        table.insert(optionEffectGradients,grad)
        table.insert(optionPulseObjects,stroke)
        local glow=Instance.new("Frame",f)
        glow.Name="crashduelsOptionGlow"
        glow.Size=UDim2.new(1,-2,1,-2)
        glow.Position=UDim2.fromOffset(1,1)
        glow.BackgroundColor3=ACCENT_BLUE
        glow.BackgroundTransparency=0.90
        glow.BorderSizePixel=0
        glow.ZIndex=8
        local gc=Instance.new("UICorner",glow)
        gc.CornerRadius=UDim.new(0,11)
        local pulse=Instance.new("UIStroke",glow)
        pulse.Color=ACCENT_LIGHT
        pulse.Thickness=2.0
        pulse.Transparency=0.48
        local pg=Instance.new("UIGradient",pulse)
        pg.Color=grad.Color
        table.insert(optionEffectGradients,pg)
        f.MouseEnter:Connect(function()
            TweenService:Create(stroke,TweenInfo.new(0.08,Enum.EasingStyle.Quint,Enum.EasingDirection.Out),{Transparency=0,Thickness=4.2}):Play()
            TweenService:Create(f,TweenInfo.new(0.08,Enum.EasingStyle.Quint,Enum.EasingDirection.Out),{BackgroundTransparency=0.08}):Play()
            TweenService:Create(glow,TweenInfo.new(0.08,Enum.EasingStyle.Quint,Enum.EasingDirection.Out),{BackgroundTransparency=0.86}):Play()
        end)
        f.MouseLeave:Connect(function()
            TweenService:Create(stroke,TweenInfo.new(0.10,Enum.EasingStyle.Quint,Enum.EasingDirection.Out),{Transparency=0.0,Thickness=3.2}):Play()
            TweenService:Create(f,TweenInfo.new(0.10,Enum.EasingStyle.Quint,Enum.EasingDirection.Out),{BackgroundTransparency=0.25}):Play()
            TweenService:Create(glow,TweenInfo.new(0.10,Enum.EasingStyle.Quint,Enum.EasingDirection.Out),{BackgroundTransparency=0.94}):Play()
        end)
        f.InputBegan:Connect(function(input)
            if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
                makeRipple(f,input)
                TweenService:Create(stroke,TweenInfo.new(0.045,Enum.EasingStyle.Quint,Enum.EasingDirection.Out),{Thickness=5.0,Transparency=0}):Play()
                task.delay(0.09,function() if stroke.Parent then TweenService:Create(stroke,TweenInfo.new(0.08,Enum.EasingStyle.Back,Enum.EasingDirection.Out),{Thickness=3.2,Transparency=0}):Play() end end)
            end
        end)
    end
    RunService.RenderStepped:Connect(function()
        local shift=(os.clock()*0.95)%2-1
        for i=#optionEffectGradients,1,-1 do
            local g=optionEffectGradients[i]
            if g and g.Parent then g.Offset=Vector2.new(shift,0) else table.remove(optionEffectGradients,i) end
        end
        local t=os.clock()
        local pulseAlpha = 0.08 + (math.sin(t * 4.2) + 1) * 0.05
        for _,obj in ipairs(optionPulseObjects) do
            if obj and obj.Parent and obj:IsA("UIStroke") then
                obj.Transparency = pulseAlpha
            end
        end
        for i=#optionPulseObjects,1,-1 do
            local d=optionPulseObjects[i]
            if d and d.Parent then
                d.Position=d.Position+UDim2.fromOffset(0,math.sin(t*3.0+i)*0.032)
            else
                table.remove(optionPulseObjects,i)
            end
        end
    end)

    local function mkRow(parent, h)
        local f=Instance.new("Frame",parent)
        f.Size=UDim2.new(1,0,0,((h or 46) * 1.22) * finalScale)
        f.BackgroundColor3=Color3.fromRGB(18, 10, 7)
        f.BackgroundTransparency=0.25
        f.BorderSizePixel=0
        f.ZIndex=8
        f.LayoutOrder=#parent:GetChildren()
        Instance.new("UICorner",f).CornerRadius=UDim.new(0,12)
        addOptionEffects(f)
        local spacer=Instance.new("Frame",parent)
        spacer.Size=UDim2.new(1,0,0,2 * finalScale)
        spacer.BackgroundTransparency=1
        spacer.LayoutOrder=#parent:GetChildren()+1
        return f
    end

    local function setRowOrder(row, order)
        if not row or not row.Parent then return end
        local siblings=row.Parent:GetChildren()
        for i,child in ipairs(siblings) do
            if child==row then
                row.LayoutOrder=order
                local spacer=siblings[i+1]
                if spacer and spacer:IsA("Frame") and spacer.BackgroundTransparency>=0.99 then
                    spacer.LayoutOrder=order+1
                end
                return
            end
        end
        row.LayoutOrder=order
    end

    local function mkLabel(row, txt)
        local l=Instance.new("TextLabel",row)
        l.Size=UDim2.new(0.52,0,1,0)
        l.Position=UDim2.new(0,7 * finalScale,0,0)
        l.BackgroundTransparency=1
        l.Text=txt
        l.TextColor3=WHITE
        l.Font=Enum.Font.GothamBlack
        l.TextSize=math.max(10, 13 * finalScale)
        l.TextXAlignment=Enum.TextXAlignment.Left
        l.TextWrapped=false
        l.TextTruncate=Enum.TextTruncate.AtEnd
        l.ZIndex=9
        return l
    end

    local function mkPill(row)
        local pill=Instance.new("Frame",row)
        pill.Size=UDim2.new(0,32 * finalScale,0,16 * finalScale)
        pill.Position=UDim2.new(1,-38 * finalScale,0.5,-8 * finalScale)
        pill.BackgroundColor3=OFF_COLOR
        pill.BackgroundTransparency=0.1
        pill.BorderSizePixel=0
        pill.ZIndex=9
        Instance.new("UICorner",pill).CornerRadius=UDim.new(1,0)
        addControlEffects(pill,{thickness=0.8,transparency=0.48,noBackground=true})
        local dot=Instance.new("Frame",pill)
        dot.Size=UDim2.new(0,9 * finalScale,0,9 * finalScale)
        dot.Position=UDim2.new(0,2 * finalScale,0.5,-4.5 * finalScale)
        dot.BackgroundColor3=GRAY
        dot.BorderSizePixel=0
        dot.ZIndex=10
        Instance.new("UICorner",dot).CornerRadius=UDim.new(1,0)
        return pill,dot
    end    local function animPill(pill, dot, on)
        TweenService:Create(pill,TweenInfo.new(0.15,Enum.EasingStyle.Quad),{
            BackgroundColor3=on and ACCENT_DARK or OFF_COLOR
        }):Play()
        TweenService:Create(dot,TweenInfo.new(0.15,Enum.EasingStyle.Back),{
            Position=on and UDim2.new(1,-11 * finalScale,0.5,-4.5 * finalScale) or UDim2.new(0,2 * finalScale,0.5,-4.5 * finalScale),
            BackgroundColor3=on and WHITE or GRAY
        }):Play()
    end

    local function mkToggle(parent, txt, cb)
        local row=mkRow(parent,32)
        mkLabel(row,txt)
        local pill,dot=mkPill(row)
        local on=false
        local function sv(s) on=s;animPill(pill,dot,s) end
        local clk=Instance.new("TextButton",pill)
        clk.Size=UDim2.new(1,0,1,0)
        clk.BackgroundTransparency=1
        clk.Text=""
        clk.ZIndex=11
        clk.Activated:Connect(function()
            on=not on
            sv(on)
            cb(on)
            if mobBtnRefs.autoLeft then mobBtnRefs.autoLeft(autoLeftEnabled) end
            if mobBtnRefs.autoRight then mobBtnRefs.autoRight(autoRightEnabled) end
            if mobBtnRefs.autoBat then mobBtnRefs.autoBat(autoBatEnabled) end
            if mobBtnRefs.carrySpeed then mobBtnRefs.carrySpeed(carrySpeedActive) end
            if mobBtnRefs.lagger then mobBtnRefs.lagger(laggerModeEnabled) end
        end)
        return sv,row
    end

    local function mkBoxRow(parent, txt, default, cb)
        local row=mkRow(parent,32)
        mkLabel(row,txt)
        local tb=Instance.new("TextBox",row)
        tb.Size=UDim2.new(0,65 * finalScale,0,23 * finalScale)
        tb.Position=UDim2.new(1,-73 * finalScale,0.5,-13 * finalScale)
        tb.BackgroundColor3=INPUT_BG
        tb.BackgroundTransparency=0.1
        tb.BorderSizePixel=0
        tb.Text=tostring(default)
        tb.TextColor3=ACCENT_LIGHT
        tb.Font=Enum.Font.GothamBold
        tb.TextSize=math.max(8, 12 * finalScale)
        tb.ClearTextOnFocus=false
        tb.ZIndex=9
        Instance.new("UICorner",tb).CornerRadius=UDim.new(0,4)
        addControlEffects(tb,{thickness=0.75,transparency=0.5})
        tb.FocusLost:Connect(function()
            if cb then local n=tonumber(tb.Text);if n then cb(n) else tb.Text=tostring(default) end end
        end)
        return tb
    end

    local GAMEPAD_KEYS={[Enum.KeyCode.ButtonA]=true,[Enum.KeyCode.ButtonB]=true,[Enum.KeyCode.ButtonX]=true,[Enum.KeyCode.ButtonY]=true,[Enum.KeyCode.ButtonL1]=true,[Enum.KeyCode.ButtonR1]=true,[Enum.KeyCode.ButtonL2]=true,[Enum.KeyCode.ButtonR2]=true,[Enum.KeyCode.ButtonL3]=true,[Enum.KeyCode.ButtonR3]=true,[Enum.KeyCode.ButtonStart]=true,[Enum.KeyCode.ButtonSelect]=true,[Enum.KeyCode.DPadUp]=true,[Enum.KeyCode.DPadDown]=true,[Enum.KeyCode.DPadLeft]=true,[Enum.KeyCode.DPadRight]=true}
    local function isGamepadInput(inp) return inp and inp.UserInputType and inp.UserInputType.Name:match("^Gamepad")~=nil end
    local function isBindableInput(inp)
        if not inp or inp.KeyCode==Enum.KeyCode.Unknown then return false end
        if inp.UserInputType==Enum.UserInputType.Keyboard then return true end
        return isGamepadInput(inp) and GAMEPAD_KEYS[inp.KeyCode]==true
    end
    local function kbMatch(entry,kc) return kc and (kc==entry.kb or (entry.gp and kc==entry.gp)) end

    local function mkKBButton(row, kbEntry, cb)
        local function getLabel()
            if kbEntry.kb then return kbEntry.kb.Name
            elseif kbEntry.gp then return kbEntry.gp.Name
            else return "..." end
        end
        local btn=Instance.new("TextButton",row)
        btn.Size=UDim2.new(0,65 * finalScale,0,23 * finalScale)
        btn.Position=UDim2.new(1,-73 * finalScale,0.5,-13 * finalScale)
        btn.BackgroundColor3=INPUT_BG
        btn.BackgroundTransparency=0.1
        btn.BorderSizePixel=0
        btn.Text=getLabel()
        btn.TextColor3=ACCENT_LIGHT
        btn.Font=Enum.Font.GothamBold
        btn.TextSize=math.max(8, 11 * finalScale)
        btn.AutoButtonColor=false
        btn.ZIndex=9
        Instance.new("UICorner",btn).CornerRadius=UDim.new(0,4)
        addControlEffects(btn,{thickness=0.85,transparency=0.42})
        local li=false;local lc;local pv=btn.Text;local ls=0
        kbEntry._resetDisplay=function()
            li=false
            _anyKeyListening=false
            if lc then lc:Disconnect();lc=nil end
            pv="..."
            btn.Text="..."
            btn.TextColor3=ACCENT_LIGHT
        end
        btn.Activated:Connect(function()
            if li then li=false;_anyKeyListening=false;if lc then lc:Disconnect();lc=nil end;btn.Text=pv;btn.TextColor3=ACCENT_LIGHT;return end
            pv=btn.Text;li=true;_anyKeyListening=true;ls=tick();btn.Text="...";btn.TextColor3=WHITE
            lc=UIS.InputBegan:Connect(function(inp)
                if not li then return end
                if inp.KeyCode==Enum.KeyCode.Escape then li=false;_anyKeyListening=false;if lc then lc:Disconnect();lc=nil end;btn.Text=pv;btn.TextColor3=ACCENT_LIGHT;return end
                local isGp=isGamepadInput(inp);if isGp and not(tick()-ls>=0.15) then return end
                if not isBindableInput(inp) then return end
                btn.Text=inp.KeyCode.Name;pv=inp.KeyCode.Name;li=false;_anyKeyListening=false;if lc then lc:Disconnect();lc=nil end
                btn.TextColor3=ACCENT_LIGHT
                if isGp then kbEntry.gp=inp.KeyCode;kbEntry.kb=nil else kbEntry.kb=inp.KeyCode;kbEntry.gp=nil end
                if cb then cb(inp.KeyCode,isGp) end
            end)
        end)
        return btn
    end

    local function mkToggleKB(parent, txt, kbEntry, onToggle, onKB)
        local row=mkRow(parent,32)
        mkLabel(row,txt)
        mkKBButton(row,kbEntry,function(k,isGp) if onKB then onKB(k,isGp) end end)
        local kbb=row:FindFirstChildOfClass("TextButton")
        if kbb then kbb.Position=UDim2.new(1,-128 * finalScale,0.5,-13 * finalScale)
        kbb.Size=UDim2.new(0,65 * finalScale,0,23 * finalScale) end
        local pill2=Instance.new("Frame",row)
        pill2.Size=UDim2.new(0,32 * finalScale,0,16 * finalScale)
        pill2.Position=UDim2.new(1,-38 * finalScale,0.5,-8 * finalScale)
        pill2.BackgroundColor3=OFF_COLOR
        pill2.BackgroundTransparency=0.1
        pill2.BorderSizePixel=0
        pill2.ZIndex=9
        Instance.new("UICorner",pill2).CornerRadius=UDim.new(1,0)
        addControlEffects(pill2,{thickness=0.8,transparency=0.48,noBackground=true})
        local dot2=Instance.new("Frame",pill2)
        dot2.Size=UDim2.new(0,9 * finalScale,0,9 * finalScale)
        dot2.Position=UDim2.new(0,2 * finalScale,0.5,-4.5 * finalScale)
        dot2.BackgroundColor3=GRAY
        dot2.BorderSizePixel=0
        dot2.ZIndex=10
        Instance.new("UICorner",dot2).CornerRadius=UDim.new(1,0)
        local on=false
        local function sv(s) on=s;animPill(pill2,dot2,s) end
        local clk=Instance.new("TextButton",pill2)
        clk.Size=UDim2.new(1,0,1,0)
        clk.BackgroundTransparency=1
        clk.Text=""
        clk.ZIndex=11
        clk.Activated:Connect(function() if _anyKeyListening then return end;on=not on;sv(on);if onToggle then onToggle(on) end end)
        return sv
    end

    local function mkKBRow(parent, txt, kbEntry, onKB)
        local row=mkRow(parent,32)
        mkLabel(row,txt)
        mkKBButton(row,kbEntry,function(k,isGp) if onKB then onKB(k,isGp) end end)
        return row
    end

    local function makeDropdownOnRow(parent,row,options,getValue,onSelect,layoutOffset)
        local value=Instance.new("TextLabel",row)
        value.Name="DropdownValue"
        local cfg=type(layoutOffset)=="table" and layoutOffset or {}
        local arrowX=cfg.arrowX or -29
        local valueX=cfg.valueX or -116
        value.Size=UDim2.new(0,86*finalScale,0,22*finalScale)
        value.Position=UDim2.new(1,valueX*finalScale,0.5,-11*finalScale)
        value.BackgroundTransparency=1
        value.Text=tostring(getValue())
        value.TextColor3=ACCENT_LIGHT
        value.Font=Enum.Font.GothamBold
        value.TextSize=math.max(8,10*finalScale)
        value.TextXAlignment=Enum.TextXAlignment.Right
        value.TextTruncate=Enum.TextTruncate.AtEnd
        value.ZIndex=10

        local arrow=Instance.new("TextButton",row)
        arrow.Name="DropdownArrow"
        arrow.Size=UDim2.new(0,24*finalScale,0,22*finalScale)
        arrow.Position=UDim2.new(1,arrowX*finalScale,0.5,-11*finalScale)
        arrow.BackgroundColor3=OFF_COLOR
        arrow.BorderSizePixel=0
        arrow.AutoButtonColor=false
        arrow.Text="▼"
        arrow.TextColor3=ACCENT_LIGHT
        arrow.Font=Enum.Font.GothamBlack
        arrow.TextSize=math.max(9,11*finalScale)
        arrow.ZIndex=12
        Instance.new("UICorner",arrow).CornerRadius=UDim.new(0,5)
        addControlEffects(arrow,{thickness=0.8,transparency=0.45})

        local panel=Instance.new("Frame",parent)
        panel.Name="DropdownOptions"
        panel.Size=UDim2.new(1,0,0,35*finalScale)
        panel.BackgroundColor3=Color3.fromRGB(18,10,7)
        panel.BackgroundTransparency=0.08
        panel.BorderSizePixel=0
        panel.Visible=false
        panel.LayoutOrder=row.LayoutOrder+1
        panel.ZIndex=20
        Instance.new("UICorner",panel).CornerRadius=UDim.new(0,8)
        local panelStroke=Instance.new("UIStroke",panel)
        panelStroke.Color=ACCENT_BLUE
        panelStroke.Transparency=0.42
        panelStroke.Thickness=0.8
        local grid=Instance.new("UIGridLayout",panel)
        grid.FillDirection=Enum.FillDirection.Horizontal
        grid.FillDirectionMaxCells=math.max(1,#options)
        grid.SortOrder=Enum.SortOrder.LayoutOrder
        grid.CellPadding=UDim2.fromOffset(4*finalScale,0)
        grid.CellSize=UDim2.new(1/math.max(1,#options),-8*finalScale,0,24*finalScale)
        local pad=Instance.new("UIPadding",panel)
        pad.PaddingTop=UDim.new(0,5*finalScale)
        pad.PaddingBottom=UDim.new(0,5*finalScale)
        pad.PaddingLeft=UDim.new(0,5*finalScale)
        pad.PaddingRight=UDim.new(0,5*finalScale)

        local function refresh()
            local selected=tostring(getValue())
            value.Text=selected
            for _,button in ipairs(panel:GetChildren()) do
                if button:IsA("TextButton") then
                    local active=button.Text==selected
                    button.BackgroundColor3=active and ACCENT_DARK or OFF_COLOR
                    button.TextColor3=active and WHITE or GRAY
                end
            end
        end

        for i,opt in ipairs(options) do
            local b=Instance.new("TextButton",panel)
            b.BackgroundColor3=(tostring(opt)==tostring(getValue())) and ACCENT_DARK or OFF_COLOR
            b.BackgroundTransparency=0.05
            b.BorderSizePixel=0
            b.Text=tostring(opt)
            b.TextColor3=(tostring(opt)==tostring(getValue())) and WHITE or GRAY
            b.Font=Enum.Font.GothamBold
            b.TextSize=math.max(8,10*finalScale)
            b.LayoutOrder=i
            b.ZIndex=21
            b.AutoButtonColor=false
            Instance.new("UICorner",b).CornerRadius=UDim.new(0,5)
            b.Activated:Connect(function()
                if onSelect then onSelect(opt) end
                refresh()
                panel.Visible=false
                arrow.Text="▼"
            end)
        end

        arrow.Activated:Connect(function()
            panel.Visible=not panel.Visible
            arrow.Text=panel.Visible and "▲" or "▼"
            if panel.Visible then refresh() end
        end)
        refresh()
        return refresh,panel,value,arrow
    end

    local function mkActionRow(parent, txt, onActivate)
        local row=mkRow(parent,32)
        mkLabel(row,txt)
        local btn=Instance.new("TextButton",row)
        btn.Size=UDim2.new(0,52 * finalScale,0,23 * finalScale)
        btn.Position=UDim2.new(1,-60 * finalScale,0.5,-13 * finalScale)
        btn.BackgroundColor3=ACCENT_DARK
        btn.BackgroundTransparency=0.1
        btn.BorderSizePixel=0
        btn.Text="run"
        btn.TextColor3=WHITE
        btn.Font=Enum.Font.GothamBold
        btn.TextSize=math.max(8, 10 * finalScale)
        btn.AutoButtonColor=false
        btn.ZIndex=9
        Instance.new("UICorner",btn).CornerRadius=UDim.new(0,4)
        addControlEffects(btn,{thickness=0.85,transparency=0.42})

        btn.Activated:Connect(function()
            TweenService:Create(btn,TweenInfo.new(0.06),{BackgroundColor3=Color3.fromRGB(255, 145, 75)}):Play()
            task.delay(0.12,function() TweenService:Create(btn,TweenInfo.new(0.1),{BackgroundColor3=ACCENT_DARK}):Play() end)
            if onActivate then onActivate() end
        end)
        return row,btn
    end

    local pg=tabPages["Speed"]
    mkSectionLbl(pg,"Speed")
    normalBox=mkBoxRow(pg,"Normal Speed",NS,function(v) if v>0 and v<=500 then NS=v end;saveConfig() end)
    carryBox=mkBoxRow(pg,"Carry Speed",CS,function(v) if v>0 and v<=500 then CS=v end;saveConfig() end)

    do
        local row=mkRow(pg,32)
        local speedModeTitle=mkLabel(row,"Mode Toggle")
        speedModeTitle.Size=UDim2.new(0,96*finalScale,1,0)
        mkKBButton(row,KB.SpeedToggle,function() saveConfig() end)
        local kbb=row:FindFirstChildOfClass("TextButton")
        if kbb then kbb.Position=UDim2.new(1,-128 * finalScale,0.5,-13 * finalScale)
        kbb.Size=UDim2.new(0,65 * finalScale,0,23 * finalScale) end
        local pill,dot=Instance.new("Frame",row),Instance.new("Frame")
        pill.Size=UDim2.new(0,32 * finalScale,0,16 * finalScale)
        pill.Position=UDim2.new(1,-38 * finalScale,0.5,-8 * finalScale)
        pill.BackgroundColor3=OFF_COLOR
        pill.BackgroundTransparency=0.1
        pill.BorderSizePixel=0
        pill.ZIndex=9
        Instance.new("UICorner",pill).CornerRadius=UDim.new(1,0)
        dot.Parent=pill
        dot.Size=UDim2.new(0,9 * finalScale,0,9 * finalScale)
        dot.Position=UDim2.new(0,2 * finalScale,0.5,-4.5 * finalScale)
        dot.BackgroundColor3=GRAY
        dot.BorderSizePixel=0
        dot.ZIndex=10
        Instance.new("UICorner",dot).CornerRadius=UDim.new(1,0)
        carryModePillRef={pill=pill,dot=dot}
        animPill(pill,dot,carrySpeedActive)
        modeValLbl=Instance.new("TextLabel",row)
        modeValLbl.Size=UDim2.new(0,75 * finalScale,0,17 * finalScale)
        modeValLbl.Position=UDim2.new(0.30,0,0.5,-8.5 * finalScale)
        modeValLbl.BackgroundTransparency=1
        modeValLbl.Text="Normal"
        modeValLbl.TextColor3=GRAY
        modeValLbl.Font=Enum.Font.GothamBold
        modeValLbl.TextSize=math.max(8, 12 * finalScale)
        modeValLbl.ZIndex=9
        local clk=Instance.new("TextButton",pill)
        clk.Size=UDim2.new(1,0,1,0)
        clk.BackgroundTransparency=1
        clk.Text=""
        clk.ZIndex=11
        clk.Activated:Connect(function() toggleCarryMode();saveConfig() end)
    end

    mkSectionLbl(pg,"Lagger Mode")
    laggerBox=mkBoxRow(pg,"Lagger Speed",LAGGER_SPEED,function(v) if v>0 and v<=500 then LAGGER_SPEED=v end;saveConfig() end)
    mkBoxRow(pg,"Lagger Carry",LAGGER_CARRY_SPEED,function(v) if v>0 and v<=500 then LAGGER_CARRY_SPEED=v end;saveConfig() end)

    do
        local row=mkRow(pg,32)
        mkLabel(row,"Mode Toggle")
        mkKBButton(row,KB.LaggerToggle,function() saveConfig() end)
        local kbb=row:FindFirstChildOfClass("TextButton")
        if kbb then kbb.Position=UDim2.new(1,-138 * finalScale,0.5,-13 * finalScale)
        kbb.Size=UDim2.new(0,65 * finalScale,0,23 * finalScale) end
        local pill=Instance.new("Frame",row)
        pill.Size=UDim2.new(0,32 * finalScale,0,16 * finalScale)
        pill.Position=UDim2.new(1,-38 * finalScale,0.5,-8 * finalScale)
        pill.BackgroundColor3=OFF_COLOR
        pill.BackgroundTransparency=0.1
        pill.BorderSizePixel=0
        pill.ZIndex=9
        Instance.new("UICorner",pill).CornerRadius=UDim.new(1,0)
        local dot=Instance.new("Frame",pill)
        dot.Size=UDim2.new(0,9 * finalScale,0,9 * finalScale)
        dot.Position=UDim2.new(0,2 * finalScale,0.5,-4.5 * finalScale)
        dot.BackgroundColor3=GRAY
        dot.BorderSizePixel=0
        dot.ZIndex=10
        Instance.new("UICorner",dot).CornerRadius=UDim.new(1,0)
        laggerModePillRef={pill=pill,dot=dot}
        animPill(pill,dot,laggerModeEnabled)
        local clk=Instance.new("TextButton",pill)
        clk.Size=UDim2.new(1,0,1,0)
        clk.BackgroundTransparency=1
        clk.Text=""
        clk.ZIndex=11
        clk.Activated:Connect(function() toggleLaggerMode();saveConfig() end)
    end

    do
        local row=mkRow(pg,32)
        mkLabel(row,"Auto Carry")
        local pill=Instance.new("Frame",row)
        pill.Size=UDim2.new(0,32*finalScale,0,16*finalScale)
        pill.Position=UDim2.new(1,-38*finalScale,0.5,-8*finalScale)
        pill.BackgroundColor3=OFF_COLOR
        pill.BackgroundTransparency=0.1
        pill.BorderSizePixel=0
        pill.ZIndex=9
        Instance.new("UICorner",pill).CornerRadius=UDim.new(1,0)

        local dot=Instance.new("Frame",pill)
        dot.Size=UDim2.new(0,9*finalScale,0,9*finalScale)
        dot.Position=UDim2.new(0,2*finalScale,0.5,-4.5*finalScale)
        dot.BackgroundColor3=GRAY
        dot.BorderSizePixel=0
        dot.ZIndex=10
        Instance.new("UICorner",dot).CornerRadius=UDim.new(1,0)

        local autoCarryVisual={pill=pill,dot=dot}
        animPill(pill,dot,autoCarryEnabled)

        local clk=Instance.new("TextButton",pill)
        clk.Size=UDim2.new(1,0,1,0)
        clk.BackgroundTransparency=1
        clk.Text=""
        clk.ZIndex=11
        clk.Activated:Connect(function()
            setAutoCarryEnabled(not autoCarryEnabled)
            animPill(pill,dot,autoCarryEnabled)
            saveConfig()
        end)
    end



pg=tabPages["Combat"]

    -- Relocated from the Speed tab as requested.
        local function addMovedIntegratedToggle(label,key)
        local row=mkRow(pg,32);mkLabel(row,label)
        local pill=Instance.new("Frame",row);pill.Size=UDim2.new(0,32*finalScale,0,16*finalScale);pill.Position=UDim2.new(1,-38*finalScale,0.5,-8*finalScale);pill.BackgroundColor3=OFF_COLOR;pill.BackgroundTransparency=0.1;pill.BorderSizePixel=0;pill.ZIndex=9
        Instance.new("UICorner",pill).CornerRadius=UDim.new(1,0)
        local dot=Instance.new("Frame",pill);dot.Size=UDim2.new(0,9*finalScale,0,9*finalScale);dot.Position=UDim2.new(0,2*finalScale,0.5,-4.5*finalScale);dot.BackgroundColor3=GRAY;dot.BorderSizePixel=0;dot.ZIndex=10
        Instance.new("UICorner",dot).CornerRadius=UDim.new(1,0)
        local on=_G.crashduelsTests[key]==true
        local function sv(v) on=v;animPill(pill,dot,v) end
        sv(on)
        local clk=Instance.new("TextButton",pill);clk.Size=UDim2.new(1,0,1,0);clk.BackgroundTransparency=1;clk.Text="";clk.ZIndex=11
        clk.Activated:Connect(function() on=not on;sv(on);_G.crashduelsTests[key]=on;applyIntegratedTest(key,on);saveConfig() end)
    end

    mkSectionLbl(pg,"Combat")

    setAntiRagVisual=mkToggle(pg,"Anti Ragdoll",function(on)
        antiRagdollEnabled=on
        if on then startAntiRagdoll() else stopAntiRagdoll() end
        saveConfig()
    end)
    setAutoTPVisual=mkToggle(pg,"Auto TP",function(on)
        autoTPEnabled=on
        if on then startAutoTP() else stopAutoTP() end
        saveConfig()
    end)
    autoTPHeightBox=mkBoxRow(pg,"TP Height",autoTPHeight,function(v) if v>=0 and v<=500 then autoTPHeight=v end;saveConfig() end)

    local _infJumpRow
    setInfJumpVisual,_infJumpRow=mkToggle(pg,"Infinite Jump",function(on)
        infJumpEnabled=on
        saveConfig()
    end)
    local _refreshInfJumpDropdown
    _refreshInfJumpDropdown=makeDropdownOnRow(pg,_infJumpRow,{"Hold","Manual"},
        function() return infJumpMode=="MANUAL" and "Manual" or "Hold" end,
        function(mode)
            infJumpMode=(mode=="Manual") and "MANUAL" or "HOLD"
            infJumpHoldPressed=false
            infJumpHoldActive=false
            if _G.crashduelsSaveConfig then pcall(_G.crashduelsSaveConfig) else saveConfig() end
        end,{arrowX=-70,valueX=-160,layoutOffset=3})
    setInfJumpModeVisual=function(mode)
        infJumpMode=(mode=="MANUAL") and "MANUAL" or "HOLD"
        if _refreshInfJumpDropdown then _refreshInfJumpDropdown() end
    end
    setInfJumpModeVisual(infJumpMode)


    addMovedIntegratedToggle("Bodylock","test2")


    -- Auto Steal controls live in Combat; the progress bar remains where it already is.
    local autoStealRow
    setAutoStealVisual,autoStealRow=mkToggle(pg,"Auto steal",function(on)
        autoStealEnabled=on==true
        if _G.crashduelsAutoStealSetEnabled then
            pcall(_G.crashduelsAutoStealSetEnabled,autoStealEnabled)
        end
        saveConfig()
    end)
    setAutoStealVisual(autoStealEnabled)

    local autoStealOptions=Instance.new("Frame",pg)
    autoStealOptions.Name="AutoStealOptions"
    autoStealOptions.Size=UDim2.new(1,0,0,0)
    autoStealOptions.AutomaticSize=Enum.AutomaticSize.Y
    autoStealOptions.BackgroundTransparency=1
    autoStealOptions.BorderSizePixel=0
    autoStealOptions.Visible=false
    autoStealOptions.LayoutOrder=autoStealRow.LayoutOrder+3
    local autoStealOptionsLayout=Instance.new("UIListLayout",autoStealOptions)
    autoStealOptionsLayout.SortOrder=Enum.SortOrder.LayoutOrder
    autoStealOptionsLayout.Padding=UDim.new(0,2*finalScale)

    autoStealRadiusBox=mkBoxRow(autoStealOptions,"Radius",autoStealRadius,function(n)
        autoStealRadius=math.clamp(math.floor(n+0.5),5,200)
        if _G.crashduelsAutoStealSetRadius then
            pcall(_G.crashduelsAutoStealSetRadius,autoStealRadius)
        end
        if autoStealRadiusBox then autoStealRadiusBox.Text=tostring(autoStealRadius) end
        saveConfig()
    end)

    local autoStealArrow=Instance.new("TextButton",autoStealRow)
    autoStealArrow.Name="AutoStealOptionsArrow"
    autoStealArrow.Size=UDim2.new(0,22*finalScale,0,22*finalScale)
    autoStealArrow.Position=UDim2.new(1,-70*finalScale,0.5,-11*finalScale)
    autoStealArrow.BackgroundColor3=OFF_COLOR
    autoStealArrow.BackgroundTransparency=0.08
    autoStealArrow.BorderSizePixel=0
    autoStealArrow.Text="›"
    autoStealArrow.TextColor3=ACCENT_LIGHT
    autoStealArrow.Font=Enum.Font.GothamBlack
    autoStealArrow.TextSize=math.max(12,16*finalScale)
    autoStealArrow.ZIndex=12
    autoStealArrow.AutoButtonColor=false
    Instance.new("UICorner",autoStealArrow).CornerRadius=UDim.new(0,6)
    addControlEffects(autoStealArrow,{thickness=0.8,transparency=0.35})
    autoStealArrow.Activated:Connect(function()
        autoStealOptions.Visible=not autoStealOptions.Visible
        autoStealArrow.Text=autoStealOptions.Visible and "⌄" or "›"
    end)

    -- Bat Aimbot is keybind-only; its settings are grouped in the expandable panel.
    local aimbotRow=mkRow(pg,32)
    mkLabel(aimbotRow,"Bat Aimbot")
    local aimbotKeyButton=mkKBButton(aimbotRow,KB.AutoBat,function() saveConfig() end)
    if aimbotKeyButton then
        aimbotKeyButton.Position=UDim2.new(1,-108*finalScale,0.5,-13*finalScale)
        aimbotKeyButton.Size=UDim2.new(0,65*finalScale,0,23*finalScale)
    end
    local aimbotArrow=Instance.new("TextButton",aimbotRow)
    aimbotArrow.Size=UDim2.new(0,25*finalScale,0,23*finalScale)
    aimbotArrow.Position=UDim2.new(1,-34*finalScale,0.5,-11.5*finalScale)
    aimbotArrow.BackgroundColor3=OFF_COLOR
    aimbotArrow.BorderSizePixel=0
    aimbotArrow.Text="▼"
    aimbotArrow.TextColor3=ACCENT_LIGHT
    aimbotArrow.Font=Enum.Font.GothamBlack
    aimbotArrow.TextSize=math.max(9,11*finalScale)
    aimbotArrow.AutoButtonColor=false
    aimbotArrow.ZIndex=12
    Instance.new("UICorner",aimbotArrow).CornerRadius=UDim.new(0,5)
    addControlEffects(aimbotArrow,{thickness=0.8,transparency=0.45})

    local aimbotOptionsPanel=Instance.new("Frame",pg)
    aimbotOptionsPanel.Name="BatAimbotOptions"
    aimbotOptionsPanel.Size=UDim2.new(1,0,0,0)
    aimbotOptionsPanel.AutomaticSize=Enum.AutomaticSize.Y
    aimbotOptionsPanel.BackgroundTransparency=1
    aimbotOptionsPanel.BorderSizePixel=0
    aimbotOptionsPanel.Visible=false
    aimbotOptionsPanel.LayoutOrder=aimbotRow.LayoutOrder+1
    aimbotOptionsPanel.ZIndex=8
    local aimbotPanelLayout=Instance.new("UIListLayout",aimbotOptionsPanel)
    aimbotPanelLayout.SortOrder=Enum.SortOrder.LayoutOrder
    aimbotPanelLayout.Padding=UDim.new(0,4*finalScale)
    aimbotArrow.Activated:Connect(function()
        aimbotOptionsPanel.Visible=not aimbotOptionsPanel.Visible
        aimbotArrow.Text=aimbotOptionsPanel.Visible and "▲" or "▼"
    end)

    do
        local row=mkRow(pg,32)
        mkLabel(row,"Drop Mode")
        local refreshDropDropdown=makeDropdownOnRow(pg,row,{"Jump Drop","Stand Drop"},
            function() return dropMethod end,
            function(mode) setDropMethod(mode);saveConfig() end,3)
        setDropMethodVisual=function() if refreshDropDropdown then refreshDropDropdown() end end
        setDropMethodVisual(dropMethod)
    end

    setBatCounterVisual=mkToggle(pg,"Bat Counter",function(on)
        batCounterEnabled=on==true
        if _G.crashduelsSetBatCounter then pcall(_G.crashduelsSetBatCounter,batCounterEnabled) end
        saveConfig()
    end)(batCounterEnabled==true)
    setMedusaVisual=mkToggle(pg,"Medusa Counter",function(on)
        medusaCounterEnabled=on
        _G.crashduelsMedusaCounterEnabled=on
        if on then if _G.crashduelsSetupMedusa then _G.crashduelsSetupMedusa(LP.Character) end else if _G.crashduelsStopMedusaCounter then _G.crashduelsStopMedusaCounter() end end
        saveConfig()
    end)

    do
        local row=mkRow(pg,32)
        mkLabel(row,"Safe Mode")
        local pill=Instance.new("Frame",row)
        pill.Size=UDim2.new(0,32 * finalScale,0,16 * finalScale)
        pill.Position=UDim2.new(1,-38 * finalScale,0.5,-8 * finalScale)
        pill.BackgroundColor3=OFF_COLOR
        pill.BackgroundTransparency=0.1
        pill.BorderSizePixel=0
        pill.ZIndex=9
        Instance.new("UICorner",pill).CornerRadius=UDim.new(1,0)
        local dot=Instance.new("Frame",pill)
        dot.Size=UDim2.new(0,9 * finalScale,0,9 * finalScale)
        dot.Position=UDim2.new(0,2 * finalScale,0.5,-4.5 * finalScale)
        dot.BackgroundColor3=GRAY
        dot.BorderSizePixel=0
        dot.ZIndex=10
        Instance.new("UICorner",dot).CornerRadius=UDim.new(1,0)
        local on=false
        local function sv(s) on=s;animPill(pill,dot,s) end
        antiKickSetVisual=sv
        local clk=Instance.new("TextButton",pill)
        clk.Size=UDim2.new(1,0,1,0)
        clk.BackgroundTransparency=1
        clk.Text=""
        clk.ZIndex=11
        clk.Activated:Connect(function()
            on=not on
            sv(on)
            antiKickEnabled=on
            if on then enableAntiKick() else disableAntiKick() end
            saveConfig()
        end)
    end

    do
        local function addIntegratedToggle(label, key)
            local row=mkRow(pg,32)
            mkLabel(row,label)
            local pill=Instance.new("Frame",row)
            pill.Size=UDim2.new(0,32 * finalScale,0,16 * finalScale)
            pill.Position=UDim2.new(1,-38 * finalScale,0.5,-8 * finalScale)
            pill.BackgroundColor3=OFF_COLOR
            pill.BackgroundTransparency=0.1
            pill.BorderSizePixel=0
            pill.ZIndex=9
            Instance.new("UICorner",pill).CornerRadius=UDim.new(1,0)
            local dot=Instance.new("Frame",pill)
            dot.Size=UDim2.new(0,9 * finalScale,0,9 * finalScale)
            dot.Position=UDim2.new(0,2 * finalScale,0.5,-4.5 * finalScale)
            dot.BackgroundColor3=GRAY
            dot.BorderSizePixel=0
            dot.ZIndex=10
            Instance.new("UICorner",dot).CornerRadius=UDim.new(1,0)
            local on=_G.crashduelsTests[key] == true
            local function sv(v) on=v;animPill(pill,dot,v) end
            sv(on)
            local clk=Instance.new("TextButton",pill)
            clk.Size=UDim2.new(1,0,1,0)
            clk.BackgroundTransparency=1
            clk.Text=""
            clk.ZIndex=11
            clk.Activated:Connect(function()
                on=not on
                sv(on)
                _G.crashduelsTests[key]=on
                applyIntegratedTest(key,on)
                saveConfig()
            end)
        end
        addIntegratedToggle("Anti Die","test1")
    end

    local tpBatRowRef
    do
        local row=mkRow(pg,32)
        tpBatRowRef=row
        mkLabel(row,"TP Bat")
        -- TP Bat version selector is placed inside the expandable options panel
        -- so the main TP Bat row has only one arrow (the expand/collapse control).
        local tpBatKeyButton=mkKBButton(row,KB.TPBat,function() saveConfig() end)
        tpBatKeyButton.Size=UDim2.new(0,42*finalScale,0,23*finalScale)
        tpBatKeyButton.Position=UDim2.new(1,-50*finalScale,0.5,-11.5*finalScale)
        tpBatKeyButton.TextSize=math.max(8,9*finalScale)
    end

    do
        -- Aimbot Version: V1/V2 are the existing implementations; V3/V4 are ported from SleepyDuels.
        local row=mkRow(aimbotOptionsPanel,38)
        local versionTitle=mkLabel(row,"Aimbot Version")
        versionTitle.Size=UDim2.new(0,100*finalScale,1,0)

        local function makeAimbotModeButton(parent,text,modeName,x)
            local btn=Instance.new("TextButton",parent)
            btn.Size=UDim2.new(0,45*finalScale,0,23*finalScale)
            btn.Position=UDim2.new(1,x*finalScale,0.5,-11.5*finalScale)
            btn.BackgroundColor3=OFF_COLOR
            btn.BackgroundTransparency=0.1
            btn.BorderSizePixel=0
            btn.Text=text
            btn.TextColor3=GRAY
            btn.Font=Enum.Font.GothamBold
            btn.TextSize=math.max(8,11*finalScale)
            btn.ZIndex=10
            btn.AutoButtonColor=false
            Instance.new("UICorner",btn).CornerRadius=UDim.new(0,5)

            btn.Activated:Connect(function()
                aimbotMode=modeName
                _G.crashduelsAimbotSelectedVersion=modeName
                if setAimbotModeVisual then setAimbotModeVisual(modeName) end
                -- Save the selected version in a dedicated file so another config writer
                -- cannot overwrite it with an older Aimbot selection.
                pcall(function()
                    if type(writefile)=="function" then
                        writefile("Crash Duels_AimbotVersion.txt", modeName)
                    end
                end)
                if autoBatEnabled then
                    stopBatAimbot()
                    task.wait()
                    startBatAimbot()
                end
                saveConfig()
            end)

            return btn
        end

        _G.crashduelsAimbotV1Btn=makeAimbotModeButton(row,"V1","V1",-196)
        _G.crashduelsAimbotV2Btn=makeAimbotModeButton(row,"V2","V2",-147)
        _G.crashduelsAimbotV3Btn=makeAimbotModeButton(row,"V3","V3",-98)
        _G.crashduelsAimbotV4Btn=makeAimbotModeButton(row,"V4","V4",-49)

        setAimbotModeVisual=function(modeName)
            for _, item in ipairs({
                {"V1",_G.crashduelsAimbotV1Btn},
                {"V2",_G.crashduelsAimbotV2Btn},
                {"V3",_G.crashduelsAimbotV3Btn},
                {"V4",_G.crashduelsAimbotV4Btn},
            }) do
                local mode, button = item[1], item[2]
                if button then
                    button.BackgroundColor3=(modeName==mode) and ACCENT_DARK or OFF_COLOR
                    button.TextColor3=(modeName==mode) and WHITE or GRAY
                end
            end
        end

        setAimbotModeVisual(aimbotMode)
    end

    do
        -- Aimbot Mode: Normal/Bypass is used by the Adapt V1 implementation.
        local row=mkRow(aimbotOptionsPanel,38)
        local modeTitle=mkLabel(row,"Aimbot Mode")
        modeTitle.Size=UDim2.new(0,105*finalScale,1,0)

        local function makeAimbotVersionButton(parent,text,modeName,x)
            local btn=Instance.new("TextButton",parent)
            btn.Size=UDim2.new(0,76*finalScale,0,23*finalScale)
            btn.Position=UDim2.new(1,x*finalScale,0.5,-11.5*finalScale)
            btn.BackgroundColor3=OFF_COLOR
            btn.BackgroundTransparency=0.1
            btn.BorderSizePixel=0
            btn.Text=text
            btn.TextColor3=GRAY
            btn.Font=Enum.Font.GothamBold
            btn.TextSize=math.max(8,10*finalScale)
            btn.ZIndex=10
            btn.AutoButtonColor=false
            Instance.new("UICorner",btn).CornerRadius=UDim.new(0,5)

            btn.Activated:Connect(function()
                aimbotVersion=modeName
                _G.crashduelsAimbotMode=aimbotVersion
                if setAimbotVersionVisual then setAimbotVersionVisual(modeName) end

                if autoBatEnabled then
                    stopBatAimbot()
                    task.wait()
                    startBatAimbot()
                end

                saveConfig()
            end)

            return btn
        end

        _G.crashduelsAimbotNormalBtn=makeAimbotVersionButton(row,"Normal","Normal",-160)
        _G.crashduelsAimbotBypassBtn=makeAimbotVersionButton(row,"Bypass","Bypass",-78)

        setAimbotVersionVisual=function(modeName)
            local bn=_G.crashduelsAimbotNormalBtn
            local bb=_G.crashduelsAimbotBypassBtn

            if bn then
                bn.BackgroundColor3=(modeName=="Normal") and ACCENT_DARK or OFF_COLOR
                bn.TextColor3=(modeName=="Normal") and WHITE or GRAY
            end

            if bb then
                bb.BackgroundColor3=(modeName=="Bypass") and ACCENT_DARK or OFF_COLOR
                bb.TextColor3=(modeName=="Bypass") and WHITE or GRAY
            end
        end

        setAimbotVersionVisual(aimbotVersion)
    end

    do
        local speedBox=mkBoxRow(aimbotOptionsPanel,"Aimbot Speed",aimbotSpeed,function(v)
            aimbotSpeed=math.clamp(tonumber(v) or 58,1,200)
            _G.crashduelsAimbotSpeed=aimbotSpeed
            saveConfig()
        end)
        if speedBox then
            speedBox.Text=tostring(aimbotSpeed)
            _G.crashduelsAimbotSpeedBox=speedBox
        end
    end

    do
        local tpBatOptionsPanel=Instance.new("Frame",pg)
        tpBatOptionsPanel.Name="TPBatOptions"
        tpBatOptionsPanel.Size=UDim2.new(1,0,0,0)
        tpBatOptionsPanel.AutomaticSize=Enum.AutomaticSize.Y
        tpBatOptionsPanel.BackgroundTransparency=1
        tpBatOptionsPanel.BorderSizePixel=0
        tpBatOptionsPanel.Visible=false
        if tpBatRowRef then tpBatOptionsPanel.LayoutOrder=tpBatRowRef.LayoutOrder+3 end
        local tpBatOptionsLayout=Instance.new("UIListLayout",tpBatOptionsPanel)
        tpBatOptionsLayout.SortOrder=Enum.SortOrder.LayoutOrder
        tpBatOptionsLayout.Padding=UDim.new(0,2*finalScale)

        -- Version dropdown lives inside the same expandable panel as Dist and Spam Jump.
        local tpBatVersionRow=mkRow(tpBatOptionsPanel,32)
        mkLabel(tpBatVersionRow,"TP Bat Version")
        local refreshTPBatDropdown, tpBatDropdownPanel = makeDropdownOnRow(
            tpBatOptionsPanel,tpBatVersionRow,{"V1","V2","V3"},
            function() return tpBatMode end,
            function(modeName) selectTPBatMode(modeName);saveConfig() end,
            {valueX=-42,arrowX=-8})
        setRowOrder(tpBatVersionRow,1)
        if tpBatDropdownPanel then tpBatDropdownPanel.LayoutOrder=3 end
        setTpBatModeVisual=function()
            if refreshTPBatDropdown then refreshTPBatDropdown() end
        end
        if setTpBatModeVisual then setTpBatModeVisual(tpBatMode) end

        local distBox = mkBoxRow(tpBatOptionsPanel,"Dist",tpBatDist,function(v)
            tpBatDist = math.clamp(tonumber(v) or 3,0,3000)
            if _G.crashduelsTPBatSetDist then
                pcall(_G.crashduelsTPBatSetDist,tpBatDist)
            end
            saveConfig()
        end)

        mkToggle(tpBatOptionsPanel,"Spam Jump While TP",function(on)
            tpBatSpamJump = on == true
            if _G.crashduelsTPBatSetSpamJump then
                pcall(_G.crashduelsTPBatSetSpamJump,tpBatSpamJump)
            end
            saveConfig()
        end)(tpBatSpamJump)

        if tpBatRowRef then
            local tpBatArrow=Instance.new("TextButton",tpBatRowRef)
            tpBatArrow.Name="TPBatOptionsArrow"
            tpBatArrow.Size=UDim2.new(0,22*finalScale,0,22*finalScale)
            tpBatArrow.Position=UDim2.new(1,-82*finalScale,0.5,-11*finalScale)
            tpBatArrow.BackgroundColor3=OFF_COLOR
            tpBatArrow.BackgroundTransparency=0.08
            tpBatArrow.BorderSizePixel=0
            tpBatArrow.Text="›"
            tpBatArrow.TextColor3=ACCENT_LIGHT
            tpBatArrow.Font=Enum.Font.GothamBlack
            tpBatArrow.TextSize=math.max(12,16*finalScale)
            tpBatArrow.ZIndex=12
            tpBatArrow.AutoButtonColor=false
            Instance.new("UICorner",tpBatArrow).CornerRadius=UDim.new(0,6)
            addControlEffects(tpBatArrow,{thickness=0.8,transparency=0.35})
            tpBatArrow.Activated:Connect(function()
                tpBatOptionsPanel.Visible=not tpBatOptionsPanel.Visible
                tpBatArrow.Text=tpBatOptionsPanel.Visible and "⌄" or "›"
            end)
        end

        _G.crashduelsTPBatDistBox = distBox
    end


loadstring([==[
-- =============================================================================
-- [KAWATAN SKIN CHANGER - FULL WORKING VERSION]
-- =============================================================================

local PlayersService = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")

local localPlayer = PlayersService.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local service = PlayersService

-- =============================================================================
-- [SKIN SETS]
-- =============================================================================
local kawatanSkinSets = {
    PURPLE = {
        hats = "1744060292,439945661,1125510,1029025",
        hair = "",
        headless = true,
        korblox = "Right",
        accessories = {
            1744060292, 439945661, 1125510, 1029025,
            11748356, 8465506143, 11444217173,
        },
        clothing = { 7424637509, 7689651773 },
        bodyColor = Color3.fromRGB(120, 80, 200),
    },
    BLUE = {
        hats = "74891470",
        hair = "16630147,6346833550,6594911228,6594919952,6823338112,7097747842",
        headless = true,
        korblox = "Right",
        accessories = {
            74891470, 16630147, 6346833550, 6594911228,
            6594919952, 6823338112, 7097747842,
        },
        clothing = { 18423061209, 18423154566 },
        bodyColor = Color3.fromRGB(60, 130, 220),
    },
    RED = {
        hats = "215718515,439945661",
        hair = "7183785281",
        headless = true,
        korblox = "Right",
        accessories = { 215718515, 439945661, 7183785281 },
        clothing = { 15998365201, 7689651773 },
        bodyColor = Color3.fromRGB(200, 60, 60),
    },
    BLACK = {
        hats = "10159600649,439946249,17798262442,92482095662016",
        hair = "139101716417676",
        headless = true,
        korblox = "Right",
        accessories = {
            10159600649, 439946249, 17798262442,
            92482095662016, 139101716417676, 12490213797,
        },
        clothing = { 18766106994, 13925390578 },
        bodyColor = Color3.fromRGB(40, 40, 45),
    },
    GREEN = {
        hats = "553970961,1744060292",
        hair = "93268856876777",
        headless = true,
        korblox = "Right",
        accessories = { 553970961, 1744060292, 93268856876777 },
        clothing = { 9478068776, 6348682339 },
        bodyColor = Color3.fromRGB(70, 180, 90),
    },
    WHITE = {
        hats = "74891470,215718515,439945661,1016143686,1744060292,10159600649,89012651581593,88365652378427",
        hair = "126447390530523",
        headless = true,
        korblox = "Right",
        accessories = {
            74891470, 215718515, 439945661, 1016143686,
            1744060292, 10159600649, 89012651581593, 126447390530523,
        },
        clothing = { 88032876921227, 108259950755144 },
        bodyColor = Color3.fromRGB(240, 240, 245),
    },
}

_G._KawatanSkinSets = kawatanSkinSets
_G._KawatanSkinSetOrder = { "PURPLE", "BLUE", "RED", "BLACK", "GREEN", "WHITE" }

do
    local savedSkin = _G.crashduelsSavedCfg and _G.crashduelsSavedCfg.skinsPack
    if type(savedSkin)=="string" and kawatanSkinSets[savedSkin] then
        _G._KawatanSkinColor = savedSkin
    else
        _G._KawatanSkinColor = _G._KawatanSkinColor or "PURPLE"
    end
end

_G._RaVeKorbloxMode = _G._RaVeKorbloxMode or "Off"
_G._VlonEStandaloneHeadless = _G._VlonEStandaloneHeadless or false

local function registerConnection()
    return kawatanSkinSets[_G._KawatanSkinColor or "PURPLE"] or kawatanSkinSets.PURPLE
end

_G._RaVeTheme = _G._RaVeTheme or {
    bg = Color3.fromRGB(5, 7, 12),
    card = Color3.fromRGB(11, 15, 24),
    chip = Color3.fromRGB(16, 24, 33),
    line = Color3.fromRGB(26, 34, 42),
    accent = Color3.fromRGB(255, 119, 42),
    text = Color3.fromRGB(234, 240, 255),
    dim = Color3.fromRGB(110, 140, 172),
    danger = Color3.fromRGB(166, 64, 22),
    good = Color3.fromRGB(255, 145, 75),
}

local theme = _G._RaVeTheme

-- =============================================================================
-- [ACCESSORY MAP & HELPERS]
-- =============================================================================
local accessoryTypeMap = {
    [8]="HatAccessory",[41]="HairAccessory",[42]="FaceAccessory",
    [43]="NeckAccessory",[44]="ShouldersAccessory",[45]="FrontAccessory",
    [46]="BackAccessory",[47]="WaistAccessory",[64]="TShirtAccessory",
    [65]="ShirtAccessory",[66]="PantsAccessory",[67]="JacketAccessory",
    [68]="SweaterAccessory",[69]="ShortsAccessory",[70]="LeftShoeAccessory",
    [71]="RightShoeAccessory",[72]="DressSkirtAccessory",
}

local function attachAccessory(parent, humanoid, accessory)
    if not accessory or not accessory:IsA("Accessory") then return false end
    accessory:SetAttribute("_VlonESkin", true)
    pcall(function() humanoid:AddAccessory(accessory) end)
    if accessory.Parent ~= parent then accessory.Parent = parent end

    local handle = accessory:FindFirstChild("Handle")
    if not handle or not handle:IsA("BasePart") then return accessory.Parent == parent end
    if handle:FindFirstChild("AccessoryWeld") then return true end

    local attachment = handle:FindFirstChildWhichIsA("Attachment")
    if not attachment then return accessory.Parent == parent end

    local targetAttachment = nil
    for _, d in ipairs(parent:GetDescendants()) do
        if d:IsA("Attachment") and d.Name == attachment.Name and not d:IsDescendantOf(accessory) then
            targetAttachment = d
            break
        end
    end

    local targetPart = targetAttachment and targetAttachment.Parent
    if targetPart and targetPart:IsA("BasePart") then
        handle.Anchored = false
        handle.CanCollide = false
        handle.CanTouch = false
        handle.CanQuery = false
        handle.Massless = true
        handle.CFrame = targetPart.CFrame * targetAttachment.CFrame * attachment.CFrame:Inverse()
        local weld = Instance.new("WeldConstraint")
        weld.Name = "VlonEAccessoryWeld"
        weld.Part0 = targetPart
        weld.Part1 = handle
        weld.Parent = handle
    end
    return true
end

local function applyHatHair(parent, humanoid, skinSet)
    local desc = Instance.new("HumanoidDescription")
    desc.HatAccessory = skinSet.hats or ""
    local model = nil
    pcall(function()
        model = service:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
    end)
    if not model then
        pcall(function()
            model = service:CreateHumanoidModelFromDescriptionAsync(desc, Enum.HumanoidRigType.R15)
        end)
    end
    desc:Destroy()
    if not model then return false end
    local applied = false
    for _, child in ipairs(model:GetChildren()) do
        if child:IsA("Accessory") and not parent:FindFirstChild(child.Name) then
            if attachAccessory(parent, humanoid, child:Clone()) then applied = true end
        end
    end
    model:Destroy()
    return applied
end

local function applyClothingToDesc(desc, assetId)
    local ok, info = pcall(function()
        return MarketplaceService:GetProductInfo(assetId, Enum.InfoType.Asset)
    end)
    if not ok or not info then return false end
    local t = tonumber(info.AssetTypeId)
    if t == 11 then desc.Shirt = assetId return true end
    if t == 12 then desc.Pants = assetId return true end
    if t == 2  then desc.GraphicTShirt = assetId return true end
    local prop = accessoryTypeMap[t]
    if not prop then return false end
    local current = tostring(desc[prop] or "")
    desc[prop] = (current == "" and tostring(assetId)) or (current .. "," .. tostring(assetId))
    return true
end

-- =============================================================================
-- [KORBLOX]
-- =============================================================================
local korbloxAssets = {
    ["Left Leg"] = {
        id = "rbxassetid://139607673",
        targetBodyPart = "LeftUpperLeg",
        partsToHide = { "LeftUpperLeg", "LeftLowerLeg", "LeftFoot" },
        scale = Vector3.new(1,1,1),
        offset = CFrame.new(0,0,0),
    },
    ["Right Leg"] = {
        id = "rbxassetid://139607718",
        targetBodyPart = "RightUpperLeg",
        partsToHide = { "RightUpperLeg", "RightLowerLeg", "RightFoot" },
        scale = Vector3.new(1,1,1),
        offset = CFrame.new(0,0,0),
    },
}
_G._RaVeKorbloxAssets = korbloxAssets

local function clearKorblox()
    local character = localPlayer.Character
    if not character then return end
    for _, name in ipairs({ "Korblox_LeftLeg","Korblox_RightLeg","RaVeKorblox_Left","RaVeKorblox_Right" }) do
        local obj = character:FindFirstChild(name)
        if obj then pcall(function() obj:Destroy() end) end
    end
    for _, name in ipairs({
        "LeftUpperLeg","LeftLowerLeg","LeftFoot",
        "RightUpperLeg","RightLowerLeg","RightFoot",
    }) do
        local part = character:FindFirstChild(name)
        if part and part:IsA("BasePart") then
            part.Transparency = 0
            part.LocalTransparencyModifier = 0
        end
    end
end

local function attachKorblox(legName)
    local assetData = korbloxAssets[legName]
    local character = localPlayer.Character
    if not assetData or not character then return false end
    local targetPart = character:FindFirstChild(assetData.targetBodyPart)
    if not targetPart then return false end

    local existing = character:FindFirstChild("Korblox_" .. legName:gsub("%s+",""))
    if existing then existing:Destroy() end

    for _, partName in ipairs(assetData.partsToHide) do
        local part = character:FindFirstChild(partName)
        if part and part:IsA("BasePart") then part.Transparency = 1 end
    end

    local ok, objs = pcall(function() return game:GetObjects(assetData.id) end)
    if not ok or not objs or #objs == 0 then return false end
    local model = objs[1]
    model.Name = "Korblox_" .. legName:gsub("%s+","")
    local meshPart = model:IsA("BasePart") and model or model:FindFirstChildWhichIsA("BasePart", true)
    if not meshPart then
        pcall(function() model:Destroy() end)
        return false
    end
    meshPart.Size = meshPart.Size * assetData.scale
    meshPart.CanCollide = false
    meshPart.CanTouch = false
    meshPart.CanQuery = false
    meshPart.Massless = true
    meshPart.CFrame = targetPart.CFrame * assetData.offset
    local weld = Instance.new("WeldConstraint")
    weld.Part0 = targetPart
    weld.Part1 = meshPart
    weld.Parent = meshPart
    model.Parent = character
    return true
end

local function applyKorblox(mode)
    mode = (mode == "Left" or mode == "Right" or mode == "Both") and mode or "Off"
    _G._RaVeKorbloxMode = mode
    clearKorblox()
    if mode == "Left" or mode == "Both" then pcall(attachKorblox, "Left Leg") end
    if mode == "Right" or mode == "Both" then pcall(attachKorblox, "Right Leg") end
end

_G._RaVeApplyKorblox = applyKorblox
_G._RaVeClearKorblox = clearKorblox

-- =============================================================================
-- [HEADLESS]
-- =============================================================================
local function setHeadless(character, headless)
    local head = character and character:FindFirstChild("Head")
    if not head then return end
    local t = headless and 1 or 0
    head.Transparency = t
    head.LocalTransparencyModifier = t
    for _, child in ipairs(head:GetChildren()) do
        if child:IsA("Decal") or child:IsA("Texture") or child:IsA("BasePart") then
            child.Transparency = t
            if child:IsA("BasePart") then child.LocalTransparencyModifier = t end
        end
    end
end
_G._KawatanSetHeadless = setHeadless

-- =============================================================================
-- [SKIN STATE]
-- =============================================================================
local skinState = {
    enabled = false,
    charConnCache = setmetatable({}, { __mode = "k" }),
    originalDesc = setmetatable({}, { __mode = "k" }),
    currentToken = 0,
}

local function clearSkinAttachments(character)
    if not character then return end
    for _, d in ipairs(character:GetDescendants()) do
        if d:GetAttribute("_VlonESkin") then
            pcall(function() d:Destroy() end)
        end
    end
end

local function resetBodyTransparency(character)
    if not character then return end
    for _, partName in ipairs({
        "UpperTorso","LowerTorso",
        "LeftUpperArm","LeftLowerArm","LeftHand",
        "RightUpperArm","RightLowerArm","RightHand",
        "LeftUpperLeg","LeftLowerLeg","LeftFoot",
        "RightUpperLeg","RightLowerLeg","RightFoot",
    }) do
        local part = character:FindFirstChild(partName)
        if part and part:IsA("BasePart") then
            part.Transparency = 0
            part.LocalTransparencyModifier = 0
        end
    end
end

local function applySkinColor(character, color)
    character = character or localPlayer.Character
    if not character or not color then return end
    for _, d in ipairs(character:GetDescendants()) do
        if d:IsA("BasePart") then
            local parent = d
            local isSkinPart = false
            while parent and parent ~= character do
                if parent:GetAttribute("_VlonESkin") then isSkinPart = true break end
                parent = parent.Parent
            end
            if isSkinPart then d.Color = color end
        end
    end
end

-- =============================================================================
-- [BUILD DESCRIPTION]
-- =============================================================================
local function buildSetDescription(setName)
    local skinSet = kawatanSkinSets[setName]
    if not skinSet then return nil end

    local appliedDesc = nil
    pcall(function()
        local h = localPlayer.Character and localPlayer.Character:FindFirstChildOfClass("Humanoid")
        if h then appliedDesc = h:GetAppliedDescription() end
    end)

    local needsDefault = not appliedDesc
    if needsDefault then
        pcall(function()
            appliedDesc = service:GetHumanoidDescriptionFromUserId(localPlayer.UserId)
        end)
    end

    local clone = appliedDesc and appliedDesc:Clone() or Instance.new("HumanoidDescription")

    if needsDefault then
        local skinColor = Color3.fromRGB(204, 142, 105)
        for _, prop in ipairs({
            "HeadColor","TorsoColor","LeftArmColor",
            "RightArmColor","LeftLegColor","RightLegColor",
        }) do
            pcall(function() clone[prop] = skinColor end)
        end
    end

    for _, prop in ipairs({
        "HatAccessory","HairAccessory","FaceAccessory",
        "NeckAccessory","ShouldersAccessory","FrontAccessory",
        "BackAccessory","WaistAccessory","ShirtAccessory",
        "PantsAccessory","JacketAccessory","SweaterAccessory",
        "ShortsAccessory","TShirtAccessory","DressSkirtAccessory",
    }) do
        pcall(function() clone[prop] = "" end)
    end
    pcall(function() clone.Shirt = 0 end)
    pcall(function() clone.Pants = 0 end)
    pcall(function() clone.GraphicTShirt = 0 end)

    pcall(function()
        clone.HatAccessory = skinSet.hats or ""
        clone.HairAccessory = skinSet.hair or ""
    end)

    for _, id in ipairs(skinSet.accessories or {}) do
        pcall(applyClothingToDesc, clone, id)
    end
    for _, id in ipairs(skinSet.clothing or {}) do
        pcall(applyClothingToDesc, clone, id)
    end

    return clone
end
_G._KawatanBuildSetDescription = buildSetDescription

-- =============================================================================
-- [APPLY / REMOVE]
-- =============================================================================
local function ensureSkinClothing(character, skinSet)
    if not character or not skinSet then return end
    local function applyOne(assetId, className, templateProp)
        local ok, info = pcall(function()
            return MarketplaceService:GetProductInfo(assetId, Enum.InfoType.Asset)
        end)
        if not ok or not info then return end
        local typeId = tonumber(info.AssetTypeId)
        if (className == "Shirt" and typeId ~= 11) or (className == "Pants" and typeId ~= 12) then
            return
        end

        local obj = character:FindFirstChildOfClass(className)
        if not obj then
            obj = Instance.new(className)
            obj.Name = className
            obj.Parent = character
        end
        obj:SetAttribute("_VlonESkin", true)
        pcall(function()
            obj[templateProp] = "rbxassetid://" .. tostring(assetId)
        end)
    end

    for _, assetId in ipairs(skinSet.clothing or {}) do
        applyOne(assetId, "Shirt", "ShirtTemplate")
        applyOne(assetId, "Pants", "PantsTemplate")
    end
end

local function bindSkinClothingGuard(character, skinSet)
    if not character or not skinSet then return end
    if skinState.clothingGuard and skinState.clothingGuard.character == character then return end
    if skinState.clothingGuard then
        pcall(function() if skinState.clothingGuard.added then skinState.clothingGuard.added:Disconnect() end end)
        pcall(function() if skinState.clothingGuard.removed then skinState.clothingGuard.removed:Disconnect() end end)
    end
    local guard={character=character,restoring=false,added=nil,removed=nil}
    skinState.clothingGuard=guard
    local desired={}
    local function capture()
        local sh=character:FindFirstChildOfClass("Shirt")
        local pa=character:FindFirstChildOfClass("Pants")
        if sh and sh.ShirtTemplate and sh.ShirtTemplate~="" then desired.shirt=sh.ShirtTemplate end
        if pa and pa.PantsTemplate and pa.PantsTemplate~="" then desired.pants=pa.PantsTemplate end
    end
    capture()
    local function restore()
        if guard.restoring or not skinState.enabled or not character.Parent then return end
        guard.restoring=true
        task.defer(function()
            if skinState.enabled and character.Parent then
                ensureSkinClothing(character,skinSet)
                if desired.shirt then
                    local sh=character:FindFirstChildOfClass("Shirt") or Instance.new("Shirt")
                    sh.Name="Shirt"; sh:SetAttribute("_VlonESkin",true); sh.ShirtTemplate=desired.shirt; sh.Parent=character
                end
                if desired.pants then
                    local pa=character:FindFirstChildOfClass("Pants") or Instance.new("Pants")
                    pa.Name="Pants"; pa:SetAttribute("_VlonESkin",true); pa.PantsTemplate=desired.pants; pa.Parent=character
                end
            end
            guard.restoring=false
        end)
    end
    guard.added=character.ChildAdded:Connect(function(child)
        if not skinState.enabled then return end
        if child:IsA("Shirt") and desired.shirt then
            task.defer(function() if child.Parent then child:SetAttribute("_VlonESkin",true); child.ShirtTemplate=desired.shirt end end)
        elseif child:IsA("Pants") and desired.pants then
            task.defer(function() if child.Parent then child:SetAttribute("_VlonESkin",true); child.PantsTemplate=desired.pants end end)
        end
    end)
    guard.removed=character.ChildRemoved:Connect(function(child)
        if child:IsA("Shirt") or child:IsA("Pants") then task.defer(restore) end
    end)
    task.spawn(function()
        while skinState.enabled and character.Parent and skinState.clothingGuard==guard do
            restore(); task.wait(0.75)
        end
    end)
end

local function applySkin(character)
    character = character or localPlayer.Character
    if not character then return false end
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if not humanoid then return false end

    skinState.currentToken += 1
    local token = skinState.currentToken

    clearSkinAttachments(character)
    resetBodyTransparency(character)

    local desc = nil
    pcall(function() desc = humanoid:GetAppliedDescription() end)
    if desc and not skinState.originalDesc[character] then
        skinState.originalDesc[character] = desc:Clone()
    end

    for _, child in ipairs(character:GetChildren()) do
        if child:IsA("Accessory") or child:IsA("Accoutrement") then
            pcall(function() child:Destroy() end)
        end
    end

    if skinState.charConnCache[character] then
        skinState.charConnCache[character]:Disconnect()
    end
    skinState.charConnCache[character] = character.ChildAdded:Connect(function(child)
        if not skinState.enabled then return end
        if not (child:IsA("Accessory") or child:IsA("Accoutrement")) then return end
        task.defer(function()
            if not child.Parent or child:GetAttribute("_VlonESkin") then return end
            pcall(function() child:Destroy() end)
        end)
    end)

    local setData = registerConnection()

    if desc then
        local clone = desc:Clone()
        for _, prop in ipairs({
            "HatAccessory","HairAccessory","FaceAccessory",
            "NeckAccessory","ShouldersAccessory","FrontAccessory",
            "BackAccessory","WaistAccessory","ShirtAccessory",
            "PantsAccessory","JacketAccessory","SweaterAccessory",
            "ShortsAccessory","TShirtAccessory","DressSkirtAccessory",
        }) do
            pcall(function() clone[prop] = "" end)
        end
        pcall(function() clone.Shirt = 0 end)
        pcall(function() clone.Pants = 0 end)
        pcall(function() clone.GraphicTShirt = 0 end)
        pcall(function()
            clone.HatAccessory = setData.hats or ""
            clone.HairAccessory = setData.hair or ""
        end)
        for _, id in ipairs(setData.clothing or {}) do
            pcall(applyClothingToDesc, clone, id)
        end
        pcall(function() humanoid:ApplyDescription(clone) end)
    end

    task.wait()
    if token ~= skinState.currentToken or not character.Parent then return false end

    for _, assetId in ipairs(setData.accessories or {}) do
        task.spawn(function()
            local ok, objs = pcall(function()
                return game:GetObjects("rbxassetid://" .. tostring(assetId))
            end)
            if not ok or type(objs) ~= "table" or #objs == 0 then
                local iok, model = pcall(function()
                    return game:GetService("InsertService"):LoadAsset(assetId)
                end)
                if iok and model then objs = { model } end
            end
            if not objs then return end
            for _, obj in ipairs(objs) do
                local accs = {}
                if obj:IsA("Accessory") or obj:IsA("Shirt") or obj:IsA("Pants") or obj:IsA("ShirtGraphic") then
                    table.insert(accs, obj)
                else
                    for _, d in ipairs(obj:GetDescendants()) do
                        if d:IsA("Accessory") or d:IsA("Shirt") or d:IsA("Pants") or d:IsA("ShirtGraphic") then
                            table.insert(accs, d)
                        end
                    end
                end
                for _, item in ipairs(accs) do
                    local clone = item:Clone()
                    clone:SetAttribute("_VlonESkin", true)
                    if clone:IsA("Accessory") then
                        attachAccessory(character, humanoid, clone)
                    else
                        for _, c in ipairs(character:GetChildren()) do
                            if c.ClassName == clone.ClassName then c:Destroy() end
                        end
                        clone.Parent = character
                    end
                end
                pcall(function() obj:Destroy() end)
            end
        end)
    end

    pcall(applyHatHair, character, humanoid, setData)

    task.delay(0.12, function()
        if character.Parent then
            ensureSkinClothing(character, setData)
            bindSkinClothingGuard(character, setData)
            applySkinColor(character, setData.bodyColor or Color3.fromRGB(255,255,255))
        end
    end)

    -- Roblox can rebuild the character appearance shortly after ApplyDescription.
    -- Re-assert the selected skin clothing so the shirt/pants do not disappear.
    task.spawn(function()
        for _, delayTime in ipairs({0.35, 0.75, 1.25, 2.0}) do
            task.wait(delayTime)
            if token ~= skinState.currentToken or not character.Parent or not skinState.enabled then
                return
            end
            pcall(function()
                ensureSkinClothing(character, setData)
            end)
        end
    end)

    setHeadless(character, setData.headless ~= false or _G._VlonEStandaloneHeadless == true)

    local korblox = setData.korblox or "Right"
    if _G._KawatanKorbloxUserSet then
        korblox = _G._RaVeKorbloxMode or korblox
    end
    _G._RaVeKorbloxMode = korblox
    pcall(applyKorblox, korblox)

    return true
end

local function removeSkin(character)
    if skinState.clothingGuard then
        pcall(function() if skinState.clothingGuard.added then skinState.clothingGuard.added:Disconnect() end end)
        pcall(function() if skinState.clothingGuard.removed then skinState.clothingGuard.removed:Disconnect() end end)
        skinState.clothingGuard=nil
    end
    skinState.currentToken += 1
    character = character or localPlayer.Character
    if not character then return end
    if skinState.charConnCache[character] then
        skinState.charConnCache[character]:Disconnect()
        skinState.charConnCache[character] = nil
    end
    clearSkinAttachments(character)
    resetBodyTransparency(character)
    pcall(clearKorblox)
    _G._RaVeKorbloxMode = "Off"
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    local original = skinState.originalDesc[character]
    if humanoid and original then
        pcall(function() humanoid:ApplyDescription(original:Clone()) end)
    end
    setHeadless(character, _G._VlonEStandaloneHeadless == true)
end

local safeConnect = function(signal, callback)
    local conn
    conn = signal:Connect(function(...)
        local ok, err = pcall(callback, ...)
        if not ok then
            warn("[SkinChanger]", err)
        end
    end)
    return conn
end

PlayersService.LocalPlayer.CharacterAdded:Connect(function(character)
    if not skinState.enabled then return end
    character:WaitForChild("Humanoid", 5)
    task.wait(0.2)
    if skinState.enabled then
        task.spawn(applySkin, character)
    end
end)

-- =============================================================================
-- [UI HELPERS]
-- =============================================================================
local function createInstance(className, props, children)
    local inst = Instance.new(className)
    props = props or {}
    for k, v in pairs(props) do
        inst[k] = v
    end
    for _, child in ipairs(children or {}) do
        child.Parent = inst
    end
    return inst
end

local function createCorner(radius)
    return createInstance("UICorner", { CornerRadius = UDim.new(0, radius) })
end

local function createStroke(color, thickness, transparency)
    return createInstance("UIStroke", {
        Color = color,
        Thickness = thickness or 1,
        Transparency = transparency or 0,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    })
end

local tweenInfo = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local function tweenElement(inst, tInfo, props)
    if typeof(inst) == "Instance" then
        TweenService:Create(inst, tInfo, props):Play()
    end
end

local function updateCharacterState()
    local kawatanAccent = _G._KawatanAccent
    local accent = kawatanAccent or (type(_G._RaVeTheme) == "table" and _G._RaVeTheme.accent)
    return accent or Color3.fromRGB(255, 174, 112)
end

-- حذف القديم
for _, container in ipairs({ game:GetService("CoreGui"), playerGui }) do
    if container then
        local old = container:FindFirstChild("KawatanAvatarCatalog")
        if old then pcall(function() old:Destroy() end) end
    end
end

-- =============================================================================
-- [AVATAR CATALOG UI]
-- =============================================================================
local item1 = createInstance("ScreenGui", {
    Name = "KawatanAvatarCatalog",
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    DisplayOrder = 100001,
})

pcall(function()
    item1.Parent = gethui and gethui() or game:GetService("CoreGui")
end)
if not item1.Parent then
    item1.Parent = localPlayer:WaitForChild("PlayerGui")
end
item1.Archivable = false

local stateFlag = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local calcVal1 = stateFlag and 250 or 350
local calcVal2 = stateFlag and 275 or 385
local calcVal3 = stateFlag and 72 or 102
local calcVal4 = stateFlag and 108 or 142
local calcVal5 = stateFlag and 2 or 4
local calcVal6 = stateFlag and 3 or 5

local TextButton = createInstance("TextButton", {
    Parent = item1,
    Name = "CatalogBackdrop",
    Size = UDim2.fromScale(1, 1),
    BackgroundColor3 = Color3.fromRGB(0, 0, 0),
    BackgroundTransparency = 1,
    Text = "",
    AutoButtonColor = false,
    BorderSizePixel = 0,
    Visible = false,
    ZIndex = 200,
})

local Frame = createInstance("Frame", {
    Parent = TextButton,
    Name = "CatalogPanel",
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(calcVal1, calcVal2),
    BackgroundColor3 = Color3.fromRGB(8, 8, 12),
    BorderSizePixel = 0,
    Active = true,
    ZIndex = 201,
}, { createCorner(14) })

local SkinBackground = createInstance("ImageLabel", {
    Parent = Frame, Name = "SelectedBackground",
    Size = UDim2.fromScale(1, 1), Position = UDim2.fromScale(0, 0),
    BackgroundTransparency = 1, Image = "", ImageTransparency = 0.18,
    ScaleType = Enum.ScaleType.Crop, BorderSizePixel = 0, ZIndex = 201,
}, { createCorner(14) })
Frame.BackgroundTransparency = 0.32

local item2 = createStroke(updateCharacterState(), 1.2, 0.55)
item2.Parent = Frame

local UIScale = createInstance("UIScale", { Parent = Frame, Scale = 1 })

createInstance("UIGradient", {
    Parent = Frame,
    Rotation = 35,
    Color = ColorSequence.new(Color3.fromRGB(8, 8, 12), Color3.fromRGB(13, 13, 19)),
})

local Frame2 = createInstance("Frame", {
    Parent = Frame,
    BackgroundTransparency = 1,
    Active = true,
    Position = UDim2.fromOffset(14, 8),
    Size = UDim2.new(1, -28, 0, 46),
    ZIndex = 202,
})

createInstance("TextLabel", {
    Parent = Frame2,
    Size = UDim2.new(1, -40, 0, 22),
    Position = UDim2.fromOffset(0, 2),
    BackgroundTransparency = 1,
    Text = "SKINS",
    Font = Enum.Font.GothamBlack,
    TextSize = stateFlag and 14 or 18,
    TextColor3 = Color3.fromRGB(245, 245, 250),
    TextXAlignment = Enum.TextXAlignment.Left,
    ZIndex = 203,
})

local TextLabel = createInstance("TextLabel", {
    Parent = Frame2,
    Size = UDim2.new(1, -40, 0, 12),
    Position = UDim2.fromOffset(0, 26),
    BackgroundTransparency = 1,
    Text = "SELECT A SKIN",
    Font = Enum.Font.GothamBold,
    TextSize = 9,
    TextColor3 = updateCharacterState(),
    TextXAlignment = Enum.TextXAlignment.Left,
    ZIndex = 203,
})

local TextButton2 = createInstance("TextButton", {
    Parent = Frame2,
    Name = "CloseCatalog",
    BackgroundTransparency = 1,
    Text = "×",
    TextSize = 20,
    TextColor3 = Color3.fromRGB(245, 245, 250),
    Font = Enum.Font.GothamMedium,
    AutoButtonColor = false,
    Position = UDim2.new(1, -30, 0, 2),
    Size = UDim2.fromOffset(10, 10),
    ZIndex = 204,
})

local ScrollingFrame = createInstance("ScrollingFrame", {
    Parent = Frame,
    Name = "SetCards",
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    Position = UDim2.fromOffset(14, 42),
    Size = UDim2.new(1, -28, 1, -72),
    CanvasSize = UDim2.new(),
    ScrollBarThickness = 0,
    ZIndex = 202,
})

createInstance("UIPadding", {
    Parent = ScrollingFrame,
    PaddingTop = UDim.new(0, 5),
    PaddingBottom = UDim.new(0, 5),
    PaddingLeft = UDim.new(0, 4),
    PaddingRight = UDim.new(0, 4),
})

local UIGridLayout = createInstance("UIGridLayout", {
    Parent = ScrollingFrame,
    CellSize = UDim2.fromOffset(calcVal3, calcVal4),
    CellPadding = UDim2.fromOffset(calcVal5, calcVal6),
    HorizontalAlignment = Enum.HorizontalAlignment.Center,
    SortOrder = Enum.SortOrder.LayoutOrder,
})

UIGridLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
    ScrollingFrame.CanvasSize = UDim2.fromOffset(0, UIGridLayout.AbsoluteContentSize.Y + 12)
end)

local dataTable = {}
local itemTable = {}
local checkFlag = false
local matchFlag = false
local extraFlag = false
local calcVal7 = 0
local kawatanRefreshGalleryCards = nil

local function executeAction(parent, arg)
    parent.PrimaryPart = parent:FindFirstChild("HumanoidRootPart") or parent.PrimaryPart

    for _, descendant in ipairs(parent:GetDescendants()) do
        if descendant:IsA("BasePart") then
            descendant.CanCollide = false
            descendant.CastShadow = false
        elseif descendant:IsA("Script") or descendant:IsA("LocalScript") then
            descendant:Destroy()
        end
    end

    if arg.headless ~= false then
        local head = parent:FindFirstChild("Head")
        if head then
            head.Transparency = 1
            for _, child in ipairs(head:GetChildren()) do
                if child:IsA("Decal") or child:IsA("Texture") then
                    child.Transparency = 1
                end
            end
        end
    end

    local korblox = arg.korblox or "Off"
    for _, loopElem in ipairs({ { "Left", "Left Leg" }, { "Right", "Right Leg" } }) do
        if korblox == "Both" or korblox == loopElem[1] then
            local raVeKorbloxAssets = korbloxAssets[loopElem[2]]
            local targetPart = raVeKorbloxAssets and parent:FindFirstChild(raVeKorbloxAssets.targetBodyPart)
            if targetPart then
                for _, loopSubChild in ipairs(raVeKorbloxAssets.partsToHide) do
                    local part = parent:FindFirstChild(loopSubChild)
                    if part and part:IsA("BasePart") then
                        part.Transparency = 1
                    end
                end
                local ok, result = pcall(function()
                    return game:GetObjects(raVeKorbloxAssets.id)
                end)
                local model = ok and result and result[1]
                local meshPart
                if model then
                    meshPart = model:IsA("BasePart") and model or model:FindFirstChildWhichIsA("BasePart", true)
                end
                if meshPart then
                    meshPart.CanCollide = false
                    meshPart.CastShadow = false
                    meshPart.CFrame = targetPart.CFrame * (raVeKorbloxAssets.offset or CFrame.new())
                    local weld = Instance.new("WeldConstraint")
                    weld.Part0 = targetPart
                    weld.Part1 = meshPart
                    weld.Parent = meshPart
                    meshPart.Parent = parent
                end
                if model and model ~= meshPart and model.Parent ~= parent then
                    pcall(function() model:Destroy() end)
                end
            end
        end
    end
end

local function disconnectHandler(arg)
    local rootPart = arg:FindFirstChild("HumanoidRootPart")
    if not rootPart then return end
    for _, child in ipairs(arg:GetChildren()) do
        if child:IsA("Accessory") then
            pcall(function()
                local handle = child:FindFirstChild("Handle")
                if not (handle and handle:IsA("BasePart")) then return end
                if (handle.Position - rootPart.Position).Magnitude <= 3 then return end
                local attachment = handle:FindFirstChildWhichIsA("Attachment")
                local targetAttachment = nil
                if attachment then
                    for _, descendant in ipairs(arg:GetDescendants()) do
                        if descendant:IsA("Attachment") and descendant.Name == attachment.Name and not descendant:IsDescendantOf(child) then
                            targetAttachment = descendant
                            break
                        end
                    end
                end
                local parent = targetAttachment and targetAttachment.Parent
                if parent and parent:IsA("BasePart") then
                    handle.CFrame = parent.CFrame * targetAttachment.CFrame * attachment.CFrame:Inverse()
                else
                    local head = arg:FindFirstChild("Head")
                    if head then handle.CFrame = head.CFrame end
                end
            end)
        end
    end
end

local function setupListener(setName, cardData)
    task.spawn(function()
        local desc = _G._KawatanBuildSetDescription(setName)
        if not desc then
            cardData.loading.Text = "N/A"
            return
        end
        local model = nil
        if not pcall(function()
            model = service:CreateHumanoidModelFromDescriptionAsync(desc, Enum.HumanoidRigType.R15)
        end) or not model then
            pcall(function()
                model = service:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
            end)
        end
        pcall(function() desc:Destroy() end)

        if not model then
            cardData.loading.Text = "N/A"
            return
        end

        pcall(executeAction, model, kawatanSkinSets[setName])
        model.Parent = cardData.world
        task.wait()
        pcall(disconnectHandler, model)

        for _, descendant in ipairs(model:GetDescendants()) do
            if descendant:IsA("BasePart") then
                descendant.Anchored = true
            end
        end
        pcall(function() model:PivotTo(CFrame.new()) end)
        cardData.shot.rig = model
        cardData.loading.Visible = false
    end)
end

--  الإصلاح الأهم: تطبيق السكن فعلياً عند الاختيار
local function processInput(kawatanSkinColor)
    _G._KawatanSkinColor = kawatanSkinColor

    if _G.crashduelsSaveConfig then
        pcall(_G.crashduelsSaveConfig)
    end

    if kawatanRefreshGalleryCards then
        kawatanRefreshGalleryCards()
    end

    -- Selecting a skin does not enable it; the ON/OFF toggle controls application.
    if skinState.enabled then
        task.spawn(function()
            local char = localPlayer.Character
            if char then applySkin(char) end
        end)
    end
end

for k, item4 in ipairs(_G._KawatanSkinSetOrder) do
    local TextButton3 = createInstance("TextButton", {
        Parent = ScrollingFrame,
        Name = item4 .. "Preview",
        LayoutOrder = k,
        BackgroundColor3 = Frame.BackgroundColor3,
        BackgroundTransparency = 0.08,
        BorderSizePixel = 0,
        Text = "",
        AutoButtonColor = false,
        ZIndex = 203,
    }, { createCorner(5) })

    local item5 = createStroke(Color3.fromRGB(70, 70, 80), 1, 0.18)
    item5.Parent = TextButton3

    local ViewportFrame = createInstance("ViewportFrame", {
        Parent = TextButton3,
        Name = "AvatarPreview",
        BackgroundColor3 = Color3.fromRGB(11, 11, 14),
        BackgroundTransparency = 0,
        BorderSizePixel = 0,
        Position = UDim2.fromOffset(7, 7),
        Size = UDim2.new(1, -14, 1, -34),
        Ambient = Color3.fromRGB(255, 255, 255),
        LightColor = Color3.fromRGB(255, 255, 255),
        LightDirection = Vector3.new(-0.25, -0.5, -0.83),
        ZIndex = 204,
    }, { createCorner(3) })

    local WorldModel = createInstance("WorldModel", { Parent = ViewportFrame })
    local v3 = Vector3.new

    local Camera = createInstance("Camera", {
        Parent = ViewportFrame,
        FieldOfView = 42,
        CFrame = CFrame.lookAt(Vector3.new(0, 0.5, 9.6), v3(0, 0.5, 0)),
    })
    ViewportFrame.CurrentCamera = Camera

    local TextLabel2 = createInstance("TextLabel", {
        Parent = ViewportFrame,
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Text = "LOADING",
        Font = Enum.Font.GothamBold,
        TextSize = 9,
        TextColor3 = Color3.fromRGB(200, 205, 220),
        ZIndex = 205,
    })

    local item7 = createInstance("TextLabel", {
        Parent = TextButton3,
        Position = UDim2.new(0, 3, 1, -24),
        Size = UDim2.new(1, -14, 0, 19),
        BackgroundTransparency = 1,
        Text = "Skin " .. tostring(k),
        Font = Enum.Font.GothamBlack,
        TextSize = 10,
        TextColor3 = Color3.fromRGB(150, 156, 172),
        TextXAlignment = Enum.TextXAlignment.Center,
        ZIndex = 204,
    })

    local listTable = { camera = Camera, rig = nil, phase = k * 0.47, distance = 9.6, current = 9.6, target = 9.6 }
    itemTable[#itemTable + 1] = listTable

    TextButton3.Activated:Connect(function()
        processInput(item4)
    end)

    TextButton3.MouseEnter:Connect(function()
        listTable.target = listTable.distance * 0.86
        if _G._KawatanSkinColor ~= item4 then
            tweenElement(item5, tweenInfo, { Color = Color3.fromRGB(140, 148, 172), Transparency = 0 })
            tweenElement(item7, tweenInfo, { TextColor3 = Color3.fromRGB(245, 245, 250) })
        end
    end)

    TextButton3.MouseLeave:Connect(function()
        listTable.target = listTable.distance
        if kawatanRefreshGalleryCards then
            kawatanRefreshGalleryCards()
        end
    end)

    dataTable[item4] = {
        card = TextButton3,
        stroke = item5,
        viewport = ViewportFrame,
        world = WorldModel,
        camera = Camera,
        label = item7,
        loading = TextLabel2,
        shot = listTable,
    }
end

kawatanRefreshGalleryCards = function()
    local item4 = updateCharacterState()
    item2.Color = item4
    TextLabel.TextColor3 = item4
    for k, item5 in pairs(dataTable) do
        local validFlag = k == _G._KawatanSkinColor
        tweenElement(item5.stroke, tweenInfo, {
            Color = validFlag and item4 or Color3.fromRGB(70, 70, 80),
            Thickness = validFlag and 2 or 1,
            Transparency = validFlag and 0 or 0.18,
        })
        tweenElement(item5.label, tweenInfo, {
            TextColor3 = validFlag and Color3.fromRGB(245, 245, 250) or Color3.fromRGB(150, 156, 172),
        })
    end
end

kawatanRefreshGalleryCards()
_G._KawatanRefreshGalleryCards = kawatanRefreshGalleryCards
local calcVal8 = 0

local function syncSkinGalleryBackground()
    local bg = _G._crashduelsGetBackground and _G._crashduelsGetBackground() or ""
    SkinBackground.Image = bg or ""
    SkinBackground.ImageTransparency = (bg and bg ~= "") and 0.18 or 1
end

local function positionSkinGallery()
    if not Frame.Parent then return end
    -- Fixed in the exact center of the screen. No dragging or following the main UI.
    Frame.AnchorPoint=Vector2.new(0.5,0.5)
    Frame.Position=UDim2.fromScale(0.5,0.5)
end

safeConnect(RunService.RenderStepped, function(arg)
    if not matchFlag then return end
    pcall(positionSkinGallery)
    calcVal8 += arg
    local calcVal9 = math.min(arg * 9, 1)
    for _, loopChild in ipairs(itemTable) do
        if loopChild.rig and loopChild.rig.Parent then
            local calcVal10 = math.cos(calcVal8 * 3 + loopChild.phase) * 0.035
            pcall(function()
                loopChild.rig:PivotTo(CFrame.new(0, calcVal10, 0) * CFrame.Angles(0, 3.1415926535897931 + calcVal8 * 0.8 + loopChild.phase, 0))
            end)
        end
        if loopChild.camera.Parent then
            loopChild.current = loopChild.current + (loopChild.target - loopChild.current) * calcVal9
            local vv = Vector3.new
            loopChild.camera.CFrame = CFrame.lookAt(Vector3.new(0, 0.5, loopChild.current), vv(0, 0.5, 0))
        end
    end
end)

local function kawatanCloseSkinGallery()
    matchFlag = false
    tweenElement(TextButton, tweenInfo, { BackgroundTransparency = 1 })
    tweenElement(UIScale, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.9 })
    task.delay(0.16, function()
        if not matchFlag then
            TextButton.Visible = false
        end
    end)
end

_G._KawatanOpenSkinGallery = function()
    syncSkinGalleryBackground()
    matchFlag = true
    kawatanRefreshGalleryCards()
    for _, loopChild in ipairs(itemTable) do
        loopChild.target = loopChild.distance
    end
    TextButton.Visible = true
    pcall(positionSkinGallery)
    TextButton.BackgroundTransparency = 1
    UIScale.Scale = 0.82
    tweenElement(TextButton, TweenInfo.new(0.2), { BackgroundTransparency = 0.42 })
    tweenElement(UIScale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })

    if checkFlag then return end
    checkFlag = true

    task.spawn(function()
        for _, item5 in ipairs(_G._KawatanSkinSetOrder) do
            local item6 = dataTable[item5]
            if item6 then
                setupListener(item5, item6)
            end
            task.wait(0.12)
        end
    end)
end

_G._KawatanCloseSkinGallery = kawatanCloseSkinGallery
TextButton2.Activated:Connect(kawatanCloseSkinGallery)

-- The skin window can only be closed with the X button.
TextButton.MouseButton1Click:Connect(function() end)

local item4 = nil
local item5 = nil
local item6 = nil

-- =============================================================================
-- [PUBLIC API]
-- =============================================================================
_G._KawatanSkinChanger = {
    Apply = applySkin,
    Remove = removeSkin,
    SetEnabled = function(enabled)
        skinState.enabled = enabled and true or false
        if skinState.enabled then
            task.spawn(applySkin, localPlayer.Character)
        else
            removeSkin(localPlayer.Character)
        end
    end,
    IsEnabled = function() return skinState.enabled end,
    SetSet = function(setName)
        if kawatanSkinSets[setName] then
            processInput(setName)
        end
    end,
    GetSet = function() return _G._KawatanSkinColor end,
    OpenCatalog = _G._KawatanOpenSkinGallery,
    CloseCatalog = kawatanCloseSkinGallery,
}

-- The main config is loaded before this isolated skin module. Restore the
-- saved set here, after processInput and the skin state actually exist.
_G._KawatanSkinLoaded = true
do
    local savedCfg = _G.crashduelsSavedCfg
    local savedSkin = savedCfg and savedCfg.skinsPack
    skinState.enabled = savedCfg and savedCfg.skinsEnabled == true or false
    if type(savedSkin)=="string" and kawatanSkinSets[savedSkin] then
        _G._KawatanSkinColor = savedSkin
        if skinState.enabled then
            task.spawn(function()
                local char = localPlayer.Character
                if char and char.Parent then pcall(applySkin, char) end
            end)
        end
    end
end


]==])()


_G.crashduelsMainFrame = mainFrame


    pg=tabPages["Visual"]
    mkSectionLbl(pg,"Visual")

    do
        local row=mkRow(pg,32)
        mkLabel(row,"Sky")
        local skyIndex=1
        for i,theme in ipairs(SkyOrder) do if theme==currentSkyTheme then skyIndex=i;break end end
        local skyVal=Instance.new("TextLabel",row)
        skyVal.Size=UDim2.new(0,145 * finalScale,0,28 * finalScale)
        skyVal.Position=UDim2.new(1,-170 * finalScale,0.5,-14 * finalScale)
        skyVal.BackgroundColor3=Color3.fromRGB(0,0,0)
        skyVal.BackgroundTransparency=0.38
        skyVal.BorderSizePixel=0
        skyVal.Text=currentSkyTheme
        skyVal.TextColor3=ACCENT_LIGHT
        skyVal.Font=Enum.Font.GothamBold
        skyVal.TextSize=math.max(9, 14 * finalScale)
        skyVal.TextXAlignment=Enum.TextXAlignment.Center
        skyVal.ZIndex=9
        Instance.new("UICorner",skyVal).CornerRadius=UDim.new(0,5)
        local leftSkyBtn=Instance.new("TextButton",row)
        leftSkyBtn.Size=UDim2.new(0,30 * finalScale,0,28 * finalScale)
        leftSkyBtn.Position=UDim2.new(1,-205 * finalScale,0.5,-14 * finalScale)
        leftSkyBtn.BackgroundColor3=Color3.fromRGB(0,0,0)
        leftSkyBtn.BackgroundTransparency=0.38
        leftSkyBtn.BorderSizePixel=0
        leftSkyBtn.Text="<"
        leftSkyBtn.TextColor3=WHITE
        leftSkyBtn.Font=Enum.Font.GothamBold
        leftSkyBtn.TextSize=math.max(8, 16 * finalScale)
        leftSkyBtn.AutoButtonColor=false
        leftSkyBtn.ZIndex=10
        Instance.new("UICorner",leftSkyBtn).CornerRadius=UDim.new(0,4)

        local rightSkyBtn=Instance.new("TextButton",row)
        rightSkyBtn.Size=UDim2.new(0,30 * finalScale,0,28 * finalScale)
        rightSkyBtn.Position=UDim2.new(1,-25 * finalScale,0.5,-14 * finalScale)
        rightSkyBtn.BackgroundColor3=Color3.fromRGB(0,0,0)
        rightSkyBtn.BackgroundTransparency=0.38
        rightSkyBtn.BorderSizePixel=0
        rightSkyBtn.Text=">"
        rightSkyBtn.TextColor3=WHITE
        rightSkyBtn.Font=Enum.Font.GothamBold
        rightSkyBtn.TextSize=math.max(9, 14 * finalScale)
        rightSkyBtn.AutoButtonColor=false
        rightSkyBtn.ZIndex=10
        Instance.new("UICorner",rightSkyBtn).CornerRadius=UDim.new(0,4)

        local function setSkyByIndex(index)
            skyIndex=((index-1)%#SkyOrder)+1
            local newTheme=SkyOrder[skyIndex]
            skyVal.Text=newTheme
            currentSkyTheme=newTheme
            CandyApplyCustomSky(newTheme)
            saveConfig()
        end

        leftSkyBtn.Activated:Connect(function()
            if _anyKeyListening then return end
            setSkyByIndex(skyIndex-1)
        end)

        rightSkyBtn.Activated:Connect(function()
            if _anyKeyListening then return end
            setSkyByIndex(skyIndex+1)
        end)
    end


    _G.crashduelsAnimRow=mkRow(pg,32)
    mkLabel(_G.crashduelsAnimRow,"Animations")
    _G.crashduelsAnimVal=Instance.new("TextLabel",_G.crashduelsAnimRow)
    _G.crashduelsAnimVal.Size=UDim2.new(0,145*finalScale,0,28*finalScale)
    _G.crashduelsAnimVal.Position=UDim2.new(1,-170*finalScale,0.5,-14*finalScale)
    _G.crashduelsAnimVal.BackgroundColor3=Color3.fromRGB(0,0,0)
    _G.crashduelsAnimVal.BackgroundTransparency=0.38
    _G.crashduelsAnimVal.BorderSizePixel=0
    _G.crashduelsAnimVal.Text=_G.crashduelsAnimations and _G.crashduelsAnimations.get and _G.crashduelsAnimations.get() or "Off"
    _G.crashduelsAnimVal.TextColor3=ACCENT_LIGHT
    _G.crashduelsAnimVal.Font=Enum.Font.GothamBold
    _G.crashduelsAnimVal.TextSize=math.max(8,12*finalScale)
    _G.crashduelsAnimVal.TextXAlignment=Enum.TextXAlignment.Center
    _G.crashduelsAnimVal.ZIndex=9
    Instance.new("UICorner",_G.crashduelsAnimVal).CornerRadius=UDim.new(0,5)

    _G.crashduelsAnimLeft=Instance.new("TextButton",_G.crashduelsAnimRow)
    _G.crashduelsAnimLeft.Size=UDim2.new(0,22*finalScale,0,22*finalScale)
    _G.crashduelsAnimLeft.Position=UDim2.new(1,-193*finalScale,0.5,-11*finalScale)
    _G.crashduelsAnimLeft.BackgroundColor3=Color3.fromRGB(0,0,0)
    _G.crashduelsAnimLeft.BackgroundTransparency=0.38
    _G.crashduelsAnimLeft.BorderSizePixel=0
    _G.crashduelsAnimLeft.Text="<"
    _G.crashduelsAnimLeft.TextColor3=WHITE
    _G.crashduelsAnimLeft.Font=Enum.Font.GothamBold
    _G.crashduelsAnimLeft.TextSize=math.max(8,13*finalScale)
    _G.crashduelsAnimLeft.AutoButtonColor=false
    _G.crashduelsAnimLeft.ZIndex=10
    Instance.new("UICorner",_G.crashduelsAnimLeft).CornerRadius=UDim.new(0,4)

    _G.crashduelsAnimRight=Instance.new("TextButton",_G.crashduelsAnimRow)
    _G.crashduelsAnimRight.Size=UDim2.new(0,22*finalScale,0,22*finalScale)
    _G.crashduelsAnimRight.Position=UDim2.new(1,-25*finalScale,0.5,-11*finalScale)
    _G.crashduelsAnimRight.BackgroundColor3=Color3.fromRGB(0,0,0)
    _G.crashduelsAnimRight.BackgroundTransparency=0.38
    _G.crashduelsAnimRight.BorderSizePixel=0
    _G.crashduelsAnimRight.Text=">"
    _G.crashduelsAnimRight.TextColor3=WHITE
    _G.crashduelsAnimRight.Font=Enum.Font.GothamBold
    _G.crashduelsAnimRight.TextSize=math.max(8,13*finalScale)
    _G.crashduelsAnimRight.AutoButtonColor=false
    _G.crashduelsAnimRight.ZIndex=10
    Instance.new("UICorner",_G.crashduelsAnimRight).CornerRadius=UDim.new(0,4)

    _G.crashduelsAnimLeft.MouseButton1Click:Connect(function()
        if not _G.crashduelsAnimations then return end
        local n=_G.crashduelsAnimations.prev()
        if n then
            _G.crashduelsAnimVal.Text=n
            saveConfig()
        end
    end)
    _G.crashduelsAnimRight.MouseButton1Click:Connect(function()
        if not _G.crashduelsAnimations then return end
        local n=_G.crashduelsAnimations.next()
        if n then
            _G.crashduelsAnimVal.Text=n
            saveConfig()
        end
    end)




    local function addVisualIntegratedToggle(label,key)
        local row=mkRow(pg,32);mkLabel(row,label)
        local pill=Instance.new("Frame",row);pill.Size=UDim2.new(0,32*finalScale,0,16*finalScale);pill.Position=UDim2.new(1,-38*finalScale,0.5,-8*finalScale);pill.BackgroundColor3=OFF_COLOR;pill.BackgroundTransparency=0.1;pill.BorderSizePixel=0;pill.ZIndex=9
        Instance.new("UICorner",pill).CornerRadius=UDim.new(1,0)
        local dot=Instance.new("Frame",pill);dot.Size=UDim2.new(0,9*finalScale,0,9*finalScale);dot.Position=UDim2.new(0,2*finalScale,0.5,-4.5*finalScale);dot.BackgroundColor3=GRAY;dot.BorderSizePixel=0;dot.ZIndex=10
        Instance.new("UICorner",dot).CornerRadius=UDim.new(1,0)
        local on=_G.crashduelsTests[key]==true
        local function sv(v) on=v;animPill(pill,dot,v) end
        sv(on)
        local clk=Instance.new("TextButton",pill);clk.Size=UDim2.new(1,0,1,0);clk.BackgroundTransparency=1;clk.Text="";clk.ZIndex=11
        clk.Activated:Connect(function() on=not on;sv(on);_G.crashduelsTests[key]=on;applyIntegratedTest(key,on);saveConfig() end)
    end
    addVisualIntegratedToggle("Unwalk","test3")

    _G.crashduelsKorbloxVisual=mkToggle(pg,"Korblox",function(on)
        korbloxEnabled=on
        if _G.crashduelsKorbloxSetEnabled then pcall(_G.crashduelsKorbloxSetEnabled,on) end
        saveConfig()
    end)(korbloxEnabled)

    _G.crashduelsHeadlessVisual=mkToggle(pg,"Headless",function(on)
        headlessEnabled=on
        if _G.crashduelsHeadlessSetEnabled then pcall(_G.crashduelsHeadlessSetEnabled,on) end
        saveConfig()
    end)(headlessEnabled)

    _G.crashduelsBlurVisual=mkToggle(pg,"Blur",function(on)
        blurEnabled=on
        if _G.crashduelsBlurSetEnabled then pcall(_G.crashduelsBlurSetEnabled,on) end
        saveConfig()
    end)(blurEnabled)

    _G.crashduelsKickWarningVisual=mkToggle(pg,"Kick Warning",function(on)
        kickWarningEnabled=on
        if _G.crashduelsKickWarningSetEnabled then pcall(_G.crashduelsKickWarningSetEnabled,on) end
        saveConfig()
    end)(kickWarningEnabled)

    setPlayerESPVisual=mkToggle(pg,"ESP Player",function(on)
        _G.crashduelsVisualTests.test4=on
        if _G.crashduelsPlayerESP then
            if on then _G.crashduelsPlayerESP.start() else _G.crashduelsPlayerESP.stop() end
        end
        saveConfig()
    end)(_G.crashduelsVisualTests.test4)

    setFPSBoostVisual=mkToggle(pg,"FPS Boost",function(on)
        fpsBoostApi.setEnabled(on)
        saveConfig()
    end)(fpsBoostWanted)
    setAntiLagVisual=mkToggle(pg,"Anti Lag",function(on) if on then enableAntiLag() else disableAntiLag() end;saveConfig() end)(antiLagEnabled)
    setShinyGraphicsVisual=mkToggle(pg,"Shiny Graphic",function(on)
        if on then _shinyState.start() else _shinyState.stop() end
        saveConfig()
    end)(shinyGraphicsEnabled)
    mkToggle(pg,"Ragdoll GUI",function(on) ragdollGuiEnabled=on;saveConfig() end)(ragdollGuiEnabled)

    local camFovRow
    local camModeButtons={}
    local function applyCamMode(mode,noSave)
        displayMode=(mode=="FOV" or mode=="STRETCH") and mode or "DEFAULT"
        stretchRezEnabled=(displayMode=="STRETCH")
        if displayMode=="STRETCH" then
            if fovConn then fovConn:Disconnect();fovConn=nil end
            enableStretchRez()
        else
            disableStretchRez()
            if displayMode=="FOV" then applyFOV()
            else
                if fovConn then fovConn:Disconnect();fovConn=nil end
                pcall(function() local cam=workspace.CurrentCamera;if cam then cam.FieldOfView=70 end end)
            end
        end
        if camFovRow then camFovRow.Visible=(displayMode=="FOV") end
        for key,button in pairs(camModeButtons) do
            local active=(key==displayMode)
            button.BackgroundColor3=active and ACCENT_DARK or OFF_COLOR
            button.TextColor3=active and WHITE or GRAY
        end
        if not noSave then saveConfig() end
    end
    -- Cam / FOV / Stretch controls removed from the Visual menu.


    _G.crashduelsPlayerESP = _G.crashduelsPlayerESP or {
        enabled = false,
        connection = nil,
        highlights = {},
        tracers = {},
        lastRun = 0
    }

    local function crashduelsClearPlayerESP()
        local S=_G.crashduelsPlayerESP
        for plr,obj in pairs(S.highlights) do
            pcall(function()
                if obj then obj:Destroy() end
            end)
        end
        S.highlights={}
        for plr,arr in pairs(S.tracers) do
            for _,line in ipairs(arr or {}) do
                pcall(function()
                    line.Visible=false
                    line:Remove()
                end)
            end
        end
        S.tracers={}
    end

    local function crashduelsMakePlayerESPTracers()
        local ok=false
        pcall(function() ok=(Drawing and type(Drawing.new)=="function") end)
        if not ok then return nil end

        local outer=Drawing.new("Line")
        outer.Color=Color3.fromRGB(166,64,22)
        outer.Thickness=3
        outer.Transparency=0.85
        outer.Visible=false

        local mid=Drawing.new("Line")
        mid.Color=Color3.fromRGB(255,119,42)
        mid.Thickness=1.8
        mid.Transparency=0.60
        mid.Visible=false

        local core=Drawing.new("Line")
        core.Color=Color3.fromRGB(255,174,112)
        core.Thickness=0.8
        core.Transparency=0.10
        core.Visible=false

        return {outer,mid,core}
    end

    local function crashduelsUpdatePlayerESP()
        local S=_G.crashduelsPlayerESP
        local now=tick()
        if now-S.lastRun<0.03 then return end
        S.lastRun=now

        if not S.enabled then
            crashduelsClearPlayerESP()
            return
        end

        local cam=workspace.CurrentCamera
        local myChar=LP.Character
        local myRoot=myChar and myChar:FindFirstChild("HumanoidRootPart")
        if not cam or not myRoot then return end

        local myScreen,myOnScreen=cam:WorldToViewportPoint(myRoot.Position)
        local myVec=Vector2.new(myScreen.X,myScreen.Y)
        local playersNow=Players:GetPlayers()
        local playerSet={}
        for _,plr in ipairs(playersNow) do playerSet[plr]=true end

        for plr in pairs(S.highlights) do
            if not playerSet[plr] then
                pcall(function() S.highlights[plr]:Destroy() end)
                S.highlights[plr]=nil
            end
        end
        for plr in pairs(S.tracers) do
            if not playerSet[plr] then
                for _,line in ipairs(S.tracers[plr] or {}) do
                    pcall(function() line.Visible=false;line:Remove() end)
                end
                S.tracers[plr]=nil
            end
        end

        for _,plr in ipairs(playersNow) do
            if plr~=LP then
                local char=plr.Character
                local root=char and char:FindFirstChild("HumanoidRootPart")
                local head=char and char:FindFirstChild("Head")
                local hum=char and char:FindFirstChildOfClass("Humanoid")
                local alive=root and head and hum and hum.Health>0

                if alive then
                    local highlight=S.highlights[plr]
                    if not highlight or not highlight.Parent or highlight.Parent~=char then
                        if highlight then pcall(function() highlight:Destroy() end) end
                        highlight=Instance.new("Highlight")
                        highlight.Name="ESP_Highlight"
                        highlight.FillColor=Color3.fromRGB(255,119,42)
                        highlight.FillTransparency=0.6
                        highlight.OutlineColor=Color3.fromRGB(255,119,42)
                        highlight.OutlineTransparency=0.05
                        highlight.Adornee=char
                        highlight.Parent=char
                        S.highlights[plr]=highlight
                    end

                    local arr=S.tracers[plr]
                    if not arr then
                        arr=crashduelsMakePlayerESPTracers() or {}
                        S.tracers[plr]=arr
                    end

                    if #arr>0 then
                        local pos,onScreen=cam:WorldToViewportPoint(root.Position)
                        if onScreen and pos.Z>0 and myOnScreen then
                            local dest=Vector2.new(pos.X,pos.Y)
                            for _,line in ipairs(arr) do
                                line.From=myVec
                                line.To=dest
                                line.Visible=true
                            end
                        else
                            for _,line in ipairs(arr) do line.Visible=false end
                        end
                    end
                else
                    if S.highlights[plr] then
                        pcall(function() S.highlights[plr]:Destroy() end)
                        S.highlights[plr]=nil
                    end
                    if S.tracers[plr] then
                        for _,line in ipairs(S.tracers[plr] or {}) do
                            pcall(function() line.Visible=false end)
                        end
                    end
                end
            end
        end
    end

    _G.crashduelsPlayerESP.start=function()
        local S=_G.crashduelsPlayerESP
        S.enabled=true
        if not S.connection then
            S.connection=RunService.RenderStepped:Connect(crashduelsUpdatePlayerESP)
        end
    end

    _G.crashduelsPlayerESP.stop=function()
        local S=_G.crashduelsPlayerESP
        S.enabled=false
        if S.connection then
            S.connection:Disconnect()
            S.connection=nil
        end
        crashduelsClearPlayerESP()
    end

    Players.PlayerRemoving:Connect(function(plr)
        local S=_G.crashduelsPlayerESP
        if S.highlights[plr] then
            pcall(function() S.highlights[plr]:Destroy() end)
            S.highlights[plr]=nil
        end
        if S.tracers[plr] then
            for _,line in ipairs(S.tracers[plr] or {}) do
                pcall(function() line:Remove() end)
            end
            S.tracers[plr]=nil
        end
    end)

    local lineESPEnabled = false
    local espObjects = {}
    local DrawingAvailable = false

    pcall(function()
        DrawingAvailable = Drawing and type(Drawing.new) == "function"
    end)

    local function removeESP(player)
        local data = espObjects[player]
        if not data then return end

        if data.Line then
            pcall(function() data.Line:Remove() end)
        end
        if data.Highlight then
            pcall(function() data.Highlight:Destroy() end)
        end
        espObjects[player] = nil
    end

    local function createESP(player)
        if espObjects[player] then return espObjects[player] end

        local data = {}

        local highlight = Instance.new("Highlight")
        highlight.FillTransparency = 1
        highlight.OutlineTransparency = 0
        highlight.OutlineColor = Color3.fromRGB(255, 119, 42)
        highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        highlight.Enabled = false
        highlight.Parent = workspace
        data.Highlight = highlight

        if DrawingAvailable then
            local line = Drawing.new("Line")
            line.Visible = false
            line.Thickness = 2.75
            line.Color = Color3.fromRGB(255, 119, 42)
            line.Transparency = 1
            data.Line = line
        end

        espObjects[player] = data
        return data
    end

    Players.PlayerRemoving:Connect(function(p)
        removeESP(p)
    end)

    local function startLineESP()
        lineESPEnabled = true
    end

    local function stopLineESP()
        lineESPEnabled = false
        for _, data in pairs(espObjects) do
            if data.Highlight then
                data.Highlight.Enabled = false
                data.Highlight.Adornee = nil
            end
            if data.Line then
                data.Line.Visible = false
            end
        end
    end

    local espLineState = false
    local pillEspLine, dotEspLine
    local function svEspLine(s)
        espLineState = s
        animPill(pillEspLine, dotEspLine, s)
        if s then
            startLineESP()
        else
            stopLineESP()
        end
    end

    local speedESPEnabled = false
    local speedESPObjects = {}

    local function removeSpeedESP(plr)
        local data = speedESPObjects[plr]
        if data then
            if data.Billboard then
                pcall(function() data.Billboard:Destroy() end)
            end
            speedESPObjects[plr] = nil
        end
    end

    local function createSpeedESP(plr)
        if speedESPObjects[plr] then return speedESPObjects[plr] end

        local char = plr.Character
        if not char then return nil end

        local head = char:FindFirstChild("Head")
        if not head then return nil end

        local bb = Instance.new("BillboardGui")
        bb.Size = UDim2.new(0, 100, 0, 30)
        bb.StudsOffset = Vector3.new(0, 2.8, 0)
        bb.AlwaysOnTop = true
        bb.Adornee = head
        bb.Parent = head

        local label = Instance.new("TextLabel", bb)
        label.Size = UDim2.new(1, 0, 1, 0)
        label.BackgroundTransparency = 1        label.Text = "0.0 spd"
        label.TextColor3 = Color3.fromRGB(255, 119, 42)
        label.Font = Enum.Font.GothamBold
        label.TextScaled = true
        label.TextStrokeTransparency = 0
        label.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)

        local data = { Billboard = bb, Label = label }
        speedESPObjects[plr] = data

        char.AncestryChanged:Connect(function(_, parent)
            if not parent then
                removeSpeedESP(plr)
            end
        end)

        return data
    end

    local function getPlayerSpeed(root)
        if not root then return 0 end
        local vel = root.AssemblyLinearVelocity or root.Velocity
        if not vel then return 0 end
        return Vector3.new(vel.X, 0, vel.Z).Magnitude
    end

    local function startSpeedESP()
        speedESPEnabled = true
    end

    local function stopSpeedESP()
        speedESPEnabled = false
        for plr, data in pairs(speedESPObjects) do
            if data.Billboard then
                data.Billboard.Enabled = false
                data.Billboard.Adornee = nil
            end
        end
    end

    local espSpeedState = false
    local pillEspSpeed, dotEspSpeed
    local function svEspSpeed(s)
        espSpeedState = s
        animPill(pillEspSpeed, dotEspSpeed, s)
        if s then
            startSpeedESP()
        else
            stopSpeedESP()
        end
    end

    local speedESPTick = 0
    RunService.Heartbeat:Connect(function()
        speedESPTick = speedESPTick + 1
        if not speedESPEnabled or speedESPTick % 3 ~= 0 then return end

        for _, plr in ipairs(Players:GetPlayers()) do
            if plr == LP then continue end

            local char = plr.Character
            if not char then
                removeSpeedESP(plr)
                continue
            end

            local root = char:FindFirstChild("HumanoidRootPart")
            local hum = char:FindFirstChildOfClass("Humanoid")

            if not root or not hum or hum.Health <= 0 then
                removeSpeedESP(plr)
                continue
            end

            local head = char:FindFirstChild("Head")
            if not head then
                removeSpeedESP(plr)
                continue
            end

            local data = createSpeedESP(plr)
            if data then
                local speed = getPlayerSpeed(root)
                data.Label.Text = string.format("%.1f spd", speed)
                data.Billboard.Enabled = true
                data.Billboard.Adornee = head
            end
        end
    end)

    Players.PlayerRemoving:Connect(function(plr)
        removeSpeedESP(plr)
    end)

    local lineESPTick = 0
    RunService.Heartbeat:Connect(function()
        lineESPTick = lineESPTick + 1
        if not lineESPEnabled or lineESPTick % 3 ~= 0 then return end

        local cam = workspace.CurrentCamera
        if not cam then return end

        local myChar = LP.Character
        local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
        if not myRoot then return end

        local lineStart = Vector2.new(cam.ViewportSize.X * 0.5, cam.ViewportSize.Y * 0.82)
        local myPos, myOnScreen = cam:WorldToViewportPoint(myRoot.Position)
        if myOnScreen and myPos.Z > 0 then
            lineStart = Vector2.new(myPos.X, myPos.Y)
        end

        for _, plr in ipairs(Players:GetPlayers()) do
            if plr == LP then continue end

            local char = plr.Character
            if not char then
                local data = espObjects[plr]
                if data then
                    if data.Highlight then
                        data.Highlight.Enabled = false
                        data.Highlight.Adornee = nil
                    end
                    if data.Line then
                        data.Line.Visible = false
                    end
                end
                continue
            end

            local hum = char:FindFirstChildOfClass("Humanoid")
            local root = char:FindFirstChild("HumanoidRootPart")

            if not hum or not root or hum.Health <= 0 then
                local data = espObjects[plr]
                if data then
                    if data.Highlight then
                        data.Highlight.Enabled = false
                        data.Highlight.Adornee = nil
                    end
                    if data.Line then
                        data.Line.Visible = false
                    end
                end
                continue
            end

            local data = createESP(plr)

            data.Highlight.Adornee = char
            data.Highlight.Enabled = true

            if data.Line then
                local pos, onScreen = cam:WorldToViewportPoint(root.Position)
                if onScreen and pos.Z > 0 then
                    data.Line.From = lineStart
                    data.Line.To = Vector2.new(pos.X, pos.Y)
                    data.Line.Visible = true
                else
                    data.Line.Visible = false
                end
            end
        end
    end)

pg=tabPages["Interface"]
    mkSectionLbl(pg,"Interface")

    -- Fixed Crash Duels orange theme: no color picker.

    setMobVisual=mkToggle(pg,"Mobile Buttons",function(on)
        mobileButtonsEnabled=on
        if on then
            buildMobileButtons()
        else
            destroyMobileButtons()
        end
        saveConfig()
    end)(mobileButtonsEnabled)

    -- Button Size: controls the actual size of every mobile action button.
    do
        local row = mkRow(pg, 36)
        mkLabel(row, "Button Size")

        local MIN_BUTTON_SIZE = 40
        local MAX_BUTTON_SIZE = 100
        local BUTTON_SIZE_STEP = 4
        mobileButtonsSize = math.clamp(tonumber(mobileButtonsSize) or 64, MIN_BUTTON_SIZE, MAX_BUTTON_SIZE)

        local sizeVal = Instance.new("TextLabel", row)
        sizeVal.Size = UDim2.new(0, 48, 0, 20)
        sizeVal.Position = UDim2.new(1, -98, 0.5, -7)
        sizeVal.BackgroundTransparency = 1
        sizeVal.Text = tostring(math.floor(mobileButtonsSize + 0.5)) .. " px"
        sizeVal.TextColor3 = ACCENT_LIGHT
        sizeVal.Font = Enum.Font.GothamBold
        sizeVal.TextSize = 13
        sizeVal.TextXAlignment = Enum.TextXAlignment.Center
        sizeVal.ZIndex = 9

        local minusBtn = Instance.new("TextButton", row)
        minusBtn.Size = UDim2.new(0, 23, 0, 20)
        minusBtn.Position = UDim2.new(1, -57, 0.5, -7)
        minusBtn.BackgroundColor3 = ACCENT_DARK
        minusBtn.BackgroundTransparency = 0.1
        minusBtn.BorderSizePixel = 0
        minusBtn.Text = "-"
        minusBtn.TextColor3 = WHITE
        minusBtn.Font = Enum.Font.GothamBold
        minusBtn.TextSize = 14
        minusBtn.ZIndex = 9
        Instance.new("UICorner", minusBtn).CornerRadius = UDim.new(0, 4)

        local plusBtn = Instance.new("TextButton", row)
        plusBtn.Size = UDim2.new(0, 23, 0, 20)
        plusBtn.Position = UDim2.new(1, -29, 0.5, -7)
        plusBtn.BackgroundColor3 = ACCENT_DARK
        plusBtn.BackgroundTransparency = 0.1
        plusBtn.BorderSizePixel = 0
        plusBtn.Text = "+"
        plusBtn.TextColor3 = WHITE
        plusBtn.Font = Enum.Font.GothamBold
        plusBtn.TextSize = 14
        plusBtn.ZIndex = 9
        Instance.new("UICorner", plusBtn).CornerRadius = UDim.new(0, 4)

        local function applyButtonSize()
            mobileButtonsSize = math.clamp(mobileButtonsSize, MIN_BUTTON_SIZE, MAX_BUTTON_SIZE)
            sizeVal.Text = tostring(math.floor(mobileButtonsSize + 0.5)) .. " px"
            if mobileButtonsEnabled then
                buildMobileButtons()
            end
            saveConfig()
        end

        minusBtn.Activated:Connect(function()
            mobileButtonsSize = math.max(MIN_BUTTON_SIZE, mobileButtonsSize - BUTTON_SIZE_STEP)
            applyButtonSize()
        end)

        plusBtn.Activated:Connect(function()
            mobileButtonsSize = math.min(MAX_BUTTON_SIZE, mobileButtonsSize + BUTTON_SIZE_STEP)
            applyButtonSize()
        end)
    end

    -- Bar Size: scales the Auto Steal / FPS bar. Placed directly under Button Size.
    do
        local row = mkRow(pg, 36)
        mkLabel(row, "Steal Bar Size")

        local MIN_BAR_SIZE = 60
        local MAX_BAR_SIZE = 140
        local BAR_SIZE_STEP = 10
        statsBarSize = math.clamp(tonumber(statsBarSize) or 100, MIN_BAR_SIZE, MAX_BAR_SIZE)

        local sizeVal = Instance.new("TextLabel", row)
        sizeVal.Size = UDim2.new(0, 48, 0, 20)
        sizeVal.Position = UDim2.new(1, -98, 0.5, -7)
        sizeVal.BackgroundTransparency = 1
        sizeVal.Text = tostring(math.floor(statsBarSize + 0.5)) .. "%"
        sizeVal.TextColor3 = ACCENT_LIGHT
        sizeVal.Font = Enum.Font.GothamBold
        sizeVal.TextSize = 13
        sizeVal.TextXAlignment = Enum.TextXAlignment.Center
        sizeVal.ZIndex = 9

        local minusBtn = Instance.new("TextButton", row)
        minusBtn.Size = UDim2.new(0, 23, 0, 20)
        minusBtn.Position = UDim2.new(1, -57, 0.5, -7)
        minusBtn.BackgroundColor3 = ACCENT_DARK
        minusBtn.BackgroundTransparency = 0.1
        minusBtn.BorderSizePixel = 0
        minusBtn.Text = "-"
        minusBtn.TextColor3 = WHITE
        minusBtn.Font = Enum.Font.GothamBold
        minusBtn.TextSize = 14
        minusBtn.ZIndex = 9
        Instance.new("UICorner", minusBtn).CornerRadius = UDim.new(0, 4)

        local plusBtn = Instance.new("TextButton", row)
        plusBtn.Size = UDim2.new(0, 23, 0, 20)
        plusBtn.Position = UDim2.new(1, -29, 0.5, -7)
        plusBtn.BackgroundColor3 = ACCENT_DARK
        plusBtn.BackgroundTransparency = 0.1
        plusBtn.BorderSizePixel = 0
        plusBtn.Text = "+"
        plusBtn.TextColor3 = WHITE
        plusBtn.Font = Enum.Font.GothamBold
        plusBtn.TextSize = 14
        plusBtn.ZIndex = 9
        Instance.new("UICorner", plusBtn).CornerRadius = UDim.new(0, 4)

        local function applyBarSize()
            statsBarSize = math.clamp(statsBarSize, MIN_BAR_SIZE, MAX_BAR_SIZE)
            sizeVal.Text = tostring(math.floor(statsBarSize + 0.5)) .. "%"
            if _G._crashduelsSetStatsBarSize then
                pcall(_G._crashduelsSetStatsBarSize, statsBarSize)
            end
            saveConfig()
        end

        minusBtn.Activated:Connect(function()
            statsBarSize = math.max(MIN_BAR_SIZE, statsBarSize - BAR_SIZE_STEP)
            applyBarSize()
        end)
        plusBtn.Activated:Connect(function()
            statsBarSize = math.min(MAX_BAR_SIZE, statsBarSize + BAR_SIZE_STEP)
            applyBarSize()
        end)
    end

    _G.setEditButtonsVisual = mkToggle(pg,"Edit Buttons",function(on)
        if not on then
            pcall(saveBtnPositions)
        end
        editButtonsEnabled=on
        if mobileButtonsEnabled then
            buildMobileButtons()
        end
        saveConfig()
    end)
    if editButtonsEnabled and _G.setEditButtonsVisual then _G.setEditButtonsVisual(true) end

    do
        local row = mkRow(pg, 36)
        mkLabel(row, "UI Size")

        local MIN_UI_SCALE = 0.60
        local MAX_UI_SCALE = 1.15
        local UI_SCALE_STEP = 0.05
        uiScale = math.clamp(tonumber(uiScale) or 0.80, MIN_UI_SCALE, MAX_UI_SCALE)

        local scaleVal = Instance.new("TextLabel", row)
        scaleVal.Size = UDim2.new(0, 48, 0, 20)
        scaleVal.Position = UDim2.new(1, -98, 0.5, -7)
        scaleVal.BackgroundTransparency = 1
        scaleVal.Text = math.floor(uiScale * 100 + 0.5) .. "%"
        scaleVal.TextColor3 = ACCENT_LIGHT
        scaleVal.Font = Enum.Font.GothamBold
        scaleVal.TextSize = 14
        scaleVal.TextXAlignment = Enum.TextXAlignment.Center
        scaleVal.ZIndex = 9

        local minusBtn = Instance.new("TextButton", row)
        minusBtn.Size = UDim2.new(0, 23, 0, 20)
        minusBtn.Position = UDim2.new(1, -57, 0.5, -7)
        minusBtn.BackgroundColor3 = ACCENT_DARK
        minusBtn.BackgroundTransparency = 0.1
        minusBtn.BorderSizePixel = 0
        minusBtn.Text = "-"
        minusBtn.TextColor3 = WHITE
        minusBtn.Font = Enum.Font.GothamBold
        minusBtn.TextSize = 14
        minusBtn.ZIndex = 9
        Instance.new("UICorner", minusBtn).CornerRadius = UDim.new(0, 4)

        local plusBtn = Instance.new("TextButton", row)
        plusBtn.Size = UDim2.new(0, 23, 0, 20)
        plusBtn.Position = UDim2.new(1, -29, 0.5, -7)
        plusBtn.BackgroundColor3 = ACCENT_DARK
        plusBtn.BackgroundTransparency = 0.1
        plusBtn.BorderSizePixel = 0
        plusBtn.Text = "+"
        plusBtn.TextColor3 = WHITE
        plusBtn.Font = Enum.Font.GothamBold
        plusBtn.TextSize = 14
        plusBtn.ZIndex = 9
        Instance.new("UICorner", plusBtn).CornerRadius = UDim.new(0, 4)

        local function applyUIScale()
            uiScale = math.clamp(uiScale, MIN_UI_SCALE, MAX_UI_SCALE)
            scaleVal.Text = math.floor(uiScale * 100 + 0.5) .. "%"
            pcall(function()
                if mainFrame then
                    local scaleController = mainFrame:FindFirstChild("crashduelsUIScale")
                    if scaleController then
                        scaleController.Scale = uiScale
                    end
                end
            end)
            saveConfig()
        end

        minusBtn.Activated:Connect(function()
            uiScale = math.max(MIN_UI_SCALE, uiScale - UI_SCALE_STEP)
            applyUIScale()
        end)

        plusBtn.Activated:Connect(function()
            uiScale = math.min(MAX_UI_SCALE, uiScale + UI_SCALE_STEP)
            applyUIScale()
        end)
    end    setMobileButtonsLockVisual = mkToggle(pg,"Lock Buttons",function(on)
        mobileButtonsLocked=on
        saveConfig()
    end)(mobileButtonsLocked)
    do
        local row=mkRow(pg,32)
        mkLabel(row,"Reset Settings")
        local resetBtn=Instance.new("TextButton",row)
        resetBtn.Size=UDim2.new(0,58 * finalScale,0,23 * finalScale)
        resetBtn.Position=UDim2.new(1,-66 * finalScale,0.5,-13 * finalScale)
        resetBtn.BackgroundColor3=Color3.fromRGB(166,64,22)
        resetBtn.BackgroundTransparency=0.1
        resetBtn.BorderSizePixel=0
        resetBtn.Text="Reset"
        resetBtn.TextColor3=WHITE
        resetBtn.Font=Enum.Font.GothamBold
        resetBtn.TextSize=math.max(8, 10 * finalScale)
        resetBtn.ZIndex=9
        Instance.new("UICorner",resetBtn).CornerRadius=UDim.new(0,4)
        resetBtn.Activated:Connect(function() if _G.crashduelsResetAllSettings then _G.crashduelsResetAllSettings() end end)
    end



    do
        local row = mkRow(pg, 32)
        mkLabel(row, "Reset Buttons")
        local resetBtn=Instance.new("TextButton",row)
        resetBtn.Size=UDim2.new(0,58 * finalScale,0,23 * finalScale)
        resetBtn.Position=UDim2.new(1,-66 * finalScale,0.5,-13 * finalScale)
        resetBtn.BackgroundColor3=Color3.fromRGB(166,64,22)
        resetBtn.BackgroundTransparency=0.1
        resetBtn.BorderSizePixel=0
        resetBtn.Text="Reset"
        resetBtn.TextColor3=WHITE
        resetBtn.Font=Enum.Font.GothamBold
        resetBtn.TextSize=math.max(8,10 * finalScale)
        resetBtn.ZIndex=9
        Instance.new("UICorner",resetBtn).CornerRadius=UDim.new(0,4)
        resetBtn.Activated:Connect(function()
            resetBtnPositions()
            saveConfig()
        end)
    end





pg=tabPages["Keybinds"]
    mkSectionLbl(pg,"Keybinds")
    mkKBRow(pg,"Speed Toggle",KB.SpeedToggle,function() saveConfig() end)
    mkKBRow(pg,"Lagger Toggle",KB.LaggerToggle,function() saveConfig() end)
    mkKBRow(pg,"Hide UI",KB.GuiHide,function() saveConfig() end)
    mkKBRow(pg,"Auto Left",KB.AutoLeft,function() saveConfig() end)
    mkKBRow(pg,"Auto Right",KB.AutoRight,function() saveConfig() end)
    mkKBRow(pg,"Auto Play",KB.AutoPlay,function() saveConfig() end)
    mkKBRow(pg,"Drop Brainrot",KB.DropBrainrot,function() saveConfig() end)
    mkKBRow(pg,"TP Down",KB.TPDown,function() saveConfig() end)
    mkKBRow(pg,"TP Bat",KB.TPBat,function() saveConfig() end)
    do
        local row=mkRow(pg,40)
        mkLabel(row,"Reset Keybinds")
        local btn=Instance.new("TextButton",row)
        btn.Size=UDim2.new(0,110*finalScale,0,28*finalScale)
        btn.Position=UDim2.new(1,-118*finalScale,0.5,-14*finalScale)
        btn.BackgroundColor3=ACCENT_DARK
        btn.BackgroundTransparency=0.08
        btn.BorderSizePixel=0
        btn.Text="RESET KEYBINDS"
        btn.TextColor3=WHITE
        btn.Font=Enum.Font.GothamBlack
        btn.TextSize=math.max(8,10*finalScale)
        btn.AutoButtonColor=false
        btn.ZIndex=10
        Instance.new("UICorner",btn).CornerRadius=UDim.new(0,6)
        addControlEffects(btn,{thickness=1.2,transparency=0.2})
        btn.Activated:Connect(function()
            -- Clear every keyboard/gamepad binding; no action remains bound by default.
            for _,entry in pairs(KB) do
                entry.kb=nil
                entry.gp=nil
                if entry._resetDisplay then
                    pcall(entry._resetDisplay)
                end
            end
            saveConfig()
        end)
    end


    pcall(function() applycrashduelsFont(gui) end)
    switchTab("Speed")

    trackConn(UIS.InputBegan:Connect(function(input,gpe)
        if _anyKeyListening then return end
        if input.UserInputType==Enum.UserInputType.Keyboard then if gpe or UIS:GetFocusedTextBox() then return end elseif not isGamepadInput(input) then return end
        if not isBindableInput(input) then return end
        local kc=input.KeyCode
        if kbMatch(KB.LaggerToggle,kc) then toggleLaggerMode();saveConfig()
        elseif kbMatch(KB.SpeedToggle,kc) then toggleCarryMode();saveConfig()
        elseif kbMatch(KB.DropBrainrot,kc) then runDrop(true)
        elseif kbMatch(KB.TPDown,kc) then
            runTPFloor()
            if mobBtnRefs.tpDown then
                mobBtnRefs.tpDown(true)
                mobBtnRefs.tpDown(false)
            end
        elseif kbMatch(KB.TPBat,kc) then toggleTPBat(); saveConfig()
        elseif kbMatch(KB.AutoLeft,kc) then
            if autoPlayEnabled then stopAutoPlay() end
            autoLeftEnabled=not autoLeftEnabled
            if autoLeftEnabled then
                if autoRightEnabled then autoRightEnabled=false;stopAutoRight();if autoRightSetVisual then autoRightSetVisual(false) end;if mobBtnRefs.autoRight then mobBtnRefs.autoRight(false) end end
                if autoBatEnabled then stopBatAimbot();if autoBatSetVisual then autoBatSetVisual(false) end;if mobBtnRefs.autoBat then mobBtnRefs.autoBat(false) end end
                startAutoLeft();if autoLeftSetVisual then autoLeftSetVisual(true) end;if mobBtnRefs.autoLeft then mobBtnRefs.autoLeft(true) end
            else stopAutoLeft();if autoLeftSetVisual then autoLeftSetVisual(false) end;if mobBtnRefs.autoLeft then mobBtnRefs.autoLeft(false) end end
        elseif kbMatch(KB.AutoRight,kc) then
            if autoPlayEnabled then stopAutoPlay() end
            autoRightEnabled=not autoRightEnabled
            if autoRightEnabled then
                if autoLeftEnabled then autoLeftEnabled=false;stopAutoLeft();if autoLeftSetVisual then autoLeftSetVisual(false) end;if mobBtnRefs.autoLeft then mobBtnRefs.autoLeft(false) end end
                if autoBatEnabled then stopBatAimbot();if autoBatSetVisual then autoBatSetVisual(false) end;if mobBtnRefs.autoBat then mobBtnRefs.autoBat(false) end end
                startAutoRight();if autoRightSetVisual then autoRightSetVisual(true) end;if mobBtnRefs.autoRight then mobBtnRefs.autoRight(true) end
            else stopAutoRight();if autoRightSetVisual then autoRightSetVisual(false) end;if mobBtnRefs.autoRight then mobBtnRefs.autoRight(false) end end
        elseif kbMatch(KB.AutoPlay,kc) then
            toggleAutoPlay()
            saveConfig()
        elseif kbMatch(KB.AutoBat,kc) then
            if autoPlayEnabled then stopAutoPlay() end
            if not autoBatEnabled then
                if autoLeftEnabled then autoLeftEnabled=false;stopAutoLeft();if autoLeftSetVisual then autoLeftSetVisual(false) end;if mobBtnRefs.autoLeft then mobBtnRefs.autoLeft(false) end end
                if autoRightEnabled then autoRightEnabled=false;stopAutoRight();if autoRightSetVisual then autoRightSetVisual(false) end;if mobBtnRefs.autoRight then mobBtnRefs.autoRight(false) end end
                queueAutoBatStart();if autoBatSetVisual then autoBatSetVisual(true) end;if mobBtnRefs.autoBat then mobBtnRefs.autoBat(true) end
            else stopBatAimbot();if autoBatSetVisual then autoBatSetVisual(false) end;if mobBtnRefs.autoBat then mobBtnRefs.autoBat(false) end end
        elseif kbMatch(KB.GuiHide,kc) then
            if mainFrame.Visible then hideMainUI()
            else showMainUI() end
        end
    end))

end


function applySavedConfig()
    local cfg=_G.crashduelsSavedCfg
    if not cfg then return end

    local function lk(e,d)
        if type(d)=="table" then
            e.kb=(d.kb and Enum.KeyCode[d.kb]) or nil
            e.gp=(d.gp and Enum.KeyCode[d.gp]) or nil
        end
    end

    lk(KB.DropBrainrot,cfg.dropBrainrotKey)
    lk(KB.AutoLeft,cfg.autoLeftKey)
    lk(KB.AutoRight,cfg.autoRightKey)
    lk(KB.AutoBat,cfg.autoBatKey)
    lk(KB.AutoPlay,cfg.autoPlayKey)
    lk(KB.LaggerToggle,cfg.laggerToggleKey)
    lk(KB.TPDown,cfg.tpDownKey)
    lk(KB.GuiHide,cfg.guiHideKey)
    lk(KB.SpeedToggle,cfg.speedToggleKey)

    if cfg.normalSpeed~=nil then NS=tonumber(cfg.normalSpeed) or NS end
    if cfg.carrySpeed~=nil then CS=tonumber(cfg.carrySpeed) or CS end
    if cfg.laggerSpeed~=nil then LAGGER_SPEED=tonumber(cfg.laggerSpeed) or LAGGER_SPEED end
    if cfg.laggerCarrySpeed~=nil then LAGGER_CARRY_SPEED=tonumber(cfg.laggerCarrySpeed) or LAGGER_CARRY_SPEED end
    if cfg.carrySpeedActive~=nil then carrySpeedActive=cfg.carrySpeedActive==true end
    if cfg.laggerModeEnabled~=nil then laggerModeEnabled=cfg.laggerModeEnabled==true end
    if cfg.autoCarry~=nil then autoCarryEnabled=cfg.autoCarry==true end
    if cfg.autoLeft~=nil then autoLeftEnabled=cfg.autoLeft==true end
    if cfg.autoRight~=nil then autoRightEnabled=cfg.autoRight==true end
    if cfg.autoBat~=nil then autoBatEnabled=cfg.autoBat==true end
    if cfg.autoPlay~=nil then autoPlayEnabled=cfg.autoPlay==true end
    if cfg.autoSwing~=nil then autoSwingEnabled=cfg.autoSwing==true end
    if cfg.autoMedusa~=nil then autoMedusaEnabled=cfg.autoMedusa==true end
    if cfg.aimbotSpeed~=nil then aimbotSpeed=math.clamp(tonumber(cfg.aimbotSpeed) or 58,1,200) end
    _G.crashduelsAimbotSpeed=aimbotSpeed
    _G.crashduelsAimbotAutoSwing=autoSwingEnabled
    _G.crashduelsAimbotAutoMedusa=autoMedusaEnabled
    if cfg.shinyGraphics~=nil then shinyGraphicsEnabled=cfg.shinyGraphics==true end
    if shinyGraphicsEnabled then pcall(_shinyState.start) else pcall(_shinyState.stop) end
    if cfg.stretchRezValue~=nil then stretchRezValue=math.clamp(tonumber(cfg.stretchRezValue) or 0.70,0.30,1.00) end
    if cfg.displayMode=="FOV" or cfg.displayMode=="STRETCH" or cfg.displayMode=="DEFAULT" then
        displayMode=cfg.displayMode
    elseif cfg.stretchRez==true then
        displayMode="STRETCH"
    end

    if cfg.antiRagdoll~=nil then antiRagdollEnabled=cfg.antiRagdoll==true end
    if cfg.infiniteJump~=nil then infJumpEnabled=cfg.infiniteJump==true end
    if cfg.infiniteJumpMode~=nil then infJumpMode=(cfg.infiniteJumpMode=="MANUAL") and "MANUAL" or "HOLD" end
    if cfg.medusaCounter~=nil then medusaCounterEnabled=cfg.medusaCounter==true end
    if cfg.batCounter~=nil then batCounterEnabled=cfg.batCounter==true end
    if cfg.antiKick~=nil then antiKickEnabled=cfg.antiKick==true end
    if cfg.tpRagdoll~=nil then tpRagdollEnabled=cfg.tpRagdoll==true end
    if cfg.autoSteal~=nil then autoStealEnabled=cfg.autoSteal==true end
    if cfg.autoStealRadius~=nil then autoStealRadius=math.clamp(tonumber(cfg.autoStealRadius) or 62,5,200) end
    if cfg.dropMethod~=nil then dropMethod=(cfg.dropMethod=="Fling" or cfg.dropMethod=="Stand Drop") and "Stand Drop" or "Jump Drop" end
    if cfg.ultraTPDown~=nil then ultraTPDownEnabled=cfg.ultraTPDown==true end
    _G._crashduelsAntiBatSaved=false

    if cfg.fpsBoost~=nil then fpsBoostWanted=cfg.fpsBoost==true end

    if cfg.antiLag~=nil then
        local wantAntiLag = cfg.antiLag==true
        if wantAntiLag then
            antiLagEnabled=false
            pcall(enableAntiLag)
        else
            antiLagEnabled=false
            pcall(disableAntiLag)
        end
    end

    if cfg.displayMode==nil and cfg.stretchRez~=nil then
        displayMode=(cfg.stretchRez==true) and "STRETCH" or "DEFAULT"
    end
    stretchRezEnabled=(displayMode=="STRETCH")
    if cfg.antiDie~=nil then _G.crashduelsTests.test1=cfg.antiDie==true end
    if cfg.bodylock~=nil then _G.crashduelsTests.test2=cfg.bodylock==true end
    if cfg.unwalk~=nil then _G.crashduelsTests.test3=cfg.unwalk==true end

    if cfg.autoTPEnabled~=nil then autoTPEnabled=cfg.autoTPEnabled==true end
    if cfg.autoTPHeight~=nil then autoTPHeight=tonumber(cfg.autoTPHeight) or autoTPHeight end
    if cfg.tpBatMode~=nil then
        tpBatMode=(cfg.tpBatMode=="V1" or cfg.tpBatMode=="V2" or cfg.tpBatMode=="V3") and cfg.tpBatMode or "V1"
    end
    if cfg.tpBatActive~=nil then tpBatActive=cfg.tpBatActive==true end
    if cfg.tpBatDist~=nil then tpBatDist=math.clamp(tonumber(cfg.tpBatDist) or 3,0,3000) end
    if cfg.tpBatSpamJump~=nil then tpBatSpamJump=cfg.tpBatSpamJump==true end
    -- Restore Aimbot Version (Normal/Bypass) and Aimbot Mode (V1/V2)
    if cfg.aimbotVersion~=nil then
        aimbotVersion=(cfg.aimbotVersion=="Bypass") and "Bypass" or "Normal"
    end
    if cfg.aimbotMode~=nil then
        aimbotMode=(cfg.aimbotMode=="V1" or cfg.aimbotMode=="V2" or cfg.aimbotMode=="V3" or cfg.aimbotMode=="V4") and cfg.aimbotMode or "V2"
    end
    _G.crashduelsAimbotMode=aimbotVersion

    if cfg.themeIndex~=nil then themeIndex=math.clamp(tonumber(cfg.themeIndex) or themeIndex,1,8) end

    if cfg.playerESP~=nil then _G.crashduelsVisualTests.test4=cfg.playerESP==true end
    if cfg.visualTest4~=nil then _G.crashduelsVisualTests.test4=cfg.visualTest4==true end

    if cfg.fovValue~=nil then
        fovValue=math.clamp(tonumber(cfg.fovValue) or fovValue,70,120)
        for idx,v in ipairs(fovOptions) do if v==fovValue then fovIndex=idx end end
    end
    if cfg.skyTheme~=nil and SKY_PRESETS[cfg.skyTheme] then currentSkyTheme=cfg.skyTheme end
    if _G.crashduelsAnimations and _G.crashduelsAnimations.setByName then
        local savedAnim=cfg.animationsPack
        if type(savedAnim)=="string" and savedAnim~="" then
            if not pcall(function() return _G.crashduelsAnimations.setByName(savedAnim,true) end) then
                pcall(function() _G.crashduelsAnimations.setByName("Off",true) end)
            end
        else
            pcall(function() _G.crashduelsAnimations.setByName("Off",true) end)
        end
    end
    -- Apply the saved full Kawatan skin through its public API.
    -- The Kawatan module runs in its own loadstring, so its local variables
    -- are intentionally accessed only through _G._KawatanSkinChanger.
    do
        local savedSkin=cfg.skinsPack
        local skinApi=_G._KawatanSkinChanger
        local skinSets=_G._KawatanSkinSets
        if skinApi and skinApi.SetEnabled then
            pcall(function() skinApi.SetEnabled(cfg.skinsEnabled==true) end)
        end
        if skinApi and skinApi.SetSet and type(savedSkin)=="string" and skinSets and skinSets[savedSkin] then
            pcall(function() skinApi.SetSet(savedSkin) end)
        end
    end
    if cfg.ragdollGui~=nil then ragdollGuiEnabled=cfg.ragdollGui==true end
    if cfg.blur~=nil then blurEnabled=cfg.blur==true end
    if cfg.headless~=nil then headlessEnabled=cfg.headless==true end
    if cfg.korblox~=nil then korbloxEnabled=cfg.korblox==true end
    if cfg.kickWarning~=nil then kickWarningEnabled=cfg.kickWarning==true end

    if cfg.mobileButtonsEnabled~=nil then mobileButtonsEnabled=cfg.mobileButtonsEnabled==true end
    if cfg.mobileButtonsLocked~=nil then mobileButtonsLocked=cfg.mobileButtonsLocked==true end
    if cfg.mobileButtonsSize~=nil then mobileButtonsSize=tonumber(cfg.mobileButtonsSize) or mobileButtonsSize end
    if cfg.statsBarSize~=nil then statsBarSize=math.clamp(tonumber(cfg.statsBarSize) or statsBarSize,60,140) end
    if cfg.circleButtonsEnabled~=nil then circleButtonsEnabled=cfg.circleButtonsEnabled==true end
    if cfg.editButtonsEnabled~=nil then editButtonsEnabled=cfg.editButtonsEnabled==true end
    if cfg.uiScale~=nil then uiScale=math.clamp(tonumber(cfg.uiScale) or uiScale, 0.60, 1.15) end
    if cfg.backgroundImage~=nil then backgroundImage=cfg.backgroundImage end
    if cfg.currentBgIndex~=nil then
        currentBgIndex=math.clamp(tonumber(cfg.currentBgIndex) or currentBgIndex,1,#BACKGROUND_IMAGES)
    else
        currentBgIndex=1
    end
    if currentBgIndex < 1 or currentBgIndex > #BACKGROUND_IMAGES then currentBgIndex=1 end
    backgroundImage=BACKGROUND_IMAGES[currentBgIndex] or BACKGROUND_IMAGES[1]
    if cfg.introEnabled~=nil then introEnabled=cfg.introEnabled==true end
    if cfg.uiLocked~=nil then uiLocked=cfg.uiLocked==true end

    if cfg.test~=nil then _G.crashduelsTestEnabled=cfg.test==true end
    if cfg.test4~=nil then _G.crashduelsTests.test4=cfg.test4==true end
    if cfg.test5~=nil then _G.crashduelsTests.test5=cfg.test5==true end
end

applySavedConfig()
if autoCarryEnabled then
    setAutoCarryEnabled(true)
end
if batCounterEnabled and _G.crashduelsSetBatCounter then
    pcall(_G.crashduelsSetBatCounter, true)
end

-- Crash Player ESP runtime, extracted from the disabled Crash UI builder.
_G.crashduelsPlayerESP = _G.crashduelsPlayerESP or {
    enabled = false,
    connection = nil,
    highlights = {},
    tracers = {},
    lastRun = 0
}

local function crashduelsClearPlayerESP()
    local S=_G.crashduelsPlayerESP
    for plr,obj in pairs(S.highlights) do
        pcall(function()
            if obj then obj:Destroy() end
        end)
    end
    S.highlights={}
    for plr,arr in pairs(S.tracers) do
        for _,line in ipairs(arr or {}) do
            pcall(function()
                line.Visible=false
                line:Remove()
            end)
        end
    end
    S.tracers={}
end

local function crashduelsMakePlayerESPTracers()
    local ok=false
    pcall(function() ok=(Drawing and type(Drawing.new)=="function") end)
    if not ok then return nil end

    local outer=Drawing.new("Line")
    outer.Color=Color3.fromRGB(166,64,22)
    outer.Thickness=3
    outer.Transparency=0.85
    outer.Visible=false

    local mid=Drawing.new("Line")
    mid.Color=Color3.fromRGB(255,119,42)
    mid.Thickness=1.8
    mid.Transparency=0.60
    mid.Visible=false

    local core=Drawing.new("Line")
    core.Color=Color3.fromRGB(255,174,112)
    core.Thickness=0.8
    core.Transparency=0.10
    core.Visible=false

    return {outer,mid,core}
end

local function crashduelsUpdatePlayerESP()
    local S=_G.crashduelsPlayerESP
    local now=tick()
    if now-S.lastRun<0.03 then return end
    S.lastRun=now

    if not S.enabled then
        crashduelsClearPlayerESP()
        return
    end

    local cam=workspace.CurrentCamera
    local myChar=LP.Character
    local myRoot=myChar and myChar:FindFirstChild("HumanoidRootPart")
    if not cam or not myRoot then return end

    local myScreen,myOnScreen=cam:WorldToViewportPoint(myRoot.Position)
    local myVec=Vector2.new(myScreen.X,myScreen.Y)
    local playersNow=Players:GetPlayers()
    local playerSet={}
    for _,plr in ipairs(playersNow) do playerSet[plr]=true end

    for plr in pairs(S.highlights) do
        if not playerSet[plr] then
            pcall(function() S.highlights[plr]:Destroy() end)
            S.highlights[plr]=nil
        end
    end
    for plr in pairs(S.tracers) do
        if not playerSet[plr] then
            for _,line in ipairs(S.tracers[plr] or {}) do
                pcall(function() line.Visible=false;line:Remove() end)
            end
            S.tracers[plr]=nil
        end
    end

    for _,plr in ipairs(playersNow) do
        if plr~=LP then
            local char=plr.Character
            local root=char and char:FindFirstChild("HumanoidRootPart")
            local head=char and char:FindFirstChild("Head")
            local hum=char and char:FindFirstChildOfClass("Humanoid")
            local alive=root and head and hum and hum.Health>0

            if alive then
                local highlight=S.highlights[plr]
                if not highlight or not highlight.Parent or highlight.Parent~=char then
                    if highlight then pcall(function() highlight:Destroy() end) end
                    highlight=Instance.new("Highlight")
                    highlight.Name="ESP_Highlight"
                    highlight.FillColor=Color3.fromRGB(255,119,42)
                    highlight.FillTransparency=0.6
                    highlight.OutlineColor=Color3.fromRGB(255,119,42)
                    highlight.OutlineTransparency=0.05
                    highlight.Adornee=char
                    highlight.Parent=char
                    S.highlights[plr]=highlight
                end

                local arr=S.tracers[plr]
                if not arr then
                    arr=crashduelsMakePlayerESPTracers() or {}
                    S.tracers[plr]=arr
                end

                if #arr>0 then
                    local pos,onScreen=cam:WorldToViewportPoint(root.Position)
                    if onScreen and pos.Z>0 and myOnScreen then
                        local dest=Vector2.new(pos.X,pos.Y)
                        for _,line in ipairs(arr) do
                            line.From=myVec
                            line.To=dest
                            line.Visible=true
                        end
                    else
                        for _,line in ipairs(arr) do line.Visible=false end
                    end
                end
            else
                if S.highlights[plr] then
                    pcall(function() S.highlights[plr]:Destroy() end)
                    S.highlights[plr]=nil
                end
                if S.tracers[plr] then
                    for _,line in ipairs(S.tracers[plr] or {}) do
                        pcall(function() line.Visible=false end)
                    end
                end
            end
        end
    end
end

_G.crashduelsPlayerESP.start=function()
    local S=_G.crashduelsPlayerESP
    S.enabled=true
    if not S.connection then
        S.connection=RunService.RenderStepped:Connect(crashduelsUpdatePlayerESP)
    end
end

_G.crashduelsPlayerESP.stop=function()
    local S=_G.crashduelsPlayerESP
    S.enabled=false
    if S.connection then
        S.connection:Disconnect()
        S.connection=nil
    end
    crashduelsClearPlayerESP()
end

Players.PlayerRemoving:Connect(function(plr)
    local S=_G.crashduelsPlayerESP
    if S.highlights[plr] then
        pcall(function() S.highlights[plr]:Destroy() end)
        S.highlights[plr]=nil
    end
    if S.tracers[plr] then
        for _,line in ipairs(S.tracers[plr] or {}) do
            pcall(function() line:Remove() end)
        end
        S.tracers[plr]=nil
    end
end)


-- Bridge: Crash Duels features are controlled by the single CrashDuels interface.
_G.CrashDuelsCrashAPI = {
    setAutoSteal = function(on)
        autoStealEnabled = on == true
        if _G.crashduelsAutoStealSetEnabled then
            local result = _G.crashduelsAutoStealSetEnabled(autoStealEnabled)
            saveConfig()
            return result
        end
    end,
    setAutoTP = function(on)
        autoTPEnabled = on == true
        if autoTPEnabled then startAutoTP() else stopAutoTP() end
        saveConfig()
    end,
    getAutoTP = function() return autoTPEnabled == true end,
    setAutoTPHeight = function(value)
        autoTPHeight = math.clamp(tonumber(value) or autoTPHeight, 0, 500)
        saveConfig()
    end,
    getAutoTPHeight = function() return tonumber(autoTPHeight) or 20 end,
    setAutoLeft = function(on)
        autoLeftEnabled = on == true
        if autoLeftEnabled then
            autoRightEnabled = false
            stopAutoRight()
            startAutoLeft()
        else
            stopAutoLeft()
        end
        saveConfig()
    end,
    setAutoRight = function(on)
        autoRightEnabled = on == true
        if autoRightEnabled then
            autoLeftEnabled = false
            stopAutoLeft()
            startAutoRight()
        else
            stopAutoRight()
        end
        saveConfig()
    end,
    getAutoLeft = function() return autoLeftEnabled == true end,
    getAutoRight = function() return autoRightEnabled == true end,
    getAutoStealEnabled = function() return autoStealEnabled == true end,
    setAutoStealRadius = function(value)
        autoStealRadius = math.clamp(tonumber(value) or autoStealRadius, 5, 200)
        if _G.crashduelsAutoStealSetRadius then
            local result = _G.crashduelsAutoStealSetRadius(autoStealRadius)
            saveConfig()
            return result
        end
        return autoStealRadius
    end,
    getAutoStealRadius = function() return tonumber(autoStealRadius) or 61 end,
    setBatAimbot = function(on)
        if on then startBatAimbot() else stopBatAimbot() end
    end,
    setAimbotMode = function(mode)
        if mode == "V1" or mode == "V2" or mode == "V3" or mode == "V4" then
            aimbotMode = mode
            _G.crashduelsAimbotMode = mode
            saveConfig()
        end
    end,
    setAimbotVersion = function(mode)
        if mode == "Normal" or mode == "Bypass" then aimbotVersion = mode end
    end,
    setTPBat = function(on, mode)
        if mode == "V1" or mode == "V2" or mode == "V3" then tpBatMode = mode end
        if on then setTPBatMode(tpBatMode) else setTPBatMode("Off") end
        saveConfig()
    end,
    setAntiLag = function(on)
        if on then enableAntiLag() else disableAntiLag() end
        saveConfig()
    end,
    setFPSBoost = function(on)
        fpsBoostApi.setEnabled(on == true)
        saveConfig()
    end,
    setSky = function(mode)
        if type(mode) == "string" then
            currentSkyTheme = mode
            CandyApplyCustomSky(mode)
            saveConfig()
        end
    end,
    setKorblox = function(on)
        if _G.crashduelsKorbloxSetEnabled then _G.crashduelsKorbloxSetEnabled(on == true) end
        korbloxEnabled = on == true
        saveConfig()
    end,
    setHeadless = function(on)
        if _G.crashduelsHeadlessSetEnabled then _G.crashduelsHeadlessSetEnabled(on == true) end
        headlessEnabled = on == true
        saveConfig()
    end,
    setBlur = function(on)
        if _G.crashduelsBlurSetEnabled then _G.crashduelsBlurSetEnabled(on == true) end
        blurEnabled = on == true
        saveConfig()
    end,
    setKickWarning = function(on)
        if _G.crashduelsKickWarningSetEnabled then _G.crashduelsKickWarningSetEnabled(on == true) end
        kickWarningEnabled = on == true
        saveConfig()
    end,
    setPlayerESP = function(on)
        if _G.crashduelsPlayerESP then
            if on then _G.crashduelsPlayerESP.start() else _G.crashduelsPlayerESP.stop() end
        end
        if _G.crashduelsVisualTests then _G.crashduelsVisualTests.test4 = on == true end
        saveConfig()
    end,
    setShinyGraphics = function(on)
        if _G.AceShinyGraphics then
            if on then _G.AceShinyGraphics.start() else _G.AceShinyGraphics.stop() end
        end
        shinyGraphicsEnabled = on == true
        saveConfig()
    end,
    setRagdollGui = function(on)
        ragdollGuiEnabled = on == true
        saveConfig()
    end,
    setUnwalk = function(on)
        if _G.crashduelsApplyIntegratedTest then _G.crashduelsApplyIntegratedTest("test3", on == true) end
        if _G.crashduelsTests then _G.crashduelsTests.test3 = on == true end
        saveConfig()
    end,
    setStatsBarSize = function(value)
        local n = math.clamp(tonumber(value) or 100, 60, 140)
        if _G._crashduelsSetStatsBarSize then _G._crashduelsSetStatsBarSize(n) end
        statsBarSize = n
        saveConfig()
    end,
    getVisualState = function()
        return {
            sky = currentSkyTheme or "Off",
            korblox = korbloxEnabled == true,
            headless = headlessEnabled == true,
            blur = blurEnabled == true,
            kickWarning = kickWarningEnabled == true,
            playerESP = _G.crashduelsVisualTests and _G.crashduelsVisualTests.test4 == true or false,
            fpsBoost = fpsBoostWanted == true,
            antiLag = antiLagEnabled == true,
            shiny = shinyGraphicsEnabled == true,
            ragdollGui = ragdollGuiEnabled == true,
            unwalk = _G.crashduelsTests and _G.crashduelsTests.test3 == true or false,
        }
    end,
    setAimbotSpeed = function(value)
        local n = tonumber(value)
        if n then aimbotSpeed = math.clamp(n, 1, 200); _G.crashduelsAimbotSpeed = aimbotSpeed; saveConfig() end
    end,
}
-- buildGui() intentionally omitted: CrashDuels is the only main interface.
-- Restore Aimbot V1-V4 from its dedicated persistent setting after the main
-- configuration has loaded, preventing stale main-config values overriding it.
pcall(function()
    if type(isfile)=="function" and type(readfile)=="function" and isfile("Crash Duels_AimbotVersion.txt") then
        local savedAimbotVersion=readfile("Crash Duels_AimbotVersion.txt")
        if savedAimbotVersion=="V1" or savedAimbotVersion=="V2" or savedAimbotVersion=="V3" or savedAimbotVersion=="V4" then
            aimbotMode=savedAimbotVersion
            _G.crashduelsAimbotSelectedVersion=savedAimbotVersion
            if setAimbotModeVisual then setAimbotModeVisual(savedAimbotVersion) end
            if type(saveConfig)=="function" then saveConfig() end
        end
    end
end)
if autoPlayEnabled then
    task.defer(function()
        if autoPlayEnabled then startAutoPlay() end
    end)
end

loadstring([==[
local SoundService = game:GetService("SoundService")
local CoreGui = game:GetService("CoreGui")

local mainFrame
pcall(function()
    local gui = CoreGui:FindFirstChild("crashduelsUI")
    if gui then mainFrame = gui:FindFirstChild("crashduelsMain", true) end
end)
if not mainFrame then
    pcall(function()
        local pg = game:GetService("Players").LocalPlayer:FindFirstChildOfClass("PlayerGui")
        local gui = pg and pg:FindFirstChild("crashduelsUI")
        if gui then mainFrame = gui:FindFirstChild("crashduelsMain", true) end
    end)
end
if not mainFrame then return end

local clickSound = Instance.new("Sound")
clickSound.Name = "UI_ClickSound"
clickSound.SoundId = "rbxassetid://113397864512278"
clickSound.Volume = 0.20
clickSound.PlaybackSpeed = 0.92
clickSound.Parent = SoundService

local function crashduels(obj)
    if not obj or not obj:IsA("GuiButton") then return end
    if obj:GetAttribute("crashduelsClickSoundCrashDuelsed") then return end
    obj:SetAttribute("crashduelsClickSoundCrashDuelsed", true)
    obj.Activated:Connect(function()
        pcall(function()
            clickSound:Stop()
            clickSound.Volume = 0.20
            clickSound:Play()
        end)
        pcall(function()
            local uiScale = obj:FindFirstChild("crashduelsPressScale")
            if not uiScale then
                uiScale = Instance.new("UIScale")
                uiScale.Name = "crashduelsPressScale"
                uiScale.Scale = 1
                uiScale.Parent = obj
            end
            TweenService:Create(
                uiScale,
                TweenInfo.new(0.08, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
                {Scale = 0.96}
            ):Play()
            task.delay(0.08, function()
                if uiScale and uiScale.Parent then
                    TweenService:Create(
                        uiScale,
                        TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
                        {Scale = 1}
                    ):Play()
                end
            end)
        end)
    end)
end

for _, obj in ipairs(mainFrame:GetDescendants()) do crashduels(obj) end
mainFrame.DescendantAdded:Connect(crashduels)
]==])()
-- Crash mobile buttons omitted; keep CrashDuels mobile buttons only.
loadConfigState()
introEnabled = true
backgroundImage = "rbxassetid://104921212808233"
currentBgIndex = 1

-- FPS Boost now follows the saved Visual toggle instead of enabling unconditionally.

CandyApplyCustomSky(currentSkyTheme)

if introEnabled then
    task.spawn(function()
        runIntro()
    end)
end

-- Speed Bypass module and its extra velocity crashduels removed as requested.

-- ANTI BAT LOGIC
-- Connected to the existing UI toggle: _G._crashduelsSetAntiBat(on)
-- ============================================================
_G.__crashduelsAntiBatChunk = [[
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local LP = Players.LocalPlayer

local enabled = (_G._crashduelsAntiBatSaved == true)
local antiBatConn = nil
local spoofConn = nil
local spoofedVelocity = Vector3.zero
local VS_FAKE = 16
local speed, angle, direction = 10000, 0, 1
local lastTick = 0
local crashduelsInstalled = false

local function isSpoofTarget(part)
    if typeof(part) ~= "Instance" or not part:IsA("BasePart") then return false end
    if part.Name ~= "HumanoidRootPart" then return false end
    local char = LP.Character
    return char ~= nil and part:IsDescendantOf(char)
end

local function installVelocityCrashDuels()
    if crashduelsInstalled then return end
    if not (getrawmetatable and setreadonly and newcclosure and checkcaller) then return end
    local ok = pcall(function()
        local mt = getrawmetatable(game)
        setreadonly(mt, false)
        local oldIndex, oldNewIndex = mt.__index, mt.__newindex
        mt.__index = newcclosure(function(self, key)
            if enabled and not checkcaller()
                and (key == "AssemblyLinearVelocity" or key == "Velocity")
                and isSpoofTarget(self) then
                return spoofedVelocity
            end
            return oldIndex(self, key)
        end)
        mt.__newindex = newcclosure(function(self, key, value)
            if enabled and not checkcaller()
                and (key == "AssemblyLinearVelocity" or key == "Velocity")
                and isSpoofTarget(self) then
                if typeof(value) == "Vector3" then spoofedVelocity = value end
                return
            end
            return oldNewIndex(self, key, value)
        end)
        setreadonly(mt, true)
        crashduelsInstalled = true
    end)
    if not ok then
        pcall(function() setreadonly(getrawmetatable(game), true) end)
    end
end

local function stopAntiBat()
    if antiBatConn then pcall(function() antiBatConn:Disconnect() end); antiBatConn = nil end
    if spoofConn then pcall(function() spoofConn:Disconnect() end); spoofConn = nil end
    speed, angle, direction, lastTick = 10000, 0, 1, 0
    _G._AmbitiousAntiBatSpiking = false
    _G._AmbitiousAntiBatDesiredXZ = nil
    _G._AmbitiousAntiBatEnabled = false
end

local function startAntiBat()
    stopAntiBat()
    installVelocityCrashDuels()
    _G._AmbitiousAntiBatEnabled = true
    lastTick = os.clock()

    local simulationSignal = RunService.PreSimulation or RunService.Stepped
    spoofConn = simulationSignal:Connect(function()
        if not enabled then return end
        local char = LP.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if not char or not hum or not root or hum.Health <= 0 then return end
        local dir = hum.MoveDirection
        if dir.Magnitude > 0.05 then
            spoofedVelocity = Vector3.new(dir.Unit.X * VS_FAKE, root.Velocity.Y, dir.Unit.Z * VS_FAKE)
        else
            spoofedVelocity = Vector3.new(0, root.Velocity.Y, 0)
        end
    end)

    antiBatConn = RunService.Heartbeat:Connect(function()
        if not enabled then return end
        local char = LP.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if not root or not root.Parent or not hum or hum.Health <= 0 then return end
        lastTick = os.clock()
        local originalXZ = Vector3.new(root.AssemblyLinearVelocity.X, 0, root.AssemblyLinearVelocity.Z)
        speed = speed + (50 * direction)
        if speed >= 20000 then speed, direction = 20000, -1
        elseif speed <= 10000 then speed, direction = 10000, 1 end
        angle = angle + (math.random() * 0.5)
        local radius = speed + math.random(-5000, 5000)
        local newX, newZ = math.cos(angle) * radius, math.sin(angle) * radius
        _G._AmbitiousAntiBatSpiking = true
        root.AssemblyLinearVelocity = Vector3.new(newX, root.AssemblyLinearVelocity.Y, newZ)
        task.defer(function()
            RunService.RenderStepped:Wait()
            if root and root.Parent then
                local want = _G._AmbitiousAntiBatDesiredXZ
                if want then
                    root.AssemblyLinearVelocity = Vector3.new(want.X, root.AssemblyLinearVelocity.Y, want.Z)
                else
                    root.AssemblyLinearVelocity = Vector3.new(originalXZ.X, root.AssemblyLinearVelocity.Y, originalXZ.Z)
                end
            end
            _G._AmbitiousAntiBatSpiking = false
        end)
    end)
end

local function setAntiBat(on)
    enabled = (on == true)
    _G._crashduelsAntiBatSaved = enabled
    _G._crashduelsAntiBatEnabled = enabled
    _G._AmbitiousAntiBatEnabled = enabled
    if enabled then startAntiBat() else stopAntiBat() end
end

_G._crashduelsSetAntiBat = setAntiBat
_G._AmbitiousAntiBat = {
    setEnabled = setAntiBat,
    isEnabled = function() return enabled end,
    toggle = function() setAntiBat(not enabled) end,
}

LP.CharacterAdded:Connect(function(char)
    local deadline = os.clock() + 10
    repeat
        if char:FindFirstChild("HumanoidRootPart") and char:FindFirstChildOfClass("Humanoid") then break end
        task.wait(0.05)
    until os.clock() >= deadline
    if enabled then startAntiBat() end
end)

task.spawn(function()
    while true do
        task.wait(0.5)
        if enabled and (not antiBatConn or (lastTick > 0 and os.clock() - lastTick > 1.5)) then
            local char = LP.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            local root = char and char:FindFirstChild("HumanoidRootPart")
            if root and hum and hum.Health > 0 then startAntiBat() end
        end
    end
end)

if enabled then startAntiBat() else stopAntiBat() end
]]

-- Isolate the Anti Bat loader in its own function scope so it does not
-- consume another local register in the already-large main script.
(function()
    if type(loadstring) == "function" then
        local ok, err = pcall(function()
            local chunk = loadstring(_G.__crashduelsAntiBatChunk)
            if type(chunk) ~= "function" then error("loadstring returned no function") end
            chunk()
        end)
        if not ok then warn("[Crash Duels Anti Bat] Failed to load: " .. tostring(err)) end
    else
        warn("[Crash Duels Anti Bat] loadstring is unavailable; Anti Bat logic could not start")
    end
end)()


-- ============================================================
-- Crash Duels Stats Bar (auto-start when the main script is enabled)
-- ============================================================
;(function()
    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local player = Players.LocalPlayer
    if not player then return end
    local playerGui = player:WaitForChild("PlayerGui")

    -- Clean up a previous copy and its FPS connection if the script is run again.
    if _G.__crashduelsStatsFPSConnection then
        pcall(function() _G.__crashduelsStatsFPSConnection:Disconnect() end)
        _G.__crashduelsStatsFPSConnection = nil
    end
    local oldGui = playerGui:FindFirstChild("Crash DuelsStats")
    if oldGui then oldGui:Destroy() end
    local oldStealGui = playerGui:FindFirstChild("crashduelsAutoStealBar")
    if oldStealGui then oldStealGui:Destroy() end
    local oldGalaxyGui = playerGui:FindFirstChild("GalaxyUI")
    if oldGalaxyGui then oldGalaxyGui:Destroy() end

    local gui = Instance.new("ScreenGui")
    gui.Name = "Crash DuelsStats"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = false
    gui.DisplayOrder = 10
    gui.Parent = playerGui

    local bar = Instance.new("Frame")
    bar.Name = "StatsBar"
    bar.AnchorPoint = Vector2.new(0.5, 0)
    bar.Position = UDim2.new(0.5, 0, 0, 50)
    bar.Size = UDim2.new(0, 360, 0, 44)
    bar.BackgroundColor3 = Color3.fromRGB(9, 24, 55)
    bar.BackgroundTransparency = 0.08
    bar.BorderSizePixel = 0
    bar.ClipsDescendants = true
    bar.Active = true
    bar.Parent = gui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 13)
    corner.Parent = bar

    local statsBarUIScale = Instance.new("UIScale")
    statsBarUIScale.Name = "StatsBarUIScale"
    statsBarUIScale.Scale = math.clamp((tonumber(statsBarSize) or 100) / 100, 0.60, 1.40)
    statsBarUIScale.Parent = bar
    _G._crashduelsSetStatsBarSize = function(value)
        statsBarSize = math.clamp(tonumber(value) or 100, 60, 140)
        if statsBarUIScale and statsBarUIScale.Parent then
            statsBarUIScale.Scale = statsBarSize / 100
        end
    end

    -- Decorative background image requested by the user.
    local background = Instance.new("ImageLabel")
    background.Name = "StatsBackgroundImage"
    background.BackgroundTransparency = 1
    background.BorderSizePixel = 0
    background.Position = UDim2.new(0, 0, 0, 0)
    background.Size = UDim2.new(1, 0, 1, 0)
    background.Image = "rbxassetid://122276747876366"
    background.ImageColor3 = Color3.fromRGB(255, 255, 255)
    background.ImageTransparency = 0.18
    background.ScaleType = Enum.ScaleType.Crop
    background.ZIndex = 1
    background.Parent = bar
    local backgroundCorner = Instance.new("UICorner")
    backgroundCorner.CornerRadius = UDim.new(0, 13)
    backgroundCorner.Parent = background

    local gradient = Instance.new("UIGradient")
    gradient.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(91, 42, 19)),
        ColorSequenceKeypoint.new(0.5, Color3.fromRGB(49, 25, 15)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(91, 42, 19))
    })
    gradient.Rotation = 0
    gradient.Parent = bar

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(255, 119, 42)
    stroke.Thickness = 1.4
    stroke.Transparency = 0.12
    stroke.Parent = bar

    -- Drag the Auto Steal / FPS bar with mouse or touch.
    local UserInputService = game:GetService("UserInputService")
    local dragging = false
    local dragStart = nil
    local startPosition = nil
    local dragInput = nil

    bar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPosition = bar.Position
            dragInput = input
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                    dragInput = nil
                end
            end)
        end
    end)

    bar.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input == dragInput
            or input.UserInputType == Enum.UserInputType.MouseMovement) then
            local delta = input.Position - dragStart
            bar.Position = UDim2.new(
                startPosition.X.Scale,
                startPosition.X.Offset + delta.X,
                startPosition.Y.Scale,
                startPosition.Y.Offset + delta.Y
            )
        end
    end)

-- Removed the decorative blue top line as requested.

    local function makeLabel(name, text, position, size, color)
        local label = Instance.new("TextLabel")
        label.Name = name
        label.Position = position
        label.Size = size
        label.BackgroundTransparency = 1
        label.Text = text
        label.TextColor3 = color
        label.TextSize = 12
        label.Font = Enum.Font.GothamBold
        label.TextXAlignment = Enum.TextXAlignment.Center
        label.TextYAlignment = Enum.TextYAlignment.Center
        label.ZIndex = 5
        label.Parent = bar
        return label
    end

    -- FPS stays on the left, the larger brand is centered, and Auto Steal percentage replaces PING.
    local fpsLabel = makeLabel("FPS", "FPS: --", UDim2.new(0, 8, 0, 0), UDim2.new(0, 76, 1, 0), Color3.fromRGB(255, 224, 204))
    fpsLabel.TextSize = 11
    fpsLabel.TextXAlignment = Enum.TextXAlignment.Left
    fpsLabel.TextStrokeColor3 = Color3.fromRGB(3, 16, 40)
    fpsLabel.TextStrokeTransparency = 0.42
    fpsLabel.RichText = true
    fpsLabel.Text = '<font color="#ff9a57">FPS</font> <b>0</b>'

    local brandLabel = makeLabel("Brand", "Crash Duels", UDim2.new(0, 84, 0, 0), UDim2.new(0, 202, 1, 0), Color3.fromRGB(255, 224, 204))
    brandLabel.TextSize = 30
    brandLabel.TextXAlignment = Enum.TextXAlignment.Center
    brandLabel.TextStrokeColor3 = Color3.fromRGB(3, 16, 40)
    brandLabel.TextStrokeTransparency = 0.38

    local stealPercentLabel = makeLabel("AutoStealPercent", "0%", UDim2.new(0, 288, 0, 0), UDim2.new(0, 64, 1, 0), Color3.fromRGB(255, 224, 204))
    stealPercentLabel.TextSize = 13
    stealPercentLabel.TextXAlignment = Enum.TextXAlignment.Center
    stealPercentLabel.TextStrokeColor3 = Color3.fromRGB(3, 16, 40)
    stealPercentLabel.TextStrokeTransparency = 0.38
    stealPercentLabel.ZIndex = 6

    local stealTrack = Instance.new("Frame")
    stealTrack.Name = "StealProgressTrack"
    -- Match the original Auto Steal bar: the blue fill grows across the full
    -- width AND height of the stats bar, instead of appearing as a thin line.
    stealTrack.Position = UDim2.new(0, 0, 0, 0)
    stealTrack.Size = UDim2.new(1, 0, 1, 0)
    stealTrack.BackgroundTransparency = 1
    stealTrack.BorderSizePixel = 0
    stealTrack.ZIndex = 2
    stealTrack.ClipsDescendants = true
    stealTrack.ZIndex = 2
    stealTrack.Parent = bar

    local stealFill = Instance.new("Frame")
    stealFill.Name = "StealProgressFill"
    stealFill.Position = UDim2.new(0, 0, 0, 0)
    stealFill.Size = UDim2.new(0, 0, 1, 0)
    stealFill.BackgroundColor3 = Color3.fromRGB(255, 119, 42)
    stealFill.BackgroundTransparency = 0.22
    stealFill.BorderSizePixel = 0
    stealFill.ZIndex = 2
    stealFill.Parent = stealTrack
    local stealFillCorner = Instance.new("UICorner")
    stealFillCorner.CornerRadius = UDim.new(0, 13)
    stealFillCorner.Parent = stealFill

    -- If Auto Steal created its progress object already, reuse it; otherwise the watcher below
    -- adopts it once the existing logic initializes.
    local function adoptStealProgress()
        local oldFill = _G.__crashduelsAutoStealProgressFill
        if oldFill and oldFill ~= stealFill then
            oldFill.Parent = stealTrack
            oldFill.Position = UDim2.new(0, 0, 0, 0)
            oldFill.Size = UDim2.new(0, 0, 1, 0)
            oldFill.BackgroundColor3 = Color3.fromRGB(255, 119, 42)
            oldFill.BorderSizePixel = 0
            oldFill.ZIndex = 2
            oldFill.BackgroundTransparency = 0.28
            local fillCorner = oldFill:FindFirstChildOfClass("UICorner")
            if not fillCorner then
                fillCorner = Instance.new("UICorner")
                fillCorner.Parent = oldFill
            end
            fillCorner.CornerRadius = UDim.new(0, 13)
            pcall(function() oldFill.Visible = true end)
            stealFill:Destroy()
            stealFill = oldFill
            local oldLabel = _G.__crashduelsAutoStealProgressLabel
            if oldLabel then oldLabel.Visible = false end
        end
        local oldLabel = _G.__crashduelsAutoStealProgressLabel
        if oldLabel and oldLabel:IsA("TextLabel") then
            stealPercentLabel.Text = oldLabel.Text or "0%"
        end
    end
    adoptStealProgress()
    task.spawn(function()
        while gui.Parent do
            adoptStealProgress()
            task.wait(0.25)
        end
    end)

    -- Recolor the actual visible FPS/Auto Steal bar, including the fill and border.
    _G._crashduelsStatsBarApplyTheme = function(newA, newD, newL)
        if not bar or not bar.Parent then return end
        pcall(function()
            bar.BackgroundColor3 = newD or newA
            stroke.Color = newA
            if background and background.Parent then
                background.ImageColor3 = Color3.fromRGB(255, 255, 255)
                background.ImageTransparency = 0.18
            end
            if gradient and gradient.Parent then
                gradient.Color = ColorSequence.new({
                    ColorSequenceKeypoint.new(0, newD or newA),
                    ColorSequenceKeypoint.new(0.5, newA),
                    ColorSequenceKeypoint.new(1, newD or newA)
                })
            end
            if stealFill and stealFill.Parent then
                stealFill.BackgroundColor3 = newA
            end
            if _G.__crashduelsAutoStealProgressFill and _G.__crashduelsAutoStealProgressFill.Parent then
                _G.__crashduelsAutoStealProgressFill.BackgroundColor3 = newA
            end
        end)
    end
    if _G._crashduelsSetStatsBarSize then
        pcall(_G._crashduelsSetStatsBarSize, statsBarSize)
    end
    local currentTheme = _G._crashduelsCurrentTheme
    if currentTheme then
        _G._crashduelsStatsBarApplyTheme(currentTheme.accent, currentTheme.dark, currentTheme.light)
    end

    local frames = 0
    local elapsed = 0
    _G.__crashduelsStatsFPSConnection = RunService.RenderStepped:Connect(function(dt)
        if not gui.Parent then
            if _G.__crashduelsStatsFPSConnection then
                pcall(function() _G.__crashduelsStatsFPSConnection:Disconnect() end)
                _G.__crashduelsStatsFPSConnection = nil
            end
            return
        end
        frames += 1
        elapsed += dt
        if elapsed >= 0.5 then
            local currentFPS = math.floor(frames / elapsed + 0.5)
            fpsLabel.Text = ('<font color="#ff9a57">FPS</font> <b>%d</b>'):format(currentFPS)
            frames = 0
            elapsed = 0
        end
    end)

end)()

