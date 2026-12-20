// FPRoll_Handler: the roll key (KEYCONF `fproll`, `netevent fproll`) starts a roll for the player who pressed it.
// P_PlayerThink runs before WorldTick and the thinkers move after it (gzdoom-rt p_tick.cpp:168-173), so WorldTick
// reads this tic's command and writes the push, the body height and the gun before the player moves. The camera is
// written later, by FPRoll_Late, so every other mod's code this tic reads the view fields as they were before the
// roll: Meteor Smash's windup saves ViewPitch to restore at its end (meteor_smash move.zs:631, :1715).
class FPRoll_Handler : EventHandler
{
	// First of the level's handlers: RegisterHandler links them by ascending Order after OnRegister
	// (gzdoom-rt events.cpp:62-71), so Settle puts the view fields back before any other handler's WorldTick.
	const ORDER = -1000000;

	FPRoll_Roll rolls[MAXPLAYERS];

	override void OnRegister()
	{
		SetOrder(ORDER);
	}

	// A saved game brings the level's thinker back with it.
	override void WorldLoaded(WorldEvent e)
	{
		let it = ThinkerIterator.Create("FPRoll_Late", Thinker.STAT_USER_MAX);

		if (it.Next())
			return;

		let late = new("FPRoll_Late");
		late.ChangeStatNum(Thinker.STAT_USER_MAX);
	}

	override void NetworkProcess(ConsoleEvent e)
	{
		if (!(e.Name ~== "fproll"))
			return;
		if (e.Player < 0 || e.Player >= MAXPLAYERS || !playeringame[e.Player])
			return;

		if (!rolls[e.Player])
			rolls[e.Player] = FPRoll_Roll.Make(e.Player);

		rolls[e.Player].Ask();
	}

	override void WorldTick()
	{
		for (int n = 0; n < MAXPLAYERS; n++)
		{
			if (rolls[n])
				rolls[n].Tick();
		}
	}

	const BLUR = "FPRollBlur";
	const RADIANS = 0.017453292519943295;

	// The motion blur (GLDEFS FPRollBlur, shaders/fproll_blur.fp) for the console player's roll: the turn over
	// fproll_blur_shutter of a tic, put in the camera's axes from this frame's view angles. The projection follows
	// Meteor Smash's shockwave (meteor_smash view.zs Wave): the half height as a tangent off a 4:3 field of view
	// (hw_entrypoint.cpp:390), the view window inside the scene.
	override void RenderOverlay(RenderEvent e)
	{
		let pawn = players[consoleplayer].mo;
		let r = rolls[consoleplayer];
		bool on = fproll_blur && r && r.rolling && pawn && r.pawn == pawn && e.Camera == pawn && pawn.player && !automapactive;

		PPShader.SetEnabled(BLUR, on);
		if (!on)
			return;

		double yaw = e.ViewAngle;
		double pitch = e.ViewPitch;
		double roll = e.ViewRoll;
		Vector3 fwd = (cos(yaw) * cos(pitch), sin(yaw) * cos(pitch), -sin(pitch));
		Vector3 left0 = (-sin(yaw), cos(yaw), 0);
		Vector3 up0 = (cos(yaw) * sin(pitch), sin(yaw) * sin(pitch), cos(pitch));
		Vector3 left = left0 * cos(roll) + up0 * sin(roll);
		Vector3 up = up0 * cos(roll) - left0 * sin(roll);

		// Head over heels turns about the body's left, the back flip's turn about around the vertical, a side roll
		// about the view's forward.
		Vector3 spin = r.Spin(e.FracTic) * fproll_blur_shutter;
		double body = r.aiming ? r.bodyYaw : pawn.angle;
		Vector3 w = (-sin(body), cos(body), 0) * spin.x + (0, 0, spin.y);
		Vector3 omega = ((w dot fwd) + spin.z, w dot left, w dot up) * RADIANS;

		double ratio = Screen.GetAspectRatio();
		double halfTan = tan(pawn.player.FOV * 0.5) / (ratio >= 1.3 ? 4.0 / 3.0 : ratio);
		int vx, vy, vw, vh;
		[vx, vy, vw, vh] = Screen.GetViewWindow();
		int sh = Screen.GetHeight();
		let blocks = CVar.FindCVar('screenblocks');
		int size = blocks ? blocks.GetInt() : 10;
		double sceneH = size >= 10 ? sh : (size * sh / 10) & ~7;
		double scene0 = size >= 10 ? 0 : vy;
		double cy = 1.0 - (vy + vh * 0.5 - scene0) / sceneH;

		PPShader.SetUniform3f(BLUR, "omega", omega);
		PPShader.SetUniform3f(BLUR, "proj", (halfTan, vw / sceneH, cy));
		PPShader.SetUniform1f(BLUR, "most", fproll_blur_most);
	}

