-- Janela: texto da macro em cima, lista de skills no meio, opções embaixo.
local ADDON_NAME, ns = ...

local WIDTH = 520
local MARGIN = 16
local COLUMNS = 3
local COLUMN = (WIDTH - MARGIN * 2) / COLUMNS
local ROW = 22
local BOX_HEIGHT = 150

local db
local window
local selected     -- skill escolhida na lista
local nameTyped    -- o jogador escreveu o próprio nome para a macro
local confirmName  -- nome aguardando o segundo clique para substituir

local function Label(parent, text, font)
    local label = parent:CreateFontString(nil, "ARTWORK", font or "GameFontNormal")
    label:SetText(text)
    return label
end

local function Checkbox(parent, text, tip, onClick)
    local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    check:SetSize(24, 24)
    check.label = Label(check, text, "GameFontHighlightSmall")
    check.label:SetPoint("LEFT", check, "RIGHT", 2, 0)
    check:SetHitRectInsets(0, -(check.label:GetStringWidth() + 4), 0, 0)
    check:SetMotionScriptsWhileDisabled(true)
    check:SetScript("OnClick", function(self) onClick(self:GetChecked() and true or false) end)
    check:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(text, 1, 0.82, 0)
        GameTooltip:AddLine(tip, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    check:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return check
end

local function Button(parent, text, width, onClick)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width, 24)
    button:SetText(text)
    button:SetScript("OnClick", onClick)
    return button
end

local function SetStatus(text)
    window.status:SetText(text or "")
end

local function ResetConfirm()
    confirmName = nil
    window.create:SetText(ns.L.create)
end

local function UpdateChecks()
    for _, section in ipairs(ns.SECTIONS) do
        for _, option in ipairs(section.options) do
            local check = window.checks[option.key]
            local enabled = not option.enabled or option.enabled(db.options)
            check:SetChecked(db.options[option.key])
            check:SetEnabled(enabled and true or false)
            check.label:SetFontObject(enabled and GameFontHighlightSmall or GameFontDisableSmall)
        end
    end
end

-- Refaz o texto a partir das opções. Substitui o que tiver sido editado à mão.
local function Regenerate()
    window.editor:SetText(ns.BuildMacro(db.options, selected))
    window.editor:SetCursorPosition(0)
    window.scroll:SetVerticalScroll(0)
    window.pickup:Hide()
    SetStatus(selected and "" or ns.L.pickSpell)
end

local function SelectSpell(spell)
    selected = spell
    if not nameTyped then
        window.nameBox:SetText(ns.Truncate(spell.name, ns.MAX_NAME))
    end
    Regenerate()
end

local function IsSelected(spell)
    return selected ~= nil and selected.key == spell.key
end

local function SpellMenu(_, root)
    local groups = ns.GetSpellGroups(db.showLowRanks)
    if #groups == 0 then
        root:CreateTitle(ns.L.noSpells)
        return
    end
    for _, group in ipairs(groups) do
        local submenu = root:CreateButton(group.name)
        if submenu.SetScrollMode then submenu:SetScrollMode(400) end
        for _, spell in ipairs(group.spells) do
            submenu:CreateRadio(ns.SpellLabel(spell), IsSelected, SelectSpell, spell)
        end
    end
end

local function Save()
    local name = strtrim(window.nameBox:GetText())
    local index, message, reason = ns.SaveMacro(name, window.editor:GetText(),
        selected and selected.icon, db.perCharacter, confirmName == name)

    if reason == "exists" then
        confirmName = name
        window.create:SetText(ns.L.replace)
        SetStatus(message)
        return
    end
    ResetConfirm()
    if not index then
        SetStatus(message)
        return
    end

    local _, icon = GetMacroInfo(index)
    window.pickup.macroName = name
    window.pickup.icon:SetTexture(selected and selected.icon or icon)
    window.pickup:Show()
    SetStatus(ns.L.saved)
end

local function Reset()
    db.options = ns.DefaultOptions()
    selected = nil
    nameTyped = false
    window.nameBox:SetText("")
    window.dropdown:GenerateMenu()
    UpdateChecks()
    Regenerate()
end

