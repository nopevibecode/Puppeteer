PTSettingsGui = {}
PTUtil.SetEnvironment(PTSettingsGui, PuppeteerSettings)
local util = PTUtil
local colorize = util.Colorize
local compost = AceLibrary("Compost-2.0")
local GetOption = PuppeteerSettings.GetOption
local SetOption = PuppeteerSettings.SetOption

-- Settings window: a flat dark frame with a sidebar of sections. It keeps the tab API (CreateTab, GetTab,
-- GetTabContainer, GetSelectedTab, SetSelectedTab) so the section builders and the rest of the addon work unchanged.
local THEME = {
    window = {0.071, 0.078, 0.098, 1},
    sidebar = {0.09, 0.102, 0.125, 1},
    line = {0.15, 0.165, 0.2, 1},
    hover = {0.13, 0.145, 0.18, 1},
    selected = {0.15, 0.165, 0.2, 1},
    text = {0.9, 0.9, 0.92},
    muted = {0.62, 0.64, 0.68},
    accent = {0.88, 0.64, 0.24, 1}
}
local SIDEBAR_FONT = "Fonts\\ARIALN.TTF"

PTGuiSidebarFrame = PTGuiTabComponent:Extend("sidebar_frame")
PTGuiSidebarFrame.SidebarWidth = 150
PTGuiSidebarFrame.HeaderHeight = 40

function PTGuiSidebarFrame:New()
    local obj = PTGuiTabComponent.New(self)
    local frame = obj:GetHandle()
    obj.selectedIndex = 0
    frame:SetToplevel(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:SetScript("OnMouseDown", function()
        if arg1 == "LeftButton" then
            frame:StartMoving()
        end
    end)
    frame:SetScript("OnMouseUp", function()
        if arg1 == "LeftButton" then
            frame:StopMovingOrSizing()
        end
    end)
    frame:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
    frame:SetBackdropColor(unpack(THEME.window))
    frame:SetBackdropBorderColor(unpack(THEME.line))

    local sidebar = CreateFrame("Frame", nil, frame)
    sidebar:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
    sidebar:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 1, 1)
    sidebar:SetWidth(self.SidebarWidth)
    local sidebarBg = sidebar:CreateTexture(nil, "BACKGROUND")
    sidebarBg:SetAllPoints(sidebar)
    sidebarBg:SetTexture(unpack(THEME.sidebar))
    local sidebarLine = sidebar:CreateTexture(nil, "BORDER")
    sidebarLine:SetWidth(1)
    sidebarLine:SetPoint("TOPRIGHT", sidebar, "TOPRIGHT", 0, 0)
    sidebarLine:SetPoint("BOTTOMRIGHT", sidebar, "BOTTOMRIGHT", 0, 0)
    sidebarLine:SetTexture(unpack(THEME.line))
    obj.sidebar = sidebar

    local logo = sidebar:CreateTexture(nil, "ARTWORK")
    logo:SetWidth(20)
    logo:SetHeight(20)
    logo:SetPoint("TOPLEFT", sidebar, "TOPLEFT", 14, -12)
    logo:SetTexture(unpack(THEME.accent))
    local logoText = sidebar:CreateFontString(nil, "OVERLAY")
    logoText:SetFont(SIDEBAR_FONT, 13, "")
    logoText:SetPoint("CENTER", logo, "CENTER", 0, 0)
    logoText:SetTextColor(0.1, 0.08, 0.02)
    logoText:SetText("P")
    local brand = sidebar:CreateFontString(nil, "OVERLAY")
    brand:SetFont(SIDEBAR_FONT, 15, "")
    brand:SetPoint("LEFT", logo, "RIGHT", 8, 0)
    brand:SetTextColor(unpack(THEME.text))
    brand:SetText("Puppeteer")
    local version = sidebar:CreateFontString(nil, "OVERLAY")
    version:SetFont(SIDEBAR_FONT, 11, "")
    version:SetPoint("BOTTOMLEFT", sidebar, "BOTTOMLEFT", 14, 10)
    version:SetTextColor(unpack(THEME.muted))
    obj.versionText = version

    local headerTitle = frame:CreateFontString(nil, "OVERLAY")
    headerTitle:SetFont(SIDEBAR_FONT, 16, "")
    headerTitle:SetPoint("TOPLEFT", frame, "TOPLEFT", self.SidebarWidth + 18, -12)
    headerTitle:SetTextColor(unpack(THEME.text))
    obj.headerTitle = headerTitle
    local headerLine = frame:CreateTexture(nil, "BORDER")
    headerLine:SetHeight(1)
    headerLine:SetPoint("TOPLEFT", frame, "TOPLEFT", self.SidebarWidth + 1, -self.HeaderHeight)
    headerLine:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -self.HeaderHeight)
    headerLine:SetTexture(unpack(THEME.line))

    local close = CreateFrame("Button", nil, frame)
    close:SetWidth(26)
    close:SetHeight(26)
    close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -8, -7)
    close:SetBackdrop({edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
    close:SetBackdropBorderColor(unpack(THEME.line))
    local closeText = close:CreateFontString(nil, "OVERLAY")
    closeText:SetFont(SIDEBAR_FONT, 14, "")
    closeText:SetPoint("CENTER", close, "CENTER", 0, 1)
    closeText:SetTextColor(unpack(THEME.muted))
    closeText:SetText("x")
    close:SetScript("OnEnter", function() closeText:SetTextColor(unpack(THEME.text)) end)
    close:SetScript("OnLeave", function() closeText:SetTextColor(unpack(THEME.muted)) end)
    close:SetScript("OnClick", function() frame:Hide() end)
    return obj
end

function PTGuiSidebarFrame:AnchorPage(page)
    local handle = self:GetHandle()
    page:SetPoint("TOPLEFT", handle, "TOPLEFT", self.SidebarWidth + 1, -self.HeaderHeight - 1)
    page:SetPoint("BOTTOMRIGHT", handle, "BOTTOMRIGHT", -1, 1)
end

function PTGuiSidebarFrame:CreateTab(name, useScrollFrame)
    local index = self:GetTabCount() + 1
    local handle = self:GetHandle()
    local container
    local scrollFrame
    if not useScrollFrame then
        container = PTGuiContainer:New("$parentPage"..index, handle)
        self:AnchorPage(container)
        container:Hide()
    else
        scrollFrame = PTGuiLib.Get("scroll_frame", handle)
        self:AnchorPage(scrollFrame)
        scrollFrame:Hide()
        container = scrollFrame:GetComponent("content")
    end
    self:AddComponent("Page"..index, container)
    self:SetPrimary()

    local button = CreateFrame("Button", nil, self.sidebar)
    button:SetHeight(26)
    button:SetPoint("TOPLEFT", self.sidebar, "TOPLEFT", 8, -44 - (index - 1) * 28)
    button:SetPoint("RIGHT", self.sidebar, "RIGHT", -8, 0)
    local background = button:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints(button)
    background:Hide()
    local mark = button:CreateTexture(nil, "ARTWORK")
    mark:SetWidth(2)
    mark:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)
    mark:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 0, 0)
    mark:SetTexture(unpack(THEME.accent))
    mark:Hide()
    local text = button:CreateFontString(nil, "OVERLAY")
    text:SetFont(SIDEBAR_FONT, 13, "")
    text:SetPoint("LEFT", button, "LEFT", 12, 0)
    text:SetTextColor(unpack(THEME.muted))
    text:SetText(name)

    local tabInfo = {tab = button, container = container, scrollFrame = scrollFrame, root = scrollFrame or container,
        name = name, background = background, mark = mark, text = text}
    button:SetScript("OnEnter", function()
        if self.selectedIndex ~= index then
            background:SetTexture(unpack(THEME.hover))
            background:Show()
        end
    end)
    button:SetScript("OnLeave", function()
        if self.selectedIndex ~= index then
            background:Hide()
        end
    end)
    button:SetScript("OnClick", function()
        if self.selectedIndex ~= index then
            self:SetSelectedTab(index)
            PlaySound("igMainMenuOptionCheckBoxOn")
        end
    end)
    table.insert(self.Tabs, tabInfo)
    if index == 1 then
        self:SetSelectedTab(1)
    end
    return container, scrollFrame
end

function PTGuiSidebarFrame:SetSelectedTab(index)
    self.selectedIndex = index
    for i, tab in ipairs(self.Tabs) do
        if i == index then
            tab.root:Show()
            tab.background:SetTexture(unpack(THEME.selected))
            tab.background:Show()
            tab.mark:Show()
            tab.text:SetTextColor(1, 1, 1)
            self.headerTitle:SetText(tab.name)
        else
            tab.root:Hide()
            tab.background:Hide()
            tab.mark:Hide()
            tab.text:SetTextColor(unpack(THEME.muted))
        end
    end
end

function PTGuiSidebarFrame:GetSelectedTab()
    return self:GetTabContainer(self.selectedIndex)
end

function PTGuiSidebarFrame:UpdateTabCount() end
function PTGuiSidebarFrame:PositionTabs() end
function PTGuiSidebarFrame:PlayTabSound() end

-- Allows the frame to be closed with escape
function PTGuiSidebarFrame:SetSpecial()
    table.insert(UISpecialFrames, self:GetName())
    return self
end

PTGuiLib.RegisterComponent(PTGuiSidebarFrame)

TabFrame = PTGuiLib.Get("sidebar_frame"):Hide()

-- Lets the old sub-tab builders (which call panel:CreateTab) fill a sidebar section instead
local function Section(name)
    return {CreateTab = function(_, _, useScrollFrame) return TabFrame:CreateTab(name, useScrollFrame) end}
end

function Init()
    TabFrame:SetPoint("CENTER")
        :SetSize(700, 540)
        :SetSpecial()
    TabFrame.versionText:SetText("v"..(Puppeteer.VERSION or ""))
    
    local origHide = TabFrame:GetHandle().Hide
    TabFrame:GetHandle().Hide = function(self)
        origHide(self)
        if EditedBindings then
            if Puppeteer.GetNumLoadoutChanges(Puppeteer.GetBindings(), EditedBindings) > 0 then
                Puppeteer.Info("You have unsaved changes to your bindings")
            end
        end
    end

    if PTOptions.Debug2 then
        TabFrame:Show()
    end

    CreateTab_Options_Other(Section("General"))
    CreateTab_Customize()
    CreateTab_Bindings()
    CreateTab_Options_Casting(Section("Casting"))
    CreateTab_EnemyPvP()
    CreateTab_Options_SpellsTooltip(Section("Spell Tooltip"))
    CreateTab_Performance()
    CreateTab_Options_Advanced(Section("Advanced"))
    CreateTab_Options_Mods(Section("Mods"))
    CreateTab_About()
    TabFrame:SetSelectedTab(1)
end

