# CombatCart — Brainstorming Log

**Game Concept:** *CombatCart* — A gritty wasteland / *Mad Max*-inspired cross-platform multiplayer kart combat-racer built in **Godot**, blending high-speed arcade racing with a scrap-economy shop, track-altering weapons, diegetic war-rig visuals, and hazardous "Trailblazer" front-running.  
**Panel:** Lead Game Designer, Play Tester, UI/UX Designer, Tangential Game Designer, Scribe, Neutral Moderator.

---

## Locked-In Decisions & Core Pillars

### Theme & Aesthetic
- **Gritty Wasteland / Mad Max:** Welded scrap metal, roaring engines, dust clouds, fire, nitro, jury-rigged war-carts, and treacherous desert/industrial tracks.

### Technical & Multiplayer Architecture
- **Engine:** Godot (cross-platform).
- **Networking Model:** Player-hosted lobby on one player's machine.
- **Joining:** Support both **lobby codes / UPnP** (for internet play) and **direct IP** (for LAN / same-network play).

### Core Gameplay Pillars
1. **No Stun-Lock Blender:** Prevent chain-stuns in the pack via post-hit recovery/invulnerability so a single hit doesn't chain-drop a player unfairly.
2. **Exciting 1st Place ("The Trailblazer"):** Front-running is dangerous and thrilling—1st place blazes the path through actively hazardous wasteland environments.
3. **Economy & Shop Loop (Replaces Random Weapon Boxes):**
   - No random item boxes.
   - Start with a small amount of `$` (or Scrap) and earn more from **placement**, **Leader Bounties**, and combat/survival hooks.
   - **Anti-Snowball Design:** Pair placement payouts with **Bounties** on leaders and **expensive consumable ammo** for heavy weapons so trailing players stay dangerous across a cup.
   - **Shop Format:** **Staples + Limited-Stock Specials** — essentials (ammo, boost, basic gear) are always available, alongside 2–3 contested limited-stock specials each round.
4. **Bought Counterplay:** Defensive counterplay comes from **purchased gear** (e.g., flares, welded armor plates, smoke screens, rear bumpers) rather than a free twitch-parry button—clean for both economy depth and P2P network latency.
5. **Track-Altering Weapons:** Heavy/special weapons leave persistent scars and changes on the track across laps.
6. **Diegetic Kart Tells:** Weapons, remaining ammo, armor plates, nitro canisters, and threat warnings are shown directly on the kart chassis and via spatial 3D audio.

---

## Cut / Rejected Ideas
- ~~Random Mario Kart–style weapon boxes~~ → Replaced by the between-race economy & shop.
- ~~Radial Threat Arcs~~ → Cut; replaced by diegetic kart tells and spatial 3D audio.
- ~~Free universal parry button~~ → Replaced by bought defensive counterplay gear.

---

## Active Exploration (Session 3: Wasteland Mechanics & Systems)

### 1. Kart Hardpoints / Slot Architecture *(Lead Game Designer)*
To keep controls snappy and diegetic visuals readable, each War-Cart could use **3–4 clear physical hardpoints**:
- **Front / Hood Slot (Offense or Plow):** Harpoon, Scrap Cannon, Sawblade Ram, or Bulldozer Plow.
- **Rear / Bumper Slot (Defense / Obstacles):** Oil Slick, Spike Strip, Mine Dropper, Smoke Screen, or Flare Launcher.
- **Roof / Turret Slot (Heavy / Special):** Mortar, Homing Thunder-Spears, or Flamethrower.
- **Chassis / Engine (Passive Upgrades):** Nitro Tank, Welded Armor Plates (visibly fall off when absorbing hits!), Knobby Off-Road Tires.

### 2. Sample Wasteland Shop: Staples vs. Limited-Stock Specials *(Lead + Tangential)*
- **Staples (Always in Stock):**
  - *Ammo Refills* (Scrap Shells, Oil Drums, Flares).
  - *Nitro Canisters* (consumable boost charges).
  - *Welded Scrap Armor* (absorbs 1–2 hits; chunks visibly fly off on impact).
  - *Chaff / Flare Dispenser* (bought counterplay: breaks lock-on / deflects incoming rockets).
  - *Spiked Bumper / Plow* (increases ram force + clears light track debris).
- **Limited-Stock Specials (1–2 per round in the Black Market):**
  - *Bridge-Buster Mortar (Track-Altering):* Blasts craters or collapses fragile catwalks for remaining laps.
  - *Napalm Tanker (Track-Altering):* Leaves a burning fire wall across a choke point that persists for a full lap.
  - *Grinder Harpoon:* Tethers to a kart ahead to slingshot past them—or rip off one of their armor plates!
  - *Shortcut Breacher (Battering Charge):* Blows open chained-shut wasteland gates/barricades to unlock a permanent shortcut for the race.

### 3. Wasteland "Trailblazer" Hazards for 1st Place *(Play Tester + Tangential)*
- **Sandstorm / Dust Front:** 1st place drives into the thickest edge of shifting dust or collapsing scrap arches; blasting through clears a brief slipstream/path—or triggers falling rusted girders behind them.
- **Awakening Scavenger Turrets & Roadblocks:** Automated wasteland turrets lock onto the *first* kart crossing a sector (giving 1st place a thrilling dodge/flare check, or a chance to shoot the turret down).
- **Unbroken Minefields / Unstable Salt Crusts:** Fresh fragile bridges or unstable oil-slick crusts crack under the leader's wheels, turning the track behind them into a treacherous gauntlet for 2nd–4th.
- **Risk/Reward Payoff:** Blazing the trail first also lets the leader grab **untouched Scrap Caches / Bounties** on the hazardous line!

### 4. Diegetic Wasteland UX & Audio *(UI/UX Designer)*
- **Visual Damage & State:** Welded armor plates rattle and spark, then fly off on impact. Nitro tanks hiss with blue flame when primed. Empty weapon racks clatter dry when you pull the trigger.
- **Shop UI Vibe:** A gritty, fast **"Scrapyard Garage" Pit-Stop screen** where your 3D cart sits on a lift—clicking an item literally welds/bolts it onto your rig in real time with a spark sound, and you see friends' avatars hovering/snatching the Limited-Stock Specials live!

---

## Open Questions for Next Round
1. **Hardpoint / Control Complexity:** How many active combat buttons feels right? (e.g., **2 active slots** — Front/Weapon + Rear/Counterplay — plus Boost, keeping gamepad & keyboard controls effortless?)
2. **Cup Structure & Race Length:** How many races per Cup (e.g., 3–5 races?), how many laps per race, and do **upgrades persist** for the whole Cup and reset for the next Cup?
3. **Kart Destruction / Health:** Can a kart actually be **wrecked/exploded** (with a fast respawn + bounty payout to the killer), or is it purely Mario Kart–style spinout/slowdown without full wrecks?
4. **In-Race Scrap / Currency:** Should players also be able to snag small bits of `$`/Scrap *during* the race (e.g., risky Trailblazer lines or dropped by wrecked rivals), or earn `$` strictly at the end of each race?
