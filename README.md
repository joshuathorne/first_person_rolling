# First Person Rolling

Roll in first person: head over heels forward or back, sideways to the left or right, and a flip in midair.

## Requirements

- UZDoom 5.0.3, or GZDoom 4.12.2 and later. Any game. Tested on Doom II alone and under Project Brutality staging (`project_brutality-PB_Staging-11-1-26.pk3`).

## Use

- Bind the Roll key in Options > First Person Rolling or in Customize Controls > First Person Rolling. Where Alt is free, Alt is bound to it. On a fresh config Project Brutality binds Alt to its dash first.
- Hold a movement key and press Roll. Forward or no key: a forward roll. Back: a back flip. Left or Right: a side roll.
- The back flip turns you around in its upside-down half, so you land facing the way you flipped. Back with Left or Right turns that way; Back alone turns left.
- The picture blurs along the turn, most at its fastest. The HUD stays sharp.
- Your gun tucks away as a roll starts and is back up 0.13 s before it ends. While it is down, the trigger does nothing.
- In Bullet Time X's slow motion, side rolls keep your gun up, and the back flip raises it whenever you look out at the room, upside down included. Shots go where you look. The forward roll keeps the gun down.
- A roll lasts 0.63 s and covers about 300 map units from a standstill.
- Mid-roll you stand 28 units tall, half your height, so shots aimed at your head pass over.
- You take no damage for 0.28 s in the middle of a roll.
- In midair, Roll flips you over the same way.
- The next roll can start 0.29 s after one ends. A press up to 0.23 s early waits for it.
- Pressing Crouch mid-roll ends the roll in a crouch. Under Project Brutality, while running, that starts PB's slide.
- Under a ceiling too low to stand, a roll ends in a crouch.
- In Bullet Time X's slow motion the roll slows with you.

## Settings

Options > First Person Rolling. With the PDA, the same rows are in SETTINGS.

| Setting | Default | Effect |
|---|---|---|
| Roll | Alt | The key |
| First Person Rolling | On | Off: Roll does nothing |
| Flip In The Air | On | Off: Roll works on the ground only |
| Back Flip Turns Around | On | Off: you land facing where you started |
| Shoot In Bullet Time | On | Off: in bullet time the gun tucks away as in any roll |
| Untouchable Mid-Roll | On | Off: you take damage through the whole roll |
| Motion Blur | On | Off: a sharp picture |

## Integrations

- PDA: a SKILLS page, FIRST PERSON ROLLING.
- Project Brutality: no roll during a slide or an execution.
- Meteor Smash: a smash started mid-flip takes over the camera.
- Bullet Time X: rolls slow with you, and Shoot In Bullet Time works only in its slow motion.