OverlayStack = {}
OverlayBlockInputs = {}
function AddOverlayFrame(overlayFrame)
    table.insert(OverlayStack, overlayFrame)
    local block = PTGuiLib.Get("puppeteer_input_block", TabFrame)
    block:SetScript("OnMouseDown", TabFrame:GetScript("OnMouseDown"), true)
    block:SetScript("OnMouseUp", TabFrame:GetScript("OnMouseUp"), true)
    table.insert(OverlayBlockInputs, block)
    block:SetFrameLevel(overlayFrame:GetFrameLevel() + (table.getn(OverlayStack) * 200) - 100)
    overlayFrame:SetFrameLevel(overlayFrame:GetFrameLevel() + (table.getn(OverlayStack) * 200))
    PTUtil.FixFrameLevels(overlayFrame:GetHandle())
end

function PopOverlayFrame()
    local index = table.getn(OverlayStack)
    table.remove(OverlayStack, index)
    local block = table.remove(OverlayBlockInputs, index)
    block:Dispose()
end

EditedBindings = {}
BindingsContext = {Target = "Friendly", Modifier = "None"}
function CreateTab_Bindings()
    local container = TabFrame:CreateTab("Bindings")

    local selectLoadoutLabel = CreateLabel(container, "Select Loadout")
        :SetPoint("TOPLEFT", container, "TOPLEFT", 30, -40)
    local selectLoadoutDropdown = CreateDropdown(container, 130)
        :SetPoint("LEFT", selectLoadoutLabel, "RIGHT", 5, 0)
        :SetDynamicOptions(function(addOption, level, args)
            for _, name in ipairs(Puppeteer.GetBindingLoadoutNames()) do
                addOption("text", name,
                    "checked", Puppeteer.GetSelectedBindingsLoadoutName() == name,
                    "func", args.func)
            end
        end, {
            func = function(self)
                local loadoutName = self.text
                if Puppeteer.LoadoutEquals(Puppeteer.GetBindings(), EditedBindings) then
                    Puppeteer.SetSelectedBindingsLoadout(loadoutName)
                else
                    local dialog
                    dialog = PTGuiLib.Get("simple_dialog", TabFrame)
                        :SetPoint("CENTER", TabFrame, "CENTER")
                        :SetTitle("Unsaved Changes")
                        :SetText("You have unsaved changes to your bindings. What would you like to do?")
                        :AddButton("Save changes & switch", function()
                            SaveBindings()
                            Puppeteer.SetSelectedBindingsLoadout(loadoutName)
                            PopOverlayFrame()
                            dialog:Dispose()
                        end)
                        :AddButton("Discard changes & switch", function()
                            Puppeteer.SetSelectedBindingsLoadout(loadoutName)
                            PopOverlayFrame()
                            dialog:Dispose()
                        end)
                        :AddButton("Carry changes over", function()
                            local editedBindings = EditedBindings
                            Puppeteer.SetSelectedBindingsLoadout(loadoutName)
                            EditedBindings = editedBindings
                            UpdateBindingsInterface()
                            UpdateUnsavedChanges()
                            PopOverlayFrame()
                            dialog:Dispose()
                        end)
                        :AddButton("Cancel", function()
                            PopOverlayFrame()
                            dialog:Dispose()
                        end)
                    AddOverlayFrame(dialog)
                    PlaySound("igMainMenuOpen")
                end
            end
        })
        :SetTextUpdater(function(self)
            self:SetText(Puppeteer.GetSelectedBindingsLoadoutName())
        end)
    LoadoutsDropdown = selectLoadoutDropdown
    local newLoadout = PTGuiLib.Get("button", container)
        :SetPoint("LEFT", selectLoadoutDropdown, "RIGHT", 5, 0)
        :SetSize(60, 22)
        :SetText("New")
        :OnClick(function(self)
            if util.GetTableSize(Puppeteer.GetBindingLoadouts()) >= 20 then
                Puppeteer.Info("You cannot create any more loadouts!")
                return
            end

            if Puppeteer.LoadoutEquals(Puppeteer.GetBindings(), EditedBindings) then
                PromptNewLoadout()
            else
                local dialog
                dialog = PTGuiLib.Get("simple_dialog", TabFrame)
                    :SetPoint("CENTER", TabFrame, "CENTER")
                    :SetTitle("Unsaved Changes")
                    :SetText("You have unsaved changes to your bindings. What would you like to do?")
                    :AddButton("Save changes", function()
                        SaveBindings()
                        PopOverlayFrame()
                        dialog:Dispose()
                        PromptNewLoadout()
                    end)
                    :AddButton("Discard changes", function()
                        LoadBindings()
                        PopOverlayFrame()
                        dialog:Dispose()
                        PromptNewLoadout()
                    end)
                    :AddButton("Cancel", function()
                        PopOverlayFrame()
                        dialog:Dispose()
                    end)
                AddOverlayFrame(dialog)
                PlaySound("igMainMenuOpen")
            end
        end)
    local deleteLoadout = PTGuiLib.Get("button", container)
        :SetPoint("LEFT", newLoadout, "RIGHT", 5, 0)
        :SetSize(60, 22)
        :SetText("Delete")
        :OnClick(function()
            local loadouts = Puppeteer.GetBindingLoadouts()
            local currentLoadoutName = Puppeteer.GetSelectedBindingsLoadoutName()
            local anotherLoadoutName
            for k, v in pairs(loadouts) do
                if k ~= Puppeteer.GetSelectedBindingsLoadoutName() then
                    anotherLoadoutName = k
                    break
                end
            end
            if not anotherLoadoutName then
                Puppeteer.Info("Cannot delete the only loadout")
                return
            end
            local dialog = PTGuiLib.Get("simple_dialog", TabFrame)
                :SetPoint("CENTER", TabFrame, "CENTER", 0, 40)
            dialog:SetTitle("Confirm Delete")
            dialog:SetText("Are you sure you want to delete binding loadout '"..currentLoadoutName.."'?")
            dialog:AddButton("Yes, delete loadout", function()
                dialog:Dispose()
                PopOverlayFrame()
                Puppeteer.SetSelectedBindingsLoadout(anotherLoadoutName)
                loadouts[currentLoadoutName] = nil
            end)
            dialog:AddButton("No, keep loadout", function()
                dialog:Dispose()
                PopOverlayFrame()
            end)
            dialog:PlayOpenSound()
            AddOverlayFrame(dialog)
        end)

    local bindingsForLabel = CreateLabel(container, "Bindings For")
        :SetPoint("TOPLEFT", container, "TOPLEFT", 40, -95)

    local bindingsForDropdown = CreateDropdown(container, 100)
        :SetPoint("LEFT", bindingsForLabel, "RIGHT", 5, 0)
        :SetDynamicOptions(function(addOption, level, args)
            if not EditedBindings.UseFriendlyForHostile then
                for _, option in ipairs(args.options) do
                    addOption("text", option,
                        "dropdownText", option,
                        "initFunc", args.initFunc,
                        "func", args.func)
                end
            end
        end, {
            options = {"Friendly", "Hostile"},
            initFunc = function(self, gui)
                self.checked = self.text == gui:GetText()
            end,
            func = function(self)
                SetTargetContext(self.text)
                UpdateBindingsInterface()
            end
        })
        :SetTextUpdater(function(self)
            self:SetText(EditedBindings.UseFriendlyForHostile and "All Targets" or BindingsContext.Target)
        end)
    BindingsForDropdown = bindingsForDropdown

    local useSame = CreateLabel(container, "Universal Bindings")
        :SetPoint("LEFT", bindingsForDropdown, "RIGHT", 10, 0)
        :ApplyTooltip("Use the same bindings for both friendly and hostile targets")
    local universalBindingsCheckbox = CreateCheckbox(container, 20, 20)
        :SetPoint("LEFT", useSame, "RIGHT", 5, 0)
        :ApplyTooltip("Use the same bindings for both friendly and hostile targets")
        :OnClick(function(self)
            EditedBindings.UseFriendlyForHostile = self:GetChecked() == 1
            SetTargetContext("Friendly")
            UpdateBindingsInterface()
            UpdateUnsavedChanges()
        end)
    UniversalBindingsCheckbox = universalBindingsCheckbox

    local keyLabel = CreateLabel(container, "Key Modifier")
        :SetPoint("TOPLEFT", container, "TOPLEFT", 95, -125)
    
    local keyDropdown = CreateDropdown(container, 150)
        :SetPoint("LEFT", keyLabel, "RIGHT", 5, 0)
        :SetSimpleOptions(util.GetKeyModifiers(), function(modifier)
            return {
                text = modifier,
                initFunc = function(self, gui)
                    self.checked = self.text == gui:GetText()
                end,
                func = function(self, gui)
                    gui:SetText(self.text)
                    SetModifierContext(self.text)
                    UpdateBindingsInterface()
                end
            }
        end, "None")

    local interface = PTGuiLib.Get("puppeteer_spell_bind_interface", container)
        :SetPoint("TOPLEFT", container, "TOPLEFT", 5, -160)
        :SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", -5, 80)

    SpellBindInterface = interface

    UnsavedChangesText = PTGuiLib.GetText(container, "", 12)
        :SetPoint("TOP", interface, "BOTTOM", 0, -3)
        --:SetTextColor(1, 0.2, 0.2)
    

    DiscardButton = PTGuiLib.Get("button", container)
        :SetPoint("BOTTOMLEFT", container, "BOTTOMLEFT", 10, 35)
        :SetSize(125, 25)
        :SetText("Discard Changes")
        :OnClick(function()
            LoadBindings()
        end)
    SaveAndCloseButton = PTGuiLib.Get("button", container)
        :SetPoint("BOTTOM", container, "BOTTOM", 0, 35)
        :SetSize(125, 25)
        :SetText("Save & Close")
        :OnClick(function()
            SaveBindings()
            TabFrame:Hide()
        end)
    SaveButton = PTGuiLib.Get("button", container)
        :SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", -10, 35)
        :SetSize(125, 25)
        :SetText("Save Changes")
        :OnClick(function()
            SaveBindings()
        end)

    local addButton = PTGuiLib.Get("button", container)
        :SetPoint("BOTTOM", container, "BOTTOM", 0, 5)
        :SetSize(200, 25)
        :SetText("Add or Remove Buttons")
        :ApplyTooltip("Edit what buttons you can bind spells to")
        :OnClick(function()
            local editor = PTGuiLib.Get("puppeteer_button_editor", TabFrame)
                :SetPoint("CENTER", TabFrame, "CENTER")
            AddOverlayFrame(editor)
        end)

    LoadBindings()
end

function PromptNewLoadout()
    local newLoadout = PTGuiLib.Get("puppeteer_new_loadout", TabFrame)
        :SetPoint("CENTER", TabFrame, "CENTER")
    AddOverlayFrame(newLoadout)
    PlaySound("igMainMenuOpen")
end

function SetTargetContext(friendlyOrHostile)
    BindingsContext.Target = friendlyOrHostile
    BindingsForDropdown:UpdateText()
end

function SetModifierContext(modifier)
    BindingsContext.Modifier = modifier

end

function SetBindingsContext(friendlyOrHostile, modifier)
    SetTargetContext(friendlyOrHostile)
    SetModifierContext(modifier)
