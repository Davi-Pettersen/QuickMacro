-- Textos da interface: português quando o cliente do jogo está em português, inglês nos demais.
-- As linhas geradas na macro não passam por aqui: os comandos são iguais em qualquer idioma.
local _, ns = ...

local enUS = {
    languageName = "English",
    languageSet = "Language set to %s. Type /reload to apply.",

    macro = "Macro:",
    spell = "Spell:",
    spellPlaceholder = "Choose a spell",
    noSpells = "No spells found",
    lowRanks = "Show lower ranks",
    lowRanksTip = "Also lists the lower ranks of your spells, to spend less mana.",
    name = "Name:",
    perCharacter = "This character only",
    perCharacterTip = "Checked: saved to this character's macros. Unchecked: to the account-wide macros.",
    create = "Create macro",
    replace = "Replace",
    selectText = "Select text",
    clear = "Clear",

    pickSpell = "Choose a spell from the list to build the /cast line.",
    textSelected = "Text selected. Press Ctrl+C to copy.",
    saved = "|cff33ff99Macro saved!|r Drag the icon on the right to your action bar.",
    editedByHand = "Text edited by hand. Changing an option or the spell rebuilds it.",
    combatMove = "Leave combat to move macros.",

    errorCombat = "Leave combat to save macros.",
    errorMacroWindow = "Close the game's Macro window and try again.",
    errorNoName = "Give the macro a name.",
    errorEmpty = "The macro is empty.",
    errorTooLong = "The macro is over %d characters. Untick an option.",
    errorExists = "A macro named \"%s\" already exists. Click Replace to overwrite its text.",
    errorRefused = "The game did not save the macro. Check for a free slot in the Macro window.",

    sections = {
        targets = "Target (priority: mouseover > focus > the rest)",
        filters = "Filters",
        extras = "Extras",
    },
    -- chave da opção = { rótulo, explicação }
    options = {
        mouseover = { "Mouseover", "Casts on whoever is under your mouse (@mouseover)." },
        focus = { "Focus (@focus)", "Casts on your focus target without changing your current target." },
        cursor = { "At cursor (@cursor)", "Ground-targeted area spells land right where your mouse is." },
        player = { "On me (@player)", "Always casts on yourself." },
        altSelf = { "Alt: on me", "Hold Alt to cast on yourself." },
        fallback = { "Else current target", "Without a valid mouseover or focus, casts on your current target." },
        help = { "Allies only (help)", "The condition only matches friendly units. Use for heals and buffs." },
        harm = { "Enemies only (harm)", "The condition only matches hostile units. Use for attacks." },
        nodead = { "Ignore dead", "Skips dead units (nodead). Untick for resurrection spells." },
        showtooltip = { "#showtooltip", "The macro button shows the spell's icon and description." },
        setFocus = { "Shift: set focus", "Hold Shift to set mouseover (or target) as focus, without casting." },
        stopcasting = { "Stop current cast", "Interrupts what you are casting before using the spell (/stopcasting)." },
        nochannel = { "Keep channeling", "While you are channeling, pressing the macro does nothing." },
        cancelaura = { "Cancel the aura", "Removes the spell's own effect first. Works as an on/off toggle." },
        clearerrors = { "Hide errors", "Clears the red error messages after the macro runs." },
        startattack = { "Auto attack", "Starts auto attack (/startattack)." },
        targetenemy = { "Find an enemy", "Without a living enemy selected, targets a nearby one (/targetenemy)." },
        petattack = { "Pet attack", "Sends your pet to attack your target (/petattack)." },
        trinket1 = { "Use trinket 1", "Uses the trinket in the first slot (/use 13)." },
        trinket2 = { "Use trinket 2", "Uses the trinket in the second slot (/use 14)." },
        dismount = { "Dismount", "Gets off your mount before using the spell." },
        cancelform = { "Cancel form", "Leaves your current form, such as a druid form (/cancelform)." },
    },
}

