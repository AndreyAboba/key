return function(ctx)
    local MacLib       = ctx and ctx.MacLib or _G.MacLib
    local HttpService  = game:GetService("HttpService")
    local TweenService = game:GetService("TweenService")
    local UserInputService = game:GetService("UserInputService")

    local function Tw(obj, info, goal)
        local t = TweenService:Create(obj, info, goal); t:Play(); return t
    end

    local function isMobile()
        local ok, touch = pcall(function() return UserInputService.TouchEnabled end)
        local ok2, kb = pcall(function() return UserInputService.KeyboardEnabled end)
        return (ok and touch) and not (ok2 and kb)
    end

    local function getHttpRequest()
        return (syn and syn.request)
            or (http and http.request)
            or (type(request) == "function" and request)
            or (type(http_request) == "function" and http_request)
            or nil
    end

    local function extractDiscordCode(urlOrCode)
        if type(urlOrCode) ~= "string" or urlOrCode == "" then return nil end
        local s = urlOrCode
        return s:match("discord%.gg/([%w%-]+)")
            or s:match("discord%.com/invite/([%w%-]+)")
            or s:match("discord%.com/api/invites/([%w%-]+)")
            or ((not s:find("://", 1, true) and s:match("^([%w%-]+)$")) or nil)
    end

    local function copyUrl(url)
        if type(url) ~= "string" or url == "" then return false end
        local ok = false
        pcall(function()
            if type(setclipboard) == "function" then
                setclipboard(url)
                ok = true
            elseif type(toclipboard) == "function" then
                toclipboard(url)
                ok = true
            elseif type(set_clipboard) == "function" then
                set_clipboard(url)
                ok = true
            end
        end)
        return ok
    end

    local function discordInviteLocalhost(code)
        if type(code) ~= "string" or code == "" then return false end
        if isMobile() then return false end
        local req = getHttpRequest()
        if not req then return false end

        local payload = HttpService:JSONEncode({
            cmd   = "INVITE_BROWSER",
            args  = { code = code },
            nonce = HttpService:GenerateGUID(false),
        })

        for port = 6463, 6472 do
            local ok, res = pcall(function()
                return req({
                    Url     = ("http://127.0.0.1:%d/rpc?v=1"):format(port),
                    Method  = "POST",
                    Headers = {
                        ["Content-Type"] = "application/json",
                        ["Origin"]       = "https://discord.com",
                    },
                    Body = payload,
                })
            end)
            if ok and type(res) == "table" then
                local st = tonumber(res.StatusCode or res.Status or res.status_code or 0) or 0
                if st >= 200 and st < 300 then return true end
                local body = res.Body or res.body
                if type(body) == "string" and #body > 0 and st == 0 then return true end
            end
        end
        return false
    end

    local function openUrl(url, kind)
        if type(url) ~= "string" or url == "" then
            return false, "empty"
        end

        copyUrl(url)

        kind = kind or "web"
        if kind == "discord" then
            local code = extractDiscordCode(url)
            if code and discordInviteLocalhost(code) then
                return true, "discord_ipc"
            end
        end

        return false, "clipboard"
    end

    local function MakeGui()
        local newGui = Instance.new("ScreenGui")
        newGui.ScreenInsets    = Enum.ScreenInsets.None
        newGui.ResetOnSpawn    = false
        newGui.ZIndexBehavior  = Enum.ZIndexBehavior.Sibling
        newGui.DisplayOrder    = 2147483647

        local RunService  = game:GetService("RunService")
        local LocalPlayer = game:GetService("Players").LocalPlayer
        local parent = RunService:IsStudio()
            and LocalPlayer:FindFirstChild("PlayerGui")
            or  (gethui and gethui())
            or  (cloneref and cloneref(game:GetService("CoreGui")) or game:GetService("CoreGui"))

        newGui.Parent = parent
        return newGui
    end

    function MacLib:KeySystem(cfg)
        cfg = cfg or {}

        local LUARMOR_LIB_URL = cfg.LuarmorLibraryUrl or "https://sdkapi-public.luarmor.net/library.lua"
        local Luarmor = cfg.Luarmor
        local lrmReady, lrmErr = false, nil

        local LRM_HEADERS = {
            ["User-Agent"] = "Roblox/WinInet",
            ["Accept"]     = "*/*",
        }

        local function _httpGet(url)
            local fn = (syn and syn.request) or (http and http.request)
                or (type(request) == "function" and request)
                or (type(http_request) == "function" and http_request)
            if fn then
                local ok, res = pcall(fn, { Url = url, Method = "GET", Headers = LRM_HEADERS })
                if ok and res then

                    local status = res.StatusCode or res.status_code or res.Status
                    if status == nil or (status >= 200 and status < 300) then
                        local body = res.Body or res.body
                        if type(body) == "string" and #body > 0 then return body end
                    end
                end
            end
            local ok2, body2 = pcall(function() return game:HttpGet(url) end)
            if ok2 and type(body2) == "string" and #body2 > 0 then return body2 end
            return nil
        end

        local function _dumpKeys(t)
            local keys, ok = {}, pcall(function()
                for k in pairs(t) do keys[#keys + 1] = tostring(k) end
            end)
            if not ok or #keys == 0 then return "<empty>" end
            table.sort(keys)
            return table.concat(keys, ", ")
        end

        if type(Luarmor) ~= "table" or type(Luarmor.check_key) ~= "function" then
            local src = _httpGet(LUARMOR_LIB_URL)
            if src then
                warn(("[KeySystem] Luarmor SDK downloaded (%d bytes) from %s"):format(#src, LUARMOR_LIB_URL))
                local ok, lib = pcall(function()
                    local fn = assert(loadstring(src, "=LuarmorSDK"))
                    return fn()
                end)
                if ok and type(lib) == "table" then
                    Luarmor = lib
                    warn("[KeySystem] Luarmor SDK table keys: " .. _dumpKeys(lib))
                else
                    lrmErr = "Luarmor SDK compile/exec failed"
                    warn("[KeySystem] SDK load error: " .. tostring(lib))
                    warn("[KeySystem] first 200 chars of response: " .. src:sub(1, 200))
                end
            else
                lrmErr = "Luarmor SDK download failed"
                warn("[KeySystem] HttpGet/request to " .. LUARMOR_LIB_URL .. " returned nothing usable")
            end
        end

        if type(Luarmor) == "table" then
            local scriptId = cfg.ScriptId or cfg.ScriptID or cfg.script_id
            local hasScriptId = type(scriptId) == "string" and scriptId ~= ""
            if hasScriptId then
                Luarmor.script_id = scriptId
            end

            if hasScriptId and type(Luarmor.check_key) == "function" then
                lrmReady = true
            else
                local reasons = {}
                if not hasScriptId then
                    reasons[#reasons + 1] = "cfg.ScriptId is missing/empty"
                end
                if type(Luarmor.check_key) ~= "function" then
                    reasons[#reasons + 1] = "check_key is " .. type(Luarmor.check_key)
                end
                lrmErr = lrmErr or ("Luarmor not configured: " .. table.concat(reasons, "; "))
                warn("[KeySystem] " .. lrmErr)
            end
        else
            lrmErr = lrmErr or "Luarmor SDK missing"
        end

        local function _env()
            if type(getgenv) == "function" then
                local ok, e = pcall(getgenv)
                if ok and type(e) == "table" then return e end
            end
            return _G
        end

        local function _setScriptKey(key)
            key = tostring(key or "")
            local e = _env()
            e.SCRIPT_KEY = key
            e.script_key = key
            pcall(function() rawset(_G, "SCRIPT_KEY", key) end)
            pcall(function() rawset(_G, "script_key", key) end)
            pcall(function() SCRIPT_KEY = key end)
            pcall(function() script_key = key end)
        end

        local function _friendlyErr(code)
            code = tostring(code or "KEY_INCORRECT")
            local map = {
                KEY_VALID           = "Access granted",
                KEY_EXPIRED         = "Key expired - get a new one",
                KEY_BANNED          = "This key is blacklisted",
                KEY_HWID_LOCKED     = "Key linked to another device - reset HWID via bot",
                KEY_INCORRECT       = "Key is wrong or doesn't exist",
                KEY_INVALID         = "Invalid key format",
                SCRIPT_ID_INCORRECT = "Script ID not found - contact support",
                SCRIPT_ID_INVALID   = "Script ID misconfigured - contact support",
                INVALID_EXECUTOR    = "Executor not supported",
                SECURITY_ERROR      = "Security check failed - try again",
                TIME_ERROR          = "Clock desync - try again",
                UNKNOWN_ERROR       = "Server error - try again later",
            }
            if map[code] then return map[code] end
            if code:match("^http %d+") then return "Server error: " .. code end
            return code
        end

        local function _validateKey(key)
            key = tostring(key or ""):match("^%s*(.-)%s*$") or ""
            if key == "" then return false, "KEY_INVALID", nil end
            if not lrmReady then return false, lrmErr or "Luarmor not ready", nil end
            local ok, status = pcall(function() return Luarmor.check_key(key) end)
            if not ok then return false, "check_key error", nil end
            if type(status) ~= "table" then return false, "Bad response", nil end
            if status.code == "KEY_VALID" then return true, nil, status end
            local err = status.code or status.message or "KEY_INCORRECT"
            return false, tostring(err), status
        end

        local TITLE        = cfg.Title    or "Key System"
        local SUBTITLE     = cfg.Subtitle or "Enter your key to continue."
        local DISCORD_CODE = cfg.DiscordInvite or ""
        local DISCORD_LINK = cfg.DiscordLink or ((DISCORD_CODE ~= "" and ("https://discord.gg/" .. DISCORD_CODE)) or "")
        local MANUAL_TEXT  = cfg.ManualBtnText  or "Get free key"
        local MANUAL_IMG   = cfg.ManualCopyImage or "rbxassetid://90434151822042"
        local DISCORD_IMG  = cfg.DiscordImage    or "rbxassetid://101192191207677"

        local GET_KEY_URL = cfg.GetKeyUrl or cfg.LuarmorGetKeyUrl or ""

        local LOADER_URL = cfg.LoaderUrl or cfg.LuarmorLoaderUrl or ""

        local LT_PRICE = tostring(cfg.LifetimePrice or "$5")
        local LT_TITLE = cfg.LifetimeTitle or ("Lifetime " .. LT_PRICE)
        local LT_HINT  = cfg.LifetimeHint  or "No ads. No daily keys. One payment."

        local LT_URL   = DISCORD_LINK
        if (not LT_URL or LT_URL == "") and DISCORD_CODE ~= "" then
            LT_URL = "https://discord.gg/" .. DISCORD_CODE
        end
        local LT_BTN   = cfg.LifetimeBtnText or ("Buy Lifetime " .. LT_PRICE)
        local LT_ENABLED = cfg.LifetimeEnabled ~= false

        local FALLBACK_DIR = "Syllinse/KeyUI"
        local FALLBACK_KEY = FALLBACK_DIR .. "/key.syl"

        local function _keyPaths()
            local paths = {}
            pcall(function()
                if MacLib and MacLib.SetFolder then
                    pcall(function() MacLib:SetFolder(FALLBACK_DIR) end)
                end
                local folder = MacLib and MacLib.GetFolder and MacLib:GetFolder()
                if type(folder) == "string" and folder ~= "" then
                    table.insert(paths, folder .. "/key.syl")
                end
            end)
            table.insert(paths, FALLBACK_KEY)
            return paths
        end

        local function _ensureDir(path)
            pcall(function()
                if not makefolder then return end
                local dir = tostring(path):match("^(.*)/[^/]+$") or tostring(path):match("^(.*)\[^\]+$")
                if not dir then return end
                if isfolder then
                    if not isfolder(dir) then makefolder(dir) end
                else
                    makefolder(dir)
                end
            end)
        end

        local function updateKeyFile(key)
            key = tostring(key or "")
            for _, path in ipairs(_keyPaths()) do
                pcall(function()
                    if writefile then
                        _ensureDir(path)
                        writefile(path, key)
                    end
                end)
            end
        end

        local function clearKeyFile()
            for _, path in ipairs(_keyPaths()) do
                pcall(function()
                    if isfile and delfile and isfile(path) then delfile(path) end
                end)
            end
        end

        local function readSavedKey()
            for _, path in ipairs(_keyPaths()) do
                local ok, val = pcall(function()
                    if isfile and readfile and isfile(path) then
                        local s = readfile(path)
                        if type(s) == "string" then
                            s = s:match("^%s*(.-)%s*$") or ""
                            if s ~= "" then return s end
                        end
                    end
                    return nil
                end)
                if ok and type(val) == "string" and val ~= "" then return val end
            end
            return nil
        end

        local ksGui = MakeGui()
        ksGui.Name    = "MacLibKeySystem"
        ksGui.Enabled = false

        local blocker = Instance.new("Frame")
        blocker.Name = "Blocker"
        blocker.Size = UDim2.fromScale(1, 1)
        blocker.BackgroundTransparency = 1
        blocker.BorderSizePixel = 0
        blocker.ZIndex = 1
        blocker.Parent = ksGui
        local blockerBtn = Instance.new("TextButton")
        blockerBtn.Size = UDim2.fromScale(1, 1)
        blockerBtn.BackgroundTransparency = 1
        blockerBtn.BorderSizePixel = 0
        blockerBtn.Text = ""
        blockerBtn.AutoButtonColor = false
        blockerBtn.ZIndex = 1
        blockerBtn.Parent = blocker

        local backdrop = Instance.new("Frame")
        backdrop.Name = "Backdrop"
        backdrop.Size = UDim2.fromScale(1, 1)
        backdrop.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
        backdrop.BackgroundTransparency = 1
        backdrop.BorderSizePixel = 0
        backdrop.ZIndex = 2
        backdrop.Parent = ksGui

        local card = Instance.new("Frame")
        card.Name = "Card"
        card.AnchorPoint = Vector2.new(0.5, 0.5)
        card.Position = UDim2.fromScale(0.5, 0.5)
        card.Size = UDim2.fromOffset(430, 0)
        card.AutomaticSize = Enum.AutomaticSize.Y
        card.BackgroundColor3 = Color3.fromRGB(13, 13, 15)
        card.BackgroundTransparency = 1
        card.BorderSizePixel = 0
        card.ZIndex = 3
        card.ClipsDescendants = false
        card.Parent = ksGui
        Instance.new("UICorner", card).CornerRadius = UDim.new(0, 16)

        local cardStroke = Instance.new("UIStroke")
        cardStroke.Color = Color3.fromRGB(255, 255, 255)
        cardStroke.Transparency = 0.90
        cardStroke.Thickness = 1
        cardStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        cardStroke.Parent = card

        local cardPad = Instance.new("UIPadding")
        cardPad.PaddingTop = UDim.new(0, 28)
        cardPad.PaddingBottom = UDim.new(0, 20)
        cardPad.PaddingLeft = UDim.new(0, 24)
        cardPad.PaddingRight = UDim.new(0, 24)
        cardPad.Parent = card

        local cardList = Instance.new("UIListLayout")
        cardList.Padding = UDim.new(0, 10)
        cardList.SortOrder = Enum.SortOrder.LayoutOrder
        cardList.HorizontalAlignment = Enum.HorizontalAlignment.Center
        cardList.Parent = card

        local cardScale = Instance.new("UIScale")
        cardScale.Scale = 0.88
        cardScale.Parent = card

        local function makeLbl(name, size, font, tsize, color, text, align, lo)
            local lbl = Instance.new("TextLabel")
            lbl.Name = name
            lbl.Size = size
            lbl.BackgroundTransparency = 1
            lbl.Font = font
            lbl.TextSize = tsize
            lbl.TextColor3 = color
            lbl.Text = text
            lbl.TextXAlignment = align or Enum.TextXAlignment.Center
            lbl.TextTransparency = 1
            lbl.LayoutOrder = lo
            lbl.Parent = card
            return lbl
        end

        local titleLbl = makeLbl("Title", UDim2.new(1, 0, 0, 26),
            Enum.Font.GothamBold, 20, Color3.fromRGB(235, 235, 235), TITLE,
            Enum.TextXAlignment.Center, 1)
        local subtitleLbl = makeLbl("Subtitle", UDim2.new(1, 0, 0, 16),
            Enum.Font.Gotham, 13, Color3.fromRGB(130, 130, 140), SUBTITLE,
            Enum.TextXAlignment.Center, 2)

        local divider = Instance.new("Frame")
        divider.Size = UDim2.new(1, 0, 0, 1)
        divider.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        divider.BackgroundTransparency = 0.92
        divider.BorderSizePixel = 0
        divider.LayoutOrder = 3
        divider.Parent = card

        local inputFrame = Instance.new("Frame")
        inputFrame.Name = "InputRow"
        inputFrame.Size = UDim2.new(1, 0, 0, 40)
        inputFrame.BackgroundColor3 = Color3.fromRGB(22, 22, 26)
        inputFrame.BorderSizePixel = 0
        inputFrame.LayoutOrder = 4
        inputFrame.Parent = card
        Instance.new("UICorner", inputFrame).CornerRadius = UDim.new(0, 10)

        local inputStroke = Instance.new("UIStroke")
        inputStroke.Color = Color3.fromRGB(255, 255, 255)
        inputStroke.Transparency = 0.88
        inputStroke.Thickness = 1
        inputStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        inputStroke.Parent = inputFrame

        local inputBox = Instance.new("TextBox")
        inputBox.Name = "Input"
        inputBox.AnchorPoint = Vector2.new(0, 0.5)
        inputBox.Position = UDim2.new(0, 14, 0.5, 0)
        inputBox.Size = UDim2.new(1, -100, 0, 28)
        inputBox.BackgroundTransparency = 1
        inputBox.Font = Enum.Font.Gotham
        inputBox.TextSize = 14
        inputBox.TextColor3 = Color3.fromRGB(220, 220, 225)
        inputBox.PlaceholderText = "Paste your key..."
        inputBox.PlaceholderColor3 = Color3.fromRGB(80, 80, 92)
        inputBox.Text = ""
        inputBox.ClearTextOnFocus = true
        inputBox.TextXAlignment = Enum.TextXAlignment.Left
        inputBox.ZIndex = 4
        inputBox.Parent = inputFrame

        local _clearedOnce = false
        inputBox.Focused:Connect(function()
            if not _clearedOnce then
                _clearedOnce = true
            else
                inputBox.ClearTextOnFocus = false
            end
        end)

        local submitBtn = Instance.new("TextButton")
        submitBtn.Name = "Submit"
        submitBtn.AnchorPoint = Vector2.new(1, 0.5)
        submitBtn.Position = UDim2.new(1, -8, 0.5, 0)
        submitBtn.Size = UDim2.fromOffset(72, 28)
        submitBtn.BackgroundColor3 = Color3.fromRGB(40, 120, 255)
        submitBtn.BorderSizePixel = 0
        submitBtn.Font = Enum.Font.GothamSemibold
        submitBtn.TextSize = 13
        submitBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
        submitBtn.Text = "Submit"
        submitBtn.AutoButtonColor = false
        submitBtn.ZIndex = 5
        submitBtn.Parent = inputFrame
        Instance.new("UICorner", submitBtn).CornerRadius = UDim.new(0, 7)

        local statusLbl = Instance.new("TextLabel")
        statusLbl.Name = "Status"
        statusLbl.Size = UDim2.new(1, 0, 0, 14)
        statusLbl.BackgroundTransparency = 1
        statusLbl.Font = Enum.Font.Gotham
        statusLbl.TextSize = 12
        statusLbl.TextColor3 = Color3.fromRGB(100, 100, 110)
        statusLbl.Text = " "
        statusLbl.TextXAlignment = Enum.TextXAlignment.Center
        statusLbl.LayoutOrder = 5
        statusLbl.Parent = card

        local lifetimeCard = Instance.new("Frame")
        lifetimeCard.Name = "Lifetime"
        lifetimeCard.Size = UDim2.new(1, 0, 0, 0)
        lifetimeCard.AutomaticSize = Enum.AutomaticSize.Y
        lifetimeCard.BackgroundColor3 = Color3.fromRGB(28, 22, 10)
        lifetimeCard.BorderSizePixel = 0
        lifetimeCard.LayoutOrder = 6
        lifetimeCard.Visible = LT_ENABLED
        lifetimeCard.Parent = card
        Instance.new("UICorner", lifetimeCard).CornerRadius = UDim.new(0, 12)

        local ltStroke = Instance.new("UIStroke")
        ltStroke.Color = Color3.fromRGB(232, 176, 60)
        ltStroke.Transparency = 0.55
        ltStroke.Thickness = 1
        ltStroke.Parent = lifetimeCard

        local ltPad = Instance.new("UIPadding")
        ltPad.PaddingTop = UDim.new(0, 10)
        ltPad.PaddingBottom = UDim.new(0, 10)
        ltPad.PaddingLeft = UDim.new(0, 12)
        ltPad.PaddingRight = UDim.new(0, 12)
        ltPad.Parent = lifetimeCard

        local ltList = Instance.new("UIListLayout")
        ltList.Padding = UDim.new(0, 5)
        ltList.SortOrder = Enum.SortOrder.LayoutOrder
        ltList.Parent = lifetimeCard

        local ltTop = Instance.new("Frame")
        ltTop.Size = UDim2.new(1, 0, 0, 20)
        ltTop.BackgroundTransparency = 1
        ltTop.LayoutOrder = 1
        ltTop.Parent = lifetimeCard

        local ltBadge = Instance.new("TextLabel")
        ltBadge.Size = UDim2.fromOffset(64, 18)
        ltBadge.Position = UDim2.fromOffset(0, 1)
        ltBadge.BackgroundColor3 = Color3.fromRGB(232, 176, 60)
        ltBadge.BorderSizePixel = 0
        ltBadge.Font = Enum.Font.GothamBold
        ltBadge.TextSize = 10
        ltBadge.TextColor3 = Color3.fromRGB(28, 18, 4)
        ltBadge.Text = "BEST VALUE"
        ltBadge.Parent = ltTop
        Instance.new("UICorner", ltBadge).CornerRadius = UDim.new(0, 5)

        local ltTitle = Instance.new("TextLabel")
        ltTitle.Size = UDim2.new(1, -72, 1, 0)
        ltTitle.Position = UDim2.fromOffset(72, 0)
        ltTitle.BackgroundTransparency = 1
        ltTitle.Font = Enum.Font.GothamSemibold
        ltTitle.TextSize = 13
        ltTitle.TextColor3 = Color3.fromRGB(255, 220, 140)
        ltTitle.TextXAlignment = Enum.TextXAlignment.Left
        ltTitle.Text = LT_TITLE
        ltTitle.Parent = ltTop

        local ltHint = Instance.new("TextLabel")
        ltHint.Size = UDim2.new(1, 0, 0, 14)
        ltHint.BackgroundTransparency = 1
        ltHint.Font = Enum.Font.Gotham
        ltHint.TextSize = 11
        ltHint.TextColor3 = Color3.fromRGB(190, 170, 120)
        ltHint.TextXAlignment = Enum.TextXAlignment.Left
        ltHint.TextYAlignment = Enum.TextYAlignment.Center
        ltHint.TextWrapped = false
        ltHint.TextTruncate = Enum.TextTruncate.AtEnd
        ltHint.Text = LT_HINT
        ltHint.LayoutOrder = 2
        ltHint.Parent = lifetimeCard

        local ltBtn = Instance.new("TextButton")
        ltBtn.Name = "LifetimeBtn"
        ltBtn.Size = UDim2.new(1, 0, 0, 28)
        ltBtn.BackgroundColor3 = Color3.fromRGB(232, 176, 60)
        ltBtn.BorderSizePixel = 0
        ltBtn.Font = Enum.Font.GothamBold
        ltBtn.TextSize = 13
        ltBtn.TextColor3 = Color3.fromRGB(28, 18, 4)
        ltBtn.Text = LT_BTN
        ltBtn.AutoButtonColor = false
        ltBtn.LayoutOrder = 3
        ltBtn.Parent = lifetimeCard
        Instance.new("UICorner", ltBtn).CornerRadius = UDim.new(0, 8)

        local ltSub = Instance.new("TextLabel")
        ltSub.Size = UDim2.new(1, 0, 0, 11)
        ltSub.BackgroundTransparency = 1
        ltSub.Font = Enum.Font.Gotham
        ltSub.TextSize = 9
        ltSub.TextColor3 = Color3.fromRGB(140, 120, 80)
        ltSub.Text = "Free key still works - Lifetime just saves time."
        ltSub.LayoutOrder = 4
        ltSub.Parent = lifetimeCard

        local bottomRow = Instance.new("Frame")
        bottomRow.Name = "BottomRow"
        bottomRow.ClipsDescendants = false
        bottomRow.Size = UDim2.new(1, 0, 0, 48)
        bottomRow.BackgroundTransparency = 1
        bottomRow.LayoutOrder = 7
        bottomRow.Parent = card

        local discordBtn = Instance.new("ImageButton")
        discordBtn.Name = "DiscordBtn"
        discordBtn.AnchorPoint = Vector2.new(0, 0.5)
        discordBtn.Position = UDim2.new(0, 0, 0.5, -4)
        discordBtn.Size = UDim2.fromOffset(32, 32)
        discordBtn.BackgroundColor3 = Color3.fromRGB(88, 101, 242)
        discordBtn.BorderSizePixel = 0
        discordBtn.Image = ""
        discordBtn.AutoButtonColor = false
        discordBtn.ZIndex = 4
        discordBtn.Parent = bottomRow
        Instance.new("UICorner", discordBtn).CornerRadius = UDim.new(1, 0)

        local discordImg = Instance.new("ImageLabel")
        discordImg.AnchorPoint = Vector2.new(0.5, 0.5)
        discordImg.Position = UDim2.fromScale(0.5, 0.5)
        discordImg.Size = UDim2.fromOffset(18, 18)
        discordImg.BackgroundTransparency = 1
        discordImg.Image = DISCORD_IMG
        discordImg.ScaleType = Enum.ScaleType.Fit
        discordImg.ZIndex = 5
        discordImg.Parent = discordBtn

        local clickableLbl = Instance.new("TextLabel")
        clickableLbl.AnchorPoint = Vector2.new(0.5, 0)
        clickableLbl.Position = UDim2.new(0, 16, 1, -10)
        clickableLbl.Size = UDim2.fromOffset(54, 10)
        clickableLbl.BackgroundTransparency = 1
        clickableLbl.Font = Enum.Font.Gotham
        clickableLbl.TextSize = 9
        clickableLbl.TextColor3 = Color3.fromRGB(80, 80, 92)
        clickableLbl.Text = "* Clickable"
        clickableLbl.ZIndex = 4
        clickableLbl.Parent = bottomRow

        local hintLbl = Instance.new("TextLabel")
        hintLbl.AnchorPoint = Vector2.new(0, 0.5)
        hintLbl.Position = UDim2.new(0, 40, 0.5, -4)
        hintLbl.Size = UDim2.new(1, -168, 0, 28)
        hintLbl.BackgroundTransparency = 1
        hintLbl.Font = Enum.Font.Gotham
        hintLbl.TextSize = 11
        hintLbl.TextColor3 = Color3.fromRGB(100, 100, 112)
        hintLbl.Text = "No key? Get free key ->"
        hintLbl.TextXAlignment = Enum.TextXAlignment.Left
        hintLbl.TextYAlignment = Enum.TextYAlignment.Center
        hintLbl.TextWrapped = true
        hintLbl.ZIndex = 4
        hintLbl.Parent = bottomRow

        local manualBtn = Instance.new("TextButton")
        manualBtn.Name = "GetKeyBtn"
        manualBtn.AnchorPoint = Vector2.new(1, 0.5)
        manualBtn.Position = UDim2.new(1, 0, 0.5, -4)
        manualBtn.Size = UDim2.fromOffset(118, 30)
        manualBtn.BackgroundColor3 = Color3.fromRGB(40, 120, 255)
        manualBtn.BorderSizePixel = 0
        manualBtn.Text = ""
        manualBtn.AutoButtonColor = false
        manualBtn.ZIndex = 4
        manualBtn.Parent = bottomRow
        Instance.new("UICorner", manualBtn).CornerRadius = UDim.new(0, 8)

        local manualInnerList = Instance.new("UIListLayout")
        manualInnerList.FillDirection = Enum.FillDirection.Horizontal
        manualInnerList.HorizontalAlignment = Enum.HorizontalAlignment.Center
        manualInnerList.VerticalAlignment = Enum.VerticalAlignment.Center
        manualInnerList.Padding = UDim.new(0, 5)
        manualInnerList.Parent = manualBtn

        local manualIcon = Instance.new("ImageLabel")
        manualIcon.Size = UDim2.fromOffset(14, 14)
        manualIcon.BackgroundTransparency = 1
        manualIcon.Image = MANUAL_IMG
        manualIcon.ImageColor3 = Color3.fromRGB(255, 255, 255)
        manualIcon.ZIndex = 5
        manualIcon.Parent = manualBtn

        local manualLblInner = Instance.new("TextLabel")
        manualLblInner.Size = UDim2.fromOffset(82, 28)
        manualLblInner.BackgroundTransparency = 1
        manualLblInner.Font = Enum.Font.GothamBold
        manualLblInner.TextSize = 12
        manualLblInner.TextColor3 = Color3.fromRGB(255, 255, 255)
        manualLblInner.Text = MANUAL_TEXT
        manualLblInner.TextXAlignment = Enum.TextXAlignment.Left
        manualLblInner.ZIndex = 5
        manualLblInner.Parent = manualBtn

        local EASE_OUT  = TweenInfo.new(0.30, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
        local EASE_IN   = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
        local EASE_SINE = TweenInfo.new(0.16, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
        local HIDE_INFO = TweenInfo.new(0.20, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
        local SHOW_INFO = TweenInfo.new(0.28, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)

        local trySubmit
        local _shown = false
        local _hiding = false

        local function foreachFadeable(fn)
            local roots = { backdrop, card }
            for _, root in ipairs(roots) do
                if root then fn(root) end
            end
            if card then
                for _, d in ipairs(card:GetDescendants()) do
                    fn(d)
                end
            end
        end

        local function snapHidden()
            foreachFadeable(function(inst)
                if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then
                    inst.TextTransparency = 1
                    if inst.BackgroundTransparency < 1 then
                        inst.BackgroundTransparency = 1
                    end
                elseif inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
                    inst.ImageTransparency = 1
                    if inst.BackgroundTransparency < 1 then
                        inst.BackgroundTransparency = 1
                    end
                elseif inst:IsA("Frame") then

                    if inst.BackgroundTransparency < 1 then
                        inst.BackgroundTransparency = 1
                    end
                elseif inst:IsA("UIStroke") then
                    inst.Transparency = 1
                end
            end)
            backdrop.BackgroundTransparency = 1
            card.BackgroundTransparency = 1
        end

        local function snapShown()

            backdrop.BackgroundTransparency = 0.45
            card.BackgroundTransparency = 0
            if cardStroke then cardStroke.Transparency = 0.90 end
            divider.BackgroundTransparency = 0.92

            titleLbl.TextTransparency = 0
            subtitleLbl.TextTransparency = 0
            statusLbl.TextTransparency = 1

            inputFrame.BackgroundTransparency = 0
            if inputStroke then inputStroke.Transparency = 0.88 end
            inputBox.TextTransparency = 0
            submitBtn.TextTransparency = 0
            submitBtn.BackgroundTransparency = 0

            if lifetimeCard and lifetimeCard.Visible then
                lifetimeCard.BackgroundTransparency = 0
                if ltStroke then ltStroke.Transparency = 0.55 end
                ltBadge.TextTransparency = 0
                ltBadge.BackgroundTransparency = 0
                ltTitle.TextTransparency = 0
                ltHint.TextTransparency = 0
                ltBtn.TextTransparency = 0
                ltBtn.BackgroundTransparency = 0
                ltSub.TextTransparency = 0
            end

            discordBtn.BackgroundTransparency = 0
            discordImg.ImageTransparency = 0
            clickableLbl.TextTransparency = 0
            hintLbl.TextTransparency = 0
            manualBtn.BackgroundTransparency = 0
            manualIcon.ImageTransparency = 0
            manualLblInner.TextTransparency = 0
        end

        local function tweenFadeOut(inst, info)
            if not inst then return end
            if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then
                Tw(inst, info, { TextTransparency = 1 })

                if inst.BackgroundTransparency < 0.99 then
                    Tw(inst, info, { BackgroundTransparency = 1 })
                end
            elseif inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
                Tw(inst, info, { ImageTransparency = 1 })
                if inst.BackgroundTransparency < 0.99 then
                    Tw(inst, info, { BackgroundTransparency = 1 })
                end
            elseif inst:IsA("Frame") then
                if inst.BackgroundTransparency < 0.99 then
                    Tw(inst, info, { BackgroundTransparency = 1 })
                end
            elseif inst:IsA("UIStroke") then
                Tw(inst, info, { Transparency = 1 })
            end
        end

        local function setStatus(msg, color)
            statusLbl.TextTransparency = 0
            statusLbl.TextColor3 = color or Color3.fromRGB(100, 100, 110)
            statusLbl.Text = msg
        end

        local function showAnim()
            if _hiding then return end
            ksGui.Enabled = true
            _shown = true
            snapShown()
            cardScale.Scale = 0.88

            Tw(backdrop, SHOW_INFO, { BackgroundTransparency = 0.45 })
            Tw(cardScale, EASE_OUT, { Scale = 1 })
            Tw(titleLbl, SHOW_INFO, { TextTransparency = 0 })
            Tw(subtitleLbl, SHOW_INFO, { TextTransparency = 0 })

            task.defer(function()
                if not lrmReady then
                    setStatus(_friendlyErr(lrmErr or "Luarmor not ready"), Color3.fromRGB(210, 70, 70))
                end

                local prefill = nil
                if type(cfg.PrefillKey) == "string" then
                    prefill = cfg.PrefillKey:match("^%s*(.-)%s*$")
                    if prefill == "" then prefill = nil end
                end
                if not prefill then
                    pcall(function()
                        local e = (type(getgenv) == "function" and getgenv()) or _G
                        if type(e) == "table" and type(e.SCRIPT_KEY) == "string" then
                            local s = e.SCRIPT_KEY:match("^%s*(.-)%s*$") or ""
                            if s ~= "" then prefill = s end
                        end
                    end)
                end
                if not prefill then
                    pcall(function()
                        local s = rawget(_G, "SCRIPT_KEY")
                        if type(s) == "string" then
                            s = s:match("^%s*(.-)%s*$") or ""
                            if s ~= "" then prefill = s end
                        end
                    end)
                end
                if not prefill then
                    prefill = readSavedKey()
                end

                if prefill and prefill ~= "" then
                    inputBox.Text = prefill
                    inputBox.ClearTextOnFocus = false
                    if lrmReady then
                        task.wait(0.35)
                        trySubmit(true)
                    end
                end
            end)
        end

        local function hideAnim(callback)
            if _hiding then
                if callback then task.defer(callback) end
                return
            end
            if not _shown and not ksGui.Enabled then
                if callback then task.defer(callback) end
                return
            end
            _hiding = true

            foreachFadeable(function(inst)
                tweenFadeOut(inst, HIDE_INFO)
            end)
            Tw(backdrop, HIDE_INFO, { BackgroundTransparency = 1 })
            Tw(card, HIDE_INFO, { BackgroundTransparency = 1 })

            local t = Tw(cardScale, EASE_IN, { Scale = 0.90 })
            t.Completed:Connect(function()
                snapHidden()
                ksGui.Enabled = false
                _shown = false
                _hiding = false
                if callback then callback() end
            end)
        end

        local function shakeAnim()
            local offsets = { 9, -9, 6, -6, 3, -3, 0 }
            local function step(i)
                if i > #offsets then return end
                Tw(card, TweenInfo.new(0.04, Enum.EasingStyle.Sine), {
                    Position = UDim2.new(0.5, offsets[i], 0.5, 0)
                }).Completed:Connect(function() step(i + 1) end)
            end
            step(1)
        end

        local function showFailStatus(msg)
            setStatus(msg, Color3.fromRGB(210, 70, 70))
            inputFrame.BackgroundColor3 = Color3.fromRGB(46, 14, 14)
            Tw(inputStroke, EASE_SINE, { Color = Color3.fromRGB(210, 70, 70), Transparency = 0.3 })
            shakeAnim()
            task.delay(0.75, function()
                Tw(inputFrame, EASE_SINE, { BackgroundColor3 = Color3.fromRGB(22, 22, 26) })
                Tw(inputStroke, TweenInfo.new(0.3), { Transparency = 0.88, Color = Color3.fromRGB(255, 255, 255) })
                Tw(statusLbl, TweenInfo.new(0.3), { TextTransparency = 1 })
            end)
        end

        function trySubmit(isAuto)
            local entered = tostring(inputBox.Text or ""):match("^%s*(.-)%s*$") or ""
            if entered == "" then return end
            inputBox.ClearTextOnFocus = false
            if not lrmReady then
                showFailStatus(_friendlyErr(lrmErr or "Luarmor not ready"))
                if cfg.onIncorrect then task.spawn(cfg.onIncorrect, entered, lrmErr) end
                return
            end
            setStatus("Checking...", Color3.fromRGB(100, 100, 110))
            local ok, err, raw = _validateKey(entered)
            if ok then
                _setScriptKey(entered)
                updateKeyFile(entered)
                setStatus("Access granted", Color3.fromRGB(55, 210, 95))
                inputFrame.BackgroundColor3 = Color3.fromRGB(18, 52, 28)
                Tw(inputStroke, EASE_SINE, { Color = Color3.fromRGB(55, 210, 95), Transparency = 0.3 })
                Tw(cardScale, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.04 })
                task.delay(0.18, function()
                    Tw(cardScale, TweenInfo.new(0.12, Enum.EasingStyle.Sine), { Scale = 1 })
                end)
                task.delay(0.55, function()
                    hideAnim(function()
                        if cfg.onCorrect then
                            task.spawn(cfg.onCorrect, entered, raw)
                        elseif LOADER_URL ~= "" then

                            task.spawn(function()
                                local runOk, runErr = pcall(function()
                                    loadstring(game:HttpGet(LOADER_URL))()
                                end)
                                if not runOk then
                                    warn("[Syllinse] Loader failed: " .. tostring(runErr))
                                end
                            end)
                        end
                    end)
                end)
            else

                local wasCleared = false
                if err == "KEY_EXPIRED" then
                    clearKeyFile()
                    wasCleared = true
                end
                if isAuto and wasCleared then
                    inputBox.Text = ""
                    inputBox.ClearTextOnFocus = true
                    _clearedOnce = false
                end
                if err == "KEY_BANNED" then
                    showFailStatus(_friendlyErr(err))
                    pcall(function()
                        game:GetService("Players").LocalPlayer:Kick("Key blacklisted")
                    end)
                else
                    local msg = _friendlyErr(err)
                    if isAuto and wasCleared then msg = msg .. " - saved key cleared" end
                    showFailStatus(msg)
                end
                if cfg.onIncorrect then task.spawn(cfg.onIncorrect, entered, err) end
            end
        end

        submitBtn.Activated:Connect(function() trySubmit(false) end)
        inputBox.FocusLost:Connect(function(enter)
            if enter then trySubmit(false) end
        end)

        submitBtn.MouseEnter:Connect(function() Tw(submitBtn, EASE_SINE, { BackgroundColor3 = Color3.fromRGB(65, 140, 255) }) end)
        submitBtn.MouseLeave:Connect(function() Tw(submitBtn, EASE_SINE, { BackgroundColor3 = Color3.fromRGB(40, 120, 255) }) end)
        manualBtn.MouseEnter:Connect(function() Tw(manualBtn, EASE_SINE, { BackgroundColor3 = Color3.fromRGB(65, 140, 255) }) end)
        manualBtn.MouseLeave:Connect(function() Tw(manualBtn, EASE_SINE, { BackgroundColor3 = Color3.fromRGB(40, 120, 255) }) end)
        discordBtn.MouseEnter:Connect(function() Tw(discordBtn, EASE_SINE, { BackgroundColor3 = Color3.fromRGB(110, 125, 255) }) end)
        discordBtn.MouseLeave:Connect(function() Tw(discordBtn, EASE_SINE, { BackgroundColor3 = Color3.fromRGB(88, 101, 242) }) end)
        ltBtn.MouseEnter:Connect(function() Tw(ltBtn, EASE_SINE, { BackgroundColor3 = Color3.fromRGB(245, 195, 80) }) end)
        ltBtn.MouseLeave:Connect(function() Tw(ltBtn, EASE_SINE, { BackgroundColor3 = Color3.fromRGB(232, 176, 60) }) end)

        local function statusFromOpen(mode, okColor)
            if mode == "discord_ipc" then
                setStatus("Opened Discord + link copied", okColor)
            else
                setStatus("Link copied - paste in browser", okColor)
            end
            task.delay(2.2, function()
                Tw(statusLbl, TweenInfo.new(0.3), { TextTransparency = 1 })
            end)
        end

        local function openDiscord()
            local link = DISCORD_LINK
            if (not link or link == "") and DISCORD_CODE ~= "" then
                link = "https://discord.gg/" .. DISCORD_CODE
            end
            if not link or link == "" then
                setStatus("Discord link not configured", Color3.fromRGB(210, 70, 70))
                return
            end
            local _, mode = openUrl(link, "discord")
            statusFromOpen(mode, Color3.fromRGB(88, 150, 255))
        end
        discordBtn.Activated:Connect(function() task.spawn(openDiscord) end)

        local _getKeyBusy = false
        local function getFreeKey()
            if _getKeyBusy then return end
            _getKeyBusy = true
            task.spawn(function()
                local function finish()
                    task.delay(1.6, function()
                        manualLblInner.Text = MANUAL_TEXT
                        manualIcon.ImageColor3 = Color3.fromRGB(255, 255, 255)
                        _getKeyBusy = false
                    end)
                end

                if GET_KEY_URL == "" then
                    setStatus("Get-key link not configured", Color3.fromRGB(210, 70, 70))
                    finish()
                    return
                end

                setStatus("Copying link...", Color3.fromRGB(100, 100, 110))

                local copied = copyUrl(GET_KEY_URL)
                manualLblInner.Text = "Copied!"
                manualIcon.ImageColor3 = Color3.fromRGB(60, 210, 95)
                if copied then
                    setStatus("Link copied - paste in browser", Color3.fromRGB(55, 210, 95))
                else
                    setStatus("Copy failed - no setclipboard", Color3.fromRGB(210, 70, 70))
                end
                finish()
            end)
        end
        manualBtn.Activated:Connect(getFreeKey)

        local _ltBusy = false
        ltBtn.Activated:Connect(function()
            if _ltBusy then return end
            _ltBusy = true
            task.spawn(function()
                openDiscord()
                task.delay(1.5, function() _ltBusy = false end)
            end)
        end)

        local KSFunctions = {}
        function KSFunctions:Show() showAnim() end
        function KSFunctions:Hide() hideAnim() end
        function KSFunctions:Destroy()
            hideAnim(function() ksGui:Destroy() end)
        end
        function KSFunctions:SetKey(key)
            key = tostring(key or "")
            _setScriptKey(key)
            updateKeyFile(key)
        end
        function KSFunctions:GetLuarmor()
            return Luarmor
        end
        function KSFunctions:OpenKeyLink()
            getFreeKey()
        end
        return KSFunctions
    end
end