end

function GetBindingsContext()
    local targetBindings = EditedBindings.Bindings[BindingsContext.Target]
    if not targetBindings then
        targetBindings = {}
        EditedBindings.Bindings[BindingsContext.Target] = targetBindings
    end
    local bindings = EditedBindings.Bindings[BindingsContext.Target][BindingsContext.Modifier]
    if not bindings then
        bindings = {}
        EditedBindings.Bindings[BindingsContext.Target][BindingsContext.Modifier] = bindings
    end
    return bindings
end

function UpdateBindingsInterface()
    local bindings = GetBindingsContext()
    for _, button in ipairs(PTOptions.Buttons) do
        if not bindings[button] then
            bindings[button] = {}
        end
    end
    SpellBindInterface:SetBindings(bindings)
end

function ReloadBindingLines()
    SpellBindInterface:ClearSpellLines()
    for _, button in ipairs(PTOptions.Buttons) do
        SpellBindInterface:AddSpellLine(button, PTOptions.ButtonInfo[button].Name or button)
    end
end

function LoadBindings()
    ReloadBindingLines()
    LoadoutsDropdown:UpdateText()
    EditedBindings = util.CloneTable(Puppeteer.GetBindings(), true)
    UniversalBindingsCheckbox:SetChecked(EditedBindings.UseFriendlyForHostile)
    if EditedBindings.UseFriendlyForHostile then
        SetTargetContext("Friendly")
    end
    BindingsForDropdown:UpdateText()
    UpdateBindingsInterface()
    UpdateUnsavedChanges()
end

function SaveBindings()
    Puppeteer.GetBindingLoadouts()[Puppeteer.GetSelectedBindingsLoadoutName()] = Puppeteer.PruneLoadout(EditedBindings)
    LoadBindings()
end

function UpdateUnsavedChanges()
    local ok, changes = pcall(Puppeteer.GetNumLoadoutChanges, Puppeteer.GetBindings(), EditedBindings)
    if not ok then
        Puppeteer.print(changes)
        changes = "ERROR"
    end
    if changes == 0 then
        UnsavedChangesText:Hide()
        DiscardButton:SetEnabled(false)
        SaveAndCloseButton:SetEnabled(false)
        SaveButton:SetEnabled(false)
    else
        UnsavedChangesText:Show()
        UnsavedChangesText:SetText("You have "..changes.." unsaved change"..(changes ~= 1 and "s" or "").." to your bindings")
        DiscardButton:SetEnabled(true)
        SaveAndCloseButton:SetEnabled(true)
        SaveButton:SetEnabled(true)
    end
end


function CreateTab_Options_Casting(panel)
    local container = panel:CreateTab("Casting")
    local layout = NewLabeledColumnLayout(container, {150, 310}, -20, 10)
    local factory = NewComponentFactory(container, layout)
    container.factory = factory

    factory:dropdown("Cast When (Mouse)", "What mouse button state to start casting spells at", "CastWhen", {"Mouse Up", "Mouse Down"}, function()
        for _, ui in ipairs(Puppeteer.AllUnitFrames) do
            ui:RegisterClicks()
        end
    end)
    factory:dropdown("Cast When (Keys)", "What key state to start casting spells at", "CastWhenKey", {"Key Up", "Key Down"})
    local resSpell = util.ResurrectionSpells[util.GetClass("player")]
    local autoResInfo = not resSpell and "This does nothing for your class" or {"Replaces your bound spells with "..resSpell..
        " when clicking on a dead ally", "All other types of binds, such as Actions, will not be replaced"}
    factory:checkbox("Auto Resurrect", autoResInfo, "AutoResurrect")
    factory:checkbox("PVP Flag Protection", {"Stops you from casting spells on PVP flagged players if you're not flagged",
        "Attempting to cast will prompt you to make an exception",
        "Only stops you from using Spell bindings"}, "PVPFlagProtection")
    factory:checkbox("Target While Casting", {"Target the unit while most bindings run",
        "Note that these binding types override this rule:",
        "Spell - Always targets unless using SuperWoW",
        "Action - Never targets unless specified by action",
        "Item - Always targets",
        "Multi - Never targets"}, "TargetWhileCasting")
    factory:checkbox("Target After Casting", {"Target the unit after most bindings run",
        "Note that these binding types override this rule:",
        "Multi - Never targets"}, "TargetAfterCasting")
end

function CreateTab_Options_SpellsTooltip(panel)
    local container = panel:CreateTab("Spells Tooltip")
    local layout = NewLabeledColumnLayout(container, {150, 310}, -20, 10)
    local factory = NewComponentFactory(container, layout)
    container.factory = factory
    factory:checkbox("Enable Spells Tooltip", {"Show the spells tooltip when hovering over unit frames"}, "SpellsTooltip.Enabled")
    factory:checkbox("Show % Mana Cost", {"Show the percent mana cost in the spells tooltip", 
        "Does nothing for non-mana users"}, "SpellsTooltip.ShowManaPercentCost")
    layout:column(2):levelAt(1)
    factory:checkbox("Show # Mana Cost", {"Show the number mana cost in the spells tooltip", 
        "Does nothing for non-mana users"}, "SpellsTooltip.ShowManaCost")
    layout:column(1)
    factory:slider("Hide Casts Above", "Hide cast count if above this threshold", "SpellsTooltip.HideCastsAbove", 0, 50)
    factory:slider("Critical Casts Level", "Show yellow text at this threshold", "SpellsTooltip.CriticalCastsLevel", 0, 50)
    factory:checkbox("Shortened Keys", "Shortens keys to 1 letter", "SpellsTooltip.AbbreviatedKeys")
    layout:column(2):levelAt(1)
    factory:checkbox("Colored Keys", "Color code the keys as opposed to all being white", "SpellsTooltip.ColoredKeys")
    layout:column(1)
    factory:checkbox("Show Power Bar", "Show a power bar in the spells tooltip", "SpellsTooltip.ShowPowerBar", function()
        if PTOptions.SpellsTooltip.ShowPowerBar then
            Puppeteer.SpellsTooltipPowerBar:Show()
        else
            Puppeteer.SpellsTooltipPowerBar:Hide()
        end
    end)
    factory:dropdown("Show Power As", "What type of information to show for power amounts", "SpellsTooltip.ShowPowerAs", 
        {"Power", "Power/Max Power", "Power %"})
    factory:dropdown("Attach To", "What the tooltip should be attached to", "SpellsTooltip.AttachTo", 
        {"Button", "Frame", "Group", "Screen"})
    layout:offset(0, 10)
    factory:dropdown("Anchor", "Where the tooltip should be anchored", "SpellsTooltip.Anchor", 
        {"Top Left", "Top Right", "Bottom Left", "Bottom Right"})
    factory:checkbox("Show Item Count", {"Show the amount of your bound items", colorize("Warning: This causes lag!", 1, 0.4, 0.4)}, 
        "SpellsTooltip.ShowItemCount")
end

function CreateTab_Options_Other(panel)
    local container = panel:CreateTab("Other")
    local layout = NewLabeledColumnLayout(container, {150, 220, 300}, -20, 10)
    local factory = NewComponentFactory(container, layout)
    container.factory = factory
    factory:checkbox("Always Show Target", "Always show the target frame, regardless of whether you have a target or not",
        "AlwaysShowTargetFrame", function() Puppeteer.CheckTarget() end)
    layout:offset(0, 10)
    factory:label("Show Targets:")
    layout:column(2):levelAt(1)
    factory:checkbox("Friendly", {"Show the Target frame when targeting friendlies", "No effect if Always Show Target is checked"},
        "ShowTargets.Friendly", function() Puppeteer.CheckTarget() end)
    layout:column(3):levelAt(2)
    factory:checkbox("Hostile", {"Show the Target frame when targeting hostiles", "No effect if Always Show Target is checked"},
        "ShowTargets.Hostile", function() Puppeteer.CheckTarget() end)
    layout:column(1)
    factory:label("Hide Party Frames:")
    layout:column(2):levelAt(1)
    factory:checkbox("In Party", {"Hide default party frames while in party", "This may cause issues with other addons"},
        "DisablePartyFrames.InParty", function() Puppeteer.CheckPartyFramesEnabled() end)
    layout:column(3):levelAt(2)
    factory:checkbox("In Raid", {"Hide default party frames while in raid", "This may cause issues with other addons"},
        "DisablePartyFrames.InRaid", function() Puppeteer.CheckPartyFramesEnabled() end)
    layout:column(1)
    factory:checkbox("Hide While Solo", "If enabled, all Puppeteer frames will be hidden when not in a party or raid", 
        "HideWhileSolo", function() Puppeteer.CheckGroup() end)
    local dragAllCheckbox = factory:checkbox("Drag All Frames", {"If enabled, all frames will be moved when dragging", 
        "Use the inverse key to move a single frame; Opposite effect if disabled"}, "FrameDrag.MoveAll")
    layout:ignoreNext()
    local inverseDropdown = factory:dropdown("Inverse Key", {"This key will be used to do the opposite of the default drag operation"}, 
        "FrameDrag.AltMoveKey", {"Shift", "Control", "Alt"})
    inverseDropdown:SetWidth(80)
    inverseDropdown:SetPoint("LEFT", dragAllCheckbox, "RIGHT", 90, 0)
    factory:checkbox("Show Heal Predictions", {"See predictions on incoming healing", "Improved predictions if using SuperWoW"},
        "UseHealPredictions", function() Puppeteer.UpdateAllIncomingHealing() end)

    factory:checkbox("Out of Range Arrow", {"See an arrow when hovering over an out of range player"}, 
        "OutOfRangeArrow", function() Puppeteer.SetOutOfRangeArrowEnabled(PTOptions.OutOfRangeArrow) end)

    factory:checkbox("(TWoW) LFT Auto Role", {"Automatically assign roles when joining LFT groups", 
            "This functionality was tested for 1.18.0 and may break in future updates"}, "LFTAutoRole",
            function() Puppeteer.SetLFTAutoRoleEnabled(PTOptions.LFTAutoRole) end)

end

