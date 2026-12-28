-- // Fisch Script by [YOUR NAME]
-- // Paste this loadstring on your release page:
-- // loadstring(game:HttpGet("YOUR_RAW_LOADER_URL"))()
-- // ================================================
-- // HOW IT WORKS:
-- // 1. Shows key UI
-- // 2. User enters key -> validated against your Gist
-- // 3. If valid -> fetches script.lua from private GitHub repo
-- // 4. script.lua never touches the user's screen

-- !! FILL THESE IN BEFORE UPLOADING !!
local KEYS_GIST_URL      = "https://gist.githubusercontent.com/FischTechYo/149c2882ede69f0d325402a93f83d91b/raw/keys.txt"
local PRIVATE_SCRIPT_URL = "https://raw.githubusercontent.com/FischTechYo/Fischtech/main/script.lua"
local TOKEN_URL          = "https://raw.githubusercontent.com/FischTechYo/Fischtech/main/token.txt"
local GET_KEY_URL        = "https://linkvertise.com/YOUR_LINK"
local DISCORD_URL        = "https://discord.gg/vXrFBXm5Jj"
local SCRIPT_VERSION     = "1.0.0"

-- ================================================
-- services
-- ================================================
local Players         = game:GetService("Players")
local TweenService    = game:GetService("TweenService")
local HttpService     = game:GetService("HttpService")
local CoreGui         = game:GetService("CoreGui")
local lp              = Players.LocalPlayer
local gui_name        = "FischKeyUI"

-- ================================================
-- destroy any existing instance of this UI
-- ================================================
if CoreGui:FindFirstChild(gui_name) then
    CoreGui:FindFirstChild(gui_name):Destroy()
end

-- ================================================
-- helper: tween shortcut
-- ================================================
local function tween(obj, props, t, style, dir)
    TweenService:Create(obj,
        TweenInfo.new(t or 0.2, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out),
        props
    ):Play()
end

-- ================================================
-- key validation
-- ================================================
local function fetchKeys()
    local ok, result = pcall(function()
        return game:HttpGet(KEYS_GIST_URL, true)
    end)
    if not ok then
        warn("[Fisch] fetchKeys HTTP failed: " .. tostring(result))
        return {}
    end
    if result == nil or result == "" then
        warn("[Fisch] fetchKeys got empty response")
        return {}
    end
    warn("[Fisch] Gist raw response: " .. tostring(result):sub(1, 200))
    local keys = {}
    for line in result:gmatch("[^\r\n]+") do
        local trimmed = line:match("^%s*(.-)%s*$")
        if trimmed ~= "" then
            warn("[Fisch] Loaded key from Gist: [" .. trimmed .. "]")
            keys[trimmed] = true
        end
    end
    return keys
end

-- Decode the expiry timestamp baked into segment 2 of the key.
-- Format: FISCH-<EXPIRY_HEX>-XXXXX-XXXXX-XXXXX
-- Returns the expiry as a Unix timestamp, or nil if malformed.
local function decodeExpiry(key)
    local parts = {}
    for seg in key:gmatch("[^%-]+") do
        table.insert(parts, seg)
    end
    -- must be exactly 5 segments, first must be "FISCH"
    if #parts ~= 5 or parts[1] ~= "FISCH" then
        return nil
    end
    -- segment 2 is expiry as uppercase hex
    local ts = tonumber(parts[2], 16)
    return ts  -- nil if not valid hex
end

local function isValidKey(input)
    warn("[Fisch] Checking key: [" .. tostring(input) .. "]")

    -- 1. check expiry first (no network call needed)
    local expiry = decodeExpiry(input)
    if expiry == nil then
        warn("[Fisch] decodeExpiry returned nil — bad format")
        return false, "Invalid key format."
    end
    warn("[Fisch] Key expiry timestamp: " .. tostring(expiry) .. " | os.time(): " .. tostring(os.time()))
    if os.time() > expiry then
        return false, "Key expired. Get a new one."
    end

    -- 2. check it exists in the Gist
    local keys = fetchKeys()
    if not keys[input] then
        warn("[Fisch] Key not found in Gist table")
        return false, "Key not found."
    end

    return true, "OK"
end

