AdvancedDamageSystem = {}
ADS_Config = { VEHICLE_STATE = {} }
function addConsoleCommand() end
dofile("scripts/ADS_ConsoleCommands.lua")

local vehicle = {
    isServer = true,
    getFullName = function() return "Tractor" end,
    spec_AdvancedDamageSystem = {}
}
local tipSpecName = "spec_FS25_VariableTipControl.variableTipControl"
local trailer = {
    getFullName = function() return "Trailer" end,
    [tipSpecName] = { enabled = true, active = false }
}
vehicle.spec_AdvancedDamageSystem.implementObjects = { vehicle, trailer }

local commands = AdvancedDamageSystem.ConsoleCommands
local state, sampleReads, lines = nil, 0, nil
commands._overrideVehicle = vehicle
commands.reportLine = function(line) lines[#lines + 1] = line end
ADS_Hydraulic = {
    getState = function(target)
        assert(target == vehicle, "read the selected vehicle's simulation")
        sampleReads = sampleReads + 1
        return state
    end
}

local function report()
    lines = {}
    commands:hydraulicInfo()
    return table.concat(lines, "\n")
end

local function contains(output, text)
    assert(output:find(text, 1, true) ~= nil, "Missing diagnostic line: " .. text .. "\n" .. output)
end

local baseline = report()
assert(#lines == 3 and sampleReads == 0, "keep the usual report when neither integration is available")
ADS_Compat = {}
assert(report() == baseline, "keep the usual report when neither sampler is installed")

ADS_Compat.sampleManualLinkage = function() error("console report must not sample it again") end
ADS_Compat_ManualMachineHydraulicsControl = { settings = { linkageEnabled = false } }
local output = report()
contains(output, "last pump sample: unavailable")
contains(output, "JMZ | available=true | linkage enabled=false | registered hitch strokes=0")
contains(output, "VTC | available=false | registered tipping strokes=0")

ADS_Compat.sampleManualTip = ADS_Compat.sampleManualLinkage
ADS_Compat_ManualMachineHydraulicsControl.settings.linkageEnabled = true
state = { consumers = { { manualSource = "JMZ" }, {}, { manualSource = "VTC" } } }
output = report()
contains(output, "last pump sample: available")
contains(output, "JMZ | available=true | linkage enabled=true | registered hitch strokes=1")
contains(output, "VTC | available=true | registered tipping strokes=1")
contains(output, "Trailer | manual tipping enabled=true | active=false")

trailer[tipSpecName].active = true
state.consumers = { {}, {} }
output = report()
contains(output, "VTC | available=true | registered tipping strokes=0")
contains(output, "Trailer | manual tipping enabled=true | active=true")

vehicle.isServer = false
output = report()
contains(output, "the attachment snapshot is server-only; check it on the host.")
assert(#lines == 2 and sampleReads == 3, "client report must not read server state")

local refreshes = 0
vehicle.isServer = true
ADS_Hydraulic.update = function(_, dt)
    assert(dt == 0)
    refreshes = refreshes + 1
end
for index = 1, 50 do
    local name, reportState = debug.getupvalue(commands.hydraulicSim, index)
    assert(name ~= nil, "pump report reader not found")
    if name == "getHydraulicReportState" then
        assert(reportState(vehicle, "info") == state and refreshes == 0, "preserve manual travel on read")
        reportState(vehicle, "reset")
        assert(refreshes == 1, "apply overrides immediately")
        ADS_Compat = {}
        reportState(vehicle, "info")
        assert(refreshes == 2, "preserve the unmodified refresh without integrations")
        break
    end
end

print("ADS manual hydraulics diagnostics tests passed")
