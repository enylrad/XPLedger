--[[----------------------------------------------------------------------------
    XPLedger - Welcome
    The window that who opens the addon for the first time sees once: four cards
    to choose which pet goes along, or none, the language it speaks, and the
    style of the interface. /xpl welcome opens it again.

    settings.pet.asked says that the player answered. To close it with Escape is
    an answer too: no pet, and the style that there was.

    A style shows at once, in this window and in the rest, while nothing else has
    been drawn (see UI\Theme.lua). After that it waits for a reload, which is when
    the player starts. There is a window for each style that has been seen.
------------------------------------------------------------------------------]]

local _, ns = ...

local Welcome = ns:NewModule("Welcome")
Welcome.windows = {} -- by style
local Theme = ns.Theme
local PetSprite = ns.PetSprite
local SetButtonSize = ns.ChoiceMotion.SetButtonSize

local NO_PET = "none" -- the choice of the last card
local UNFILTERED = "void" -- the pet with a voice without a filter

local SHOW_DELAY = 3 -- seconds after login
local ACT_TIME = 2.2 -- seconds that a pet waves or celebrates, and its bubble stays

local PADDING = 20
local TITLE_Y, LEAD_Y = -20, -50
local LEAD_WIDTH = 460
local CARDS_Y = -96
local CARD_WIDTH, CARD_GAP = 160, 10
local CARD_PADDING = 8
local PICTURE_Y, PICTURE_SCALE = -12, 4
local PICTURE_SIZE = PetSprite.SIZE * PICTURE_SCALE
local NAME_GAP, KIND_GAP, LINE_GAP = 8, 3, 6
local CHECK_GAP, CHECK_HEIGHT = 6, 26
local BUBBLE_Y = -20 -- from the top of the picture, where the heads are
local CHOSEN_LINE = 2 -- width of the line around what is chosen
local MARK_LEVEL = 1 -- frame levels of that line over the cards
local ASK_GAP, ANSWER_GAP = 14, 6 -- over a question, and between it and what answers it
local LANGUAGE_HEIGHT, LANGUAGE_PADDING, LANGUAGE_GAP = 24, 10, 5
local LOOK_HEIGHT, LOOK_PADDING = 50, 10
local LOOK_LINE = 2 -- between the name of a style and what it is
local NOTE_GAP, BUTTON_GAP = 12, 12
local BUTTON_WIDTH, BUTTON_HEIGHT = 220, 28
local DISABLED_ALPHA = 0.5

-- What the small bars of the samples say.
local SAMPLE = { level = 21, seconds = 6480, progress = 0.36 }

--------------------------------------------------------------------------------
-- Cards
--------------------------------------------------------------------------------

--- Creates the motion of some choices that will be inside `parent`, with the mark of the one that is chosen.
local function CreateChoiceMotion(parent)
    local mark = CreateFrame("Frame", nil, parent)
    Theme:CreateTexture(mark, Theme.colors.selection, "BACKGROUND"):SetAllPoints()
    for _, side in ipairs({
        { "TOPLEFT", "TOPRIGHT", "SetHeight" },
        { "BOTTOMLEFT", "BOTTOMRIGHT", "SetHeight" },
        { "TOPLEFT", "BOTTOMLEFT", "SetWidth" },
        { "TOPRIGHT", "BOTTOMRIGHT", "SetWidth" },
    }) do
        local from, to, resize = unpack(side)
        local line = Theme:CreateTexture(mark, Theme.colors.accent, "BORDER")
        line:SetPoint(from)
        line:SetPoint(to)
        line[resize](line, CHOSEN_LINE)
    end
    return ns.ChoiceMotion.New(parent, mark)
end

local function CreateWrappedText(card, role, above, gap)
    local text = Theme:CreateText(card, role, "CENTER")
    text:SetPoint("TOP", above, "BOTTOM", 0, -gap)
    text:SetWidth(CARD_WIDTH - 2 * CARD_PADDING)
    text:SetWordWrap(true)
    return text
end

