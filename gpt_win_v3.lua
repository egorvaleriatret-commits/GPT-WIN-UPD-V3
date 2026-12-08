local SHOW_INTRO = true
local ICON = "rbxassetid://10734975692"
local BRUTE = { 58, -58, 86, -86, 0 }
local WB_HITBOXES = { "head", "chest", "pelvis" }
local HIT_IMAGES = {
    "rbxassetid://6998030202", "rbxassetid://11102622954", "rbxassetid://9776220896",
    "rbxassetid://6998152591", "rbxassetid://6998030955", "rbxassetid://7284437208",
    "rbxassetid://12316920007", "rbxassetid://6449528328",
}

local sw, sh = render.screen_size()

local function clampN(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function norm(a)
    return (a + 180) % 360 - 180
end

local function lp()
    return entity.get_local_player()
end

local function alive(p)
    return p ~= nil and entity.is_alive(p)
end

local function kbOn(h)
    local v = h:get()
    if type(v) == "boolean" then return v end
    if type(v) == "string" and v ~= "" then return input.is_key_down(v) end
    return false
end

local function eyePos()
    local ok, v = pcall(function() return client.eye_position() end)
    if ok and v then return v end
    local me = lp()
    if me then
        local ok2, h = pcall(entity.get_player_hitbox_position, me, "head")
        if ok2 then return h end
    end
    return nil
end

local function dmgInfo(from, p, hitbox)
    local ok, d, wb, walls = pcall(rage.get_damage, from, p, hitbox)
    if ok and type(d) == "number" then return d, wb == true, walls or 0 end
    return 0, false, 0
end

local function dmgTo(from, p, hitbox)
    local d = dmgInfo(from, p, hitbox)
    return d
end

local function clear(from, to, who)
    local frac, ent = trace.line(from, to)
    if frac >= 0.99 then return true end
    if ent ~= nil and who ~= nil then
        if ent == who then return true end
        local s = entity.get_player_slot(who)
        if s ~= nil and ent == s then return true end
        local ok, ch = pcall(function() return who.Character end)
        if ok and ch ~= nil and ent == ch then return true end
    end
    return false
end

local function hum()
    local p = lp()
    local c = p and p.Character
    if not c then return nil end
    return c:FindFirstChildOfClass("Humanoid")
end

local function rootPart()
    local p = lp()
    local c = p and p.Character
    if not c then return nil end
    return c:FindFirstChild("HumanoidRootPart")
end

local function isScout()
    local w = weapon.get_active()
    return w ~= nil and (w.id == "Scout" or w.name == "SSG 08")
end

local function predictEye(eye, ticks)
    if not eye or ticks <= 0 then return nil end
    local me = lp()
    if not me then return nil end
    local ok, fut = pcall(movement.predict_position, me, ticks)
    if not ok or not fut then return nil end
    local now = entity.get_player_position(me)
    if not now then return nil end
    return eye + (fut - now)
end

local S = { stopped = false, walk = 16, lagOff = false, aaWas = false, resWas = false,
            hbWas = false, fhWas = false, wasDead = true, hp = 100, holdTo = -100 }
local A = { inv = false, lastFlip = 0, phase = 0, nextHold = 0, mod = nil, reactUntil = 0,
            shiftLast = -100, nmPresent = false, def = false }
local T = { on = false, who = nil, last = -100 }
local IQ = { target = nil, last = -100, dtLast = -100 }
local ADT = { last = -100 }
local NM = { last = -1000 }
local UW = { holdTo = -100, scan = -100, last = -100, active = false, live = false, target = nil }
local FG = { list = {}, scan = -1000, evading = false, last = -100 }
local GH = { on = false, phase = 0 }
local R = {}
local RG = { md = nil, hc = nil }
local H = { img = nil, t = -100 }
local C = { key = "" }
local I = {}

local function stateOf(slot)
    local st = R[slot]
    if not st then
        st = { miss = 0, stage = 1, mem = {}, memN = {}, lastOff = 0, lastState = "Stand",
               smart = false, smartTick = -100, nm = false, hist = {}, sampTick = -100,
               jit = 0, free = 0, freeTick = -100, bad = {}, fired = {}, firedN = 0 }
        R[slot] = st
    end
    return st
end

local function zeroVel()
    local r = rootPart()
    if r then
        local v = r.AssemblyLinearVelocity
        if math.abs(v.X) > 0.05 or math.abs(v.Z) > 0.05 then
            r.AssemblyLinearVelocity = Vector3.new(0, v.Y, 0)
        end
    end
end

local function stopOn()
    local h = hum()
    if h and not S.stopped then
        local w = h.WalkSpeed
        if w and w > 0 then S.walk = w end
        h.WalkSpeed = 0
        S.stopped = true
    end
    if S.stopped then zeroVel() end
end

local function stopOff()
    if S.stopped then
        local h = hum()
        if h then h.WalkSpeed = S.walk end
        S.stopped = false
    end
end

local wmBg = Drawing.new("Square")
wmBg.Size = Vector2.new(150, 18)
wmBg.Position = Vector2.new(12, 100)
wmBg.Color = Color3.fromRGB(255, 105, 180)
wmBg.Filled = true
wmBg.Rounding = 4
wmBg.Transparency = 0.6
wmBg.Visible = true

local wmText = Drawing.new("Text")
wmText.Text = "femboy gpt win 🖤"
wmText.Size = 11
wmText.Position = Vector2.new(20, 102)
wmText.Color = Color3.fromRGB(255, 255, 255)
wmText.Outline = true
wmText.OutlineColor = Color3.fromRGB(0, 0, 0)
wmText.Visible = true

local indBg = Drawing.new("Square")
indBg.Size = Vector2.new(130, 46)
indBg.Position = Vector2.new(12, 125)
indBg.Color = Color3.fromRGB(20, 20, 25)
indBg.Filled = true
indBg.Rounding = 6
indBg.Transparency = 0.6
indBg.Visible = false

local indText = Drawing.new("Text")
indText.Size = 13
indText.Position = Vector2.new(20, 132)
indText.Color = Color3.fromRGB(255, 255, 255)
indText.Outline = true
indText.OutlineColor = Color3.fromRGB(0, 0, 0)
indText.Visible = false

if SHOW_INTRO then
    I.bg = Drawing.new("Square")
    I.bg.Size = Vector2.new(sw, sh)
    I.bg.Position = Vector2.new(0, 0)
    I.bg.Color = Color3.fromRGB(0, 0, 0)
    I.bg.Transparency = 0.5
    I.bg.Filled = true
    I.bg.Visible = true

    I.text = Drawing.new("Text")
    I.text.Text = ""
    I.text.Size = 40
    I.text.Center = true
    I.text.Outline = true
    I.text.OutlineColor = Color3.fromRGB(0, 0, 0)
    I.text.Color = Color3.fromRGB(255, 105, 180)
    I.text.Transparency = 1
    I.text.Visible = true
    I.text.Position = Vector2.new(sw / 2, sh / 2 - 50)

    task.spawn(function()
        local text = "FEMBOY GPT WIN"
        for i = 1, #text do
            if not I.text then return end
            I.text.Text = string.sub(text, 1, i)
            task.wait(0.06)
        end
        task.wait(0.8)
        for i = 1, 20 do
            if not I.text then return end
            I.text.Transparency = 1 - (i / 20)
            I.bg.Transparency = 0.5 * (1 - (i / 20))
            task.wait(0.03)
        end
        if I.text then I.text:Remove(); I.text = nil end
        if I.bg then I.bg:Remove(); I.bg = nil end
    end)
end

local UI = {}

local tR = menu.new_tab("gpt.win Rage", ICON)
local tA = menu.new_tab("gpt.win AA", ICON)
local tS = menu.new_tab("gpt.win Resolver", ICON)
local tE = menu.new_tab("gpt.win Exploits", ICON)

local sIq = tR:new_section("Instant Stop", "Left")
UI.iqOn = sIq:new_toggle("Instant Stop on Lethal", true)
UI.iqDt = sIq:new_toggle("Counter DT on Lethal", true)
UI.autoStop = sIq:new_toggle("Auto Peek Stop on Visible Target", true)
UI.stopHold = sIq:new_slider("Sticky Stop Hold", 0, 32, 6, 0, "t")
sIq:new_button("Restore Move", function() stopOff() end)

local sFh = tR:new_section("Force Hit", "Left")
UI.fhOn = sFh:new_toggle("Enable Force Hit", false)
UI.fhKey = sFh:new_keybind("Force Hit Key", "Hold", "F")
UI.fhAngle = sFh:new_slider("Yaw Force", -180, 180, 180, 0, "°")

local sDt = tR:new_section("Auto DoubleTap", "Right")
UI.autoDt = sDt:new_toggle("Auto DoubleTap", false)
UI.autoDtKey = sDt:new_keybind("AutoDT Key", "Always", "T")
UI.autoDtGap = sDt:new_slider("Min Gap", 2, 32, 2, 0, "t")

local sJs = tR:new_section("Jump Scout", "Right")
UI.jsOn = sJs:new_toggle("Jump Scout (air hitchance)", true)
UI.jsHC = sJs:new_slider("Air Hitchance", 1, 100, 45, 0, "%")

local sEx = tR:new_section("Extra", "Right")
UI.tagOn = sEx:new_toggle("Enable Clantag", true)
UI.tagText = sEx:new_textbox("Clantag text", "gptwin", "gptwin")
UI.tagAnim = sEx:new_combobox("Clantag animation", { "Static", "Marquee", "Typewriter" }, "Static")

local sAc = tA:new_section("God Mode AA", "Left")
UI.aaOn = sAc:new_toggle("Enable Lua AA", true)
UI.pitch = sAc:new_combobox("Pitch", { "Menu", "Down", "Up", "Zero", "Random", "Fake Up", "Fake Zero" }, "Fake Zero")
UI.desync = sAc:new_slider("Desync Limit", 30, 86, 86, 0, "°")
UI.sideMode = sAc:new_combobox("Side Mode", { "Static", "Jitter", "Random", "Drift" }, "Random")
UI.invertKey = sAc:new_keybind("Invert Key (Static)", "Toggle", "V")
UI.jitterTicks = sAc:new_slider("Jitter Interval", 1, 16, 2, 0, "t")
UI.driftAmp = sAc:new_slider("Smooth Drift Amplitude", 0, 45, 15, 0, "°")
UI.yawMod = sAc:new_combobox("Yaw Modifier", { "None", "Spin", "3-Way", "5-Way", "Sway", "Light Speed" }, "None")
UI.ext = sAc:new_slider("Extended Angles (0 = menu)", -100, 100, 0, 0, "%")
UI.fakePitchAngle = sAc:new_slider("Fake Pitch Angle (0 = menu)", -20, 20, 0, 0, "°")

local sFl = tA:new_section("Fake Lag", "Left")
UI.lag = sFl:new_toggle("Fake Lag", true)
UI.lagLimit = sFl:new_slider("Choke Limit", 0, 14, 14, 0, "t")
UI.lagVar = sFl:new_slider("Variability", 0, 100, 0, 0, "%")

local sDf = tA:new_section("Defensive / Anti-Miss", "Right")
UI.defensive = sDf:new_toggle("Defensive AA (on threat)", true)
UI.defPeriod = sDf:new_slider("Flick Every", 2, 14, 6, 0, "t")
UI.defShift = sDf:new_toggle("Defensive Tickbase Shift", false)
UI.reactive = sDf:new_toggle("Reactive on Damage", true)
UI.reactHold = sDf:new_slider("Reactive Hold", 8, 128, 32, 0, "t")
UI.threatRange = sDf:new_slider("Threat Range", 50, 1000, 300, 0, " st")
UI.antiMiss = sDf:new_toggle("Anti-Miss", true)
UI.antiMissKey = sDf:new_keybind("Anti-Miss Key", "Always", "H")
UI.amSwing = sDf:new_slider("Anti-Miss Yaw Swing", 0, 180, 45, 0, "°")
UI.amUnchoke = sDf:new_slider("Anti-Miss Unchoke Every", 1, 14, 3, 0, "t")

local sCh = tA:new_section("Chaos AA", "Right")
UI.chaos = sCh:new_toggle("Chaos AA", false)
UI.chaosChoke = sCh:new_slider("Chaos Choke", 1, 14, 14, 0, "t")
UI.chaosJitter = sCh:new_slider("Chaos Yaw Jitter", 0, 180, 60, 0, "°")
UI.pixelShift = sCh:new_toggle("Pixel Shift (moves your character)", false)
UI.pixelMag = sCh:new_slider("Pixel Shift Size", 0.02, 0.5, 0.1, 2, "")

local sRs = tS:new_section("Resolver v3", "Left")
UI.resOn = sRs:new_toggle("Enable Resolver", true)
UI.resMode = sRs:new_combobox("Mode", { "Stock", "Animstate", "Brute", "Custom gpt win", "Anti-Nightmare" }, "Custom gpt win")
UI.baimAfter = sRs:new_slider("Body After Misses", 1, 5, 2, 0, " misses")
UI.smartBaim = sRs:new_toggle("Smart BAim (lethal on body)", true)
UI.stateMem = sRs:new_toggle("State Memory", true)
UI.lbyPrio = sRs:new_toggle("LBY Priority (standing)", true)
UI.safePeek = sRs:new_toggle("Safe Peek (freestanding side hint)", true)
UI.jitDetect = sRs:new_toggle("Jitter Detection", true)
UI.jitLimit = sRs:new_slider("Jitter Threshold", 20, 120, 55, 0, "°")
UI.banTime = sRs:new_slider("Missed Angle Ban", 1, 10, 4, 0, "s")
UI.forcePitch = sRs:new_toggle("Force Enemy Pitch Down", false)
UI.noOcc = sRs:new_toggle("No-Occlusion (release baim behind walls)", true)
UI.scanHB = sRs:new_toggle("Scan Head/Chest/Pelvis", false)

local sNm = tS:new_section("Anti-Nightmare", "Right")
UI.nmKey = sNm:new_textbox("Keyword in clantag/name", "nightmare", "nightmare")
UI.nmRes = sNm:new_toggle("Nightmare Resolver Profile", true)
UI.nmAA = sNm:new_toggle("Defensive AA vs Nightmare", true)

local sUw = tE:new_section("Ultra Wallbang", "Left")
UI.uwOn = sUw:new_toggle("Ultra Wallbang", true)
UI.uwKey = sUw:new_keybind("Ultra Wallbang Key", "Always", "G")
UI.uwMin = sUw:new_slider("Wallbang Min Damage", 1, 100, 1, 0, "")
UI.uwHC = sUw:new_slider("Wallbang Hitchance", 1, 100, 20, 0, "%")
UI.uwHold = sUw:new_slider("Freeze Hold", 1, 48, 14, 0, "t")
UI.uwShift = sUw:new_toggle("Force DT Shift on Wallbang", true)
UI.uwPredict = sUw:new_slider("Peek Predict Ticks", 0, 16, 6, 0, "t")

local sFg = tE:new_section("Anti-Fire (Molotov)", "Left")
UI.fgOn = sFg:new_toggle("Anti-Fire", true)
UI.fgWords = sFg:new_textbox("Hazard keywords", "molotov,inferno,flames,incendiary", "molotov,inferno,flames,incendiary")
UI.fgRadius = sFg:new_slider("Danger Radius", 4, 40, 14, 0, " st")
UI.fgMode = sFg:new_combobox("Evade Mode", { "Push Out", "Teleport Out" }, "Push Out")
UI.fgSpeed = sFg:new_slider("Push Speed", 16, 80, 40, 0, "")

local sGh = tE:new_section("Ghost Mode", "Right")
UI.ghOn = sGh:new_toggle("Ghost Mode", false)
UI.ghKey = sGh:new_keybind("Ghost Key", "Hold", "Z")
UI.ghChoke = sGh:new_slider("Ghost Choke", 2, 14, 14, 0, "t")
UI.ghFlush = sGh:new_slider("Ghost Flush Every", 2, 28, 12, 0, "t")
UI.ghSway = sGh:new_slider("Ghost Sway", 0, 0.4, 0.06, 2, "")

local sEt = tE:new_section("Exploits", "Right")
UI.chokeTp = sEt:new_toggle("Choke Teleport", false)
UI.chokeTpTicks = sEt:new_slider("Teleport Every", 4, 28, 14, 0, "t")

local sHv = tE:new_section("Visuals", "Right")
UI.hitOn = sHv:new_toggle("Enable Hit Images", false)
UI.hitDur = sHv:new_slider("Duration", 0.1, 1.0, 0.4, 1, "s")
UI.indOn = sHv:new_toggle("Indicators", true)
UI.wmOn = sHv:new_toggle("Watermark", true)

local function syncClantag()
    local want = ""
    if UI.tagOn:get() then want = UI.tagText:get() or "" end
    local anim = string.lower(UI.tagAnim:get() or "static")
    local key = want .. "|" .. anim
    if key == C.key then return end
    C.key = key
    if want == "" then
        pcall(clantag.reset)
    else
        pcall(clantag.set, want, anim, 0.3)
    end
end

local function onHit()
    if not UI.hitOn:get() then return end
    local now = globals.curtime()
    if now - H.t < UI.hitDur:get() then return end
    H.t = now
    if H.img then
        local old = H.img
        pcall(function() old:Remove() end)
        H.img = nil
    end
    local w2, h2 = render.screen_size()
    local ok, img = pcall(render.image, w2 / 2 - 200, h2 / 2 - 200, 400, 400,
        HIT_IMAGES[math.random(1, #HIT_IMAGES)], color(255, 255, 255), 0, 100)
    if ok then H.img = img end
end

local function updateThreat(tc)
    if tc - T.last < 2 then return end
    T.last = tc
    T.on = false
    T.who = nil
    local info = aa.get_info()
    local head = info and info.server_head_pos
    if not head then return end
    local range = UI.threatRange:get()
    for _, e in ipairs(entity.get_enemies()) do
        if alive(e) then
            local hp = entity.get_player_hitbox_position(e, "head")
            if hp and (hp - head).Magnitude < range then
                local frac = trace.line(hp, head)
                if frac >= 0.98 then
                    T.on = true
                    T.who = e
                    break
                end
            end
        end
    end
end

local function isNightmare(p)
    local kw = string.lower(UI.nmKey:get() or "")
    if kw == "" then return false end
    local ok, name = pcall(clantag.format, p)
    if not ok or type(name) ~= "string" then return false end
    return string.find(string.lower(name), kw, 1, true) ~= nil
end

local function refreshNm(tc)
    if tc - NM.last < 64 then return end
    NM.last = tc
    local any = false
    for _, p in ipairs(entity.get_enemies()) do
        if alive(p) then
            local st = stateOf(entity.get_player_slot(p) or p)
            st.nm = isNightmare(p)
            if st.nm then any = true end
        end
    end
    A.nmPresent = any
end

local function scanHazards(tc)
    if tc - FG.scan < 96 then return end
    FG.scan = tc
    local words = {}
    for w in string.gmatch(string.lower(UI.fgWords:get() or ""), "[^,%s]+") do
        words[#words + 1] = w
    end
    local list = {}
    if #words == 0 then
        FG.list = list
        return
    end
    local me = lp()
    local mine = me and me.Character
    local ok, all = pcall(function() return workspace:GetDescendants() end)
    if not ok or type(all) ~= "table" then return end
    local limit = math.min(#all, 30000)
    for i = 1, limit do
        local o = all[i]
        local okn, nm = pcall(function() return string.lower(o.Name) end)
        if okn then
            for _, w in ipairs(words) do
                if string.find(nm, w, 1, true) then
                    local okc, good = pcall(function()
                        if mine and o:IsDescendantOf(mine) then return false end
                        return o:IsA("BasePart") or o:IsA("Fire") or o:IsA("ParticleEmitter")
                            or o:IsA("Attachment") or o:IsA("Model")
                    end)
                    if okc and good then list[#list + 1] = o end
                    break
                end
            end
        end
        if #list >= 64 then break end
    end
    FG.list = list
end

local function hazardInfo(o)
    local ok, pos, extra = pcall(function()
        if o:IsA("BasePart") then
            return o.Position, math.max(o.Size.X, o.Size.Z) / 2
        end
        if o:IsA("Model") then
            local cf, size = o:GetBoundingBox()
            return cf.Position, math.max(size.X, size.Z) / 2
        end
        if o:IsA("Attachment") then
            return o.WorldPosition, 0
        end
        local par = o.Parent
        if par and par:IsA("BasePart") then
            return par.Position, math.max(par.Size.X, par.Size.Z) / 2
        end
        if par and par:IsA("Attachment") then
            return par.WorldPosition, 0
        end
        return nil, 0
    end)
    if ok then return pos, extra or 0 end
    return nil, 0
end

local function fireGuard(tc)
    if not UI.fgOn:get() then
        FG.evading = false
        return false
    end
    scanHazards(tc)
    local hrp = rootPart()
    if not hrp or #FG.list == 0 then
        FG.evading = false
        return false
    end
    local pos = hrp.Position
    local rad = UI.fgRadius:get()
    local bestFlat, bestD, bestRad = nil, 1e9, rad
    for i = #FG.list, 1, -1 do
        local o = FG.list[i]
        local okp, par = pcall(function() return o.Parent end)
        if not okp or par == nil then
            table.remove(FG.list, i)
        else
            local hp, extra = hazardInfo(o)
            if hp then
                local flat = Vector3.new(pos.X - hp.X, 0, pos.Z - hp.Z)
                local d = flat.Magnitude
                local r2 = rad + extra
                if d < r2 and d < bestD and math.abs(pos.Y - hp.Y) < 14 then
                    bestFlat, bestD, bestRad = flat, d, r2
                end
            end
        end
    end
    if not bestFlat then
        FG.evading = false
        return false
    end
    FG.evading = true
    local dir = Vector3.new(1, 0, 0)
    if bestFlat.Magnitude > 0.05 then dir = bestFlat.Unit end
    if UI.fgMode:get() == "Teleport Out" then
        if tc - FG.last >= 6 then
            FG.last = tc
            pcall(function() hrp.CFrame = hrp.CFrame + dir * (bestRad - bestD + 2) end)
        end
    else
        local sp = UI.fgSpeed:get()
        pcall(function()
            local v = hrp.AssemblyLinearVelocity
            hrp.AssemblyLinearVelocity = Vector3.new(dir.X * sp, v.Y, dir.Z * sp)
        end)
    end
    return true
end

local function ultraWallbang(tc, eye)
    if not (UI.uwOn:get() and kbOn(UI.uwKey)) or not eye then
        UW.active = false
        UW.live = false
        UW.target = nil
        return false
    end
    if tc - UW.scan >= 3 then
        UW.scan = tc
        local need = UI.uwMin:get()
        local pe = predictEye(eye, UI.uwPredict:get())
        local found, live = nil, false
        for _, e in ipairs(entity.get_enemies()) do
            if alive(e) then
                for _, hb in ipairs(WB_HITBOXES) do
                    local d = dmgInfo(eye, e, hb)
                    if d >= need then
                        found, live = e, true
                        break
                    end
                    if pe then
                        local d2 = dmgInfo(pe, e, hb)
                        if d2 >= need then
                            found = e
                        end
                    end
                end
                if live then break end
            end
        end
        if found then
            UW.holdTo = tc + UI.uwHold:get()
            UW.target = found
            UW.live = live
        end
    end
    if UW.target and not alive(UW.target) then
        UW.target = nil
        UW.holdTo = -100
    end
    UW.active = tc < UW.holdTo
    if not UW.active then UW.live = false end
    if UW.active and UW.live and UI.uwShift:get() and tc - UW.last >= 3
        and rage.is_double_tap_charged()
        and not rage.is_double_tap_shifting() then
        UW.last = tc
        pcall(rage.shift_ticks, 14, true)
        aa.unchoke()
    end
    return UW.active
end

local function applyModifier(name)
    if A.mod == name then return end
    A.mod = name
    if name == "None" then
        aa.override_yaw_modifier("Disabled")
    elseif name == "Spin" or name == "3-Way" or name == "5-Way" then
        aa.override_yaw_modifier(name)
    elseif name == "Sway" then
        aa.override_yaw_modifier(function(t, base) return math.sin(t * 0.2) * 35 end)
    elseif name == "Light Speed" then
        aa.override_yaw_modifier(function(t, base) return (t % 2 == 0) and 180 or -180 end)
    end
end

local function pixelShift(mag)
    local hrp = rootPart()
    if not hrp then return end
    local o = Vector3.new(math.random(-100, 100) / 100 * mag,
                          math.random(-50, 50) / 100 * mag,
                          math.random(-100, 100) / 100 * mag)
    pcall(function() hrp.CFrame = hrp.CFrame + o end)
end

local function ghostSway(now)
    local hrp = rootPart()
    if not hrp then return end
    local mag = UI.ghSway:get()
    GH.phase = GH.phase + 0.35
    local o = Vector3.new(math.sin(GH.phase) * mag, 0, math.cos(GH.phase * 0.8) * mag)
    pcall(function() hrp.CFrame = hrp.CFrame:Lerp(hrp.CFrame + o, 0.6) end)
end

local function planAA(tc, now)
    local P = {
        pitch = nil, fakePitch = nil, fakePitchAngle = nil, ext = nil,
        yaw = 0, inv = nil, limit = UI.desync:get(),
        lagOn = UI.lag:get(), lagLimit = UI.lagLimit:get(), lagVar = UI.lagVar:get(),
        unchoke = false, teleport = false, shift = false, ghost = false,
    }

    local pm = UI.pitch:get()
    if pm == "Down" or pm == "Up" or pm == "Zero" then
        P.pitch = pm
    elseif pm == "Fake Up" then
        P.pitch = "Down"; P.fakePitch = "Up"
    elseif pm == "Fake Zero" then
        P.pitch = "Down"; P.fakePitch = "Zero"
    elseif pm == "Random" then
        P.pitch = math.random(-89, 89)
    end
    local fa = UI.fakePitchAngle:get()
    if fa ~= 0 then P.fakePitchAngle = fa end
    local ex = UI.ext:get()
    if ex ~= 0 then P.ext = ex end

    local sm = UI.sideMode:get()
    if sm == "Static" then
        P.inv = kbOn(UI.invertKey)
    elseif sm == "Jitter" then
        if tc - A.lastFlip >= UI.jitterTicks:get() then
            A.lastFlip = tc
            A.inv = not A.inv
        end
        P.inv = A.inv
    elseif sm == "Random" then
        if tc % 2 == 0 then A.inv = (math.random(1, 2) == 1) end
        P.inv = A.inv
    elseif sm == "Drift" then
        A.phase = A.phase + 0.1
        P.yaw = math.sin(A.phase) * UI.driftAmp:get()
        if now >= A.nextHold then
            A.inv = not A.inv
            A.nextHold = now + 1 + math.random() * 2
        end
        P.inv = A.inv
    end

    if UI.chaos:get() then
        P.lagOn = true
        P.lagLimit = UI.chaosChoke:get()
        P.lagVar = 100
        if tc % 2 == 0 then A.inv = (math.random(1, 2) == 1) end
        P.inv = A.inv
        P.yaw = P.yaw + math.sin(now * 50) * UI.chaosJitter:get()
        if math.random(1, 5) == 1 then P.unchoke = true end
        if UI.pixelShift:get() and tc % 2 == 0 then P.shift = true end
    end

    local reactive = tc < A.reactUntil
    local nmThreat = A.nmPresent and UI.nmAA:get()

    if UI.antiMiss:get() and kbOn(UI.antiMissKey) and (T.on or reactive) then
        A.inv = not A.inv
        P.inv = A.inv
        local swing = UI.amSwing:get()
        P.yaw = P.yaw + ((tc % 2 == 0) and swing or -swing)
        if tc % UI.amUnchoke:get() == 0 then P.unchoke = true end
    end

    local defOn = UI.defensive:get() and (T.on or reactive or nmThreat)
    A.def = defOn and true or false
    if defOn then
        P.lagOn = true
        P.lagLimit = 14
        P.lagVar = 0
        if tc % UI.defPeriod:get() == 0 then
            P.pitch = (math.random(1, 2) == 1) and 89 or -89
            P.yaw = P.yaw + ((math.random(1, 2) == 1) and 180 or -180)
            P.ext = math.random(-100, 100)
            P.unchoke = true
            if UI.defShift:get() and now - A.shiftLast > 1.0 and rage.is_double_tap_charged() then
                A.shiftLast = now
                pcall(rage.shift_ticks, 14)
            end
        end
    end

    if UI.ghOn:get() and kbOn(UI.ghKey) then
        GH.on = true
        P.ghost = true
        P.lagOn = true
        P.lagLimit = UI.ghChoke:get()
        P.lagVar = 0
        if tc % UI.ghFlush:get() == 0 then P.unchoke = true end
    else
        GH.on = false
    end

    if UI.chokeTp:get() and tc % UI.chokeTpTicks:get() == 0 then
        P.teleport = true
        P.unchoke = true
    end

    return P
end

local function applyAA(P, now)
    applyModifier(UI.yawMod:get())
    aa.override_body_yaw(true)
    aa.override_desync_limits(P.limit, P.limit)
    if P.inv ~= nil then aa.override_inverter(P.inv) end
    aa.override_yaw_offset(P.yaw, true)
    aa.override_pitch(P.pitch)
    aa.override_fake_pitch(P.fakePitch)
    aa.override_fake_pitch_angle(P.fakePitchAngle)
    aa.override_extended_angles(P.ext)

    if P.lagOn and not S.stopped then
        aa.override_fake_lag(true)
        aa.override_fake_lag_limit(P.lagLimit)
        aa.override_fake_lag_variability(P.lagVar)
        S.lagOff = false
    elseif not S.lagOff then
        S.lagOff = true
        aa.override_fake_lag(false)
        if aa.is_fake_lag_choking() then aa.flush_choked() end
    end

    if P.unchoke and not S.lagOff then aa.unchoke() end
    if P.teleport then aa.force_teleport() end
    if P.shift then pixelShift(UI.pixelMag:get()) end
    if P.ghost and not S.stopped then ghostSway(now) end
end

local function applyRage(md, hc)
    if md == nil and hc == nil then
        if RG.md ~= nil or RG.hc ~= nil then
            rage.reset()
            RG.md = nil
            RG.hc = nil
        end
        return
    end
    if md ~= nil and md ~= RG.md then
        RG.md = md
        rage.override_min_damage(md)
    end
    if hc ~= nil and hc ~= RG.hc then
        RG.hc = hc
        rage.override_hitchance(hc)
    end
end

local function findLethal(eye)
    for _, e in ipairs(entity.get_enemies()) do
        if alive(e) then
            local hp = entity.get_player_health(e) or 100
            local dh = dmgTo(eye, e, "head")
            local dc = dmgTo(eye, e, "chest")
            if dh >= hp or dc >= hp then return e end
        end
    end
    return nil
end

local function stopLogic(tc, eye, uwOn, evading)
    local want = false
    if UI.iqOn:get() and eye then
        if tc - IQ.last >= 3 then
            IQ.last = tc
            IQ.target = findLethal(eye)
        end
        if IQ.target and not alive(IQ.target) then IQ.target = nil end
        if IQ.target then
            want = true
            if UI.iqDt:get() and tc - IQ.dtLast >= 4 and rage.is_double_tap_charged() then
                IQ.dtLast = tc
                pcall(rage.shift_ticks, 14, true)
            end
        end
    else
        IQ.target = nil
    end

    if not want and uwOn then want = true end

    if not want and UI.autoStop:get() and eye then
        local t = rage.get_target()
        if t and t.player then
            local ep = entity.get_player_position(t.player)
            if ep and clear(eye, ep, t.player) then want = true end
        end
    end

    if want then S.holdTo = tc + UI.stopHold:get() end
    if tc < S.holdTo then want = true end
    if evading then want = false end

    if want then stopOn() else stopOff() end
    return IQ.target ~= nil
end

local function sampleHistory(st, tc, vis)
    if tc - st.sampTick < 2 then return end
    st.sampTick = tc
    local h = st.hist
    h[#h + 1] = vis
    if #h > 8 then table.remove(h, 1) end
    local n = #h
    if n >= 3 then
        local sum = 0
        for i = 2, n do
            sum = sum + math.abs(norm(h[i] - h[i - 1]))
        end
        st.jit = sum / (n - 1)
    end
end

local function freeSide(st, tc, eye, p)
    if tc - st.freeTick < 4 then return st.free end
    st.freeTick = tc
    st.free = 0
    if not eye then return 0 end
    local head = entity.get_player_hitbox_position(p, "head")
    if not head then return 0 end
    local dir = head - eye
    local flat = Vector3.new(dir.X, 0, dir.Z)
    if flat.Magnitude < 0.01 then return 0 end
    local unit = flat.Unit
    local right = Vector3.new(unit.Z, 0, -unit.X)
    local rOpen = clear(eye, head + right * 1.2, p)
    local lOpen = clear(eye, head - right * 1.2, p)
    if rOpen and not lOpen then
        st.free = 1
    elseif lOpen and not rOpen then
        st.free = -1
    end
    return st.free
end

local function pushBad(st, a, tc)
    local b = st.bad
    b[#b + 1] = { a = a, t = tc }
    if #b > 8 then table.remove(b, 1) end
end

local function isBad(st, a, tc, span)
    for _, r in ipairs(st.bad) do
        if tc - r.t < span and math.abs(r.a - a) < 8 then return true end
    end
    return false
end

local function buildCandidates(st, tc, animOff, lbyOff, free, profile, still, stateKey)
    local c = {}
    local span = UI.banTime:get() * 64
    local function add(a, force)
        a = clampN(a, -86, 86)
        for _, v in ipairs(c) do
            if math.abs(v - a) < 8 then return end
        end
        if not force and isBad(st, a, tc, span) then return end
        c[#c + 1] = a
    end
    local sg = 1
    if math.abs(animOff) >= 10 then
        sg = (animOff >= 0) and 1 or -1
    elseif free ~= 0 then
        sg = free
    end
    local memv = st.mem[stateKey]
    if UI.stateMem:get() and memv ~= nil and (st.memN[stateKey] or 0) >= 1 then
        add(memv, false)
    end
    if profile then
        add(sg * 86)
        add(-sg * 86)
        add(sg * 58)
        add(-sg * 58)
    else
        if still and lbyOff and math.abs(lbyOff) >= 20 then add(lbyOff) end
        if math.abs(animOff) >= 10 then add(animOff) end
        add(sg * 58)
        add(sg * 86)
        add(-sg * 58)
        add(-sg * 86)
        add(0)
        add(sg * 30)
        add(-sg * 30)
    end
    if #c == 0 then
        st.bad = {}
        c[1] = clampN(animOff, -86, 86)
    end
    return c
end

local function resolveEnemy(p, tc, eye, useRes, fh)
    local slot = entity.get_player_slot(p) or p
    local st = stateOf(slot)
    local inf = entity.get_info(p)
    local an = entity.get_anim_state(p)
    if not inf or not an then return end

    if UI.scanHB:get() and tc % 16 == 0 then
        pcall(plist.set, p, "Override hitboxes", { "head", "chest", "pelvis" })
    end

    if fh then
        plist.set(p, "Force body yaw", true)
        plist.set(p, "Force body yaw absolute", UI.fhAngle:get())
        plist.set(p, "Force pitch", true)
        plist.set(p, "Force pitch value", -89)
        plist.set(p, "Override safe point", "Force")
        plist.set(p, "Override prefer body aim", "-")
        return
    end

    local mode = UI.resMode:get()
    local nmProfile = st.nm and UI.nmRes:get()
    local effMode = nmProfile and "Anti-Nightmare" or mode
    if effMode == "Stock" then useRes = false end
    if not useRes then return end

    local profile = (effMode == "Anti-Nightmare")
    local stateKey = inf.state or "Stand"
    st.lastState = stateKey

    local vis = an.eye_angles_y or inf.yaw or 0
    sampleHistory(st, tc, vis)

    local animOff = an.desync
    if type(animOff) ~= "number" then
        animOff = norm((an.goal_feet_yaw or inf.lby or vis) - vis)
    end
    animOff = clampN(animOff, -86, 86)

    local lbyOff = nil
    if type(inf.lby) == "number" then
        lbyOff = clampN(norm(inf.lby - vis), -86, 86)
    end

    local speed = inf.speed or 0
    local still = UI.lbyPrio:get() and speed < 1.5 and not inf.is_in_air

    local free = 0
    if UI.safePeek:get() then free = freeSide(st, tc, eye, p) end

    local jittery = UI.jitDetect:get() and st.jit >= UI.jitLimit:get()

    local off
    if effMode == "Brute" then
        off = BRUTE[st.stage]
    elseif effMode == "Animstate" then
        off = animOff
    else
        local cand = buildCandidates(st, tc, animOff, lbyOff, free, profile, still, stateKey)
        off = cand[1]
        if jittery and st.miss == 0 and not profile and math.abs(animOff) >= 10 then
            off = animOff
        end
    end

    local baim = st.miss >= UI.baimAfter:get()
    if UI.smartBaim:get() and eye then
        if tc - st.smartTick >= 4 then
            st.smartTick = tc
            local hp = entity.get_player_health(p) or 100
            local dh = dmgTo(eye, p, "head")
            local dc = dmgTo(eye, p, "chest")
            local dp = dmgTo(eye, p, "pelvis")
            st.smart = (math.max(dc, dp) >= hp) and (dh < hp)
        end
    else
        st.smart = false
    end
    baim = baim or st.smart
    if jittery and st.miss >= 1 then baim = true end

    local safe = false
    local pitch = nil
    if profile then
        baim = true
        safe = true
        pitch = -89
    else
        if jittery and st.miss >= 1 then safe = true end
        if st.miss >= UI.baimAfter:get() + 1 then safe = true end
        if UI.forcePitch:get() then pitch = -89 end
    end

    if UI.noOcc:get() and not profile and eye then
        local pos = entity.get_player_position(p)
        if pos and not clear(eye, pos, p) then
            baim = false
            safe = false
        end
    end

    st.lastOff = off
    plist.set(p, "Force body yaw", true)
    plist.set(p, "Override yaw offset", off)
    if pitch then
        plist.set(p, "Force pitch", true)
        plist.set(p, "Force pitch value", pitch)
    else
        plist.set(p, "Force pitch", false)
    end
    plist.set(p, "Override prefer body aim", baim and "Force" or "-")
    plist.set(p, "Override safe point", safe and "Force" or "-")
end

events.on_tick(function(_)
    local tc = globals.tickcount()
    local now = globals.curtime()

    syncClantag()

    local me = lp()
    if not alive(me) then
        if S.stopped then stopOff() end
        UW.active = false
        FG.evading = false
        S.wasDead = true
        return
    end

    local hp = entity.get_player_health(me) or 100
    if S.wasDead then
        S.wasDead = false
        S.hp = hp
    end
    if hp < S.hp and UI.reactive:get() then
        A.reactUntil = tc + UI.reactHold:get()
    end
    S.hp = hp

    local eye = eyePos()
    refreshNm(tc)

    local evading = fireGuard(tc)
    local uw = ultraWallbang(tc, eye)
    local lethal = stopLogic(tc, eye, uw, evading)

    local fh = UI.fhOn:get() and kbOn(UI.fhKey)
    local md, hc = nil, nil
    if fh or lethal then md, hc = 1, 1 end
    if uw then
        md = md or UI.uwMin:get()
        hc = math.min(hc or 100, UI.uwHC:get())
    end
    if UI.jsOn:get() and isScout() and not movement.is_grounded(me) then
        hc = math.min(hc or 100, UI.jsHC:get())
    end
    applyRage(md, hc)

    if UI.autoDt:get() and kbOn(UI.autoDtKey) and eye then
        local t = rage.get_target()
        if t and t.player and alive(t.player) then
            local ep = entity.get_player_position(t.player)
            if ep and clear(eye, ep, t.player)
                and rage.is_double_tap_charged()
                and not rage.is_double_tap_active()
                and not rage.is_double_tap_shifting()
                and tc - ADT.last >= UI.autoDtGap:get() then
                ADT.last = tc
                pcall(rage.shift_ticks, 14, true)
                aa.unchoke()
            end
        end
    end

    if UI.aaOn:get() then
        updateThreat(tc)
        applyAA(planAA(tc, now), now)
        S.aaWas = true
    elseif S.aaWas then
        aa.reset()
        S.aaWas = false
        S.lagOff = false
        A.mod = nil
        A.def = false
        T.on = false
        GH.on = false
    end

    local useRes = UI.resOn:get()
    local hb = UI.scanHB:get()
    if (S.fhWas and not fh) or (S.hbWas and not hb) or (S.resWas and not useRes) then
        plist.reset_all()
    end
    S.fhWas = fh
    S.hbWas = hb
    S.resWas = useRes

    if useRes or fh or hb then
        for _, p in ipairs(entity.get_enemies()) do
            if alive(p) then resolveEnemy(p, tc, eye, useRes, fh) end
        end
    end
end)

local function slotFromEvent(e)
    if not e then return nil end
    if type(e.target) == "number" then return e.target end
    if e.player ~= nil then return entity.get_player_slot(e.player) end
    return nil
end

client.set_event_callback("aim_fire", function(e)
    local tc = globals.tickcount()
    if S.stopped and tc >= S.holdTo and not UW.active then stopOff() end
    local slot = slotFromEvent(e)
    local st = slot ~= nil and R[slot] or nil
    if st and e and e.id ~= nil then
        st.fired[e.id] = { off = st.lastOff, state = st.lastState }
        st.firedN = st.firedN + 1
        if st.firedN > 24 then
            st.fired = {}
            st.firedN = 0
        end
    end
end)

client.set_event_callback("aim_hit", function(e)
    onHit()
    local slot = slotFromEvent(e)
    local st = slot ~= nil and R[slot] or nil
    if st then
        local rec = e and e.id ~= nil and st.fired[e.id] or nil
        local off = rec and rec.off or st.lastOff
        local state = rec and rec.state or st.lastState
        st.miss = 0
        st.bad = {}
        st.mem[state] = off
        st.memN[state] = (st.memN[state] or 0) + 1
        if rec then st.fired[e.id] = nil end
    end
end)

client.set_event_callback("aim_miss", function(e)
    local slot = slotFromEvent(e)
    local st = slot ~= nil and R[slot] or nil
    if st and (e.reason == nil or e.reason == "resolver") then
        local rec = e.id ~= nil and st.fired[e.id] or nil
        local off = rec and rec.off or st.lastOff
        local state = rec and rec.state or st.lastState
        st.miss = st.miss + 1
        st.stage = (st.stage % #BRUTE) + 1
        pushBad(st, off, globals.tickcount())
        if st.mem[state] ~= nil and math.abs(st.mem[state] - off) < 8 then
            st.mem[state] = nil
            st.memN[state] = 0
        end
        if rec then st.fired[e.id] = nil end
    end
end)

client.set_event_callback("round_start", function(_)
    for k in pairs(R) do R[k] = nil end
    IQ.target = nil
    UW.target = nil
    UW.holdTo = -100
    FG.scan = -1000
    FG.list = {}
    plist.reset_all()
end)

client.set_event_callback("paint", function(_)
    local vis = UI.wmOn:get()
    wmBg.Visible = vis
    wmText.Visible = vis
    if vis then
        local ping = math.floor((client.latency() or 0) * 1000)
        wmText.Text = string.format("femboy gpt win 🖤 | %dms", ping)
        pcall(function()
            local m = render.measure_text(wmText.Text, 11)
            wmBg.Size = Vector2.new(m.X + 16, 18)
        end)
    end

    if H.img then
        local dur = UI.hitDur:get()
        local alpha = clampN(1 - (globals.curtime() - H.t) / dur, 0, 1)
        local img = H.img
        if alpha <= 0 then
            pcall(function() img:Remove() end)
            H.img = nil
        else
            pcall(function() img.Transparency = alpha end)
        end
    end

    if UI.indOn:get() and alive(lp()) then
        local ch = rage.get_double_tap_charge() or 0
        local txt = ""
        if ch >= 14 then txt = txt .. "[DT READY]\n" else txt = txt .. string.format("[DT %d/14]\n", ch) end
        local line = ""
        if T.on then line = line .. "[THREAT] " end
        if A.def then line = line .. "[DEF] " end
        if S.stopped then line = line .. "[STOP] " end
        if UW.active then line = line .. "[WB] " end
        if FG.evading then line = line .. "[FIRE] " end
        if GH.on then line = line .. "[GHOST] " end
        txt = txt .. line

        indText.Text = txt
        indBg.Visible = true
        indText.Visible = true
        local m = render.measure_text(txt, 13)
        local lines = 1
        for _ in string.gmatch(txt, "\n") do lines = lines + 1 end
        indBg.Size = Vector2.new(math.max(130, m.X + 20), 14 * lines + 20)
    else
        indBg.Visible = false
        indText.Visible = false
    end
end)

client.set_event_callback("shutdown", function()
    stopOff()
    pcall(aa.reset)
    pcall(rage.reset)
    pcall(plist.reset_all)
    pcall(clantag.reset)
    if H.img then
        local img = H.img
        pcall(function() img:Remove() end)
        H.img = nil
    end
    if wmBg then wmBg:Remove() end
    if wmText then wmText:Remove() end
    if I.text then I.text:Remove(); I.text = nil end
    if I.bg then I.bg:Remove(); I.bg = nil end
    if indBg then indBg:Remove() end
    if indText then indText:Remove() end
end)

print("[gpt.win] Loaded v3 (Resolver v3 + Ultra Wallbang + Anti-Fire + Ghost)")
