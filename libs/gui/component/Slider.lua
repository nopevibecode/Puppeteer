PTGuiSlider = PTGuiComponent:Extend("slider")
local _G = getfenv(0)
PTGuiSlider:Import(true, "Enable", "Disable", "SetMinMaxValues", "SetOrientation", "SetValue", "SetValueStep")
PTGuiSlider:Import(false, "GetMinMaxValues", "GetOrientation", "GetValue", "GetValueStep")

function PTGuiSlider:New()
    local obj = setmetatable({}, self)
    local frame = CreateFrame("Slider", self:GenerateName(), nil, "OptionsSliderTemplate")
    obj:SetHandle(frame)

    -- Flat look
    frame:SetBackdrop(nil)
    local track = frame:CreateTexture(nil, "BACKGROUND")
    track:SetHeight(4)
    track:SetPoint("LEFT", frame, "LEFT", 2, 0)
    track:SetPoint("RIGHT", frame, "RIGHT", -2, 0)
    track:SetTexture(0.2, 0.22, 0.27, 1)
    local thumb = _G[frame:GetName().."Thumb"]
    if thumb then
        thumb:SetTexture(0.88, 0.64, 0.24, 1)
        thumb:SetWidth(8)
        thumb:SetHeight(14)
    end
    for _, part in ipairs({"Text", "Low", "High"}) do
        local fontString = _G[frame:GetName()..part]
        fontString:SetFont("Fonts\\ARIALN.TTF", 11, "")
        fontString:SetTextColor(0.62, 0.64, 0.68)
    end
    return obj
end

function PTGuiSlider:OnAcquire()
    self.super.OnAcquire(self)
    self:SetMinMaxValues(1, 10)
    self:SetValueStep(1)
    self:SetValue(1)
end

function PTGuiSlider:OnDispose()
    self.super.OnDispose(self)
    self:SetText("")
    self:SetLowText("Low")
    self:SetHighText("High")
    self:SetFontSize(10)
    self:SetOrientation("HORIZONTAL")
end

function PTGuiSlider:SetText(text)
    _G[self:GetName().."Text"]:SetText(text)
end

function PTGuiSlider:SetLowText(text)
    _G[self:GetName().."Low"]:SetText(text)
end

function PTGuiSlider:SetHighText(text)
    _G[self:GetName().."High"]:SetText(text)
end

function PTGuiSlider:SetNumberedText()
    local min, max = self:GetMinMaxValues()
    self:SetLowText(min)
    self:SetHighText(max)
end

function PTGuiSlider:SetFontSize(fontSize)
    local font, _, flags = _G[self:GetName().."Text"]:GetFont()
    _G[self:GetName().."Text"]:SetFont(font, fontSize, flags)
    local font, _, flags = _G[self:GetName().."Low"]:GetFont()
    _G[self:GetName().."Low"]:SetFont(font, fontSize, flags)
    local font, _, flags = _G[self:GetName().."High"]:GetFont()
    _G[self:GetName().."High"]:SetFont(font, fontSize, flags)
end

PTGuiLib.RegisterComponent(PTGuiSlider)