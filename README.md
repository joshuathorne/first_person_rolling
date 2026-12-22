# First Person Rolling

Roll in first person: head over heels forward or back, sideways to the left or right, and a flip in midair. Attack out of the roll the moment you rise.

## Requirements

- UZDoom 5.0.3, or GZDoom 4.12.2 and later. Any game. Tested on Doom II alone and under Project Brutality staging (`project_brutality-PB_Staging-11-1-26.pk3`).

## Rolling

- Bind the Roll key in Options > First Person Rolling or in Customize Controls > First Person Rolling. Where Alt is free, Alt is bound to it. On a fresh config Project Brutality binds Alt to its dash first.
- Hold a movement key and press Roll. Forward or no key: a forward roll. Back: a back flip. Left or Right: a side roll. In midair, Roll flips you over the same way.
- The back flip turns you around in its upside-down half, so you land facing the way you flipped. Back with Left or Right turns that way; Back alone turns left.
- A roll lasts 0.63 s and covers about 300 map units from a standstill.
- Mid-roll you stand 28 units tall, half your height, so shots aimed at your head pass over. You take no damage for 0.28 s in the middle of a roll.
- The next roll can start 0.29 s after one ends. A press up to 0.23 s early waits for it.
- The picture blurs along the turn, most at its fastest. The HUD stays sharp.
- Pressing Crouch mid-roll ends the roll in a crouch. Under Project Brutality, while running, that starts PB's slide. Under a ceiling too low to stand, a roll ends in a crouch.

## Attack queueing

- Your gun tucks away as a roll starts and is back up 0.13 s before it ends. While it is down, the trigger does nothing.
- An attack pressed while the gun is tucked waits for the roll's end: Kick, Quick Melee, Attack, Alt Attack, and under Project Brutality your Equipment (grenades). With GloryKills, its Crucible, Flame Belch, Ice Bomb and Blood Punch wait the same way.
- Once a quarter of a roll is done, a waiting attack makes it finish within 0.09 s, and the attack comes out as you rise: a kick pressed early in a roll lands 0.23 s after the press.
- An attack out of a roll plays its windup 25% faster for its first 0.69 s: a grenade leaves your hand and a flame belch fires 0.11 s sooner than from standing.
- With the gun already up late in a roll, the attack comes out at once and still counts as out of the roll.
- A kick or punch out of a roll deals 75% more, throws the monster and holds it still for 0.11 s. GloryKills' Blood Punch gets no bonus.

## Buzzsaw

- Hold Attack with the chainsaw and roll, or press Attack mid-roll: the saw comes up and spins with you. Doom's chainsaw and Project Brutality's both work.
- A forward roll or back flip sweeps the blade through the floor ahead, behind you and overhead. A side roll holds it out to that side, so it cartwheels through the floor first.
- Each monster the blade sweeps takes the chainsaw's own bite, 10 damage a tic, with its blood and gore.
- The blade leaves a glowing orange trail as it spins.
- Wherever the blade meets the floor, a wall or a low ceiling, sparks fly off it with a grind and a jolt. Under Project Brutality the saw's own wall sparks and sound come too.
- Let go of Attack and the saw tucks away again. Still held as the roll ends, the chainsaw carries on sawing.
- Under Project Brutality with the Dash module, a dash mid-Buzzsaw powers it for the rest of the chain: double damage, a quarter more reach, twice the sparks, a heavier shake, and a flare as the dash lands and a thicker, white-hot trail.
- In Bullet Time X's slow motion the saw bites once in the slowdown's tics, so a slowed Buzzsaw deals what a plain one does.

## Tackle

- Rolling into a monster hits it for 25 damage and knocks it back, with a thump and a jolt of the screen. A Dash Roll hits about 1.8 times as hard, shakes harder, and knocks the monster down as a kick does: imps, pinkies and most soldiers go down; heavier monsters such as Barons stand.
- Rolling into a barrel, lamp or other solid object bumps it with a lighter knock.

## Rumble

- On UZDoom 5 with a gamepad, rolls, landings, tackles, bumps, strikes out of a roll and the Buzzsaw's grind rumble. Controller support must be on (Options > Controller Options).

## Bullet Time X

- In Bullet Time X's slow motion the roll slows with you.
- Your gun stays up through every roll. Side rolls keep it up all the way. A forward roll, a back flip and a flip in the air raise it whenever you look out at the room, upside down included, and shots go where you look.

## Dash moves

With the Dash module under Project Brutality, press Roll again mid-roll for a Dash Roll: one dash charge speeds the roll up and runs it straight into another roll. A chain holds 3 rolls at most; then you stand up, and can roll again right after. A kick or punch out of a Dash Roll hits as hard as PB's dropkick, plus the 75%. The Dash module's README covers its moves and settings.

## Settings

Options > First Person Rolling. With the PDA, the same rows are in SETTINGS.

| Setting | Default | Effect |
|---|---|---|
| Roll | Alt | The key |
| First Person Rolling | On | Off: Roll does nothing |
| Flip In The Air | On | Off: Roll works on the ground only |
| Back Flip Turns Around | On | Off: you land facing where you started |
| Tackle | On | Off: a monster in your way stops the roll unhurt |
| Strike Out Of A Roll | On | Off: attacks do nothing while the gun is tucked |
| Buzzsaw | On | Off: the chainsaw tucks away in a roll like any gun |
| Shoot In Bullet Time | On | Off: in bullet time the gun tucks away as in any roll |
| Untouchable Mid-Roll | On | Off: you take damage through the whole roll |
| Motion Blur | On | Off: a sharp picture |

## Integrations

- PDA: a SKILLS page, FIRST PERSON ROLLING.
- Dash: Dash Roll, dash strikes out of a roll and the Dash Buzzsaw.
- Project Brutality: kicks, quick melee and grenades wait for the roll's end. Its chainsaw bites and sparks as its own in a Buzzsaw. No roll during a slide or an execution.
- GloryKills: Crucible, Flame Belch, Ice Bomb and Blood Punch come out of a roll.
- Arcade Doom: ROLL KILL!, ROLL DODGE!, TACKLE!, ROLL KICK!, ROLL PUNCH!, ROLL SHOT!, FLIP SHOT!, BUZZSAW!!! and DASH BUZZSAW!!.
- Meteor Smash: a smash started mid-flip takes over the camera.
- Bullet Time X: rolls slow with you, and Shoot In Bullet Time works only in its slow motion.
