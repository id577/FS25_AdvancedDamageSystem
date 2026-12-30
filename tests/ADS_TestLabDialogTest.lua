-- Exercise the dialog's real XML bindings and user actions without a renderer.
local function read(path)
    local file = assert(io.open(path, "rb"))
    local contents = file:read("*a")
    file:close()
    return contents
end

local strings = {}
for key, text in read("translations/l10n_en.xml"):gmatch('<text name="([^"]+)" text="([^"]*)"') do
    strings[key] = text
end
g_i18n = {
    hasText = function(_, key) return strings[key] ~= nil end,
    getText = function(_, key) return assert(strings[key], "Missing text: " .. tostring(key)) end
}
GuiUtils = {getNormalizedScreenValues = function(value)
    local x, y = value:match("^(%d+)px (%d+)px$")
    return {assert(tonumber(x)), assert(tonumber(y))}
end}
local templates = {}
local function element()
    return {
        addElement = function(self, child)
            for i, existing in ipairs(self.elements) do
                if child == existing then table.remove(self.elements, i) break end
            end
            self.elements[#self.elements + 1] = child
        end,
        clone = function(self, parent)
            local copy = element()
            copy.size = self.size
            parent:addElement(copy)
            return copy
        end,
        setIsChecked = function(self, checked) self.checked = checked end,
        getIsChecked = function(self) return self.checked end,
        setSize = function(self, width, height) self.size = {width, height} end,
        setPosition = function(self, x, y) self.position = {x, y} end,
        setDisabled = function(self, disabled) self.disabled = disabled end,
        setVisible = function(self, visible) self.visible = visible end,
        setText = function(self, text) self.text = assert(text) end,
        getText = function(self) return self.text end,
        setTexts = function(self, texts) self.texts = texts end,
        getState = function(self) return self.state end,
        setState = function(self, index) assert(self.texts[index]); self.state = index end,
        setTextColor = function(self, ...) self.textColor = {...} end,
        setImageColor = function(self, _, ...) self.imageColor = {...} end,
        setImageFilename = function(self, path) assert(#read(path) > 0) self.filename = path end,
        setDataSource = function(self, source) self.source = source end,
        setDelegate = function() end,
        reloadData = function(self)
            -- SmoothList reuses existing cells by index when the data source changes.
            self.cells = self.cells or {}
            local i = 0
            for section = 1, self.source:getNumberOfSections() do
                for index = 1, self.source:getNumberOfItemsInSection(self, section) do
                    i = i + 1
                    if self.cells[i] == nil then
                        local template = assert(templates[self.source:getCellTypeForItemInSection(self, section, index)])
                        local cell = {getAttribute = function(c, key) return c[key] end}
                        for key in template:gmatch(' name="([^"]+)"') do cell[key] = element() end
                        self.cells[i] = cell
                    end
                    self.source:populateCellForItemInSection(self, section, index, self.cells[i])
                end
            end
        end,
        setSelectedItem = function(self, section, index)
            self.selection = index
            if self.source.onListSelectionChanged then self.source:onListSelectionChanged(self, section, index) end
        end
    }
end

g_currentModDirectory = ""
MessageDialog = {new = function(_, mt) return setmetatable({}, mt) end, onOpen = function() end,
    onClose = function() end, update = function() end}
function Class(class, base)
    class.superClass = function() return base end
    return {__index = class}
end
function InitEventClass() end
local registration
function addConsoleCommand(name, _, handler, commands)
    if name == "ads_testLab" then registration = function() return commands[handler](commands) end end
end
g_gui = {
    getIsGuiVisible = function() return false end,
    loadGui = function(_, path, _, dialog)
        local xml = read(path)
        -- Color names are resolved inside profiles. Inline color attributes
        -- go straight to the game's numeric vector parser.
        assert(not xml:match("^(.-)<GuiProfiles>"):find("%$preset_"))
        for key, body in xml:gmatch('<ListItem [^>]-name="([^"]+)">(.-)</ListItem>') do templates[key] = body end
        for _, id in ipairs({"defectOption", "failureToggle"}) do
            assert(xml:find('<BinaryOption [^>]-id="' .. id .. '"[^>]-useYesNoTexts="true"'))
        end
        for id in xml:gmatch(' id="([^"]+)"') do
            assert(dialog[id] == nil, id)
            dialog[id] = element()
        end
        local inputStyle = assert(xml:match('<Profile name="adsLabInput".-</Profile>'))
        assert(inputStyle:find('<textLayoutMode value="overflow"/>') and inputStyle:find('<textMaxNumLines value="1"/>'))
        local slider = assert(xml:match('<Profile name="adsLabMetricSlider".-</Profile>'))
        local tick = assert(xml:match('<Profile name="adsLabTick".-</Profile>'))
        local thumb = assert(xml:match('<Profile name="adsLabMetricThumb".-</Profile>'))
        local size = GuiUtils.getNormalizedScreenValues(thumb:match('<size value="([^"]+)"'))
        local radius = tonumber(thumb:match('<cornerSize value="([%d.]+)"')) * 20
        local offset = tonumber(slider:match('<sliderOffset value="([%-%d.]+)px"'))
        assert(size[1] == size[2] and radius * 2 <= size[1], "rounded thumb must fit its layout box")
        assert(offset + size[1] / 2 == 0, "thumb center must follow the full tick range")
        local tickSize = GuiUtils.getNormalizedScreenValues(tick:match('<size value="([^"]+)"'))
        assert(tick:find('with="anchorMiddleLeft"') and thumb:find('with="anchorMiddleLeft"'))
        assert(tickSize[2] > 6 and tickSize[2] < size[2], "ticks cross the track and fit behind the thumb")
        dialog.effectTickTemplate.size = tickSize
        for _, name in ipairs({"resource", "progress", "consumable1", "consumable2"}) do
            local control = dialog[name .. "Slider"] or dialog["consumableSlider" .. name:sub(-1)]
            control.position = GuiUtils.getNormalizedScreenValues(slider:match('<position value="([^"]+)"'))
            control.size = {tonumber(slider:match('<width value="(%d+)px"'))}
            control.sliderElement = element()
            control.elements = {element(), element(), control.sliderElement}
        end
        for callback in xml:gmatch(' on%w+="([^"]+)"') do assert(type(dialog[callback]) == "function", callback) end
    end,
    showDialog = function() ADS_TestLabDialog.INSTANCE:onOpen() end
}
local confirm
YesNoDialog = {show = function(callback) confirm = callback end}
AdvancedDamageSystem = {
    STATUS = {READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance",
        REPAIR = "repair", BROKEN = "broken"},
    WORKSHOP = {DEALER = "dealer"},
    getIsElectricVehicle = function() return false end,
    getHasCrawlerTracks = function() return false end,
    hasCVTTransmission = function() return false end,
    getVehicleCapability = function() return false end,
    TRANSMISSION_TYPES = {
        UNKNOWN = "unknown",
        MANUAL = "manual",
        MANUAL_POWERSHIFT = "manual_powershift",
        POWERSHIFT = "powershift",
        AUTOMATIC = "automatic",
        VARIABLE = "variable"
    }
}
VehicleMotor = {TRANSMISSION_TYPE = {POWERSHIFT = 1}}
math.clamp = function(x, low, high) return math.min(high, math.max(low, x)) end
g_currentMission = {getIsServer = function() return true end}
ADS_VehicleSetupDialog = {getBlockReason = function() return "blocked" end}
ADS_PointEditor = {isUsable = function() return false end}
Event = {}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_VehicleProfile.lua")
dofile("scripts/core/ADS_Electrical.lua")
dofile("scripts/core/ADS_DieselFuel.lua")
dofile("scripts/core/ADS_VehiclePerformance.lua")
dofile("scripts/core/ADS_Components.lua")
dofile("scripts/core/ADS_Maintenance.lua")
dofile("scripts/core/ADS_ImplementState.lua")
dofile("scripts/events/ADS_TestLabEvent.lua")
dofile("gui/dialogs/ADS_TestLabCatalog.lua")
dofile("gui/dialogs/ADS_TestLabDialog.lua")
dofile("scripts/ADS_ConsoleCommands.lua")
local implement = {
    spec_AdvancedDamageSystemImplement = {debugEffects = {IMPLEMENT_WORK_AREA_SKIP = {value = 0.3}}},
    getFullName = function() return "Tool" end
}
local tractor = {
    getMotor = function() return {} end, isServer = true, spec_motorized = {}, getFullName = function() return "Tractor" end,
    spec_AdvancedDamageSystem = {
    STATUS = {READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance",
        REPAIR = "repair", BROKEN = "broken"},
    WORKSHOP = {DEALER = "dealer"},vehicleProfile = {transmissionType = "unknown"}, components = {alternator = {resource = 0.6, stress = 0.4}}},
    getAttachedImplements = function() return {{object = implement}} end
}
g_localPlayer = {getCurrentVehicle = function() return tractor end, getIsInVehicle = function() return true end}
local canUse = false
ADS_TestLabEvent.canUse = function() return canUse end
ADS_TestLabEvent.isTargetAllowed = function() return true end
local calls, pending = {}, false
ADS_TestLabEvent.execute = function(...)
    calls[#calls + 1] = {...}
    if pending then return true, "pending", 15 end
    return true
end
dofile("scripts/core/ADS_TestLabTools.lua")

assert(registration():find("administrator"))
canUse = true
registration()
local dialog = ADS_TestLabDialog.INSTANCE
assert(dialog.tabText1.textColor[1] == 0.02 and dialog.tabText2.textColor[1] == 0.8513 and dialog.statusLine.text:sub(1, 2) == "* ")
assert(dialog.valueHeader.visible and not dialog.lifeHeader.visible and dialog.listSliderBox.visible ~= nil)
assert(dialog.tab == "vehicle" and dialog.tabSelection1.visible and dialog.resetControlsButton.visible)
for _, row in ipairs(dialog.rows) do assert(row.id ~= "resetOverrides") end
for index, tab in ipairs({"vehicle", "components", "consumables", "effects", "tools"}) do
    assert(dialog["tabButton" .. index].labTab == tab)
end
assert(dialog.tabButton6 == nil and dialog.tabButton7 == nil)
dialog:onTab(dialog.tabButton2)
assert(dialog.selected.id == "alternator" and dialog.resourceInput.text == "60" and dialog.stressInput.text == "40")
assert(dialog.searchHint.visible and dialog.componentEditor.visible and not dialog.standardEditor.visible and not dialog.effectEditor.visible)
assert(dialog.progressControl.visible and dialog.failureControl.visible and not dialog.failureToggle.checked)
assert(dialog.progressInput.disabled and dialog.progressSlider.disabled and dialog.itemId == nil)
local function checkTicks(slider, expected)
    assert(slider.elements[#slider.elements] == slider.sliderElement, "thumb covers ticks even when disabled")
    for i, marker in ipairs(slider.labMarkers) do
        assert(slider.elements[i + 2] == marker, "ticks draw after the track and fill")
        assert(marker.visible == (i <= #expected),
            string.format("tick %d should be %s (%d expected)", i, i <= #expected and "visible" or "hidden", #expected))
        if marker.visible then
            local center = marker.position[1] + marker.size[1] / 2
            assert(math.abs(center / slider.size[1] - expected[i]) < 0.00001)
        end
    end
    assert(#slider.labMarkers >= #expected)
end
checkTicks(dialog.resourceSlider, {0.4})
checkTicks(dialog.progressSlider, {0, 0.2, 1})
assert(dialog:getCellTypeForItemInSection(nil, 1, 1) == "testRow")
assert(dialog.favoriteButton == nil and dialog.fieldOption == nil)
assert(dialog.noEffects.visible and not dialog.effectRow1.visible)
local function setFault(checked)
    dialog.failureToggle:setIsChecked(checked)
    dialog:onFailureToggle()
end
local cell = dialog.itemList.cells[1]
assert(cell.rowIcon.visible and cell.rowIcon.filename == "images/icons/service/components/alternator.dds")
assert(cell.lifeValue.text == "60%" and cell.rowValue.text == "40%")
assert(not cell.rowDetail.text:find("Stress"))
local selected = dialog.rows[1]
selected.stress = 0.000043
dialog:selectRow(selected)
dialog:populateCellForItemInSection(nil, 1, 1, cell)
assert(cell.rowValue.text == "0%" and dialog.stressInput.text == "0.0043")
selected.stress = 0.4
dialog:selectRow(selected)
dialog.rows[1] = {action = "vehicle", name = "Temperature", id = "temperature", value = 88.32119, unit = "°C"}
dialog:populateCellForItemInSection(nil, 1, 1, cell)
assert(cell.rowValue.text == "88.3 °C" and cell.rowDetail.text == "temperature")
dialog.rows[1] = selected
dialog:onMetricSlider(31, dialog.resourceSlider)
assert(not dialog.noEffects.visible and dialog.effectRow1.visible)
assert(dialog.currentValue1.text == "—" and dialog.changeBadge1.color == ADS_Utils.VALUE_BADGE_COLORS.orange)
local wearChanges = dialog.part.changes
dialog.stressInput:setText("-1")
dialog:onMetricInput(dialog.stressInput)
dialog:onApply()
assert(#calls == 0)
dialog.stressInput:setText("27,5")
dialog:onMetricInput(dialog.stressInput)
assert(dialog.part.changes == wearChanges, "stress does not invent an immediate breakdown")
dialog.defectOption:setIsChecked(true)
dialog:onDefect()
dialog:onDefect()
setFault(true)
assert(dialog.progressControl.visible and not dialog.progressInput.disabled and not dialog.progressSlider.disabled)
assert(#dialog.part.changes == 2, "only active draft effects are shown")
dialog:onMetricSlider(76, dialog.progressSlider)
assert(#dialog.part.changes == 3, "charging interruptions now present")
dialog:onApply()
assert(#calls == 1 and calls[1][2] == "component" and calls[1][3] == "alternator")
assert(calls[1][4] == "0.3" and calls[1][5] == "stress=0.275 defect=true failure=ALTERNATOR_FAILURE progress=0.75")
tractor.spec_AdvancedDamageSystem.activeBreakdowns = {ALTERNATOR_FAILURE = {componentId="alternator", breakdownProgress=0.75}}
dialog:onRefresh()
assert(dialog.progressControl.visible and dialog.progressInput.text == "75")
dialog:onMetricSlider(101, dialog.progressSlider)
dialog:onApply()
assert(calls[2][4] == "" and calls[2][5] == "failure=ALTERNATOR_FAILURE progress=1")
setFault(false)
assert(dialog.progressControl.visible and dialog.progressInput.disabled and dialog.progressSlider.disabled)
assert(dialog.draftValue1.text == "—" and dialog.changeBadge1.color == ADS_Utils.VALUE_BADGE_COLORS.ideal)
local removal = dialog.part.changes
dialog:onMetricSlider(71, dialog.progressSlider)
assert(dialog.part.changes == removal and dialog.progressInput.text == "75", "disabled slider ignores edits")
assert(dialog.stressInput.text == "0")
setFault(true)
assert(dialog.stressInput.text == "40", "undo removal restores the stress draft")
setFault(false)
dialog:onApply()
assert(calls[3][5] == "failure=ALTERNATOR_FAILURE progress=remove")
dialog.searchBox:setText("ALTERNATOR_FAILURE")
dialog:onSearch()
assert(dialog.selected.id == "alternator")
dialog:setTab("effects")
for _, row in ipairs(dialog.rows) do
    dialog:selectRow(row)
    assert(dialog.effectDescription.text == strings["ads_lab_description_" .. row.id:lower()])
    assert(dialog.effectId.text == "#" .. row.registryId .. "    /    " .. row.id)
    assert(dialog.effectParameters.visible == row.hasParameters)
    assert(dialog.effectNotes.position[2] + 302 < (dialog.effectParameters.visible and 436 or 502))
    assert(dialog.effectNotice.position[2] == (row.active and 118 or 64))
end
dialog.searchBox:setText("alternator_charge_dropout")
dialog:onSearch()
assert(#dialog.rows == 1 and dialog.effectExtra.text == "duration=1500")
assert(not dialog.searchHint.visible and not dialog.standardEditor.visible)
dialog:onSlider(1)
assert(dialog.effectInput.text == tostring(dialog.selected.min))
dialog.effectInput:setText("2.5")
dialog:onApply()
assert(calls[4][2] == "effect" and calls[4][4] == "2.5" and calls[4][5] == "duration=1500")
dialog:onMachine(2)
dialog.searchBox:setText("implement_work_area_skip")
dialog:onSearch()
assert(dialog.selected.id == "IMPLEMENT_WORK_AREA_SKIP")
assert(dialog.effectExtra.text == "duration=450 mode=0 period=1400 pos=0.5")
assert(dialog.effectNotice.position[2] == 118 and dialog.secondaryButton.visible)
local submit = dialog.submit
local sent
dialog.submit = function(_, _, _, _, extra) sent = extra end
dialog:onApply()
assert(sent == "", "displayed defaults must not override omitted parameters")
dialog.effectExtra:setText("mode=2")
dialog:onApply()
assert(sent == "mode=2", "manual parameter edits are submitted")
dialog.submit = submit
dialog:onClearEffects()
confirm(false)
assert(#calls == 4)
pending = true
dialog:onClearEffects()
confirm(true)
assert(calls[5][1] == implement and calls[5][2] == "clearEffects")
dialog:onApply()
assert(#calls == 5)
ADS_TestLabDialog.onResult(implement, true, nil, 14)
assert(dialog.pending == 15)
ADS_TestLabDialog.onResult(implement, true, nil, 15)
assert(dialog.pending == nil)
implement.spec_AdvancedDamageSystemImplement.debugEffects = {}
dialog:update(ADS_Config.TEST_LAB.RESULT_REFRESH_MS)
assert(dialog.selected == nil, "delayed refresh sees the replicated removal")
dialog:onMachine(1)
g_brandManager = {getBrandByIndex = function() return {name = "Fendt"} end}
tractor.getBrand = function() return 1 end
tractor.spec_AdvancedDamageSystem.maintenanceLog = {}
function getTextWidth(_, text) return #text * 7 end
function utf8Strlen(text) return #text end
function utf8Substr(text, index, length) return text:sub(index + 1, index + length) end
local errors = {}
Logging = {error = function(_, _, err) errors[#errors + 1] = err end}
dialog:setTab("tools")
assert(not dialog.resetControlsButton.visible and dialog.toolEditor.visible and not dialog.standardEditor.visible)
assert(dialog:getTitleForSectionHeader(nil, 1) == "Diagnostic reports")
assert(dialog.applyButton.text == "Refresh report" and dialog.toolTarget.text == "Tractor")
assert(dialog.reportPanel.visible and not dialog.toolNotes.visible and dialog.secondaryButton.text == "Print report to console")
assert(#errors == 0, errors[1])
assert(dialog.report.raw[1] == "--- Vehicle Debug Info ---" and #dialog.report.lines > #dialog.report.raw)
assert(dialog.reportList.cells[1].line.text == dialog.report.raw[1])
for _, row in ipairs(dialog.rows) do
    if row.command then assert(type(AdvancedDamageSystem.ConsoleCommands[row.command]) == "function", row.command) end
    assert(row.detail ~= "" and row.section ~= nil)
end
local commands = AdvancedDamageSystem.ConsoleCommands
local reportCount = 0
for _, row in ipairs(dialog.rows) do
    if row.report then reportCount = reportCount + 1 end
end
assert(reportCount == 14)
tractor.spec_AdvancedDamageSystem.maintenanceLog = {{id = 32, type = "inspection", location = "dealer"}}
dialog:reloadRows("localTool/log")
assert(dialog.report.raw[1] == "--- ADS Service Log (1 entries) ---", errors[1])
assert(dialog.report.raw[2]:find("id=32") and dialog.report.raw[3]:find("dealer"))
assert(dialog.reportList.cells[1].lineShade.visible and not dialog.reportList.cells[2].lineShade.visible)
tractor.spec_AdvancedDamageSystem.maintenanceLog = {}
dialog:onApply()
assert(dialog.report.raw[1] == "ADS: Service log is empty." and #dialog.report.lines == 1)
dialog:reloadRows("localTool/tyres")
assert(dialog.report.raw[1] == "[ADS Tyres] No wheel data for this vehicle.")
local original, captured = print, {}
print = function(line) captured[#captured + 1] = line end
dialog:onApply()
assert(#captured == 0, "opening or refreshing reports should not flood the console")
dialog:onSecondary()
commands:tyreInfo()
print = original
assert(#captured == 2 and captured[1] == captured[2])
local tyreInfo = commands.tyreInfo
local path = string.rep("vehicleXML", 32)
commands.tyreInfo = function(self) self.reportLine(path) end
dialog:onApply()
assert(table.concat(dialog.report.lines) == path and #dialog.report.lines > 1)
assert(dialog.reportList.selection == 1 and dialog.report.raw[1] == path)
commands.tyreInfo = function() end
dialog:onApply()
assert(not dialog.secondaryButton.visible and dialog.report.lines[1] == strings.ads_lab_reportEmpty)
commands.tyreInfo = function() error("vehicle removed") end
dialog:onApply()
assert(#errors == 1 and dialog.report.lines[1] == strings.ads_lab_reportError)
commands.tyreInfo = tyreInfo
local trace, spawn = commands.starterTrace, commands.spawnTestVehicle
local toolArg
commands.starterTrace = function(_, arg) toolArg = arg end
commands.spawnTestVehicle = commands.starterTrace
dialog.searchBox:setText("ads_starterTrace")
dialog:onSearch()
assert(#dialog.rows == 1 and dialog.secondaryButton.visible and not dialog.toolParameters.visible)
assert(not dialog.reportPanel.visible and dialog.toolNotes.visible and #dialog.report.raw == 0)
dialog:onApply()
assert(toolArg == "on")
dialog:onSecondary()
assert(toolArg == "off")
dialog:onClearSearch()
dialog:reloadRows("localTool/spawn")
assert(dialog.toolParameters.visible and not dialog.secondaryButton.visible)
dialog.extraInput:setText("cultivators")
dialog:onApply()
assert(dialog.statusLine.text == strings.ads_lab_spawnOnFoot and toolArg == "off")
local driver = g_localPlayer
g_localPlayer = {getCurrentVehicle = function() return nil end, getIsInVehicle = function() return false end}
dialog:onRefresh()
assert(dialog.selected.id == "spawn" and #dialog.sections == 2)
dialog.extraInput:setText("clear")
dialog:onApply()
assert(dialog.statusLine.text == "Shop category or model" and toolArg == "off")
dialog.extraInput:setText("cultivators")
dialog:onApply()
confirm(false)
assert(toolArg == "off")
dialog:onApply()
confirm(true)
assert(toolArg == "cultivators" and #calls == 5)
g_localPlayer = driver
commands.starterTrace, commands.spawnTestVehicle = trace, spawn
dialog:setTab("vehicle")
assert(dialog.resetControlsButton.visible and not dialog.toolEditor.visible)
dialog:onApply()
confirm(false)
assert(#calls == 5)
pending = false
local spec = tractor.spec_AdvancedDamageSystem
spec.components.cylinderPistonCranktrain = {resource = 0.55}
spec.activeBreakdowns.ENGINE_SEIZURE = {breakdownProgress = 0.3}
dialog:setTab("components")
dialog.searchBox:setText("ENGINE_SEIZURE")
dialog:onSearch()
assert(#dialog.rows == 0 and not dialog.editor.visible)
dialog.searchBox:setText("CYLINDER_PISTON_CRANKTRAIN_FAILURE")
dialog:onSearch()
assert(dialog.failureControl.visible and not dialog.failureOption.visible and dialog.progressControl.visible and dialog.progressSlider.disabled)
assert(dialog.part.failure.id == "CYLINDER_PISTON_CRANKTRAIN_FAILURE")
-- Smoke and torque share one threshold. Oil burn rises from the first wear.
checkTicks(dialog.resourceSlider, {0.4, 1 - ADS_Config.COMPONENTS.MOTOR_OIL_WEAR_EFFECT.START_PROGRESS})
checkTicks(dialog.progressSlider, {0, 0.25, 0.5, 0.75, 1})
assert(dialog.currentValue1.text == "Active" and not dialog.changeBadge1.visible, "unchanged seizure is neutral")
setFault(true)
dialog:onMetricSlider(1, dialog.resourceSlider)
dialog:onMetricSlider(101, dialog.progressSlider)
assert(#dialog.part.changes == 8 and dialog.effectRow8.visible and not dialog.noteNext.visible)
assert(dialog.effectName8.text == dialog.part.changes[8].name)
dialog:onMetricSlider(56, dialog.resourceSlider)
setFault(false)
assert(dialog.notePage == 1 and not dialog.noteNext.visible and not dialog.effectRow3.visible)
assert(dialog.effectRow2.visible and dialog.part.changes[2].id == "MOTOR_OIL_CONSUMPTION_MODIFIER"
    and dialog.part.changes[2].direction == 0, "restoring 55% resource retains the unchanged oil burn effect")
dialog.searchBox:setText("alternator")
dialog:onSearch()
checkTicks(dialog.resourceSlider, {0.4}) -- hide the reused oil consumption tick
checkTicks(dialog.progressSlider, {0, 0.2, 1})
for i = 1, 3 do
    dialog:setTab("effects")
    assert(dialog.effectEditor.visible and dialog.itemId == nil and dialog.selected.action == "effect")
    assert(not cell.rowIcon.visible and cell.rowName.position[1] == 12)
    assert(not cell.lifeBadge.visible and not cell.lifeValue.visible and cell.rowName.size[1] == 444)
    assert(cell.rowName.text == dialog.selected.name)
    for _, row in ipairs(dialog.rows) do assert(row.action == "effect") end
    dialog:setTab("components")
    assert(#dialog.rows == 2 and dialog.selected.id == "cylinderPistonCranktrain")
    assert(dialog.componentEditor.visible and not dialog.standardEditor.visible and not dialog.effectEditor.visible)
    assert(cell.lifeBadge.visible and cell.lifeValue.visible and cell.rowName.size[1] == 286 and cell.rowName.position[1] == 48)
    assert(cell.rowValue.text == "0%" and cell.rowName.text == dialog.selected.name)
    assert(dialog.itemName.text == dialog.selected.name and dialog.resourceInput.text == "55")
end
spec.adsVehicleCapabilities = {harvestProfile = {id = "cotton", unloading = "module"}}
spec.components.cottonPickingUnit = {resource = 0.8}
dialog:setTab("components")
dialog.searchBox:setText("COTTON_PICKING_UNIT_FAILURE")
dialog:onSearch()
assert(dialog.failureOption.visible and dialog.failureControl.visible)
setFault(true)
dialog:onFailureChoice(2)
assert(dialog.part.index == 1 and dialog.failureOption.state == 1, "do not lose staged fault edits")
setFault(false)
dialog:onFailureChoice(2)
assert(dialog.part.index == 2 and not dialog.failureToggle.checked)
-- Bind actual grouped editor data to recycled component cells.
dofile("scripts/core/ADS_Consumables.lua")
dofile("scripts/core/ADS_Factors.lua")
dofile("scripts/core/ADS_Thermal.lua")
dofile("scripts/core/ADS_Hydraulic.lua")
dofile("scripts/core/ADS_TestLabTools.lua")
ADS_Components.hasComponentSystem = function() return true end
spec.consumables = {
    motorOil = {level = 0.750123456789, quality = 0.6, tier = "ORIGINAL"},
    oilFilter = {clogging = 0.2, tier = "LIZARD"},
    engineDeposits = {level = 0.3},
    battery = {health = 0.95, tier = "PREMIUM"}
}
spec.batterySoc = 0.4
spec.engineLubricationLevel = 0.3428
dialog:onTab(dialog.tabButton3)
assert(#dialog.rows == 4 and dialog.selected.id == "motorOil")
assert(dialog.consumableEditor.visible and not dialog.componentEditor.visible and dialog.itemId == nil)
assert(cell.rowName.text == "Engine oil")
assert(cell.rowIcon.filename == "images/icons/service/consumables/motorOil.dds")
assert(not cell.lifeBadge.visible and not cell.lifeValue.visible and cell.rowName.size[1] == 408)
local colors = ADS_Utils.VALUE_BADGE_COLORS
assert(cell.rowValue.text == "Lubrication  34.3%" and cell.rowBadge.color == colors.orange)
assert(cell.rowDetail.text:find("75%%") and cell.rowDetail.text:find("60%%"))
local deposits, filter, battery = dialog.itemList.cells[2], dialog.itemList.cells[3], dialog.itemList.cells[4]
assert(not deposits.lifeBadge.visible and deposits.rowName.size[1] == 408)
assert(deposits.rowValue.text == "Level  30%" and deposits.rowBadge.color == colors.green)
assert(filter.rowValue.text == "Clogging  20%" and filter.rowBadge.color == colors.ideal
    and filter.rowValue.visible and not filter.rowBadge.visible, "a good reading is plain text")
assert(battery.rowValue.text == "Charge  40%" and battery.rowDetail.text == "Health  95%")
assert(dialog.consumableInput2.text == "60" and dialog.tierOption.state == 2)
assert(dialog.readingControl.visible and dialog.readingTitle.text == "Engine lubrication")
checkTicks(dialog.consumableSlider1, {0.322854/1.25, 0.361789/1.25, 0.517682/1.25, 0.75/1.25, 1.05/1.25})
checkTicks(dialog.consumableSlider2, {0.5, 1})
assert(#dialog.consumableSlider1.texts == 126 and #dialog.consumableSlider2.texts == 101)
local count = #calls
dialog:onApply()
assert(#calls == count, "display precision does not alter stored values")
dialog:onTierChoice(3)
dialog:onApply()
assert(calls[count+1][5] == "tier=PREMIUM")
dialog:onConsumableSlider(126, dialog.consumableSlider1)
assert(cell.rowValue.text == "Lubrication  34.3%", "the list keeps applied oil values during editing")
spec.engineLubricationLevel = nil
local function change(id)
    for _, item in ipairs(dialog.consumable.changes) do
        if item.id == id then return item end
    end
end
assert(change("EXHAUST_SMOKE_EFFECT").direction == 1 and change("ENGINE_LUBRICATION_LEVEL_MODIFIER"))
assert(spec.consumables.motorOil.level == 0.750123456789, "preview never writes to the live oil")
dialog.consumableInput2:setText("101")
dialog:onApply()
assert(#calls == count+1, "invalid quality blocks the entire draft")
dialog.consumableInput2:setText("30,5")
dialog:onConsumableInput(dialog.consumableInput2)
dialog:onTierChoice(1)
pending = true
dialog:onApply()
local call = calls[count+2]
assert(call[2] == "consumables" and call[3] == "motorOil" and call[4] == "")
assert(call[5] == "level=1.25 quality=0.305 tier=LIZARD")
dialog:onConsumableSlider(51, dialog.consumableSlider2)
dialog:onTierChoice(2)
ADS_TestLabDialog.onResult(tractor, true, nil, 15)
dialog:update(ADS_Config.TEST_LAB.RESULT_REFRESH_MS)
assert(dialog.consumableInput2.text == "50", "a late reply preserves a newer draft")
pending = false
assert(dialog.selected.tier == "LIZARD" and dialog.selected.fields[2].value == 0.305)
dialog:onConsumableSlider(61, dialog.consumableSlider2)
dialog:onApply()
assert(calls[#calls][5] == "quality=0.6 tier=ORIGINAL", "reverting pending edits must send the original values")
dialog:selectRow(dialog.rows[2])
assert(not dialog.tierControl.visible and not dialog.consumableControl2.visible)
dialog:selectRow(dialog.rows[3])
assert(dialog.tierControl.visible and dialog.tierOption.state == 1 and not dialog.consumableControl2.visible)
dialog.searchBox:setText("batterySoc")
dialog:onSearch()
assert(#dialog.rows == 1 and dialog.selected.id == "battery" and dialog.consumableInput2.text == "40")
dialog:onConsumableSlider(1, dialog.consumableSlider1)
assert(dialog.consumableInput1.text == "0.01")
checkTicks(dialog.consumableSlider2, {0.001, 0.2})
dialog:onConsumableSlider(101, dialog.consumableSlider1)
dialog:onTierChoice(2)
assert(change("batteryCapacity").direction == 1 and change("batteryResistance").direction == 1)
local cached = spec.resolvedEffectCache
local alt = cached and cached.ALTERNATOR_OUTPUT_MODIFIER
dialog:onConsumableSlider(1, dialog.consumableSlider2)
assert(change("ENGINE_FAILURE") and change("LIGHTS_FAILURE") and change("batteryAgeingIncrease"))
assert(spec.batterySoc == 0.4 and spec.consumables.battery.tier == "PREMIUM")
assert(spec.resolvedEffectCache == cached and (not cached or cached.ALTERNATOR_OUTPUT_MODIFIER == alt))
spec.externalPowerConnection = {}
dialog:onConsumableSlider(1, dialog.consumableSlider2)
assert(change("ENGINE_FAILURE") and change("LIGHTS_FAILURE"), "a cable alone provides no power")
spec.externalPowerConnection = {kind = "mobileCharger", object = {}}
dialog:onConsumableSlider(1, dialog.consumableSlider2)
assert(not change("ENGINE_FAILURE") and not change("LIGHTS_FAILURE"))
spec.externalPowerConnection = nil
spec.activeBreakdowns.INSUFFICIENT_AIR_SUPPLY = {breakdownProgress = 0.5}
spec.consumables.airFilter = {clogging = 0.75, permanentClogging = 0.2, tier = "ORIGINAL"}
spec.consumables.hitchLubrication = {level = 0.4, tier = "ORIGINAL", greaseShares = {ORIGINAL = 1}}
spec.consumables.ptoLubrication = {level = 0.3, tier = "PREMIUM", greaseShares = {PREMIUM = 1}}
AdvancedDamageSystem.getVehicleCapability = function(_, key)
    return key == "hitchLubricationEnabled" or key == "ptoLubricationEnabled"
end
dialog.searchBox:setText("airFilter")
dialog:onRefresh()
assert(dialog.consumableHint.visible and dialog.consumableInput2.text == "20")
assert(cell.rowValue.text == "Clogging  75%" and cell.rowBadge.color == colors.orange)
assert(cell.rowDetail.text == "Permanent clogging  20%")
assert(dialog.readingControl.position[2] == 348 and dialog.consumableHint.position[2] == 282)
assert(dialog.componentNotes.position[2] == 66, "longest editor clears Apply by 12px")
dialog:onTierChoice(3)
assert(change("cloggingRate").direction == -1)
dialog:onTierChoice(2)
assert(dialog.tierControl.position[2] == 392 and dialog.consumableControl2.visible)
checkTicks(dialog.consumableSlider1, {0.5, 0.75})
checkTicks(dialog.consumableSlider2, {0.5, 0.75})
dialog:onConsumableSlider(91, dialog.consumableSlider2)
assert(dialog.consumableInput1.text == "90" and dialog.consumableSlider1.state == 91)
assert(dialog.readingValue.text:find("10%%$") and change("ENGINE_TORQUE_MODIFIER"))
dialog:onConsumableSlider(21, dialog.consumableSlider1)
assert(dialog.consumableInput1.text == "90" and dialog.consumableSlider1.state == 91)
dialog:onConsumableSlider(11, dialog.consumableSlider2)
assert(dialog.consumableInput1.text == "90")
dialog:onConsumableSlider(41, dialog.consumableSlider1)
assert(change("ENGINE_TORQUE_MODIFIER").draft == "—")
dialog.consumableInput2:setText("85,5")
dialog:onConsumableInput(dialog.consumableInput2)
assert(dialog.consumableInput1.text == "85,5" and dialog.consumableSlider1.state == 87)
assert(spec.consumables.airFilter.clogging == 0.75 and spec.consumables.airFilter.permanentClogging == 0.2)
dialog:onApply()
assert(calls[#calls][5] == "clogging=0.855 permanentClogging=0.855")
dialog.searchBox:setText("oilFilter")
dialog:onSearch()
checkTicks(dialog.consumableSlider1, {0.5, 0.75})
dialog:onConsumableSlider(76, dialog.consumableSlider1)
assert(change("bypass").draft == "100%")
dialog:onTierChoice(3)
checkTicks(dialog.consumableSlider1, {0.5, 1})
assert(change("bypass").draft == "50%" and dialog.readingValue.text:find("50%%$"))
dialog.searchBox:setText("motorOil")
dialog:onSearch()
dialog:onConsumableSlider(31, dialog.consumableSlider1)
assert(change("ENGINE_KNOCKING_NOISE_EFFECT") and change("ENGINE_SEIZURE_CHANCE"))
dialog:onConsumableSlider(70, dialog.consumableSlider1)
assert(not change("ENGINE_SEIZURE_CHANCE") and not change("ENGINE_KNOCKING_NOISE_EFFECT"))
assert(not change("ENGINE_TORQUE_MODIFIER"), "adequate pressure at 69% fill")
local tools = ADS_TestLabTools
local function preview(key, state)
    return tools.previewConsumable(tractor, key, state, tools.consumablePreviewContext(tractor, key))
end
local function near(a, b) assert(math.abs(a - b) < 0.00001, tostring(a) .. " vs " .. tostring(b)) end
spec.activeBreakdowns.MOTOR_OIL_OVERFILL = {breakdownProgress = 1}
spec.debugEffects = {ENGINE_LUBRICATION_LEVEL_MODIFIER = {value = -0.15}}
local revision, cache = spec.effectRevision, spec.resolvedEffectCache
local ctx = tools.consumablePreviewContext(tractor, "motorOil")
local now = tools.previewConsumable(tractor, "motorOil", {level=1, quality=1}, ctx, true)
near(now.reading, 0.5)
assert(now.effects.ENGINE_LUBRICATION_LEVEL_MODIFIER, "Now includes overfill still decaying at a normal level")
near(preview("motorOil", {level=1, quality=1}).reading, 0.85)
near(preview("motorOil", {level=1.25, quality=1}).reading, 0.5)
assert(spec.effectRevision == revision and spec.resolvedEffectCache == cache)
assert(spec.activeBreakdowns.MOTOR_OIL_OVERFILL.breakdownProgress == 1)
spec.debugEffects, spec.activeBreakdowns = {}, {}
near(preview("transmissionHydraulicOil", {level=1.25, quality=1}).reading, 0.7)
near(preview("hydraulicOil", {level=1.25, quality=1}).reading, 0.8)
near(preview("hydraulicOil", {level=1, quality=0.15}).reading, 0.15)
for _, oil in ipairs({"motorOil", "transmissionHydraulicOil", "hydraulicOil"}) do
    local premium = preview(oil, {level=1, quality=1, tier="PREMIUM"})
    near(premium.reading, 1)
    near(premium.factors.oilLoad, 0.7)
    near(premium.factors.oilCold, 0.7)
    local budget = preview(oil, {level=1, quality=1, tier="LIZARD"})
    near(budget.factors.oilLoad, 1.5)
    near(budget.factors.oilCold, 1.3)
end
near(preview("coolant", {level=1, quality=1, tier="PREMIUM"}).reading, 1.06)
near(preview("coolant", {level=1, quality=1, tier="PREMIUM"}).impacts.coolingLoss, 0)
near(preview("engineDeposits", {level=0.5}).impacts.oilContaminationIncrease,
    ADS_Config.CONSUMABLES.ENGINE_DEPOSITS.MOTOR_OIL_CONTAMINATION_QUALITY_DEGRADATION_MAXIMUM_INCREASE * 0.5)
near(preview("airIntakeClogging", {clogging=0.96}).reading, 0.04)
for _, key in ipairs({"chassisLubrication", "hitchLubrication", "ptoLubrication", "workUnitLubrication", "loaderLubrication",
    "implementJointLubrication", "implementBearingLubrication", "implementChainLubrication", "implementFasteners"}) do
    local factor = key == "implementFasteners" and "looseFastenersFactor" or "greaseWearFactor"
    local low = preview(key, {level=0, tier="PREMIUM"})
    if key ~= "implementChainLubrication" or ADS_Config.FACTORS.IMPLEMENT_CHAIN_GREASE_DEFICIT.ENABLED then
        assert(low.impacts[factor] > 0 and preview(key, {level=1}).impacts[factor] == 0, key)
    end
end
assert(not preview("fuelFilter", {clogging=0.50}).effects.ENGINE_TORQUE_MODIFIER)
assert(preview("fuelFilter", {clogging=0.75}).effects.ENGINE_STALLS_CHANCE)
near(preview("radiatorClogging", {clogging=0.5}).impacts.radiatorLoss, 0.05)
near(preview("coolant", {level=0, quality=1}).impacts.coolingLoss, 1)
spec.airIntakeClogging = 0.85
near(preview("airFilter", {clogging=0.1}).reading, 0.15)
local hasPump = ADS_Hydraulic.hasWorkHydraulics
ADS_Hydraulic.hasWorkHydraulics = function() return true end
tractor.adsSeparateHydraulicCircuit = true
assert(not preview("transmissionHydraulicOil", {level=0.1, quality=1}).effects.HYDRAULIC_HEAT_MODIFIER)
assert(preview("hydraulicOil", {level=0.1, quality=1}).effects.HYDRAULIC_HEAT_MODIFIER)
near(preview("hydraulicOilFilter", {clogging=1, tier="ORIGINAL"}).impacts.filterFillLoss, 0.4)
assert(not preview("transmissionHydraulicOilFilter", {clogging=1}).impacts.filterFillLoss)
near(preview("hydraulicOil", {level=0.1, quality=1}).impacts.pumpFillLoss, 1)
tractor.adsSeparateHydraulicCircuit = false
assert(preview("transmissionHydraulicOil", {level=1, quality=1}).label == "sharedLubrication")
assert(preview("transmissionHydraulicOil", {level=0.1, quality=1}).effects.HYDRAULIC_HEAT_MODIFIER)
near(preview("transmissionHydraulicOilFilter", {clogging=1}).impacts.filterFillLoss, 0.4)
ADS_Hydraulic.hasWorkHydraulics = hasPump
dialog.searchBox:setText("hitchLubrication")
dialog:onSearch()
assert(dialog.tierTitle.text == strings.ads_grease_type_title and dialog.tierControl.position[2] == 458)
assert(dialog.consumableHint.text == strings.ads_lab_greaseHint and not dialog.consumableControl2.visible)
assert(cell.rowIcon.filename == "images/icons/service/consumables/hitchLubrication.dds")
assert(not cell.lifeBadge.visible and dialog.tierOption.texts[2] == strings.ads_grease_badge_original)
assert(cell.rowValue.text == "Lubrication  40%" and cell.rowBadge.color == colors.yellow)
spec.consumables.hitchLubrication.greaseShares = {ORIGINAL=0.75, LIZARD=0.25}
dialog:onRefresh()
dialog:onConsumableSlider(21, dialog.consumableSlider1)
assert(change("greaseLoad").direction == 0 and change("greaseWearFactor").direction == 1)
near(dialog.consumable.current.factors.greaseLoad, 0.7)
dialog:onTierChoice(3)
assert(change("greaseLoad").direction == 1 and change("greaseSpeed").direction == -1)
assert(spec.consumables.hitchLubrication.greaseShares.ORIGINAL == 0.75)
dialog.searchBox:setText("ptoLubrication")
dialog:onSearch()
assert(cell.rowIcon.filename == "images/icons/service/consumables/ptoLubrication.dds")
assert(cell.rowValue.text == "Lubrication  30%")
AdvancedDamageSystem.getVehicleCapability = function(_, key) return key == "requiresBlowOut" end
spec.radiatorClogging = 0.96
dialog.searchBox:setText("radiatorClogging")
dialog:onRefresh()
assert(not cell.lifeBadge.visible and cell.rowValue.text == "Clogging  96%" and cell.rowBadge.color == colors.red)
dialog:setTab("effects")
assert(not dialog.consumableEditor.visible and not cell.rowIcon.visible)
spec.rawEngineTemperature = 78.25
dialog:setTab("vehicle")
dialog.searchBox:setText("rawEngineTemperature")
dialog:onSearch()
assert(dialog.freezeControl.visible and not dialog.freezeOption:getIsChecked())
assert(dialog.valueControl.visible and dialog.itemId == nil and dialog.valueUnit.text == "°C")
assert(dialog.detailBlock.position[2] == 262 and dialog.preset1 == nil)
dialog.freezeOption:setIsChecked(true)
dialog:onApply()
assert(calls[#calls][5] == "hold")
dialog.freezeOption:setIsChecked(true)
-- Keyboard edits change the visible buffer without a slider click.
dialog.valueInput.text = "91,75"
dialog:onValueEdited()
dialog:onApply()
assert(calls[#calls][4] == "91.75" and calls[#calls][5] == "freeze")
dialog:onApply()
assert(calls[#calls][5] == "resume")
dialog:onClearSearch()
assert(dialog.selected.id == "reinitialize" and dialog.vehicleChoice.visible)
assert(dialog.vehicleChoice.texts[3] == "Careful use")
dialog.vehicleChoice:setState(3)
dialog:onApply()
confirm(true)
assert(calls[#calls][2] == "reinitialize" and calls[#calls][4] == "careful")
assert(dialog:getTitleForSectionHeader(nil, 1) == "General")
assert(dialog:getTitleForSectionHeader(nil, 2) == "Thermal model")
dialog:onRow(nil, 2, 1)
assert(dialog.selected.id == "rawEngineTemperature" and dialog.telemetryPanel.visible)
dialog:onRow(nil, 2, 2)
assert(dialog.selected.id == "thermostat" and dialog.valueSlider.disabled)
dialog.freezeOption:setIsChecked(true)
dialog:onManualMode()
assert(not dialog.valueSlider.disabled)
dialog.valueInput.text = "32,5"
dialog:update(550)
assert(dialog.valueInput.text == "32,5")
dialog:onApply()
assert(calls[#calls][2] == "override" and calls[#calls][4] == "0.325")
assert(dialog.selected.id == "thermostat")
tractor.getIsMotorStarted = function() return false end
ADS_Hydraulic.hasWorkHydraulics = function() return true end
dialog:onRefresh()
assert(dialog:getTitleForSectionHeader(nil, 3) == "Electrical system")
assert(dialog:getTitleForSectionHeader(nil, 4) == "Hydraulics")
dialog:onRow(nil, 3, 1)
assert(dialog.telemetryPanel.visible and dialog.reading1.visible)
dialog:onRow(nil, 4, 1)
assert(dialog.selected.id == "pumpType" and dialog.vehicleChoice.visible and not dialog.freezeControl.visible)
dialog.vehicleChoice:setState(3)
dialog:update(550)
dialog:onApply()
assert(calls[#calls][3] == "pumpType" and calls[#calls][4] == "2")
dialog.vehicleChoice:setState(1)
dialog:onApply()
assert(calls[#calls][4] == "")
dialog.searchBox:setText("ambient")
dialog:onSearch()
assert(dialog.selected.id == "ambient" and dialog.vehicleWarning.visible)
assert(dialog:getNumberOfSections() == 1 and dialog:getTitleForSectionHeader(nil, 1) == "Thermal model")
tractor.isServer, pending = false, true
dialog:onRefresh()
assert(dialog.sampleRequest == 15 and not dialog.pending)
ADS_TestLabDialog.onResult(tractor, true, "ambient=-12.5 current=-12.5", 15)
assert(dialog.valueInput.text == "-12.5" and dialog.readingValue1.text == "-12.50 °C")
dialog:update(501)
dialog:setTab("components")
local selectedPart = dialog.selected
ADS_TestLabDialog.onResult(tractor, true, "ambient=25 current=25", 15)
assert(selectedPart and dialog.selected == selectedPart and not dialog.telemetryPanel.visible)
implement.spec_powerConsumer = {maxForce = 50}
tractor.isServer, pending = true, false
dialog:setTab("vehicle")
dialog.searchBox:setText("no_such_setting")
dialog:onSearch()
assert(dialog.selected == nil and dialog.resetControlsButton.visible)
dialog:onResetControls()
confirm(true)
assert(calls[#calls][2] == "resetOverrides" and calls[#calls][3] == "resetOverrides")
dialog:onMachine(2)
assert(not dialog.resetControlsButton.visible)
local implementRows = ADS_TestLabTools.rows(implement, "vehicle")
assert(implementRows[1].id == "reinitialize" and implementRows[2].id == "draft")
assert(implementRows[2].min == 0 and implementRows[2].max == 3 and #implementRows == 2)
assert(not dialog.freezeControl.visible)
dialog:onClose()
assert(dialog.vehicle == nil and dialog.targets == nil)
