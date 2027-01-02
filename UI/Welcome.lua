--[[----------------------------------------------------------------------------
    XPLedger - Welcome
    The window that who opens the addon for the first time sees once: four cards
    to choose which pet goes along, or none. /xpl welcome opens it again.

    settings.pet.asked says that the player answered. To close it with Escape is
    an answer too: no pet.
------------------------------------------------------------------------------]]

local _, ns = ...

local Welcome = ns:NewModule("Welcome")
local Theme = ns.Theme
local PetSprite = ns.PetSprite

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
local CHOSEN_LINE = 2 -- width of the line around the chosen card
local BUTTON_WIDTH, BUTTON_HEIGHT = 220, 28
local BUTTON_GAP, LATER_GAP = 16, 10
local DISABLED_ALPHA = 0.5

-- What the small bar of the last card says.
local SAMPLE = { level = 21, seconds = 6480, progress = 0.36 }

--------------------------------------------------------------------------------
-- Cards
--------------------------------------------------------------------------------

--- Creates what a card shows while it is the chosen one.
local function CreateChosenMark(card)
    local mark = CreateFrame("Frame", nil, card)
    mark:SetAllPoints()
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
    mark:Hide()
    return mark
end

local function CreateWrappedText(card, role, above, gap)
    local text = Theme:CreateText(card, role, "CENTER")
    text:SetPoint("TOP", above, "BOTTOM", 0, -gap)
    text:SetWidth(CARD_WIDTH - 2 * CARD_PADDING)
    text:SetWordWrap(true)
    return text
end

--- Creates a card without its picture.
local function CreateCard(parent, choice)
    local card = Theme:CreateCard(parent, "Button")
    card.choice = choice
    card.light = CreateFrame("Frame", nil, card)
    card.light:SetAllPoints()
    Theme:AddRowLight(card.light)
    card.light:Hide()
    card.mark = CreateChosenMark(card)

    card.picture = CreateFrame("Frame", nil, card)
    card.picture:SetSize(PICTURE_SIZE, PICTURE_SIZE)
    card.picture:SetPoint("TOP", 0, PICTURE_Y)

    card.name = CreateWrappedText(card, "title", card.picture, NAME_GAP)
    local accent = Theme.colors.accent
    card.name:SetTextColor(accent[1], accent[2], accent[3])
    Theme:SetLocalizedText(card.name, "WELCOME_NAME_" .. choice)
    card.kind = CreateWrappedText(card, "muted", card.name, KIND_GAP)
    Theme:SetLocalizedText(card.kind, "WELCOME_KIND_" .. choice)
    card.line = CreateWrappedText(card, "normal", card.kind, LINE_GAP)
    Theme:SetLocalizedText(card.line, "WELCOME_ABOUT_" .. choice)

    card:SetScript("OnEnter", function()
        card.light:Show()
        if card.sprite then
            Welcome.Act(card, "wave", "WELCOME_HELLO_")
        end
    end)
    card:SetScript("OnLeave", function()
        card.light:Hide()
    end)
    card:SetScript("OnClick", function()
        Welcome:Choose(choice)
    end)
    return card
end

local function CreatePetCard(parent, species)
    local card = CreateCard(parent, species)
    card.sprite = PetSprite.Create(card.picture)
    card.sprite:SetSpecies(species)
    card.speech = ns.Pet.CreateSpeech(card)
    card.speech:SetPoint("BOTTOM", card.picture, "TOP", 0, BUBBLE_Y)
    return card
end

local function CreateBarCard(parent)
    local card = CreateCard(parent, NO_PET)
    local bar = ns.Bar.CreateBox(card.picture, "Frame")
    bar:SetPoint("CENTER")
    bar.levelText:SetText(SAMPLE.level)
    bar.timeText:SetText(ns.FormatDuration(SAMPLE.seconds))
    bar.percentText:SetText(("%.1f%%"):format(SAMPLE.progress * 100))
    card.bar = bar
    return card
end

--- Creates the box of the voice without a filter. To tick it chooses the pet too, which answers with that voice.
local function CreateUnfilteredCheck(card)
    local check = Theme:CreateCheckbox(card, "WELCOME_UNFILTERED", function()
        return Welcome.isUnfiltered
    end, function(isUnfiltered)
        Welcome.isUnfiltered = isUnfiltered
        Welcome:Choose(UNFILTERED)
    end)
    check:HookScript("OnEnter", function()
        card.light:Show()
        GameTooltip:SetOwner(check, "ANCHOR_RIGHT")
        GameTooltip:SetText(ns.L["OPT_PET_HARSH"], 1, 1, 1)
        GameTooltip:AddLine(ns.L["OPT_PET_HARSH_DESC"], nil, nil, nil, true)
        GameTooltip:Show()
    end)
    check:HookScript("OnLeave", function()
        card.light:Hide()
        Theme.HideTooltip()
    end)
    return check
end

--- Plays an animation of the pet of a card once, with the text of its bubble.
function Welcome.Act(card, animation, prefix)
    local isHarsh = card.choice == UNFILTERED and Welcome.isUnfiltered
    card.sprite:SetAnimation(animation, true)
    card.speech:Say(ns.L[prefix .. card.choice .. (isHarsh and "_harsh" or "")])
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

function Welcome:GetStartText()
    if not self.choice then
        return ns.L["WELCOME_CHOOSE"]
    elseif self.choice == NO_PET then
        return ns.L["WELCOME_START_ALONE"]
    end
    return ns.L["WELCOME_START"]:format(ns.L["WELCOME_NAME_" .. self.choice])
