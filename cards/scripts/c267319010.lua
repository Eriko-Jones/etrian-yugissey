-- Emergency Escape!
-- Normal Trap
-- When your opponent declares an attack while you control a "Labyrinth
-- Explorer" monster: Return all "Labyrinth Explorer" monsters you control to
-- the hand, and if you do, negate the attack and end the Battle Phase. During
-- the End Phase of this turn: Special Summon as many "Labyrinth Explorer"
-- monsters from your hand as possible, up to the number of monsters that left
-- the field by this effect.
local s, id = GetID()

-- The "Labyrinth Explorer" archetype code.
local SET_LABYRINTH_EXPLORER = 0xe0f

-- Lets the Troubadour's search, and other cards, find this card.
s.listed_series = {SET_LABYRINTH_EXPLORER}

function s.initial_effect(card)
    -- ACTIVATE: the card itself is activated. EVENT_ATTACK_ANNOUNCE: the
    -- moment an attack is declared.
    local escape = Effect.CreateEffect(card)
    escape:SetCategory(CATEGORY_TOHAND)
    escape:SetType(EFFECT_TYPE_ACTIVATE)
    escape:SetCode(EVENT_ATTACK_ANNOUNCE)
    escape:SetCondition(s.escape_condition)
    escape:SetTarget(s.escape_target)
    escape:SetOperation(s.escape_operation)
    card:RegisterEffect(escape)
end

-- A face-down monster's archetype is hidden, so only face-up ones count.
function s.is_labyrinth_explorer(card)
    return card:IsFaceup() and card:IsSetCard(SET_LABYRINTH_EXPLORER)
end

function s.can_escape(card)
    return s.is_labyrinth_explorer(card) and card:IsAbleToHand()
end

-- The opponent's monster attacks, and you control at least one Explorer.
function s.escape_condition(e, tp, eg, ep, ev, re, r, rp)
    return Duel.GetAttacker():IsControler(1 - tp)
        and Duel.IsExistingMatchingCard(s.is_labyrinth_explorer, tp, LOCATION_MZONE, 0, 1, nil)
end

function s.escape_target(e, tp, eg, ep, ev, re, r, rp, chk)
    if chk == 0 then
        return Duel.IsExistingMatchingCard(s.can_escape, tp, LOCATION_MZONE, 0, 1, nil)
    end
    local escapees = Duel.GetMatchingGroup(s.can_escape, tp, LOCATION_MZONE, 0, nil)
    Duel.SetOperationInfo(0, CATEGORY_TOHAND, escapees, #escapees, 0, 0)
end

function s.escape_operation(e, tp, eg, ep, ev, re, r, rp)
    local escapees = Duel.GetMatchingGroup(s.can_escape, tp, LOCATION_MZONE, 0, nil)
    if #escapees == 0 then return end
    Duel.SendtoHand(escapees, nil, REASON_EFFECT)

    -- Fusion Monsters "returned to the hand" go to the Extra Deck instead.
    -- They still left the field, so they count too.
    local left_field = Duel.GetOperatedGroup():FilterCount(Card.IsLocation, nil, LOCATION_HAND + LOCATION_EXTRA)
    -- "And if you do": nothing more happens if no monster left the field.
    if left_field == 0 then return end

    -- "Negate the attack and end the Battle Phase", as Negate Attack does.
    if Duel.NegateAttack() then
        Duel.SkipPhase(1 - tp, PHASE_BATTLE, RESET_PHASE | PHASE_BATTLE_STEP, 1)
    end

    s.plan_return(e, tp, left_field)
end

-- "During the End Phase of this turn: Special Summon as many Explorers from
-- your hand as possible, up to the number that left the field." Registered on the player, so it happens even though this
-- Trap is in the GY by then. It ends with the turn either way.
function s.plan_return(e, tp, count)
    local regroup = Effect.CreateEffect(e:GetHandler())
    regroup:SetDescription(aux.Stringid(id, 0))
    -- FIELD + CONTINUOUS: it just happens, with no Chain to respond to.
    regroup:SetType(EFFECT_TYPE_FIELD + EFFECT_TYPE_CONTINUOUS)
    regroup:SetCode(EVENT_PHASE + PHASE_END)
    regroup:SetCountLimit(1)
    -- The label carries how many monsters to Summon.
    regroup:SetLabel(count)
    regroup:SetOperation(s.regroup_operation)
    regroup:SetReset(RESET_PHASE | PHASE_END)
    Duel.RegisterEffect(regroup, tp)
end

function s.can_regroup(card, e, tp)
    return card:IsSetCard(SET_LABYRINTH_EXPLORER)
        and card:IsMonster()
        and card:IsCanBeSpecialSummoned(e, 0, tp, false, false)
end

-- Summons as many as it can, up to the number that left the field: fewer if
-- there aren't enough Explorers in the hand or free Monster Zones. The player
-- picks which ones; they need not be the same monsters that left. Only the
-- hand counts, so a Fusion that went to the Extra Deck can't come back here,
-- but a Main Deck Explorer can take its place.
function s.regroup_operation(e, tp, eg, ep, ev, re, r, rp)
    local count = math.min(e:GetLabel(), Duel.GetLocationCount(tp, LOCATION_MZONE))
    -- Blue-Eyes Spirit Dragon limits a player to 1 Special Summon at a time.
    if Duel.IsPlayerAffectedByEffect(tp, CARD_BLUEEYES_SPIRIT) then
        count = math.min(count, 1)
    end
    if count <= 0 then return end
    local candidates = Duel.GetMatchingGroup(s.can_regroup, tp, LOCATION_HAND, 0, nil, e, tp)
    if #candidates == 0 then return end

    -- Shows both players which card's effect is happening.
    Duel.Hint(HINT_CARD, 0, id)
    count = math.min(count, #candidates)
    Duel.Hint(HINT_SELECTMSG, tp, HINTMSG_SPSUMMON)
    local chosen = candidates:Select(tp, count, count, nil)
    Duel.SpecialSummon(chosen, 0, tp, tp, false, false, POS_FACEUP)
end