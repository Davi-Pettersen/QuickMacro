-- Montagem do texto da macro e gravação no jogo. Nada aqui desenha interface.
local _, ns = ...

ns.MAX_BODY = 255
ns.MAX_NAME = 16
ns.MAX_COMMAND = 100

-- Teclas que podem ter uma skill própria, na ordem em que o /cast as testa.
ns.MODIFIERS = { "shift", "ctrl", "alt" }

ns.EMOTES = {
    "/wave", "/bow", "/salute", "/thank", "/hello", "/bye",
    "/cheer", "/dance", "/kiss", "/hug", "/laugh", "/point",
}

local QUESTION_MARK = 134400 -- com #showtooltip, este ícone passa a mostrar o da skill

local function HasUnit(o) return o.mouseover or o.focus end
local function FixedTarget(o) return o.cursor or o.player end
local function FiltersApply(o) return o.targetMouseover or HasUnit(o) or not FixedTarget(o) end

-- A interface desenha uma checkbox por entrada, nesta ordem. Rótulos e explicações
-- ficam em Locales.lua, pelo id da seção e pela chave da opção.
-- excludes: opção desmarcada quando esta é marcada. enabled(opções, skills por tecla):
-- quando a opção faz efeito.
ns.SECTIONS = {
    {
        id = "targets",
        options = {
            { key = "mouseover" },
            { key = "focus" },
            { key = "cursor", excludes = "player" },
            { key = "player", excludes = "cursor" },
            { key = "altSelf", enabled = function(o, modifiers) return not o.player and not modifiers.alt end },
            { key = "fallback", default = true,
              enabled = function(o) return HasUnit(o) and not FixedTarget(o) end },
        },
    },
    {
        id = "filters",
        options = {
            { key = "help", excludes = "harm", enabled = FiltersApply },
            { key = "harm", excludes = "help", enabled = FiltersApply },
            { key = "nodead", default = true,
              enabled = function(o)
                  return o.targetMouseover or HasUnit(o) or (FiltersApply(o) and (o.help or o.harm))
              end },
        },
    },
    {
        id = "before", -- a interface põe a caixa de comando logo abaixo destas opções
        options = {
            { key = "targetMouseover" },
            { key = "restoreTarget", enabled = function(o) return o.targetMouseover end },
        },
    },
    {
        id = "extras",
        options = {
            { key = "showtooltip", default = true },
            { key = "setFocus", enabled = function(_, modifiers) return not modifiers.shift end },
            { key = "stopcasting" },
            { key = "nochannel" },
            { key = "cancelaura" },
            { key = "clearerrors" },
            { key = "startattack" },
            { key = "targetenemy" },
            { key = "petattack" },
            { key = "trinket1" },
            { key = "trinket2" },
            { key = "dismount" },
            { key = "cancelform" },
        },
    },
}

function ns.DefaultOptions()
    local options = {}
    for _, section in ipairs(ns.SECTIONS) do
        for _, option in ipairs(section.options) do
            options[option.key] = option.default or false
        end
    end
    return options
end

-- Opções salvas sobre os padrões; chaves que não existem mais são ignoradas.
function ns.MergeOptions(saved)
    local options = ns.DefaultOptions()
    for key, value in pairs(saved or {}) do
        if options[key] ~= nil then options[key] = value end
    end
    return options
end

-- Nome como o /cast espera: "Nome(Grau 2)" para um grau menor. Um nome que já termina em
-- parênteses precisa de um par vazio, senão o jogo lê o trecho como grau.
function ns.CastName(spell)
    if spell.rank then return spell.name .. "(" .. spell.rank .. ")" end
    if spell.name:sub(-1) == ")" then return spell.name .. "()" end
    return spell.name
end

-- Linha livre do jogador (um emote, uma fala). Sem a barra, o jogo a diria no chat.
function ns.Command(text)
    text = (text or ""):match("^%s*(.-)%s*$")
    if text ~= "" and text:sub(1, 1) ~= "/" then text = "/" .. text end
    return text
end

