local ADDON_NAME = ...

local frame = CreateFrame("Frame")

local IDLE_MIN, IDLE_MAX = 0, 30
local IDLE_DEFAULT = 3.0

local PREFIX = "|cff33ccffAutoMountOnLoot:|r "

local function Print(msg)
    print(PREFIX .. msg)
end

local function OnOff(value)
    return value and "|cff00ff00on|r" or "|cffff0000off|r"
end

local function PrintState()
    Print("loot mount " .. OnOff(AutoMountDB.enabled)
        .. ", idle mount " .. OnOff(AutoMountDB.idleEnabled)
        .. string.format(" (%.1fs)", AutoMountDB.idleDelay))
end

local function PrintHelp()
    Print("commands:")
    print("  /ath [on|off] - toggle mounting after the loot window closes")
    print("  /ath idle [on|off] - toggle mounting after standing still")
    print(string.format("  /ath idle <seconds> - set the idle delay (%.1f - %.1f, 0 is instant)", IDLE_MIN, IDLE_MAX))
    print("  /ath status - show current settings")
end

-- Returns true if one of the player's buffs has the given name
-- (used to avoid interrupting eating or drinking).
local function HasBuff(name)
    -- Newer clients: direct lookup by name, no loop.
    if C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName then
        return C_UnitAuras.GetAuraDataBySpellName("player", name, "HELPFUL") ~= nil
    end
    if not UnitBuff then
        return false
    end
    for i = 1, 40 do
        local buffName = UnitBuff("player", i)
        if not buffName then
            return false
        end
        if buffName == name then
            return true
        end
    end
    return false
end

-- Common checks for whether summoning a mount right now makes sense.
local function InCombat()
    return (InCombatLockdown and InCombatLockdown())
        or (UnitAffectingCombat and UnitAffectingCombat("player"))
end

-- Some values are "secret" in combat and can't be compared by addon code.
local function IsSecret(value)
    return issecretvalue and issecretvalue(value)
end

local function CanMount()
    -- Combat first: other unit queries may return secret values in combat.
    if InCombat() then return false end
    if IsMounted and IsMounted() then return false end
    if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then return false end
    if UnitInVehicle and UnitInVehicle("player") then return false end
    if UnitOnTaxi and UnitOnTaxi("player") then return false end
    if IsIndoors and IsIndoors() then return false end
    if IsSwimming and IsSwimming() then return false end
    if IsFalling and IsFalling() then return false end
    if IsStealthed and IsStealthed() then return false end
    if UnitCastingInfo and UnitCastingInfo("player") then return false end
    if UnitChannelInfo and UnitChannelInfo("player") then return false end
    if HasBuff("Food") or HasBuff("Drink") then return false end
    return true
end

local function Mount()
    if not CanMount() then
        return false
    end
    CallCompanion("MOUNT", 1)
    return true
end

local function TryLootMount()
    if not AutoMountDB or not AutoMountDB.enabled then
        return
    end
    Mount()
end

---------------------------------------------------------------------------
-- Idle mount: summon a mount after standing still for idleDelay seconds.
---------------------------------------------------------------------------

local TICK = 0.1            -- seconds between checks (matches the 0.1s setting precision)
local RETRY = 0.5           -- seconds between retries when mounting is blocked

local idleTime = 0          -- seconds spent standing still
local idleAttempted = false -- already mounted during this stop; wait for movement
local nextRetry = 0         -- idleTime at which a blocked attempt may retry
local tickTime = 0          -- time accumulated since the last check
local wasMounted = false

local function ResetIdle()
    idleTime = 0
    idleAttempted = false
    nextRetry = 0
end

