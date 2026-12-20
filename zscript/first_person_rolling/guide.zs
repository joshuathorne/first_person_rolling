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

	// The roll reads the movement keys as PB aims its dash, so each direction is its key held with Roll.
	private ui String Page()
	{
		PlayerInfo p = players[consoleplayer];
		let on = CVar.GetCVar('fproll_enabled', p);
		let air = CVar.GetCVar('fproll_air', p);
		let about = CVar.GetCVar('fproll_turnaround', p);
		let shoot = CVar.GetCVar('fproll_bt_shoot', p);

		// Bullet Time X by its handler's class, looked up at run time through a variable (slide_dash guide.zs).
		Name btx = 'BulletTime';
		bool slowmo = (class<Object>)(btx) != null;
		let dodge = CVar.FindCVar('fproll_dodge');
		let tics = CVar.FindCVar('fproll_tics');
		let from = CVar.FindCVar('fproll_dodge_from');
		let to = CVar.FindCVar('fproll_dodge_to');

		double length = tics ? tics.GetInt() / double(TICRATE) : 0;
		double safe = from && to ? max(0.0, to.GetFloat() - from.GetFloat()) * length : 0;

		return "HEAD;FIRST PERSON ROLLING"
			.. (on && on.GetBool() ? "" : "|NOTE;Switched off. Options, First Person Rolling.")
			.. String.Format("|TEXT;Rolls the way you are moving, %.2f s a roll. Mid-roll you stand half as tall.", length)
			.. "|MOVE;Forward roll=[fproll]"
			.. "|MOVE;Back flip=[+back] + [fproll]"
			.. "|MOVE;Roll left=[+moveleft] + [fproll]"
			.. "|MOVE;Roll right=[+moveright] + [fproll]"
			.. (about && about.GetBool() ? "|TEXT;The back flip turns you around." : "")
			.. (air && air.GetBool() ? "|TEXT;In the air: a flip." : "")
			.. (dodge && dodge.GetBool() ? String.Format("|TEXT;No damage for %.2f s mid-roll.", safe) : "")
			.. (slowmo && shoot && shoot.GetBool() ? "|TEXT;Bullet Time X: shoot mid-roll where you look. Forward rolls keep the gun down." : "")
			.. "|LINK;Settings=FPRollMenu";
	}
}
