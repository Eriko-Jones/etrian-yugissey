-- The City of Etria
-- Field Spell
-- "Labyrinth Explorer" monsters you control gain this effect:
-- ● Once per turn (Quick Effect): You can activate this effect while this
--   card has no TP Counters left; return this card to the hand.
-- Once per turn, at the start of your Draw Phase: You can add 1 "Labyrinth
-- Explorer" card, or 1 card that mentions it, from your Deck to your hand
-- instead of conducting your normal draw.
-- If a "Labyrinth Explorer" monster returns from the field to
-- your hand: You can Special Summon 1 "Labyrinth Explorer" monster with a
-- different name from your hand. You can only use this effect of "The City
-- of Etria" once per turn.
local s, id = GetID()

-- Shared by every card that uses TP Counters.
local COUNTER_TP = 0x1f0
-- The Explorer scripts set this flag once TP Counters are placed on them.
-- Must match the number in those scripts.
local FLAG_TP_CHARGED = 0x1f00001
-- The "Labyrinth Explorer" archetype code.
local SET_LABYRINTH_EXPLORER = 0xe0f

-- Lets the Troubadour's search, and other cards, find this card.
s.listed_series = {SET_LABYRINTH_EXPLORER}
s.counter_place_list = {COUNTER_TP}

function s.initial_effect(card)
    -- Activating the Field Spell itself.
    local activate = Effect.CreateEffect(card)
    activate:SetType(EFFECT_TYPE_ACTIVATE)
    activate:SetCode(EVENT_FREE_CHAIN)
    card:RegisterEffect(activate)

    -- 1. The effect the Explorers gain. It is written as a monster effect
    -- (retreat), then handed out by a GRANT effect from the Field Zone to
    -- every Explorer you control. If the Field Spell leaves, they lose it.
    local retreat = Effect.CreateEffect(card)
    retreat:SetDescription(aux.Stringid(id, 0))
    retreat:SetCategory(CATEGORY_TOHAND)
    -- QUICK_O + EVENT_FREE_CHAIN: activated whenever the player could,
    -- in either player's turn, like a Quick-Play Spell.
    retreat:SetType(EFFECT_TYPE_QUICK_O)
    retreat:SetCode(EVENT_FREE_CHAIN)
    retreat:SetRange(LOCATION_MZONE)
    -- Once per turn for each Explorer: each one that gains the effect keeps
    -- its own count, so it can't chain the effect to itself.
    retreat:SetCountLimit(1)
    -- When the CPU and the game offer the effect: as monsters move, at the
    -- end of the Battle Phase and in the End Phase.
    retreat:SetHintTiming(0, TIMINGS_CHECK_MONSTER + TIMING_BATTLE_END + TIMING_END_PHASE)
    retreat:SetCondition(s.retreat_condition)
    retreat:SetTarget(s.retreat_target)
    retreat:SetOperation(s.retreat_operation)

    local grant = Effect.CreateEffect(card)
    grant:SetType(EFFECT_TYPE_FIELD + EFFECT_TYPE_GRANT)
    grant:SetRange(LOCATION_FZONE)
    grant:SetTargetRange(LOCATION_MZONE, 0)
    grant:SetTarget(s.grant_target)
    grant:SetLabelObject(retreat)
    card:RegisterEffect(grant)

    -- 2. "At the start of your Draw Phase: add 1 card instead of drawing."
    -- EVENT_PREDRAW: the start of the Draw Phase, before the normal draw.
    local supply = Effect.CreateEffect(card)
    supply:SetDescription(aux.Stringid(id, 1))
    supply:SetCategory(CATEGORY_TOHAND + CATEGORY_SEARCH)
    supply:SetType(EFFECT_TYPE_FIELD + EFFECT_TYPE_TRIGGER_O)
    supply:SetCode(EVENT_PREDRAW)
    supply:SetRange(LOCATION_FZONE)
    supply:SetCountLimit(1)
    supply:SetCondition(s.supply_condition)
    supply:SetTarget(s.supply_target)
    supply:SetOperation(s.supply_operation)
    card:RegisterEffect(supply)

    -- 3. "If a Labyrinth Explorer monster returns to your hand: Special
    -- Summon 1 with a different name." FIELD: it watches every card going to
    -- the hand. DELAY: an "if" trigger, so it can't miss its timing.
    local relief = Effect.CreateEffect(card)
    relief:SetDescription(aux.Stringid(id, 2))
    relief:SetCategory(CATEGORY_SPECIAL_SUMMON)
    relief:SetType(EFFECT_TYPE_FIELD + EFFECT_TYPE_TRIGGER_O)
    relief:SetProperty(EFFECT_FLAG_DELAY)
    relief:SetCode(EVENT_TO_HAND)
    relief:SetRange(LOCATION_FZONE)
    -- Hard once per turn: counting by id covers every copy of the card, so a
    -- second City can't use it again in the same turn.
    relief:SetCountLimit(1, id)
    relief:SetCondition(s.relief_condition)
    relief:SetTarget(s.relief_target)
    relief:SetOperation(s.relief_operation)
    card:RegisterEffect(relief)
end

-- e: the grant. card: a monster that might gain the effect.
function s.grant_target(e, card)
    return card:IsFaceup() and card:IsSetCard(SET_LABYRINTH_EXPLORER)
end

