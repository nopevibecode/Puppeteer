PTGuiCheckbox = PTGuiComponent:Extend("checkbox")
PTGuiCheckbox:Import(true, "SetChecked", "Enable", "Disable")
PTGuiCheckbox:Import(false, "GetChecked")

-- Texture coords that makes the checkbox larger and more centered
local minX, maxX, minY, maxY = 2 / 32, 29 / 32, 2 / 32, 28 / 32

function PTGuiCheckbox:New()
    local obj = setmetatable({}, self)
    local frame = CreateFrame("CheckButton", self:GenerateName(), nil, "UICheckButtonTemplate")
    obj:SetHandle(frame)
    frame:GetNormalTexture():SetTexCoord(minX, maxX, minY, maxY)
    frame:GetHighlightTexture():SetTexCoord(minX, maxX, minY, maxY)
    frame:GetPushedTexture():SetTexCoord(minX, maxX, minY, maxY)
    frame:GetCheckedTexture():SetTexCoord(minX, maxX, minY, maxY)
    frame:GetDisabledCheckedTexture():SetTexCoord(minX, maxX, minY, maxY)

    -- Flat look
    frame:SetBackdrop({edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
    frame:SetBackdropBorderColor(0.3, 0.33, 0.4, 1)
    local function flat(texture, r, g, b, a, inset)
        texture:SetTexture(r, g, b, a)
        texture:SetTexCoord(0, 1, 0, 1)
        texture:ClearAllPoints()
        texture:SetPoint("TOPLEFT", frame, "TOPLEFT", inset, -inset)
        texture:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -inset, inset)
    end
    flat(frame:GetNormalTexture(), 0.14, 0.155, 0.19, 1, 1)
    flat(frame:GetPushedTexture(), 0.11, 0.12, 0.15, 1, 1)
    flat(frame:GetHighlightTexture(), 1, 1, 1, 0.08, 1)
    flat(frame:GetCheckedTexture(), 0.88, 0.64, 0.24, 1, 4)
    flat(frame:GetDisabledCheckedTexture(), 0.45, 0.46, 0.5, 1, 4)
    return obj
end

function PTGuiCheckbox:OnDispose()
    self.super.OnDispose(self)

    self:SetChecked(false)
end

function PTGuiCheckbox:SetScript(scriptName, script, noSelf)
    if scriptName ~= "OnClick" then
        return self.super.SetScript(self, scriptName, script, noSelf)
    end
    self:GetHandle():SetScript(scriptName, function()
        if self:GetChecked() then
            PlaySound("igMainMenuOptionCheckBoxOn")
        else
            PlaySound("igMainMenuOptionCheckBoxOff")
        end
        if script then
            script(self)
        end
    end)
    return self
end

PTGuiLib.RegisterComponent(PTGuiCheckbox)