local ptBR = {
    languageName = "Português",
    languageSet = "Idioma definido como %s. Digite /reload para aplicar.",

    macro = "Macro:",
    spell = "Skill:",
    spellPlaceholder = "Escolha uma skill",
    noSpells = "Nenhuma skill encontrada",
    lowRanks = "Mostrar graus anteriores",
    lowRanksTip = "Inclui na lista os graus menores das skills, para gastar menos mana.",
    name = "Nome:",
    perCharacter = "Só deste personagem",
    perCharacterTip = "Marcado: salva nas macros do personagem. Desmarcado: nas macros gerais da conta.",
    create = "Criar macro",
    replace = "Substituir",
    selectText = "Selecionar texto",
    clear = "Limpar",

    pickSpell = "Escolha uma skill na lista para montar a linha /cast.",
    textSelected = "Texto selecionado. Aperte Ctrl+C para copiar.",
    saved = "|cff33ff99Macro salva!|r Arraste o ícone ao lado para a sua barra de ações.",
    editedByHand = "Texto editado à mão. Mudar uma opção ou a skill refaz o texto.",
    combatMove = "Saia do combate para mover macros.",

    errorCombat = "Saia do combate para salvar macros.",
    errorMacroWindow = "Feche a janela de Macros do jogo e tente de novo.",
    errorNoName = "Dê um nome para a macro.",
    errorEmpty = "A macro está vazia.",
    errorTooLong = "A macro passou de %d caracteres. Desmarque alguma opção.",
    errorExists = "Já existe uma macro \"%s\". Clique em Substituir para trocar o texto dela.",
    errorRefused = "O jogo não salvou a macro. Veja se há um espaço livre na janela de Macros.",

    sections = {
        targets = "Alvo (prioridade: mouseover > foco > o resto)",
        filters = "Filtros",
        extras = "Extras",
    },
    options = {
        mouseover = { "Mouseover", "Usa a skill em quem estiver embaixo do mouse (@mouseover)." },
        focus = { "Foco (@focus)", "Usa a skill no seu alvo de foco, sem trocar o alvo atual." },
        cursor = { "No cursor (@cursor)", "Skills de área no chão caem direto na posição do mouse." },
        player = { "Em mim (@player)", "Usa a skill sempre em você." },
        altSelf = { "Alt: em mim", "Segurando Alt, a skill é usada em você." },
        fallback = { "Senão, alvo atual", "Se não houver mouseover ou foco válido, usa no alvo atual." },
        help = { "Só aliados (help)", "A condição só vale para unidades aliadas. Use em curas e buffs." },
        harm = { "Só inimigos (harm)", "A condição só vale para unidades inimigas. Use em ataques." },
        nodead = { "Ignorar mortos", "Pula unidades mortas (nodead). Desmarque para skills de ressuscitar." },
        showtooltip = { "#showtooltip", "O botão da macro mostra o ícone e a descrição da skill." },
        setFocus = { "Shift: definir foco", "Segurando Shift, marca o mouseover (ou o alvo) como foco e não usa a skill." },
        stopcasting = { "Parar cast atual", "Interrompe o que você está conjurando antes de usar a skill (/stopcasting)." },
        nochannel = { "Não cortar canalização", "Enquanto você canaliza, apertar a macro não faz nada." },
        cancelaura = { "Cancelar a aura", "Remove o efeito da própria skill antes de usar. Serve para ligar e desligar." },
        clearerrors = { "Esconder erros", "Limpa as mensagens vermelhas de erro depois de usar a macro." },
        startattack = { "Ataque automático", "Liga o ataque automático (/startattack)." },
        targetenemy = { "Buscar inimigo", "Sem um inimigo vivo selecionado, seleciona um próximo (/targetenemy)." },
        petattack = { "Pet atacar", "Manda o pet atacar o seu alvo (/petattack)." },
        trinket1 = { "Usar berloque 1", "Usa o berloque do primeiro espaço (/use 13)." },
        trinket2 = { "Usar berloque 2", "Usa o berloque do segundo espaço (/use 14)." },
        dismount = { "Desmontar", "Desce da montaria antes de usar a skill." },
        cancelform = { "Sair da forma", "Cancela a forma atual, por exemplo de druida (/cancelform)." },
    },
}

-- choice: "pt" ou "en" para forçar um idioma; nil segue o cliente do jogo.
function ns.GetStrings(choice)
    if choice == "pt" then return ptBR end
    if choice == "en" then return enUS end
    if GetLocale():sub(1, 2) == "pt" then return ptBR end
    return enUS
end

-- Vale até as configurações salvas serem carregadas.
ns.L = ns.GetStrings()