-- In the granted effect, e:GetHandler() is the Explorer, not the Field Spell.
-- A monster that has just been Summoned also has 0 counters for a moment,
-- before its own trigger places them. To keep the effect from being offered
-- then, it also needs the "charged" flag, which the Explorer scripts set
-- when they place counters on themselves. The flag clears if the monster
-- leaves the field or is flipped face-down, so every Summon starts without it.
function s.retreat_condition(e, tp, eg, ep, ev, re, r, rp)
    local explorer = e:GetHandler()
    return explorer:GetCounter(COUNTER_TP) == 0
        and explorer:GetFlagEffect(FLAG_TP_CHARGED) > 0
end

function s.retreat_target(e, tp, eg, ep, ev, re, r, rp, chk)
    local explorer = e:GetHandler()
    if chk == 0 then return explorer:IsAbleToHand() end
    Duel.SetOperationInfo(0, CATEGORY_TOHAND, explorer, 1, 0, 0)
end

-- A Fusion Monster returned "to the hand" goes to the Extra Deck instead.
function s.retreat_operation(e, tp, eg, ep, ev, re, r, rp)
    local explorer = e:GetHandler()
    if not explorer:IsRelateToEffect(e) then return end
    Duel.SendtoHand(explorer, nil, REASON_EFFECT)
end

-- A card the supply can add: a "Labyrinth Explorer" card, or a card that
-- mentions the archetype (s.listed_series in its script).
function s.search_filter(card)
    return (card:IsSetCard(SET_LABYRINTH_EXPLORER) or card:ListsArchetype(SET_LABYRINTH_EXPLORER))
        and card:IsAbleToHand()
end

-- Your Draw Phase, and you are about to draw (not, say, the first turn of
-- the Duel, where the player going first doesn't draw).
function s.supply_condition(e, tp, eg, ep, ev, re, r, rp)
    return Duel.GetTurnPlayer() == tp and Duel.GetDrawCount(tp) > 0
end

function s.supply_target(e, tp, eg, ep, ev, re, r, rp, chk)
    if chk == 0 then
        return Duel.IsExistingMatchingCard(s.search_filter, tp, LOCATION_DECK, 0, 1, nil)
    end
    Duel.SetOperationInfo(0, CATEGORY_TOHAND, nil, 1, tp, LOCATION_DECK)
end

function s.supply_operation(e, tp, eg, ep, ev, re, r, rp)
    -- "Instead of conducting your normal draw": the draw count becomes 0
    -- for this Draw Phase. This happens as soon as the effect resolves, as
    -- official cards with this wording do, even if no card is found.
    local skip_draw = Effect.CreateEffect(e:GetHandler())
    skip_draw:SetType(EFFECT_TYPE_FIELD)
    skip_draw:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
    skip_draw:SetCode(EFFECT_DRAW_COUNT)
    -- (1, 0): applies to you only.
    skip_draw:SetTargetRange(1, 0)
    skip_draw:SetValue(0)
    skip_draw:SetReset(RESET_PHASE | PHASE_DRAW)
    Duel.RegisterEffect(skip_draw, tp)

    Duel.Hint(HINT_SELECTMSG, tp, HINTMSG_ATOHAND)
    local chosen = Duel.SelectMatchingCard(tp, s.search_filter, tp, LOCATION_DECK, 0, 1, 1, nil)
    if #chosen == 0 then return end
    Duel.SendtoHand(chosen, nil, REASON_EFFECT)
    -- A card added from the Deck is always shown to the opponent.
    Duel.ConfirmCards(1 - tp, chosen)
end

-- An Explorer that has just come back from the field to your hand.
function s.returned_explorer(card, tp)
    return card:IsSetCard(SET_LABYRINTH_EXPLORER)
        and card:IsMonster()
        and card:IsControler(tp)
        and card:IsLocation(LOCATION_HAND)
        and card:IsPreviousLocation(LOCATION_ONFIELD)
end

-- An Explorer in your hand that can be Special Summoned and doesn't share a
-- name with any of the monsters that just returned.
function s.relief_filter(card, e, tp, returned)
    return card:IsSetCard(SET_LABYRINTH_EXPLORER)
        and card:IsMonster()
        and card:IsCanBeSpecialSummoned(e, 0, tp, false, false)
        and not returned:IsExists(Card.IsCode, 1, nil, card:GetCode())
end

function s.relief_condition(e, tp, eg, ep, ev, re, r, rp)
    return eg:IsExists(s.returned_explorer, 1, nil, tp)
end

function s.relief_target(e, tp, eg, ep, ev, re, r, rp, chk)
    if chk == 0 then
        local returned = eg:Filter(s.returned_explorer, nil, tp)
        return Duel.GetLocationCount(tp, LOCATION_MZONE) > 0
            and Duel.IsExistingMatchingCard(s.relief_filter, tp, LOCATION_HAND, 0, 1, nil, e, tp, returned)
    end
    Duel.SetOperationInfo(0, CATEGORY_SPECIAL_SUMMON, nil, 1, tp, LOCATION_HAND)
end

function s.relief_operation(e, tp, eg, ep, ev, re, r, rp)
    if not e:GetHandler():IsRelateToEffect(e) then return end
    if Duel.GetLocationCount(tp, LOCATION_MZONE) <= 0 then return end
    local returned = eg:Filter(s.returned_explorer, nil, tp)
    Duel.Hint(HINT_SELECTMSG, tp, HINTMSG_SPSUMMON)
    local chosen = Duel.SelectMatchingCard(tp, s.relief_filter, tp, LOCATION_HAND, 0, 1, 1, nil, e, tp, returned)
    if #chosen == 0 then return end
    Duel.SpecialSummon(chosen, 0, tp, tp, false, false, POS_FACEUP)
end