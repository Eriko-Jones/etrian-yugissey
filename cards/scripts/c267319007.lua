-- Labyrinth Explorer - Troubadour
-- If this card is Summoned or flipped face-up: Place 6 TP Counters on this
-- card (max. 5). Once per turn, you can activate one of the following effects:
-- ● Remove 2 TP Counters from this card; "Labyrinth Explorer" monsters you
--   control gain 200 ATK/DEF (max. 1000), while you control this face-up card.
-- ● Remove 2 TP Counters from this card; place 1 TP Counter on each other
--   "Labyrinth Explorer" monster you control.
-- ● Remove 4 TP Counters from this card; add 1 "Labyrinth Explorer" card, or
--   1 card that mentions it, from your Deck to your hand, except
--   "Labyrinth Explorer - Troubadour".
local s, id = GetID()

-- Shared by every card that uses TP Counters.
local COUNTER_TP = 0x1f0
-- Set on an Explorer once its Summon counters are placed. The City of Etria
-- reads it: same number in every script that uses it.
local FLAG_TP_CHARGED = 0x1f00001
-- The "Labyrinth Explorer" archetype code.
local SET_LABYRINTH_EXPLORER = 0xe0f
local COUNTERS_ON_SUMMON = 6

local COST_SONG = 2
local COST_ENCORE = 2
local COST_SEARCH = 4
local STAT_GAIN = 200
-- The most the song can give in total, however many times it is used.
local MAX_STAT_GAIN = 1000
local COUNTERS_PER_EXPLORER = 1

-- The numbers SelectEffect gives back for each choice, in the order offered.
local CHOICE_SONG = 1
local CHOICE_ENCORE = 2
local CHOICE_SEARCH = 3

s.listed_series = {SET_LABYRINTH_EXPLORER}
s.listed_names = {id}
s.counter_place_list = {COUNTER_TP}

function s.initial_effect(card)
    card:EnableCounterPermit(COUNTER_TP)
    -- It can hold at most as many TP Counters as it gets when Summoned.
    card:SetCounterLimit(COUNTER_TP, COUNTERS_ON_SUMMON)

    -- 1. "If this card is Summoned or flipped face-up: Place 5 TP Counters."
    -- Forced. EVENT_FLIP covers Flip Summons too, so that event is left out.
    local charge = Effect.CreateEffect(card)
    charge:SetDescription(aux.Stringid(id, 0))
    charge:SetCategory(CATEGORY_COUNTER)
    charge:SetType(EFFECT_TYPE_SINGLE + EFFECT_TYPE_TRIGGER_F)
    charge:SetCode(EVENT_SUMMON_SUCCESS)
    charge:SetTarget(s.charge_target)
    charge:SetOperation(s.charge_operation)
    card:RegisterEffect(charge)

    local charge_on_special = charge:Clone()
    charge_on_special:SetCode(EVENT_SPSUMMON_SUCCESS)
    card:RegisterEffect(charge_on_special)

    local charge_on_flip = charge:Clone()
    charge_on_flip:SetCode(EVENT_FLIP)
    card:RegisterEffect(charge_on_flip)

    -- 2. "Once per turn, you can activate one of the following effects."
    -- One effect, one count limit: both choices share the once per turn.
    local perform = Effect.CreateEffect(card)
    perform:SetDescription(aux.Stringid(id, 1))
    perform:SetType(EFFECT_TYPE_IGNITION)
    perform:SetRange(LOCATION_MZONE)
    perform:SetCountLimit(1)
    perform:SetCost(s.perform_cost)
    perform:SetTarget(s.perform_target)
    perform:SetOperation(s.perform_operation)
    card:RegisterEffect(perform)
end

function s.charge_target(e, tp, eg, ep, ev, re, r, rp, chk)
    if chk == 0 then return true end
    Duel.SetOperationInfo(0, CATEGORY_COUNTER, nil, COUNTERS_ON_SUMMON, 0, COUNTER_TP)
end