	// FPRoll_Late calls this once the players and their items have ticked.
	void Late()
	{
		for (int n = 0; n < MAXPLAYERS; n++)
		{
			if (rolls[n])
				rolls[n].Late();
		}
	}

	// The pawn travels to the next map, so a roll gives back everything it changed as the map ends.
	override void WorldUnloaded(WorldEvent e)
	{
		for (int n = 0; n < MAXPLAYERS; n++)
		{
			if (rolls[n])
				rolls[n].Halt("the map ends");
		}
	}

	override void PlayerDisconnected(PlayerEvent e)
	{
		int n = e.PlayerNumber;

		if (n >= 0 && n < MAXPLAYERS && rolls[n])
			rolls[n].Halt("the player left");
	}
}

// Ticks after the players and their items and before the monsters and missiles: thinkers run by ascending statnum
// (gzdoom-rt dthinker.cpp:145), players at STAT_PLAYER, items at STAT_INVENTORY, the rest at STAT_DEFAULT.
class FPRoll_Late : Thinker
{
	transient FPRoll_Handler handler;

	override void Tick()
	{
		if (!handler)
			handler = FPRoll_Handler(EventHandler.Find("FPRoll_Handler"));
		if (handler)
			handler.Late();
	}
}

// One player's roll. It lasts fproll_tics tics, stretched by Bullet Time X's slowdown, and gives back each thing it
// changed as it found it, unless another mod has changed that thing since.
class FPRoll_Roll play
{
	enum EKind
	{
		RK_FORWARD,
		RK_BACK,
		RK_LEFT,
		RK_RIGHT
	}

	// Other mods' tokens, through variables: a literal converts at compile time (actor.zs:921). PB's slide holds
	// CanSlideKick (PlayerPawn.zc CSlideInitiator), a PB execution ExecutionToken, and a Meteor Smash its guard from
	// the windup to after the landing (meteor_smash move.zs).
	const SLIDE_TOKEN = "CanSlideKick";
	const EXECUTION_TOKEN = "ExecutionToken";
	const SMASH_TOKEN = "MeteorSmash_Guard";

	// The longest slowdown a roll stretches by: Bullet Time X's dodge slows the player 14 times (slide_dash dash.zs).
	const MAX_SLOW = 16.0;

	// A view offset under this many degrees or map units counts as none.
	const NO_OFFSET = 0.001;

	// Degrees short of 180 that set a roll offset's arc at a crossing through straight up (Late).
	const CROSS_NUDGE = 0.01;

	int n;
	PlayerPawn pawn;

	bool asked;
	int askedAt;
	int restUntil;
	String refused;

	bool rolling;
	int began;
	int length;
	int kind;
	bool ground;
	Vector2 heading;
	double fromSpeed;
	double toSpeed;
	bool thudded;
	double turn;
	double dz;

	// A back flip's turn about: the whole turn (180, its sign the side it turns to) and the share given so far.
	double twist;
	double twisted;

	// Each changed thing as the roll found it (base) and as it last wrote it (own).
	double fullHeight;
	double ownHeight;
	bool noDamage;
	bool ownNoDamage;
	double baseYaw;
	double basePitch;
	double baseRoll;
	Vector3 baseOfs;
	int baseFlags;
	double ownYaw;
	double ownPitch;
	double ownRoll;
	Vector3 ownOfs;
	bool lastFlipped;
	double lastRoll;
	bool viewHeld;
	bool gunHeld;
	double gunBase;
	double gunLast;

	// How far down the gun is, 0 up to 1 down, and the weapon layer's state when HoldFire rested it, its ready loop.
	double gunDown;
	State restFrom;

