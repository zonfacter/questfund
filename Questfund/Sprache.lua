local _, addon = ...

local function preference()
    if type(QuestfundDB) ~= "table" then return end
    local saved = QuestfundDB.language
    if saved == "deDE" or saved == "enUS" then return saved end
end

function addon.GetLanguage()
    return preference() or (GetLocale() == "deDE" and "deDE" or "enUS")
end

function addon.Text(german, english)
    return addon.GetLanguage() == "deDE" and german or english
end

function addon.SetLanguage(language)
    if language ~= nil and language ~= "deDE" and language ~= "enUS" then return end
    local current = addon.GetLanguage()
    local nextLanguage = language or (GetLocale() == "deDE" and "deDE" or "enUS")
    if nextLanguage ~= current and InCombatLockdown() then
        UIErrorsFrame:AddMessage(addon.Text("Sprache nach dem Kampf wechseln.", "Change the language after combat."),1,0.55,0.4)
        return
    end
    if type(QuestfundDB) ~= "table" then QuestfundDB = {} end
    QuestfundDB.language = language
    if nextLanguage ~= current then ReloadUI() end
end