--- Creates something to choose, empty, with its light.
local function CreateChoice(motion, choice, onClick)
    local card = Theme:CreateCard(motion.parent, "Button")
    card.choice = choice
    card.light = CreateFrame("Frame", nil, card)
    card.light:SetAllPoints()
    Theme:AddRowLight(card.light)
    card:SetScript("OnClick", onClick)
    motion:Add(card)
    motion.mark:SetFrameLevel(card:GetFrameLevel() + MARK_LEVEL)
    return card
end

--- Creates a card without its picture.
local function CreateCard(motion, choice)
    local card = CreateChoice(motion, choice, function()
        Welcome:Choose(choice)
    end)
    card.picture = CreateFrame("Frame", nil, card)
    card.picture:SetSize(PICTURE_SIZE, PICTURE_SIZE)
    card.picture:SetPoint("TOP", 0, PICTURE_Y)

    card.name = CreateWrappedText(card, "title", card.picture, NAME_GAP)
    local accent = Theme.colors.accent
    card.name:SetTextColor(accent[1], accent[2], accent[3])
    card.kind = CreateWrappedText(card, "muted", card.name, KIND_GAP)
    Theme:SetLocalizedText(card.kind, "WELCOME_KIND_" .. choice)
    card.line = CreateWrappedText(card, "normal", card.kind, LINE_GAP)
    Theme:SetLocalizedText(card.line, "WELCOME_ABOUT_" .. choice)
    return card
end

local function CreatePetCard(motion, species)
    local card = CreateCard(motion, species)
    card.sprite = PetSprite.Create(card.picture)
    card.sprite:SetSpecies(species)
    card.speech = ns.Pet.CreateSpeech(card)
    card.speech:SetPoint("BOTTOM", card.picture, "TOP", 0, BUBBLE_Y)
    card:HookScript("OnEnter", function()
        Welcome.Act(card, "wave", "WELCOME_HELLO_")
    end)
    return card
end

--- Creates a bar with made-up figures. What its experience bar shows is for ShowSamples, as it needs its width.
local function CreateSampleBar(parent)
    local bar = ns.Bar.CreateBox(parent, "Frame")
    bar.levelText:SetText(SAMPLE.level)
    bar.timeText:SetText(ns.FormatDuration(SAMPLE.seconds))
    bar.percentText:SetText(("%.1f%%"):format(SAMPLE.progress * 100))
    return bar
end

local function CreateBarCard(motion)
    local card = CreateCard(motion, NO_PET)
    card.bar = CreateSampleBar(card.picture)
    card.bar:SetPoint("CENTER")
    return card
end

--- Creates what chooses a style, with the bar as it is in that one.
local function CreateLook(motion, style)
    local look = CreateChoice(motion, style, function()
        Welcome:ChooseStyle(style)
    end)
    look.bar = Theme:DrawIn(style, function()
        return CreateSampleBar(look)
    end)
    look.bar:SetPoint("LEFT", LOOK_PADDING, 0)
    look.name = Theme:CreateText(look, "accent")
    look.name:SetPoint("BOTTOMLEFT", look.bar, "RIGHT", LOOK_PADDING, LOOK_LINE / 2)
    look.name:SetPoint("RIGHT", -LOOK_PADDING, 0)
    Theme:SetLocalizedText(look.name, "WELCOME_STYLE_" .. style)
    look.line = Theme:CreateText(look, "muted")
    look.line:SetPoint("TOPLEFT", look.bar, "RIGHT", LOOK_PADDING, -LOOK_LINE / 2)
    look.line:SetPoint("RIGHT", -LOOK_PADDING, 0)
    Theme:SetLocalizedText(look.line, "WELCOME_STYLE_ABOUT_" .. style)
    return look
end

--- Creates the button of a language, without its name.
local function CreateLanguage(motion, locale)
    local button = CreateChoice(motion, locale, function()
        Welcome:ChooseLanguage(locale)
    end)
    button.name = Theme:CreateText(button, "normal", "CENTER")
    button.name:SetPoint("CENTER")
    return button
