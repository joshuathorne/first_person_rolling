# First Person Rolling

First-person rolls: forward, back flip, sideways, and a flip in midair. Attacks pressed mid-roll come out as you rise.

## Requirements

- UZDoom 5.0.3, or GZDoom 4.12.2 or later. Any game. Tested on Doom II alone and under Project Brutality staging (`project_brutality-PB_Staging-11-1-26.pk3`).

## Rolling

- Key: Roll (`fproll`), in Customize Controls > First Person Rolling or Options > First Person Rolling. It takes Alt where Alt is free; on a fresh Project Brutality config PB holds Alt for its dash.
- Hold a movement key and press Roll. Forward or none: forward roll. Back: back flip. Left or Right: side roll. In midair: a flip the same way.
- The back flip turns you around. Back with Left or Right turns that way; Back alone turns left.
- A roll lasts 0.63 s. Mid-roll you stand 28 units tall. You take no damage for 0.28 s in the middle of a roll.
- The next roll can start 0.29 s after one ends. A press up to 0.23 s early waits for it.
- No roll while swimming, flying, frozen or during a Meteor Smash.
- Under Project Brutality, Crouch while running mid-roll ends the roll in PB's slide. Under a ceiling too low to stand, a roll ends in a crouch.

## Strikes

- The gun is down for most of a roll and back up 0.13 s before it ends.
- Kick, Quick Melee, Attack, Alt Attack and Project Brutality's Equipment pressed mid-roll wait for the roll's end. GloryKills' Crucible, Flame Belch, Ice Bomb and Blood Punch wait the same way.
- After a quarter of a roll, a waiting attack ends the roll within 0.09 s.
- An attack out of a roll winds up 25% faster for 0.69 s.
- A kick or punch out of a roll deals 75% more, knocks the monster back and holds it still for 0.11 s. Blood Punch gets no bonus.

## Buzzsaw

- Hold Attack with the chainsaw and roll, or press Attack mid-roll: the saw spins with you. Works with Doom's and Project Brutality's chainsaws.
- Forward rolls and back flips sweep the blade ahead, below and overhead. Side rolls hold it out to that side.
- Each monster the blade hits takes the chainsaw's damage.
- Release Attack to put the saw away. Held as the roll ends, the chainsaw keeps sawing.
- With Dash, a dash mid-Buzzsaw doubles its damage and adds 25% reach for the rest of the chain.

## Tackle

- Rolling into a monster deals 25 damage and knocks it back. A Dash Roll deals about 1.8 times that and can knock the monster down as a kick does.
- Rolling into a barrel, lamp or other solid object knocks it lightly.

## Bullet Time X

- In slow motion the roll slows with you.
- With Shoot In Bullet Time on, the gun stays up through every roll. In forward rolls and flips, shots go where you look.

## Rumble

On UZDoom 5 with a gamepad and controller support on, rolls, landings, tackles, strikes and the Buzzsaw rumble.

## Settings

Options > First Person Rolling. With the PDA, the same rows are in SETTINGS.

| Setting | Default | Effect |
|---|---|---|
| Roll | Alt, where free | The key |
| First Person Rolling | On | Off: Roll does nothing |
| Flip In The Air | On | Off: Roll works on the ground only |
| Back Flip Turns Around | On | Off: you land facing where you started |
| Tackle | On | Off: a monster in your way stops the roll. Host setting |
| Strike Out Of A Roll | On | Off: attacks pressed mid-roll do nothing |
| Buzzsaw | On | Off: the chainsaw goes down in a roll like any gun |
| Shoot In Bullet Time | On | Off: in bullet time the gun goes down as in any roll |
| Untouchable Mid-Roll | On | Off: you take damage through the whole roll. Host setting |
| Motion Blur | On | Off: no blur during a roll |

## Integrations

- PDA: FIRST PERSON ROLLING SKILLS page.
- Dash: Dash Roll, dash strikes out of a roll, Dash Buzzsaw. Its README covers them.
- Project Brutality: kicks, quick melee and grenades wait for the roll's end. No roll during a slide or an execution.
- GloryKills: Crucible, Flame Belch, Ice Bomb and Blood Punch come out of a roll.
- Josh's Arcade Doom: ROLL KILL, ROLL DODGE, TACKLE, TACKLE KILL, ROLL KICK, ROLL PUNCH, ROLL SHOT, FLIP SHOT, BUZZSAW, DASH BUZZSAW.
- Meteor Smash: a smash started mid-flip ends the roll.
- Bullet Time X: rolls slow with you; Shoot In Bullet Time.