-- ================================================
-- load the actual script from private repo
-- ================================================
local function loadScript()
    local ok, result = pcall(function()
        -- Step 1: fetch the token from your private repo
        -- token.txt contains only one line: your GitHub PAT
        local reqFn = syn and syn.request or (http and http.request) or request
        local tokenResp = reqFn({
            Url    = TOKEN_URL,
            Method = "GET",
        })
        if tokenResp.StatusCode ~= 200 then
            error("Token fetch failed: HTTP " .. tostring(tokenResp.StatusCode))
        end
        local token = tokenResp.Body:match("^%s*(.-)%s*$") -- trim whitespace

        -- Step 2: use that token to fetch script.lua
        local scriptResp = reqFn({
            Url     = PRIVATE_SCRIPT_URL,
            Method  = "GET",
            Headers = {
                ["Authorization"] = "token " .. token,
                ["Accept"]        = "application/vnd.github.v3.raw",
            },
        })
        if scriptResp.StatusCode ~= 200 then
            error("Script fetch failed: HTTP " .. tostring(scriptResp.StatusCode))
        end
        return scriptResp.Body
    end)
    if not ok then
        warn("[Fisch] Failed to fetch script: " .. tostring(result))
        return false
    end
    local fn, err = loadstring(result)
    if not fn then
        warn("[Fisch] Failed to compile script: " .. tostring(err))
        return false
    end
    task.spawn(fn)
    return true
end

-- ================================================
-- BUILD UI  (matches the Rift-style screenshot)
-- ================================================
local sg = Instance.new("ScreenGui")
sg.Name              = gui_name
sg.ResetOnSpawn      = false
sg.ZIndexBehavior    = Enum.ZIndexBehavior.Sibling
sg.DisplayOrder      = 999
sg.Parent            = CoreGui

-- dark blur overlay
local overlay = Instance.new("Frame")
overlay.Size             = UDim2.fromScale(1, 1)
overlay.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
overlay.BackgroundTransparency = 0.45
overlay.BorderSizePixel  = 0
overlay.ZIndex           = 0
overlay.Parent           = sg

-- ── MAIN CARD ────────────────────────────────────
local card = Instance.new("Frame")
card.Name                = "Card"
card.AnchorPoint         = Vector2.new(0.5, 0.5)
card.Position            = UDim2.fromScale(0.5, 0.5)
card.Size                = UDim2.fromOffset(420, 520)
card.BackgroundColor3    = Color3.fromRGB(18, 18, 20)
card.BorderSizePixel     = 0
card.Parent              = sg

local cardCorner = Instance.new("UICorner")
cardCorner.CornerRadius  = UDim.new(0, 14)
cardCorner.Parent        = card

-- subtle border stroke
local cardStroke = Instance.new("UIStroke")
cardStroke.Color         = Color3.fromRGB(50, 50, 55)
cardStroke.Thickness     = 1
cardStroke.Parent        = card

-- ── HEADER ───────────────────────────────────────
local header = Instance.new("Frame")
header.Name              = "Header"
header.Size              = UDim2.new(1, 0, 0, 64)
header.BackgroundTransparency = 1
header.Parent            = card

-- orange accent bar on the left
local accent = Instance.new("Frame")
accent.Size              = UDim2.fromOffset(4, 36)
accent.Position          = UDim2.fromOffset(18, 14)
accent.BackgroundColor3  = Color3.fromRGB(255, 100, 30)
accent.BorderSizePixel   = 0
accent.Parent            = header
Instance.new("UICorner", accent).CornerRadius = UDim.new(1, 0)

local titleLabel = Instance.new("TextLabel")
titleLabel.Position      = UDim2.fromOffset(32, 13)
titleLabel.Size          = UDim2.new(1, -100, 0, 20)
titleLabel.BackgroundTransparency = 1
titleLabel.Font          = Enum.Font.GothamBold
titleLabel.Text          = "Fisch Script"
titleLabel.TextColor3    = Color3.fromRGB(255, 255, 255)
titleLabel.TextSize      = 18
titleLabel.TextXAlignment = Enum.TextXAlignment.Left
titleLabel.Parent        = header

local subtitleLabel = Instance.new("TextLabel")
subtitleLabel.Position   = UDim2.fromOffset(32, 35)
subtitleLabel.Size       = UDim2.new(1, -100, 0, 16)
subtitleLabel.BackgroundTransparency = 1
subtitleLabel.Font       = Enum.Font.Gotham
subtitleLabel.Text       = "Key System  •  v" .. SCRIPT_VERSION
subtitleLabel.TextColor3 = Color3.fromRGB(140, 140, 150)
subtitleLabel.TextSize   = 12
subtitleLabel.TextXAlignment = Enum.TextXAlignment.Left
subtitleLabel.Parent     = header