end

--- Creates the box of the voice without a filter. To tick it chooses the pet too, which answers with that voice.
local function CreateUnfilteredCheck(motion, card)
    local check = Theme:CreateCheckbox(card, "WELCOME_UNFILTERED", function()
        return Welcome.isUnfiltered
    end, function(isUnfiltered)
        Welcome.isUnfiltered = isUnfiltered
        Welcome:Choose(UNFILTERED)
    end)
    check:HookScript("OnEnter", function()
        motion:Point(card, true)
        GameTooltip:SetOwner(check, "ANCHOR_RIGHT")
        GameTooltip:SetText(ns.L["OPT_PET_HARSH"], 1, 1, 1)
        GameTooltip:AddLine(ns.L["OPT_PET_HARSH_DESC"], nil, nil, nil, true)
        GameTooltip:Show()
    end)
    check:HookScript("OnLeave", function()
        motion:Point(card, false)
        Theme.HideTooltip()
    end)
    return check
end

--- Plays an animation of the pet of a card once, with the text of its bubble.
function Welcome.Act(card, animation, prefix)
    local isHarsh = card.choice == UNFILTERED and Welcome.isUnfiltered
    card.sprite:SetAnimation(animation, true)
    local locale = ns.PetTalk:HasWords(card.choice) and Welcome.locale or "auto"
    card.speech:Say(ns.GetTextIn(locale, prefix .. card.choice .. (isHarsh and "_harsh" or "")))
    card.timeLeft = ACT_TIME
end

local function UpdateCard(card, elapsed)
    card.sprite:Update(elapsed)
    if not card.timeLeft then
        return
    end
    card.timeLeft = card.timeLeft - elapsed
    if card.timeLeft <= 0 then
        card.timeLeft = nil
        card.sprite:SetAnimation("idle")
        card.speech:Hide()
    end
end

--------------------------------------------------------------------------------
-- Window
--------------------------------------------------------------------------------

--- Returns what is written on a card: the name of a pet, as it is in the language chosen for it, or that there is none.
function Welcome:GetName(choice)
    return ns.GetTextIn(choice == NO_PET and "auto" or self.locale, "WELCOME_NAME_" .. choice)
end

function Welcome:GetStartText()
    if not self.choice then
        return ns.L["WELCOME_CHOOSE"]
    elseif self.choice == NO_PET then
        return ns.L["WELCOME_START_ALONE"]
    end
    return ns.L["WELCOME_START"]:format(self:GetName(self.choice))
end

--- Returns the name of a language. Without one of its own the pet speaks the one of the addon, and who has not chosen
--- that one either only knows the one of the game.
local function GetLanguageName(locale)
    if locale ~= "auto" then
        return ns.L["LANGUAGE_" .. locale]
    end
    return ns.L[ns.settings.locale == "auto" and "WELCOME_LANGUAGE_GAME" or "WELCOME_LANGUAGE_ADDON"]
end

--- Returns true while the language means something: every pet has its name in it, also the one without words.
function Welcome:HasLanguage()
    return self.choice ~= NO_PET
end

--- Returns what is written over the button, and its color.
function Welcome:GetNote()
    if self:NeedsReload() then
        return ns.L["WELCOME_RELOAD"], Theme.colors.warning
    end
    return ns.L["WELCOME_LATER"], Theme.colors.muted
end