end

function Welcome:Build()
    local frame = Theme:CreateBox(UIParent, "Frame", "XPLedgerWelcome")
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:Hide()
    self.frame = frame

    local title = Theme:CreateText(frame, "level", "CENTER")
    title:SetPoint("TOP", 0, TITLE_Y)
    Theme:SetLocalizedText(title, "WELCOME_TITLE")
    local lead = Theme:CreateText(frame, "normal", "CENTER")
    lead:SetPoint("TOP", 0, LEAD_Y)
    lead:SetWidth(LEAD_WIDTH)
    lead:SetWordWrap(true)
    Theme:SetLocalizedText(lead, "WELCOME_LEAD")

    self.cards = {}
    for _, species in ipairs(ns.Preferences:GetChoices("pet.species")) do
        self.cards[#self.cards + 1] = CreatePetCard(frame, species)
        if species == UNFILTERED then
            self.unfiltered = self.cards[#self.cards]
            self.check = CreateUnfilteredCheck(self.unfiltered)
        end
    end
    self.cards[#self.cards + 1] = CreateBarCard(frame)
    for i, card in ipairs(self.cards) do
        card:SetPoint("TOPLEFT", PADDING + (i - 1) * (CARD_WIDTH + CARD_GAP), CARDS_Y)
    end

    self.start = Theme:CreateButton(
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
    self.later = Theme:CreateText(frame, "muted", "CENTER")
    self.later:SetPoint("TOP", self.start, "BOTTOM", 0, -LATER_GAP)
    Theme:SetLocalizedText(self.later, "WELCOME_LATER")

    frame:SetScript("OnUpdate", function(_, elapsed)
        for _, card in ipairs(self.cards) do
            if card.sprite then
                UpdateCard(card, elapsed)
            end
        end
    end)
    self.motion = ns.WindowMotion.New(frame, function(drop)
        frame:ClearAllPoints()
        frame:SetPoint("CENTER", 0, -drop)
    end)
    self.escape = ns.WindowMotion.CreateEscape("XPLedgerWelcomeEscape", function()
        self:Close()
    end)
end

--- Gives the window the height that its texts need in this language and font.
function Welcome:ApplySize()
    local tallest = 0
    for _, card in ipairs(self.cards) do
        local height = card.name:GetStringHeight() + card.kind:GetStringHeight() + card.line:GetStringHeight()
        if card == self.unfiltered then
            height = height + CHECK_GAP + CHECK_HEIGHT
        end
        tallest = math.max(tallest, height)
    end
    self.check:ClearAllPoints()
    self.check:SetPoint("TOP", self.unfiltered.line, "BOTTOM", -self.check.label:GetStringWidth() / 2, -CHECK_GAP)
    local cardHeight = -PICTURE_Y + PICTURE_SIZE + NAME_GAP + KIND_GAP + LINE_GAP + tallest + CARD_PADDING
    for _, card in ipairs(self.cards) do
        card:SetSize(CARD_WIDTH, cardHeight)
    end
    local buttonY = CARDS_Y - cardHeight - BUTTON_GAP
    self.start:ClearAllPoints()
    self.start:SetPoint("TOP", 0, buttonY)
    self.frame:SetSize(
        2 * PADDING + #self.cards * (CARD_WIDTH + CARD_GAP) - CARD_GAP,
        -buttonY + BUTTON_HEIGHT + LATER_GAP + self.later:GetStringHeight() + PADDING
    )
end

--- Shows which card is the chosen one.
function Welcome:Refresh()
    for _, card in ipairs(self.cards) do
        card.mark:SetShown(card.choice == self.choice)
    end
    self.check:Refresh()
    self.start.text:SetText(self:GetStartText())
    self.start:SetEnabled(self.choice ~= nil)
    self.start:SetAlpha(self.choice and 1 or DISABLED_ALPHA)
end

--------------------------------------------------------------------------------
-- What the player does
--------------------------------------------------------------------------------

function Welcome:Choose(choice)
    self.choice = choice
    self:Refresh()
    for _, card in ipairs(self.cards) do
        if card.choice == choice and card.sprite then
            Welcome.Act(card, "happy", "WELCOME_CHOSEN_")
        end
    end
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
        ns.Pet:SetSpecies(choice)
        ns.Pet:SetEnabled(true)
    end
    self:Close()
end

--- Opens the window. Who has already answered finds there what they have.
function Welcome:Open()
    if not self.frame then
        self:Build()
    end
    if self.motion.isOpen then
        return
    end
    local pet = ns.settings.pet
    self.choice = nil
    if pet.asked then
        self.choice = pet.enabled and pet.species or NO_PET
    end
    self.isUnfiltered = pet.harsh
    self:ApplySize()
    self:Refresh()
    self.motion:Open()
    self.escape:Show()
    self.cards[#self.cards].bar.xpBar:SetProgress(SAMPLE.progress, SAMPLE.progress)
end

--- Closes the window. Who had not answered stays without a pet.
function Welcome:Close()
    if not (self.motion and self.motion.isOpen) then
        return
    end
    if not ns.settings.pet.asked then
        ns.settings.pet.asked = true
        ns:Print(ns.L["PET_INTRO_DECLINED"])
    end
    self.motion:Close()
    self.escape:Hide()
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
        if self.frame then
            self:ApplySize()
        end
    end)
    if not ns.settings.pet.asked then
        self:OpenSoon()
    end
end