-- close button
local closeBtn = Instance.new("TextButton")
closeBtn.Size            = UDim2.fromOffset(28, 28)
closeBtn.Position        = UDim2.new(1, -44, 0, 18)
closeBtn.BackgroundColor3 = Color3.fromRGB(40, 40, 44)
closeBtn.BorderSizePixel = 0
closeBtn.Font            = Enum.Font.GothamBold
closeBtn.Text            = "✕"
closeBtn.TextColor3      = Color3.fromRGB(180, 180, 180)
closeBtn.TextSize        = 13
closeBtn.Parent          = header
Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 8)
closeBtn.MouseButton1Click:Connect(function() sg:Destroy() end)

-- divider
local divider = Instance.new("Frame")
divider.Size             = UDim2.new(1, -36, 0, 1)
divider.Position         = UDim2.fromOffset(18, 64)
divider.BackgroundColor3 = Color3.fromRGB(40, 40, 44)
divider.BorderSizePixel  = 0
divider.Parent           = card

-- ── LICENSE KEY SECTION ──────────────────────────
local keyLabel = Instance.new("TextLabel")
keyLabel.Position        = UDim2.fromOffset(20, 82)
keyLabel.Size            = UDim2.new(1, -40, 0, 18)
keyLabel.BackgroundTransparency = 1
keyLabel.Font            = Enum.Font.Gotham
keyLabel.Text            = "License key"
keyLabel.TextColor3      = Color3.fromRGB(160, 160, 170)
keyLabel.TextSize        = 13
keyLabel.TextXAlignment  = Enum.TextXAlignment.Left
keyLabel.Parent          = card

-- input box frame
local inputFrame = Instance.new("Frame")
inputFrame.Position      = UDim2.fromOffset(20, 106)
inputFrame.Size          = UDim2.new(1, -40, 0, 46)
inputFrame.BackgroundColor3 = Color3.fromRGB(26, 26, 30)
inputFrame.BorderSizePixel = 0
inputFrame.Parent        = card
local inputCorner = Instance.new("UICorner")
inputCorner.CornerRadius = UDim.new(0, 10)
inputCorner.Parent       = inputFrame
local inputStroke = Instance.new("UIStroke")
inputStroke.Color        = Color3.fromRGB(55, 55, 60)
inputStroke.Thickness    = 1
inputStroke.Parent       = inputFrame

-- search icon label
local searchIcon = Instance.new("TextLabel")
searchIcon.Position      = UDim2.fromOffset(14, 0)
searchIcon.Size          = UDim2.fromOffset(20, 46)
searchIcon.BackgroundTransparency = 1
searchIcon.Font          = Enum.Font.GothamBold
searchIcon.Text          = "🔑"
searchIcon.TextSize      = 14
searchIcon.Parent        = inputFrame

local keyInput = Instance.new("TextBox")
keyInput.Position        = UDim2.fromOffset(38, 0)
keyInput.Size            = UDim2.new(1, -80, 1, 0)
keyInput.BackgroundTransparency = 1
keyInput.Font            = Enum.Font.Gotham
keyInput.PlaceholderText = "Paste your key..."
keyInput.PlaceholderColor3 = Color3.fromRGB(90, 90, 100)
keyInput.Text            = ""
keyInput.TextColor3      = Color3.fromRGB(230, 230, 230)
keyInput.TextSize        = 14
keyInput.TextXAlignment  = Enum.TextXAlignment.Left
keyInput.ClearTextOnFocus = false
keyInput.Parent          = inputFrame

-- clipboard paste button
local pasteBtn = Instance.new("TextButton")
pasteBtn.Position        = UDim2.new(1, -38, 0, 10)
pasteBtn.Size            = UDim2.fromOffset(26, 26)
pasteBtn.BackgroundColor3 = Color3.fromRGB(38, 38, 42)
pasteBtn.BorderSizePixel = 0
pasteBtn.Font            = Enum.Font.GothamBold
pasteBtn.Text            = "📋"
pasteBtn.TextSize        = 13
pasteBtn.Parent          = inputFrame
Instance.new("UICorner", pasteBtn).CornerRadius = UDim.new(0, 6)
pasteBtn.MouseButton1Click:Connect(function()
    -- Delta exposes getclipboard()
    local ok, cb = pcall(getclipboard)
    if ok and cb then keyInput.Text = cb end
end)

