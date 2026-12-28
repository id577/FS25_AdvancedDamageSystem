"""Run the welcome controller with the real XML elements, options and localization."""

from pathlib import Path
import xml.etree.ElementTree as ET

from lupa.lua51 import LuaRuntime


gui = ET.parse("gui/dialogs/ADS_WelcomeDialog.xml")
elements = [element for element in gui.iter() if element.get("id")]
names = {element.get("id"): element.get("name", "") for element in elements}
assert len(names) == len(elements), "Duplicate welcome element ID"
assets = [
    *Path("images/icons/mod").glob("welcome_*.dds"),
    Path("images/pictures/backgrounds/ads_welcome.dds"),
]

lua = LuaRuntime(unpack_returned_tuples=True)
g = lua.globals()
g.guiElements = lua.table_from(names)
profiles = {}
for profile in gui.iter("Profile"):
    values = profiles.get(profile.get("extends"), {}).copy()
    values.update({prop.tag: prop.get("value") for prop in profile})
    profiles[profile.get("name")] = values


def geometry(element, attribute):
    profile = profiles.get(element.get("profile"), {})
    value = element.get(attribute, profile.get(attribute, "0px 0px"))
    return lua.table_from([int(n.removesuffix("px")) for n in value.split()])


g.sizes = lua.table_from({e.get("id"): geometry(e, "size") for e in elements})
g.positions = lua.table_from({e.get("id"): geometry(e, "position") for e in elements})
# The shared footer must stay outside the panes hidden by page switches.
# FS25's native buttonOK profile has handleFocus disabled by default.
start = gui.find("./GuiElement[@id='dialogElement']/Button[@id='startButton']")
assert start is not None and start.get("visible", "true") == "true"
start_profile = profiles[start.get("profile")]
assert start_profile["handleFocus"] == "true"
assert start_profile["anchors"] == "0 0 0 0" and start_profile["pivot"] == "0 0"
assert start_profile["textAutoWidth"] == "false" and start_profile["fitToContent"] == "false"
g.startCallback = start.attrib["onClick"]
g.assets = lua.table_from({asset.as_posix(): asset.is_file() for asset in assets})
g.translations = lua.table_from({
    entry.get("name"): entry.get("text")
    for entry in ET.parse("translations/l10n_en.xml").iter("text")
})
lua.execute("""
g_currentModDirectory = ""
Class = function(class, parent)
    class.superClass = function() return parent end
    setmetatable(class, {__index = parent})
    return {__index = class}
end
MessageDialog = {
    new = function(_, mt) return setmetatable({}, mt) end,
    onOpen = function(self) self.isOpen = true end,
    onClose = function(self) self.isOpen = false end,
    onClickBack = function(self, forceBack, usedMenuButton)
        if usedMenuButton or (self.isCloseAllowed == false and not forceBack) then return true end
        self:close()
        return false
    end,
    close = function(self) self:onClose() end
}
dofile("scripts/ADS_Config.lua")
dofile("gui/dialogs/ADS_WelcomeDialog.lua")
dofile("gui/pages/ADS_SettingsPage.lua")
g_i18n = {
    getText = function(_, key) return (assert(translations[key], key)) end,
    formatNumber = function(_, value, decimal) return string.format("%." .. decimal .. "f", value) end
}
FocusManager = {setFocus = function(self, element) self.focus = element end}
MessageType = {INPUT_MODE_CHANGED = "input"}
g_messageCenter = {subscribe = function() end, unsubscribe = function() end}
local mode = "keyboard"
g_inputDisplayManager = {getControllerSymbolOverlays = function(_, action)
    if mode == "keyboard" then
        local keys = action == "ADS_FIELD_INSPECTION" and {"R"} or {"Left Shift", "R"}
        return {keys = keys}
    elseif mode == "gamepad" then
        return {buttons = {1}}
    end
end}
g_gui = {
    loadGui = function(self, _, _, dialog)
        self.dialog = dialog
        for id, name in pairs(guiElements) do
            dialog[id] = {
                name = name,
                size = sizes[id], position = positions[id],
                setSize = function(self, _, height) self.size[2] = height end,
                setPosition = function(self, _, y) self.position[2] = y end,
                setImageFilename = function(self, name, path)
                    self.image = path or name
                    assert(assets[self.image], self.image)
                end,
                setImageColor = function(self, _, ...) self.imageColor = {...} end,
                setText = function(self, text) self.text = text end,
                setTexts = function(self, texts) self.texts = texts end,
                setState = function(self, state)
                    assert(self.texts[state], "Option state must refer to a populated choice")
                    self.state = state
                end,
                setTextColor = function(self, ...) self.color = {...} end,
                setVisible = function(self, visible) self.visible = visible end,
                setSelected = function(self, selected) self.selected = selected end,
                setActions = function(self, actions) self.actions = actions end
            }
        end
    end,
    showDialog = function(self) self.dialog:onOpen() return self.dialog end
}
local target, result = {}, nil
local function receive(actualTarget, disable, settings)
    assert(actualTarget == target)
    result = {disable = disable, settings = settings}
end
local compactHeight = sizes.dialogElement[2]
local function checkStart(d)
    local button = d.startButton
    local left, bottom = button.position[1], button.position[2]
    local other = d.returnButton.visible and d.returnButton or d.tipsButton
    assert(button.visible ~= false and d[startCallback] ~= nil)
    assert(left >= other.position[1] + other.size[1], "Footer buttons overlap")
    assert(left + button.size[1] <= d.dialogElement.size[1] - 26, "Start extends beyond the footer")
    assert(bottom >= 0 and bottom + button.size[2] <= d.dialogFrame.position[2])
end
local inherited = {canConfigure = true, vehicleLifespan = 200, consumablesWearMultiplier = 0.5, adminOfferId = 7}
assert(ADS_WelcomeDialog.show(receive, target, inherited))
local d = g_gui.dialog
assert(d.initializeNote.text == string.format(translations.ads_welcome_initialize_admin, 5))
checkStart(d)
assert(d.preset2.selected and not d.preset1.selected and d.vehicleLifespan == 100)
assert(d.consumablesWearMultiplier == 1 and d.presetService2.text:find("5", 1, true))
assert(inherited.vehicleLifespan == 200 and inherited.consumablesWearMultiplier == 0.5)
assert(d:onClickBack(false, false) == false and not d.isOpen)
assert(result.settings.vehicleLifespan == 100 and result.settings.consumablesWearMultiplier == 1)
assert(ADS_WelcomeDialog.show(receive, target, {canConfigure = true, tipsEnabled = true, offerManualStart = true,
    vehicleLifespan = 100, consumablesWearMultiplier = 1, systemStressGlobalMultiplier = 1}))
checkStart(d)
assert(not ADS_WelcomeDialog.show(nil, nil, {}), "Reopening an active dialog must not overwrite its callback")
assert(d.preset2.selected and not d.preset3.selected)
assert(not d.manualPane.visible and d.presetPane.visible and d.initializeNote.visible)
assert(d.initializeNote.text == translations.ads_welcome_initialize and d.adminOfferId == nil)
assert(d.autostartPane.visible and not d.disableAutostart)
assert(d.autostartOption.texts[d.autostartOption.state] == translations.ads_ws_option_no)
assert(d.dialogElement.size[2] == compactHeight + d.autostartPane.size[2])
assert(d.autostartPane.position[2] + d.autostartPane.size[2] < d.settingsPane.position[2] + d.initializePane.position[2])
d:onClickAutostart(2)
assert(d.stressOption.visible and d.stressOption.state == 3 and #d.stressValues == 4)
for i, multiplier in ipairs({0.1, 0.5, 1, 2}) do
    local labels = {"minimal", "rare", "normal", "frequent"}
    assert(d.stressOption.texts[i] == translations["ads_welcome_frequency_" .. labels[i]])
    assert(not d.stressOption.texts[i]:find("%", 1, true))
    d:onClickStress(i)
    assert(d.systemStressGlobalMultiplier == multiplier and d.preset2.selected)
end
assert(ADS_Config.COMPONENTS.SYSTEM_STRESS_GLOBAL_MULTIPLIER == 1, "Frequency stays local until Start")
assert(FocusManager.focus == d.startButton)
d:onClickGuide()
checkStart(d)
assert(d.guidePane.visible and d.returnButton.visible and not d.tipsButton.visible)
assert(not d.autostartPane.visible)
assert(FocusManager.focus == d.returnButton)
assert(d.guideInspectText.text:find("R", 1, true))
assert(d.guideFieldText.text:find("Left Shift + R", 1, true))
mode = "gamepad"
d:onInputModeChanged()
assert(d.guideInspectGlyph.visible and d.guideInspectGlyph.actions[1] == "ADS_FIELD_INSPECTION")
mode = "missing"
d:onInputModeChanged()
assert(not d.guideInspectGlyph.visible)
assert(d:onClickBack() == false and not d.guidePane.visible)
assert(d.autostartPane.visible and d.disableAutostart)
assert(FocusManager.focus == d.guideButton)
d:onClickPreset(d.preset1)
assert(d.preset1.selected and d.vehicleLifespan == 200)
assert(d.systemStressGlobalMultiplier == 2 and d.stressOption.state == 4, "Wear presets preserve frequency")
assert(d.guideOilText.text:find("10", 1, true))
d:onClickManual()
checkStart(d)
assert(d.manualPane.visible and not d.presetPane.visible)
local function indexOf(values, expected)
    for i, value in ipairs(values) do if value == expected then return i end end
    error("Missing option " .. expected)
end
d:onClickLifespan(indexOf(d.lifespanValues, 100))
d:onClickConsumables(indexOf(d.wearValues, 2))
d:onClickStress(2)
assert(d.consumablesDetail.text:find("2.5", 1, true))
d:onClickTips()
d:onClickGuide()
d[startCallback](d)
assert(result.disable and result.settings.vehicleLifespan == 100 and result.settings.consumablesWearMultiplier == 2)
assert(result.settings.systemStressGlobalMultiplier == 0.5)
assert(result.settings.disableAutostart == true)
result = nil
assert(ADS_WelcomeDialog.show(receive, target, {canConfigure = true, tipsEnabled = true,
    vehicleLifespan = 125, consumablesWearMultiplier = 1.25, systemStressGlobalMultiplier = 0.7}))
assert(d.presetPane.visible and d.preset2.selected)
d:onClickManual()
assert(d.manualPane.visible and not d.presetPane.visible)
assert(not d.autostartPane.visible and not d.disableAutostart and d.dialogElement.size[2] == compactHeight)
assert(d.lifespanValues ~= ADS_SettingsPage.steps.vehicleLifespan.values)
assert(d.lifespanValues[d.lifespanOption.state] == 100 and d.wearValues[d.consumablesOption.state] == 1)
assert(d.stressValues[d.stressOption.state] == 0.7)
assert(d.stressOption.texts[d.stressOption.state] == translations.ads_welcome_frequency_custom)
assert(#ADS_Config.WELCOME.STRESS_MULTIPLIERS == 4, "Custom values do not change the preset list")
d:onClickStress(1)
d:onClickLifespan(indexOf(d.lifespanValues, 150))
d:onClickConsumables(indexOf(d.wearValues, 0.5))
d:onClickTips()
d:onClickGuide()
assert(d:onClickBack() == false and d.manualPane.visible and d.isOpen and result == nil)
assert(d:onClickBack() == false and d.presetPane.visible and d.isOpen and result == nil)
assert(d:onClickBack() == false and not d.isOpen)
assert(result.disable and result.settings.systemStressGlobalMultiplier == 0.1)
assert(result.settings.vehicleLifespan == 150 and result.settings.consumablesWearMultiplier == 0.5)

-- A forced close during teardown must not turn a pending draft into a confirmation.
result = nil
assert(ADS_WelcomeDialog.show(receive, target, inherited))
d:onClickTips()
assert(d:onClickBack(false, true) == true and d.isOpen and result == nil)
assert(d:onClickBack(true, false) == false and not d.isOpen)
assert(not result.disable and result.settings == nil)
assert(ADS_WelcomeDialog.show(function(disable, settings) result = {disable, settings} end, nil,
    {canConfigure = false, tipsEnabled = false, vehicleLifespan = 135, consumablesWearMultiplier = 1.75,
        systemStressGlobalMultiplier = 0.1}))
assert(d.manualPane.visible and not d.presetPane.visible and not d.manualButton.visible)
assert(d.lifespanCurrent.visible and not d.lifespanOption.visible and d.lifespanCurrent.text:find("135"))
assert(d.consumablesCurrent.visible and not d.consumablesOption.visible and d.consumablesCurrent.text:find("175"))
checkStart(d)
assert(not d.initializeNote.visible)
assert(not d.autostartPane.visible)
d:onClickAutostart(2)
assert(not d.stressOption.visible and d.stressCurrent.visible)
assert(d.stressCurrent.text == translations.ads_welcome_frequency_minimal)
d:onClickStress(3)
d:onClickPreset(d.preset3)
assert(d.vehicleLifespan == 135)
d:onClickTips()
d:onClickStart()
assert(result[1] == false and result[2].consumablesWearMultiplier == 1.75)
assert(result[2].systemStressGlobalMultiplier == 0.1)
assert(not result[2].disableAutostart)
""")

for element in gui.iter():
    for event in ("onClick", "onOpen", "onClose"):
        callback = element.get(event)
        if callback:
            assert g.ADS_WelcomeDialog[callback] is not None, callback
    text = element.get("text", "")
    if text.startswith("$l10n_"):
        assert g.translations[text[len("$l10n_"):]], text
