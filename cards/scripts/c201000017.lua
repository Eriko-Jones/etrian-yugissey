-- FOE
-- Effect Monster
-- Cannot be Normal Summoned/Set. Must first be Special Summoned in Attack
-- Position (from your hand) to your opponent's field by Tributing 2 monsters
-- they control. The controller of this card cannot Normal or Flip Summon
-- monsters, and cannot declare an attack with other monsters. This card can attack
-- twice during each Battle Phase and must attack, if able. During each of
-- its controller's Standby Phases: This card gains 500 ATK.
-- If this card is destroyed and sent from the field to the GY: Place up to
-- 4 TP Counters on monsters you control, then you can Special Summon 1
-- "Labyrinth Explorer" monster from your hand, Deck or GY.
local s, id = GetID()

-- Shared by every card that uses TP Counters.
local COUNTER_TP = 0x1f0
-- Set on a monster once TP Counters are placed on it. The City of Etria
-- reads it: same number in every script that uses it.
local FLAG_TP_CHARGED = 0x1f00001
-- The "Labyrinth Explorer" archetype code.
local SET_LABYRINTH_EXPLORER = 0xe0f

local TRIBUTES_NEEDED = 2
local STANDBY_GAIN = 500
-- EXTRA_ATTACK counts attacks beyond the first: 1 makes 2 in total.
local EXTRA_ATTACKS = 1
local MAX_REWARD_COUNTERS = 4

-- Lets the Troubadour's search, and other cards, find this card.
s.listed_series = {SET_LABYRINTH_EXPLORER}
s.counter_place_list = {COUNTER_TP}

function s.initial_effect(card)
    -- Can't be Normal Summoned or Set: only its own Special Summon works.
    card:EnableUnsummonable()

    -- 1. The Special Summon from the hand to the opponent's field, by
    -- Tributing 2 of their monsters. SPSUMMON_PROC: a Summon procedure, like
    -- the Kaiju monsters' (not an effect: it uses no Chain).
    -- SPSUM_PARAM + target range (POS_FACEUP_ATTACK, 1): it is Summoned in
    -- face-up Attack Position to the opponent's field (1 = the other side).
    local invade = Effect.CreateEffect(card)
    invade:SetDescription(aux.Stringid(id, 0))
    invade:SetType(EFFECT_TYPE_FIELD)
    invade:SetCode(EFFECT_SPSUMMON_PROC)
    invade:SetProperty(EFFECT_FLAG_UNCOPYABLE + EFFECT_FLAG_SPSUM_PARAM)
    invade:SetRange(LOCATION_HAND)
    invade:SetTargetRange(POS_FACEUP_ATTACK, 1)
    invade:SetCondition(s.invade_condition)
    invade:SetTarget(s.invade_target)
    invade:SetOperation(s.invade_operation)
    card:RegisterEffect(invade)

    -- 2. "The controller of this card cannot Normal or Flip Summon
    -- monsters." FIELD effects on a player: (1, 0) is whoever controls this
    -- card at the time, so they follow FOE if control changes. Normal
    -- Summons include Tribute Summons. Setting and Special Summons are still
    -- allowed; a Set monster can still be flipped face-up by an attack or an
    -- effect, just not Flip Summoned.
    local no_normal_summon = Effect.CreateEffect(card)
    no_normal_summon:SetType(EFFECT_TYPE_FIELD)
    no_normal_summon:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
    no_normal_summon:SetCode(EFFECT_CANNOT_SUMMON)
    no_normal_summon:SetRange(LOCATION_MZONE)
    no_normal_summon:SetTargetRange(1, 0)
    card:RegisterEffect(no_normal_summon)

    local no_flip_summon = no_normal_summon:Clone()
    no_flip_summon:SetCode(EFFECT_CANNOT_FLIP_SUMMON)
    card:RegisterEffect(no_flip_summon)

    -- 3. "... and cannot declare an attack with other monsters." On the
    -- controller's monsters (LOCATION_MZONE, 0), Tokens included.
    local no_attacks = Effect.CreateEffect(card)
    no_attacks:SetType(EFFECT_TYPE_FIELD)
    no_attacks:SetCode(EFFECT_CANNOT_ATTACK_ANNOUNCE)
    no_attacks:SetRange(LOCATION_MZONE)
    no_attacks:SetTargetRange(LOCATION_MZONE, 0)
    no_attacks:SetTarget(s.other_monster)
    card:RegisterEffect(no_attacks)

    -- 4. "This card can attack twice during each Battle Phase."
    local double_attack = Effect.CreateEffect(card)
    double_attack:SetType(EFFECT_TYPE_SINGLE)
    double_attack:SetCode(EFFECT_EXTRA_ATTACK)
    double_attack:SetValue(EXTRA_ATTACKS)
    card:RegisterEffect(double_attack)

    -- "... and must attack, if able." The engine forces the first attack;
    -- whether it also forces the second is the engine's call (see the reply).
    local must_attack = Effect.CreateEffect(card)
    must_attack:SetType(EFFECT_TYPE_SINGLE)
    must_attack:SetCode(EFFECT_MUST_ATTACK)
    card:RegisterEffect(must_attack)

    -- 5. "During each of its controller's Standby Phases: gains 500 ATK."
    -- Forced. The gains build up turn after turn.
    local grow = Effect.CreateEffect(card)
    grow:SetDescription(aux.Stringid(id, 1))
    grow:SetCategory(CATEGORY_ATKCHANGE)
    grow:SetType(EFFECT_TYPE_FIELD + EFFECT_TYPE_TRIGGER_F)
    grow:SetCode(EVENT_PHASE + PHASE_STANDBY)
    grow:SetRange(LOCATION_MZONE)
    grow:SetCountLimit(1)
    grow:SetCondition(s.grow_condition)
    grow:SetOperation(s.grow_operation)
    card:RegisterEffect(grow)

    -- 6. "If this card is destroyed and sent from the field to the GY."
    -- It goes to its owner's GY, so "you" here is the owner: the player
    -- who Summoned it to the opponent's field.
    local spoils = Effect.CreateEffect(card)
    spoils:SetDescription(aux.Stringid(id, 2))
    spoils:SetCategory(CATEGORY_COUNTER + CATEGORY_SPECIAL_SUMMON)
    spoils:SetType(EFFECT_TYPE_SINGLE + EFFECT_TYPE_TRIGGER_F)
    spoils:SetCode(EVENT_TO_GRAVE)
    spoils:SetCondition(s.spoils_condition)
    spoils:SetTarget(s.spoils_target)
    spoils:SetOperation(s.spoils_operation)
    card:RegisterEffect(spoils)
