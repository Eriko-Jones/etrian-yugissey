-- Labyrinth Explorer's Routine
-- Continuous Trap
-- Once per turn: You can activate 1 of these effects;
-- ● Return 1 "Labyrinth Explorer" monster you control to the hand; add 1
--   "Labyrinth Explorer" card, or 1 card that mentions it, from your Deck to
--   your hand.
-- ● Discard 1 card; Special Summon 1 "Labyrinth Explorer" monster from your GY.
-- ● Special Summon 1 "Labyrinth Explorer" Fusion Monster from your Extra Deck
--   that was returned there this turn.
-- You can only use 1 "Labyrinth Explorer's Routine" effect per turn, and only
-- once that turn.
local s, id = GetID()

-- The "Labyrinth Explorer" archetype code.
local SET_LABYRINTH_EXPLORER = 0xe0f

-- The numbers SelectEffect gives back for each choice, in the order offered.
local CHOICE_RESUPPLY = 1
local CHOICE_REVIVE = 2
local CHOICE_REFORM = 3

-- Lets the Troubadour's search, and other cards, find this card.
s.listed_series = {SET_LABYRINTH_EXPLORER}

function s.initial_effect(card)
    -- Activating the Continuous Trap itself: it does nothing but go face-up.
    local activate = Effect.CreateEffect(card)
    activate:SetType(EFFECT_TYPE_ACTIVATE)
    activate:SetCode(EVENT_FREE_CHAIN)
    card:RegisterEffect(activate)

    -- The three choices, as one effect on the face-up Trap. QUICK_O +
    -- EVENT_FREE_CHAIN: usable in either player's turn, whenever the player
    -- could activate a Trap effect. SetCountLimit(1, id): one use per turn
    -- across all three choices and every copy of the card, as the text says.
    local routine = Effect.CreateEffect(card)
    routine:SetDescription(aux.Stringid(id, 0))
    routine:SetType(EFFECT_TYPE_QUICK_O)
    routine:SetCode(EVENT_FREE_CHAIN)
    routine:SetRange(LOCATION_SZONE)
    routine:SetCountLimit(1, id)
    -- When the CPU and the game offer the effect: as monsters move, and in
    -- the End Phase.
    routine:SetHintTiming(0, TIMINGS_CHECK_MONSTER + TIMING_END_PHASE)
    routine:SetCost(s.routine_cost)
    routine:SetTarget(s.routine_target)
    routine:SetOperation(s.routine_operation)
    card:RegisterEffect(routine)
end

-- A face-up Explorer you control that can be returned for the cost. A Fusion
-- returned "to the hand" goes to the Extra Deck instead, so the engine's
-- "can go to the hand" check always says no for it: Extra Deck monsters are
-- checked for going back to the Extra Deck. That makes a Fusion usable for
-- the third choice in a later turn, not this one (once per turn).
function s.return_cost_filter(card)
    if not (card:IsFaceup() and card:IsSetCard(SET_LABYRINTH_EXPLORER)) then return false end
    if card:IsType(TYPE_EXTRA) then
        return card:IsAbleToExtraAsCost()
    end
    return card:IsAbleToHandAsCost()
end

-- A card the search can add: a "Labyrinth Explorer" card, or a card that
-- mentions the archetype (s.listed_series in its script).
function s.search_filter(card)
    return (card:IsSetCard(SET_LABYRINTH_EXPLORER) or card:ListsArchetype(SET_LABYRINTH_EXPLORER))
        and card:IsAbleToHand()
end

function s.revive_filter(card, e, tp)
    return card:IsSetCard(SET_LABYRINTH_EXPLORER)
        and card:IsMonster()
        and card:IsCanBeSpecialSummoned(e, 0, tp, false, false)
end

-- A "Labyrinth Explorer" Fusion Monster that went back to your Extra Deck
-- from the field this turn. GetTurnID: the turn a card arrived where it is.
-- The last argument of IsCanBeSpecialSummoned (true) lets it ignore the
-- Fusion's "must first be Fusion Summoned" rule, as the text allows.
-- GetLocationCountFromEx: a free zone it can be Summoned to from the Extra Deck.
function s.reform_filter(card, e, tp)
    return card:IsSetCard(SET_LABYRINTH_EXPLORER)
        and card:IsType(TYPE_FUSION)
        and card:GetTurnID() == Duel.GetTurnCount()
        and card:IsPreviousLocation(LOCATION_ONFIELD)
        and card:IsCanBeSpecialSummoned(e, 0, tp, false, true)
        and Duel.GetLocationCountFromEx(tp, tp, nil, card) > 0
end

