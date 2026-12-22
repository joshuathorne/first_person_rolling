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

	// Every player in the game has one, so a punch after PB's dash hits hard before the first roll.
	override void WorldTick()
	{
		for (int n = 0; n < MAXPLAYERS; n++)
		{
			if (!rolls[n] && playeringame[n])
				rolls[n] = FPRoll_Roll.Make(n);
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

	// A strike out of a roll or a dashed punch or kick lands: the roll of the player who dealt it decides its impact.
	override void WorldThingDamaged(WorldEvent e)
	{
		let source = e.DamageSource;

		if (!source || !source.player)
			return;

		int n = source.PlayerNumber();

		if (n >= 0 && n < MAXPLAYERS && rolls[n])
			rolls[n].Impact(e);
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

	// A strike waiting for the roll's end: PB's kick (Kick, +user4), PB's quick melee (+user2; GloryKills' blood punch
	// with its five tokens), the weapon's Fire or AltFire, PB's equipment (+user1, a grenade), GloryKills' shoulder
	// cannon (flame belch, ice bomb) and its crucible.
	enum EStrike
	{
		SK_NONE,
		SK_KICK,
		SK_QUICK,
		SK_FIRE,
		SK_ALTFIRE,
		SK_EQUIP,
		SK_CANNON,
		SK_CRUCIBLE
	}

	// PB's equipment layers (BaseWeapon.zc: A_Overlay(-89, "UseEquipment"), PSP_EQUIPMENTLAYER = -90, :213).
	const PB_EQUIP_LAYER = -89;
	const PB_EQUIPMENT_LAYER = -90;

	// GloryKills' keys give tokens through ACS (KEYCONF puke 6000, 6003, 6005; Source/GloryChain.acs,
	// EquipmentLanucher.acs). GK_EquipmentHandler's WorldTick, after this mod's, fires the shoulder cannon while
	// DoShoulderCannon is held and the crucible on DoGloryMelee's rising edge, and skips a player holding CantDoAction
	// (zscript/GloryKills/GK_EquipmentHandler.zsc).
	const CANNON_TOKEN = "DoShoulderCannon";
	const GLORY_TOKEN = "DoGloryMelee";
	const CANT_TOKEN = "CantDoAction";

	// PB's kick and quick-melee layers (BaseWeapon.zc: A_LegOverlay(-999, "DoKick"), PSP_QUICKMELEE = -998).
	const PB_KICK_LAYER = -999;
	const PB_QUICK_LAYER = -998;

	// The strike's camera jolt, in tics.
	const STRIKE_SHAKE_TICS = 6;

	// Other mods' tokens, through variables: a literal converts at compile time (actor.zs:921). PB's slide holds
	// CanSlideKick (PlayerPawn.zc CSlideInitiator), a PB execution ExecutionToken, and a Meteor Smash its guard from
	// the windup to after the landing (meteor_smash move.zs).
	const SLIDE_TOKEN = "CanSlideKick";
	const KICKING_TOKEN = "Kicking";
	const EXECUTION_TOKEN = "ExecutionToken";
	const SMASH_TOKEN = "MeteorSmash_Guard";

	// PB's kick started while the kicker holds PlayerDashed is its drop kick (BaseWeapon_Melee.zsc DoKick), which hits as
	// ExtremePunches (MELEE.dec:1621-1649). Every PB kick and fist strike is a KickAttack (:1473, :1651); its quick melee
	// swings a KnifeSwing (:1851).
	const DASHED_TOKEN = "PlayerDashed";
	const PB_STRIKE = "KickAttack";
	const PB_KNIFE = "KnifeSwing";
	const DROP_KICK_TYPE = "ExtremePunches";
	const BLOOD_PUNCH_TYPE = "BloodPunch";

	// The longest slowdown a roll stretches by: Bullet Time X's dodge slows the player 14 times (its cvarinfo).
	const MAX_SLOW = 16.0;

	// A view offset under this many degrees or map units counts as none.
	const NO_OFFSET = 0.001;

	// Degrees short of 180 that set a roll offset's arc at a crossing through straight up (Late).
	const CROSS_NUDGE = 0.01;

	// Tics a dash takes to bring the eye and the gun back down for the join.
	const DASH_EASE = 4.0;

	// The tackle's search past touching, and the mass its knockback is sized for (Actor's default Mass is 100).
	const RAM_LOOK = 64.0;
	const RAM_MASS = 100.0;

	// A tackle's jolt: its length in tics and its strongest shake.
	const RAM_SHAKE_TICS = 8;
	const RAM_SHAKE_MOST = 4;

	// The Buzzsaw's chainsaws. Doom's (engine Chainsaw: A_Saw's full sound weapons/sawfull, its hit weapons/sawhit). PB's
	// (actors/Weapons/Slot1/SAW.dec PB_Chainsaw): the spinning blade CSA1 E-G of ClassicAttackCleanLoop, CSA2-CSA4 under
	// the visor's red, blue and green blood tokens, its loop on CHAN_7 and stop sound, its hit sound (PB_SawAttack,
	// zscript/Weapons/BaseWeapon_Functions.zsc) and its teeth's puff, which on a wall plays PB's sparks and hit sound
	// (actors/Effects/PUFF.dec SSawPuff, SSawPuff2).
	const DOOM_SAW = "Chainsaw";
	const DOOM_SAW_LOOP = "weapons/sawfull";
	const DOOM_SAW_HIT = "weapons/sawhit";
	const DOOM_PUFF = "BulletPuff";
	const PB_SAW = "PB_Chainsaw";
	const PB_SAW_LOOP = "weapons/chainsaw/loop";
	const PB_SAW_STOP = "weapons/chainsaw/stop";
	const PB_SAW_HIT = "Machete/Yum";
	const PB_SAW_PUFF = "SSawPuff2";
	const PB_BLADE = "CSA1";
	const PB_BLADE_RED = "CSA2";
	const PB_BLADE_BLUE = "CSA3";
	const PB_BLADE_GREEN = "CSA4";
	const PB_RED_TOKEN = "PowerBloodOnVisor";
	const PB_BLUE_TOKEN = "PowerBlueBloodOnVisor";
	const PB_GREEN_TOKEN = "PowerGreenBloodOnVisor";

	// The saw's loop shares PB's channel, so a saw already running keeps one loop; its bite replaces itself each tic, as
	// A_Saw's hit sound does on CHAN_WEAPON; the grind has its own.
	const SAW_CHANNEL = CHAN_7;
	const SAW_BITE_CHANNEL = 78;
	const SAW_GRIND_CHANNEL = 79;

	// The most traces one tic's sweep takes, and how far above the top of its travel a weapon layer still counts as
	// raised (A_Raise brings it down from WEAPONBOTTOM to WEAPONTOP, constants.zs).
	const SAW_SAMPLES_MOST = 12;
	const RAISED_SLACK = 24.0;

	// A surface hit's jolt, in tics, and the sparks' soft dot (tools/make_sparks.py), which each spark's color tints.
	const SAW_SHAKE_TICS = 4;
	const SPARK_TEXTURE = "graphics/first_person_rolling/spark.png";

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

	// The roll's place in its chain (1, then 2 and on after dashes), and whether it started slowed by Bullet Time X.
	int chainCount;
	bool slowed;
	Vector2 heading;
	double fromSpeed;
	double toSpeed;
	bool thudded;
	double turn;
	double dz;

	// A back flip's turn about: the whole turn (180, its sign the side it turns to) and the share given so far.
	double twist;
	double twisted;

	// The turn's curve (Curve): from (segAge, segFrom, segRate) to (length, 360, endRate).
	int segAge;
	double segFrom;
	double segRate;
	double endRate;

	// A dash, granted by the Dash module: whether this roll runs on into the next (chainOut) or came from one
	// (chainIn), the age it came at, the push it surged to and eases to (map units a tic, in the player's time), and
	// whether this roll dashed or came from a dash.
	bool chainIn;
	bool chainOut;
	int dashAge;
	double surge;
	double surgeEnd;
	bool dashed;

	// The monsters this roll has tackled.
	Array<Actor> rammed;

	// The tic the turn ends (length, or sooner once a strike hurries it), and the hurry: from what age and progress.
	int endAge;
	bool hurried;
	int hurryAge;
	double hurryFrom;

	// A strike out of the roll: the one waiting (SK_*), then, once out, its window, the roll's heading it carries,
	// the monsters it has hit, whether its impact played, and the weapon whose kick and quick melee the roll holds.
	int strike;
	int strikeUntil;
	Vector2 strikeHeading;
	Array<Actor> struck;
	bool impactShown;
	bool impacting;

	// The haste of a strike out of a roll: its layers run an extra tic fproll_strike_haste of the time until hasteUntil,
	// the share carried in hasteDue. Whether GloryKills' crucible key was held last tic, and whether the roll lent
	// CantDoAction this tic.
	int hasteUntil;
	int hasteKind;
	double hasteDue;
	bool gloryWas;
	bool cantLent;
	Weapon heldWeapon;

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

	// Bullet time: `shooting` keeps a side roll's gun up and lifts a head-over-heels roll's while it looks out; `aiming`
	// (forward roll and back flip) carries the turn in the pawn's own yaw and pitch so shots go where the camera looks. The body's angles are
	// the player's own, mouse included; aimYaw/aimPitch are the last ones written into the pawn.
	bool shooting;
	bool aiming;
	double bodyYaw;
	double bodyPitch;
	double aimYaw;
	double aimPitch;
	bool aimFlipped;

	// The Buzzsaw: a chainsaw held out through the roll while Fire is held. `sawing` while it runs, `sawEver` once it has
	// this roll (the gun then moves at the saw's pace), `sawPowered` once a dash powers it. The sweep runs from last tic's
	// blade (`sawLast`); `sawDue` is bullet time's share of a bite; `sawTouched` a surface met last tic; `sawGrindAt` the
	// next grind. The weapon layer's x, rotation and pivot as the saw found them (`sawLayer` while it holds them), and the
	// blade's frames: PB's by its visor blood, else the weapon's own Fire frames.
	bool sawing;
	bool sawEver;
	bool sawPowered;
	bool sawPB;
	bool sawHasLast;
	Vector3 sawLast;
	double sawDue;
	bool sawTouched;
	bool sawFlare;
	int sawGrindAt;
	bool sawLayer;
	double gunBaseX;
	double baseRotation;
	Vector2 basePivot;
	bool basePivotPercent;
	Array<int> sawSprites;
	Array<int> sawFrames;

	play static FPRoll_Roll Make(int n)
	{
		let r = new("FPRoll_Roll");
		r.n = n;
		r.strikeUntil = -1;
		return r;
	}

	// The turn's rates at a frame `frac` of a tic on, in degrees a tic: x head over heels (about the body's left), y the
	// back flip's turn about (about the vertical), z a side roll (about the view's forward). Rate is Curve's derivative;
	// the turn about's is Ease's, 6u(1 - u), over its share of the roll.
	clearscope Vector3 Spin(double frac)
	{
		double age = level.maptime - began + frac;
		double t = Progress(age);
		double rate = Rate(age) * Sense(kind);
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
		Step();

		PlayerInfo p = players[n];

		Haste(p);
		gloryWas = pawn && Holds(pawn, GLORY_TOKEN);
	}

	private void Step()
	{
		Settle();

		PlayerInfo p = players[n];

		if (rolling)
		{
			String why = Interrupted(p);

			if (why != "")
			{
				Halt(why);
				return;
			}

			int age = level.maptime - began + 1;

			if (asked)
				TryDash(p, age);
			Buzzsaw(p);
			Strikes(p, age);

			Advance(p);
			return;
		}

		pawn = p.mo;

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
		// CantDoAction lent for GloryKills' handler goes back before PB's handlers, in the next player tick, read it.
		if (cantLent)
		{
			cantLent = false;

			Name cant = CANT_TOKEN;

			if (pawn)
				pawn.TakeInventory(cant, 1);
		}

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
			// A bullet-time head-over-heels roll carries its yaw and pitch in the pawn's own aim (Aim); the view keeps the roll.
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

		// The pawn has moved this tic and the camera is written: the blade cuts where the picture shows it.
		if (sawing)
			Saw(players[n], pawn.angle + ownYaw, pawn.pitch + ownPitch, pawn.Roll + ownRoll);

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

	// `chained`: a dash's run-on from the roll before, which keeps the gun resting and the eye low, starts turning at
	// `inRate` degrees a tic, and keeps the surge's speed.
	private void Start(PlayerInfo p, bool chained = false, double inRate = 0)
	{
		pawn = p.mo;
		asked = false;
		kind = Direction(p.cmd.forwardmove, p.cmd.sidemove);
		ground = OnGround(pawn);

		double slow = Slowdown(pawn);
		length = max(1, int(fproll_tics * slow + 0.5));
		heading = Actor.AngleToVector(pawn.angle + Bearing(kind));

		// A roll out of a run keeps the run's speed, up to fproll_speed_most; out of a dash, up to its surge.
		double along = pawn.Vel.XY dot heading;
		fromSpeed = max(fproll_speed, min(along * slow, chained ? surge * slow : fproll_speed_most)) / slow;
		toSpeed = fproll_speed_end / slow;

		segAge = 0;
		segFrom = 0;
		segRate = chained ? inRate : 0;
		endRate = 0;
		chainIn = chained;
		chainOut = false;
		dashed = chained;
		dashAge = 0;
		rammed.Clear();
		endAge = length;
		hurried = false;
		strike = SK_NONE;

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

		// Bullet time is the player slowed by Bullet Time X: every roll raises the gun (owner, 2026-12-19: "I specifically
		// wanted to raise the weapon during a roll in bullet time"). Head over heels, forward or back, on the ground or
		// in the air, aims where the camera looks.
		shooting = slow > 1.0 && Setting(p, 'fproll_bt_shoot');
		aiming = shooting && (kind == RK_FORWARD || kind == RK_BACK);
		bodyYaw = pawn.angle;
		bodyPitch = pawn.pitch;
		aimYaw = pawn.angle;
		aimPitch = pawn.pitch;
		aimFlipped = false;

		// A run-on keeps the gun where the roll before left it, its base and last write unchanged, and a Buzzsaw running.
		if (!chained)
		{
			gunDown = 0;
			sawing = false;
			sawEver = false;
			sawPowered = false;
			sawHasLast = false;
			sawTouched = false;

			PSprite gun = p.FindPSprite(PSP_WEAPON);
			gunHeld = gun != null;
			if (gun)
			{
				gunBase = gun.y;
				gunLast = gun.y;
			}
		}

		// A back flip turns the player about, to the side of a strafe key held with Back, else to the left.
		twist = kind == RK_BACK && Setting(p, 'fproll_turnaround') ? (p.cmd.sidemove > 0 ? -180.0 : 180.0) : 0.0;
		twisted = 0;

		// A run-on starts on the tic the roll before turns its last degree, so that tic is its age 0, turned 0: counted
		// from age 1 it would skip the join's frame (measured: 34 degrees in one tic between tics of 17).
		rolling = true;
		viewHeld = false;
		thudded = false;
		began = chained ? level.maptime + 1 : level.maptime;
		chainCount = chained ? chainCount + 1 : 1;
		slowed = slow > 1.0;

		pawn.A_StartSound("fproll/whoosh", CHAN_AUTO, CHANF_OVERLAP);
		Notify("fproll.roll", ground ? KindName(kind) : "air", chainCount, fromSpeed * slow);
		Note(String.Format("%s roll %s: %d tics, speed %.1f to %.1f, turn about %.0f%s%s", KindName(kind),
						   ground ? "on the ground" : "in the air", length, fromSpeed, toSpeed, twist,
						   aiming ? ", bullet time: aims where it looks" : shooting ? ", bullet time: gun up" : "",
						   chained ? String.Format(", chained in at %.1f a tic", inRate) : ""));

		Buzzsaw(p);
		Advance(p);
	}

	private void Advance(PlayerInfo p)
	{
		int age = level.maptime - began + 1;
		double t = Progress(age);

		turn = Curve(age) * Sense(kind);

		if (aiming)
			Absorb(p);
		TurnAbout(p, t);
		if (aiming)
			Aim(p);

		Tuck(p);
		double speed = Push(t, age);
		Ram(speed);
		Gun(p, t, age);
		HoldFire(p, sawing || gunDown > fproll_fire_tuck, sawing);
		SawGun(p);
		Dodge(t);

		// The eye drops toward fproll_eye over the floor and comes back up; in the air the tuck takes fproll_air_tuck of it.
		// Across a dash's join it stays down: from the dash on for the roll that runs on, to mid-roll for the next.
		double dip = sin(180.0 * t);
		if (chainIn && t < 0.5)
			dip = 1.0;
		if (chainOut && t > 0.5)
			dip = max(dip, Ease((age - dashAge) / DASH_EASE));

		double eye = p.viewz - pawn.pos.z;
		double depth = max(0.0, eye - fproll_eye) * (ground ? 1.0 : fproll_air_tuck);
		dz = -depth * dip;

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

		if (age < endAge)
			return;

		// A dash roll runs straight on into the next, the way the keys point now, turning at the join's rate; a
		// waiting strike comes out instead.
		bool chain = chainOut && strike == SK_NONE;
		double rate = endRate;

		End(chain ? "dashed on" : strike != SK_NONE ? "into a strike" : "done", chain);

		if (strike != SK_NONE)
		{
			LaunchStrike(p);
			return;
		}

		if (!chain)
			return;

		restUntil = 0;
		String why = Refusal(p);

		if (why == "")
			Start(p, true, rate);
		else
		{
			HoldFire(p, false);
			Note("dash run-on refused: " .. why);
		}
	}

	// The turn so far, 0 to 360, at a roll age: a cubic Hermite from (segAge, segFrom, segRate) to (endAge, 360,
	// endRate), turns in degrees and rates in degrees a tic. A plain roll is the smoothstep, still at both ends; a dash
	// lays a new curve from where the turn is, at its rate, to a join that runs on into the next roll at endRate.
	clearscope double Curve(double age)
	{
		double d = max(1.0, endAge - segAge);
		double s = clamp((age - segAge) / d, 0.0, 1.0);
		double s2 = s * s;
		double s3 = s2 * s;

		return (2 * s3 - 3 * s2 + 1) * segFrom + (s3 - 2 * s2 + s) * segRate * d + (3 * s2 - 2 * s3) * 360.0
			+ (s3 - s2) * endRate * d;
	}

	// The turn's rate in degrees a tic at a roll age: Curve's derivative.
	clearscope double Rate(double age)
	{
		double d = max(1.0, endAge - segAge);
		double s = clamp((age - segAge) / d, 0.0, 1.0);
		double s2 = s * s;

		return ((6 * s2 - 6 * s) * segFrom + (3 * s2 - 4 * s + 1) * segRate * d + (6 * s - 6 * s2) * 360.0
			+ (3 * s2 - 2 * s) * endRate * d) / d;
	}

	// Roll pressed again mid-roll: the Dash module decides and pays ("dash.ask.roll", its Dash_Service; Project
	// Brutality's dash meter), and names the push to surge to and ease to by the join. The turn's curve then runs on into
	// the next roll. One dash a roll; a press on the roll's first tic is the press that started it. Without the Dash
	// module there is no dash.
	private void TryDash(PlayerInfo p, int age)
	{
		if (chainOut || hurried || age < 2)
			return;

		// A chain holds fproll_chain_most rolls; past that the press does nothing, and the player stands up before the
		// next roll (owner, 2026-12-19: "rolls should be chainable to 3 max").
		if (chainCount >= fproll_chain_most)
		{
			refused = "chain full";
			return;
		}

		if (!AskDash("dash.ask.roll", KindName(kind), chainCount + 1))
		{
			refused = "no dash";
			return;
		}

		double slow = Slowdown(pawn);

		segFrom = Curve(age);
		segRate = Rate(age);
		segAge = age;
		endRate = 360.0 / length;
		chainOut = true;
		dashed = true;
		dashAge = age;
		surge = AskDashSpeed("dash.ask.rollspeed") / slow;
		surgeEnd = AskDashSpeed("dash.ask.rollend") / slow;
		asked = false;

		Note(String.Format("dash at tic %d: turn %.1f at %.1f a tic, joins at %.1f, push %.1f to %.1f", age, segFrom, segRate,
						   endRate, surge, surgeEnd));
	}

	// The roll's progress, 0 to 1, at an age: age over length, or once hurried, the rest of the way by endAge.
	clearscope double Progress(double age)
	{
		if (!hurried)
			return clamp(age / double(length), 0.0, 1.0);

		return hurryFrom + (1.0 - hurryFrom) * clamp((age - hurryAge) / max(1.0, double(endAge - hurryAge)), 0.0, 1.0);
	}

	// A strike pressed while the gun is down waits for the roll's end, the latest press winning: Kick while the roll
	// holds PB's kick (HoldMelee), Quick Melee where the weapon has PB's QuickMelee, Fire or AltFire. While the gun is up
	// they act at once; a kick, a quick melee or a melee weapon's attack still lands as a strike out of the roll. Past
	// fproll_strike_from of the roll a waiting strike hurries the turn. Button edges: G_Ticker keeps oldbuttons before it
	// copies the new command (g_game.cpp:1278). True when a press waits.
	private bool Strikes(PlayerInfo p, int age)
	{
		if (!Setting(p, 'fproll_strike'))
			return false;

		int fresh = p.cmd.buttons & ~p.oldbuttons;
		bool down = gunDown > fproll_fire_tuck;

		// The Buzzsaw holds Fire for itself.
		if (sawing)
			fresh &= ~BT_ATTACK;
		Weapon w = p.ReadyWeapon;
		int pick = SK_NONE;

		bool glory = pawn && Holds(pawn, GLORY_TOKEN);

		// PB's kick, quick melee and equipment start from their own layers past the rest, held only while it rests
		// (HoldMelee), so the roll keeps them only then.
		if ((fresh & BT_USER4) && heldWeapon)
			pick = SK_KICK;
		else if ((fresh & BT_USER2) && heldWeapon && w.FindStateByString("QuickMelee"))
			pick = SK_QUICK;
		else if ((fresh & BT_USER1) && heldWeapon && w.FindStateByString("UseEquipment"))
			pick = SK_EQUIP;
		else if ((fresh & BT_ATTACK) && down)
			pick = SK_FIRE;
		else if ((fresh & BT_ALTATTACK) && down)
			pick = SK_ALTFIRE;
		else if (down && pawn && Holds(pawn, CANNON_TOKEN) && w && w.FindStateByString("FireShoulderCannon"))
			pick = SK_CANNON;
		else if (down && glory && !gloryWas && w && w.FindStateByString("GloryMelee"))
			pick = SK_CRUCIBLE;

		// The cannon's token waits with the roll; the crucible's press edge is kept from GloryKills' handler by lending
		// CantDoAction until Late.
		Name cannon = CANNON_TOKEN;
		Name cant = CANT_TOKEN;

		if (pick == SK_CANNON)
			pawn.TakeInventory(cannon, 1);
		if (pick == SK_CRUCIBLE && !pawn.FindInventory(cant))
		{
			pawn.GiveInventory(cant, 1);
			cantLent = true;
		}

		if (pick != SK_NONE)
		{
			strike = pick;
			Note(String.Format("strike %s waits, pressed at tic %d", StrikeName(pick), age));
		}
		else if (MeleePress(fresh, w))
		{
			OpenStrike();
			String which = (fresh & BT_USER4) ? "kick" : (fresh & BT_USER2) ? "melee" : (fresh & BT_ATTACK) ? "fire" : "altfire";

			if (dashed)
				AskDash("dash.ask.strike", which, 0);
			Notify("fproll.strike", which, dashed ? 1 : 0);
			Note(String.Format("strike at once, the gun up, at tic %d", age));
		}

		if (strike != SK_NONE && !hurried && Progress(age) >= fproll_strike_from)
			Hurry(age);

		return pick != SK_NONE;
	}

	// Whether this tic's presses start a melee strike: PB's kick or quick melee, or a melee weapon's Fire or AltFire.
	private play static bool MeleePress(int fresh, Weapon w)
	{
		if (!w)
			return false;
		if ((fresh & BT_USER4) && w.FindStateByString("DoKick") != null)
			return true;
		if ((fresh & BT_USER2) && w.FindStateByString("QuickMelee") != null)
			return true;
		return (fresh & (BT_ATTACK | BT_ALTATTACK)) && w.bMeleeWeapon;
	}

	// Opens a strike's impact window (Impact): fproll_strike_window tics, thrown along the roll's heading.
	private void OpenStrike()
	{
		strikeUntil = level.maptime + int(fproll_strike_window * Slowdown(pawn) + 0.5);
		strikeHeading = heading;
		struck.Clear();
		impactShown = false;
	}

	// The turn finishes within fproll_strike_finish tics from here: a new curve from where it is, at its rate, to 360
	// at rest; a dash's run-on gives way to the strike.
	private void Hurry(int age)
	{
		double from = Curve(age);
		double rate = Rate(age);

		hurryFrom = Progress(age);
		hurryAge = age;
		hurried = true;
		endAge = min(endAge, age + max(1, int(fproll_strike_finish * Slowdown(pawn) + 0.5)));
		segFrom = from;
		segRate = rate;
		segAge = age;
		endRate = 0;
		chainOut = false;

		Note(String.Format("hurry at tic %d: turn %.1f at %.1f a tic, up by tic %d", age, from, rate, endAge));
	}

	// The waiting strike, the tic the roll ends: PB's kick and quick melee start as PB's own handlers start them
	// (BaseWeapon.zc KickHandler_Overlay, :589-595, and the ready loop, :566-567); Fire and AltFire as the engine fires
	// (PlayerPawn.FireWeapon). A kick, a quick melee or a melee weapon's attack opens the impact window; out of a dashed
	// roll the dash strike's window too, and the kick is PB's drop kick: DoKick goes there while the kicker holds
	// PlayerDashed, which the roll lends for DoKick's instant first frames (SetPSprite runs them at once).
	private void LaunchStrike(PlayerInfo p)
	{
		int which = strike;
		strike = SK_NONE;

		Weapon w = p.ReadyWeapon;

		if (!w || pawn.health <= 0)
			return;

		// Out of a dash roll the Dash module opens its dash strike; for a kick it may ask for PB's drop kick.
		bool melee = false;
		bool hard = dashed && AskDash("dash.ask.strike", NoticeName(which), 1) != 0;

		if (which == SK_KICK)
		{
			State kick = w.FindStateByString("DoKick");

			if (!kick)
				return;

			Name dashToken = DASHED_TOKEN;
			bool lend = hard && !pawn.FindInventory(dashToken);

			if (lend)
				pawn.GiveInventory(dashToken, 1);

			w.A_SetUserVar('usingKick', 1);
			p.SetPSprite(PB_KICK_LAYER, kick);

			if (lend)
				pawn.TakeInventory(dashToken, 1);

			PSprite leg = p.FindPSprite(PB_KICK_LAYER);

			if (leg)
			{
				leg.bAddWeapon = false;
				leg.bAddBob = false;
				leg.bPlayerTranslated = true;
			}
			melee = true;
		}
		else if (which == SK_QUICK)
		{
			State swing = w.FindStateByString("QuickMelee");

			if (!swing)
				return;

			w.A_SetUserVar('usingMelee', 1);
			p.SetPSprite(PB_QUICK_LAYER, swing);
			melee = true;
		}
		else if (which == SK_FIRE)
		{
			pawn.FireWeapon(null);
			melee = w.bMeleeWeapon;
		}
		else if (which == SK_ALTFIRE)
		{
			pawn.FireWeaponAlt(null);
			melee = w.bMeleeWeapon;
		}
		else if (which == SK_EQUIP)
		{
			// As PB's handler starts it (BaseWeapon.zc:516-519).
			State use = w.FindStateByString("UseEquipment");

			if (use)
				p.SetPSprite(PB_EQUIP_LAYER, use);
		}
		else if (which == SK_CANNON)
		{
			// GloryKills' handler fires it later this tic.
			Name cannon = CANNON_TOKEN;
			pawn.GiveInventory(cannon, 1);
		}
		else if (which == SK_CRUCIBLE)
		{
			// As GloryKills' handler starts it; a key let go mid-roll swings as soon as the blade is out (HoldCrucible).
			State glory = w.FindStateByString("GloryMelee");

			if (glory)
				p.SetPSprite(PSP_WEAPON, glory);
		}

		hasteUntil = level.maptime + int(fproll_strike_haste_tics * Slowdown(pawn) + 0.5);
		hasteKind = which;
		hasteDue = 0;

		if (melee)
			OpenStrike();

		Notify("fproll.strike", NoticeName(which), dashed ? 1 : 0);
		Note(String.Format("strike %s out of the roll%s", StrikeName(which), melee ? ", impact window open" : ""));
	}

	// A strike's first hit on each monster, from the handler's WorldThingDamaged: fproll_strike_bonus more damage, a throw
	// along the roll's heading and away from the player, the monster's frame held fproll_strike_stop tics, and once a
	// strike the impact sound, a camera jolt and a field-of-view punch the engine eases back (PlayerPawn.CheckFOV). The
	// Dash module may raise the hit's base first ("dash.ask.base": a dash strike does at least a drop kick's damage,
	// as ExtremePunches), and the bonus applies on top. A PB death can delete the monster inside DamageMobj (meteor_smash
	// CLAUDE.md).
	void Impact(WorldEvent e)
	{
		if (impacting || !pawn || e.DamageSource != pawn)
			return;

		Actor mo = e.Thing;

		if (!mo || !mo.bISMONSTER)
			return;

		if (level.maptime > strikeUntil || struck.Find(mo) != struck.Size())
			return;

		// GloryKills' blood punch queues out of a roll but takes no bonus (owner, 2026-12-19: "a blood-punch is already
		// overpowered enough. It shouldnt get a boost"). Its saw and its blast both hit as BloodPunch
		// (BaseWeapon_Glorykill.zsc BloodPunch, BloodPunch.txt BloodPunchPuff).
		Name bloodPunch = BLOOD_PUNCH_TYPE;

		if (e.DamageType == bloodPunch)
			return;

		struck.Push(mo);

		if (!impactShown)
		{
			impactShown = true;
			pawn.A_StartSound("fproll/strike", CHAN_AUTO, CHANF_OVERLAP);
			pawn.A_QuakeEx(2, 2, 2, STRIKE_SHAKE_TICS, 0, 1, "", QF_SCALEDOWN, rollintensity: 0.6);

			PlayerInfo p = pawn.player;

			if (p && p.FOV == p.DesiredFOV)
				p.FOV = p.DesiredFOV - fproll_strike_fov;
		}

		if (mo.bDestroyed || mo.health <= 0)
			return;

		// The sums run in the strike's own damage. The monster's factors and PB's scaling then apply to the extra as they
		// did to the hit (measured on PB's baron: a jab's 16 landed as 30, an extra 70 as 132).
		Name what = mo.GetClassName();
		int raw = RawDamage(e.Inflictor, e.Damage);
		String inflictor = "";

		if (e.Inflictor)
			inflictor = e.Inflictor.GetClassName();

		int base = max(raw, AskDash("dash.ask.base", inflictor, raw, n, mo));
		bool hard = base > raw;
		int extra = int(base * (1.0 + fproll_strike_bonus) + 0.5) - raw;
		Name damageKind = e.DamageType;

		if (hard)
			damageKind = DROP_KICK_TYPE;

		if (extra > 0)
		{
			impacting = true;
			mo.DamageMobj(pawn, pawn, extra, damageKind);
			impacting = false;
		}

		if (mo.bDestroyed || mo.health <= 0)
		{
			Note(String.Format("%s finished %s: %d landed of %d, +%d %s", hard ? "dash strike" : "strike", what, e.Damage, raw, extra,
							   damageKind));
			return;
		}

		if (!mo.bDONTTHRUST)
		{
			Vector2 away = pawn.Vec2To(mo);
			Vector2 dir = strikeHeading;

			if (away.Length() > 0.01)
				dir = away.Unit() + strikeHeading;
			if (dir.Length() > 0.01)
				dir = dir.Unit();

			mo.Vel.XY += dir * fproll_strike_thrust * RAM_MASS / max(RAM_MASS / 4, mo.Mass);
			mo.Vel.Z += fproll_strike_lift;
		}

		if (mo.tics > 0)
			mo.tics += int(fproll_strike_stop * Slowdown(pawn) + 0.5);

		Note(String.Format("%s hit %s: %d landed of %d, +%d %s", hard ? "dash strike" : "strike", what, e.Damage, raw, extra,
						   damageKind));
	}

	// A hit's damage before the monster's factors. PB's kicks, fist strikes and knife swings define theirs exactly
	// (Damage (16), MELEE.dec), a damage function GetMissileDamage runs (gzdoom-rt p_mobj.cpp:3119-3149; a parenthesized
	// value stores DamageVal -1, thingdef_parse.cpp:684-691); any other hit, what landed.
	private play static int RawDamage(Actor inflictor, int landed)
	{
		if (!Descends(inflictor, PB_STRIKE) && !Descends(inflictor, PB_KNIFE))
			return landed;

		int raw = inflictor.GetMissileDamage(0, 1);
		return raw > 0 ? raw : landed;
	}

	// Whether an actor's class is `ancestor` or derives from it, the class looked up through a variable: a class literal
	// converts at compile time and fails the load without PB (actor.zs:921).
	private clearscope static bool Descends(Actor mo, Name ancestor)
	{
		class<Object> base = (class<Object>)(ancestor);

		if (!mo || !base)
			return false;

		for (class<Object> c = mo.GetClass(); c; c = c.GetParentClass())
		{
			if (c == base)
				return true;
		}
		return false;
	}

	// While the weapon rests the roll holds PB's kick and quick melee. Their handlers run on their own layers, past the
	// rest, and start one only while the weapon's usingKick or usingMelee is false (BaseWeapon.zc:505-522, :589;
	// measured: a quick melee swung mid-roll with the gun tucked). Written by name, so the roll names no PB class. A kick
	// already under way keeps its own.
	private void HoldMelee(PlayerInfo p, bool on)
	{
		Weapon w = on ? p.ReadyWeapon : null;

		if (heldWeapon && heldWeapon != w)
		{
			heldWeapon.A_SetUserVar('usingKick', 0);
			heldWeapon.A_SetUserVar('usingMelee', 0);
			heldWeapon = null;
		}

		Name kicking = KICKING_TOKEN;

		if (!w || heldWeapon == w || !w.FindStateByString("DoKick") || pawn.FindInventory(kicking))
			return;

		w.A_SetUserVar('usingKick', 1);
		w.A_SetUserVar('usingMelee', 1);
		heldWeapon = w;
	}

	clearscope static String StrikeName(int which)
	{
		switch (which)
		{
			case SK_KICK:
				return "kick";
			case SK_QUICK:
				return "quick melee";
			case SK_FIRE:
				return "fire";
			case SK_ALTFIRE:
				return "alt fire";
			case SK_EQUIP:
				return "equipment";
			case SK_CANNON:
				return "shoulder cannon";
			case SK_CRUCIBLE:
				return "crucible";
		}
		return "none";
	}

	// A strike out of a roll runs a touch fast through its windup: its layers take an extra tic fproll_strike_haste of
	// the time for fproll_strike_haste_tics, through PSprite.Tick, so every frame's action still runs (the engine's
	// PowerDoubleFiringSpeed steps a layer twice the same way, player.zs PSprite.Tick). The weapon layer stops hasting
	// once it is ready again (a held crucible waits in A_WeaponReady).
	private void Haste(PlayerInfo p)
	{
		if (level.maptime > hasteUntil || rolling)
			return;

		hasteDue += fproll_strike_haste;

		if (hasteDue < 1.0)
			return;

		hasteDue -= 1.0;

		switch (hasteKind)
		{
			case SK_KICK:
				HasteLayer(p, PB_KICK_LAYER);
				break;
			case SK_QUICK:
				HasteLayer(p, PB_QUICK_LAYER);
				HasteLayer(p, PSP_WEAPON);
				break;
			case SK_EQUIP:
				HasteLayer(p, PB_EQUIP_LAYER);
				HasteLayer(p, PB_EQUIPMENT_LAYER);
				HasteLayer(p, PSP_WEAPON);
				break;
			default:
				HasteLayer(p, PSP_WEAPON);
				break;
		}
	}

	private void HasteLayer(PlayerInfo p, int layer)
	{
		if (layer == PSP_WEAPON && (p.WeaponState & (WF_WEAPONREADY | WF_WEAPONREADYALT)))
			return;

		// The Dash module's Dash Punch holds the weapon's frame (dash.state 1 << 7); a hasted tic would cut it short.
		if (layer == PSP_WEAPON && (AskDash("dash.state") & 128))
			return;

		PSprite psp = p.FindPSprite(layer);

		if (!psp || !psp.CurState || psp.Tics <= 0)
			return;

		// A layer that changed state this tic is marked processed and its Tick does nothing (p_pspr.cpp:491); the engine
		// clears the mark each tic (DPSprite::NewTick, :455-473).
		psp.processPending = true;
		psp.Tick();
		Note(String.Format("haste: layer %d a tic ahead", layer));
	}

	// The Dash module's answer: every Service whose class name holds "Dash" is asked, the largest answer wins (other
	// listeners answer 0). Dash_Service answers the "dash.ask." requests.
	private int AskDash(String request, String which = "", int count = 0, double d = 0, Object o = null)
	{
		let it = ServiceIterator.Find("Dash");
		Service sv;
		int answer = 0;

		while ((sv = it.Next()))
			answer = max(answer, sv.GetInt(request, which, count, d, o ? o : Object(pawn)));
		return answer;
	}

	private double AskDashSpeed(String request)
	{
		let it = ServiceIterator.Find("Dash");
		Service sv;
		double answer = 0;

		while ((sv = it.Next()))
			answer = max(answer, sv.GetDouble(request, "", 0, 0, pawn));
		return answer;
	}

	// Monsters a ground roll runs into take fproll_ram_damage times the roll's speed over its normal start, once a roll,
	// and fly back along the heading, harder for lighter bodies. Ahead of the body and overlapping its height, within
	// fproll_ram_reach of touching after this tic's push: a move that would overlap a body is refused whole
	// (P_TryMove), so the roll stops up to a tic's push short of it (measured: 7 units short at 14.5 a tic).
	private void Ram(double speed)
	{
		if (!fproll_ram || !ground || speed <= 0)
			return;

		double hard = speed * Slowdown(pawn) / max(1.0, fproll_speed);
		double reach = fproll_ram_reach + speed;
		let it = BlockThingsIterator.Create(pawn, pawn.radius + reach + RAM_LOOK);
		bool hit = false, bumped = false;

		// The walk finishes before any hit: the iterator holds the next block node, and a death or knockdown that
		// removes or moves a neighbor frees it (p_maputl.cpp FBlockThingsIterator::Next reads block->NextActor ahead).
		Array<Actor> near;
		while (it.Next())
			near.Push(it.thing);

		for (int i = 0; i < near.Size(); i++)
		{
			Actor mo = near[i];

			if (!mo || mo.bDestroyed || mo == pawn || mo.player || rammed.Find(mo) != rammed.Size())
				continue;

			bool body = mo.bISMONSTER && mo.bSHOOTABLE && !mo.bFRIENDLY && mo.health > 0;

			// A solid object in the way (a barrel, a lamp, a column) is felt, and one marked pushable is shoved.
			if (!body && !(mo.bSOLID && !mo.bISMONSTER && !mo.bCORPSE))
				continue;

			Vector3 to = pawn.Vec3To(mo);

			if (to.XY.Length() - mo.radius - pawn.radius > reach || (to.XY dot heading) <= 0)
				continue;
			if (to.Z > pawn.Height || to.Z + mo.Height < 0)
				continue;

			rammed.Push(mo);

			if (!body)
			{
				bumped = true;
				if (mo.bPUSHABLE && !mo.bDONTTHRUST)
					mo.Vel.XY += heading * fproll_ram_thrust * hard * RAM_MASS / max(RAM_MASS / 4, mo.Mass);
				Note(String.Format("bump: %s at %.1f a tic", mo.GetClassName(), speed));
				continue;
			}

			hit = true;
			int damage = int(fproll_ram_damage * hard + 0.5);
			mo.DamageMobj(pawn, pawn, damage, 'FPRollTackle');

			// A PB death can delete the monster inside DamageMobj (meteor_smash CLAUDE.md).
			if (mo && !mo.bDestroyed && mo.health > 0 && !mo.bDONTTHRUST)
			{
				mo.Vel.XY += heading * fproll_ram_thrust * hard * RAM_MASS / max(RAM_MASS / 4, mo.Mass);
				mo.Vel.Z += fproll_ram_lift;
			}

			// A Dash Roll knocks down as a kick does: the monster's own pain chance for 'Kick' and its Pain.Kick state,
			// Project Brutality's knockdown (IMPS.dec Pain.Kick: IsDown, a throw, GetUp). The damage stays the tackle's.
			bool down = false;

			if (dashed && fproll_ram_knock && mo && !mo.bDestroyed && mo.health > 0)
				down = mo.TriggerPainChance('Kick');

			Note(String.Format("tackle: %s, %d damage at %.1f a tic%s", mo.GetClassName(), damage, speed, down ? ", knocked down" : ""));
		}

		// Once a tic: the hit's sound (its rumble with it, SNDINFO) and a jolt growing with the speed, a Dash Roll's
		// about twice a plain roll's.
		if (hit)
		{
			int jolt = clamp(int(round(1.0 + hard)), 1, RAM_SHAKE_MOST);
			pawn.A_StartSound("fproll/tackle", CHAN_AUTO, CHANF_OVERLAP);
			pawn.A_QuakeEx(jolt, jolt, jolt, RAM_SHAKE_TICS, 0, 1, "", QF_SCALEDOWN, rollintensity: 0.3 * hard);
		}
		else if (bumped)
		{
			pawn.A_StartSound("fproll/bump", CHAN_AUTO, CHANF_OVERLAP);
			pawn.A_QuakeEx(1, 1, 1, RAM_SHAKE_TICS / 2, 0, 1, "", QF_SCALEDOWN, rollintensity: 0.2);
		}
	}

	// The Buzzsaw runs while Fire is held with a chainsaw ready, from the roll's first tic or any tic after, and stops when
	// Fire is let go, the weapon changes or the roll ends. A dash in it powers it up (sawPowered) for the rest of the chain.
	private void Buzzsaw(PlayerInfo p)
	{
		bool want = Setting(p, 'fproll_buzzsaw') && (p.cmd.buttons & BT_ATTACK) && IsSaw(p.ReadyWeapon);

		if (want && !sawing)
			StartSaw(p);
		else if (!want && sawing)
			StopSaw((p.cmd.buttons & BT_ATTACK) ? "the weapon changed" : "Fire let go");

		if (sawing && dashed && !sawPowered)
		{
			sawPowered = true;
			sawFlare = true;
			Notify("fproll.buzzsaw", "dash", chainCount);
			Note("buzzsaw powered by a dash");
		}
	}

	private void StartSaw(PlayerInfo p)
	{
		sawing = true;
		sawFlare = false;
		sawEver = true;
		sawPowered = dashed;
		sawHasLast = false;
		sawTouched = false;
		sawDue = 0;
		sawGrindAt = 0;
		sawPB = Descends(p.ReadyWeapon, PB_SAW);
		LoadBlade(p.ReadyWeapon);

		if (sawPB)
			pawn.A_StartSound(PB_SAW_LOOP, SAW_CHANNEL, CHANF_LOOPING | CHANF_NOSTOP);
		else
			pawn.A_StartSound(DOOM_SAW_LOOP, SAW_CHANNEL, CHANF_LOOPING | CHANF_NOSTOP);
		Notify("fproll.buzzsaw", dashed ? "dash" : "plain", chainCount);
		Note(String.Format("buzzsaw starts%s, %d blade frames", dashed ? ", dash-powered" : "", sawSprites.Size()));
	}

	// PB's saw goes back to its own attack while Fire is held, which starts its own loop; else the loop ends with PB's stop.
	private void StopSaw(String why)
	{
		if (!sawing)
			return;

		sawing = false;
		sawHasLast = false;

		if (pawn)
		{
			pawn.A_StopSound(SAW_CHANNEL);
			pawn.A_StopSound(SAW_GRIND_CHANNEL);

			PlayerInfo p = pawn.player;

			if (sawPB && !(p && (p.cmd.buttons & BT_ATTACK)))
				pawn.A_StartSound(PB_SAW_STOP, CHAN_AUTO, CHANF_OVERLAP);
			if (p)
				SawGunBack(p.FindPSprite(PSP_WEAPON));
		}

		Note("buzzsaw stops: " .. why);
	}

	// A weapon that is Doom's chainsaw or PB's, or descends from one.
	private clearscope static bool IsSaw(Weapon w)
	{
		return w && (Descends(w, DOOM_SAW) || Descends(w, PB_SAW));
	}

	// The blade's frames for the rested weapon layer. PB's spinning blade (its own frames, by name), else the first run of
	// drawn frames in the weapon's Fire state (Doom's: SAWG A and B).
	private void LoadBlade(Weapon w)
	{
		sawSprites.Clear();
		sawFrames.Clear();

		if (sawPB)
		{
			static const int BLADE_FRAMES[] = { 4, 5, 6, 5 };

			for (int i = 0; i < 4; i++)
			{
				sawSprites.Push(Actor.GetSpriteIndex(PB_BLADE));
				sawFrames.Push(BLADE_FRAMES[i]);
			}
			return;
		}

		State s = w ? w.FindState("Fire") : null;

		for (int i = 0; s && i < SAW_SAMPLES_MOST * 4; i++)
		{
			bool drawn = s.Tics > 0 && s.ValidateSpriteFrame();

			if (!drawn && sawSprites.Size())
				break;
			if (drawn)
			{
				sawSprites.Push(s.sprite);
				sawFrames.Push(s.Frame);
			}
			s = s.NextState;
		}
	}

	// The blade's direction from this tic's camera (yaw, pitch and roll as the renderer takes them, the axes as
	// RenderOverlay builds them): along the view head over heels, so it sweeps the floor ahead, behind and overhead; in a
	// side roll held out to the side it rolls toward, fproll_saw_side_lead degrees forward, so it cartwheels through the
	// floor first.
	private Vector3 Blade(double yaw, double pitch, double roll)
	{
		Vector3 fwd = (cos(yaw) * cos(pitch), sin(yaw) * cos(pitch), -sin(pitch));

		if (kind != RK_LEFT && kind != RK_RIGHT)
			return fwd;

		Vector3 left0 = (-sin(yaw), cos(yaw), 0);
		Vector3 up0 = (cos(yaw) * sin(pitch), sin(yaw) * sin(pitch), cos(pitch));
		Vector3 left = left0 * cos(roll) + up0 * sin(roll);
		Vector3 side = kind == RK_RIGHT ? -left : left;
		double lead = fproll_saw_side_lead;

		return (side * cos(lead) + fwd * sin(lead)).Unit();
	}

	// One tic of the Buzzsaw, once the saw is up: traces from the eye along the blade's sweep since last tic, every
	// fproll_saw_step degrees, fproll_saw_reach long (PB's A_Saw range, PB_SawAttack). The first thing each trace meets: a
	// shootable body is bitten once a tic; a floor, ceiling or wall throws sparks, once a tic. In Bullet Time X's slow
	// motion the saw bites once in the slowdown's tics, so a slowed roll deals what a plain one does.
	private void Saw(PlayerInfo p, double yaw, double pitch, double roll)
	{
		if (gunDown > fproll_fire_tuck)
		{
			sawHasLast = false;
			return;
		}

		Vector3 dir = Blade(yaw, pitch, roll);
		Vector3 from = sawHasLast ? sawLast : dir;
		double arc = acos(clamp(from dot dir, -1.0, 1.0));
		int steps = clamp(int(ceil(arc / max(1.0, fproll_saw_step))), 1, SAW_SAMPLES_MOST);
		double reach = fproll_saw_reach * (sawPowered ? fproll_saw_dash_reach : 1.0);
		double eye = p.viewz - pawn.pos.z + dz;

		sawDue += 1.0 / Slowdown(pawn);
		bool bite = sawDue >= 1.0;

		if (bite)
			sawDue -= 1.0;

		Array<Actor> bitten;
		bool touched = false;
		String what = "";

		for (int i = 1; i <= steps; i++)
		{
			Vector3 d = from + (dir - from) * (double(i) / steps);

			if (d.Length() < 0.01)
				continue;
			d = d.Unit();

			double ang = atan2(d.y, d.x);
			double pit = -asin(clamp(d.z, -1.0, 1.0));
			FLineTraceData hit;

			if (!pawn.LineTrace(ang, reach, pit, 0, eye, 0, 0, hit))
				continue;

			if (hit.HitType == FLineTraceData.TRACE_HitActor)
			{
				if (bite && Bite(hit.HitActor, ang, pit, reach, eye, bitten))
					what = what .. " bit " .. hit.HitActor.GetClassName();
			}
			else if (!touched && (hit.HitType == FLineTraceData.TRACE_HitFloor || hit.HitType == FLineTraceData.TRACE_HitCeiling
								  || hit.HitType == FLineTraceData.TRACE_HitWall))
			{
				touched = true;
				Sparks(hit, d);
				what = what .. String.Format(" sparks off the %s at %.0f", hit.HitType == FLineTraceData.TRACE_HitFloor ? "floor"
											 : hit.HitType == FLineTraceData.TRACE_HitCeiling ? "ceiling" : "wall", hit.Distance);
			}
		}

		// The grind and its rumble every fproll_saw_grind_every tics in contact, and a jolt as the blade meets a surface.
		if (touched && level.maptime >= sawGrindAt)
		{
			pawn.A_StartSound("fproll/grind", SAW_GRIND_CHANNEL);
			sawGrindAt = level.maptime + int(fproll_saw_grind_every * Slowdown(pawn) + 0.5);
		}
		if (touched && !sawTouched)
		{
			int jolt = sawPowered ? 2 : 1;
			pawn.A_QuakeEx(jolt, jolt, jolt, SAW_SHAKE_TICS, 0, 1, "", QF_SCALEDOWN);
		}

		Trail(from, dir, arc, eye);

		sawTouched = touched;
		sawLast = dir;
		sawHasLast = true;

		if (fproll_debug)
			Note(String.Format("saw: blade %.2f %.2f %.2f, %d traces over %.0f degrees%s%s", dir.x, dir.y, dir.z, steps, arc,
							   bite ? "" : ", no bite this tic", what));
	}

	// The blade's glowing trail: soft dots along this tic's sweep, every fproll_saw_trail_step degrees,
	// fproll_saw_trail_reach map units out along the blade, fproll_saw_trail_size across inside a halo
	// fproll_saw_trail_halo times as wide, fading and shrinking over fproll_saw_trail_life tics. They move with the player, so the sweep reads as a spinning disc around them. Once a
	// dash powers the saw, each dot is fproll_saw_trail_dash times as large and long-lived with a white-hot core, and the
	// tic the dash lands flares fproll_saw_flare_size across at the blade.
	private void Trail(Vector3 from, Vector3 dir, double arc, double eye)
	{
		TextureID glow = TexMan.CheckForTexture(SPARK_TEXTURE, TexMan.Type_Any);
		double gain = sawPowered ? fproll_saw_trail_dash : 1.0;
		double size = fproll_saw_trail_size * gain;
		int life = max(1, int(fproll_saw_trail_life * gain * Slowdown(pawn) + 0.5));
		double reach = fproll_saw_trail_reach;
		int dots = clamp(int(ceil(arc / max(1.0, fproll_saw_trail_step))), 1, SAW_SAMPLES_MOST * 2);
		Vector3 vel = pawn.Vel;

		for (int i = 1; i <= dots; i++)
		{
			Vector3 d = from + (dir - from) * (double(i) / dots);

			if (d.Length() < 0.01)
				continue;

			Vector3 at = (0, 0, eye) + d.Unit() * reach;

			double halo = size * fproll_saw_trail_halo;

			pawn.A_SpawnParticleEx("ff 60 10", glow, STYLE_Add, SPF_FULLBRIGHT, life, halo, 0, at.x, at.y, at.z, vel.x, vel.y,
								   vel.z, 0, 0, 0, 0.5, -1, -halo / life);
			pawn.A_SpawnParticleEx("ff 90 28", glow, STYLE_Add, SPF_FULLBRIGHT, life, size, 0, at.x, at.y, at.z, vel.x, vel.y,
								   vel.z, 0, 0, 0, 1.0, -1, -size / life);
			if (sawPowered)
				pawn.A_SpawnParticleEx("ff e8 a8", glow, STYLE_Add, SPF_FULLBRIGHT, max(1, life / 2), size * 0.45, 0, at.x, at.y,
									   at.z, vel.x, vel.y, vel.z, 0, 0, 0, 1.0, -1, -size * 0.9 / life);
		}

		if (!sawFlare)
			return;

		sawFlare = false;

		Vector3 at = (0, 0, eye) + dir * reach;
		double flare = fproll_saw_flare_size;

		pawn.A_SpawnParticleEx("ff a0 30", glow, STYLE_Add, SPF_FULLBRIGHT, 8, flare, 0, at.x, at.y, at.z, vel.x, vel.y, vel.z,
							   0, 0, 0, 1.0, -1, -flare / 8);
		pawn.A_SpawnParticleEx("ff f4 d0", glow, STYLE_Add, SPF_FULLBRIGHT, 5, flare * 0.5, 0, at.x, at.y, at.z, vel.x, vel.y,
							   vel.z, 0, 0, 0, 1.0, -1, -flare * 0.1);
	}

	// A bite: the saw's own hit along that trace, as A_Saw strikes, once a tic a body, never a player or a friend.
	// fproll_saw_damage, fproll_saw_dash times that once powered. PB's chainsaw cuts with its teeth's puff (its damage type
	// Cut, its gore), any other with Doom's puff and the engine's own damage type. True when it bit.
	private bool Bite(Actor mo, double ang, double pit, double reach, double eye, out Array<Actor> bitten)
	{
		if (!mo || mo == pawn || mo.player || mo.bFRIENDLY || !mo.bSHOOTABLE || bitten.Find(mo) != bitten.Size())
			return false;

		bitten.Push(mo);

		Name puffName = sawPB ? PB_SAW_PUFF : DOOM_PUFF;
		class<Actor> puff = (class<Actor>)(puffName);
		Name hurt = puff ? GetDefaultByType(puff).DamageType : 'None';
		int damage = int(fproll_saw_damage * (sawPowered ? fproll_saw_dash : 1.0) + 0.5);

		pawn.LineAttack(ang, reach, pit, damage, hurt, puff, LAF_ISMELEEATTACK | LAF_OVERRIDEZ, null, eye);
		if (sawPB)
			pawn.A_StartSound(PB_SAW_HIT, SAW_BITE_CHANNEL);
		else
			pawn.A_StartSound(DOOM_SAW_HIT, SAW_BITE_CHANNEL);
		return true;
	}

	// Sparks off the surface the blade meets: fproll_saw_sparks of them (fproll_saw_sparks_dash once powered), thrown
	// along the blade's bounce off the surface, spread fproll_saw_spark_spread, falling fproll_saw_spark_fall a tic, half to
	// one and a half fproll_saw_spark_size across and shrinking, with a hot flash fproll_saw_flash_size across at the point.
	// The soft dot draws them round on every particle style (a textured particle draws as a smooth one, gzdoom-rt
	// hw_sprites.cpp). PB's saw puff plays PB's own sparks and hit sound there too.
	private void Sparks(FLineTraceData hit, Vector3 d)
	{
		Vector3 normal = (0, 0, 1);

		if (hit.HitType == FLineTraceData.TRACE_HitCeiling)
			normal = (0, 0, -1);
		else if (hit.HitType == FLineTraceData.TRACE_HitWall && hit.HitLine)
		{
			Vector2 along = hit.HitLine.delta;

			if (along.Length() > 0.01)
			{
				Vector2 face = (along.y, -along.x).Unit();
				normal = hit.LineSide == 1 ? (-face.x, -face.y, 0) : (face.x, face.y, 0);
			}
		}

		Vector3 at = hit.HitLocation + normal - pawn.pos;
		Vector3 bounce = d - normal * 2.0 * (d dot normal);
		int count = sawPowered ? fproll_saw_sparks_dash : fproll_saw_sparks;
		double spread = fproll_saw_spark_spread;
		double speed = fproll_saw_spark_speed;
		int life = max(1, fproll_saw_spark_life);
		double size = fproll_saw_spark_size;
		TextureID glow = TexMan.CheckForTexture(SPARK_TEXTURE, TexMan.Type_Any);

		for (int i = 0; i < count; i++)
		{
			Vector3 v = bounce + (frandom(-spread, spread), frandom(-spread, spread), frandom(-spread, spread)) + normal * 0.25;

			if (v.Length() < 0.01)
				v = normal;
			v = v.Unit() * speed * frandom(0.5, 1.5);

			int pick = random(0, 2);
			color tint = "ff f0 b0";

			if (pick == 1)
				tint = "ff b8 40";
			else if (pick == 2)
				tint = "ff 78 18";

			int span = random(max(1, life / 2), life);
			double across = size * frandom(0.5, 1.5);

			pawn.A_SpawnParticleEx(tint, glow, STYLE_Add, SPF_FULLBRIGHT, span, across, 0, at.x, at.y, at.z, v.x, v.y, v.z, 0, 0,
								   -fproll_saw_spark_fall, 1.0, -1, -across / span);
		}

		double flash = fproll_saw_flash_size * (sawPowered ? 1.5 : 1.0);

		pawn.A_SpawnParticleEx("ff d8 80", glow, STYLE_Add, SPF_FULLBRIGHT, 2, flash, 0, at.x, at.y, at.z, 0, 0, 0, 0, 0, 0, 0.9, -1,
							   -flash / 2);

		Name puffName = PB_SAW_PUFF;
		class<Actor> puff = (class<Actor>)(puffName);

		if (sawPB && puff)
		{
			let mark = Actor.Spawn(puff, hit.HitLocation + normal);

			if (mark)
			{
				mark.angle = atan2(-d.y, -d.x);
				mark.target = pawn;
			}
		}
	}

	// The rested weapon layer shows the blade: PB's frames by its visor blood, else the weapon's Fire frames, a frame a tic
	// once powered, else every second; shaken fproll_saw_shake (doubled once powered); in a side roll slid
	// fproll_saw_side_shift and tilted fproll_saw_side_tilt toward the blade's side about the sprite's foot. What it changes
	// goes back as it found it (SawGunBack).
	private void SawGun(PlayerInfo p)
	{
		PSprite gun = p.FindPSprite(PSP_WEAPON);

		if (!sawing || !gun || !restFrom)
		{
			SawGunBack(gun);
			return;
		}

		if (!sawLayer)
		{
			sawLayer = true;
			gunBaseX = gun.x;
			baseRotation = gun.rotation;
			basePivot = gun.pivot;
			basePivotPercent = gun.bPivotPercent;
		}

		int frames = sawSprites.Size();

		if (frames)
		{
			int i = (level.maptime / (sawPowered ? 1 : 2)) % frames;
			int sprite = sawSprites[i];

			if (sawPB)
			{
				Name red = PB_RED_TOKEN, blue = PB_BLUE_TOKEN, green = PB_GREEN_TOKEN;

				if (Holds(pawn, green))
					sprite = Actor.GetSpriteIndex(PB_BLADE_GREEN);
				else if (Holds(pawn, blue))
					sprite = Actor.GetSpriteIndex(PB_BLADE_BLUE);
				else if (Holds(pawn, red))
					sprite = Actor.GetSpriteIndex(PB_BLADE_RED);
			}
			if (sprite >= 0)
			{
				gun.Sprite = sprite;
				gun.Frame = sawFrames[i];
			}
		}

		double side = kind == RK_RIGHT ? 1.0 : kind == RK_LEFT ? -1.0 : 0.0;
		double extent = 1.0 - gunDown;
		double shake = fproll_saw_shake * (sawPowered ? 2.0 : 1.0);

		gun.oldx = gun.x;
		gun.x = gunBaseX + side * fproll_saw_side_shift * extent + frandom(-shake, shake);
		gun.y += frandom(-shake, shake);
		gunLast = gun.y;
		gun.bPivotPercent = true;
		gun.pivot = (0.5, 1.0);
		gun.rotation = baseRotation - side * fproll_saw_side_tilt * extent;
	}

	private void SawGunBack(PSprite gun)
	{
		if (!sawLayer)
			return;

		sawLayer = false;

		if (!gun)
			return;

		gun.x = gunBaseX;
		gun.oldx = gunBaseX;
		gun.rotation = baseRotation;
		gun.pivot = basePivot;
		gun.bPivotPercent = basePivotPercent;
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

	// A bullet-time head-over-heels roll: P_PlayerThink turned the written aim by this tic's mouse; that turn goes to the body.
	// Past straight up or down the aim's pitch runs against the body's (Aim writes 180 - P), so it carries back negated.
	private void Absorb(PlayerInfo p)
	{
		double dp = pawn.pitch - aimPitch;

		bodyYaw += Actor.deltaangle(aimYaw, pawn.angle);
		bodyPitch = clamp(bodyPitch + (aimFlipped ? -dp : dp), p.MinPitch, p.MaxPitch);
	}

	// A bullet-time head-over-heels roll's camera direction, written into the pawn's own angle and pitch, so hitscan and missiles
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
	// reads the trigger again on the next tic. PB's Ready is its draw animation, so the layer never goes there. The
	// Buzzsaw (`saw`) takes a raised saw from any state, its own attack included, which it resumes after.
	private void HoldFire(PlayerInfo p, bool hold, bool saw = false)
	{
		PSprite psp = p.FindPSprite(PSP_WEAPON);
		State rest = GetDefaultByType("FPRoll_GunRest").FindState("Rest");
		bool resting = psp && rest && psp.CurState == rest;

		if (hold)
		{
			bool ready = p.WeaponState & (WF_WEAPONREADY | WF_WEAPONREADYALT);
			bool raised = psp && p.PendingWeapon == WP_NOCHANGE && (gunHeld ? gunBase : psp.y) < WEAPONTOP + RAISED_SLACK;

			if (!resting && psp && rest && psp.CurState && p.ReadyWeapon && (ready || (saw && raised)))
			{
				restFrom = psp.CurState;
				psp.SetState(rest);
				resting = true;
			}

			if (resting)
				p.WeaponState = 0;
			HoldMelee(p, resting);
			return;
		}

		HoldMelee(p, false);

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

	// On the ground the roll drives the body along its heading, easing from fromSpeed to toSpeed; after a dash, at least
	// the surge, easing from its push at the dash to its end at the join. The push, or 0 off the ground.
	private double Push(double t, int age)
	{
		if (!ground || !OnGround(pawn))
			return 0;

		double speed = fromSpeed + (toSpeed - fromSpeed) * t;

		if (chainOut)
		{
			double u = clamp((age - dashAge) / max(1.0, double(length - dashAge)), 0.0, 1.0);
			speed = max(speed, surge + (surgeEnd - surge) * u);
		}

		pawn.Vel.XY = heading * speed;
		return speed;
	}

	// The gun drops `gunDown` times fproll_gun_drop below wherever the weapon puts it this tic: PB sets the weapon layer's
	// offset every tic, a raise or lower steps it (gzdoom-view-handoff), so a y that differs from the last write is the
	// new base. oldy carries the last write so the drop interpolates. gunDown follows the roll's share outside bullet
	// time; in it a side roll keeps the gun up and a head-over-heels roll lifts it while the camera looks out, within
	// fproll_aim_pitch of level, fully down fproll_aim_band past that, moving fproll_gun_rate a tic in the player's time.
	// Across a dash's join the gun stays down: it goes back down over DASH_EASE tics from the dash and starts the next
	// roll down.
	private void Gun(PlayerInfo p, double t, int age)
	{
		double was = gunDown;

		if (!shooting)
		{
			double down = chainIn ? 1.0 : Ease(t / max(0.01, fproll_gun_down));
			double up = Ease((t - fproll_gun_up_from) / max(0.01, fproll_gun_up_by - fproll_gun_up_from));
			gunDown = min(down, 1.0 - up);

			if (chainOut)
				gunDown = max(gunDown, min(1.0, was + 1.0 / DASH_EASE));
		}
		else
		{
			double want = aiming ? Ease((abs(aimPitch + basePitch) - fproll_aim_pitch) / max(1.0, fproll_aim_band)) : 0.0;
			double step = fproll_gun_rate / Slowdown(pawn);
			gunDown = clamp(want, gunDown - step, gunDown + step);
		}

		// The Buzzsaw's saw comes up in fproll_saw_raise tics and, let go, goes back to the roll's tuck at that pace.
		if (sawEver)
		{
			double step = 1.0 / max(1.0, fproll_saw_raise * Slowdown(pawn));
			gunDown = clamp(sawing ? 0.0 : gunDown, was - step, was + step);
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

	// `chaining`: a dash runs on into the next roll this tic, so the weapon layer stays at rest: handing it back would run
	// the ready loop's action at once, a shot if the trigger is held.
	private void End(String why, bool chaining = false)
	{
		rolling = false;

		if (pawn)
		{
			restUntil = level.maptime + int(fproll_rest * Slowdown(pawn) + 0.5);
			if (dashed && !chaining)
				AskDash("dash.ask.rollend", KindName(kind));
			if (!chaining)
				StopSaw("the roll ends");
			Stand();
			if (pawn.bNODAMAGE == ownNoDamage)
				pawn.bNODAMAGE = noDamage;
			if (!chaining)
				GunBack();

			PlayerInfo p = pawn.player;

			if (p)
			{
				if (!chaining)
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

	// Bullet Time X divides the player's Speed by its movement multiplier while it runs (BulletTime.zs:1098, :1178), so a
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

	// Every Service whose class name holds "FPRoll" hears each roll and strike: GetInt(what, its kind, a count or whether
	// it came out of a dash roll, a speed, the pawn). Arcade Doom's CSH_FPRollListener scores them; FPRoll_Guide and FPRoll_Service
	// answer 0.
	private void Notify(String what, String which, int count, double speed = 0)
	{
		let it = ServiceIterator.Find("FPRoll");
		Service sv;

		while ((sv = it.Next()))
			sv.GetInt(what, which, count, speed, pawn);
	}

	// A strike's word in the notices.
	clearscope static String NoticeName(int which)
	{
		switch (which)
		{
			case SK_KICK:
				return "kick";
			case SK_QUICK:
				return "melee";
			case SK_FIRE:
				return "fire";
			case SK_ALTFIRE:
				return "altfire";
			case SK_EQUIP:
				return "equipment";
			case SK_CANNON:
				return "cannon";
			case SK_CRUCIBLE:
				return "crucible";
		}
		return "none";
	}

	// The roll's state for FPRoll_Service: 1 rolling, 2 untouchable, 8 in Bullet Time X's slow motion, 16 upside down,
	// 32 a strike's window open, the kind << 8 (1 forward, 2 back, 3 left, 4 right, 5 a flip in the air), 4096 a
	// Buzzsaw, 8192 a dash-powered one. The Dash module answers for dashes (dash.state).
	clearscope int RollState()
	{
		int bits = 0;

		if (rolling)
		{
			bits |= 1;
			if (ownNoDamage && !noDamage)
				bits |= 2;
			if (slowed)
				bits |= 8;
			if (aiming ? aimFlipped : lastFlipped)
				bits |= 16;
			bits |= (ground ? kind + 1 : 5) << 8;
		}
		if (level.maptime <= strikeUntil)
			bits |= 32;
		if (sawing)
			bits |= 4096;
		if (sawing && sawPowered)
			bits |= 8192;
		return bits;
	}

	// Whether the roll's own extra damage (a strike's bonus, on a base the Dash module may have raised) is being dealt.
	clearscope bool ToppingUp()
	{
		return impacting;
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

// Answers other mods' questions about a player's roll, the pawn as objectArg: "fproll.state" the bits of FPRoll_Roll.RollState,
// "fproll.topup" 1 while the roll deals its own extra damage, so a listener can fold it into the hit it rides on.
class FPRoll_Service : Service
{
	override int GetInt(String request, string stringArg, int intArg, double doubleArg, Object objectArg, Name nameArg)
	{
		let pawn = PlayerPawn(objectArg);

		if (!pawn || !pawn.player || !(request == "fproll.state" || request == "fproll.topup"))
			return 0;

		let handler = FPRoll_Handler(EventHandler.Find("FPRoll_Handler"));
		int n = pawn.PlayerNumber();

		if (!handler || n < 0 || n >= MAXPLAYERS || !handler.rolls[n] || handler.rolls[n].pawn != pawn)
			return 0;

		if (request == "fproll.state")
			return handler.rolls[n].RollState();
		return handler.rolls[n].ToppingUp() ? 1 : 0;
	}
}