	// Bullet time: `shooting` keeps a side roll's gun up and lifts the back flip's while it looks out; `aiming` (the back
	// flip) carries the turn in the pawn's own yaw and pitch so shots go where the camera looks. The body's angles are
	// the player's own, mouse included; aimYaw/aimPitch are the last ones written into the pawn.
	bool shooting;
	bool aiming;
	double bodyYaw;
	double bodyPitch;
	double aimYaw;
	double aimPitch;
	bool aimFlipped;

	play static FPRoll_Roll Make(int n)
	{
		let r = new("FPRoll_Roll");
		r.n = n;
		return r;
	}

	// The turn's rates at a frame `frac` of a tic on, in degrees a tic: x head over heels (about the body's left), y the
	// back flip's turn about (about the vertical), z a side roll (about the view's forward). The derivative of Ease,
	// 6t(1 - t), over the roll's length; the turn about's over its share of the roll.
	clearscope Vector3 Spin(double frac)
	{
		double t = clamp((level.maptime - began + frac) / double(length), 0.0, 1.0);
		double rate = 360.0 * 6.0 * t * (1.0 - t) / length * Sense(kind);
		double about = 0;

		if (twist != 0)
		{
			double span = max(0.01, fproll_twist_to - fproll_twist_from);
			double u = (t - fproll_twist_from) / span;

			if (u > 0 && u < 1)
				about = twist * 6.0 * u * (1.0 - u) / span / length;
		}

		return kind == RK_LEFT || kind == RK_RIGHT ? (0, about, rate) : (rate, about, 0);
	}

	// A press waits up to fproll_buffer tics for a roll to be allowed: it lands as the rest after a roll runs out.
	void Ask()
	{
		asked = true;
		askedAt = level.maptime;
		refused = "";
		Note("roll key");
	}

	// WorldTick: the view fields back as the roll found them, then this tic of the roll, or a waiting press tried.
	void Tick()
	{
		Settle();

		PlayerInfo p = players[n];

		if (rolling)
		{
			String why = Interrupted(p);

			if (why != "")
				Halt(why);
			else
				Advance(p);
			return;
		}

		if (!asked)
			return;

		if (level.maptime - askedAt > fproll_buffer)
		{
			asked = false;
			Note("press dropped: " .. refused);
			return;
		}

		String why = Refusal(p);

		if (why == "")
			Start(p);
		else
			refused = why;
	}

	// FPRoll_Late: this tic's camera, written after the players and their items have ticked.
	void Late()
	{
		if (!rolling || !pawn)
			return;

		if (ViewMoved(baseYaw, basePitch, baseRoll, baseOfs))
		{
			Yield("another mod moved the view");
			return;
		}
		if (Holds(pawn, SMASH_TOKEN))
		{
			Yield("Meteor Smash");
			return;
		}

		double yaw = 0;
		double pitch = 0;
		double roll = 0;
		bool flipped = false;

		if (aiming)
		{
			// The bullet-time back flip carries its yaw and pitch in the pawn's own aim (Aim); the view keeps the roll.
			flipped = aimFlipped;
			roll = flipped ? 180.0 : 0.0;
		}
		else if (kind == RK_FORWARD || kind == RK_BACK)
		{
			// Head over heels turns the view about its own right axis. The renderer folds a pitch past straight down
			// or up back into -90..90 (gzdoom-rt r_utility.cpp:1194-1198), so the far half is written as the same
			// view turned about: yaw + 180, pitch 180 - P, roll + 180. Yaw and roll then jump the same 180 on the same
			// tic and interpolate together (vectors.h:1557-1569), which keeps the frames between right.
			double look = pawn.pitch + basePitch;
			double bent = Actor.Normalize180(look + turn);

			if (abs(bent) <= 90.0)
			{
				pitch = bent - look;
			}
			else
			{
				yaw = 180.0;
				roll = 180.0;
				pitch = (bent > 0 ? 180.0 : -180.0) - bent - look;
				flipped = true;
			}
		}
		else
		{
			roll = turn;
		}

		// A pole crossing writes yaw and roll 180 further on one tic, and each interpolates along its shortest arc, so
		// both turn the same way. Looking straight down the view rests on yaw - roll, which that holds; looking straight
		// up it rests on yaw + roll, so there roll is written CROSS_NUDGE short of 180 and turns the other way. Without
		// it the image spins a full turn inside that tic (measured).
		if (flipped != lastFlipped && basePitch + pawn.pitch + pitch < 0)
			roll = lastRoll + 180.0 - CROSS_NUDGE;

		lastFlipped = flipped;
		lastRoll = roll;

		ownYaw = baseYaw + yaw;
		ownPitch = basePitch + pitch;
		ownRoll = baseRoll + roll;
		ownOfs = baseOfs + (0, 0, dz);

		pawn.ViewAngle = ownYaw;
		pawn.ViewPitch = ownPitch;
		pawn.ViewRoll = ownRoll;
		pawn.SetViewPos(ownOfs, VPSF_ABSOLUTEOFFSET);

		// P_PlayerThink clears the flag every tic (gzdoom-rt p_user.cpp:1267); set here, it holds for this tic's frames.
		players[n].cheats |= CF_INTERPVIEWANGLES;
		viewHeld = true;

		if (fproll_debug)
			Note(String.Format("view yaw %.1f pitch %.1f roll %.1f, eye %.1f", yaw, pitch, roll, dz));
	}