function CreateTab_EnemyPvP()
    local container = TabFrame:CreateTab("Enemy & PvP")
    local layout = NewLabeledColumnLayout(container, {190, 260, 340}, -20, 10)
    local factory = NewComponentFactory(container, layout)
    container.factory = factory

    factory:checkbox("Enemy Frames", {"Show a frame group with enemies", "Requires SuperWoW and UnitXP SP3",
        "Enabled Per-Character"}, "Experiments.Enemy",
        function()
            Puppeteer.SetEnemyTrackingEnabled(PuppeteerSettings.IsExperimentEnabled("Enemy"))
            Puppeteer.CheckGroup()
        end)
    factory:checkbox("PvP Tracking", {"List hostile players within 60 yards, in or out of combat, instead of "..
        "in-combat enemies", "Pets and NPCs are not listed", "Enabled Per-Character"}, "Experiments.EnemyPvP",
        function()
            Puppeteer.SetEnemyTrackingEnabled(false)
            Puppeteer.SetEnemyTrackingEnabled(PuppeteerSettings.IsExperimentEnabled("Enemy"))
        end)
    factory:checkbox("Always Show", {"Keep the Enemy frame group visible even when empty, ignoring Hide While Solo",
        "Enabled Per-Character"}, "Experiments.EnemyAlwaysShow", function() Puppeteer.CheckGroup() end)

    -- Range windows for styles that sort units by Distance (saved per character)
    local rangeTooltip = {"Limits in yards splitting units sorted by Distance into windows, "..
        "e.g. 8, 25, 45 gives 0-8, 8-25, 25-45 and 45+", "Up to 5 limits, 60 yds max. Press Enter to apply", 
        "Saved per character"}
    local rangeLabel, rangeSlot = factory:label("Range Windows", rangeTooltip)
    rangeLabel:ApplyTooltip(rangeTooltip)
    local rangeEditBox = PTGuiLib.Get("editbox", container)
        :SetSize(110, 20)
        :SetPoint("LEFT", rangeSlot, "LEFT", 0, 0)
    rangeEditBox:ApplyTooltip(rangeTooltip)
    local function applyRangeWindows()
        local limits = PTUnitFrameGroup.ParseDistanceLimits(rangeEditBox:GetText())
        PTOptions.DistanceSortWindows = table.concat(limits, ", ")
        rangeEditBox:SetText(PTOptions.DistanceSortWindows)
        rangeEditBox:ClearFocus()
        Puppeteer.UpdateUnitFrameGroups()
    end
    rangeEditBox:SetText(PTOptions.DistanceSortWindows or "25, 45")
    rangeEditBox:SetScript("OnEnterPressed", applyRangeWindows)
    rangeEditBox:SetScript("OnEscapePressed", function(self)
        self:SetText(PTOptions.DistanceSortWindows or "25, 45")
        self:ClearFocus()
    end)
    factory:dropdown("Range Layout", {"Separate: each range window gets its own column (or row)", 
        "Single: one column, closest window first"}, "DistanceSortLayout", {"Separate", "Single"},
        function() Puppeteer.UpdateUnitFrameGroups() end)
    factory:checkbox("Hide Info In Last Window", {"Hide the cast bar and target of units past the last range window"},
        "HideInfoInLastWindow")

    -- SuperWoW's nameplate range: enemy players are mostly found through their nameplates
    local nameplateOk, nameplateRange = pcall(GetCVar, "NameplateRange")
    if nameplateOk and nameplateRange then
        local nameplateTooltip = {"How far away nameplates are shown (SuperWoW setting, 10 to 80 yards)",
            "Enemy players are mostly found through their nameplates, so 60 matches the tracking range",
            "Saved by the game for all characters"}
        local slider = CreateLabeledSlider(container, "Nameplate Range", nameplateTooltip)
        slider:SetMinMaxValues(10, 80)
        slider:SetValue(tonumber(nameplateRange) or 40)
        slider:GetSlider():SetNumberedText()
        local script = slider:GetSlider():GetScript("OnValueChanged")
        slider:GetSlider():SetScript("OnValueChanged", function(self)
            script()
            SetCVar("NameplateRange", math.floor(self:GetValue() + 0.5))
        end)
        factory:doLayout(slider)
    end

    local note = CreateLabel(container, "Cast bar, target, buffs and debuffs on enemy frames are in Frames, "..
            "with the Enemy group selected.")
        :SetWidth(360)
        :SetPoint("BOTTOM", container, "BOTTOM", 0, 20)
end

function CreateTab_Options_Advanced(panel)
    local container = panel:CreateTab("Advanced")
    local layout = NewLabeledColumnLayout(container, {150, 220, 300}, 0, 10)
    local factory = NewComponentFactory(container, layout)
    container.factory = factory

    local TEXT_WIDTH = 370

    local experimentsLabel = CreateLabel(container, "Experiments")
        :SetPoint("TOP", container, "TOP", 0, -20)
        :SetFontSize(14)
    local experimentsInfo = CreateLabel(container, "Features which are not complete and/or need more testing. Use at your own risk.")
        :SetWidth(TEXT_WIDTH)
        :SetPoint("TOP", experimentsLabel, "BOTTOM", 0, -5)
    layout:offset(0, -70)
    factory:checkbox("(TWoW)\nAuto Role", {"If enabled, the Role Action menu shows auto role detection options", "Enabled Account-Wide"}, 
        "Global.Experiments.AutoRole",
        Puppeteer.InitRoleDropdown)
    factory:checkbox("(SuperWoW)\nCast Icons", {"If enabled, you will see incoming casts over unit frames", 
            "This feature is highly subject to changes", "Requires SuperWoW!", "Enabled Per-Character"},
        "Experiments.CastIcons",
        function()
            if PTHealPredict then
                PTHealPredict.RemoveAllCastIcons()
            end
        end)
    local scriptsLabel = CreateLabel(container, "Load & Postload Scripts")
        :SetPoint("TOP", container, "TOP", 0, -160)
        :SetFontSize(14)

    local loadScriptInfo = CreateLabel(container, "The Load Script runs after profiles are initialized, but before UIs are created, "..
            "making it good for editing profile attributes. GetProfile and CreateProfile are defined locals.")
        :SetWidth(TEXT_WIDTH)
        :SetPoint("TOP", scriptsLabel, "BOTTOM", 0, -10)
    local loadScriptButton = PTGuiLib.Get("button", container)
        :SetPoint("TOP", loadScriptInfo, "BOTTOM", 0, -5)
        :SetSize(150, 20)
        :SetText("Edit Load Script")
        :OnClick(function()
            local editor
            editor = PTGuiLib.Get("puppeteer_load_script_editor", TabFrame)
                :SetPoint("CENTER", TabFrame, "CENTER")
                :SetTitle("Edit Load Script")
            editor:GetEditbox():SetText(PTOptions.Scripts.OnLoad or "")
            editor:SetCallback(function(save, data)
                if save then
                    PTOptions.Scripts.OnLoad = data
                end
                editor:Dispose()
                PopOverlayFrame()
            end)
            editor:GetEditbox():SetFocus()
            AddOverlayFrame(editor)
        end)
    local postLoadScriptInfo = CreateLabel(container, "The Postload Script runs after everything is initialized. "..
        "GetProfile and CreateProfile are defined locals.")
        :SetWidth(TEXT_WIDTH)
        :SetPoint("TOP", loadScriptButton, "BOTTOM", 0, -10)
    local postLoadScriptButton = PTGuiLib.Get("button", container)
        :SetPoint("TOP", postLoadScriptInfo, "BOTTOM", 0, -5)
        :SetSize(150, 20)
        :SetText("Edit Postload Script")
        :OnClick(function()
            local editor
            editor = PTGuiLib.Get("puppeteer_load_script_editor", TabFrame)
                :SetPoint("CENTER", TabFrame, "CENTER")
                :SetTitle("Edit Postload Script")
            editor:GetEditbox():SetText(PTOptions.Scripts.OnPostLoad or "")
            editor:SetCallback(function(save, data)
                if save then
                    PTOptions.Scripts.OnPostLoad = data
                end
                editor:Dispose()
                PopOverlayFrame()
            end)
            editor:GetEditbox():SetFocus()
            AddOverlayFrame(editor)
        end)
    local reloadInfo = CreateLabel(container, "A reload or relog is required for any script changes to take effect.")
        :SetWidth(TEXT_WIDTH)
        :SetPoint("TOP", postLoadScriptButton, "BOTTOM", 0, -20)
    local reloadButton = PTGuiLib.Get("button", container)
        :SetPoint("TOP", reloadInfo, "BOTTOM", 0, -5)
        :SetSize(120, 20)
        :SetText("Reload UI")
        :OnClick(function()
            ReloadUI()
        end)
end