function s.charge_operation(e, tp, eg, ep, ev, re, r, rp)
    local itself = e:GetHandler()
    if not (itself:IsRelateToEffect(e) and itself:IsFaceup()) then return end
    itself:AddCounter(COUNTER_TP, COUNTERS_ON_SUMMON)
    -- Marks it as charged, so the City's return can tell it from a
    -- monster still waiting for its counters.
    itself:RegisterFlagEffect(FLAG_TP_CHARGED, RESET_EVENT | RESETS_STANDARD, 0, 1)
end

function s.is_labyrinth_explorer(card)
    return card:IsFaceup() and card:IsSetCard(SET_LABYRINTH_EXPLORER)
end

-- An Explorer with room for another TP Counter. IsCanAddCounter respects
-- each card's own max, so a full Explorer is skipped.
function s.can_take_counter(card)
    return s.is_labyrinth_explorer(card)
        and card:IsCanAddCounter(COUNTER_TP, COUNTERS_PER_EXPLORER)
end

local function can_pay(itself, tp, count)
    return itself:IsCanRemoveCounter(tp, COUNTER_TP, count, REASON_COST)
end

-- The song is offered until it reaches the max. The flag counts its uses.
local function can_sing(itself, tp)
    return can_pay(itself, tp, COST_SONG)
        and itself:GetFlagEffect(id) * STAT_GAIN < MAX_STAT_GAIN
end

-- The encore is only offered if another Explorer has room for a counter.
local function can_encore(itself, tp)
    return can_pay(itself, tp, COST_ENCORE)
        and Duel.IsExistingMatchingCard(s.can_take_counter, tp, LOCATION_MZONE, 0, 1, itself)
end

-- A card the search can add: a "Labyrinth Explorer" card, or a card that
-- mentions the archetype. ListsArchetype reads the card's s.listed_series,
-- so give every support card that line for it to be found. Copies of the
-- Troubadour are left out.
function s.search_filter(card)
    return (card:IsSetCard(SET_LABYRINTH_EXPLORER) or card:ListsArchetype(SET_LABYRINTH_EXPLORER))
        and not card:IsCode(id)
        and card:IsAbleToHand()
end

local function can_search(itself, tp)
    return can_pay(itself, tp, COST_SEARCH)
        and Duel.IsExistingMatchingCard(s.search_filter, tp, LOCATION_DECK, 0, 1, nil)
end

-- The choice is made in the cost, because it decides how many counters are
-- removed. SetLabel keeps it for the target and operation.
function s.perform_cost(e, tp, eg, ep, ev, re, r, rp, chk)
    local itself = e:GetHandler()
    local song_ok = can_sing(itself, tp)
    local encore_ok = can_encore(itself, tp)
    local search_ok = can_search(itself, tp)
    if chk == 0 then return song_ok or encore_ok or search_ok end

    local choice = Duel.SelectEffect(tp,
        {song_ok, aux.Stringid(id, 2)},
        {encore_ok, aux.Stringid(id, 3)},
        {search_ok, aux.Stringid(id, 4)})
    e:SetLabel(choice)

    if choice == CHOICE_SONG then
        e:SetCategory(CATEGORY_ATKCHANGE + CATEGORY_DEFCHANGE)
        itself:RemoveCounter(tp, COUNTER_TP, COST_SONG, REASON_COST)
    elseif choice == CHOICE_ENCORE then
        e:SetCategory(CATEGORY_COUNTER)
        itself:RemoveCounter(tp, COUNTER_TP, COST_ENCORE, REASON_COST)
    else
        e:SetCategory(CATEGORY_TOHAND + CATEGORY_SEARCH)
        itself:RemoveCounter(tp, COUNTER_TP, COST_SEARCH, REASON_COST)
    end
end

function s.perform_target(e, tp, eg, ep, ev, re, r, rp, chk)
    if chk == 0 then return true end
    if e:GetLabel() == CHOICE_ENCORE then
        Duel.SetOperationInfo(0, CATEGORY_COUNTER, nil, COUNTERS_PER_EXPLORER, 0, COUNTER_TP)
    elseif e:GetLabel() == CHOICE_SEARCH then
        Duel.SetOperationInfo(0, CATEGORY_TOHAND, nil, 1, tp, LOCATION_DECK)
    end
end

