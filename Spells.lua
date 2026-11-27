-- Leitura das skills do personagem (e do pet) no livro de feitiços.
local _, ns = ...

local function RankNumber(spell)
    return tonumber(spell.rank and spell.rank:match("%d+")) or 0
end

-- Por nome; o grau mais alto (sem rank) primeiro, depois os menores em ordem decrescente.
local function BySpell(a, b)
    if a.name ~= b.name then return a.name < b.name end
    if (a.rank == nil) ~= (b.rank == nil) then return a.rank == nil end
    return RankNumber(a) > RankNumber(b)
end

local function AddSpell(spells, seen, name, rank, icon)
    if not name or name == "" then return end
    local key = name .. "|" .. (rank or "")
    if seen[key] then return end
    seen[key] = true
    spells[#spells + 1] = { name = name, rank = rank, icon = icon, key = key }
end

-- Botões que abrem um leque de skills: lista as que o personagem conhece.
local function AddFlyout(spells, seen, flyoutID)
    if not (GetFlyoutInfo and GetFlyoutSlotInfo) then return end
    local _, _, slots = GetFlyoutInfo(flyoutID)
    for slot = 1, slots or 0 do
        local spellID, _, isKnown, name = GetFlyoutSlotInfo(flyoutID, slot)
        if isKnown then
            AddSpell(spells, seen, name, nil, C_Spell.GetSpellTexture(spellID))
        end
    end
end

local function ReadSlot(spells, seen, slot, bank, showLowRanks)
    local info = C_SpellBook.GetSpellBookItemInfo(slot, bank)
    if not info then return end

    local types = Enum.SpellBookItemType
    if info.itemType == types.Flyout then
        AddFlyout(spells, seen, info.actionID)
        return
    end
    -- No livro do pet, as habilidades podem vir como PetAction; comandos sem spellID ficam de fora.
    local isSpell = info.itemType == types.Spell
        or (bank == Enum.SpellBookSpellBank.Pet and info.itemType == types.PetAction and info.spellID ~= nil)
    if not isSpell or info.isPassive or info.isOffSpec then return end

    local rank
    if C_SpellBook.IsSpellBookItemLowRank and C_SpellBook.IsSpellBookItemLowRank(slot, bank) then
        if not showLowRanks or not info.subName or info.subName == "" then return end
        rank = info.subName
    end
    AddSpell(spells, seen, info.name, rank, info.iconID)
end

-- Retorna { { name = aba, spells = { {name, rank, icon, key}, ... } }, ... }
function ns.GetSpellGroups(showLowRanks)
    local groups, seen = {}, {}

    local function AddGroup(name, offset, count, bank)
        local spells = {}
        for slot = offset + 1, offset + count do
            ReadSlot(spells, seen, slot, bank, showLowRanks)
        end
        if #spells > 0 then
            table.sort(spells, BySpell)
            groups[#groups + 1] = { name = name, spells = spells }
        end
    end

    for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
        local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
        local offSpec = info and info.offSpecID and info.offSpecID ~= 0
        if info and not info.shouldHide and not info.isGuild and not offSpec then
            AddGroup(info.name, info.itemIndexOffset, info.numSpellBookItems, Enum.SpellBookSpellBank.Player)
        end
    end

    -- HasPetSpells não retorna nada quando não há pet.
    local petSpells = C_SpellBook.HasPetSpells and C_SpellBook.HasPetSpells()
    if petSpells and petSpells > 0 then
        AddGroup("Pet", 0, petSpells, Enum.SpellBookSpellBank.Pet)
    end

    return groups
end

-- Texto de uma skill na lista, com o ícone.
function ns.SpellLabel(spell)
    local label = spell.name
    if spell.rank then label = label .. " (" .. spell.rank .. ")" end
    if spell.icon then label = "|T" .. spell.icon .. ":16:16|t " .. label end
    return label
end