--- Creates the texts, the cards and the rest of what the window has. Returns them, with the window as `frame`.
function Welcome:CreateWindow()
    local frame = Theme:CreateBox(UIParent, "Frame", "XPLedgerWelcome")
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:Hide()
    local window = { frame = frame, cards = {}, languages = {}, looks = {} }

    local title = Theme:CreateText(frame, "level", "CENTER")
    title:SetPoint("TOP", 0, TITLE_Y)
    Theme:SetLocalizedText(title, "WELCOME_TITLE")
    local lead = Theme:CreateText(frame, "normal", "CENTER")
    lead:SetPoint("TOP", 0, LEAD_Y)
    lead:SetWidth(LEAD_WIDTH)
    lead:SetWordWrap(true)
    Theme:SetLocalizedText(lead, "WELCOME_LEAD")

    local cards, looks = window.cards, window.looks
    local cardMotion = CreateChoiceMotion(frame)
    for _, species in ipairs(ns.Preferences:GetChoices("pet.species")) do
        cards[#cards + 1] = CreatePetCard(cardMotion, species)
        if species == UNFILTERED then
            window.unfiltered = cards[#cards]
            window.check = CreateUnfilteredCheck(cardMotion, window.unfiltered)
        end
    end
    cards[#cards + 1] = CreateBarCard(cardMotion)
    for i, card in ipairs(cards) do
        card.slot:SetPoint("TOPLEFT", PADDING + (i - 1) * (CARD_WIDTH + CARD_GAP), CARDS_Y)
    end

    window.askLanguage = Theme:CreateText(frame, "accent", "CENTER")
    Theme:SetLocalizedText(window.askLanguage, "WELCOME_LANGUAGE")
    window.languageRow = CreateFrame("Frame", nil, frame)
    window.languageRow:SetHeight(LANGUAGE_HEIGHT)
    local languageMotion = CreateChoiceMotion(window.languageRow)
    for i, locale in ipairs(ns.Preferences:GetChoices("pet.locale")) do
        local button = CreateLanguage(languageMotion, locale)
        if i == 1 then
            button.slot:SetPoint("LEFT")
        else
            button.slot:SetPoint("LEFT", window.languages[i - 1].slot, "RIGHT", LANGUAGE_GAP, 0)
        end
        window.languages[i] = button
    end

    window.askStyle = Theme:CreateText(frame, "accent", "CENTER")
    Theme:SetLocalizedText(window.askStyle, "WELCOME_STYLE")
    local lookMotion = CreateChoiceMotion(frame)
    for _, style in ipairs(ns.Preferences:GetChoices("style")) do
        looks[#looks + 1] = CreateLook(lookMotion, style)
    end
    window.note = Theme:CreateText(frame, "muted", "CENTER")
    window.start = Theme:CreateButton(
        frame,
        function()
            return self:GetStartText()
        end,
        BUTTON_WIDTH,
        BUTTON_HEIGHT,
        function()
            self:Start()
        end
    )
    local startMotion = ns.ChoiceMotion.New(frame)
    startMotion:Add(window.start)
    SetButtonSize(window.start, BUTTON_WIDTH, BUTTON_HEIGHT)
    window.motions = { cards = cardMotion, languages = languageMotion, looks = lookMotion, start = startMotion }

    frame:SetScript("OnUpdate", function(_, elapsed)
        for _, card in ipairs(cards) do
            if card.sprite then
                UpdateCard(card, elapsed)
            end
        end
    end)
    window.motion = ns.WindowMotion.New(frame, function(drop)
        frame:ClearAllPoints()
        frame:SetPoint("CENTER", 0, -drop)
    end)
    return window
end

--- Takes the window of the style of now. It goes in the place of the one that was open, if there was one.
function Welcome:UseWindow()
    local last = self.window
    local window = self.windows[Theme.style] or self:CreateWindow()
    self.windows[Theme.style], self.window = window, window
    if not last or last == window then
        return
    end
    local wasOpen = last.motion.isOpen
    last.motion:Close()
    last.frame:Hide()
    if wasOpen then
        self:ApplySize()
        window.motion:Open()
        window.motion:Finish()
        self:ShowSamples()
    end
end

--- Writes the names of the languages, and gives each button the width of its own.
function Welcome:SizeLanguages()
    local total = -LANGUAGE_GAP
    for _, button in ipairs(self.window.languages) do
        button.name:SetText(GetLanguageName(button.choice))
        local width = button.name:GetStringWidth() + 2 * LANGUAGE_PADDING
        SetButtonSize(button, width, LANGUAGE_HEIGHT)
        total = total + width + LANGUAGE_GAP
    end
    self.window.languageRow:SetWidth(total)
end

--- Writes the names of the pets, and gives the window the height that its texts need in this language and font.
function Welcome:ApplySize()
    local window = self.window
    local tallest = 0
    for _, card in ipairs(window.cards) do
        card.name:SetText(self:GetName(card.choice))
        local height = card.name:GetStringHeight() + card.kind:GetStringHeight() + card.line:GetStringHeight()
        if card == window.unfiltered then
            height = height + CHECK_GAP + CHECK_HEIGHT
        end
        tallest = math.max(tallest, height)
    end
    local check, line = window.check, window.unfiltered.line
    check:ClearAllPoints()
    check:SetPoint("TOP", line, "BOTTOM", -check.label:GetStringWidth() / 2, -CHECK_GAP)
    local cardHeight = -PICTURE_Y + PICTURE_SIZE + NAME_GAP + KIND_GAP + LINE_GAP + tallest + CARD_PADDING
    for _, card in ipairs(window.cards) do
        SetButtonSize(card, CARD_WIDTH, cardHeight)
    end

    local width = #window.cards * (CARD_WIDTH + CARD_GAP) - CARD_GAP
    local y = CARDS_Y - cardHeight - ASK_GAP
    self:SizeLanguages()
    window.askLanguage:SetPoint("TOP", 0, y)
    y = y - window.askLanguage:GetStringHeight() - ANSWER_GAP
    window.languageRow:SetPoint("TOP", 0, y)
    y = y - LANGUAGE_HEIGHT - ASK_GAP
    window.askStyle:SetPoint("TOP", 0, y)
    y = y - window.askStyle:GetStringHeight() - ANSWER_GAP
    local lookWidth = (width + CARD_GAP) / #window.looks - CARD_GAP
    for i, look in ipairs(window.looks) do
        look.slot:SetPoint("TOPLEFT", PADDING + (i - 1) * (lookWidth + CARD_GAP), y)
        SetButtonSize(look, lookWidth, LOOK_HEIGHT)
    end
    y = y - LOOK_HEIGHT - NOTE_GAP
    window.note:SetPoint("TOP", 0, y)
    window.note:SetText((self:GetNote()))
    y = y - window.note:GetStringHeight() - BUTTON_GAP
    window.start.slot:SetPoint("TOP", 0, y)
    window.frame:SetSize(width + 2 * PADDING, -y + BUTTON_HEIGHT + PADDING)
end

--- Fills the experience bars of the samples, once the window is shown.
function Welcome:ShowSamples()
    local cards, progress = self.window.cards, SAMPLE.progress
    cards[#cards].bar.xpBar:SetProgress(progress, progress)
    for _, look in ipairs(self.window.looks) do
        look.bar.xpBar:SetProgress(progress, progress)
    end
end

--- Takes each mark to what is chosen, with the style given. They go there little by little.
function Welcome:MoveMarks(style)
    local motions = self.window.motions
    motions.cards:Choose(self.choice)
    motions.languages:Choose(self.locale)
    motions.looks:Choose(style)
end

--- Leaves the buttons and the marks still, in their places.
function Welcome:StopButtons()
    for _, motion in pairs(self.window.motions) do
        motion:Finish()
    end
end

--- Shows what is chosen, and what will happen with it.
function Welcome:Refresh()
    local window = self.window
    self:MoveMarks(self.style)
    local hasLanguage, colors = self:HasLanguage(), Theme.colors
    window.languageRow:SetAlpha(hasLanguage and 1 or DISABLED_ALPHA)
    for _, button in ipairs(window.languages) do
        local isChosen = button.choice == self.locale
        local color = isChosen and colors.accent or colors.text
        button:SetEnabled(hasLanguage)
        button.name:SetTextColor(color[1], color[2], color[3])
    end
    window.check:Refresh()
    local note, color = self:GetNote()
    window.note:SetText(note)
    window.note:SetTextColor(color[1], color[2], color[3])
    window.start.text:SetText(self:GetStartText())
    window.start:SetEnabled(self.choice ~= nil)
    window.start:SetAlpha(self.choice and 1 or DISABLED_ALPHA)
end

--------------------------------------------------------------------------------
-- What the player does
--------------------------------------------------------------------------------

--- Makes the chosen pet do something, if there is one.
function Welcome:ActChosen(animation, prefix)
    for _, card in ipairs(self.window.cards) do
        if card.choice == self.choice and card.sprite then
            Welcome.Act(card, animation, prefix)
        end
    end
end

function Welcome:Choose(choice)
    self.choice = choice
    self:Refresh()
    self:ActChosen("happy", "WELCOME_CHOSEN_")
end

--- The pet says hello in the language that it will speak. With none chosen yet it is the first one.
function Welcome:ChooseLanguage(locale)
    self.locale = locale
    self.choice = self.choice or self.window.cards[1].choice
    self:ApplySize()
    self:Refresh()
    self:ActChosen("wave", "WELCOME_HELLO_")
end

--- Shows a style at once if it can be, or tells that there will be a reload.
function Welcome:ChooseStyle(style)
    local last = self.style
    self.style = style
    if Theme:ChangeStyle(style) then
        -- The window of this style goes on from what was seen in the other one.
        self:UseWindow()
        self:MoveMarks(last)
        self:StopButtons()
    end
    self:Refresh()
end

--- Returns true if the chosen style is not the one on the screen.
function Welcome:NeedsReload()
    return self.style ~= Theme.style
end

--- Saves what was chosen, and closes the window.
function Welcome:Start()
    local choice = self.choice
    if choice == NO_PET then
        if ns.settings.pet.enabled then
            ns.Pet:SetEnabled(false)
        end
    else
        if choice == UNFILTERED then
            ns.Preferences:Set("pet.harsh", self.isUnfiltered)
        end
        ns.Preferences:Set("pet.locale", self.locale)
        ns.Pet:SetSpecies(choice)
        ns.Pet:SetEnabled(true)
    end
    ns.Preferences:Set("style", self.style)
    self:Close()
    if self:NeedsReload() then
        ReloadUI()
    end
end

--- Opens the window. Who has already answered finds there what they have.
function Welcome:Open()
    if self.window and self.window.motion.isOpen then
        return
    end
    local pet = ns.settings.pet
    self.choice = nil
    if pet.asked then
        self.choice = pet.enabled and pet.species or NO_PET
    end
    self.isUnfiltered = pet.harsh
    self.locale = pet.locale
    self.style = Theme.style
    self:UseWindow()
    self:ApplySize()
    self:Refresh()
    self:StopButtons()
    self.window.motion:Open()
    self.escape = self.escape
        or ns.WindowMotion.CreateEscape("XPLedgerWelcomeEscape", function()
            self:Close()
        end)
    self.escape:Show()
    self:ShowSamples()
end

--- Closes the window. Who had not answered stays without a pet, and a style that was only tried goes away.
function Welcome:Close()
    if not (self.window and self.window.motion.isOpen) then
        return
    end
    if not ns.settings.pet.asked then
        ns.settings.pet.asked = true
        ns:Print(ns.L["PET_INTRO_DECLINED"])
    end
    self.window.motion:Close()
    self.escape:Hide()
    Theme:ChangeStyle(ns.settings.style)
end

--------------------------------------------------------------------------------
-- Lifecycle
--------------------------------------------------------------------------------

--- Opens the window after a moment, or after the fight that there is then, if nobody has answered yet.
function Welcome:OpenSoon()
    C_Timer.After(SHOW_DELAY, function()
        if ns.settings.pet.asked then
            return
        elseif ns.Compat.InCombat() then
            self:OpenSoon()
        else
            self:Open()
        end
    end)
end

function Welcome:OnLogin()
    ns:RegisterMessage(ns.MESSAGES.LOCALE_CHANGED, function()
        if self.window then
            self:ApplySize()
            self:Refresh()
        end
    end)
    if not ns.settings.pet.asked then
        self:OpenSoon()
    end
end