function s.perform_operation(e, tp, eg, ep, ev, re, r, rp)
    local choice = e:GetLabel()
    if choice == CHOICE_SONG then
        s.song(e, tp)
    elseif choice == CHOICE_ENCORE then
        s.encore(e, tp)
    else
        s.search(e, tp)
    end
end

-- "Labyrinth Explorer monsters you control gain 200 ATK/DEF (max. 1000),
-- while you control this face-up card." A FIELD effect placed on the
-- Troubadour: it covers every Explorer you control, those Summoned later
-- included, and the Troubadour itself.
-- Each use adds a flag to the Troubadour. The boost is set up on the first
-- use only, and its value counts the flags: +200 per use, up to +1000.
function s.song(e, tp)
    local itself = e:GetHandler()
    if not (itself:IsRelateToEffect(e) and itself:IsFaceup()) then return end

    local first_use = itself:GetFlagEffect(id) == 0
    -- Wears off with the boost if the Troubadour leaves the field or is
    -- flipped face-down, so a new Troubadour starts again from 0.
    itself:RegisterFlagEffect(id, RESET_EVENT | RESETS_STANDARD, 0, 1)
    if not first_use then return end

    local atk_gain = Effect.CreateEffect(itself)
    atk_gain:SetType(EFFECT_TYPE_FIELD)
    atk_gain:SetCode(EFFECT_UPDATE_ATTACK)
    -- CANNOT_DISABLE: this comes from an effect that already resolved, so
    -- negating the Troubadour later doesn't switch the boost off.
    atk_gain:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
    atk_gain:SetRange(LOCATION_MZONE)
    atk_gain:SetTargetRange(LOCATION_MZONE, 0)
    atk_gain:SetTarget(s.explorer_target)
    atk_gain:SetCondition(s.still_yours)
    -- The player who activated it: "while YOU control this face-up card".
    atk_gain:SetLabel(tp)
    atk_gain:SetValue(s.stat_gain)
    -- Ends for good if the Troubadour leaves the field or is flipped face-down.
    atk_gain:SetReset(RESET_EVENT | RESETS_STANDARD)
    itself:RegisterEffect(atk_gain)

    local def_gain = atk_gain:Clone()
    def_gain:SetCode(EFFECT_UPDATE_DEFENSE)
    itself:RegisterEffect(def_gain)
end

-- A value function: the engine asks it again whenever the ATK/DEF is needed,
-- so the boost grows with each use.
function s.stat_gain(e, card)
    local uses = e:GetHandler():GetFlagEffect(id)
    return math.min(uses * STAT_GAIN, MAX_STAT_GAIN)
end

-- e: the boost. card: a monster it might apply to.
function s.explorer_target(e, card)
    return card:IsSetCard(SET_LABYRINTH_EXPLORER)
end

-- If the opponent takes control of the Troubadour, the boost stops rather
-- than moving to their side.
function s.still_yours(e)
    return e:GetHandler():IsControler(e:GetLabel())
end

-- "Place 1 TP Counter on each other Labyrinth Explorer monster you control."
-- Explorers that are full, or that don't use TP Counters, are skipped. Only
-- this card is left out (the last argument), so other Troubadours get one.
function s.encore(e, tp)
    local itself = e:GetHandler()
    local explorers = Duel.GetMatchingGroup(s.can_take_counter, tp, LOCATION_MZONE, 0, itself)
    for explorer in explorers:Iter() do
        explorer:AddCounter(COUNTER_TP, COUNTERS_PER_EXPLORER)
        explorer:RegisterFlagEffect(FLAG_TP_CHARGED, RESET_EVENT | RESETS_STANDARD, 0, 1)
    end
end

-- "Add 1 Labyrinth Explorer card, or 1 card that mentions it, from your Deck
-- to your hand." Not tied to the Troubadour staying on the field.
function s.search(e, tp)
    Duel.Hint(HINT_SELECTMSG, tp, HINTMSG_ATOHAND)
    local chosen = Duel.SelectMatchingCard(tp, s.search_filter, tp, LOCATION_DECK, 0, 1, 1, nil)
    if #chosen == 0 then return end
    Duel.SendtoHand(chosen, nil, REASON_EFFECT)
    -- A card added from the Deck is always shown to the opponent.
    Duel.ConfirmCards(1 - tp, chosen)
end