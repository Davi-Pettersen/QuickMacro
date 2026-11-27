-- Janela: texto da macro em cima, lista de skills no meio, opções embaixo.
local ADDON_NAME, ns = ...

local WIDTH = 520
local MARGIN = 16
local COLUMNS = 3
local COLUMN = (WIDTH - MARGIN * 2) / COLUMNS
local ROW = 22
local BOX_HEIGHT = 150
local SIDE_DROPDOWN = 140 -- listas de emotes e de macros, encostadas à direita
local MODIFIER_LABELS = { shift = "Shift:", ctrl = "Ctrl:", alt = "Alt:" }

local db
local window
local selected     -- skill usada sem tecla segurada
local modifiers = {} -- skills por tecla: shift, ctrl, alt
local command = "" -- linha extra antes da skill
local editing      -- macro do jogo aberta para edição: { name, body, isCharacter, textOnly }
local nameTyped    -- o jogador escreveu o próprio nome para a macro
local confirmName  -- nome aguardando o segundo clique para substituir

local function Label(parent, text, font)
    local label = parent:CreateFontString(nil, "ARTWORK", font or "GameFontNormal")
    label:SetText(text)
    return label
end

local function Tooltip(frame, title, tip)
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title, 1, 0.82, 0)
        GameTooltip:AddLine(tip, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function Checkbox(parent, text, tip, onClick)
    local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    check:SetSize(24, 24)
    check.label = Label(check, text, "GameFontHighlightSmall")
    check.label:SetPoint("LEFT", check, "RIGHT", 2, 0)
    check:SetHitRectInsets(0, -(check.label:GetStringWidth() + 4), 0, 0)
    check:SetMotionScriptsWhileDisabled(true)
    check:SetScript("OnClick", function(self) onClick(self:GetChecked() and true or false) end)
    Tooltip(check, text, tip)
    return check
end

local function Button(parent, text, width, onClick)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width, 24)
    button:SetText(text)
    button:SetScript("OnClick", onClick)
    return button
end

local function Input(parent, width, maxLetters)
    local input = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    input:SetSize(width, 22)
    input:SetAutoFocus(false)
    input:SetMaxLetters(maxLetters)
    input:SetScript("OnEscapePressed", input.ClearFocus)
    input:SetScript("OnEnterPressed", input.ClearFocus)
    return input
end

local function Dropdown(parent, width, placeholder)
    local dropdown = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
    dropdown:SetWidth(width)
    dropdown:SetDefaultText(placeholder)
    return dropdown
end

local function SetStatus(text)
    window.status:SetText(text or "")
end

local function ResetConfirm()
    confirmName = nil
    window.create:SetText(editing and ns.L.saveChanges or ns.L.create)
end

local function UpdateChecks()
    for _, section in ipairs(ns.SECTIONS) do
        for _, option in ipairs(section.options) do
            local check = window.checks[option.key]
            local enabled = not option.enabled or option.enabled(db.options, modifiers)
            check:SetChecked(db.options[option.key])
            check:SetEnabled(enabled and true or false)
            check.label:SetFontObject(enabled and GameFontHighlightSmall or GameFontDisableSmall)
        end
    end
end

local function ShowEditorText(text)
    window.editor:SetText(text)
    window.editor:SetCursorPosition(0)
    window.scroll:SetVerticalScroll(0)
end

-- Refaz o texto a partir das opções. Substitui o que tiver sido editado à mão.
local function Regenerate()
    window.pickup:Hide()
    -- Macro que não saiu destas caixas: o texto fica até uma skill ser escolhida.
    if editing and editing.textOnly then
        SetStatus(ns.L.textKept)
        return
    end
    ShowEditorText(ns.BuildMacro(db.options, selected, command, modifiers))
    local needsSpell = not selected and not next(modifiers)
        and not db.options.targetMouseover and ns.Command(command) == ""
    SetStatus(needsSpell and ns.L.pickSpell or "")
end

