# Playtest checklist: Act I quests and dialogue

> **Since milestone 3 the placeholder story below is gone:** the real Act I quests
> (1-01 to 1-06 and three side quests) replaced it; play them with
> `docs/playtest-checklist-act1-quests.md`. The dialogue box, co-op prompt, bubbles and
> placeholder-look checks here still apply, with those quests.

For a non-programmer. Tick each box; if something looks wrong, note what you did and
what you saw. The story is a placeholder (every line is in
`content/dialogue/act1.json`, ready to rewrite). If a step needs a higher level, open
the debug console (`) and type `level 4`.

## People and places
(Since milestone 2 the Act I people live in the new zones: see
docs/playtest-checklist-act1-zones.md for the maps.)
- [ ] At the Crossing (south of Millbrook): a **Guild Board** (blue board on posts,
      "!" over it), **Warden Iska Dorne** (blue, Floor Guild), **Sabra Venn** (red,
      Ember Hand). In Millbrook: **Ilyth the Seer** (pale blue, Vael); Hilda, Rowan,
      Maren and Healer Wenna are grey (townsfolk).
- [ ] In Deepcut (east of the Crossing, past the Road to Deepcut): the **Mine Board**
      (ochre), **Foreman Hadda Brannoc** (ochre), the **ore caravan** (a wagon) and the
      **Collapsed Shaft**. On the Windsteppe (west of the Crossing): the **Vael
      Standing Stone**.
- [ ] Each has its name above it. Standing next to one shows "[E] Talk" ("[E] Read" for
      boards, "[E] Use" for objects).

## Dialogue
- [ ] Talk to Warden Dorne (E, at the Crossing): a paper box at the bottom of the screen shows a blue
      frame with "WD", her name, "Floor Guild", and what she says.
- [ ] Pick "What is the Floor Guild?": her answer, then **Continue**, then **Back**
      returns to her greeting. **Goodbye** closes it. Walking away closes it too.
- [ ] Ilyth also has a question to ask.

## The main chain
- [ ] **Guild Board** → "! The Guild's Summons": the offer says "Main quest ·
      The Crossing", lists the objective and reward, and the buttons read **Take the
      notice** / **Leave it pinned**. Take it: it appears on the tracker (right side).
- [ ] Talk to Dorne: the tracker says to return; "?" over Dorne. Hand it in.
- [ ] Dorne → **Ash on the East Road**. Choose **Not today** first: she answers, then the
      offer is still there. Accept it. In Greenfields (east of Millbrook), three spots glow (a cyan ring
      with "?"). Stand beside one: "[E] Examine". Press E: you describe what you find
      (your own portrait). The tracker counts 1/3, 2/3, 3/3. Hand in to Dorne.
- [ ] Sabra Venn → **The Ember Hand's Writ**: you get a **Sealed Writ** in your bag.
      Talk to Foreman Brannoc: she takes it ("Delivered"), and you hand the quest in
      to her.
- [ ] Brannoc → **Ore for Millbrook**. Talk to the caravan: it says it's setting off and
      starts rolling west down Deepcut's street, with a health bar. Walk more than 6
      tiles away: it waits. Stay close: it walks to the glowing spot by the canyon
      gate. The Salamander Hounds there go for the caravan; fight them off (healing
      spells work on it). On arrival the quest is ready: hand it in to **Dorne** at
      the Crossing.
- [ ] Let the caravan die once (let the hounds have it and stand back): "lost!", the quest
      shows **failed** in the tracker and the log, Brannoc shows "!" again with
      "(try again)" and a different offer line, and the caravan is back at the camp
      about 5 s later. Accept again and finish it.
- [ ] Ilyth → **What the Stone Remembers** (level 3): use the standing stone on the
      Windsteppe (you describe a vision), kill three iron wolves, hand in to Ilyth: the "End of Act I (prototype)"
      announcement, and Dorne greets you differently afterwards.

## Side quests
- [ ] Mine Board → **The Collapsed Shaft**: use the shaft, hand in at the board ("?").
- [ ] Guild Board → **Guild Patrol: The Bridge**: walk to the north bridge (it glows), hand
      in to Dorne.
- [ ] Mine Board → **Bandits on the Ore Road** (level 3): two brutes at the bandit camp,
      hand in to Brannoc.
- [ ] The quest log (L) lists **Main quests** and **Side quests** separately, each with
      its area; Rowan's and Maren's quests still work as before (side quests).

## Co-op (two or more players, see docs/local-multiplayer-testing.md)
- [ ] When one player talks to someone, the others see a speech bubble over that NPC;
      only the talker gets the dialogue box.
- [ ] When one player accepts a quest, every other player in the same map who can take it
      gets a note at the top of the screen: "<name> took on a quest. Join them?" with
      **Join** / **Not now**. Join works from anywhere in the map.
- [ ] Progress counts for party members on the quest who are nearby (about 15 tiles):
      kills, talks, examined spots, a delivery, the caravan's arrival. A player far
      away doesn't get it.
- [ ] Each player hands in for themselves and gets their own rewards.
- [ ] Leave and rejoin: each player's quests (and examined spots) are as they left them.

## Playtest fixes (8 Dec 2026)

- [ ] There is only one Maren Voss, in Millbrook (1-01 and 1-02). At the Crossing, Warden Dorne gives 1-03 and 1-06.
- [ ] After handing in 1-04, read the Guild Board at the Crossing. 1-05 is offered there; hand it in to Maren Voss in Millbrook.
- [ ] After finishing 1-03, Saran tells you to go back to the Guild Board. With no main quest active, the quest tracker shows "Next:" with the quest and where to start it.
- [ ] Kill a wolf near Millbrook, wait a few minutes and come back: it doesn't return. Quit, reload the world: it is still gone.
- [ ] Millbrook's wolves and boars walk longer rounds around the town.
- [ ] Take 1-01 or 1-05: their beasts appear near Millbrook. Hand the quest in: they are gone.
- [ ] In multiplayer, one player kills a Millbrook wolf. It is gone for everyone.
- [ ] In a new world, after the opening fight, the Crossing's song plays once in Millbrook, then the Millbrook music returns. Leave and come back: it doesn't play again.
- [ ] Kill something and walk up to its drop: "[E] Pick up" shows over it (your controller's button when you use one). Point the mouse at a drop further away: "Get closer, then [E]".
- [ ] Open Hilda's shop ("Browse goods"). The shop sits on the left and the book opens to its right, so nothing covers the Equipment page.
- [ ] Rowan's and Maren's old quests (Word to Hilda, Wolves at the Gate, Goblin Fetishes, The Bandit Camp) need level 12 and give level-12 rewards; The Beast of Greenfields needs 14.