end

-- The opponent's monsters that can be Tributed.
local function tributes_for(tp)
    return Duel.GetMatchingGroup(Card.IsReleasable, tp, 0, LOCATION_MZONE, nil)
end

-- A pair of Tributes only works if it leaves a free zone on the opponent's
-- field for this card. sg: the monsters picked so far.
function s.leaves_room(sg, e, tp, mg)
    return Duel.GetMZoneCount(1 - tp, sg, tp) > 0
end

-- c: this card, in the hand of the player who would Summon it.
function s.invade_condition(e, card)
    if card == nil then return true end
    local tp = card:GetControler()
    local tributes = tributes_for(tp)
    return aux.SelectUnselectGroup(tributes, e, tp, TRIBUTES_NEEDED, TRIBUTES_NEEDED, s.leaves_room, 0)
end

-- Picks the 2 Tributes. KeepAlive + SetLabelObject hand them to the
-- operation below. Returning false cancels the Summon.
function s.invade_target(e, tp, eg, ep, ev, re, r, rp, chk, card)
    local tributes = tributes_for(tp)
    local chosen = aux.SelectUnselectGroup(tributes, e, tp, TRIBUTES_NEEDED, TRIBUTES_NEEDED,
        s.leaves_room, 1, tp, HINTMSG_RELEASE, nil, nil, true)
    if #chosen < TRIBUTES_NEEDED then return false end
    chosen:KeepAlive()
    e:SetLabelObject(chosen)
    return true
end

function s.invade_operation(e, tp, eg, ep, ev, re, r, rp, card)
    local chosen = e:GetLabelObject()
    if not chosen then return end
    Duel.Release(chosen, REASON_COST)
    chosen:DeleteGroup()