-- slot nil = skill sem tecla; "shift", "ctrl" ou "alt" = skill daquela tecla.
-- spell nil tira a skill da tecla.
local function SelectSpell(spell, slot)
    if slot then modifiers[slot] = spell else selected = spell end
    if editing and spell then editing.textOnly = false end
    if spell and not slot and not nameTyped then
        window.nameBox:SetText(ns.Truncate(spell.name, ns.MAX_NAME))
    end
    -- Uma tecla com skill desativa a opção que usaria a mesma tecla.
    UpdateChecks()
    Regenerate()
end

-- Gera a lista de skills de uma posição (ver SelectSpell).
local function SpellMenu(slot)
    local function IsSelected(spell)
        local current
        if slot then current = modifiers[slot] else current = selected end
        return current ~= nil and current.key == spell.key
    end
    local function Select(spell) SelectSpell(spell, slot) end

    return function(_, root)
        if slot then
            root:CreateRadio(ns.L.noKeySpell, function() return false end,
                function() SelectSpell(nil, slot) end)
        end
        local groups = ns.GetSpellGroups(db.showLowRanks)
        if #groups == 0 then
            root:CreateTitle(ns.L.noSpells)
            return
        end
        for _, group in ipairs(groups) do
            local submenu = root:CreateButton(group.name)
            if submenu.SetScrollMode then submenu:SetScrollMode(400) end
            for _, spell in ipairs(group.spells) do
                submenu:CreateRadio(ns.SpellLabel(spell), IsSelected, Select, spell)
            end
        end
    end
end

local function RefreshSpellMenus()
    window.dropdown:GenerateMenu()
    for _, dropdown in pairs(window.modifierDropdowns) do dropdown:GenerateMenu() end
end

-- A lista de graus menores foi desligada: tira os que estiverem escolhidos.
local function DropLowRanks()
    local removed = false
    if selected and selected.rank then
        selected = nil
        removed = true
    end
    for _, slot in ipairs(ns.MODIFIERS) do
        if modifiers[slot] and modifiers[slot].rank then
            modifiers[slot] = nil
            removed = true
        end
    end
    if removed then
        UpdateChecks()
        Regenerate()
    end
end

local function SetCommand(value)
    command = value
    window.commandBox:SetText(value)
    Regenerate()
end

local function IsCommand(value)
    return value ~= "" and command == value
end

local function EmoteMenu(_, root)
    root:CreateRadio(ns.L.noEmote, IsCommand, SetCommand, "")
    for _, emote in ipairs(ns.EMOTES) do
        root:CreateRadio(emote .. " (" .. ns.L.emoteNames[emote] .. ")", IsCommand, SetCommand, emote)
    end
end

local function RecipeKey(name, isCharacter)
    return (isCharacter and "c:" or "a:") .. name
end

-- Guarda as escolhas que geraram o texto, para a edição restaurar as caixas depois.
-- Texto mexido à mão não tem receita.
local function Remember(name, isCharacter, body)
    local recipe
    if body == ns.BuildMacro(db.options, selected, command, modifiers) then
        recipe = {
            body = body,
            options = CopyTable(db.options),
            spell = selected and CopyTable(selected),
            modifiers = CopyTable(modifiers),
            command = command,
        }
    end
    db.recipes[RecipeKey(name, isCharacter)] = recipe
end

-- Entra no modo de edição (ou sai, com nil) e ajusta os controles que dependem dele.
local function SetEditing(macro)
    editing = macro
    local check = window.perCharacter
    -- O jogo não move uma macro entre a conta e o personagem.
    if macro then check:SetChecked(macro.isCharacter) else check:SetChecked(db.perCharacter) end
    check:SetEnabled(not macro)
    check.label:SetFontObject(macro and GameFontDisableSmall or GameFontHighlightSmall)
    window.clear:SetText(macro and ns.L.cancelEdit or ns.L.clear)
    ResetConfirm()
end

