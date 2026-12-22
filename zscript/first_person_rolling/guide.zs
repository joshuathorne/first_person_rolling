// First Person Rolling's SKILLS page for any device with a guide (pda_themes docs/skills.md), in the shape of the PDA's own
// (pda/pda_classes/screens/pdapages.txt): the rule, the moves as MOVE rows with the player's keys, the settings.
// Service is an engine class, so this file needs only the engine.
class FPRoll_Guide : Service
{
	override String GetStringUI(String request, String s, int i, double d, Object o, Name n)
	{
		if (request == "guide.for")
			return "skills";
		if (request == "guide.entries")
			return "FIRST PERSON ROLLING;first_person_rolling";
		if (request == "guide.page" && s == "first_person_rolling")
			return Page();
		return "";
	}

	// The roll reads the movement keys as PB aims its dash, so each direction is its key held with Roll. The first line
	// is the owner's. With the Dash module, its Dash Roll too (DashLines); Dash's other moves are its own page.
	private ui String Page()
	{
		// Bullet Time X by its handler's class and Project Brutality by its dash token, looked up at run time through a
		// variable: a class literal fails the load without them. PB's kick is +user4, its quick melee +user2, its
		// equipment +user1 (PB KEYCONF).
		Name btx = 'BulletTime';
		Name dashed = 'PlayerDashed';
		bool slowmo = (class<Object>)(btx) != null;
		bool pb = (class<Object>)(dashed) != null;

		let tics = CVar.FindCVar('fproll_tics');
		let from = CVar.FindCVar('fproll_dodge_from');
		let to = CVar.FindCVar('fproll_dodge_to');
		let ram = CVar.FindCVar('fproll_ram_damage');
		let bonus = CVar.FindCVar('fproll_strike_bonus');
		let haste = CVar.FindCVar('fproll_strike_haste');
		let saw = CVar.FindCVar('fproll_saw_damage');

		double length = tics ? tics.GetInt() / double(TICRATE) : 0;
		double safe = from && to ? max(0.0, to.GetFloat() - from.GetFloat()) * length : 0;
		bool strike = On('fproll_strike');

		return "HEAD;FIRST PERSON ROLLING|MEDIA;LEFT"
			.. "|NOTE;To understand a sick mind, you must become sick yourself."
			.. (On('fproll_enabled') ? "" : "|NOTE;Switched off. Options, First Person Rolling.")
			.. String.Format("|TEXT;Rolls the way you are moving, %.2f s a roll. Mid-roll you stand half as tall.", length)
			.. "|MOVE;Forward roll=[fproll]"
			.. "|MOVE;Back flip=[+back] + [fproll]"
			.. "|MOVE;Roll left=[+moveleft] + [fproll]"
			.. "|MOVE;Roll right=[+moveright] + [fproll]"
			.. (strike && pb ? "|MOVE;Kick out of a roll=[fproll] -> [+user4]" : "")
			.. (strike && pb ? "|MOVE;Quick melee out of a roll=[fproll] -> [+user2]" : "")
			.. (strike && pb ? "|MOVE;Grenade out of a roll=[fproll] -> [+user1]" : "")
			.. (strike ? "|MOVE;Attack out of a roll=[fproll] -> [+attack]" : "")
			.. (strike ? String.Format("|TEXT;Attack queueing: an attack pressed mid-roll waits. The roll finishes fast and the attack comes out as you rise, its windup %d%% faster.",
									   haste ? int(haste.GetFloat() * 100 + 0.5) : 0) : "")
			.. (strike && pb ? "|TEXT;Kicks, quick melee, grenades and GloryKills' Crucible, Flame Belch, Ice Bomb and Blood Punch all queue." : "")
			.. (strike && bonus ? String.Format("|TEXT;A kick or punch out of a roll deals %d%% more and throws.", int(bonus.GetFloat() * 100 + 0.5)) : "")
			.. (On('fproll_buzzsaw') ? "|MOVE;Buzzsaw=[+attack] + [fproll]" : "")
			.. (On('fproll_buzzsaw') && saw ? String.Format("|TEXT;Buzzsaw: hold Attack with the chainsaw through a roll. The saw spins with you, %d damage a tic to everything it sweeps, and throws sparks off the floor and walls. In a side roll it is held out to that side.", saw.GetInt()) : "")
			.. (On('fproll_turnaround') ? "|TEXT;The back flip turns you around." : "")
			.. (On('fproll_air') ? "|TEXT;In the air: a flip." : "")
			.. (On('fproll_ram') && ram ? String.Format("|TEXT;Tackle: rolling into a monster deals %d damage and knocks it back.", ram.GetInt()) : "")
			.. (On('fproll_dodge') ? String.Format("|TEXT;No damage for %.2f s mid-roll.", safe) : "")
			.. (slowmo ? "|TEXT;Bullet Time X: the roll slows with you." : "")
			.. (slowmo && On('fproll_bt_shoot') ? "|TEXT;Bullet Time X: every roll keeps the gun up. Side rolls keep it up all the way; head-over-heels rolls raise it while you look out, upside down included. Shots go where you look." : "")
			.. DashLines()
			.. "|LINK;Settings=FPRollMenu"
			.. "|VIDEO;clips/rolls.ivf";
	}

	// The Dash Roll, while the Dash module is loaded (its Dash_Service, by name through a variable) and its Dash Roll is on:
	// the move belongs to rolling, so this page names it.
	private ui String DashLines()
	{
		Name dash = 'Dash_Service';

		if ((class<Object>)(dash) == null || !On('dash_roll'))
			return "";

		let chain = CVar.FindCVar('fproll_chain_most');
		let saw = CVar.FindCVar('fproll_saw_dash');

		return "|MOVE;Dash roll=[fproll], [fproll]"
			.. (On('dash_strike') ? "|MOVE;Dash roll kick=[fproll], [fproll] -> [+user4]" : "")
			.. String.Format("|TEXT;Dash Roll: Roll again mid-roll spends a dash charge and runs straight into another roll, %d rolls a chain at most.", chain ? chain.GetInt() : 3)
			.. (On('dash_strike') ? "|TEXT;A kick or punch out of a Dash Roll hits as hard as a dropkick, plus the roll's bonus. A Dash Roll's tackle knocks monsters down as a kick does." : "")
			.. (On('fproll_buzzsaw') ? "|MOVE;Dash buzzsaw=[+attack] + [fproll], [fproll]" : "")
			.. (On('fproll_buzzsaw') && saw ? String.Format("|TEXT;Dash Buzzsaw: a dash mid-Buzzsaw powers the saw for the rest of the chain, %.0fx damage, longer reach, more sparks.", saw.GetFloat()) : "");
	}

	// A switch as this machine sees it: the console player's own for a user setting, the host's for a server one.
	private ui static bool On(Name option)
	{
		let cv = CVar.FindCVar(option);
		return cv && cv.GetBool();
	}
}