function CreateTab_Options_Mods(panel)
    local container, scrollFrame = panel:CreateTab("Mods", true)
    local layout = NewLabeledColumnLayout(container, {150, 310}, -20, 10)
    local factory = NewComponentFactory(container, layout)
    container.factory = factory

    local TEXT_WIDTH = 370

    local generalInfo = CreateLabel(container, "Some client mods enhance your experience with Puppeteer by enabling additional functionality.")
        :SetWidth(TEXT_WIDTH)
        :SetPoint("TOP", container, "TOP", 0, -10)

    local modColors = {
        ["SuperWoW"] = {1, 0.4, 0.4},
        ["UnitXP SP3"] = {0.4, 0.4, 1},
        ["Nampower"] = {0.4, 1, 0.4},
        ["VanillaUtils"] = {1, 1, 1}
    }
    local detectedTexts = {
        ["Detected"] = colorize("Mod Detected", 0.2, 1, 0.2).." - %s",
        ["Not Detected"] = colorize("Mod Not Detected", 1, 0.2, 0.2),
        ["Outdated"] = colorize("Mod Detected (Out of Date)", 1, 1, 0).." - %s"
    }
    local detectedLabelTexts = {}
    for _, mod in ipairs({"SuperWoW", "UnitXP SP3", "Nampower"}) do
        detectedLabelTexts[mod] = string.format(detectedTexts[util.GetModVersionState(mod)], util.GetModVersionText(mod))
    end
    local superWowLabel = CreateLabel(container, colorize("SuperWoW", modColors["SuperWoW"]))
        :SetPoint("TOP", generalInfo, "BOTTOM", 0, -20)
        :SetFontSize(14)
    local superWowDetectedLabel = CreateLabel(container, detectedLabelTexts["SuperWoW"])
        :SetPoint("TOP", superWowLabel, "BOTTOM", 0, -5)
        :SetFontSize(10)
        :SetFontFlags("OUTLINE")
    
    local superWowInfo = CreateLabel(container, "SuperWoW provides the following enhancements:\n\n"..
        "• Enables tracking of many class buff and debuff timers\n"..
        "• Enhances spell casting by directly casting on targets rather than split-second target switching tricks\n"..
        "• Allows you to see accurate distance to other friendly players and NPCs\n"..
        "• Mousing over unit frames properly sets your mouseover target\n"..
        "• Shows incoming healing from players that do not have HealComm and predicts more accurate numbers\n"..
        "• Add players/mobs to a separate Focus frame (By using the Focus action bind)")
        :SetJustifyH("LEFT")
        :SetWidth(TEXT_WIDTH)
        :SetPoint("TOP", superWowDetectedLabel, "BOTTOM", 0, -10)
    local superWowLink = CreateLinkEditbox(container, "https://github.com/balakethelock/SuperWoW")
        :SetPoint("TOP", superWowInfo, "BOTTOM", 0, -5)
        :SetSize(300, 20)
    local superWowLinkLabel = CreateLabel(container, "Link:")
        :SetPoint("RIGHT", superWowLink, "LEFT", -5, 0)

    layout:ignoreNext()
    local setMouseoverCheckbox = factory:checkbox("Set Mouseover", {"Requires SuperWoW Mod To Work", 
        "If enabled, hovering over frames will set your mouseover target"}, "SetMouseover")
        :SetPoint("TOP", superWowLink, "BOTTOM", 0, -10)
    if not util.IsSuperWowPresent() then
        setMouseoverCheckbox:Disable()
    end

    -- UnitXP SP3

    local unitXPLabel = CreateLabel(container, colorize("UnitXP SP3", modColors["UnitXP SP3"]))
        :SetPoint("TOP", setMouseoverCheckbox, "BOTTOM", 0, -20)
        :SetFontSize(14)
    local unitXPDetectedLabel = CreateLabel(container, detectedLabelTexts["UnitXP SP3"])
        :SetPoint("TOP", unitXPLabel, "BOTTOM", 0, -5)
        :SetFontSize(10)
        :SetFontFlags("OUTLINE")
    
    local unitXPInfo = CreateLabel(container, "UnitXP SP3 provides the following enhancements:\n\n"..
        "• Displays when units are out of line-of-sight\n"..
        "• Allows you to see more accurate distance than SuperWoW and also see distance to enemies")
        :SetJustifyH("LEFT")
        :SetWidth(TEXT_WIDTH)
        :SetPoint("TOP", unitXPDetectedLabel, "BOTTOM", 0, -10)
    local unitXPLink = CreateLinkEditbox(container, "https://codeberg.org/konaka/UnitXP_SP3/wiki")
        :SetPoint("TOP", unitXPInfo, "BOTTOM", 0, -5)
        :SetSize(300, 20)
    local unitXPLinkLabel = CreateLabel(container, "Link:")
        :SetPoint("RIGHT", unitXPLink, "LEFT", -5, 0)

    -- Nampower

    local nampowerLabel = CreateLabel(container, colorize("Nampower", modColors["Nampower"]))
        :SetPoint("TOP", unitXPLink, "BOTTOM", 0, -20)
        :SetFontSize(14)
    local nampowerDetectedLabel = CreateLabel(container, detectedLabelTexts["Nampower"])
        :SetPoint("TOP", nampowerLabel, "BOTTOM", 0, -5)
        :SetFontSize(10)
        :SetFontFlags("OUTLINE")
    
    local nampowerInfo = CreateLabel(container, "Nampower provides the following enhancements:\n\n"..
        "• Allows you to queue spell casts like in modern versions of WoW, drastically increasing casting efficiency\n"..
        "• (Newer Versions) Enables tracking of additional buff/debuff timers")
        :SetJustifyH("LEFT")
        :SetWidth(TEXT_WIDTH)
        :SetPoint("TOP", nampowerDetectedLabel, "BOTTOM", 0, -10)
    local nampowerLink = CreateLinkEditbox(container, "https://gitea.com/avitasia/nampower")
        :SetPoint("TOP", nampowerInfo, "BOTTOM", 0, -5)
        :SetSize(300, 20)
    local nampowerLinkLabel = CreateLabel(container, "Link:")
        :SetPoint("RIGHT", nampowerLink, "LEFT", -5, 0)
    
    
    -- local modFeaturesLabel = CreateLabel(container, "Mod Enhancements")
    --     :SetPoint("TOP", nampowerLink, "BOTTOM", 0, -25)
    --     :SetFontSize(14)
    -- local lastLabel = modFeaturesLabel
    -- for _, feature in ipairs(util.ModFeatures) do
    --     if not feature.Hidden then
    --         local modPrefix = ""
    --         for _, provider in ipairs(feature.Providers) do
    --             if string.len(modPrefix) > 0 then
    --                 modPrefix = modPrefix.." or "
    --             end
    --             modPrefix = modPrefix..colorize(provider[1], modColors[provider[1]])
    --         end
    --         local desc = feature.Description
    --         if not feature.ChosenProvider then
    --             desc = colorize(desc, 0.5, 0.5, 0.5)
    --         end
    --         local label = CreateLabel(container, "• ["..modPrefix.."] "..desc)
    --             :SetJustifyH("LEFT")
    --             :SetWidth(TEXT_WIDTH)
    --             :SetPoint("TOP", lastLabel, "BOTTOM", 0, -8)
    --         lastLabel = label
    --     end
    -- end

    
    scrollFrame:UpdateScrollRange()
end

-- Frames page: a row of frame groups, then that group's settings split by theme.
-- Every setting below the Group theme is stored for the selected frame group only (see GetSelectedStyleOverride).
local FRAME_ORDER = {"Party", "Pets", "Raid", "Raid Pets", "Target", "Focus", "Enemy"}
local THEMES = {"Group", "Layout", "Size", "Look", "Range", "Enemy"}
local ENEMY_THEME = 6
local FRAMES_WITH_ENEMY_THEME = {["Target"] = true, ["Focus"] = true, ["Enemy"] = true}
local ACCENT = {0.88, 0.64, 0.24}
local CONTROL_X = 240 -- Where controls start; labels sit to their left
local ROW_TOP = -14

SelectedFrame = "Party"
-- The old frame dropdown, kept as a tiny shim because other code asks it for the selected frame
FrameDropdown = {GetText = function() return SelectedFrame end}

local function CreatePill(parent, text, width)
    local button = CreateFrame("Button", nil, parent)
    button:SetWidth(width)
    button:SetHeight(24)
    button:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
    local label = button:CreateFontString(nil, "OVERLAY")
    label:SetFont("Fonts\\ARIALN.TTF", 12, "")
    label:SetPoint("CENTER", button, "CENTER", 0, 0)
    label:SetText(text)
    button.label = label
    function button:SetSelected(selected)
        if selected then
            self:SetBackdropColor(ACCENT[1], ACCENT[2], ACCENT[3], 1)
            self:SetBackdropBorderColor(ACCENT[1], ACCENT[2], ACCENT[3], 1)
            label:SetTextColor(0.1, 0.08, 0.02)
        else
            self:SetBackdropColor(0, 0, 0, 0)
            self:SetBackdropBorderColor(0.25, 0.27, 0.32, 1)
            label:SetTextColor(0.79, 0.8, 0.82)
        end
    end
    button:SetSelected(false)
    return button
end

local function CreateThemeTab(parent, text)
    local button = CreateFrame("Button", nil, parent)
    button:SetWidth(78)
    button:SetHeight(26)
    local label = button:CreateFontString(nil, "OVERLAY")
    label:SetFont("Fonts\\ARIALN.TTF", 13, "")
    label:SetPoint("CENTER", button, "CENTER", 0, 1)
    label:SetText(text)
    local underline = button:CreateTexture(nil, "ARTWORK")
    underline:SetHeight(2)
    underline:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 0, 0)
    underline:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 0, 0)
    underline:SetTexture(ACCENT[1], ACCENT[2], ACCENT[3], 1)
    function button:SetSelected(selected)
        if selected then
            underline:Show()
            label:SetTextColor(1, 1, 1)
        else
            underline:Hide()
            label:SetTextColor(0.55, 0.57, 0.61)
        end
    end
    button:SetSelected(false)
    return button
end

-- Places controls one row after another on a theme page
local function NewRowLayout(page)
    local rows = {y = ROW_TOP}
    function rows:add(control, height)
        control:SetPoint("TOPLEFT", page, "TOPLEFT", CONTROL_X, self.y)
        self.y = self.y - (height or 31)
        return control
    end
    return rows
end