local function OpenMacro(macro)
    local recipe = db.recipes[RecipeKey(macro.name, macro.isCharacter)]
    if recipe and not ns.SameBody(recipe.body, macro.body) then recipe = nil end

    db.options = ns.MergeOptions(recipe and recipe.options)
    selected = recipe and recipe.spell and CopyTable(recipe.spell) or nil
    modifiers = recipe and recipe.modifiers and CopyTable(recipe.modifiers) or {}
    command = recipe and recipe.command or ""
    nameTyped = true -- escolher uma skill não renomeia a macro aberta

    SetEditing({
        name = macro.name, body = macro.body, isCharacter = macro.isCharacter, textOnly = not recipe,
    })
    window.nameBox:SetText(macro.name)
    window.commandBox:SetText(command)
    ShowEditorText(macro.body)
    window.pickup:Hide()
    RefreshSpellMenus()
    window.emotes:GenerateMenu()
    UpdateChecks()
    SetStatus((recipe and ns.L.editingRecipe or ns.L.editingText):format(macro.name))
end

local function IsEditing(macro)
    return editing ~= nil and editing.name == macro.name and editing.isCharacter == macro.isCharacter
end

local function MacroMenu(_, root)
    local account, character = ns.ListMacros()
    if #account + #character == 0 then
        root:CreateTitle(ns.L.noMacros)
        return
    end
    for _, group in ipairs({ { ns.L.accountMacros, account }, { ns.L.characterMacros, character } }) do
        local title, macros = group[1], group[2]
        if #macros > 0 then
            local submenu = root:CreateButton(title)
            if submenu.SetScrollMode then submenu:SetScrollMode(400) end
            for _, macro in ipairs(macros) do
                local label = macro.name
                if macro.icon then label = "|T" .. macro.icon .. ":16:16|t " .. label end
                submenu:CreateRadio(label, IsEditing, OpenMacro, macro)
            end
        end
    end
end

-- Mostra o ícone que leva a macro recém-salva até a barra de ações.
local function ShowSaved(macro, icon, message)
    window.pickup.macro = macro
    window.pickup.icon:SetTexture(icon)
    window.pickup:Show()
    SetStatus(message)
end

local function SaveChanges(name, body)
    local saved, message = ns.UpdateMacro(editing, name, body)
    if not saved then
        SetStatus(message)
        return
    end
    db.recipes[RecipeKey(editing.name, editing.isCharacter)] = nil
    Remember(saved.name, saved.isCharacter, body)
    editing.name, editing.body = saved.name, saved.body
    window.editList:GenerateMenu()
    ShowSaved(saved, saved.icon, ns.L.updated)
end