-- Caixa de texto com rolagem, no topo da janela.
local function CreateEditor(parent, top)
    local box = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    box:SetPoint("TOPLEFT", MARGIN, top)
    box:SetSize(WIDTH - MARGIN * 2, BOX_HEIGHT)
    box:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 14,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    box:SetBackdropColor(0, 0, 0, 0.7)
    box:SetBackdropBorderColor(0.6, 0.6, 0.6)

    local scroll = CreateFrame("ScrollFrame", nil, box, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 8, -8)
    scroll:SetPoint("BOTTOMRIGHT", -28, 8)

    local editor = CreateFrame("EditBox", nil, scroll)
    editor:SetMultiLine(true)
    editor:SetAutoFocus(false)
    editor:SetFontObject(ChatFontNormal)
    editor:SetWidth(WIDTH - MARGIN * 2 - 40)
    scroll:SetScrollChild(editor)

    -- Clicar em qualquer ponto da caixa coloca o cursor no texto.
    box:EnableMouse(true)
    box:SetScript("OnMouseDown", function() editor:SetFocus() end)
    scroll:EnableMouse(true)
    scroll:SetScript("OnMouseDown", function() editor:SetFocus() end)

    editor:SetScript("OnEscapePressed", editor.ClearFocus)
    editor:SetScript("OnCursorChanged", function(_, _, y, _, height)
        local offset, view = scroll:GetVerticalScroll(), scroll:GetHeight()
        if -y < offset then
            scroll:SetVerticalScroll(-y)
        elseif -y + height > offset + view then
            scroll:SetVerticalScroll(-y + height - view)
        end
    end)

    return editor, scroll
end