	// Ends the roll and puts everything back, the view included.
	void Halt(String why)
	{
		if (!rolling)
		{
			asked = false;
			return;
		}

		if (viewHeld && pawn && !ViewMoved(ownYaw, ownPitch, ownRoll, ownOfs))
			PutViewBack();

		viewHeld = false;
		End(why);
	}

	// Before every other handler's WorldTick: a view field that differs from what Late wrote was written by another
	// mod since, and the view is theirs.
	private void Settle()
	{
		if (!viewHeld)
			return;

		viewHeld = false;

		if (!pawn)
			return;

		if (ViewMoved(ownYaw, ownPitch, ownRoll, ownOfs))
		{
			Yield("another mod moved the view");
			return;
		}

		PutViewBack();
	}

	private void PutViewBack()
	{
		pawn.ViewAngle = baseYaw;
		pawn.ViewPitch = basePitch;
		pawn.ViewRoll = baseRoll;
		pawn.SetViewPos(baseOfs, baseFlags);
	}

	// Ends the roll and leaves the view to the mod that took it.
	private void Yield(String why)
	{
		viewHeld = false;
		End(why);
	}

	private void Start(PlayerInfo p)
	{
		pawn = p.mo;
		asked = false;
		kind = Direction(p.cmd.forwardmove, p.cmd.sidemove);
		ground = OnGround(pawn);

		double slow = Slowdown(pawn);
		length = max(1, int(fproll_tics * slow + 0.5));
		heading = Actor.AngleToVector(pawn.angle + Bearing(kind));

		// A roll out of a run keeps the run's speed, up to fproll_speed_most.
		double along = pawn.Vel.XY dot heading;
		fromSpeed = max(fproll_speed, min(along * slow, fproll_speed_most)) / slow;
		toSpeed = fproll_speed_end / slow;

		fullHeight = pawn.FullHeight;
		ownHeight = fullHeight;
		noDamage = pawn.bNODAMAGE;
		ownNoDamage = noDamage;

		baseYaw = pawn.ViewAngle;
		basePitch = pawn.ViewPitch;
		baseRoll = pawn.ViewRoll;
		baseOfs = Offset(pawn);
		baseFlags = pawn.ViewPos ? pawn.ViewPos.Flags : 0;
		lastFlipped = false;
		lastRoll = 0;

		// Bullet time is the player slowed by Bullet Time X; a forward roll keeps its gun down regardless.
		shooting = slow > 1.0 && kind != RK_FORWARD && Setting(p, 'fproll_bt_shoot');
		aiming = shooting && kind == RK_BACK;
		bodyYaw = pawn.angle;
		bodyPitch = pawn.pitch;
		aimYaw = pawn.angle;
		aimPitch = pawn.pitch;
		aimFlipped = false;
		gunDown = 0;

		PSprite gun = p.FindPSprite(PSP_WEAPON);
		gunHeld = gun != null;
		if (gun)
		{
			gunBase = gun.y;
			gunLast = gun.y;
		}

		// A back flip turns the player about, to the side of a strafe key held with Back, else to the left.
		twist = kind == RK_BACK && Setting(p, 'fproll_turnaround') ? (p.cmd.sidemove > 0 ? -180.0 : 180.0) : 0.0;
		twisted = 0;

		rolling = true;
		viewHeld = false;
		thudded = false;
		began = level.maptime;

		pawn.A_StartSound("fproll/whoosh", CHAN_AUTO, CHANF_OVERLAP);
		Note(String.Format("%s roll %s: %d tics, speed %.1f to %.1f, turn about %.0f%s", KindName(kind),
						   ground ? "on the ground" : "in the air", length, fromSpeed, toSpeed, twist,
						   aiming ? ", bullet time: aims where it looks" : shooting ? ", bullet time: gun up" : ""));

		Advance(p);
	}