local function Save()
    local name = strtrim(window.nameBox:GetText())
    local body = window.editor:GetText()
    if editing then
        SaveChanges(name, body)
        return
    end

    local index, message, reason = ns.SaveMacro(name, body,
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

    local isCharacter = ns.IsCharacterMacro(index)
    Remember(name, isCharacter, body)
    local _, icon = GetMacroInfo(index)
    ShowSaved({ name = name, body = body, isCharacter = isCharacter },
        selected and selected.icon or icon, ns.L.saved)
end

-- Volta a uma macro nova, saindo da edição se houver.
local function Reset()
    db.options = ns.DefaultOptions()
    selected = nil
    modifiers = {}
    command = ""
    nameTyped = false
    SetEditing(nil)
    window.nameBox:SetText("")
    window.commandBox:SetText("")
    RefreshSpellMenus()
    window.emotes:GenerateMenu()
    window.editList:GenerateMenu()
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

-- Linha extra antes da skill: digitada à mão ou escolhida na lista de emotes.
local function CreateCommandRow(f, y)
    local L = ns.L
    Label(f, L.command):SetPoint("TOPLEFT", MARGIN, y - 7)
    f.commandBox = Input(f, 250, ns.MAX_COMMAND)
    f.commandBox:SetPoint("TOPLEFT", MARGIN + 80, y - 2)
    Tooltip(f.commandBox, L.command, L.commandTip)
    f.emotes = Dropdown(f, SIDE_DROPDOWN, L.emotes)
    f.emotes:SetPoint("TOPRIGHT", -MARGIN, y - 1)
    return y - 28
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
    f.dropdown = Dropdown(f, WIDTH - MARGIN * 2 - 50, L.spellPlaceholder)
    f.dropdown:SetPoint("TOPLEFT", MARGIN + 50, y)
    y = y - 28

    -- Skills usadas com uma tecla segurada, lado a lado
    f.modifierDropdowns = {}
    for i, slot in ipairs(ns.MODIFIERS) do
        local x = MARGIN + (i - 1) * COLUMN
        Label(f, MODIFIER_LABELS[slot]):SetPoint("TOPLEFT", x, y - 6)
        f.modifierDropdowns[slot] = Dropdown(f, COLUMN - 48, L.noKeySpell)
        f.modifierDropdowns[slot]:SetPoint("TOPLEFT", x + 42, y)
    end
    y = y - 28

    local lowRanks = Checkbox(f, L.lowRanks, L.lowRanksTip,
        function(on)
            db.showLowRanks = on
            if not on then DropLowRanks() end
            RefreshSpellMenus()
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
        y = y - math.ceil(#section.options / COLUMNS) * ROW
        if section.id == "before" then y = CreateCommandRow(f, y) end
        y = y - 10
    end

    -- Nome e botões
    Label(f, L.name):SetPoint("TOPLEFT", MARGIN, y - 5)
    f.nameBox = Input(f, 140, ns.MAX_NAME)
    f.nameBox:SetPoint("TOPLEFT", MARGIN + 56, y)

    f.perCharacter = Checkbox(f, L.perCharacter, L.perCharacterTip,
        function(on) db.perCharacter = on end)
    f.perCharacter:SetPoint("TOPLEFT", MARGIN + 210, y + 1)
    f.perCharacter:SetChecked(db.perCharacter)
    y = y - 32

    f.create = Button(f, L.create, 120, Save)
    f.create:SetPoint("TOPLEFT", MARGIN, y)
    local selectText = Button(f, L.selectText, 130, function()
        f.editor:SetFocus()
        f.editor:HighlightText()
        SetStatus(L.textSelected)
    end)
    selectText:SetPoint("LEFT", f.create, "RIGHT", 6, 0)
    f.clear = Button(f, L.clear, 80, Reset)
    f.clear:SetPoint("LEFT", selectText, "RIGHT", 6, 0)
    f.editList = Dropdown(f, SIDE_DROPDOWN, L.editMacro)
    f.editList:SetPoint("TOPRIGHT", -MARGIN, y)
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
        local macro = ns.FindMacro(self.macro.name, self.macro.body, self.macro.isCharacter)
        if macro then PickupMacro(macro.index) end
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
    f.commandBox:SetScript("OnTextChanged", function(self, userInput)
        if not userInput then return end
        command = self:GetText()
        f.emotes:GenerateMenu()
        Regenerate()
    end)
    f.dropdown:SetupMenu(SpellMenu())
    for slot, dropdown in pairs(f.modifierDropdowns) do dropdown:SetupMenu(SpellMenu(slot)) end
    f.emotes:SetupMenu(EmoteMenu)
    f.editList:SetupMenu(MacroMenu)

    -- Skill nova, pet trocado ou macros alteradas com a janela aberta.
    f:RegisterEvent("SPELLS_CHANGED")
    f:RegisterEvent("UPDATE_MACROS")
    f:SetScript("OnEvent", function(self, event)
        if not self:IsShown() then return end
        if event == "UPDATE_MACROS" then
            self.editList:GenerateMenu()
        else
            RefreshSpellMenus()
        end
    end)
    f:HookScript("OnShow", function(self)
        RefreshSpellMenus()
        self.editList:GenerateMenu()
    end)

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
    db.options = ns.MergeOptions(db.options)
    db.recipes = db.recipes or {}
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
