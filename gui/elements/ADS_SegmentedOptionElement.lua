ADSSegmentedOptionElement = {}

local ADSSegmentedOptionElement_mt = Class(ADSSegmentedOptionElement, MultiTextOptionElement)

Gui.registerGuiElement("ADSSegmentedOption", ADSSegmentedOptionElement)
Gui.registerGuiElementProcFunction("ADSSegmentedOption", Gui.assignPlaySampleCallback)

function ADSSegmentedOptionElement.new(target, customMt)
    local self = MultiTextOptionElement.new(target, customMt or ADSSegmentedOptionElement_mt)

    self.optionCount = 3
    self.sliderElement = nil
    self.middle1ButtonElement = nil
    self.middle2ButtonElement = nil
    self.defaultProfileSliderThreePart = nil
    self.defaultProfileButtonMiddle1 = nil
    self.defaultProfileButtonMiddle2 = nil

    return self
end

function ADSSegmentedOptionElement:loadProfile(profile, applyProfile)
    ADSSegmentedOptionElement:superClass().loadProfile(self, profile, applyProfile)

    self.optionCount = math.clamp(profile:getNumber("optionCount", self.optionCount), 3, 4)
    self.defaultProfileSliderThreePart = profile:getValue(
        "defaultProfileSliderThreePart",
        self.defaultProfileSliderThreePart
    )
    self.defaultProfileButtonMiddle1 = profile:getValue(
        "defaultProfileButtonMiddle1",
        self.defaultProfileButtonMiddle1
    )
    self.defaultProfileButtonMiddle2 = profile:getValue(
        "defaultProfileButtonMiddle2",
        self.defaultProfileButtonMiddle2
    )
end

function ADSSegmentedOptionElement:copyAttributes(source)
    ADSSegmentedOptionElement:superClass().copyAttributes(self, source)

    self.optionCount = source.optionCount
    self.defaultProfileSliderThreePart = source.defaultProfileSliderThreePart
    self.defaultProfileButtonMiddle1 = source.defaultProfileButtonMiddle1
    self.defaultProfileButtonMiddle2 = source.defaultProfileButtonMiddle2
end

function ADSSegmentedOptionElement:addDefaultElements()
    ADSSegmentedOptionElement:superClass().addDefaultElements(self)

    if not self.autoAddDefaultElements then
        return
    end

    if self:getDescendantByName("slider") == nil and self.defaultProfileSliderThreePart ~= nil then
        local slider = ThreePartBitmapElement.new(self)
        slider.name = "slider"
        self:addElement(slider)
        slider:applyProfile(self.defaultProfileSliderThreePart)
    end

    if self:getDescendantByName("middle1") == nil and self.defaultProfileButtonMiddle1 ~= nil then
        local button = ButtonElement.new(self)
        button.name = "middle1"
        self:addElement(button)
        button:applyProfile(self.defaultProfileButtonMiddle1)
    end

    if self:getDescendantByName("middle2") == nil and self.defaultProfileButtonMiddle2 ~= nil then
        local button = ButtonElement.new(self)
        button.name = "middle2"
        self:addElement(button)
        button:applyProfile(self.defaultProfileButtonMiddle2)
    end
end

local function setupMiddleButton(self, element, callbackName, visible)
    element.target = self
    element:setHandleFocus(false)
    element:setCallback("onClickCallback", callbackName)
    element:setDisabled(self.disabled)
    element:setVisible(visible and not self.hideLeftRightButtons)
end

function ADSSegmentedOptionElement:setElementsByName()
    ADSSegmentedOptionElement:superClass().setElementsByName(self)

    for _, element in pairs(self.elements) do
        if element.name == "slider" then
            self.sliderElement = element
            element.target = self
            element:updateAbsolutePosition()
        elseif element.name == "middle1" then
            self.middle1ButtonElement = element
            setupMiddleButton(self, element, "onMiddle1ButtonClicked", true)
        elseif element.name == "middle2" then
            self.middle2ButtonElement = element
            setupMiddleButton(self, element, "onMiddle2ButtonClicked", self.optionCount == 4)
        end
    end

    if self.leftButtonElement == nil or self.rightButtonElement == nil
        or self.middle1ButtonElement == nil or self.sliderElement == nil then
        Logging.warning("ADSSegmentedOptionElement: incomplete default elements for profile '%s'", tostring(self.profile))
        return
    end

    self.leftButtonElement.getIsSelected = function()
        return self.state == 1
    end
    self.leftButtonElement.getIsScrollingAllowed = function()
        return self:getIsFocused() or self:getIsHighlighted()
    end

    self.middle1ButtonElement.getIsSelected = function()
        return self.state == 2
    end
    self.middle1ButtonElement.getIsScrollingAllowed = function()
        return self:getIsFocused() or self:getIsHighlighted()
    end

    if self.middle2ButtonElement ~= nil then
        self.middle2ButtonElement.getIsSelected = function()
            return self.optionCount == 4 and self.state == 3
        end
        self.middle2ButtonElement.getIsScrollingAllowed = function()
            return self:getIsFocused() or self:getIsHighlighted()
        end
    end

    self.rightButtonElement.getIsSelected = function()
        return self.state == self.optionCount
    end
    self.rightButtonElement.getIsScrollingAllowed = function()
        return self:getIsFocused() or self:getIsHighlighted()
    end

    self:updateSelection()