	private void Advance(PlayerInfo p)
	{
		int age = level.maptime - began + 1;
		double t = min(1.0, age / double(length));

		turn = 360.0 * Ease(t) * Sense(kind);

		if (aiming)
			Absorb(p);
		TurnAbout(p, t);
		if (aiming)
			Aim(p);

		Tuck(p);
		Push(t);
		Gun(p, t);
		HoldFire(p, gunDown > fproll_fire_tuck);
		Dodge(t);

		// The eye drops toward fproll_eye over the floor and comes back up; in the air the tuck takes fproll_air_tuck of it.
		double eye = p.viewz - pawn.pos.z;
		double depth = max(0.0, eye - fproll_eye) * (ground ? 1.0 : fproll_air_tuck);
		dz = -depth * sin(180.0 * t);

		if (ground && !thudded && t >= fproll_thud_at && OnGround(pawn))
		{
			pawn.A_StartSound("fproll/thud", CHAN_AUTO, CHANF_OVERLAP);
			thudded = true;
		}

		if (fproll_debug)
			Note(String.Format("tic %d of %d: turn %.1f, turned about %.1f, height %.1f, speed %.1f, gun down %.2f%s%s%s",
							   age, length, turn, twisted, pawn.FullHeight, pawn.Vel.XY.Length(), gunDown,
							   restFrom ? ", gun resting" : "", pawn.bNODAMAGE ? ", untouchable" : "",
							   aiming ? String.Format(", aim %.1f %.1f", Actor.Normalize180(aimYaw), aimPitch) : ""));

		if (age >= length)
			End("done");
	}

	// A back flip turns the body's facing through `twist`, eased from fproll_twist_from to fproll_twist_to of the flip:
	// upside down, a turn about the vertical is a twist about the body's length. The player's own turning adds on top.
	// CF_INTERPVIEW makes the renderer interpolate the yaw this tic (gzdoom-rt r_utility.cpp:460-472, as
	// A_SetAngle's SPF_INTERPOLATE does, p_mobj.cpp:3498-3510); P_PlayerThink clears it every tic (p_user.cpp:1266).
	private void TurnAbout(PlayerInfo p, double t)
	{
		if (twist == 0)
			return;

		double span = max(0.01, fproll_twist_to - fproll_twist_from);
		double want = twist * Ease((t - fproll_twist_from) / span);

		if (aiming)
			bodyYaw += want - twisted;
		else
			pawn.angle += want - twisted;
		twisted = want;
		p.cheats |= CF_INTERPVIEW;
	}

	// The bullet-time back flip: P_PlayerThink turned the written aim by this tic's mouse; that turn goes to the body.
	// Past straight up or down the aim's pitch runs against the body's (Aim writes 180 - P), so it carries back negated.
	private void Absorb(PlayerInfo p)
	{
		double dp = pawn.pitch - aimPitch;

		bodyYaw += Actor.deltaangle(aimYaw, pawn.angle);
		bodyPitch = clamp(bodyPitch + (aimFlipped ? -dp : dp), p.MinPitch, p.MaxPitch);
	}