-- ── SUBMIT + GET KEY BUTTONS ─────────────────────
local submitBtn = Instance.new("TextButton")
submitBtn.Position       = UDim2.fromOffset(20, 168)
submitBtn.Size           = UDim2.fromOffset(188, 46)
submitBtn.BackgroundColor3 = Color3.fromRGB(255, 100, 30)
submitBtn.BorderSizePixel = 0
submitBtn.Font           = Enum.Font.GothamBold
submitBtn.Text           = "Submit"
submitBtn.TextColor3     = Color3.fromRGB(255, 255, 255)
submitBtn.TextSize       = 15
submitBtn.Parent         = card
Instance.new("UICorner", submitBtn).CornerRadius = UDim.new(0, 10)

local getKeyBtn = Instance.new("TextButton")
getKeyBtn.Position       = UDim2.fromOffset(216, 168)
getKeyBtn.Size           = UDim2.fromOffset(184, 46)
getKeyBtn.BackgroundColor3 = Color3.fromRGB(28, 28, 32)
getKeyBtn.BorderSizePixel = 0
getKeyBtn.Font           = Enum.Font.GothamBold
getKeyBtn.Text           = "⬡  Get Key"
getKeyBtn.TextColor3     = Color3.fromRGB(255, 100, 30)
getKeyBtn.TextSize       = 15
getKeyBtn.Parent         = card
local getKeyStroke = Instance.new("UIStroke")
getKeyStroke.Color       = Color3.fromRGB(255, 100, 30)
getKeyStroke.Thickness   = 1
getKeyStroke.Parent      = getKeyBtn
Instance.new("UICorner", getKeyBtn).CornerRadius = UDim.new(0, 10)

-- ── STATUS LABEL ─────────────────────────────────
local statusLabel = Instance.new("TextLabel")
statusLabel.Position     = UDim2.fromOffset(20, 222)
statusLabel.Size         = UDim2.new(1, -40, 0, 22)
statusLabel.BackgroundTransparency = 1
statusLabel.Font         = Enum.Font.Gotham
statusLabel.Text         = ""
statusLabel.TextColor3   = Color3.fromRGB(255, 80, 80)
statusLabel.TextSize     = 13
statusLabel.TextXAlignment = Enum.TextXAlignment.Left
statusLabel.Parent       = card

-- ── SKIP / PREMIUM ROW ───────────────────────────
local skipFrame = Instance.new("TextButton")
skipFrame.Position       = UDim2.fromOffset(20, 252)
skipFrame.Size           = UDim2.new(1, -40, 0, 38)
skipFrame.BackgroundColor3 = Color3.fromRGB(26, 26, 30)
skipFrame.BorderSizePixel = 0
skipFrame.Font           = Enum.Font.Gotham
skipFrame.Text           = ""
skipFrame.Parent         = card
Instance.new("UICorner", skipFrame).CornerRadius = UDim.new(0, 10)
local skipStroke = Instance.new("UIStroke")
skipStroke.Color         = Color3.fromRGB(50, 50, 55)
skipStroke.Thickness     = 1
skipStroke.Parent        = skipFrame

local skipIcon = Instance.new("TextLabel")
skipIcon.Position        = UDim2.fromOffset(12, 0)
skipIcon.Size            = UDim2.fromOffset(26, 38)
skipIcon.BackgroundTransparency = 1
skipIcon.Font            = Enum.Font.GothamBold
skipIcon.Text            = "👑"
skipIcon.TextSize        = 16
skipIcon.Parent          = skipFrame

local skipText = Instance.new("TextLabel")
skipText.Position        = UDim2.fromOffset(42, 0)
skipText.Size            = UDim2.new(1, -70, 1, 0)
skipText.BackgroundTransparency = 1
skipText.Font            = Enum.Font.Gotham
skipText.Text            = "Skip keys permanently with Premium"
skipText.TextColor3      = Color3.fromRGB(200, 200, 210)
skipText.TextSize        = 13
skipText.TextXAlignment  = Enum.TextXAlignment.Left
skipText.Parent          = skipFrame

local skipArrow = Instance.new("TextLabel")
skipArrow.Position       = UDim2.new(1, -30, 0, 0)
skipArrow.Size           = UDim2.fromOffset(26, 38)
skipArrow.BackgroundTransparency = 1
skipArrow.Font           = Enum.Font.GothamBold
skipArrow.Text           = "↗"
skipArrow.TextColor3     = Color3.fromRGB(255, 100, 30)
skipArrow.TextSize       = 16
skipArrow.Parent         = skipFrame