end

function ADSSegmentedOptionElement:onGuiSetupFinished()
    ADSSegmentedOptionElement:superClass().onGuiSetupFinished(self)

    if self.textElement ~= nil then
        self.textElement:setVisible(false)
    end
    self:disableButtonSounds()
    if self.middle1ButtonElement ~= nil then
        self.middle1ButtonElement.soundDisabled = true
    end
    if self.middle2ButtonElement ~= nil then
        self.middle2ButtonElement.soundDisabled = true
    end
end

function ADSSegmentedOptionElement:setTexts(texts)
    if texts == nil or #texts ~= self.optionCount then
        Logging.warning(
            "ADSSegmentedOptionElement: expected %d texts, got %d",
            self.optionCount,
            texts ~= nil and #texts or 0
        )
        return
    end

    ADSSegmentedOptionElement:superClass().setTexts(self, texts)

    self.leftButtonElement:setText(texts[1])
    self.middle1ButtonElement:setText(texts[2])
    if self.optionCount == 4 and self.middle2ButtonElement ~= nil then
        self.middle2ButtonElement:setText(texts[3])
    end
    self.rightButtonElement:setText(texts[self.optionCount])
end

function ADSSegmentedOptionElement:setState(state, forceEvent)
    state = math.clamp(tonumber(state) or 1, 1, self.optionCount)
    ADSSegmentedOptionElement:superClass().setState(self, state, forceEvent)
    self:updateSelection()
end

function ADSSegmentedOptionElement:selectState(state, isLeft)
    self:setSoundSuppressed(true)
    FocusManager:setFocus(self)
    self:setSoundSuppressed(false)

    if not self:getCanChangeState() or state == self.state then
        return
    end

    self:playSample(GuiSoundPlayer.SOUND_SAMPLES.CLICK)
    self:setState(state)
    self:raiseClickCallback(isLeft == true)
end

function ADSSegmentedOptionElement:onLeftButtonClicked()
    self:selectState(1, true)
end

function ADSSegmentedOptionElement:onMiddle1ButtonClicked()
    self:selectState(2, false)
end

function ADSSegmentedOptionElement:onMiddle2ButtonClicked()
    if self.optionCount == 4 then
        self:selectState(3, false)
    end
end

function ADSSegmentedOptionElement:onRightButtonClicked()
    self:selectState(self.optionCount, false)
end

function ADSSegmentedOptionElement:inputLeft()
    if self:getIsFocused() then
        self:selectState(math.max(self.state - 1, 1), true)
        return true
    end
    return ADSSegmentedOptionElement:superClass().inputLeft(self)
end

function ADSSegmentedOptionElement:inputRight()
    if self:getIsFocused() then
        self:selectState(math.min(self.state + 1, self.optionCount), false)
        return true
    end
    return ADSSegmentedOptionElement:superClass().inputRight(self)
end

function ADSSegmentedOptionElement:updateSelection()
    if self.leftButtonElement ~= nil then
        self.leftButtonElement:setSelected(self.state == 1)
    end
    if self.middle1ButtonElement ~= nil then
        self.middle1ButtonElement:setSelected(self.state == 2)
    end
    if self.middle2ButtonElement ~= nil then
        self.middle2ButtonElement:setSelected(self.optionCount == 4 and self.state == 3)
    end
    if self.rightButtonElement ~= nil then
        self.rightButtonElement:setSelected(self.state == self.optionCount)
    end

    if self.sliderElement ~= nil then
        local range = math.max(self.absSize[1] - self.sliderElement.absSize[1], 0)
        local step = range / math.max(self.optionCount - 1, 1)
        self.sliderElement:setPosition(step * (self.state - 1))
    end
end