	// The bullet-time back flip's camera direction, written into the pawn's own angle and pitch, so hitscan and missiles
	// go where the camera looks: the head-over-heels turn's yaw and pitch as Late would write them, past straight up or
	// down turned about (yaw + 180, pitch 180 - P); Late keeps the image's 180 roll. CF_INTERPVIEW interpolates the pawn's
	// angles (gzdoom-rt r_utility.cpp:460-472).
	private void Aim(PlayerInfo p)
	{
		double bent = Actor.Normalize180(bodyPitch + basePitch + turn);

		aimFlipped = abs(bent) > 90.0;
		aimYaw = bodyYaw + (aimFlipped ? 180.0 : 0.0);
		aimPitch = (aimFlipped ? (bent > 0 ? 180.0 : -180.0) - bent : bent) - basePitch;
		pawn.angle = aimYaw;
		pawn.pitch = aimPitch;
		p.cheats |= CF_INTERPVIEW;
	}

	// While the gun is tucked the weapon layer rests on FPRoll_GunRest, which keeps the weapon's picture and runs none of
	// its code. PB's weapons read the trigger in their own ready states (PBRIFLE.dec Ready3: PressingFire), so keeping
	// the layer out of them is what stops a shot; Meteor Smash holds the gun the same way (meteor_smash move.zs
	// HideGun). The rest takes the layer only from the weapon's ready loop, which set A_WeaponReady's flags this tic
	// (player.zs TickPSprites), so a reload or a burst plays out first; WeaponState 0 keeps the engine's own fire and
	// switch checks off. Once the gun is up the layer goes back to the state it rested from, the ready loop, which
	// reads the trigger again on the next tic. PB's Ready is its draw animation, so the layer never goes there.
	private void HoldFire(PlayerInfo p, bool hold)
	{
		PSprite psp = p.FindPSprite(PSP_WEAPON);
		State rest = GetDefaultByType("FPRoll_GunRest").FindState("Rest");
		bool resting = psp && rest && psp.CurState == rest;

		if (hold)
		{
			if (!resting && psp && rest && psp.CurState && p.ReadyWeapon && (p.WeaponState & (WF_WEAPONREADY | WF_WEAPONREADYALT)))
			{
				restFrom = psp.CurState;
				psp.SetState(rest);
				resting = true;
			}

			if (resting)
				p.WeaponState = 0;
			return;
		}

		if (resting)
			psp.SetState(restFrom ? restFrom : (p.ReadyWeapon ? p.ReadyWeapon.GetReadyState() : null));

		restFrom = null;
	}

	// The body stands fproll_height of its full height while it rolls, crouched or not.
	private void Tuck(PlayerInfo p)
	{
		if (pawn.FullHeight != ownHeight)
			fullHeight = pawn.FullHeight;

		double crouch = pawn.CanCrouch() ? max(p.crouchfactor, 0.5) : 1.0;
		ownHeight = fullHeight * min(1.0, fproll_height / crouch);
		pawn.FullHeight = ownHeight;
	}

	// On the ground the roll drives the body along its heading, easing from fromSpeed to toSpeed.
	private void Push(double t)
	{
		if (!ground || !OnGround(pawn))
			return;

		pawn.Vel.XY = heading * (fromSpeed + (toSpeed - fromSpeed) * t);
	}

	// The gun drops `gunDown` times fproll_gun_drop below wherever the weapon puts it this tic: PB sets the weapon layer's
	// offset every tic, a raise or lower steps it (gzdoom-view-handoff), so a y that differs from the last write is the
	// new base. oldy carries the last write so the drop interpolates. gunDown follows the roll's share outside bullet
	// time; in it a side roll keeps the gun up and the back flip lifts it while the camera looks out, within
	// fproll_aim_pitch of level, fully down fproll_aim_band past that, moving fproll_gun_rate a tic in the player's time.
	private void Gun(PlayerInfo p, double t)
	{
		if (!shooting)
		{
			double down = Ease(t / max(0.01, fproll_gun_down));
			double up = Ease((t - fproll_gun_up_from) / max(0.01, fproll_gun_up_by - fproll_gun_up_from));
			gunDown = min(down, 1.0 - up);
		}
		else
		{
			double want = kind == RK_BACK ? Ease((abs(aimPitch + basePitch) - fproll_aim_pitch) / max(1.0, fproll_aim_band)) : 0.0;
			double step = fproll_gun_rate / Slowdown(pawn);
			gunDown = clamp(want, gunDown - step, gunDown + step);
		}

		if (!gunHeld)
			return;

		PSprite gun = p.FindPSprite(PSP_WEAPON);

		if (!gun)
		{
			gunHeld = false;
			return;
		}

		if (gun.y != gunLast)
			gunBase = gun.y;

		double y = gunBase + fproll_gun_drop * gunDown;
		gun.oldy = gunLast;
		gun.y = y;
		gunLast = y;
	}