-- ── SUPPORTED GAMES SECTION ───────────────────────
local sectionLabel = Instance.new("TextLabel")
sectionLabel.Position    = UDim2.fromOffset(20, 304)
sectionLabel.Size        = UDim2.new(0.5, 0, 0, 20)
sectionLabel.BackgroundTransparency = 1
sectionLabel.Font        = Enum.Font.GothamBold
sectionLabel.Text        = "🎮  Supported games"
sectionLabel.TextColor3  = Color3.fromRGB(220, 220, 230)
sectionLabel.TextSize    = 13
sectionLabel.TextXAlignment = Enum.TextXAlignment.Left
sectionLabel.Parent      = card

local countBadge = Instance.new("TextLabel")
countBadge.Position      = UDim2.fromOffset(192, 305)
countBadge.Size          = UDim2.fromOffset(28, 18)
countBadge.BackgroundColor3 = Color3.fromRGB(40, 40, 44)
countBadge.BorderSizePixel = 0
countBadge.Font          = Enum.Font.GothamBold
countBadge.Text          = "1"
countBadge.TextColor3    = Color3.fromRGB(180, 180, 190)
countBadge.TextSize      = 11
countBadge.Parent        = card
Instance.new("UICorner", countBadge).CornerRadius = UDim.new(0, 5)

-- games grid
local gamesGrid = Instance.new("Frame")
gamesGrid.Position       = UDim2.fromOffset(20, 330)
gamesGrid.Size           = UDim2.new(1, -40, 0, 100)
gamesGrid.BackgroundTransparency = 1
gamesGrid.Parent         = card

local gridLayout = Instance.new("UIGridLayout")
gridLayout.CellSize      = UDim2.new(0.5, -6, 0, 44)
gridLayout.CellPadding   = UDim2.fromOffset(12, 8)
gridLayout.SortOrder     = Enum.SortOrder.LayoutOrder
gridLayout.Parent        = gamesGrid

local gamesList = {
    { name = "Fisch",  status = "● Playing", active = true  },
    { name = "More soon...", status = "",   active = false },
}

for _, g in ipairs(gamesList) do
    local cell = Instance.new("TextButton")
    cell.BackgroundColor3 = g.active and Color3.fromRGB(28, 28, 33) or Color3.fromRGB(22, 22, 26)
    cell.BorderSizePixel  = 0
    cell.Text             = ""
    cell.Parent           = gamesGrid

    local cellCorner = Instance.new("UICorner")
    cellCorner.CornerRadius = UDim.new(0, 8)
    cellCorner.Parent     = cell

    if g.active then
        local cellStroke = Instance.new("UIStroke")
        cellStroke.Color  = Color3.fromRGB(255, 100, 30)
        cellStroke.Thickness = 1
        cellStroke.Parent = cell
    end

    local cellName = Instance.new("TextLabel")
    cellName.Position     = UDim2.fromOffset(10, 6)
    cellName.Size         = UDim2.new(0.6, 0, 0, 18)
    cellName.BackgroundTransparency = 1
    cellName.Font         = Enum.Font.GothamBold
    cellName.Text         = g.name
    cellName.TextColor3   = Color3.fromRGB(220, 220, 230)
    cellName.TextSize     = 13
    cellName.TextXAlignment = Enum.TextXAlignment.Left
    cellName.Parent       = cell

    if g.status ~= "" then
        local cellStatus = Instance.new("TextLabel")
        cellStatus.Position  = UDim2.new(0.6, 0, 0, 7)
        cellStatus.Size      = UDim2.new(0.4, -10, 0, 16)
        cellStatus.BackgroundTransparency = 1
        cellStatus.Font      = Enum.Font.Gotham
        cellStatus.Text      = g.status
        cellStatus.TextColor3 = Color3.fromRGB(80, 220, 100)
        cellStatus.TextSize  = 11
        cellStatus.TextXAlignment = Enum.TextXAlignment.Right
        cellStatus.Parent    = cell
    end
end

-- ── BOTTOM BUTTONS: DISCORD + WEBSITE ────────────
local bottomDivider = Instance.new("Frame")
bottomDivider.Position   = UDim2.new(0, 18, 1, -68)
bottomDivider.Size       = UDim2.new(1, -36, 0, 1)
bottomDivider.BackgroundColor3 = Color3.fromRGB(40, 40, 44)
bottomDivider.BorderSizePixel = 0
bottomDivider.Parent     = card