end

-- Every monster of the controller except this card.
function s.other_monster(e, card)
    return card ~= e:GetHandler()
end

function s.grow_condition(e, tp, eg, ep, ev, re, r, rp)
    return Duel.GetTurnPlayer() == e:GetHandler():GetControler()
end

-- The gains stay until it leaves the field or is flipped face-down, and
-- stay if control changes.
function s.grow_operation(e, tp, eg, ep, ev, re, r, rp)
    local itself = e:GetHandler()
    if not (itself:IsRelateToEffect(e) and itself:IsFaceup()) then return end
    local atk_gain = Effect.CreateEffect(itself)
    atk_gain:SetType(EFFECT_TYPE_SINGLE)
    atk_gain:SetCode(EFFECT_UPDATE_ATTACK)
    atk_gain:SetValue(STANDBY_GAIN)
    atk_gain:SetReset(RESET_EVENT | RESETS_STANDARD)
    itself:RegisterEffect(atk_gain)
end

function s.spoils_condition(e, tp, eg, ep, ev, re, r, rp)
    local itself = e:GetHandler()
    return itself:IsReason(REASON_DESTROY) and itself:IsPreviousLocation(LOCATION_ONFIELD)
end

function s.spoils_target(e, tp, eg, ep, ev, re, r, rp, chk)
    if chk == 0 then return true end
    Duel.SetPossibleOperationInfo(0, CATEGORY_COUNTER, nil, MAX_REWARD_COUNTERS, 0, COUNTER_TP)
    Duel.SetPossibleOperationInfo(0, CATEGORY_SPECIAL_SUMMON, nil, 1, tp, LOCATION_HAND + LOCATION_DECK + LOCATION_GRAVE)
end

-- A face-up monster of yours with room for another TP Counter.
function s.has_room(card)
    return card:IsFaceup() and card:IsCanAddCounter(COUNTER_TP, 1)
end

function s.reinforce_filter(card, e, tp)
    return card:IsSetCard(SET_LABYRINTH_EXPLORER)
        and card:IsMonster()
        and card:IsCanBeSpecialSummoned(e, 0, tp, false, false)
end

function s.spoils_operation(e, tp, eg, ep, ev, re, r, rp)
    s.place_reward_counters(tp)

    -- "Then you can Special Summon 1 Labyrinth Explorer monster from your
    -- hand, Deck or GY." Optional, so the player is asked.
    if Duel.GetLocationCount(tp, LOCATION_MZONE) <= 0 then return end
    local candidates = Duel.GetMatchingGroup(aux.NecroValleyFilter(s.reinforce_filter), tp,
        LOCATION_HAND + LOCATION_DECK + LOCATION_GRAVE, 0, nil, e, tp)
    if #candidates == 0 or not Duel.SelectYesNo(tp, aux.Stringid(id, 4)) then return end
    -- "Then": the Summon is a separate step after the counters.
    Duel.BreakEffect()
    Duel.Hint(HINT_SELECTMSG, tp, HINTMSG_SPSUMMON)
    local chosen = candidates:Select(tp, 1, 1, nil)
    Duel.SpecialSummon(chosen, 0, tp, tp, false, false, POS_FACEUP)
end

-- "Place up to 4 TP Counters on monsters you control": one at a time, on
-- any of your monsters that can hold TP Counters and have room, split
-- however the player likes. After the first, the player can stop.
function s.place_reward_counters(tp)
    for placed = 1, MAX_REWARD_COUNTERS do
        local candidates = Duel.GetMatchingGroup(s.has_room, tp, LOCATION_MZONE, 0, nil)
        if #candidates == 0 then return end
        if placed > 1 and not Duel.SelectYesNo(tp, aux.Stringid(id, 3)) then return end
        Duel.Hint(HINT_SELECTMSG, tp, HINTMSG_COUNTER)
        local chosen = candidates:Select(tp, 1, 1, nil):GetFirst()
        chosen:AddCounter(COUNTER_TP, 1)
        -- Lets the City's return tell it has had counters.
        chosen:RegisterFlagEffect(FLAG_TP_CHARGED, RESET_EVENT | RESETS_STANDARD, 0, 1)
    end
end