	// Untouchable from fproll_dodge_from to fproll_dodge_to of the roll. A player with NODAMAGE takes no damage, forced
	// damage included (gzdoom-rt p_interaction.cpp:1284-1309), and monsters keep them as their target.
	private void Dodge(double t)
	{
		if (pawn.bNODAMAGE != ownNoDamage)
			noDamage = pawn.bNODAMAGE;

		ownNoDamage = noDamage || (fproll_dodge && t >= fproll_dodge_from && t < fproll_dodge_to);
		pawn.bNODAMAGE = ownNoDamage;
	}

	private void End(String why)
	{
		rolling = false;

		if (pawn)
		{
			restUntil = level.maptime + int(fproll_rest * Slowdown(pawn) + 0.5);
			Stand();
			if (pawn.bNODAMAGE == ownNoDamage)
				pawn.bNODAMAGE = noDamage;
			GunBack();

			PlayerInfo p = pawn.player;

			if (p)
			{
				HoldFire(p, false);

				// The aim goes back to the body's own angles, with any turn of the mouse since the last write.
				if (aiming)
				{
					Absorb(p);
					pawn.angle = bodyYaw;
					pawn.pitch = bodyPitch;
					p.cheats |= CF_INTERPVIEW;
				}
			}
		}

		aiming = false;
		shooting = false;

		Note("roll ends: " .. why);
	}

	// The full height back. Under a ceiling too low to stand, the engine's crouch holds the player down and stands them
	// up once there is room (PlayerPawn.CheckCrouch, CrouchMove).
	private void Stand()
	{
		if (pawn.FullHeight != ownHeight)
			return;

		pawn.FullHeight = fullHeight;

		PlayerInfo p = pawn.player;

		if (!p || !pawn.CanCrouch() || fullHeight <= 0)
			return;

		double room = pawn.ceilingz - pawn.pos.z;

		if (fullHeight * p.crouchfactor <= room)
			return;

		p.crouchfactor = clamp(room / fullHeight, 0.5, p.crouchfactor);
		p.viewheight = pawn.ViewHeight * p.crouchfactor;
		p.crouchviewdelta = p.viewheight - pawn.ViewHeight;
	}

	private void GunBack()
	{
		if (!gunHeld || !pawn.player)
			return;

		gunHeld = false;

		PSprite gun = pawn.player.FindPSprite(PSP_WEAPON);

		if (!gun || gun.y != gunLast)
			return;

		gun.oldy = gunLast;
		gun.y = gunBase;
	}

	// Why a roll in progress stops early, or "".
	private String Interrupted(PlayerInfo p)
	{
		if (!playeringame[n] || !pawn || p.mo != pawn)
			return "the pawn changed";
		if (pawn.health <= 0)
			return "died";
		if (level.isFrozen() || (p.cheats & (CF_FROZEN | CF_TOTALLYFROZEN)))
			return "frozen";
		if (p.camera != pawn)
			return "the camera moved away";
		if (Holds(pawn, SLIDE_TOKEN))
			return "a PB slide";
		if (Holds(pawn, EXECUTION_TOKEN))
			return "a PB execution";
		return "";
	}

	// Why a roll may not start now, or "".
	private String Refusal(PlayerInfo p)
	{
		PlayerPawn mo = p.mo;

		if (!mo)
			return "no pawn";
		if (!Setting(p, 'fproll_enabled'))
			return "First Person Rolling is off";
		if (mo.health <= 0)
			return "dead";
		if (level.maptime < restUntil)
			return "resting";
		if (level.isFrozen() || (p.cheats & (CF_FROZEN | CF_TOTALLYFROZEN)))
			return "frozen";
		if (p.camera != mo)
			return "the camera is elsewhere";
		if (mo.waterlevel >= 2)
			return "swimming";
		if (mo.bNOGRAVITY || mo.bFLY)
			return "flying";
		if (!OnGround(mo) && !Setting(p, 'fproll_air'))
			return "in the air";
		if (Holds(mo, SLIDE_TOKEN))
			return "a PB slide";
		if (Holds(mo, EXECUTION_TOKEN))
			return "a PB execution";
		if (Holds(mo, SMASH_TOKEN))
			return "Meteor Smash";
		if (abs(mo.ViewAngle) > NO_OFFSET || abs(mo.ViewPitch) > NO_OFFSET || abs(mo.ViewRoll) > NO_OFFSET
			|| Offset(mo).Length() > NO_OFFSET)
			return "another mod holds the view";
		return "";
	}