local function CreateWindow()
    local L = ns.L
    local f = CreateFrame("Frame", "QuickMacroFrame", UIParent, "ButtonFrameTemplate")
    f:Hide()
    ButtonFrameTemplate_HidePortrait(f)
    if ButtonFrameTemplate_HideButtonBar then ButtonFrameTemplate_HideButtonBar(f) end
    f.Inset:Hide()
    f:SetTitle("QuickMacro")
    f:SetWidth(WIDTH)
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relativePoint, x, y = self:GetPoint(1)
        db.position = { point, relativePoint, x, y }
    end)
    if db.position then
        f:SetPoint(db.position[1], UIParent, db.position[2], db.position[3], db.position[4])
    else
        f:SetPoint("CENTER")
    end
    tinsert(UISpecialFrames, "QuickMacroFrame") -- fecha com Esc
    window = f

    local y = -32

    -- Texto da macro
    Label(f, L.macro):SetPoint("TOPLEFT", MARGIN, y)
    f.counter = Label(f, "", "GameFontHighlightSmall")
    f.counter:SetPoint("TOPRIGHT", -MARGIN, y)
    y = y - 18
    f.editor, f.scroll = CreateEditor(f, y)
    y = y - BOX_HEIGHT - 10

    -- Lista de skills
    Label(f, L.spell):SetPoint("TOPLEFT", MARGIN, y - 6)
    f.dropdown = CreateFrame("DropdownButton", nil, f, "WowStyle1DropdownTemplate")
    f.dropdown:SetPoint("TOPLEFT", MARGIN + 50, y)
    f.dropdown:SetWidth(WIDTH - MARGIN * 2 - 50)
    f.dropdown:SetDefaultText(L.spellPlaceholder)
    y = y - 28

    local lowRanks = Checkbox(f, L.lowRanks, L.lowRanksTip,
        function(on)
            db.showLowRanks = on
            if not on and selected and selected.rank then
                selected = nil
                Regenerate()
            end
            f.dropdown:GenerateMenu()
        end)
    lowRanks:SetPoint("TOPLEFT", MARGIN + 46, y)
    lowRanks:SetChecked(db.showLowRanks)
    y = y - 28

    -- Opções, em colunas
    f.checks = {}
    for _, section in ipairs(ns.SECTIONS) do
        Label(f, L.sections[section.id]):SetPoint("TOPLEFT", MARGIN, y)
        y = y - 16
        for i, option in ipairs(section.options) do
            local text = L.options[option.key]
            local check = Checkbox(f, text[1], text[2], function(on)
                db.options[option.key] = on
                if on and option.excludes then db.options[option.excludes] = false end
                UpdateChecks()
                Regenerate()
            end)
            local column, line = (i - 1) % COLUMNS, math.floor((i - 1) / COLUMNS)
            check:SetPoint("TOPLEFT", MARGIN - 4 + column * COLUMN, y - line * ROW)
            f.checks[option.key] = check
        end
        y = y - math.ceil(#section.options / COLUMNS) * ROW - 10
    end

    -- Nome e botões
    Label(f, L.name):SetPoint("TOPLEFT", MARGIN, y - 5)
    f.nameBox = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    f.nameBox:SetPoint("TOPLEFT", MARGIN + 56, y)
    f.nameBox:SetSize(140, 22)
    f.nameBox:SetAutoFocus(false)
    f.nameBox:SetMaxLetters(ns.MAX_NAME)
    f.nameBox:SetScript("OnEscapePressed", f.nameBox.ClearFocus)
    f.nameBox:SetScript("OnEnterPressed", f.nameBox.ClearFocus)

    local perCharacter = Checkbox(f, L.perCharacter, L.perCharacterTip,
        function(on) db.perCharacter = on end)
    perCharacter:SetPoint("TOPLEFT", MARGIN + 210, y + 1)
    perCharacter:SetChecked(db.perCharacter)
    y = y - 32

    f.create = Button(f, L.create, 120, Save)
    f.create:SetPoint("TOPLEFT", MARGIN, y)
    local selectText = Button(f, L.selectText, 130, function()
        f.editor:SetFocus()
        f.editor:HighlightText()
        SetStatus(L.textSelected)
    end)
    selectText:SetPoint("LEFT", f.create, "RIGHT", 6, 0)
    local clear = Button(f, L.clear, 80, Reset)
    clear:SetPoint("LEFT", selectText, "RIGHT", 6, 0)
    y = y - 32

    -- Aparece depois de salvar: leva a macro até a barra de ações.
    f.pickup = CreateFrame("Button", nil, f)
    f.pickup:SetSize(32, 32)
    f.pickup:SetPoint("TOPRIGHT", -MARGIN, y)
    f.pickup.icon = f.pickup:CreateTexture(nil, "ARTWORK")
    f.pickup.icon:SetAllPoints()
    f.pickup:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    f.pickup:RegisterForDrag("LeftButton")
    local function Pickup(self)
        if InCombatLockdown() then
            SetStatus(L.combatMove)
            return
        end
        local index = GetMacroIndexByName(self.macroName)
        if index and index > 0 then PickupMacro(index) end
    end
    f.pickup:SetScript("OnClick", Pickup)
    f.pickup:SetScript("OnDragStart", Pickup)
    f.pickup:Hide()

    f.status = Label(f, "", "GameFontHighlightSmall")
    f.status:SetPoint("TOPLEFT", MARGIN, y - 2)
    f.status:SetSize(WIDTH - MARGIN * 2 - 42, 30)
    f.status:SetJustifyH("LEFT")
    f.status:SetJustifyV("TOP")
    y = y - 32

    f:SetHeight(-y + 10)
    -- Em telas com escala de interface grande, encolhe para caber.
    local available = UIParent:GetHeight() - 20
    if f:GetHeight() > available then f:SetScale(available / f:GetHeight()) end

    -- Os scripts são ligados depois que todos os controles existem.
    f.editor:SetScript("OnTextChanged", function(self, userInput)
        local length = ns.Length(self:GetText())
        local color = length > ns.MAX_BODY and "|cffff4040" or ""
        f.counter:SetText(color .. length .. "/" .. ns.MAX_BODY)
        ResetConfirm()
        if userInput then
            f.pickup:Hide()
            SetStatus(L.editedByHand)
        end
    end)
    f.nameBox:SetScript("OnTextChanged", function(self, userInput)
        if userInput then nameTyped = self:GetText() ~= "" end
        ResetConfirm()
    end)
    f.dropdown:SetupMenu(SpellMenu)

    -- Skill nova aprendida (ou pet trocado) com a janela aberta.
    f:RegisterEvent("SPELLS_CHANGED")
    f:SetScript("OnEvent", function(self)
        if self:IsShown() then self.dropdown:GenerateMenu() end
    end)
    f:HookScript("OnShow", function(self) self.dropdown:GenerateMenu() end)

    UpdateChecks()
    Regenerate()
end

local function Toggle()
    if not db then return end
    if not window then CreateWindow() end
    window:SetShown(not window:IsShown())
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, _, name)
    if name ~= ADDON_NAME then return end
    QuickMacroDB = QuickMacroDB or {}
    db = QuickMacroDB
    local options = ns.DefaultOptions()
    for key, value in pairs(db.options or {}) do
        if options[key] ~= nil then options[key] = value end
    end
    db.options = options
    if db.perCharacter == nil then db.perCharacter = true end
    ns.L = ns.GetStrings(db.language)
    self:UnregisterEvent("ADDON_LOADED")
end)

-- "/qm en", "/qm pt" ou "/qm auto" (segue o cliente do jogo).
local function SetLanguage(choice)
    if choice == "auto" then db.language = nil else db.language = choice end
    local strings = ns.GetStrings(db.language)
    if window then
        -- A janela já foi desenhada no idioma anterior; só um /reload a refaz.
        print("|cffffc83dQuickMacro:|r " .. strings.languageSet:format(strings.languageName))
    else
        ns.L = strings
        Toggle()
    end
end

SLASH_QUICKMACRO1 = "/quickmacro"
SLASH_QUICKMACRO2 = "/qm"
SlashCmdList.QUICKMACRO = function(message)
    local choice = strtrim(message or ""):lower()
    if db and (choice == "en" or choice == "pt" or choice == "auto") then
        SetLanguage(choice)
    else
        Toggle()
    end
end

-- Menu de addons ao lado do minimapa.
QuickMacro_OnAddonCompartmentClick = Toggle
