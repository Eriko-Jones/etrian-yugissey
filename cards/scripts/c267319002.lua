-- Labyrinth Explorer - Protector
-- If this card is Summoned or flipped face-up: Place 3 TP Counters on this
-- card (max. 3) and change it to Defense Position. While this card has a TP
-- Counter, your opponent cannot attack "Labyrinth Explorer" monsters you
-- control other than this card. Once per turn: If a "Labyrinth Explorer"
-- monster you control would be destroyed by battle or an opponent's card
-- effect, you can remove 1 TP Counter from this card instead.
local s, id = GetID()

-- Must match the TP Counter ID used by every other card that uses them.
local COUNTER_TP = 0x1f0
-- Set on an Explorer once its Summon counters are placed. The City of Etria
-- reads it: same number in every script that uses it.
local FLAG_TP_CHARGED = 0x1f00001
-- The "Labyrinth Explorer" archetype code. Give each card in the archetype
-- this setcode in the Mod Maker, this one included.
local SET_LABYRINTH_EXPLORER = 0xe0f
local COUNTERS_ON_SUMMON = 4
local REPLACEMENTS_PER_TURN = 1
local COUNTERS_PER_REPLACEMENT = 2
-- System string 96: "Use the effect of [card]?"
local PROMPT_USE_EFFECT = 96

s.listed_series = {SET_LABYRINTH_EXPLORER}
s.counter_place_list = {COUNTER_TP}

function s.initial_effect(card)
    card:EnableCounterPermit(COUNTER_TP)
    -- It can hold at most as many TP Counters as it gets when Summoned.
    card:SetCounterLimit(COUNTER_TP, COUNTERS_ON_SUMMON)

    -- 1. "If this card is Summoned or flipped face-up: Place 3 TP Counters
    -- and change it to Defense Position." Forced, as on the last card.
    -- EVENT_FLIP covers Flip Summons too, so that event is left out.
    local charge = Effect.CreateEffect(card)
    charge:SetDescription(aux.Stringid(id, 0))
    charge:SetCategory(CATEGORY_COUNTER + CATEGORY_POSITION)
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

    -- 2. "While this card has a TP Counter, your opponent cannot attack other
    -- Labyrinth Explorer monsters."
    -- A FIELD effect on the opponent's monsters (target range 0, MZONE):
    -- they cannot pick the cards s.protected_from_attack says yes to.
    local shield = Effect.CreateEffect(card)
    shield:SetType(EFFECT_TYPE_FIELD)
    shield:SetCode(EFFECT_CANNOT_SELECT_BATTLE_TARGET)
    shield:SetRange(LOCATION_MZONE)
    shield:SetTargetRange(0, LOCATION_MZONE)
    shield:SetCondition(s.has_tp)
    shield:SetValue(s.protected_from_attack)
    card:RegisterEffect(shield)

    -- 3. "Once per turn: ... remove 1 TP Counter from this card instead."
    -- A replacement effect: it runs in place of the destruction, so it uses
    -- no Chain. SetCountLimit(1): once per turn.
    local cover = Effect.CreateEffect(card)
    cover:SetType(EFFECT_TYPE_CONTINUOUS + EFFECT_TYPE_FIELD)
    cover:SetCode(EFFECT_DESTROY_REPLACE)
    cover:SetRange(LOCATION_MZONE)
    cover:SetCountLimit(REPLACEMENTS_PER_TURN)
    cover:SetTarget(s.cover_target)
    cover:SetValue(s.cover_value)
    cover:SetOperation(s.cover_operation)
    card:RegisterEffect(cover)
end

function s.charge_target(e, tp, eg, ep, ev, re, r, rp, chk)
    if chk == 0 then return true end
    local itself = e:GetHandler()
    Duel.SetOperationInfo(0, CATEGORY_COUNTER, nil, COUNTERS_ON_SUMMON, 0, COUNTER_TP)
    Duel.SetOperationInfo(0, CATEGORY_POSITION, itself, 1, 0, 0)
end

function s.charge_operation(e, tp, eg, ep, ev, re, r, rp)
    local itself = e:GetHandler()
    if not (itself:IsRelateToEffect(e) and itself:IsFaceup()) then return end
    itself:AddCounter(COUNTER_TP, COUNTERS_ON_SUMMON)
    -- Marks it as charged, so the City's return can tell it from a
    -- monster still waiting for its counters.
    itself:RegisterFlagEffect(FLAG_TP_CHARGED, RESET_EVENT | RESETS_STANDARD, 0, 1)
    -- Already in Defense Position (flipped by an attack, say): nothing to change.
    if itself:IsAttackPos() then
        Duel.ChangePosition(itself, POS_FACEUP_DEFENSE)
    end
end

-- A face-down card's archetype is hidden, so only face-up ones are protected.
function s.is_labyrinth_explorer(card)
    return card:IsFaceup() and card:IsSetCard(SET_LABYRINTH_EXPLORER)
end

-- e: the shield effect. card: a monster the opponent might attack.
-- "While this card has a TP Counter": checked all the time, so the shield
-- drops the moment its last counter is spent and comes back if it's refilled.
function s.has_tp(e)
    return e:GetHandler():GetCounter(COUNTER_TP) > 0
end

function s.protected_from_attack(e, card)
    return s.is_labyrinth_explorer(card) and card ~= e:GetHandler()
end

-- A monster this effect may save: a face-up Labyrinth Explorer of yours on
-- the field, being destroyed by battle or by an opponent's effect, and not
-- already saved by another replacement effect.
function s.can_be_covered(card, tp)
    return s.is_labyrinth_explorer(card)
        and card:IsControler(tp)
        and card:IsLocation(LOCATION_MZONE)
        and s.destroyed_by_battle_or_opponent(card, tp)
        and not card:IsReason(REASON_REPLACE)
end

-- Battle counts whoever attacked. An effect only counts if the opponent's:
-- your own effects, like the Ronin's End Phase upkeep, can't be stopped.
function s.destroyed_by_battle_or_opponent(card, tp)
    if card:IsReason(REASON_BATTLE) then return true end
    return card:IsReason(REASON_EFFECT) and card:GetReasonPlayer() == 1 - tp
end

-- eg holds every card about to be destroyed. One counter saves one monster,
-- so if several Labyrinth Explorers are hit at once (Dark Hole), the player
-- picks which one, and the rest are destroyed.
function s.cover_target(e, tp, eg, ep, ev, re, r, rp, chk)
    local itself = e:GetHandler()
    if chk == 0 then
        return eg:IsExists(s.can_be_covered, 1, nil, tp)
            and itself:IsCanRemoveCounter(tp, COUNTER_TP, COUNTERS_PER_REPLACEMENT, REASON_EFFECT)
    end
    -- "You can": the player is asked. Saying no uses none of the two a turn.
    if not Duel.SelectEffectYesNo(tp, itself, PROMPT_USE_EFFECT) then return false end

    Duel.Hint(HINT_SELECTMSG, tp, HINTMSG_DESREPLACE)
    local saved = eg:FilterSelect(tp, s.can_be_covered, 1, 1, nil, tp):GetFirst()
    -- The value function below reads the chosen monster from here.
    e:SetLabelObject(saved)
    return true
end

-- Asked once for each card in eg: true means "this one is not destroyed".
function s.cover_value(e, card)
    return card == e:GetLabelObject()
end

function s.cover_operation(e, tp, eg, ep, ev, re, r, rp)
    local itself = e:GetHandler()
    itself:RemoveCounter(tp, COUNTER_TP, COUNTERS_PER_REPLACEMENT, REASON_EFFECT + REASON_REPLACE)
end