local function Filters(o)
    local filters = {}
    if o.help then
        filters[#filters + 1] = "help"
    elseif o.harm then
        filters[#filters + 1] = "harm"
    end
    if o.nodead then filters[#filters + 1] = "nodead" end
    return filters
end

-- "[@unidade,...]" com os filtros marcados.
local function UnitClause(o, unit)
    local parts = { "@" .. unit }
    -- help e harm já exigem que a unidade exista.
    if not (o.help or o.harm) then parts[#parts + 1] = "exists" end
    for _, filter in ipairs(Filters(o)) do parts[#parts + 1] = filter end
    return "[" .. table.concat(parts, ",") .. "]"
end

-- Condições de alvo do /cast, em ordem de prioridade. Valem para todas as skills.
local function CastClauses(o, modifiers)
    local clauses = {}
    -- Uma skill própria no Alt tem precedência sobre "Alt: em mim".
    if o.altSelf and not o.player and not modifiers.alt then clauses[#clauses + 1] = "[mod:alt,@player]" end
    if o.mouseover then clauses[#clauses + 1] = UnitClause(o, "mouseover") end
    if o.focus then clauses[#clauses + 1] = UnitClause(o, "focus") end

    -- @cursor e @player sempre valem, então encerram a lista.
    if o.cursor then
        clauses[#clauses + 1] = "[@cursor]"
    elseif o.player then
        clauses[#clauses + 1] = "[@player]"
    elseif not HasUnit(o) then
        if o.help or o.harm then
            clauses[#clauses + 1] = "[" .. table.concat(Filters(o), ",") .. "]"
        elseif #clauses > 0 then
            clauses[#clauses + 1] = "[]"
        end
    elseif o.fallback then
        clauses[#clauses + 1] = "[]"
    end

    return clauses
end

-- Acrescenta a tecla a cada condição: "[@focus,harm]" vira "[mod:shift,@focus,harm]".
local function WithModifier(clauses, key)
    local modifier = "mod:" .. key
    if #clauses == 0 then return "[" .. modifier .. "]" end
    local result = {}
    for i, clause in ipairs(clauses) do
        local conditions = clause:sub(2, -2)
        if conditions ~= "" then conditions = "," .. conditions end
        result[i] = "[" .. modifier .. conditions .. "]"
    end
    return table.concat(result)
end

-- spell = skill usada sem tecla: { name = string, rank = string ou nil }, ou nil.
-- command = linha extra digitada pelo jogador, ou nil.
-- modifiers = { shift = skill, ctrl = skill, alt = skill }, todas opcionais.
function ns.BuildMacro(o, spell, command, modifiers)
    modifiers = modifiers or {}
    local lines = {}
    local function Add(line) lines[#lines + 1] = line end
    local extra = ns.Command(command)
    local targetClause = o.targetMouseover and UnitClause(o, "mouseover")

    -- Uma parte do /cast para cada tecla com skill e, por último, a skill sem tecla.
    local clauses = CastClauses(o, modifiers)
    local casts, tooltip, notHeld = {}, {}, {}
    for _, key in ipairs(ns.MODIFIERS) do
        if modifiers[key] then
            local name = ns.CastName(modifiers[key])
            casts[#casts + 1] = WithModifier(clauses, key) .. " " .. name
            tooltip[#tooltip + 1] = "[mod:" .. key .. "] " .. name
            notHeld[#notHeld + 1] = "nomod:" .. key
        end
    end
    if spell then
        local name = ns.CastName(spell)
        local conditions = table.concat(clauses)
        if conditions ~= "" then conditions = conditions .. " " end
        casts[#casts + 1] = conditions .. name
        tooltip[#tooltip + 1] = name
    end

    -- Uma macro só de alvo ou de emote não tem o que mostrar no #showtooltip.
    local usesSomething = #casts > 0 or o.trinket1 or o.trinket2
    if o.showtooltip and (usesSomething or not (targetClause or extra ~= "")) then
        -- Sem nome, o #showtooltip segue o primeiro /use ou /cast, que seria o berloque.
        if #casts > 0 and (o.trinket1 or o.trinket2) then
            Add("#showtooltip " .. table.concat(tooltip, "; "))
        else
            Add("#showtooltip")
        end
    end
    -- Definir foco vem antes de tudo: com Shift, nada mais deve acontecer.
    -- Uma skill própria no Shift tem precedência.
    if o.setFocus and not modifiers.shift then
        Add("/focus [mod:shift,@mouseover,exists][mod:shift]")
        Add("/stopmacro [mod:shift]")
    end
    if o.nochannel then Add("/stopmacro [channeling]") end
    if o.dismount then Add("/dismount [mounted]") end
    if o.cancelform then Add("/cancelform") end
    if o.targetenemy then Add("/targetenemy [noharm][dead]") end
    -- O alvo vem antes do comando: emotes vão para o alvo atual, não para o mouseover.
    if targetClause then Add("/target " .. targetClause) end
    if extra ~= "" then Add(extra) end
    if o.startattack then Add("/startattack") end
    if o.petattack then Add("/petattack") end
    if o.stopcasting then Add("/stopcasting") end
    if o.trinket1 then Add("/use 13") end
    if o.trinket2 then Add("/use 14") end
    if spell and o.cancelaura then
        -- Com outra tecla segurada, a skill sem tecla não é usada nem cancelada.
        local condition = ""
        if #notHeld > 0 then condition = "[" .. table.concat(notHeld, ",") .. "] " end
        Add("/cancelaura " .. condition .. spell.name)
    end
    if #casts > 0 then Add("/cast " .. table.concat(casts, "; ")) end
    -- Mesma condição do /target: se o alvo não foi trocado, não há o que restaurar.
    if targetClause and o.restoreTarget then Add("/targetlasttarget " .. targetClause) end
    if o.clearerrors then Add("/run UIErrorsFrame:Clear()") end

    return table.concat(lines, "\n")
end

-- Os limites do jogo contam caracteres, não bytes, e nomes em português têm acentos.
function ns.Length(text)
    local _, continuationBytes = text:gsub("[\128-\191]", "")
    return #text - continuationBytes
end

function ns.Truncate(text, max)
    local count = 0
    for position in text:gmatch("()[%z\1-\127\194-\244][\128-\191]*") do
        count = count + 1
        if count > max then return text:sub(1, position - 1) end
    end
    return text
end

-- Macros da conta ocupam os primeiros índices; as do personagem vêm depois desse limite.
local function MaxAccountMacros()
    local constants = Constants and Constants.MacroConsts
    return constants and constants.MAX_ACCOUNT_MACROS or MAX_ACCOUNT_MACROS or 120
end

function ns.IsCharacterMacro(index)
    return index > MaxAccountMacros()
end

-- O jogo pode devolver o texto com uma quebra de linha a mais no fim.
function ns.SameBody(a, b)
    return a:gsub("%s+$", "") == b:gsub("%s+$", "")
end

-- Duas listas de { index, name, icon, body, isCharacter }: da conta e do personagem.
function ns.ListMacros()
    local accountCount, characterCount = GetNumMacros()
    local function Range(first, count, isCharacter)
        local macros = {}
        for index = first, first + (count or 0) - 1 do
            local name, icon, body = GetMacroInfo(index)
            if name then
                macros[#macros + 1] = {
                    index = index, name = name, icon = icon, body = body or "", isCharacter = isCharacter,
                }
            end
        end
        return macros
    end
    return Range(1, accountCount, false), Range(MaxAccountMacros() + 1, characterCount, true)
end

-- Os índices mudam quando macros são criadas ou apagadas: reencontra por nome e texto.
function ns.FindMacro(name, body, isCharacter)
    local account, character = ns.ListMacros()
    for _, macro in ipairs(isCharacter and character or account) do
        if macro.name == name and ns.SameBody(macro.body, body) then return macro end
    end
end

-- Mensagem do que impede salvar, ou nil.
local function Problem(name, body)
    local L = ns.L
    if InCombatLockdown() then return L.errorCombat end
    -- A janela do jogo regravaria o texto antigo por cima ao ser fechada.
    if MacroFrame and MacroFrame:IsShown() then return L.errorMacroWindow end
    if name == "" then return L.errorNoName end
    if body:match("^%s*$") then return L.errorEmpty end
    if ns.Length(body) > ns.MAX_BODY then return L.errorTooLong:format(ns.MAX_BODY) end
end

-- Cria uma macro (ou, com overwrite, troca a de mesmo nome). Retorna o índice.
-- Em caso de falha: nil, mensagem. Se o nome já existe: nil, mensagem, "exists".
function ns.SaveMacro(name, body, spellIcon, perCharacter, overwrite)
    local L = ns.L
    local problem = Problem(name, body)
    if problem then return nil, problem end

    local icon = QUESTION_MARK
    if not body:find("#show", 1, true) then icon = spellIcon or QUESTION_MARK end

    local ok
    local existing = GetMacroIndexByName(name)
    if existing and existing > 0 then
        if not overwrite then
            return nil, L.errorExists:format(name), "exists"
        end
        ok = pcall(EditMacro, existing, name, icon, body)
    else
        ok = pcall(CreateMacro, name, icon, body, perCharacter and true or false)
    end

    local index = GetMacroIndexByName(name)
    if not ok or not index or index == 0 then
        return nil, L.errorRefused
    end
    return index
end

-- Troca nome e texto de uma macro existente (original = { name, body, isCharacter }).
-- Retorna a macro como ficou no jogo, ou nil e uma mensagem.
function ns.UpdateMacro(original, name, body)
    local L = ns.L
    local problem = Problem(name, body)
    if problem then return nil, problem end

    local macro = ns.FindMacro(original.name, original.body, original.isCharacter)
    if not macro then return nil, L.errorMacroGone end
    if name ~= original.name then
        local other = GetMacroIndexByName(name)
        if other and other > 0 and other ~= macro.index then
            return nil, L.errorNameTaken:format(name)
        end
    end

    -- Sem ícone, o jogo mantém o atual, inclusive o que muda conforme a skill.
    local ok = pcall(EditMacro, macro.index, name, nil, body)
    local saved = ok and ns.FindMacro(name, body, original.isCharacter)
    if not saved then return nil, L.errorRefused end
    return saved
end
