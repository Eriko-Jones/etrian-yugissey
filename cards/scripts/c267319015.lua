-- Keep Fighting!
-- Quick-Play Spell
-- Fusion Summon 1 "Labyrinth Explorer" Fusion Monster from your Extra Deck,
-- by returning Fusion Materials listed on it from your field to the hand.
-- You can banish this card from your GY; add 1 "Labyrinth Explorer" card, or
-- 1 card that mentions it, from your Deck to your hand.
-- You can only use 1 "Keep Fighting!" effect per turn, and only once that
-- turn.
local s, id = GetID()

-- The "Labyrinth Explorer" archetype code.
local SET_LABYRINTH_EXPLORER = 0xe0f

-- Lets the Troubadour's search, and other cards, find this card.
s.listed_series = {SET_LABYRINTH_EXPLORER}

function s.initial_effect(card)
    -- 1. The Fusion Summon. Fusion.CreateSummonEff builds a complete
    -- "Fusion Summon" Spell activation, with the engine's own checks for
    -- materials and Fusion Substitutes:
    --   s.fusion_filter: which Fusion Monsters it can Summon.
    --   s.material_filter: which cards may be used as materials.
    --   s.return_materials: what happens to the materials (here: to the hand
    --   instead of the GY).
    local regroup = Fusion.CreateSummonEff(card, s.fusion_filter, s.material_filter, nil, s.return_materials)
    -- The shared once per turn (see s.not_used_this_turn below).
    regroup:SetCondition(s.not_used_this_turn)
    regroup:SetCost(s.use_up_turn)
    card:RegisterEffect(regroup)

    -- 2. "Banish this card from your GY; add 1 card from your Deck."
    -- IGNITION from the GY: activated in your Main Phase.
    local resupply = Effect.CreateEffect(card)
    resupply:SetDescription(aux.Stringid(id, 0))
    resupply:SetCategory(CATEGORY_TOHAND + CATEGORY_SEARCH)
    resupply:SetType(EFFECT_TYPE_IGNITION)
    resupply:SetRange(LOCATION_GRAVE)
    resupply:SetCondition(s.not_used_this_turn)
    resupply:SetCost(s.banish_and_use_up_turn)
    resupply:SetTarget(s.resupply_target)
    resupply:SetOperation(s.resupply_operation)
    card:RegisterEffect(resupply)
end

-- "You can only use 1 Keep Fighting! effect per turn, and only once that
-- turn." A count limit on each effect can't be shared here: the activation
-- needs the OATH kind (so a negated activation still counts) and the engine
-- keeps that count apart from the GY effect's. Instead, using either effect
-- puts a flag on the player until the end of the turn, and both effects
-- check it. Being on the player, it covers every copy of the card.
function s.not_used_this_turn(e, tp, eg, ep, ev, re, r, rp)
    return Duel.GetFlagEffect(tp, id) == 0
end

local function mark_used(tp)
    Duel.RegisterFlagEffect(tp, id, RESET_PHASE | PHASE_END, 0, 1)
end

-- Set as part of the cost, so it counts even if the card is negated.
function s.use_up_turn(e, tp, eg, ep, ev, re, r, rp, chk)
    if chk == 0 then return true end
    mark_used(tp)
end

-- The GY effect's cost: banish this card (aux.bfgcost, a ready-made cost),
-- and use up the turn.
function s.banish_and_use_up_turn(e, tp, eg, ep, ev, re, r, rp, chk)
    if chk == 0 then return aux.bfgcost(e, tp, eg, ep, ev, re, r, rp, 0) end
    aux.bfgcost(e, tp, eg, ep, ev, re, r, rp, 1)
    mark_used(tp)
end

function s.fusion_filter(card)
    return card:IsSetCard(SET_LABYRINTH_EXPLORER)
end

-- Only materials on your field, and only ones that can go back to the hand.
function s.material_filter(card)
    return card:IsLocation(LOCATION_ONFIELD) and card:IsAbleToHand()
end

-- Called with the chosen materials (sg) before the Summon. Sending them to
-- the hand here, then clearing sg, stops the engine sending them to the GY.
-- The REASON_MATERIAL + REASON_FUSION flags mark them as used as Fusion
-- Materials, for cards that care about that.
function s.return_materials(e, fusion, tp, materials)
    Duel.SendtoHand(materials, nil, REASON_EFFECT + REASON_MATERIAL + REASON_FUSION)
    materials:Clear()
end

-- A card the search can add: a "Labyrinth Explorer" card, or a card that
-- mentions the archetype (s.listed_series in its script).
function s.search_filter(card)
    return (card:IsSetCard(SET_LABYRINTH_EXPLORER) or card:ListsArchetype(SET_LABYRINTH_EXPLORER))
        and card:IsAbleToHand()
end

function s.resupply_target(e, tp, eg, ep, ev, re, r, rp, chk)
    if chk == 0 then
        return Duel.IsExistingMatchingCard(s.search_filter, tp, LOCATION_DECK, 0, 1, nil)
    end
    Duel.SetOperationInfo(0, CATEGORY_TOHAND, nil, 1, tp, LOCATION_DECK)
end

function s.resupply_operation(e, tp, eg, ep, ev, re, r, rp)
    Duel.Hint(HINT_SELECTMSG, tp, HINTMSG_ATOHAND)
    local chosen = Duel.SelectMatchingCard(tp, s.search_filter, tp, LOCATION_DECK, 0, 1, 1, nil)
    if #chosen == 0 then return end
    Duel.SendtoHand(chosen, nil, REASON_EFFECT)
    -- A card added from the Deck is always shown to the opponent.
    Duel.ConfirmCards(1 - tp, chosen)
end