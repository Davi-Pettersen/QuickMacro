-- Montagem do texto da macro e gravação no jogo. Nada aqui desenha interface.
local _, ns = ...

ns.MAX_BODY = 255
ns.MAX_NAME = 16

local QUESTION_MARK = 134400 -- com #showtooltip, este ícone passa a mostrar o da skill

local function HasUnit(o) return o.mouseover or o.focus end
local function FixedTarget(o) return o.cursor or o.player end
local function FiltersApply(o) return HasUnit(o) or not FixedTarget(o) end

-- A interface desenha uma checkbox por entrada, nesta ordem. Rótulos e explicações
-- ficam em Locales.lua, pelo id da seção e pela chave da opção.
-- excludes: opção desmarcada quando esta é marcada. enabled: quando a opção faz efeito.
ns.SECTIONS = {
    {
        id = "targets",
        options = {
            { key = "mouseover" },
            { key = "focus" },
            { key = "cursor", excludes = "player" },
            { key = "player", excludes = "cursor" },
            { key = "altSelf", enabled = function(o) return not o.player end },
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
              enabled = function(o) return HasUnit(o) or (FiltersApply(o) and (o.help or o.harm)) end },
        },
    },
    {
        id = "extras",
        options = {
            { key = "showtooltip", default = true },
            { key = "setFocus" },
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

-- Nome como o /cast espera: "Nome(Grau 2)" para um grau menor. Um nome que já termina em
-- parênteses precisa de um par vazio, senão o jogo lê o trecho como grau.
function ns.CastName(spell)
    if spell.rank then return spell.name .. "(" .. spell.rank .. ")" end
    if spell.name:sub(-1) == ")" then return spell.name .. "()" end
    return spell.name
end

local function CastConditions(o)
    local filters = {}
    if o.help then
        filters[#filters + 1] = "help"
    elseif o.harm then
        filters[#filters + 1] = "harm"
    end
    if o.nodead then filters[#filters + 1] = "nodead" end

    local function UnitClause(unit)
        local parts = { "@" .. unit }
        -- help e harm já exigem que a unidade exista.
        if not (o.help or o.harm) then parts[#parts + 1] = "exists" end
        for _, filter in ipairs(filters) do parts[#parts + 1] = filter end
        return "[" .. table.concat(parts, ",") .. "]"
    end

    local clauses = {}
    if o.altSelf and not o.player then clauses[#clauses + 1] = "[mod:alt,@player]" end
    if o.mouseover then clauses[#clauses + 1] = UnitClause("mouseover") end
    if o.focus then clauses[#clauses + 1] = UnitClause("focus") end

    -- @cursor e @player sempre valem, então encerram a lista.
    if o.cursor then
        clauses[#clauses + 1] = "[@cursor]"
    elseif o.player then
        clauses[#clauses + 1] = "[@player]"
    elseif not HasUnit(o) then
        if o.help or o.harm then
            clauses[#clauses + 1] = "[" .. table.concat(filters, ",") .. "]"
        elseif #clauses > 0 then
            clauses[#clauses + 1] = "[]"
        end
    elseif o.fallback then
        clauses[#clauses + 1] = "[]"
    end

    return table.concat(clauses)
end

-- spell = { name = string, rank = string ou nil } ou nil se nenhuma foi escolhida.
function ns.BuildMacro(o, spell)
    local lines = {}
    local function Add(line) lines[#lines + 1] = line end
    local castName = spell and ns.CastName(spell)

    if o.showtooltip then
        -- Sem nome, o #showtooltip segue o primeiro /use ou /cast, que seria o berloque.
        if castName and (o.trinket1 or o.trinket2) then
            Add("#showtooltip " .. castName)
        else
            Add("#showtooltip")
        end
    end
    -- Definir foco vem antes de tudo: com Shift, nada mais deve acontecer.
    if o.setFocus then
        Add("/focus [mod:shift,@mouseover,exists][mod:shift]")
        Add("/stopmacro [mod:shift]")
    end
    if o.nochannel then Add("/stopmacro [channeling]") end
    if o.dismount then Add("/dismount [mounted]") end
    if o.cancelform then Add("/cancelform") end
    if o.targetenemy then Add("/targetenemy [noharm][dead]") end
    if o.startattack then Add("/startattack") end
    if o.petattack then Add("/petattack") end
    if o.stopcasting then Add("/stopcasting") end
    if o.trinket1 then Add("/use 13") end
    if o.trinket2 then Add("/use 14") end
    if castName then
        if o.cancelaura then Add("/cancelaura " .. spell.name) end
        local conditions = CastConditions(o)
        if conditions ~= "" then conditions = conditions .. " " end
        Add("/cast " .. conditions .. castName)
    end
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

-- Retorna o índice da macro salva. Em caso de falha: nil, mensagem.
-- Se o nome já existe e overwrite é falso: nil, mensagem, "exists".
function ns.SaveMacro(name, body, spellIcon, perCharacter, overwrite)
    local L = ns.L
    if InCombatLockdown() then
        return nil, L.errorCombat
    end
    -- A janela do jogo regravaria o texto antigo por cima ao ser fechada.
    if MacroFrame and MacroFrame:IsShown() then
        return nil, L.errorMacroWindow
    end
    if name == "" then
        return nil, L.errorNoName
    end
    if body:match("^%s*$") then
        return nil, L.errorEmpty
    end
    if ns.Length(body) > ns.MAX_BODY then
        return nil, L.errorTooLong:format(ns.MAX_BODY)
    end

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