local discordBtn = Instance.new("TextButton")
discordBtn.Position      = UDim2.new(0, 20, 1, -55)
discordBtn.Size          = UDim2.fromOffset(182, 40)
discordBtn.BackgroundColor3 = Color3.fromRGB(88, 101, 242)
discordBtn.BorderSizePixel = 0
discordBtn.Font          = Enum.Font.GothamBold
discordBtn.Text          = "🎮  Discord"
discordBtn.TextColor3    = Color3.fromRGB(255, 255, 255)
discordBtn.TextSize      = 14
discordBtn.Parent        = card
Instance.new("UICorner", discordBtn).CornerRadius = UDim.new(0, 10)

local websiteBtn = Instance.new("TextButton")
websiteBtn.Position      = UDim2.new(0, 218, 1, -55)
websiteBtn.Size          = UDim2.fromOffset(182, 40)
websiteBtn.BackgroundColor3 = Color3.fromRGB(255, 100, 30)
websiteBtn.BorderSizePixel = 0
websiteBtn.Font          = Enum.Font.GothamBold
websiteBtn.Text          = "🌐  Website"
websiteBtn.TextColor3    = Color3.fromRGB(255, 255, 255)
websiteBtn.TextSize      = 14
websiteBtn.Parent        = card
Instance.new("UICorner", websiteBtn).CornerRadius = UDim.new(0, 10)

-- ── BUTTON LOGIC ─────────────────────────────────
local function setStatus(text, isError)
    statusLabel.Text      = text
    statusLabel.TextColor3 = isError
        and Color3.fromRGB(255, 80, 80)
        or  Color3.fromRGB(80, 220, 100)
end

getKeyBtn.MouseButton1Click:Connect(function()
    setclipboard(GET_KEY_URL)
    setStatus("✓ Link copied! Complete tasks to get your key.", false)
end)

discordBtn.MouseButton1Click:Connect(function()
    setclipboard("https://" .. DISCORD_URL)
    setStatus("✓ Discord invite copied!", false)
end)

websiteBtn.MouseButton1Click:Connect(function()
    setclipboard(GET_KEY_URL)
    setStatus("✓ Website link copied!", false)
end)

skipFrame.MouseButton1Click:Connect(function()
    setclipboard("https://" .. DISCORD_URL)
    setStatus("✓ Join Discord for Premium info!", false)
end)

submitBtn.MouseButton1Click:Connect(function()
    local key = keyInput.Text:match("^%s*(.-)%s*$") -- trim whitespace
    if key == "" then
        setStatus("✗ Please enter a key.", true)
        return
    end

    -- visual feedback
    submitBtn.Text = "Checking..."
    submitBtn.BackgroundColor3 = Color3.fromRGB(180, 70, 20)
    setStatus("🔄 Validating key...", false)
    statusLabel.TextColor3 = Color3.fromRGB(255, 200, 50)

    task.wait(0.1) -- let UI update before blocking http call

    local valid, reason = isValidKey(key)

    if valid then
        setStatus("✓ Key accepted! Loading Fisch Script...", false)
        submitBtn.Text = "✓ Accepted"
        submitBtn.BackgroundColor3 = Color3.fromRGB(50, 200, 90)
        task.wait(0.8)

        -- destroy UI then load
        sg:Destroy()
        local loaded = loadScript()
        if not loaded then
            -- UI is gone so just warn in output
            warn("[Fisch] Script failed to load after key accepted. Check token/URL.")
        end
    else
        setStatus("✗ " .. (reason or "Invalid key.") .. " Click 'Get Key'.", true)
        submitBtn.Text = "Submit"
        submitBtn.BackgroundColor3 = Color3.fromRGB(255, 100, 30)
        tween(card, { Position = UDim2.new(0.5, -6, 0.5, 0) }, 0.05)
        task.wait(0.05)
        tween(card, { Position = UDim2.new(0.5, 6, 0.5, 0) }, 0.05)
        task.wait(0.05)
        tween(card, { Position = UDim2.fromScale(0.5, 0.5) }, 0.05)
    end
end)

-- enter key submits
keyInput.FocusLost:Connect(function(enterPressed)
    if enterPressed then submitBtn.MouseButton1Click:Fire() end
end)

-- card pop-in animation
card.Position = UDim2.new(0.5, 0, 0.6, 0)
card.BackgroundTransparency = 1
tween(card, { Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 0 }, 0.3, Enum.EasingStyle.Back)