local function IdleOnUpdate(self, elapsed)
    -- Throttle: run the checks 10 times a second, not every frame.
    tickTime = tickTime + elapsed
    if tickTime < TICK then
        return
    end
    elapsed = tickTime
    tickTime = 0

    -- Can't mount in combat, and movement values are secret then.
    -- (The combat events normally stop this handler; this is a fallback.)
    if InCombat() then
        ResetIdle()
        return
    end

    local mounted = (IsMounted and IsMounted()) and true or false
    if mounted ~= wasMounted then
        -- Restart the countdown after mounting or dismounting, so a
        -- dismount isn't immediately followed by a remount attempt.
        wasMounted = mounted
        ResetIdle()
    end
    if mounted then
        return
    end

    local speed = GetUnitSpeed and GetUnitSpeed("player") or 0
    if IsSecret(speed) or speed > 0 or (IsFalling and IsFalling()) then
        ResetIdle()
        return
    end

    if idleAttempted then
        return
    end

    idleTime = idleTime + elapsed
    if idleTime >= AutoMountDB.idleDelay and idleTime >= nextRetry then
        if Mount() then
            idleAttempted = true
        else
            -- Blocked (indoors, casting, eating...): check again shortly.
            nextRetry = idleTime + RETRY
        end
    end
end

local function UpdateIdleWatcher()
    ResetIdle()
    tickTime = 0
    wasMounted = (IsMounted and IsMounted()) and true or false
    if AutoMountDB.idleEnabled and not InCombat() then
        frame:SetScript("OnUpdate", IdleOnUpdate)
    else
        frame:SetScript("OnUpdate", nil)
    end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

frame:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" and arg1 == ADDON_NAME then
        AutoMountDB = AutoMountDB or {}

        -- Defaults on first use.
        if AutoMountDB.enabled == nil then
            AutoMountDB.enabled = true
        end
        if AutoMountDB.idleEnabled == nil then
            AutoMountDB.idleEnabled = false
        end
        if type(AutoMountDB.idleDelay) ~= "number"
            or AutoMountDB.idleDelay < IDLE_MIN
            or AutoMountDB.idleDelay > IDLE_MAX then
            AutoMountDB.idleDelay = IDLE_DEFAULT
        end

        self:UnregisterEvent("ADDON_LOADED")
        UpdateIdleWatcher()

    elseif event == "LOOT_CLOSED" then
        TryLootMount()

    elseif event == "PLAYER_REGEN_DISABLED" then
        -- Entering combat: stop the idle checks entirely.
        frame:SetScript("OnUpdate", nil)

    elseif event == "PLAYER_REGEN_ENABLED" then
        -- Leaving combat: resume them if enabled.
        if AutoMountDB then
            UpdateIdleWatcher()
        end
    end
end)

frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("LOOT_CLOSED")
frame:RegisterEvent("PLAYER_REGEN_DISABLED")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------

local function HandleIdleCommand(arg)
    if arg == "" then
        AutoMountDB.idleEnabled = not AutoMountDB.idleEnabled
    elseif arg == "on" then
        AutoMountDB.idleEnabled = true
    elseif arg == "off" then
        AutoMountDB.idleEnabled = false
    else
        local seconds = tonumber(arg)
        if not seconds or seconds < IDLE_MIN or seconds > IDLE_MAX then
            Print(string.format("idle delay must be a number from %.1f to %.1f (0 is instant).", IDLE_MIN, IDLE_MAX))
            return
        end
        -- Keep one decimal place.
        AutoMountDB.idleDelay = math.floor(seconds * 10 + 0.5) / 10
    end

    UpdateIdleWatcher()
    PrintState()
end

SLASH_AUTOMountOnLoot1 = "/ath"
SlashCmdList["AUTOMountOnLoot"] = function(msg)
    if not AutoMountDB then
        print("AutoMountOnLoot: not loaded yet.")
        return
    end

    msg = string.lower(msg or "")
    msg = msg:gsub("^%s+", ""):gsub("%s+$", "")
    local cmd, rest = msg:match("^(%S*)%s*(.-)$")

    if cmd == "idle" then
        HandleIdleCommand(rest)
        return
    elseif cmd == "status" then
        PrintState()
        return
    elseif cmd == "help" then
        PrintHelp()
        return
    elseif cmd == "on" then
        AutoMountDB.enabled = true
    elseif cmd == "off" then
        AutoMountDB.enabled = false
    else
        AutoMountDB.enabled = not AutoMountDB.enabled
    end

    PrintState()
end
