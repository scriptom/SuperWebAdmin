//////////////////////////////////////////////////////////////////////////
//
// Unreal Tournament Ban List Extender
// -----------------------------------
//
// Programmed by PurplePants@purplemetalflake.co.uk
//
// Copyright © PurplePants, 2002-2004
//
//////////////////////////////////////////////////////////////////////////

class OPBan extends Actor config (system);

var bool			bInitialised;
var string			sApplication;
var string			sVersion;
var OPBanConfig		opconf;
//var OPBanWeb		opwebapp;

var config bool		bUseSystemIni;
var config bool		bLockIniChoice;

event PreBeginPlay()
{
	// Only handle this event the first time
	if (bInitialised)
		return;
	bInitialised = TRUE;

	Log(sApplication $ ": OP's ban list extender " $ sVersion $ " loading...");

	// Load up configuration using the desired .ini
	if (bUseSystemIni)
		opconf = Spawn(class'SuperWebAdmin.OPBanConfigUT');
	else
		opconf = Spawn(class'SuperWebAdmin.OPBanConfigOP');
	// Add the app details to the configuration
	opconf.sApplication = sApplication;
	opconf.sVersion = sVersion;

	// Fix policy 0 which we can't do automagically...
	if (opconf.IPPolicies[0] == "")
	{
		opconf.IPPolicies[0] = "ACCEPT,*";
		opconf.SaveConfig();
	}
}

function PostBeginPlay()
{

	Super.PostBeginPLay();

	// Clean the UT ban list
	if (opconf.bCleanPolicy)
		opconf.CleanBans();

	if (opconf.CheckDay != Level.Day)
    {
		opconf.CheckDay = Level.Day;
		opconf.AdjustDynaPeriods(True, True);
	}
	else
		opconf.AdjustDynaPeriods(False, True);
}

defaultproperties
{
      bInitialised=False
      sApplication="OPBan"
      sVersion="V0.7"
      opconf=None
      bUseSystemIni=False
      bLockIniChoice=False
}
