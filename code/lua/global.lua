-- Runs in every duel (code/lua/global.lua).
--
-- Fix for a coin bug in the game: playing any mod card paid "Enemy cards
-- destroyed outside battle" coins.
--
-- The game reports duel events to its coin tracker as numbers, where the
-- first digits say what happened and the rest is a count or a card ID:
--   1,000,000,000 + card ID    you took effect damage from this card
--   1,300,000,000 + card ID    this card's effect is resolving
--   1,500,000,000 + count      this many enemy cards destroyed outside battle
-- The reader assumes card IDs are 8 digits (below 100,000,000), like official
-- cards. Mod Maker cards are 9 digits (201,000,001 and up), so the ID spills
-- into the next "what happened" digits. A Labyrinth Explorer card resolving,
-- 1,300,000,000 + 201,000,012 = 1,501,000,012, reads as "1,000,012 enemy cards
-- destroyed outside battle" (the game caps it at 100): about 40 coins at once.
--
-- This wraps the one function that sends those numbers and, for the misread
-- ones only, keeps the kind of event but drops the card ID (sends 0). The
-- real counts are tiny, so they can't be mistaken for an ID:
--   1,501,000,000 to 1,599,999,999: a mod card resolving -> 1,300,000,000
--   1,401,000,000 to 1,499,999,999: a 1xx,xxx,xxx card resolving (the game's
--     own cards with 9-digit IDs) -> 1,300,000,000
--   1,201,000,000 to 1,299,999,999: effect damage from a mod card
--     -> 1,000,000,000
-- What's lost: the coin tracker no longer knows WHICH mod card resolved or
-- dealt damage, only that one did. No coin milestone needs the card's ID.
local MILLION = 1000000
local GROUP = 100000000
local send_hint = Duel.Hint

Duel.Hint = function(kind, player, value, ...)
	if kind == HINT_MESSAGE and type(value) == "number" and value % GROUP >= MILLION then
		if value >= 15 * GROUP + MILLION and value < 16 * GROUP then
			value = 13 * GROUP
		elseif value >= 14 * GROUP + MILLION and value < 15 * GROUP then
			value = 13 * GROUP
		elseif value >= 12 * GROUP + MILLION and value < 13 * GROUP then
			value = 10 * GROUP
		end
	end
	return send_hint(kind, player, value, ...)
end