function CreateTab_Customize()
    local container = TabFrame:CreateTab("Frames")
    local handle = container:GetHandle()

    -- Declared here because selecting a frame also shows or hides the Enemy tab
    local themePages = {}
    local themeTabs = {}
    local currentTheme = 1
    local SelectTheme

    -- Frame group row
    local framePills = {}
    local function SelectFrame(name)
        SelectedFrame = name
        for frameName, pill in pairs(framePills) do
            pill:SetSelected(frameName == name)
        end
        -- The Enemy tab only makes sense for frames that show hostile units
        local enemyTab = themeTabs[ENEMY_THEME]
        if enemyTab then
            if FRAMES_WITH_ENEMY_THEME[name] then
                enemyTab:Show()
            else
                enemyTab:Hide()
                if currentTheme == ENEMY_THEME then
                    SelectTheme(1)
                end
            end
        end
        if StyleDropdown then
            StyleDropdown:UpdateText()
            AnchorDropdown:UpdateText()
            UpdateFrameOptions()
            SetSelectedStyleOverride(name)
        end
    end
    local previous
    for _, name in ipairs(FRAME_ORDER) do
        if (name ~= "Focus" and name ~= "Enemy") or util.IsSuperWowPresent() then
            local frameName = name
            local pill = CreatePill(handle, name, string.len(name) * 7 + 22)
            if previous then
                pill:SetPoint("LEFT", previous, "RIGHT", 6, 0)
            else
                pill:SetPoint("TOPLEFT", handle, "TOPLEFT", 16, -12)
            end
            pill:SetScript("OnClick", function()
                PlaySound("igMainMenuOptionCheckBoxOn")
                SelectFrame(frameName)
            end)
            framePills[name] = pill
            previous = pill
        end
    end

    -- Theme tabs
    SelectTheme = function(index)
        currentTheme = index
        for i, page in ipairs(themePages) do
            if i == index then
                page:Show()
            else
                page:Hide()
            end
            themeTabs[i]:SetSelected(i == index)
        end
    end
    local tabLine = handle:CreateTexture(nil, "BORDER")
    tabLine:SetHeight(1)
    tabLine:SetPoint("TOPLEFT", handle, "TOPLEFT", 16, -72)
    tabLine:SetPoint("TOPRIGHT", handle, "TOPRIGHT", -16, -72)
    tabLine:SetTexture(0.15, 0.165, 0.2, 1)
    for i, theme in ipairs(THEMES) do
        local index = i
        local tab = CreateThemeTab(handle, theme)
        tab:SetPoint("BOTTOMLEFT", handle, "TOPLEFT", 16 + (i - 1) * 80, -72)
        tab:SetScript("OnClick", function()
            PlaySound("igMainMenuOptionCheckBoxOn")
            SelectTheme(index)
        end)
        themeTabs[i] = tab
        local page = PTGuiContainer:New(nil, handle)
        page:SetPoint("TOPLEFT", handle, "TOPLEFT", 0, -80)
        page:SetPoint("BOTTOMRIGHT", handle, "BOTTOMRIGHT", 0, 44)
        page:Hide()
        themePages[i] = page
    end

    -- Footer: whose settings these are, reset and reload
    local footerLine = handle:CreateTexture(nil, "BORDER")
    footerLine:SetHeight(1)
    footerLine:SetPoint("BOTTOMLEFT", handle, "BOTTOMLEFT", 16, 42)
    footerLine:SetPoint("BOTTOMRIGHT", handle, "BOTTOMRIGHT", -16, 42)
    footerLine:SetTexture(0.15, 0.165, 0.2, 1)
    local overrideInfo = PTGuiLib.GetText(container, "")
        :SetPoint("BOTTOMLEFT", handle, "BOTTOMLEFT", 16, 16)
    StyleOverrideInfo = overrideInfo
    local reloadUI = PTGuiLib.Get("button", container)
        :SetPoint("BOTTOMRIGHT", handle, "BOTTOMRIGHT", -16, 10)
        :SetSize(90, 24)
        :SetText("Reload UI")
        :OnClick(ReloadUI)
    reloadUI:ApplyTooltip({"Most frame settings apply after a reload"})
    local resetButton = PTGuiLib.Get("button", container)
        :SetPoint("RIGHT", reloadUI, "LEFT", -8, 0)
        :SetSize(110, 24)
        :SetText("Reset To Style")
        :OnClick(function()
            PTOptions.FrameOverrides[CurrentStyleOverride] = {}
            PuppeteerSettings.InvalidateFrameProfile(CurrentStyleOverride)
            PopulateStyleOverrides()
        end)
    resetButton:ApplyTooltip({"Clear every setting changed for this frame group", "It then follows its style again"})

    -- Settings created below read the selected group right away
    SetSelectedStyleOverride(SelectedFrame)

    -- Group theme: style, position and visibility of the group
    local page = themePages[1]
    local rows = NewRowLayout(page)
    local GetSelectedProfileName = PuppeteerSettings.GetSelectedProfileName
    local styleDropdown = CreateLabeledDropdown(page, "Based On Style",
            {"The style this frame group starts from", "Settings changed in the other tabs are kept on top of it"})
        :SetWidth(200)
        :SetDynamicOptions(function(addOption, level, args)
            for _, profile in ipairs(PTProfileManager.GetProfileNames()) do
                addOption("text", profile,
                    "checked", GetSelectedProfileName(SelectedFrame) == profile,
                    "func", args.func)
            end
        end, {
            func = function(self, gui)
                local selectedFrame = SelectedFrame
                PTOptions.ChosenProfiles[selectedFrame] = self.text

                if selectedFrame == "Focus" and not util.IsSuperWowPresent() then
                    return
                end

                -- Rebuilds the group's frames with the new style
                local group = Puppeteer.UnitFrameGroups[selectedFrame]
                group.profile = GetSelectedProfile(selectedFrame)
                local oldUIs = group.uis
                group.uis = {}
                group:ResetFrameLevel()
                for unit, ui in pairs(oldUIs) do
                    ui:GetRootContainer():SetParent(nil)
                    ui:GetRootContainer():Hide()
                    local newUI = PTUnitFrame:New(unit, ui.isCustomUnit)
                    util.RemoveElement(Puppeteer.AllUnitFrames, ui)
                    table.insert(Puppeteer.AllUnitFrames, newUI)
                    local unitUIs = Puppeteer.GetUnitFrames(unit)
                    util.RemoveElement(unitUIs, ui)
                    table.insert(unitUIs, newUI)
                    group:AddUI(newUI, true)
                    if ui.guidUnit then
                        newUI.guidUnit = ui.guidUnit
                    elseif unit ~= "target" then
                        newUI:Hide()
                    end
                end
                Puppeteer.CheckGroup()
                group:UpdateUIPositions()
                group:ApplyProfile()

                gui:UpdateText()
                SetSelectedStyleOverride(selectedFrame)
            end
        })
        :SetTextUpdater(function(self)
            self:SetText(GetSelectedProfileName(SelectedFrame))
        end)
    StyleDropdown = styleDropdown
    rows:add(styleDropdown)

    local anchors = {"TOPLEFT", "TOP", "TOPRIGHT", "LEFT", "CENTER", "RIGHT", "BOTTOMLEFT", "BOTTOM", "BOTTOMRIGHT"}
    local readableAnchorMap = {TOPLEFT = "Top Left", TOP = "Top", TOPRIGHT = "Top Right", LEFT = "Left", CENTER = "Center",
        RIGHT = "Right", BOTTOMLEFT = "Bottom Left", BOTTOM = "Bottom", BOTTOMRIGHT = "Bottom Right"}
    local anchorDropdown = CreateLabeledDropdown(page, "Anchor",
            {"The point the frame is anchored to, affecting the direction it expands/retracts",
            "Top Left: Expands right and down", "Top: Expands equally left & right and down",
            "Top Right: Expands left and down", "Left: Expands right and equally up & down",
            "Center: Expands equally in all directions", "Right: Expands left and equally up & down",
            "Bottom Left: Expands right and up", "Bottom: Expands equally left & right and up",
            "Bottom Right: Expands left and up"})
        :SetWidth(200)
        :SetSimpleOptions(anchors, function(option)
            return {
                initFunc = function(self)
                    self.checked = PuppeteerSettings.GetFramePosition(SelectedFrame) == option
                end,
                func = function(self, gui)
                    local group = Puppeteer.UnitFrameGroups[SelectedFrame]
                    util.ConvertAnchor(group:GetContainer(), option)
                    PuppeteerSettings.SaveFramePositions()
                    gui:UpdateText()
                end,
                text = readableAnchorMap[option]
            }
        end)
        :SetTextUpdater(function(self)
            self:SetText(readableAnchorMap[PuppeteerSettings.GetFramePosition(SelectedFrame)])
        end)
    AnchorDropdown = anchorDropdown
    rows:add(anchorDropdown, 40)

    LockFrameCheckbox = rows:add(CreateLabeledCheckbox(page, "Lock Position", {"If checked, this frame will not be movable",
            "Note: This setting is also accessible by right-clicking the group title bar"})
        :OnClick(function(self)
            PuppeteerSettings.SetFrameLocked(SelectedFrame, self:GetChecked() == 1)
        end), 30)
    HideTitleCheckbox = rows:add(CreateLabeledCheckbox(page, "Hide Title", {"If checked, the title of this frame will be hidden",
            colorize("Note: When you want to move the frame, you need to enable the title!", 1, 0.4, 0.4)})
        :OnClick(function(self)
            PuppeteerSettings.SetTitleHidden(SelectedFrame, self:GetChecked() == 1)
        end), 30)
    HideFrameCheckbox = rows:add(CreateLabeledCheckbox(page, "Hide Group", "If checked, this frame group will not be visible")
        :OnClick(function(self)
            PuppeteerSettings.SetFrameHidden(SelectedFrame, self:GetChecked() == 1)
            Puppeteer.CheckGroup()
        end), 30)
    UpdateFrameOptions()

    -- Settings stored per frame group, one theme per page
    local createDropdown = CreateStyleOverrideDropdown
    local createSlider = CreateStyleOverrideSlider
    local function themePage(index)
        StyleOverrideContainer = themePages[index]
        return NewRowLayout(themePages[index])
    end
    local SLIDER_ROW = 44

    local barStyles = util.ToArray(Puppeteer.BarStyles)
    table.sort(barStyles)
    local visualIssues = colorize("Adjusting this value may cause visual issues!", 1, 0.4, 0.4)

    rows = themePage(2) -- Layout
    rows:add(createDropdown("Sort Units By", "The sorting algorithm for units in a group", "SortUnitsBy", {"ID", "Name", "Class Name", "Distance"}))
    rows:add(createDropdown("Grow Direction", "Vertical grows units up and down, Horizontal grows units left and right", "Orientation", {"Vertical", "Horizontal"}))
    rows:add(createDropdown("Split Raid Into Groups", "If enabled, raids will be split based on the groups", "SplitRaidIntoGroups", {true, false}), 38)
    rows:add(createSlider("Max Units In Axis", "The maximum number of units in the growth axis until it must shift down", "MaxUnitsInAxis", 1, 20), SLIDER_ROW)
    rows:add(createSlider("Min Units X", "The minimum amount of unit space to take on the X-axis", "MinUnitsX", 0, 20), SLIDER_ROW)
    rows:add(createSlider("Min Units Y", "The minimum amount of unit space to take on the Y-axis", "MinUnitsY", 0, 20), SLIDER_ROW)
    rows:add(createSlider("Horizontal Spacing", "The number of pixels between units", "HorizontalSpacing", 0, 20), SLIDER_ROW)
    rows:add(createSlider("Vertical Spacing", "The number of pixels between units", "VerticalSpacing", 0, 20), SLIDER_ROW)

    rows = themePage(3) -- Size
    rows:add(createSlider("Unit Frame Width", {"The width of each unit frame", visualIssues}, "Width", 20, 250), SLIDER_ROW)
    rows:add(createSlider("Health Bar Height", {"The height of the health bar", visualIssues}, "HealthBarHeight", 1, 100), SLIDER_ROW)
    rows:add(createSlider("Power Bar Height", {"The height of the power bar", visualIssues}, "PowerBarHeight", 1, 100), SLIDER_ROW)
    rows:add(createSlider("Aura Row Height", {"The height of tracked auras", visualIssues}, "AuraTracker.Height", 0, 50), SLIDER_ROW)

    rows = themePage(4) -- Look
    rows:add(createDropdown("Health Bar Color", nil, "HealthBarColor", {"Green To Red", "Green", "Class"}))
    rows:add(createDropdown("Health Bar Texture", nil, "HealthBarStyle", barStyles))
    rows:add(createDropdown("Health Text", "What kind of text is displayed as health", "HealthDisplay", {"Health", "Health/Max Health", "% Health", "Hidden"}))
    rows:add(createDropdown("Missing Health Text", "What kind of text is displayed as missing health", "MissingHealthDisplay", {"-Health", "-% Health", "Hidden"}))
    rows:add(createDropdown("Incoming Heals", nil, "IncomingHealDisplay", {"Overheal", "Heal", "Hidden"}))
    rows:add(createDropdown("Power Bar Texture", nil, "PowerBarStyle", barStyles))
    rows:add(createDropdown("Power Text", "What kind of text is displayed as power", "PowerDisplay", {"Power", "Power/Max Power", "% Power", "Hidden"}))
    rows:add(createDropdown("Name Color", "'Default' is default Blizzard yellow text", "NameText.Color", {"Class", "Default"}))
    rows:add(createDropdown("Debuff Color On", nil, "ShowDebuffColorsOn", {"Health Bar", "Name", "Health", "Hidden"}))
    rows:add(createDropdown("Border", "The border of the group", "BorderStyle", {"Tooltip", "Dialog Box", "Borderless"}), 38)
    rows:add(createSlider("Background Opacity", "How opaque the background of the frame group is in %", "BackgroundOpacity", 0, 100), SLIDER_ROW)

    rows = themePage(5) -- Range
    rows:add(createSlider("Show Distance From\n(Friendly)", "How many yards to start showing friendly distance at", "ShowDistanceThreshold.Friendly", 0, 100), SLIDER_ROW)
    rows:add(createSlider("Show Distance From\n(Hostile)", "How many yards to start showing hostile distance at", "ShowDistanceThreshold.Hostile", 0, 100), SLIDER_ROW)
    rows:add(createSlider("Fade Past\n(Friendly)", "How many yards to fade out friendly units", "OutOfRangeThreshold.Friendly", 0, 100), SLIDER_ROW)
    rows:add(createSlider("Fade Past\n(Hostile)", "How many yards to fade out hostile units", "OutOfRangeThreshold.Hostile", 0, 100), SLIDER_ROW)
    rows:add(createSlider("Faded Opacity", "How opaque out of range players appear in %", "OutOfRangeOpacity", 0, 100), SLIDER_ROW)

    rows = themePage(6) -- Enemy
    rows:add(createSlider("Info Bar Height", "Height of the strip under the health bar showing the unit's target and, "..
        "for caster classes, its cast bar. 0 hides it. Requires SuperWoW", "InfoBarHeight", 0, 20), SLIDER_ROW)
    rows:add(createDropdown("Cast Bar (Casters)", "Show a cast bar for caster classes in the info bar", "ShowEnemyCasts", {true, false}))
    rows:add(createDropdown("Target Name", "Show the unit's target in the info bar", "ShowEnemyTarget", {true, false}))
    rows:add(createDropdown("Buffs", {"Which buffs to show on enemy frames",
        "Dispellable: only Magic buffs, the ones Dispel Magic (priest) and Purge (shaman) can remove"},
        "EnemyBuffs", {"All", "Dispellable", "None"}))
    rows:add(createDropdown("Debuffs", "Show debuffs on enemy frames", "ShowEnemyDebuffs", {true, false}))

    SelectFrame(SelectedFrame)
    SelectTheme(1)