-- Each choice is only offered if it can be paid for and would do something.
local function choices_available(e, tp)
    local itself = e:GetHandler()
    local resupply_ok = Duel.IsExistingMatchingCard(s.return_cost_filter, tp, LOCATION_MZONE, 0, 1, nil)
        and Duel.IsExistingMatchingCard(s.search_filter, tp, LOCATION_DECK, 0, 1, nil)
    local revive_ok = Duel.IsExistingMatchingCard(Card.IsDiscardable, tp, LOCATION_HAND, 0, 1, nil)
        and Duel.GetLocationCount(tp, LOCATION_MZONE) > 0
        and Duel.IsExistingMatchingCard(s.revive_filter, tp, LOCATION_GRAVE, 0, 1, nil, e, tp)
    local reform_ok = Duel.IsExistingMatchingCard(s.reform_filter, tp, LOCATION_EXTRA, 0, 1, nil, e, tp)
    return resupply_ok, revive_ok, reform_ok
end

-- The choice is made in the cost, because the first two choices have
-- different costs. SetLabel keeps it for the target and operation.
function s.routine_cost(e, tp, eg, ep, ev, re, r, rp, chk)
    local resupply_ok, revive_ok, reform_ok = choices_available(e, tp)
    if chk == 0 then return resupply_ok or revive_ok or reform_ok end

    local choice = Duel.SelectEffect(tp,
        {resupply_ok, aux.Stringid(id, 1)},
        {revive_ok, aux.Stringid(id, 2)},
        {reform_ok, aux.Stringid(id, 3)})
    e:SetLabel(choice)

    if choice == CHOICE_RESUPPLY then
        e:SetCategory(CATEGORY_TOHAND + CATEGORY_SEARCH)
        Duel.Hint(HINT_SELECTMSG, tp, HINTMSG_RTOHAND)
        local returned = Duel.SelectMatchingCard(tp, s.return_cost_filter, tp, LOCATION_MZONE, 0, 1, 1, nil)
        Duel.SendtoHand(returned, nil, REASON_COST)
    elseif choice == CHOICE_REVIVE then
        e:SetCategory(CATEGORY_SPECIAL_SUMMON)
        Duel.DiscardHand(tp, Card.IsDiscardable, 1, 1, REASON_COST + REASON_DISCARD)
    else
        e:SetCategory(CATEGORY_SPECIAL_SUMMON)
    end
end

function s.routine_target(e, tp, eg, ep, ev, re, r, rp, chk)
    if chk == 0 then return true end
    local choice = e:GetLabel()
    if choice == CHOICE_RESUPPLY then
        Duel.SetOperationInfo(0, CATEGORY_TOHAND, nil, 1, tp, LOCATION_DECK)
    elseif choice == CHOICE_REVIVE then
        Duel.SetOperationInfo(0, CATEGORY_SPECIAL_SUMMON, nil, 1, tp, LOCATION_GRAVE)
    else
        Duel.SetOperationInfo(0, CATEGORY_SPECIAL_SUMMON, nil, 1, tp, LOCATION_EXTRA)
    end
end

-- Not tied to the Trap staying on the field: once activated, the effect
-- resolves even if this card is destroyed in response.
function s.routine_operation(e, tp, eg, ep, ev, re, r, rp)
    local choice = e:GetLabel()
    if choice == CHOICE_RESUPPLY then
        s.resupply(tp)
    elseif choice == CHOICE_REVIVE then
        s.revive(e, tp)
    else
        s.reform(e, tp)
    end
end

function s.resupply(tp)
    Duel.Hint(HINT_SELECTMSG, tp, HINTMSG_ATOHAND)
    local chosen = Duel.SelectMatchingCard(tp, s.search_filter, tp, LOCATION_DECK, 0, 1, 1, nil)
    if #chosen == 0 then return end
    Duel.SendtoHand(chosen, nil, REASON_EFFECT)
    -- A card added from the Deck is always shown to the opponent.
    Duel.ConfirmCards(1 - tp, chosen)
end

-- Not a target: chosen when the effect resolves. NecroValleyFilter: cards in
-- a GY under Necrovalley can't be chosen.
function s.revive(e, tp)
    if Duel.GetLocationCount(tp, LOCATION_MZONE) <= 0 then return end
    Duel.Hint(HINT_SELECTMSG, tp, HINTMSG_SPSUMMON)
    local chosen = Duel.SelectMatchingCard(tp, aux.NecroValleyFilter(s.revive_filter), tp,
        LOCATION_GRAVE, 0, 1, 1, nil, e, tp)
    if #chosen == 0 then return end
    Duel.SpecialSummon(chosen, 0, tp, tp, false, false, POS_FACEUP)
end

-- The Fusion comes back with its full TP, through its own Summon trigger.
function s.reform(e, tp)
    Duel.Hint(HINT_SELECTMSG, tp, HINTMSG_SPSUMMON)
    local chosen = Duel.SelectMatchingCard(tp, s.reform_filter, tp, LOCATION_EXTRA, 0, 1, 1, nil, e, tp)
    if #chosen == 0 then return end
    Duel.SpecialSummon(chosen, 0, tp, tp, false, true, POS_FACEUP)
end