local ADDON_NAME = ...

local frame = CreateFrame("Frame")

local function PrintState()
    if AutoMountDB.enabled then
        print("|cff00ff00AutoMountOnLoot:|r enabled")
    else
        print("|cffff0000AutoMountOnLoot:|r disabled")
    end
end

local function TryMount()
    if not AutoMountDB or not AutoMountDB.enabled then
        return
    end

    -- Optional guard: don't dismount if you're already mounted.
    if IsMounted and IsMounted() then
        return
    end

    CallCompanion("MOUNT", 1)
end

frame:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" and arg1 == ADDON_NAME then
        AutoMountDB = AutoMountDB or {}

        -- Default to enabled on first use.
        if AutoMountDB.enabled == nil then
            AutoMountDB.enabled = true
        end

        self:UnregisterEvent("ADDON_LOADED")

    elseif event == "LOOT_CLOSED" then
        TryMount()
    end
end)

frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("LOOT_CLOSED")

SLASH_AUTOMountOnLoot1 = "/ath"
SlashCmdList["AUTOMountOnLoot"] = function(msg)
    if not AutoMountDB then
        print("AutoMountOnLoot: not loaded yet.")
        return
    end

    msg = string.lower(msg or "")

    if msg == "on" then
        AutoMountDB.enabled = true
    elseif msg == "off" then
        AutoMountDB.enabled = false
    else
        AutoMountDB.enabled = not AutoMountDB.enabled
    end

    PrintState()
end