	private bool ViewMoved(double yaw, double pitch, double roll, Vector3 ofs)
	{
		return pawn.ViewAngle != yaw || pawn.ViewPitch != pitch || pawn.ViewRoll != roll || Offset(pawn) != ofs;
	}

	// UZDoom's player BeginPlay creates ViewPos (player.zs:207); GZDoom 4.12 leaves it null until SetViewPos.
	private clearscope static Vector3 Offset(Actor mo)
	{
		return mo.ViewPos ? mo.ViewPos.Offset : (0, 0, 0);
	}

	private clearscope static bool OnGround(Actor mo)
	{
		return mo.pos.z <= mo.floorz || mo.bOnMobj;
	}

	private clearscope static bool Holds(Actor mo, Name token)
	{
		return mo.FindInventory(token) != null;
	}

	private bool Setting(PlayerInfo p, Name option)
	{
		let cv = CVar.GetCVar(option, p);
		return cv && cv.GetBool();
	}

	// Bullet Time X divides the player's Speed by its movement multiplier while it runs (slide_dash dash.zs Ticks), so a
	// slowed player rolls that much slower and longer.
	private clearscope static double Slowdown(PlayerPawn mo)
	{
		double normal = mo.Default.Speed;
		return mo.Speed > 0 && normal > mo.Speed ? min(normal / mo.Speed, MAX_SLOW) : 1.0;
	}

	// The movement keys' direction, as PB aims its dash (PlayerPawn.zc:1745; positive sidemove is right): within 45
	// degrees of ahead goes forward, within 45 of behind goes back, the rest sideways. No key held rolls forward.
	clearscope static int Direction(int forward, int side)
	{
		if (!forward && !side)
			return RK_FORWARD;

		double a = atan2(side, forward);

		if (abs(a) <= 45.0)
			return RK_FORWARD;
		if (abs(a) >= 135.0)
			return RK_BACK;
		return a > 0 ? RK_RIGHT : RK_LEFT;
	}

	// The heading from the pawn's angle: angles turn counterclockwise, so left is +90.
	clearscope static double Bearing(int kind)
	{
		switch (kind)
		{
			case RK_BACK:
				return 180.0;
			case RK_LEFT:
				return 90.0;
			case RK_RIGHT:
				return -90.0;
		}
		return 0.0;
	}

	// The turn's sense: forward pitches down first, back up first; a side roll leans into its side.
	clearscope static double Sense(int kind)
	{
		return kind == RK_BACK || kind == RK_LEFT ? -1.0 : 1.0;
	}

	clearscope static String KindName(int kind)
	{
		switch (kind)
		{
			case RK_BACK:
				return "back";
			case RK_LEFT:
				return "left";
			case RK_RIGHT:
				return "right";
		}
		return "forward";
	}

	// Smoothstep: the turn starts and ends gently.
	clearscope static double Ease(double t)
	{
		t = clamp(t, 0.0, 1.0);
		return t * t * (3.0 - 2.0 * t);
	}

	private void Note(String what)
	{
		if (fproll_debug)
			Console.Printf("fproll p%d tic %d: %s", n, level.maptime, what);
	}
}

// The weapon layer's rest while a roll's gun is tucked (FPRoll_Roll.HoldFire): the weapon's own picture, no weapon code.
// It loops rather than freezing, since Bullet Time X floors every weapon layer's tics at 1 (meteor_smash CLAUDE.md), and
// sits in a weapon-flagged block, since the weapon layer takes no other (p_pspr.cpp DPSprite::SetState).
class FPRoll_GunRest : Actor
{
	States(Overlay, Weapon)
	{
	Rest:
		#### # 1;
		Loop;
	}
}