end

-- Performance: how often Puppeteer checks things. Lower = more responsive, but more work per second.
local TRACKING_DEFAULTS = {EvaluateInterval = 1.25, DistanceUpdateInterval = 0.2, SightUpdateInterval = 0.2,
    MinDistanceTracking = 25, MaxDistanceTracking = 50, MaxSightTracking = 50}
local PERFORMANCE_DEFAULTS = {EnemyUpdateInterval = 0.5, ScoreboardInterval = 10, CombatLogSkipTime = 10,
    InfoBarCastInterval = 0.03, InfoBarTargetInterval = 0.2, DistanceSortInterval = 0.5}

function CreateTab_Performance()
    local container = TabFrame:CreateTab("Performance")
    local handle = container:GetHandle()

    local intro = CreateLabel(container, "How often Puppeteer checks things. Lower values react faster but cost more "..
            "work every second, mostly felt in raids and battlegrounds. Changes apply right away.")
        :SetWidth(480)
        :SetPoint("TOP", handle, "TOP", 0, -12)

    local pages = {}
    local tabs = {}
    local function SelectPage(index)
        for i, page in ipairs(pages) do
            if i == index then
                page:Show()
            else
                page:Hide()
            end
            tabs[i]:SetSelected(i == index)
        end
    end
    local tabLine = handle:CreateTexture(nil, "BORDER")
    tabLine:SetHeight(1)
    tabLine:SetPoint("TOPLEFT", handle, "TOPLEFT", 16, -80)
    tabLine:SetPoint("TOPRIGHT", handle, "TOPRIGHT", -16, -80)
    tabLine:SetTexture(0.15, 0.165, 0.2, 1)
    for i, name in ipairs({"Range & Sight", "Enemies"}) do
        local index = i
        local tab = CreateThemeTab(handle, name)
        tab:SetWidth(110)
        tab:SetPoint("BOTTOMLEFT", handle, "TOPLEFT", 16 + (i - 1) * 112, -80)
        tab:SetScript("OnClick", function()
            PlaySound("igMainMenuOptionCheckBoxOn")
            SelectPage(index)
        end)
        tabs[i] = tab
        local page = PTGuiContainer:New(nil, handle)
        page:SetPoint("TOPLEFT", handle, "TOPLEFT", 0, -88)
        page:SetPoint("BOTTOMRIGHT", handle, "BOTTOMRIGHT", 0, 44)
        page:Hide()
        pages[i] = page
    end

    local sliders = {} -- {slider, getter} to refresh after a reset
    local function AddSlider(page, rows, text, tooltip, getter, setter, min, max, step)
        local slider = CreateLabeledSlider(page, text, tooltip)
        slider:SetMinMaxValues(min, max)
        slider:SetValueStep(step)
        slider:SetValue(getter())
        slider:GetSlider():SetNumberedText()
        slider:GetSlider():HookScript("OnValueChanged", function()
            setter(slider:GetSlider():GetValue())
        end)
        rows:add(slider, 44)
        table.insert(sliders, {slider = slider, getter = getter})
    end
    local function ApplyTracking()
        if Puppeteer.LoadTrackingOptions then
            Puppeteer.LoadTrackingOptions()
        end
    end
    -- Interval options are stored in seconds and shown in milliseconds
    local function TrackingMs(key)
        return function() return math.floor((PTOptions.Tracking[key] or TRACKING_DEFAULTS[key]) * 1000 + 0.5) end,
            function(value) PTOptions.Tracking[key] = value / 1000; ApplyTracking() end
    end
    local function TrackingYards(key)
        return function() return PTOptions.Tracking[key] or TRACKING_DEFAULTS[key] end,
            function(value) PTOptions.Tracking[key] = value; ApplyTracking() end
    end
    local function PerformanceValue(key, scale)
        return function() return math.floor((PTOptions.Performance[key] or PERFORMANCE_DEFAULTS[key]) * scale + 0.5) end,
            function(value) PTOptions.Performance[key] = value / scale end
    end

    local page = pages[1]
    local rows = NewRowLayout(page)
    local get, set = TrackingMs("DistanceUpdateInterval")
    AddSlider(page, rows, "Distance Check (ms)", {"How often units in the close tracking range get their distance updated",
        "Drives range fading and distance text"}, get, set, 50, 1000, 50)
    get, set = TrackingMs("SightUpdateInterval")
    AddSlider(page, rows, "Line of Sight Check (ms)", {"How often line of sight is checked for close units",
        "Line of sight is the most expensive check"}, get, set, 50, 1000, 50)
    get, set = TrackingMs("EvaluateInterval")
    AddSlider(page, rows, "Full Re-check (ms)", {"How often every unit is re-checked to decide which ones to follow closely",
        "Units outside the close range update at this pace"}, get, set, 250, 5000, 250)
    get, set = TrackingYards("MinDistanceTracking")
    AddSlider(page, rows, "Close Range From (yd)", {"Units closer than this are not followed closely",
        "Range only changes around spell ranges, usually 30 to 40 yards"}, get, set, 0, 100, 1)
    get, set = TrackingYards("MaxDistanceTracking")
    AddSlider(page, rows, "Close Range To (yd)", "Units farther than this are not followed closely", get, set, 0, 100, 1)
    get, set = TrackingYards("MaxSightTracking")
    AddSlider(page, rows, "Line of Sight Up To (yd)", "Line of sight is only checked for units closer than this",
        get, set, 0, 100, 1)

    page = pages[2]
    rows = NewRowLayout(page)
    get, set = PerformanceValue("EnemyUpdateInterval", 1000)
    AddSlider(page, rows, "Enemy Tracking (ms)", {"PvP tracking: how often listed enemies are re-checked and nameplates "..
        "scanned", "Also how fast enemies that came into range get listed"}, get, set, 100, 2000, 100)
    get, set = PerformanceValue("ScoreboardInterval", 1)
    AddSlider(page, rows, "Scoreboard Check (s)", {"Battlegrounds: how often the scoreboard is compared with known enemies",
        "Decides when the combat log needs to be read"}, get, set, 2, 60, 1)
    get, set = PerformanceValue("CombatLogSkipTime", 1)
    AddSlider(page, rows, "Combat Log Skip (s)", {"How long someone who isn't an enemy player is ignored in the combat log",
        "Higher means less work in raids, but a duel opponent can take longer to appear"}, get, set, 0, 60, 1)
    get, set = PerformanceValue("InfoBarCastInterval", 1000)
    AddSlider(page, rows, "Cast Bar Refresh (ms)", {"How often a cast bar in progress is redrawn",
        "Only costs anything while an enemy is casting"}, get, set, 10, 200, 10)
    get, set = PerformanceValue("InfoBarTargetInterval", 1000)
    AddSlider(page, rows, "Enemy Target Refresh (ms)", "How often the target shown under each enemy is updated",
        get, set, 50, 1000, 50)
    get, set = PerformanceValue("DistanceSortInterval", 1000)
    AddSlider(page, rows, "Range Window Re-sort (ms)", "How often units sorted by distance can move between range windows",
        get, set, 100, 2000, 100)

    local footerLine = handle:CreateTexture(nil, "BORDER")
    footerLine:SetHeight(1)
    footerLine:SetPoint("BOTTOMLEFT", handle, "BOTTOMLEFT", 16, 42)
    footerLine:SetPoint("BOTTOMRIGHT", handle, "BOTTOMRIGHT", -16, 42)
    footerLine:SetTexture(0.15, 0.165, 0.2, 1)
    local resetButton = PTGuiLib.Get("button", container)
        :SetPoint("BOTTOMRIGHT", handle, "BOTTOMRIGHT", -16, 10)
        :SetSize(130, 24)
        :SetText("Reset To Defaults")
        :OnClick(function()
            for key, value in pairs(TRACKING_DEFAULTS) do
                PTOptions.Tracking[key] = value
            end
            for key, value in pairs(PERFORMANCE_DEFAULTS) do
                PTOptions.Performance[key] = value
            end
            ApplyTracking()
            for _, entry in ipairs(sliders) do
                entry.slider:SetValue(entry.getter())
            end
        end)
    resetButton:ApplyTooltip("Put every value on this page back to its default")

    SelectPage(1)
end

function UpdateFrameOptions()
    LockFrameCheckbox:SetChecked(PuppeteerSettings.IsFrameLocked(FrameDropdown:GetText()))
    HideTitleCheckbox:SetChecked(PuppeteerSettings.IsTitleHidden(FrameDropdown:GetText()))
    HideFrameCheckbox:SetChecked(PuppeteerSettings.IsFrameHidden(FrameDropdown:GetText()))
end

StyleOverrideComponents = {}

CurrentStyleOverride = nil

function CreateStyleOverrideDropdown(text, tooltip, optionLoc, options)
    local dropdown, label = CreateLabeledDropdown(StyleOverrideContainer, text, tooltip)
    dropdown:SetWidth(200)
    dropdown:SetDynamicOptions(function(addOption, level, args)
        addOption("text", "Use Style Value",
            "initFunc", args.initFunc,
            "func", args.func)
        for _, option in ipairs(options) do
            addOption("text", tostring(option),
                "option", option,
                "initFunc", args.initFunc,
                "func", args.func)
        end
    end, {
        initFunc = function(self, gui)
            self.checked = gui:GetText() == self.text
        end,
        func = function(self, gui)
            SetStyleOverride(GetSelectedStyleOverride(), optionLoc, self.option)
            gui:UpdateText()
        end
    })
    :SetTextUpdater(function(gui)
        local value = GetStyleOverride(GetSelectedStyleOverride(), optionLoc)
        if value ~= nil then
            gui:SetText(tostring(value))
        else
            local styleValue = GetStyleOverride(PuppeteerSettings.GetStyleProfile(CurrentStyleOverride), optionLoc)
            gui:SetText(colorize("Style: "..tostring(styleValue), 0.62, 0.64, 0.68))
        end
    end)
    StyleOverrideComponents[optionLoc] = {Updater = function()
        dropdown:UpdateText()
    end}
    return dropdown
