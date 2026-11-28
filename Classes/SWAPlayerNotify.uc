/*
    SuperWebAdmin 0.97c
    Copyright (C) 2004-2006 Damian "Rush" Kaczmarek

    This program is free software; you can redistribute and/or modify
    it under the terms of the Open Unreal Mod License version 1.1.
*/

class SWAPlayerNotify expands Actor;

var SWAConfig Config;
var SuperServerAdmin SWA;
var int CurrentID;
var int Watchers;

function Tick(float DeltaTime)
{
	local Pawn Other;
	local OPBanWatcher opbw;

	if(Level.Game.CurrentID > CurrentID) // At least one new player has joined - sometimes this happens faster than tick
	{
		log("SuperWebAdmin(DEBUG): Detected new player join..");

		for( Other=Level.PawnList; Other!=None; Other=Other.NextPawn )
			if(Other.PlayerReplicationInfo.PlayerID == CurrentID)
				break;
		CurrentID++;

		// Make sure it is a player.
		if(Other == none || !Other.bIsPlayer || !Other.IsA('PlayerPawn'))
			return;
		if(Config.bOPBanEnabled)
			if (SWA.opconf.bKickPLayers)	// Don't bother if we're not going to kick
			{
				opbw = Level.Spawn(class'OPBanWatcher');	// Create a watcher
				opbw.opconf = SWA.opconf;							// Point to our config
				opbw.Target = PlayerPawn(Other);				// Let it know who to watch
				opbw.ID = Watchers++;							// Give it an ID
				opbw.Init();									// Start it running
			}
		if(!Config.bForceUTDCModeOff)
			if(!Other.PlayerReplicationInfo.bIsSpectator || Other.PlayerReplicationInfo.bWaitingPlayer)
				SWA.InitNewPlayer(Other);
	}

}

defaultproperties
{
      Config=None
      SWA=None
      CurrentID=0
      Watchers=0
      bAlwaysTick=True
}
