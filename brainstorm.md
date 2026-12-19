# CombatCart — Brainstorming Log

**Game Concept:** *CombatCart* — A gritty wasteland / *Mad Max*-inspired cross-platform multiplayer kart combat-racer built in **Godot**, blending high-speed arcade racing with a scrap-economy shop, track-altering weapons, diegetic war-rig visuals, and hazardous "Trailblazer" front-running. Think Mad Max meets Mario Kart.
**Panel:** Lead Game Designer, Play Tester, UI/UX Designer, Tangential Game Designer, Scribe, Neutral Moderator.

---

## Locked-In Decisions & Core Pillars

### Theme & Aesthetic
- **Gritty Wasteland / Mad Max:** Welded scrap metal, roaring engines, dust clouds, fire, nitro, jury-rigged war-carts, and treacherous desert/industrial tracks.

### Technical & Multiplayer Architecture
- **Engine:** Godot (cross-platform).
- **Networking Model:** Player-hosted lobby on one player's machine.
- **Joining:** Simultaneously support both **lobby codes / UPnP** (for internet play) and **direct IP** (for LAN / same-network play).

### Core Gameplay Pillars
1. **No Stun-Lock Blender:** Prevent chain-stuns in the pack via post-hit recovery/invulnerability so a single hit doesn't chain-drop a player unfairly.
2. **Exciting 1st Place ("The Trailblazer"):** Front-running is dangerous and thrilling—1st place blazes the path through actively hazardous wasteland environments.
3. **Economy & Shop Loop (Replaces Random Weapon Boxes):**
   - No random item boxes.
   - **Decoupled Currency (Anti-Snowball):** Race placement awards **Cup Points** (to win the cup), **NOT** shop currency. Shop currency (**Scrap / `$`**) is earned strictly through **in-race performance, combat, survival, and wasteland risk-taking**—preventing the 1st-place leader from snowballing into permanently owning the best gear.
   - Start with a small amount of Scrap and earn more during races via combat hits, salvage, Trailblazer hazard clears, defensive counterplay, and bounties—paired with **expensive consumable ammo** for heavy weapons so trailing players stay dangerous across a cup.
   - **Shop Format:** **Staples + Limited-Stock Specials** — essentials (ammo, boost, basic gear) are always available, alongside 2–3 contested limited-stock specials each round.
4. **Bought Counterplay:** Defensive counterplay comes from **purchased gear** (e.g., flares, welded armor plates, smoke screens, rear bumpers) rather than a free twitch-parry button—clean for both economy depth and P2P network latency.
5. **Track-Altering Weapons:** Heavy/special weapons leave persistent scars and changes on the track across laps.
6. **Diegetic Kart Tells:** Weapons, remaining ammo, armor plates, nitro canisters, and threat warnings are shown directly on the kart chassis and via spatial 3D audio.

---

## Cut / Rejected Ideas
- ~~Random Mario Kart–style weapon boxes~~ → Replaced by the between-race economy & shop.
- ~~Placement-based currency payouts~~ → Replaced by action/performance-based Scrap income so 1st place doesn't snowball into permanently dominating the shop (placement awards Cup Points only).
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

## Active Exploration (Session 4: Performance-Based Scrap Economy)

**Core Principle:** Decouple **Cup Points** (placement) from **Scrap** (purchasing power). Everyone earns Scrap through active play—fighting in the pack, surviving hazards, and taking wasteland risks—so 1st place can't coast on placement money and trailing players can always fund a comeback.

### 1. Combat & Aggression Payouts *(Lead Game Designer)*
- **Direct Weapon Hits:** Instant Scrap payout for landing shots (Harpoon, Scrap Cannon, Sawblade Ram, Mortar, Mines).
- **Armor Strip & Takedowns ("Scrap Burst"):** Ripping off an opponent's welded armor plate or spinning them out awards a bigger chunk of Scrap—and physically scatters salvage onto the track.
- **Leader & Streak Bounties:** Hitting the current 1st-place racer (or a rival on a hit/lead streak) pays a bonus multiplier, naturally funneling Scrap to challengers fighting from behind.
- **Chaos Royalties (Track-Altering Dividends):** Persistent hazards you create (Napalm fire walls, Bridge-Buster craters, Minefields) pay a small Scrap dividend whenever rivals get hit or disrupted by them on subsequent laps.

### 2. Physical Salvage & Scavenging *(Tangential + Play Tester)*
- **Vulture Salvage:** Heavy hits, blown-off armor plates, and destroyed track turrets physically scatter glowing **Scrap Chunks** onto the dirt. Trailing pack racers can scoop them up right off the racing line—a natural, thematic comeback mechanic.
- **Untouched Scrap Caches (Trailblazer Payoff):** High-risk hazard lines and newly breached shortcuts hold untouched Scrap stashes, rewarding bold driving.

### 3. Front-Runner, Driving & Defensive Income *(Lead + Play Tester)*
*(Ensures 1st place isn't starved of Scrap when nobody is ahead to shoot, and makes buying defensive gear economically viable.)*
- **Trailblazer Hazard Clears:** 1st place earns Scrap for surviving/clearing front-runner hazards—shooting down Awakening Scavenger Turrets, plowing through debris/barricades, or breaching chained shortcuts.
- **Clean Counterplay ("Deflection Bonus"):** Successfully breaking a lock-on with Flares, dodging an incoming rocket at close range, or blocking a hit with bought Armor pays a small Scrap rebate so defensive builds stay self-sustaining.
- **Wasteland Stunts & Style ("Witness Me!"):** High-risk driving maneuvers—big air off rusted ramps, high-speed drifts through dust fronts, or clean slipstream overtakes.
- **Per-Race Warlord Contracts (Optional Mini-Bounties):** 1–2 bite-sized wasteland objectives rolled per race (e.g., *"Strip 2 armor plates," "Clear 3 hazards," "Land a rear-slot trap"*) for a flat Scrap payout.

### 4. Anti-Abuse Guardrails *(Play Tester + Lead)*
- **No Sandbag Farming:** Cup victory still requires placement (Cup Points), and players must finish the race (no DNF farming). Diminishing returns apply if you repeatedly hit the same rival in a short window.
- **Synced with No Stun-Lock:** Combat payout cooldowns align with post-hit invulnerability frames so you can't double-dip on a single victim.

### 5. Diegetic Scrap Feedback & Tally *(UI/UX Designer)*
- **In-Race Feedback:** Avoid floating arcade score popups. Pair Scrap gains with a punchy metallic *clank-and-wrench* audio cue and visible sparks/bolts vacuuming into the kart's **Scrap Hopper** (a physical bin/gauge on the chassis).
- **Post-Race "Scrapyard Receipt":** A snappy 2–3 second stamped-metal breakdown right before the Garage Shop opens (e.g., *Hits +120 · Salvage +60 · Trailblazer +80 · Deflections +40*) so players immediately see what paid out—even after a rough finish.