end

function CreateStyleOverrideSlider(text, tooltip, optionLoc, min, max)
    local checkbox = CreateLabeledCheckbox(StyleOverrideContainer, text, tooltip)
    checkbox:ApplyTooltip(tooltip, colorize("Check to override style default", 1, 0.4, 1))
    local slider = CreateSlider(StyleOverrideContainer)
    slider:SetMinMaxValues(min, max)
    slider:GetSlider():SetNumberedText()
    slider:GetSlider():HookScript("OnValueChanged", function()
        SetStyleOverride(GetSelectedStyleOverride(), optionLoc, slider:GetSlider():GetValue())
    end)
    slider:SetPoint("LEFT", checkbox, "RIGHT", 5, 0)
    slider:ApplyTooltip(tooltip)
    local styleText = CreateLabel(StyleOverrideContainer, "")
        :SetPoint("LEFT", checkbox, "RIGHT", 8, 0)
    local function Checkbox_OnClick()
        local value = GetStyleOverride(GetSelectedStyleOverride(), optionLoc)
        if checkbox:GetChecked() then
            styleText:Hide()
            slider:Show()
            if value == nil then
                value = GetStyleOverride(PuppeteerSettings.GetStyleProfile(CurrentStyleOverride), optionLoc)
                SetStyleOverride(GetSelectedStyleOverride(), optionLoc, value)
            end
            slider:SetValue(value)
        else
            slider:Hide()
            SetStyleOverride(GetSelectedStyleOverride(), optionLoc, nil)
            local styleValue = GetStyleOverride(PuppeteerSettings.GetStyleProfile(CurrentStyleOverride), optionLoc)
            styleText:SetText(colorize("Style: "..tostring(styleValue).."  (tick to change)", 0.62, 0.64, 0.68))
            styleText:Show()
        end
    end
    checkbox:SetScript("OnClick", Checkbox_OnClick)
    StyleOverrideComponents[optionLoc] = {Updater = function()
        local hasOverride = GetStyleOverride(GetSelectedStyleOverride(), optionLoc) ~= nil
        checkbox:SetChecked(hasOverride)
        Checkbox_OnClick()
    end}
    return checkbox
end

-- The settings being edited belong to a frame group (CurrentStyleOverride holds its name)
function GetSelectedStyleOverride()
    if not CurrentStyleOverride then
        CurrentStyleOverride = (FrameDropdown and FrameDropdown:GetText()) or "Party"
    end
    if not PTOptions.FrameOverrides[CurrentStyleOverride] then
        PTOptions.FrameOverrides[CurrentStyleOverride] = {}
    end
    return PTOptions.FrameOverrides[CurrentStyleOverride]
end

function SetSelectedStyleOverride(frame)
    CurrentStyleOverride = frame
    GetSelectedStyleOverride()
    if StyleOverrideInfo then
        StyleOverrideInfo:SetText("Settings for "..colorize(frame, 0.88, 0.64, 0.24)..", based on style "..
            colorize(PuppeteerSettings.GetSelectedProfileName(frame), 0.88, 0.64, 0.24))
    end
    PopulateStyleOverrides()
end

function PopulateStyleOverrides()
    for _, component in pairs(StyleOverrideComponents) do
        component.Updater()
    end
end

function TraverseOverride(style, location)
    local path = util.SplitString(location, ".")
    local currentTable = style
    for i = 1, table.getn(path) - 1 do
        if not currentTable[path[i]] then
            currentTable[path[i]] = {}
        end
        currentTable = currentTable[path[i]]
    end
    return currentTable, path[table.getn(path)]
end

function GetStyleOverride(style, location)
    local optionTable, location = TraverseOverride(style, location)
    return optionTable[location]
end

function SetStyleOverride(style, location, value)
    local optionTable, location = TraverseOverride(style, location)
    optionTable[location] = value
    if CurrentStyleOverride then
        PuppeteerSettings.InvalidateFrameProfile(CurrentStyleOverride)
    end
end

function CreateTab_About()
    local container = TabFrame:CreateTab("About")

    local text = PTGuiLib.GetText(container, 
            "Puppeteer Version "..Puppeteer.VERSION..
            "\n\n\nPuppeteer Author: OldManAlpha\nTurtle Nordanaar IGN: Oldmana, Lowall, Jmdruid"..
            "\n\nHealersMate Original Author: i2ichardt\nEmail: rj299@yahoo.com"..
            "\n\nAdditional Contributors"..
            "\nTurtle WoW Community: Answers to addon development questions"..
            "\nShagu: Utility functions & providing a wealth of research material"..
            "\nChatGPT: Utility functions"..
            "\n\n\nCheck For Updates, Report Issues, Make Suggestions:\n",
            12)
        :SetPoint("TOP", container, "TOP", 0, -80)

    CreateLinkEditbox(container, "https://github.com/OldManAlpha/Puppeteer")
        :SetPoint("TOP", text, "BOTTOM", 0, -10)
        :SetSize(300, 20)
end


-- Factory-related functions

function NewLabeledColumnLayout(container, columns, startY, spacing)
    local layout = {}
    layout.lastAdded = {}
    layout.params = {}
    layout.selectedColumn = 1
    function layout:getNextPoint(columnIndex)
        local offsetX, offsetY = self.params.offsetX or 0, self.params.offsetY or 0
        if self.lastAdded[columnIndex] then
            return "TOPLEFT", self.lastAdded[columnIndex], "BOTTOMLEFT", offsetX, -spacing + offsetY
        end
        return "TOPLEFT", container, "TOPLEFT", columns[columnIndex] + offsetX, startY + offsetY
    end
    function layout:layoutComponent(component)
        if not self.params.ignoreNext then
            local columnIndex = self.selectedColumn or 1
            component:SetPoint(self:getNextPoint(columnIndex))
            self.lastAdded[columnIndex] = component
        end
        util.ClearTable(self.params)
    end
    function layout:column(columnIndex)
        self.selectedColumn = columnIndex
        return self
    end
    function layout:offset(offsetX, offsetY)
        self.params.offsetX = (self.params.offsetX or 0) + offsetX
        self.params.offsetY = (self.params.offsetY or 0) + offsetY
        return self
    end
    function layout:levelAt(columnIndex)
        local lastAdded = self.lastAdded[columnIndex]
        self.lastAdded[self.selectedColumn] = lastAdded
        self:offset(columns[self.selectedColumn] - columns[columnIndex], spacing + lastAdded:GetHeight())
        return self
    end
    function layout:setLastAdded(columnIndex, component)
        self.lastAdded[columnIndex] = component
        return self
    end
    function layout:ignoreNext()
        self.params.ignoreNext = true
        return self
    end
    return layout
end

function NewComponentFactory(container, layout)
    return {
        ["layout"] = layout,
        ["doLayout"] = function(self, component)
            if self.layout then
                self.layout:layoutComponent(component)
            end
        end,
        ["checkbox"] = function(self, text, tooltipText, optionLoc, clickFunc)
            local checkbox, label = CreateLabeledCheckbox(container, text, tooltipText)
            self:doLayout(checkbox)
            checkbox:SetScript("OnClick", function(self)
                SetOption(optionLoc, this:GetChecked() == 1)
                if clickFunc then
                    clickFunc(self)
                end
            end)
            checkbox:SetChecked(GetOption(optionLoc))
            return checkbox, label
        end,
        ["dropdown"] = function(self, text, tooltipText, optionLoc, options, selectFunc)
            local dropdown, label = CreateLabeledDropdown(container, text, tooltipText)
            self:doLayout(dropdown)
            dropdown:SetSimpleOptions(options, function(option)
                return {
                    text = option,
                    dropdownText = option,
                    initFunc = function(self)
                        self.checked = GetOption(optionLoc) == self.text
                    end,
                    func = function(self)
                        SetOption(optionLoc, self.text)
                        if selectFunc then
                            selectFunc(self)
                        end
                    end
                }
            end, GetOption(optionLoc))
            return dropdown, label
        end,
        ["slider"] = function(self, text, tooltipText, optionLoc, minValue, maxValue)
            local slider, label = CreateLabeledSlider(container, text, tooltipText)
            slider:SetMinMaxValues(minValue, maxValue)
            slider:SetValue(GetOption(optionLoc))
            slider:GetSlider():SetNumberedText()
            local script = slider:GetSlider():GetScript("OnValueChanged")
            slider:GetSlider():SetScript("OnValueChanged", function(self)
                script()
                SetOption(optionLoc, self:GetValue())
            end)
            self:doLayout(slider)
            return slider, label
        end,
        ["label"] = function(self, text, tooltipText)
            -- Dummy frame
            local frame = PTGuiLib.Get("container", container)
                :SetSize(20, 20)
            local label = CreateLabel(container, text)
                :SetPoint(GetLabelPoint(frame))
            self:doLayout(frame)
            return label, frame
        end
    }
end

function GetLabelPoint(relative)
    return "RIGHT", relative, "LEFT", -5, 0
end

function CreateLabeledCheckbox(parent, text, tooltipText)
    local checkbox = CreateCheckbox(parent)
    local label = CreateLabel(parent, text)
    label:SetPoint(GetLabelPoint(checkbox))
    checkbox:ApplyTooltip(tooltipText)
    label:ApplyTooltip(tooltipText)
    return checkbox, label
end

function CreateLabeledDropdown(parent, text, tooltipText)
    local dropdown = CreateDropdown(parent)
    local label = CreateLabel(parent, text)
    label:SetPoint(GetLabelPoint(dropdown))
    dropdown:ApplyTooltip(tooltipText)
    label:ApplyTooltip(tooltipText)
    return dropdown, label
end

function CreateLabeledSlider(parent, text, tooltipText)
    local slider = CreateSlider(parent)
    local label = CreateLabel(parent, text)
    label:SetPoint(GetLabelPoint(slider))
    slider:ApplyTooltip(tooltipText)
    label:ApplyTooltip(tooltipText)
    return slider, label
end

function CreateLinkEditbox(parent, site)
    return PTGuiLib.Get("editbox", parent)
        :SetText(site)
        :SetJustifyH("CENTER")
        :SetScript("OnTextChanged", function(self)
            self:SetText(site)
        end)
end

function CreateDropdown(parent, width)
    return PTGuiLib.Get("dropdown", parent)
        :SetSize(width or 140, 25)
end

function CreateSlider(parent, width, height)
    return PTGuiLib.Get("editbox_slider", parent)
        :SetSize(width or 160, height or 36)
end

function CreateCheckbox(parent, width, height)
    return PTGuiLib.Get("checkbox", parent)
        :SetSize(width or 20, height or 20)
end

function CreateLabel(parent, text)
    return PTGuiLib.GetText(parent, text)
end