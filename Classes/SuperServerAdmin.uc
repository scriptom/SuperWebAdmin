/*
    SuperWebAdmin 0.97c
    Copyright (C) 2004-2006 Damian "Rush" Kaczmarek

    This program is free software; you can redistribute and/or modify
    it under the terms of the Open Unreal Mod License version 1.1.
*/

class SuperServerAdmin expands Actor;

struct PlayerInfo
{
	var Pawn	Player;
	var PlayerReplicationInfo PRI;
	var int 	PlayerID;
	var string LastShot;
	var string LastShotDate;
	var int ShotState; // Used during lookup
	var bool bUTDCIOS; // UTDC Incompatible OS
};
var PlayerInfo PI[32];

var SuperServerAdminSpectator Spectator;
var UTServerAdminSpectator Spectator2;

var string Path;

var int ListenPort;
var bool bListen;

var SWAServer WebServer;

//config actors
var OPBanConfig opconf;
var SWAConfig Config;

var LevelInfo Level;

// Main opban actor...
var OPBan opmain;

var ListItem GameTypeList;

var ListItem IncludeMaps;
var ListItem ExcludeMaps;

var ListItem IncludeMutators;
var ListItem ExcludeMutators;
var ListItem OtherMutators;
var string URLMutators;

var string MenuPage;
var string RootPage;

var string WelcomePage;
var string BlankPage;

var string CurrentPage;
var string CurrentMenuPage;
var string CurrentIndexPage;
var string CurrentPlayersPage;
var string CurrentGamePage;
var string CurrentConsolePage;
var string CurrentConsoleLogPage;
var string CurrentConsoleSendPage;
var string DefaultSendText;
var string CurrentMutatorsPage;
var string CurrentRestartPage;
var string CurrentRulesPage;
var string CurrentQuickSetPage;
var string CurrentMvrControlPage;

var string DefaultsPage;
var string DefaultsMenuPage;
var string DefaultsMapsPage;
var string DefaultsRulesPage;
var string DefaultsSettingsPage;
var string DefaultsBotsPage;
var string DefaultsIPPolicyPage;
var string DefaultsRestartPage;

var string DefaultsChangePasswordPage;

var string SuperAdminPage;
var string SuperAdminMenuPage;
var string SuperAdminServerPage;
var string SuperAdminWebAdminPage;
var string SuperAdminWebAdminPage2;
var string SuperAdminWebAdminPage3;
var string SuperAdminRestartPage;
var string SuperAdminQuickSetConfigPage;
var string SuperAdminMvrConfigPage;
var string SuperAdminASCConfigPage;
var string OPBanList;
var string DynaList;
var string OPBanOptions;
var string EditOPList;
var string EditUTList;
var string EditDynaList;

var string MessageUHTM;

var string DefaultClass;
var string HighlightedClass;

//var string WhoIsNick;

var bool ActorsChecked;
var bool UTGLEnabled;
var bool UTDCEnabled;
var bool EMEnabled;
var bool OPBanEnabled;
var bool MVR2Enabled;
var bool bBTScores;
var Actor ASCActor;
var Actor IpToCountry;
var bool bIpToCountry;

var bool bTournament;

//var string ServerURL;
// Store to hold which ban range page is showing
var int		BanPage;
var int		DynaPage;

function Cleanup()
{
	if(Spectator!=None)
	{
		Spectator.Destroy();
		Spectator=None;
	}
	if(Spectator2!=None)
	{
		Spectator.Destroy();
		Spectator2=None;
	}
	ASCActor=None;
	IpToCountry=None;
	WebServer=None;
	if(opmain!=None)
	{
		opmain.Destroy();
		opmain=None;
	}
	Level=None;
} //this function is triggered when the server class is destroyed

function string GetPortStr()
{
	local int i,count;
	local string PortStr;
	if(!bListen)
		return "None    ";
	PortStr=string(ListenPort);
	count=len(PortStr);
	for(i=0;i<(8-count);i++)
		PortStr=PortStr$" ";
	return PortStr;
}

event Init()
{
	local OPBan opb;
	local int i, temp;

	if(Config == None)
	{
		log("SuperWebAdmin: I have to be spawned by SuperWebAdmin.SWAServer !!! Check the installation notes !!!");
	}

	log("+=============================+");
	log("| SUPER WEBADMIN "$class'SWAVersion'.default.Version);
	log("| Build: "$class'SWAVersion'.default.Build);
	log("| Author: Rush(rush@u.one.pl) |");
	log("| Credits: telfakiu a.k.a. D4RR3N");
	log("|    Running at port: "$GetPortStr()$"|");
	log("+-----------------------------+");
	if(!bListen)
		log("SWA: Could not bind the port for listening, you may lack privileges or just the value is incorrect.");
	//used for md5 passwords
	if(Config.Salt == "" || len(Config.Salt) < 10)
	{
		Config.Salt = Config.randomHash();
		Config.SaveConfig();
	}
	for(i=0;i<50;i++)
	{
		if(Config.Userlist[i]!= "")
		{
			temp=len(Config.SelElem(Config.Userlist[i], 2));
			if(temp < 22) //short way to check if the password is MD5
			{
				log("SWA: Converting password for user "$Config.SelElem(Config.Userlist[i], 1)$" to MD5");
				Config.ChangePassword(Config.SelElem(Config.Userlist[i], 1), Config.SelElem(Config.Userlist[i], 2), true);
			}
			else if(temp==0)
			{
				log("SWA: Warning, account "$Config.SelElem(Config.Userlist[i], 1)$" is not protected by password!");
			}
		}
	}

	Spectator = Level.Spawn(class'SuperServerAdminSpectator');
	Spectator2 = Level.Spawn(class'UTServerAdminSpectator');

	Spectator.SWA=self;
	Spectator.bAdmin=True;
	Spectator.PlayerReplicationInfo.bAdmin=True;

	OPBanEnabled=Config.bOPBanEnabled;

	foreach Level.AllActors(class'OPBan', opb)
	{
		if (String(opb.Class) == "OPBan.OPBan")
		{
			log("SWA: External OPBan is already spawned ! You have to disable it.");
			OPBanEnabled=False;
		}
	}

	// Find our root class so we can then find the config class...
	if(OPBanEnabled)
	{
		log("SWA: Spawning OPBan ...");
		Level.Spawn(class'OPBan');
		foreach Level.AllActors(class'OPBan', opb)
		{
			if (String(opb.Class) == "SuperWebAdmin.OPBan")
			{
				opconf = opb.opconf;
				opmain = opb;
			}
		}
	}
	if(Left(string(Level), 3)=="BT-" || Left(string(Level), 7)=="CTF-BT-")
	{
		bBTScores=True;
	}

	LoadGameTypes();
	LoadMutators();

	if(DeathMatchPlus(Level.Game).bTournament==True)
		bTournament=True;
	CheckApps();
}


function LoadGameTypes()
{
	local class<GameInfo>	TempClass;
	local String 			NextGame;
	local ListItem	TempItem;
	local int				i, Pos;

	// reinitialize list if needed
	GameTypeList = None;

	// Compile a list of all gametypes.
	TempClass = class'TournamentGameInfo';
	NextGame = Level.GetNextInt("TournamentGameInfo", 0);
	while (NextGame != "")
	{
		Pos = InStr(NextGame, ".");
		TempClass = class<GameInfo>(DynamicLoadObject(NextGame, class'Class'));

		TempItem = new(None) class'ListItem';
		TempItem.Tag = TempClass.Default.GameName;

        //EUT Gametype.  if so change the tag.
        if( InStr(string(TempClass),"SmartCTFGame") != -1)
           TempItem.Tag = "SmartCTF Game";
        if( InStr(string(TempClass),"EUTTeamGamePlus") != -1)
           TempItem.Tag = "EUT TeamGame Plus";
        if( instr(string(TempClass),"EUTDeathMatchPlus") != -1)
           TempItem.Tag = "EUT DeathMatch Plus";
        //End Fix

		TempItem.Data = NextGame;

		if (GameTypeList == None)
			GameTypeList = TempItem;
		else
			GameTypeList.AddElement(TempItem);

		NextGame = Level.GetNextInt("TournamentGameInfo", ++i);
	}
}

function LoadMutators()
{
	local int NumMutatorClasses;
	local string NextMutator, NextDesc;
	local listitem TempItem;
	local listitem TempItem2;
	local Mutator M;
	local int i;
	local int j;
	local int k;
	local string URL;
	local int MPos;
	local class<Mutator> Test;

	ExcludeMutators = None;

	Level.GetNextIntDesc("Engine.Mutator", 0, NextMutator, NextDesc);
	// The stock UTServerAdmin code capped this at 50, silently dropping any mutators
	// past the 50th entry across all .int files (e.g. Botpack.NoRedeemer on servers with many mods).
	// The loop already ends when GetNextIntDesc returns an empty entry; this is only a runaway guard.
	while( (NextMutator != "") && (NumMutatorClasses < 2000) )
	{
		TempItem = new(None) class'ListItem';

		k = InStr(NextDesc, ",");
		if (k == -1)
			TempItem.Tag = NextDesc;
		else
			TempItem.Tag = Left(NextDesc, k);

		TempItem.Data = NextMutator;

		if (ExcludeMutators == None)
			ExcludeMutators = TempItem;
		else
			ExcludeMutators.AddSortedElement(ExcludeMutators, TempItem);
		NumMutatorClasses++;
		Level.GetNextIntDesc("Engine.Mutator", NumMutatorClasses, NextMutator, NextDesc);
	}

	IncludeMutators = None;

	for (M = Level.Game.BaseMutator.NextMutator; M != None; M = M.NextMutator)
	{
		TempItem = ExcludeMutators.DeleteElement(ExcludeMutators, String(M.Class));

		if (TempItem != None)
		{
			if (IncludeMutators == None)
				IncludeMutators = TempItem;
			else
				IncludeMutators.AddElement(TempItem);
		}
//		else
//			log("SWA: Unknown Mutator in use: "@String(M.Class));
	}

	//Get mutators from the startup URL
	URL=Level.GetLocalURL();
	MPos=InStr(URL, "?mutator=");
	if(MPos == -1)
		return;
	URLMutators=Right(URL, len(URL)-MPos-9);
	MPos=InStr(URLMutators, "?");
	URLMutators=Left(URLMutators, MPos);
	//add them to the special list
	for (i=1;i<=ElementsNum(URLMutators);i++)
	{
		TempItem = new(None) class'ListItem';
		TempItem.Data=SelElem(URLMutators, i);
		if(InStr(TempItem.Data, ".") == -1)
			continue;
		Test=class<Mutator>(DynamicLoadObject(TempItem.Data,class'Class'));
		if(Test == None)
			continue;
		if (OtherMutators == None)
			OtherMutators = TempItem;
		else
			OtherMutators.AddSortedElement(OtherMutators, TempItem);
	}
	if(OtherMutators!=None)
	{
		//leave only mutators not described in the int files
		for (TempItem = IncludeMutators; TempItem != None; TempItem = TempItem.Next)
		{
			OtherMutators.DeleteElement(OtherMutators, TempItem.Data);
		}
		URLMutators="";

		for (TempItem = OtherMutators; TempItem != None; TempItem = TempItem.Next)
		{
		 	if(URLMutators == "")
	 			URLMutators = TempItem.Data;
	 		else
		 		URLMutators = URLMutators$","$TempItem.Data;
		}
	}
	else
		URLMutators="";
}

function UpdateURLMutators(string Str)
{
	local class<Mutator> Test;
	local int i;
	local listitem TempItem, TempItem2;
	local bool bAdded;


	OtherMutators=None;
    for (i=1;i<=ElementsNum(Str);i++)
	{
		TempItem = new(None) class'ListItem';
		TempItem.Data=SelElem(Str, i);
		if(InStr(TempItem.Data, ".") == -1)
			continue;
		Test=class<Mutator>(DynamicLoadObject(TempItem.Data,class'Class'));
		if(Test == None)
			continue;
		if (OtherMutators == None)
			OtherMutators = TempItem;
		else
		{
			OtherMutators.DeleteElement(OtherMutators, TempItem.Data);
			TempItem2=ExcludeMutators.DeleteElement(ExcludeMutators, TempItem.Data);
			if(TempItem2 != None)
				IncludeMutators.AddSortedElement(IncludeMutators, TempItem2);
			else
			{
				bAdded = True;
				OtherMutators.AddSortedElement(OtherMutators, TempItem);
			}
		}
	}
	URLMutators="";
	if(!bAdded)
		return;

	//leave only mutators not described in the int files
	for (TempItem = IncludeMutators; TempItem != None; TempItem = TempItem.Next)
	{
		OtherMutators.DeleteElement(OtherMutators, TempItem.Data);
	}
	for (TempItem = OtherMutators; TempItem != None; TempItem = TempItem.Next)
	{
	 	if(URLMutators == "")
	 		URLMutators = TempItem.Data;
	 	else
	 		URLMutators = URLMutators$","$TempItem.Data;
	}
}

function String UsedMutators()
{
	local ListItem TempItem;
	local String OutStr;

	if(IncludeMutators == None)
		return "";

	OutStr = IncludeMutators.Data;
	for (TempItem = IncludeMutators.Next; TempItem != None; TempItem = TempItem.Next)
	{
		OutStr = OutStr$","$TempItem.Data;
	}
	if(URLMutators != "")
		OutStr = OutStr$","$URLMutators;

	return OutStr;
}

function String GenerateMutatorListSelect(ListItem MutatorList)
{
	local ListItem TempItem;
	local String ResponseStr, SelectedStr;

	if (MutatorList == None)
		return "<option value=\"\">*** None ***</option>";

	for (TempItem = MutatorList; TempItem != None; TempItem = TempItem.Next) {
		SelectedStr = "";
		if (TempItem.bJustMoved) {
			SelectedStr = " selected";
			TempItem.bJustMoved=false;
		}
		ResponseStr = ResponseStr$"<option value=\""$TempItem.Data$"\""$SelectedStr$">"$TempItem.Tag$"</option>";
	}
	return ResponseStr;
}

function String PadLeft(String InStr, int Width, String PadStr)
{
	local String OutStr;

	if (Len(PadStr) == 0)
		PadStr = " ";

	for (OutStr=InStr; Len(OutStr) < Width; OutStr=PadStr$OutStr);

	return Right(OutStr, Width); // in case PadStr is more than one character
}

function ApplyMapList(out ListItem ExcludeMaps, out ListItem IncludeMaps, String GameType, String MapListType)
{
	local class<MapList> MapListClass;
	local ListItem TempItem;
	local int IncludeCount, i;

	MapListClass = Class<MapList>(DynamicLoadObject(MapListType, class'Class'));

	IncludeMaps = None;
	ReloadExcludeMaps(ExcludeMaps, GameType);

	IncludeCount = ArrayCount(MapListClass.Default.Maps);
	for(i=0;i<IncludeCount;i++)
	{
		if(MapListClass.Default.Maps[i] == "")
			break;
		if (ExcludeMaps != None)
		{
			TempItem = ExcludeMaps.DeleteElement(ExcludeMaps, MapListClass.Default.Maps[i]);

			if(TempItem != None)
			{
				if (IncludeMaps == None)
					IncludeMaps = TempItem;
				else
					IncludeMaps.AddElement(TempItem);
			}
			else
				Log("SWA: Unknown map in Map List: "$MapListClass.Default.Maps[i]);
		}
		else
			Log("SWA: Empty exclude list, i="$i);
	}
}

function ReloadExcludeMaps(out ListItem ExcludeMaps, String GameType)
{
	local class<GameInfo>	GameClass;
	local string FirstMap, NextMap, TestMap, MapName;
	local ListItem TempItem;

	GameClass = class<GameInfo>(DynamicLoadObject(GameType, class'Class'));

	ExcludeMaps = None;
	if(GameClass.Default.MapPrefix == "")
		return;
	FirstMap = Level.GetMapName(GameClass.Default.MapPrefix, "", 0);
	NextMap = FirstMap;
	while (!(FirstMap ~= TestMap) && FirstMap != "")
	{
		// Add the map.
		TempItem = new(None) class'ListItem';
		TempItem.Data = NextMap;

		if(Right(NextMap, 4) ~= ".unr")
			TempItem.Tag = Left(NextMap, Len(NextMap) - 4);
		else
			TempItem.Tag = NextMap;

		if (ExcludeMaps == None)
			ExcludeMaps = TempItem;
		else
			ExcludeMaps.AddSortedElement(ExcludeMaps, TempItem);

		NextMap = Level.GetMapName(GameClass.Default.MapPrefix, NextMap, 1);
		TestMap = NextMap;
	}
}

function ReloadIncludeMaps(out ListItem ExcludeMaps, out ListItem IncludeMaps, String GameType)
{
	local class<GameInfo> GameClass;
	local ListItem TempItem;
	local int i;

	GameClass = class<GameInfo>(DynamicLoadObject(GameType, class'Class'));
	if(GameClass.Default.MapListType == None)
		return;
	if (GameClass != None)
	{
		for (i=0; i<ArrayCount(GameClass.Default.MapListType.Default.Maps) && GameClass.Default.MapListType.Default.Maps[i] != ""; i++)
		{
			// Add the map.
			TempItem = ExcludeMaps.DeleteElement(ExcludeMaps, GameClass.Default.MapListType.Default.Maps[i]);
			if (TempItem == None)
			{
				TempItem = new(None) class'ListItem';
				TempItem.Data = GameClass.Default.MapListType.Default.Maps[i];

				if(Right(TempItem.Data, 4) ~= ".unr")
					TempItem.Tag = Left(TempItem.Data, Len(TempItem.Data) - 4);
				else
					TempItem.Tag = TempItem.Data;
			}
			else
			{
				if (IncludeMaps == None)
					IncludeMaps = TempItem;
				else
					IncludeMaps.AddElement(TempItem);
			}
		}
	}
}

function UpdateDefaultMaps(String GameType, ListItem TempItem)
{
	local class<GameInfo> GameClass;
	local int i;

	GameClass = class<GameInfo>(DynamicLoadObject(GameType, class'Class'));

	for (i=0; i<ArrayCount(GameClass.Default.MapListType.Default.Maps); i++)
	{
		if (TempItem != None)
		{
			GameClass.Default.MapListType.Default.Maps[i] = TempItem.Data;
			TempItem = TempItem.Next;
		}
		else
			GameClass.Default.MapListType.Default.Maps[i] = "";
	}

	GameClass.Static.StaticSaveConfig();
}

function String GenerateGameTypeOptions(String CurrentGameType)
{
	local ListItem TempItem;
	local String SelectedStr, OptionStr;

	for (TempItem = GameTypeList; TempItem != None; TempItem = TempItem.Next)
	{
		if (CurrentGameType ~= TempItem.Data)
			SelectedStr = " selected";
		else
			SelectedStr = "";

		OptionStr = OptionStr$"<option value=\""$TempItem.Data$"\""$SelectedStr$">"$TempItem.Tag$"</option>";
	}
	return OptionStr;
}

function String GenerateQuickSetOptions()
{
	local String OptionStr;
	local int i;

	for (i=0;i<20;i++)
	{
	if(Config.SelElem(Config.QuickSetConf[i], 1)=="")
		continue;
	OptionStr = OptionStr$"<option value=\""$i$"\">"$Config.SelElem(Config.QuickSetConf[i], 1)$"</option>";

	}
	return OptionStr;
}

function String GenerateMapListOptions(String GameType, String MapListType)
{
	local class<GameInfo> GameClass;
	local String DefaultBaseClass, NextDefault, NextDesc, SelectedStr, OptionStr;
	local int NumDefaultClasses;

	GameClass = class<GameInfo>(DynamicLoadObject(GameType, class'Class'));
	if(GameClass == None)
		return "";

	DefaultBaseClass = String(GameClass.Default.MapListType);

	if(DefaultBaseClass == "")
		return "";

	NextDefault = "Custom";
	NextDesc = "Custom";

	if(DynamicLoadObject(DefaultBaseClass, class'Class') == None)
		return "";
	while( (NextDefault != "") && (NumDefaultClasses < 50) )
	{
		if (MapListType ~= NextDefault)
			SelectedStr = " selected";
		else
			SelectedStr = "";

		OptionStr = OptionStr$"<option value=\""$NextDefault$"\""$SelectedStr$">"$NextDesc$"</option>";

		Level.GetNextIntDesc(DefaultBaseClass, NumDefaultClasses++, NextDefault, NextDesc);
	}
	return OptionStr;
}

function String GenerateMapListSelect(ListItem MapList, optional string SelectedItem)
{
	local ListItem TempItem;
	local String ResponseStr, SelectedStr;

	if (MapList == None)
		return "<option value=\"\">*** None ***</option>";

	for (TempItem = MapList; TempItem != None; TempItem = TempItem.Next) {
		SelectedStr = "";
		if (TempItem.Data ~= SelectedItem || TempItem.bJustMoved)
			SelectedStr = " selected";
		ResponseStr = ResponseStr$"<option value=\""$TempItem.Data$"\""$SelectedStr$">"$TempItem.Tag$"</option>";
	}

	return ResponseStr;
}


function DisplayAccessError(SWARequest Request, SWAResponse Response)
{
  Response.Subst("Title", "<b>Error: </b>");
  Response.Subst("Message", "You do not have sufficient privileges to access this page.");
  IncludeUHTM(Response,MessageUHTM);
}

function DisplayTournamentError(SWARequest Request, SWAResponse Response)
{
  Response.Subst("Title", "<b>Error: </b>");
  Response.Subst("Message", "The server is set to a <b>Tournament</b> mode. You are not allowed to log right now. Wait until the server is public.");
  IncludeUHTM(Response,MessageUHTM);
}

function DisplayOPBanError(SWARequest Request, SWAResponse Response)
{
  Response.Subst("Title", "<b>Error: </b>");
  Response.Subst("Message", "OPBan is not loaded.");
  IncludeUHTM(Response,MessageUHTM);
}

function bool AuthenticateAutomaton(SWARequest Request, SWAResponse Response)
{

	if (opmain==None)
		return False;
	if ((opconf.sAutoName ~= "" || (Caps(Request.UserName) != Caps(opconf.sAutoName)))
		|| (opconf.sAutoPass ~= "" || (Caps(Request.Password) != Caps(opconf.sAutoPass))))
		{
		return False;
		}
	return True;
}

// Player Managment functions

function InitNewPlayer(Pawn P)
{
	local int i;
	i=FindFreePISlot();
	PI[i].Player=P;
	if(P != None)
	{
		PI[i].Player=P;
		Pi[i].PRI=P.PlayerReplicationInfo;
		if(P.PlayerReplicationInfo != None)
			PI[i].PlayerID=P.PlayerReplicationInfo.PlayerID;
		else
			log("SuperWebAdmin: Critical error(1) in player initialization code, please report this.");
	}
	else
		log("SuperWebAdmin: Critical error(2) in player initialization code, please report this.");
	PI[i].LastShot="";
	PI[i].LastShotDate="";
	PI[i].ShotState=0;
	PI[i].bUTDCIOS=False;

	log("SuperWebAdmin(DEBUG): Player "$P.PlayerReplicationInfo.PlayerName$" initialized.");
}

function int FindFreePISlot()
{
	local int i;

	for(i=0;i<32;i++)
	{
		if(PlayerPawn(PI[i].Player) == none)
			return i;
		else if(PlayerPawn(PI[i].Player).Player == none)
				return i;
	}
}

function int FindPlayer(Pawn P)
{
	local int i, ID;
	ID=P.PlayerReplicationInfo.PlayerID;
	for(i=0;i<32;i++)
		if(PI[i].PlayerID == ID && PlayerPawn(PI[i].Player).Player != None)
			return i;
	return -1;
}

function int FindPlayerByID(int ID)
{
	local int i;
	for(i=0;i<32;i++)
		if(PI[i].PlayerID == ID && PlayerPawn(PI[i].Player).Player != None)
			return i;
	return -1;
}

function int FindPlayerByName(string PlayerName)
{
	local int i;
	for(i=0;i<32;i++)
		if(PI[i].PRI != None)
			if(PI[i].PRI.PlayerName == PlayerName)
				return i;
	return -1;
}

function SetUncompatibleOS(string PlayerName)
{
	local int id;
	id=FindPlayerByName(PlayerName);
	log("SuperWebAdmin(DEBUG): Marking player "$PlayerName$" as using other OS.");
	if(id != -1)
	{
		PI[id].bUTDCIOS=True;
		log("SuperWebAdmin(DEBUG): Successed at marking "$PlayerName$".");
	}
	else
		log("SuperWebAdmin(DEBUG): Failed to mark "$PlayerName$".");
}

function SetLastShot(string PlayerName, string LastShot)
{
	local int i;
	local string Month, Day, Hour, Minute, Second;
	Month=string(Level.Month);
	if(len(Month)==1)
		Month="0"$Month;
	Day=string(Level.Day);
	if(len(Day)==1)
		Day="0"$Day;
	Hour=string(Level.Hour);
	if(len(Hour)==1)
		Hour="0"$Hour;
	Minute=string(Level.Minute);
	if(len(Minute)==1)
		Minute="0"$Minute;
	Second=string(Level.Second);
	if(len(Second)==1)
		Second="0"$Second;
	i=FindPlayerByName(PlayerName);
	PI[i].LastShot=LastShot;
	PI[i].LastShotDate=Level.Year$"-"$Month$"-"$Day$"_"$Hour$":"$Minute$":"$Second;
}

function SetShotState(string PlayerName, int ShotState)
{
	PI[FindPlayerByName(PlayerName)].ShotState=ShotState;
}

function IncludeUHTM(SWAResponse Response, string file, optional bool bNoHeader)
{
	if(!bNoHeader)
	{
		Response.SendText("<!DOCTYPE html PUBLIC \"-//W3C//DTD HTML 4.01 Transitional//EN\""$Chr(13)$
           "\"http://www.w3.org/TR/html4/loose.dtd\">"$Chr(13)$
		Chr(13)$
		"<html>"$Chr(13)$
		"<head>"$Chr(13)$
		"<meta http-equiv=\"Content-Type\" content=\"text/html;charset=iso-8859-1\">"$Chr(13));
		Response.SendText("<link rel=\"shortcut icon\" href=\"favicon.ico\" />"$Chr(13));
		Response.SendText("<style type=\"text/css\">"$Chr(13));
		Response.IncludeBinaryFile("style.css");
		Response.SendText("</style>"$Chr(13));
	}
	Response.IncludeUHTM(file);
}

//*****************************************************************************
event Query(SWARequest Request, SWAResponse Response)
{
	local int i;
	local string sURI, temp;

/*	if(Request.GetVariable("scr", "") != "")
	{
		log("REQUEST"@Request.GetVariable("scr"));
		Response.SendStandardHeaders("image/jpeg");
		Response.IncludePath=Config.UTDCLogDir;
		Response.DecodeScreenshot("[UTDC][NBSP]TestServer - do not join.[es]Rush.2005.11.11.13.31.42.enc");
		log(Level.Game.GameReplicationInfo.ServerName$".[es]Rush]."$string(Level.Year)$"."$string(Level.Month)$"."$string(Level.Day)$"."$string(Level.Hour)$"."$string(Level.Minute)$"."$string(Level.Second));
//		Response.DecodeScreenshot(Request.GetVariable("scr"));
		return;
	}*/
	if (Config.CheckUser(Request.Username, Request.Password))
	{
	// Match query function.  checks URI and calls appropriate input/output function
	if(Config.Privileges(Request.Username)<3 && bTournament)
	{
		DisplayTournamentError(Request, Response);
		return;
	}

	sURI=Mid(Request.URI, 1);

	switch (sURI) {
	case "style.css":
		Response.SendStandardHeaders("text/css");
		Response.IncludeBinaryFile("style.css"); break;
	case "favicon.ico":
		Response.SendStandardHeaders("image/x-icon");
		Response.IncludeBinaryFile("favicon.ico"); break;
	case "utdcshot.uhtm":
		if(UTDCEnabled)
			QueryUTDCShots(Request, Response);
		else
			DisplayAccessError(Request, Response);
		break;
	case "":
	case RootPage:
		QueryRoot(Request, Response); break;
	case MenuPage:
		QueryMenu(Request, Response); break;
	case WelcomePage:
		QueryWelcomePage(Request, Response); break;
	case BlankPage:
		QueryBlankPage(Request, Response); break;
	case CurrentPage:
  		QueryCurrent(Request, Response); break;
  	case CurrentMenuPage:
		QueryCurrentMenu(Request, Response); break;
	case CurrentPlayersPage:
		if (Config.Privileges(Request.Username)>2 || (Config.Privileges(Request.Username)<3 && !bTournament) && Config.Privileges(Request.Username)!=0)
			QueryCurrentPlayers(Request, Response);
		else
			DisplayAccessError(Request, Response);
		break;
	case CurrentGamePage:
		if (Config.Privileges(Request.Username)>2 || (Config.Privileges(Request.Username)<3 && !bTournament) && Config.Privileges(Request.Username)!=0)
			QueryCurrentGame(Request, Response);
		else
			DisplayAccessError(Request, Response);
		break;
	case CurrentConsolePage:
		if (Config.Privileges(Request.Username)>2 || (Config.Privileges(Request.Username)<3 && !bTournament) && Config.Privileges(Request.Username)!=0)
			QueryCurrentConsole(Request, Response);
		else
			DisplayAccessError(Request, Response);
		break;
	case CurrentConsoleLogPage:
		if (Config.Privileges(Request.Username)>2 || (Config.Privileges(Request.Username)<3 && !bTournament) && Config.Privileges(Request.Username)!=0)
			QueryCurrentConsoleLog(Request, Response);
		else
			DisplayAccessError(Request, Response);
		break;
	case CurrentConsoleSendPage:
		if (Config.Privileges(Request.Username)>2 || (Config.Privileges(Request.Username)<3 && !bTournament) && Config.Privileges(Request.Username)!=0)
			QueryCurrentConsoleSend(Request, Response);
		else
			DisplayAccessError(Request, Response);
		break;
	case CurrentMutatorsPage:
		if (Config.Privileges(Request.Username)>2 || (Config.Privileges(Request.Username)==2 && !bTournament) && Config.Privileges(Request.Username)!=0)
			QueryCurrentMutators(Request, Response);
		else
			DisplayAccessError(Request, Response);
		break;
	case CurrentRestartPage:
		if (Config.Privileges(Request.Username)>2 || (Config.Privileges(Request.Username)<3 && !bTournament) && Config.Privileges(Request.Username)!=0)
			QueryRestartPage(Request, Response);
		else
			DisplayAccessError(Request, Response);
		break;
	case CurrentRulesPage:
		if (Config.Privileges(Request.Username)>2 || (Config.Privileges(Request.Username)==2 && !bTournament) && Config.Privileges(Request.Username)!=0)
			QueryCurrentRules(Request, Response);
		else
			DisplayAccessError(Request, Response);
		break;
	case CurrentMvrControlPage:
		if (Config.Privileges(Request.Username)>2 && MVR2Enabled)
			QueryCurrentMvrControl(Request, Response);
		else
			DisplayAccessError(Request, Response);
		break;
	case DefaultsRestartPage:
		if (Config.Privileges(Request.Username)>3)
			QueryRestartPage(Request, Response);
		else
			DisplayAccessError(Request, Response);
		break;
	case CurrentQuickSetPage:
		if (Config.Privileges(Request.Username)>2)
			QueryCurrentQuickSet(Request, Response);
		else
			DisplayAccessError(Request, Response);
		break;
	case DefaultsPage:
		QueryDefaults(Request, Response); break;
	case DefaultsMenuPage:
		QueryDefaultsMenu(Request, Response); break;
	case DefaultsMapsPage:
		if (Config.Privileges(Request.Username)>3)
			QueryDefaultsMaps(Request, Response);
		else
			DisplayAccessError(Request, Response);
		break;
	case DefaultsRulesPage:
		if (Config.Privileges(Request.Username)>3)
			QueryDefaultsRules(Request, Response);
		else
			DisplayAccessError(Request, Response);
		break;
	case DefaultsSettingsPage:
		if (Config.Privileges(Request.Username)>3)
			QueryDefaultsSettings(Request, Response);
		else
			DisplayAccessError(Request, Response);
		break;
	case DefaultsBotsPage:
		if (Config.Privileges(Request.Username)>3)
			QueryDefaultsBots(Request, Response);
		else
			DisplayAccessError(Request, Response);
		break;
	case DefaultsIPPolicyPage:
		if (Config.Privileges(Request.Username)>2 || (Config.Privileges(Request.Username)<3 && !bTournament) && Config.Privileges(Request.Username)!=0)
			QueryDefaultsIPPolicy(Request, Response);
		else
			DisplayAccessError(Request, Response);
		break;
	case DefaultsChangePasswordPage:
		if (Config.Privileges(Request.Username)>0)
	        	QueryDefaultsChangePassword(Request, Response);
		else
			DisplayAccessError(Request, Response);
		break;
	case SuperAdminPage:
		if (Config.Privileges(Request.Username)==5)
	 		QuerySuperAdmin(Request, Response);
		else
			DisplayAccessError(Request, Response);
		break;
	case SuperAdminMenuPage:
		if (Config.Privileges(Request.Username)==5)
			QuerySuperAdminMenu(Request, Response);
		else
			DisplayAccessError(Request, Response);
		break;
	case SuperAdminServerPage:
		if (Config.Privileges(Request.Username)==5)
			QuerySuperAdminServer(Request, Response);
		else
			DisplayAccessError(Request, Response);
		break;
	case SuperAdminWebAdminPage:
		if (Config.Privileges(Request.Username)==5)
	 		QuerySuperAdminWebAdmin(Request, Response);
		else
			DisplayAccessError(Request, Response);
		break;
	case SuperAdminRestartPage:
		if (Config.Privileges(Request.Username)==5)
			QueryRestartPage(Request, Response);
		else
			DisplayAccessError(Request, Response);
		break;
	case SuperAdminQuickSetConfigPage:
		if (Config.Privileges(Request.Username)==5)
			QuerySuperAdminQuickSetConfig(Request, Response);
		else
			DisplayAccessError(Request, Response);
		break;
	case SuperAdminMvrConfigPage:
		if (Config.Privileges(Request.Username)==5 && MVR2Enabled)
			QuerySuperAdminMvrConfig(Request, Response);
		else
			DisplayAccessError(Request, Response);
		break;
	case SuperAdminASCConfigPage:
		if (Config.Privileges(Request.Username)==5 && ASCActor != None)
			QuerySuperAdminASCConfig(Request, Response);
		else
			DisplayAccessError(Request, Response);
		break;
	case OPBanList:
		if (opmain==none)
			DisplayOPBanError(Request, Response);
		else if (Config.Privileges(Request.Username)>2 || (Config.Privileges(Request.Username)<3 && !bTournament) && Config.Privileges(Request.Username)!=0)
			QueryBanlist(Request, Response);
		else
			DisplayAccessError(Request, Response);
		break;
	case DynaList:
		if (opmain==none)
			DisplayOPBanError(Request, Response);
		else if (Config.Privileges(Request.Username)>2 || (Config.Privileges(Request.Username)<3 && !bTournament) && Config.Privileges(Request.Username)!=0)
			QueryDynalist(Request, Response);
		else
			DisplayAccessError(Request, Response);
		break;
	case OPBanOptions:
		if (opmain==none)
			DisplayOPBanError(Request, Response);
		else if (Config.Privileges(Request.Username)==5)
			QueryOptions(Request, Response);
		else
			DisplayAccessError(Request, Response);
		break;
	case EditOPList:
		if (opmain==none)
			DisplayOPBanError(Request, Response);
		else if (Config.Privileges(Request.Username)>2 || (Config.Privileges(Request.Username)<3 && !bTournament) && Config.Privileges(Request.Username)!=0)
			QueryEditList(Request, Response, True);
		else
			DisplayAccessError(Request, Response);
		break;
	case EditUTlist:
		if (opmain==none)
			DisplayOPBanError(Request, Response);
		else if (Config.Privileges(Request.Username)>2 || (Config.Privileges(Request.Username)<3 && !bTournament) && Config.Privileges(Request.Username)!=0)
			QueryEditList(Request, Response, False);
		else
			DisplayAccessError(Request, Response);
		break;
	case EditDynaList:
		if (opmain==none)
			DisplayOPBanError(Request, Response);
		else if (Config.Privileges(Request.Username)>2 || (Config.Privileges(Request.Username)<3 && !bTournament) && Config.Privileges(Request.Username)!=0)
			QueryEditDynalist(Request, Response);
		else
			DisplayAccessError(Request, Response);
		break;
	default:
/*		if(WebServer.CheckExternalPages(Request, Response)) // whether external object should handle this request
			break;*/

		if(Left(sURI, 6) == "flags/" && Right(sURI, 4) == ".png")
		{
			temp=Response.IncludePath;
			Response.SetPropertyText("IncludePath", "../Web/flags"); // IncludePath is const in UT 469
			Response.SendStandardHeaders("image/png");
			Response.IncludeBinaryFile(Mid(sURI, 6));
			Response.SetPropertyText("IncludePath", temp);
		}
		else if(Left(sURI, 11) ~= "ServerAdmin") //just in case if anybody would want to use the old link
			Response.Redirect("/");
		else if(Right(sURI, 4) == ".jpg" && UTDCEnabled)
		{
			for(i=0;i<32;i++)
				if(PI[i].Player != None)
				{
					if(Left(sURI, len(PI[i].LastShotDate)) == PI[i].LastShotDate)
					{
						temp=Response.IncludePath;
						Response.SetPropertyText("IncludePath", Config.UTDCLogDir);
						Response.SendStandardHeaders("image/jpeg");
						Response.DecodeScreenshot(PI[i].LastShot);
						Response.SetPropertyText("IncludePath", temp);
						break;
					}
				}
			log("Screenshots debug: URL "$sURI$";"$PI[i].LastShotDate);
		}
		else
			Response.SendText("ERROR: Page not found or enabled.");
	}
	}
	else if (AuthenticateAutomaton(Request, Response))
		{
		// Automaton, so do the special automaton stuff
		switch (Mid(Request.URI, 1))
			{
			case "OPlist":
				QueryAutoList(Request, Response, True);		break;
			case "UTlist":
				QueryAutoList(Request, Response, False);		break;
			default:
				Response.SendText("ERROR: Page not found or enabled.");
			}
		}
	else
	{
	  if(Request.Username != "")
	  	log("SWA: Failed authentification from "$Request.ClientIP$", attempt for "$Request.Username);
	  else
	  	log("SWA: Connection from "$Request.ClientIP);
	  Response.FailAuthentication(Config.AdminRealm);
	  return;
	}
}

//*****************************************************************************
function QueryUTDCShots(SWARequest Request, SWAResponse Response)
{
	local string Result, temp;
	local Pawn P;
	local int ID, i;

	ID=int(Request.GetVariable("id", "-1"));
	if(ID < 0)
		return;
	i=FindPlayerByID(ID);
	if(i==-1)
	{
		Response.Subst("Message", "There is no such player on the server. The person could have left before this window was opened.");
		IncludeUHTM(Response,"utdcshot.uhtm");
		return;
	}

	Response.Subst("Player", FixHTML(PI[i].PRI.PlayerName));
	switch(PI[i].ShotState) {
		case 0:
			Result=Spectator.ServerMutate("utdc shot "$string(ID), true);
			if(InStr(Result, "Getting screenshot from player")!=-1)
			{
				log("SWA: "$Request.UserName$"("$Request.ClientIP$") made an UTDC Shot from "$PI[i].PRI.PlayerName);
				Response.Subst("Message", "Doing a screenshot from player "$FixHTML(PI[i].PRI.PlayerName));
				IncludeUHTM(Response,"utdcshot.uhtm");
			}
			else
			{
				log("SWA: "$Request.UserName$"("$Request.ClientIP$") tried doing an UTDC Shot from "$PI[i].PRI.PlayerName$" but the operation failed");
				Response.Subst("Message", "Could not get a screenshot from player "$FixHTML(PI[i].PRI.PlayerName));
				IncludeUHTM(Response,"utdcshot.uhtm");
			}
			break;
		case 1:
			Response.Subst("Message", "Screenshot from player "$PI[i].PRI.PlayerName$" done, uploading to the server ... It should take a moment.");
			IncludeUHTM(Response,"utdcshot.uhtm");
			break;
		case 2:
			Response.Subst("Screenshot",PI[i].LastShotDate$"_"$FixStringForURL(Level.Game.GameReplicationInfo.ServerName)$"_"$FixStringForURL(PI[i].PRI.PlayerName)$".jpg");
			IncludeUHTM(Response,"utdcshotready.uhtm");
			PI[i].ShotState=0;
	}
}

function string FixStringForURL(string S)
{
	S=ReplaceText(S, "%", "%25");

	//Reserved chars
	S=ReplaceText(S, "$", "%24");
	S=ReplaceText(S, "&", "%26");
	S=ReplaceText(S, "+", "%2B");
	S=ReplaceText(S, ",", "%2C");
	S=ReplaceText(S, "/", "%2F");
	S=ReplaceText(S, ":", "%3A");
	S=ReplaceText(S, ";", "%3B");
	S=ReplaceText(S, "=", "%3D");
	S=ReplaceText(S, "?", "%3F");
	S=ReplaceText(S, "@", "%40");
	//Unsafe chars
	S=ReplaceText(S, " ", "%20");
	S=ReplaceText(S, "\"", "%22");
	S=ReplaceText(S, "<", "%3C");
	S=ReplaceText(S, ">", "%3E");
	S=ReplaceText(S, "#", "%23");
	S=ReplaceText(S, "{", "%7B");
	S=ReplaceText(S, "}", "%7D");
	S=ReplaceText(S, "|", "%7C");
	S=ReplaceText(S, "\\", "%5C");
	S=ReplaceText(S, "^", "%5E");
	S=ReplaceText(S, "~", "%7E");
	S=ReplaceText(S, "[", "%5B");
	S=ReplaceText(S, "]", "%5D");
	S=ReplaceText(S, "`", "%60");
	return S;
}

function QueryRoot(SWARequest Request, SWAResponse Response)
{
	local String GroupPage;

	GroupPage = Request.GetVariable("Group", CurrentPage);

	Response.Subst("Title", Config.AdminRealm@"(SuperWebAdmin "$class'SWAVersion'.default.Version$" "$class'SWAVersion'.default.Build$")");
	Response.Subst("MenuURI", MenuPage$"?Group="$GroupPage);
	Response.Subst("MainURI", GroupPage);

	IncludeUHTM(Response,"root.uhtm");
}


function QueryMenu(SWARequest Request, SWAResponse Response)
{
	local String SuperAdminClass;

	Response.Subst("NormalClass", DefaultClass);
	Response.Subst("CurrentClass", 	DefaultClass);
	Response.Subst("DefaultsClass",	DefaultClass);
	SuperAdminClass=DefaultClass;
	Response.Subst("ServerName", Config.AdminRealm);


	switch(Request.GetVariable("Group", DefaultsPage)) {
	case CurrentPage:
		Response.Subst("CurrentClass", 	HighlightedClass); break;
	case DefaultsPage:
		Response.Subst("DefaultsClass",	HighlightedClass); break;
	case SuperAdminPage:
		SuperAdminClass=HighlightedClass; break;
	}

	// Set URIs
	Response.Subst("CurrentURI", 	RootPage$"?Group="$CurrentPage);
	Response.Subst("DefaultsURI", 	RootPage$"?Group="$DefaultsPage);
	if(Config.Privileges(Request.Username)==5)
		Response.Subst("SuperAdmin", "<td class=\""$SuperAdminClass$"\"><a href=\""$RootPage$"?Group="$SuperAdminPage$"\" target=\"_top\">SuperAdmin</a></td>");

	IncludeUHTM(Response,MenuPage$".uhtm");
	Response.ClearSubst();

}

//*****************************************************************************
function QueryWelcomePage(SWARequest Request, SWAResponse Response)
{
	switch (Config.Privileges(Request.Username)) {
	case 1:
		Response.Subst("Status","Public Moderator"); break;
	case 2:
		Response.Subst("Status","Public Admin"); break;
	case 3:
		Response.Subst("Status","Server Moderator"); break;
	case 4:
		Response.Subst("Status","Server Admin"); break;
	case 5:
		Response.Subst("Status","Super Admin !!!"); break;
	default:
		Response.Subst("Status","None, heh."); break;
	}

	Response.Subst("Title", Config.AdminRealm@"(SuperWebAdmin "$class'SWAVersion'.default.Version$" "$class'SWAVersion'.default.Build$")");
	Response.Subst("Version", class'SWAVersion'.default.Version);
	Response.Subst("Build", class'SWAVersion'.default.Build);

	if(OPBanEnabled)
		Response.Subst("OPBan", "OPBan v0.7(by PurplePants) - Enabled!");
	if(UTDCEnabled)
		Response.Subst("UTDC", "UTDC is Enabled, you can do screenshots from players' POV in PlayerList menu.");
	if(bIpToCountry)
		Response.Subst("IpToCountry", "IpToCountry is enabled, you will see country flags in PlayerList menu.");

	IncludeUHTM(Response,WelcomePage$".uhtm");
	Response.ClearSubst();
}

//Maybe I'll finish this later ;)
/*function QueryWhoIsPage(SWARequest Request, SWAResponse Response)
{
	if(Spectator.ServerMutate("whois "$
	Response.Subst("WhoIs", Spectator.ServerMutate("whois "$WhoIsNick, true));
	Response.Subst

	IncludeUHTM(Response,WhoIsPage$".uhtm");
	Response.ClearSubst();
}*/

function QueryBlankPage(SWARequest Request, SWAResponse Response)
{
	IncludeUHTM(Response,BlankPage$".uhtm");
	Response.ClearSubst();
}


function QueryCurrent(SWARequest Request, SWAResponse Response)
{
	local String Page;

	// if no page specified, use the default
	Page = Request.GetVariable("Page", WelcomePage);

	Response.Subst("IndexURI", 	CurrentMenuPage$"?Page="$Page);
	Response.Subst("MainURI", 	Page);

	IncludeUHTM(Response,CurrentPage$".uhtm");
	Response.ClearSubst();
}

function QueryCurrentMenu(SWARequest Request, SWAResponse Response)
{
	local String Page, PlayersClass, GameClass, ConsoleClass, MutatorsClass, RulesClass, RestartClass, QuickSetClass, MvrControlClass;

	Page = Request.GetVariable("Page", CurrentGamePage);

	// set background colors
	Response.Subst("DefaultClass", DefaultClass);	// for unused tabs

	PlayersClass=DefaultClass;
	GameClass=DefaultClass;
	ConsoleClass=DefaultClass;
	MutatorsClass=DefaultClass;
	RulesClass=DefaultClass;
	RestartClass=DefaultClass;
	QuickSetClass=DefaultClass;
	MvrControlClass=DefaultClass;

	switch(Page) {
	case CurrentPlayersPage:
		PlayersClass=HighlightedClass; break;
	case CurrentGamePage:
		GameClass=HighlightedClass; break;
	case CurrentConsolePage:
		ConsoleClass=HighlightedClass; break;
	case CurrentMutatorsPage:
		MutatorsClass=HighlightedClass; break;
	case CurrentRulesPage:
		RulesClass=HighlightedClass; break;
	case CurrentRestartPage:
		RestartClass=HighlightedClass; break;
	case CurrentQuickSetPage:
		QuickSetClass=HighlightedClass; break;
	case CurrentMvrControlPage:
		MvrControlClass=HighlightedClass; break;
	}

	// Set URIs
	if(Config.Privileges(Request.Username)!=0)
	{
		Response.Subst("Players", 	"<tr><td class=\""$PlayersClass$"\"><a href=\""$CurrentPage$"?Page="$CurrentPlayersPage$"\" target=\"_parent\">Player List</a></td>");
		Response.Subst("Game",		"<tr><td class=\""$GameClass$"\"><a href=\""$CurrentPage$"?Page="$CurrentGamePage$"\" target=\"_parent\">Current Game</a></td>");
		Response.Subst("Console", 	"<tr><td class=\""$ConsoleClass$"\"><a href=\""$CurrentPage$"?Page="$CurrentConsolePage$"\" target=\"_parent\">Server Console</a></td>");
	}
	if (Config.Privileges(Request.Username)>1)
	{
		Response.Subst("Mutators", 	"<tr><td class=\""$MutatorsClass$"\"><a href=\""$CurrentPage$"?Page="$CurrentMutatorsPage$"\" target=\"_parent\">Mutators</a></td>");
		Response.Subst("Rules", 	"<tr><td class=\""$RulesClass$"\"><a href=\""$CurrentPage$"?Page="$CurrentRulesPage$"\" target=\"_parent\">Rules</a></td>");
		Response.Subst("Restart", 	"<tr><td>&nbsp;</td></tr><tr><td class=\""$RestartClass$"\"><a href=\""$CurrentPage$"?Page="$CurrentRestartPage$"\" target=\"_parent\">Restart Level</a></td><tr><td>&nbsp;</td></tr>");
	}
	if (Config.Privileges(Request.Username)>2)
	{
		Response.Subst("QuickSet", 	"<tr><td class=\""$QuickSetClass$"\"><a href=\""$CurrentPage$"?Page="$CurrentQuickSetPage$"\" target=\"_parent\">Quick Set</a></td>");
		if(MVR2Enabled)
			Response.Subst("MvrControl",	"<tr><td class=\""$MvrControlClass$"\"><a href=\""$CurrentPage$"?Page="$CurrentMvrControlPage$"\" target=\"_parent\">Mvr Control</a></td>");
	}
	IncludeUHTM(Response,CurrentMenuPage$".uhtm");
	Response.ClearSubst();
}

function QueryCurrentPlayers(SWARequest Request, SWAResponse Response)
{
	local string Sort, PlayerListSubst, TempStr;
	local ListItem PlayerList, TempItem;
	local Pawn P;
	local int i, PawnCount, j;
	local string IP;
	local String LoginTemp, MuteString;
	local string Reason;
	local PlayerPawn PP;
	local String Time;
	local String Pause;
	local string comment;
	local int DayTemp, MapTemp;
	local string TempScore, sec;
	local int intScore, secs;
	local string ShotClick;
	local string temp, prefix2, country, CountryStuff;

	Sort = Request.GetVariable("Sort", "Name");

	Reason = Request.GetVariable("Reason");

	if(Reason == "")
		Reason = "None";

	for (P=Level.PawnList; P!=None; P=P.NextPawn)
	{
		if(		PlayerPawn(P) != None
			&&	P.PlayerReplicationInfo != None
			&&	NetConnection(PlayerPawn(P).Player) != None)
		{
			if(Request.GetVariable("mute"$string(P.PlayerReplicationInfo.PlayerID), "") != "")
			{
				if(EMEnabled)
				{
					if(Spectator.ServerMutate("status "$P.PlayerReplicationInfo.PlayerName, true)=="1")
						Spectator.ServerMutate("unmute "$P.PlayerReplicationInfo.PlayerName);
					else
						Spectator.ServerMutate("mute "$P.PlayerReplicationInfo.PlayerName);
				}
				else
					Spectator.ServerMutate("mute "$P.PlayerReplicationInfo.PlayerName);
			}
			else if(Request.GetVariable("BanPlayer"$string(P.PlayerReplicationInfo.PlayerID)) != "")
			{
				if(Request.GetVariable("DynBan") != "")
				{
					IP = PlayerPawn(P).GetPlayerNetworkAddress();
					IP = Left(IP, InStr(IP, ":"));
					if(Request.GetVariable("PeriodType") == "1")
					{
			       			DayTemp = int(Request.GetVariable("PeriodValue"));
						MapTemp = 0;
					}
					else
					{
						MapTemp = int(Request.GetVariable("PeriodValue"));
						DayTemp = 0;
					}
					if(UTGLEnabled)
						comment = Request.GetVariable("Reason")$":"$ReplaceText(ReplaceText(ReplaceText(P.PlayerReplicationInfo.PlayerName, "*", "^"), "=", "-"), ":", ";")$" / "$ReplaceText(ReplaceText(ReplaceText(Spectator.ServerMutate("getlogin "$P.PlayerReplicationInfo.PlayerName, true), "*", "^"), "=", "-"), ":", ";");
					else
						comment = Request.GetVariable("Reason")$":"$ReplaceText(ReplaceText(ReplaceText(P.PlayerReplicationInfo.PlayerName, "*", "^"), "=", "-"), ":", ";");
					opconf.AddDynaBan(IP, DayTemp, MapTemp, comment);
					P.ClientMessage("________________________________________");
					P.ClientMessage("   - Your IP has been banned from the server!");
					P.ClientMessage("                                        ");
       					P.ClientMessage("   - Reason    : "$Reason);
					if(Request.GetVariable("PeriodType") == "1")
						P.ClientMessage("   - Period    : "$Request.GetVariable("PeriodValue")$" Days");
					else
						P.ClientMessage("   - Period    : "$Request.GetVariable("PeriodValue")$" Maps");
					P.ClientMessage("   - by Admin  : "$Request.UserName);
					P.ClientMessage("   - Your IP   : "$IP);
					P.ClientMessage("________________________________________");
					P.Destroy();
				}
				else
				{
					IP = PlayerPawn(P).GetPlayerNetworkAddress();
					if(Level.Game.CheckIPPolicy(IP))
					{
						IP = Left(IP, InStr(IP, ":"));
						P.ClientMessage("________________________________________");
						P.ClientMessage("   - Your IP has been banned from the server!");
						P.ClientMessage("                                        ");
        					P.ClientMessage("   - Reason    : "$Reason);
						P.ClientMessage("   - by Admin  : "$Request.UserName);
						P.ClientMessage("   - Your IP   : "$IP);
						P.ClientMessage("________________________________________");

						if(UTGLEnabled)
							Log("SWA: "$Request.UserName$"("$Request.ClientIP$") has added IP Ban for player '"$P.PlayerReplicationInfo.PlayerName$"(login: "$Spectator.ServerMutate("getlogin "$P.PlayerReplicationInfo.PlayerName, true)$")', IP: "$IP$", with reason '"$Reason$"'.");
						else
							Log("SWA: "$Request.UserName$"("$Request.ClientIP$") has added IP Ban for player '"$P.PlayerReplicationInfo.PlayerName$"', IP: "$IP$",  with reason '"$Reason$"'");
						for(j=0;j<50;j++)
							if(Level.Game.IPPolicies[j] == "")
								break;
						if(j < 50)
							Level.Game.IPPolicies[j] = "DENY,"$IP;
						Level.Game.SaveConfig();
					}
					P.Destroy();
				}
			}
			else
			{
				if(Request.GetVariable("KickPlayer"$string(P.PlayerReplicationInfo.PlayerID)) != "")
				{
					P.ClientMessage("________________________________________");
					P.ClientMessage("   - You have been kicked from the server!");
					P.ClientMessage("                                        ");
        				P.ClientMessage("   - Reason    : "$Reason);
					P.ClientMessage("   - by Admin  : "$Request.UserName);
					P.ClientMessage("________________________________________");
					if(UTGLEnabled)
						Log("SWA: "$Request.UserName$"("$Request.ClientIP$") has kicked player '"$P.PlayerReplicationInfo.PlayerName$"(login: "$Spectator.ServerMutate("getlogin "$P.PlayerReplicationInfo.PlayerName, true)$")' with reason '"$Reason$"'.");
					else
						Log("SWA: "$Request.UserName$"("$Request.ClientIP$") has kicked player '"$P.PlayerReplicationInfo.PlayerName$"'with reason '"$Reason$"'.");
					P.Destroy();
				}
			}
			if(Request.GetVariable("BanLogin"$string(P.PlayerReplicationInfo.PlayerID)) != "")
			{
				if(Request.GetVariable("BanLoginType") == "1")
				{
					P.ClientMessage("Done by Admin  : "$Request.UserName);
						Log("SWA: "$Request.UserName$"("$Request.ClientIP$") has given a local LoginBan to player '"$P.PlayerReplicationInfo.PlayerName$"(login: "$Spectator.ServerMutate("getlogin "$P.PlayerReplicationInfo.PlayerName, true)$")' with reason '"$Reason$"'.");
					Spectator.ServerMutate("localban "$P.PlayerReplicationInfo.PlayerName$"&r="$Reason);
				}
				else
				{
					P.ClientMessage("Done by Admin  : "$Request.UserName);
					Log("SWA: "$Request.UserName$"("$Request.ClientIP$") has given a global LoginBan to player '"$P.PlayerReplicationInfo.PlayerName$"(login: "$Spectator.ServerMutate("getlogin "$P.PlayerReplicationInfo.PlayerName, true)$")' with reason '"$Reason$"'.");
					Spectator.ServerMutate("ban "$P.PlayerReplicationInfo.PlayerName$"&r="$Reason);
				}
			}
		}
	}
	if(UTDCEnabled)
		Response.Subst("UTDCShotHead", "<td nowrap>SShots!</td>");

	for (P=Level.PawnList; P!=None; P=P.NextPawn) {
		if (P.bIsPlayer && !P.bDeleteMe && SuperServerAdminSpectator(P) == None) {
			TempItem = new(None) class'ListItem';

			//IpToCountry stuff
			if(NetConnection(PlayerPawn(P).Player) != None && bIpToCountry)
			{
				temp=IpToCountry.GetItemName(SepLeft(PlayerPawn(P).GetPlayerNetworkAddress()));
				if(Left(temp, 1) != "!")
				{
					prefix2=Config.SelElem(temp, 5); // short prefix
					country=Config.SelElem(temp, 3);
					if(prefix2 != "" && len(prefix2) == 2)
					{
						CountryStuff="<img src=\"flags/"$prefix2$".png\" class=\"flag\" title=\""$country$"\"/>";
					}
					else
						CountryStuff="";
				}
				else
					CountryStuff="";
			}
			else
				CountryStuff="";

			if(P.PlayerReplicationInfo.PlayerName=="Player")
				continue;

			PawnCount++;
			if (P.PlayerReplicationInfo.bIsABot) {
				ShotClick="<td nowrap>N/A</td>";
				if(UTGLEnabled)
					TempItem.Data = "<tr><td width=\"1%\"></td><td width=\"1%\"></td><td width=\"1%\"></td>";
				else
					TempItem.Data = "<tr><td width=\"1%\"></td><td width=\"1%\"></td>";

				TempStr = "&nbsp;(Bot)";
			}
			else {
				if(UTDCEnabled)
				{
					if(PI[FindPlayer(P)].bUTDCIOS)
						ShotClick="<td nowrap>N/A(OS)</td>";
					else if(FindPlayer(P) >= 0)
						ShotClick = "<td nowrap style='margin-left: 0.5em; margin-right: 0.5em;'><a title=\"Make a shot of the player's screen!\" onclick=\"newwin=window.open('/utdcshot.uhtm?id="$P.PlayerReplicationInfo.PlayerID$"','IPHostLookup','fullscreen=no,left=0,top=0,directories=no,location=no,menubar=no,toolbar=no,copyhistory=no,scrollbars=yes,menubar=no,resizable=yes,status=no,width=660,height=500,'); newwin.focus(); return false;\" href=\"/utdcshot.uhtm?id="$P.PlayerReplicationInfo.PlayerID$"\" target=\"_blank\">UTDC Shot</a></td>";
				}

				if(UTGLEnabled)
					TempItem.Data = "<tr><td width=\"1%\"><div><input type=\"checkbox\" name=\"KickPlayer"$P.PlayerReplicationInfo.PlayerID$"\" value=\"kick\"></div></td><td width=\"1%\"><div><input type=\"checkbox\" name=\"BanPlayer"$P.PlayerReplicationInfo.PlayerID$"\" value=\"ban\"></div></td><td width=\"1%\"><div><input type=\"checkbox\" name=\"BanLogin"$P.PlayerReplicationInfo.PlayerID$"\" value=\"BanLogin\"></div></td>";
				else
					TempItem.Data = "<tr><td width=\"1%\"><div><input type=\"checkbox\" name=\"KickPlayer"$P.PlayerReplicationInfo.PlayerID$"\" value=\"kick\"></div></td><td width=\"1%\"><div><input type=\"checkbox\" name=\"BanPlayer"$P.PlayerReplicationInfo.PlayerID$"\" value=\"ban\"></div></td>";
				if(bTournament && P.PlayerReplicationInfo.bIsSpectator && P.PlayerReplicationInfo.bWaitingPlayer)
				{
					PP = PlayerPawn(P);
					if (PP != None)
					{
						if (PP.bReadyToPlay)
						{
							TempStr = "&nbsp;(Ready)";
						}
						else
						{
							TempStr = "&nbsp;(Waiting ...)";
						}
					}
				}
				else if (P.PlayerReplicationInfo.bIsSpectator)
					TempStr = "&nbsp;(Spectator)";
				else
					TempStr = "";
			}
			if(PlayerPawn(P) != None)
			{
				IP = PlayerPawn(P).GetPlayerNetworkAddress();
				IP = Left(IP, InStr(IP, ":"));
			}
			else
				IP = "";
			if(UTGLEnabled)
			{
				LoginTemp = FixHTML(Spectator.ServerMutate("getlogin "$P.PlayerReplicationInfo.PlayerName, true));
				if(Spectator.ServerMutate("getmutestatus "$P.PlayerReplicationInfo.PlayerName, true)=="1")
					MuteString="UnMute";
				else
					MuteString="Mute";
				if(P.PlayerReplicationInfo.bIsABot)
					LoginTemp = "CPU";
				else if(Left(LoginTemp, 6) == "[UTGL]")
					LoginTemp = "NotLogged/Error";
				else if(LoginTemp== "")
					LoginTemp = "NotLogged";

				if(P.PlayerReplicationInfo.bIsABot)
				{
					if(UTDCEnabled)
						ShotClick="<td>N/A</td>";
					if(bBTScores)
					{
						TempScore = "0:00";
						TempItem.Data = TempItem.Data$"<td nowrap><div align=\"left\">"$CountryStuff$FixHTML(P.PlayerReplicationInfo.PlayerName)$TempStr$"</div></td><td width=\"1%\"><div>"$P.PlayerReplicationInfo.TeamName$"&nbsp;</div></td><td width=\"1%\"><div>"$P.PlayerReplicationInfo.Ping$"</div></td><td width=\"1%\"><div>"$TempScore$"</div></td><td width=\"1%\"><div>"$IP$"</div></td><td width=\"1%\"><div>"$LoginTemp$"</div></td><td width=\"1%\"><div>N/A</div></td>"$ShotClick$"</tr>";
					}
					else
					{
						TempScore = string(int(P.PlayerReplicationInfo.Score));
						TempItem.Data = TempItem.Data$"<td nowrap><div align=\"left\">"$CountryStuff$FixHTML(P.PlayerReplicationInfo.PlayerName)$TempStr$"</div></td><td width=\"1%\"><div>"$P.PlayerReplicationInfo.TeamName$"&nbsp;</div></td><td width=\"1%\"><div>"$P.PlayerReplicationInfo.Ping$"</div></td><td width=\"1%\"><div>"$TempScore$"</div></td><td width=\"1%\"><div>"$IP$"</div></td><td width=\"1%\"><div>"$LoginTemp$"</div></td><td width=\"1%\"><div>N/A</div></td>"$ShotClick$"</tr>";
					}
				}
				else
				{
					if(bBTScores)
					{
						if(P.PlayerReplicationInfo.Score==0)
							TempScore="0:00";
						else
						{
							intScore = int(2000 - P.PlayerReplicationInfo.Score);
							if ( intScore > 1 && intScore < 1999 )
							{
								secs = int(intScore % 60);
									if ( secs < 10 )
					                  		sec = "0" $string(secs);
					            		else
									sec = "" $string(secs);
								TempScore = string(intScore / 60) $":" $sec;
							}
						}
					}
					else
						TempScore = string(int(P.PlayerReplicationInfo.Score));
					TempItem.Data = TempItem.Data$"<td nowrap><div align=\"left\">"$CountryStuff$FixHTML(P.PlayerReplicationInfo.PlayerName)$TempStr$"</div></td><td width=\"1%\"><div>"$P.PlayerReplicationInfo.TeamName$"&nbsp;</div></td><td width=\"1%\"><div>"$P.PlayerReplicationInfo.Ping$"</div></td><td width=\"1%\"><div>"$TempScore$"</div></td><td width=\"1%\"><div>"$IP$"</div></td><td width=\"1%\"><div>"$LoginTemp$"</div></td><td width=\"1%\"><div><input type=\"submit\" name=\"mute"$string(P.PlayerReplicationInfo.PlayerID)$"\" value=\""$MuteString$"\"></div></td>"$ShotClick$"</tr>";
				}
			}
			else if(EMEnabled)
			{
				if(Spectator.ServerMutate("status "$P.PlayerReplicationInfo.PlayerName, true)=="1")
					MuteString="UnMute";
				else
					MuteString="Mute";
				if(P.PlayerReplicationInfo.bIsABot)
				{
					TempScore="0:00";
					TempItem.Data = TempItem.Data$"<td nowrap><div align=\"left\">"$FixHTML(P.PlayerReplicationInfo.PlayerName)$TempStr$"</div></td><td width=\"1%\"><div>"$P.PlayerReplicationInfo.TeamName$"&nbsp;</div></td><td width=\"1%\"><div>"$P.PlayerReplicationInfo.Ping$"</div></td><td width=\"1%\"><div>"$TempScore$"</div></td><td width=\"1%\"><div>"$IP$"</div></td><td width=\"1%\"><div>N/A</div></td>"$ShotClick$"</tr>";
				}
				else
				{
					if(bBTScores)
					{
						if(P.PlayerReplicationInfo.Score==0)
							TempScore="0:00";
						else
						{
							intScore = int(2000 - P.PlayerReplicationInfo.Score);
							if ( intScore > 1 && intScore < 1999 )
							{
								secs = int(intScore % 60);
									if ( secs < 10 )
					                  		sec = "0" $string(secs);
					            		else
									sec = "" $string(secs);
								TempScore = string(intScore / 60) $":" $sec;
							}
						}
					}
					else
						TempScore = string(int(P.PlayerReplicationInfo.Score));
					TempItem.Data = TempItem.Data$"<td nowrap><div align=\"left\">"$CountryStuff$FixHTML(P.PlayerReplicationInfo.PlayerName)$TempStr$"</div></td><td width=\"1%\"><div>"$P.PlayerReplicationInfo.TeamName$"&nbsp;</div></td><td width=\"1%\"><div>"$P.PlayerReplicationInfo.Ping$"</div></td><td width=\"1%\"><div>"$TempScore$"</div></td><td width=\"1%\"><div>"$IP$"</div></td><td width=\"1%\"><div><input type=\"submit\" name=\"mute"$string(P.PlayerReplicationInfo.PlayerID)$"\" value=\""$MuteString$"\"></div></td>"$ShotClick$"</tr>";
				}
			}
			else
				TempItem.Data = TempItem.Data$"<td nowrap><div align=\"left\">"$CountryStuff$FixHTML(P.PlayerReplicationInfo.PlayerName)$TempStr$"</div></td><td width=\"1%\"><div>"$P.PlayerReplicationInfo.TeamName$"&nbsp;</div></td><td width=\"1%\"><div>"$P.PlayerReplicationInfo.Ping$"</div></td><td width=\"1%\"><div>"$int(P.PlayerReplicationInfo.Score)$"</div></td><td width=\"1%\"><div>"$IP$"</div></td>"$ShotClick$"</tr>";
			switch (Sort) {
				case "Name":
					TempItem.Tag = P.PlayerReplicationInfo.PlayerName; break;
				case "Team":
					TempItem.Tag = PadLeft(P.PlayerReplicationInfo.TeamName, 2, "0"); break;
				case "Ping":
					TempItem.Tag = PadLeft(String(P.PlayerReplicationInfo.Ping), 4, "0"); break;
				default:
					TempItem.Tag = PadLeft(String(int(P.PlayerReplicationInfo.Score)), 3, "0"); break;
				}
			if (PlayerList == None)
				PlayerList = TempItem;
			else
				PlayerList.AddSortedElement(PlayerList, TempItem);
		}
	}
	if (PawnCount > 0) {
		if (Sort ~= "Score")
			for (TempItem=PlayerList; TempItem!=None; TempItem=TempItem.Next)
				PlayerListSubst = TempItem.Data$PlayerListSubst;

		else
			for (TempItem=PlayerList; TempItem!=None; TempItem=TempItem.Next)
				PlayerListSubst = PlayerListSubst$TempItem.Data;
	}
	else
		PlayerListSubst = "<tr><td colspan=\"5\">** No Players Connected **</td></tr>";

	if(Level.Game.GameReplicationInfo.RemainingTime==0 && Level.Game.GameReplicationInfo.ElapsedTime!=0)
		Time = " - ElapsedTime -"$GetStrTime((Level.Game.GameReplicationInfo.ElapsedTime-22));
	else
		Time = " - TimeLeft "$GetStrTime(Level.Game.GameReplicationInfo.RemainingTime);

	if(Level.Pauser != "")
		Pause = "(Paused)";

	if(UTGLEnabled)
	{
		Response.Subst("BanLoginType", "<td align=\"right\"><div align=\"right\">BanLogin&nbsp;Type:&nbsp;&nbsp;<SELECT NAME=\"BanLoginType\"><OPTION value=\"1\" selected>Local Ban</OPTION><OPTION value=\"2\">Global Ban</OPTION></SELECT></div></td>");
		Response.Subst("BanLogin", "<td width=\"1%%\">BanLogin</td>");
		Response.Subst("Goodies", "<td nowrap width=\"1%%\">UTGL-Login:</td><td width=\"1%%\">Mute/UnMute</td>");
	}
	else if(EMEnabled)
		Response.Subst("Goodies", "<td width=\"1%%\">Mute/UnMute</td>");
	if(bBTScores)
		Response.Subst("Score", "Best Cap:");
	else
		Response.Subst("Score", "Score:");

	if (opmain != none)
	{
		Response.Subst("IPBanType", "<input type=\"checkbox\" name=\"DynBan\" checked> Dynamic IP Ban for <input type=\"text\" name=\"PeriodValue\" size=\"2\" maxlength=\"2\" value=\"5\"><SELECT NAME=\"PeriodType\"><OPTION value=\"1\" selected>Days</OPTION><OPTION value=\"2\">Maps</OPTION></SELECT>");
	}
	Response.Subst("PlayerList", PlayerListSubst);
	if(bTournament)
		Response.Subst("CurrentGame", Level.Game.GameReplicationInfo.GameName$" in "$Level.Title$"(Tournament)"$Time$Pause);
	else
		Response.Subst("CurrentGame", Level.Game.GameReplicationInfo.GameName$" in "$Level.Title$Time$Pause);
	Response.Subst("PostAction", CurrentPlayersPage);
	Response.Subst("Sort", Sort);
	IncludeUHTM(Response,CurrentPlayersPage$".uhtm");
}

// RankedBOT PUG ids are positive integers. The id is also concatenated into the ServerTravel URL, so nothing
// else is accepted (no "?", "=", spaces: they could inject extra URL options). Returns "" when not valid.
function string SanitizePugId(string Id)
{
	local int i, c;

	if (Id == "" || Len(Id) > 9 || Left(Id, 1) == "0")
		return "";
	for (i = 0; i < Len(Id); i++) {
		c = Asc(Mid(Id, i, 1));
		if (c < 48 || c > 57)
			return "";
	}
	return Id;
}

// A PugId that was sent but is malformed is rejected: the request is answered with an error and the server
// does NOT travel. A missing or empty PugId is valid and means "no PUG" (see PugIdOption).
function bool RejectBadPugId(SWARequest Request, SWAResponse Response)
{
	local string Id;

	Id = Request.GetVariable("PugId", "");
	if (Id == "" || SanitizePugId(Id) != "")
		return false;
	Response.Subst("Title", "Rejected");
	Response.Subst("Message", "The PugId is not valid (a positive whole number is required). Nothing was changed.");
	log("SWA: "$Request.UserName$"("$Request.ClientIP$") sent a malformed PugId, the request was rejected.");
	IncludeUHTM(Response,MessageUHTM);
	return true;
}

// Always returns "?PugId=<id>" for the travel URL. The engine merges the current level's URL options into the
// next level's URL, so a PugId stays until it is overridden: a missing or empty id is sent as an empty
// "?PugId=" so it clears the previous one instead of silently keeping it. Call RejectBadPugId first.
function string PugIdOption(SWARequest Request)
{
	local string Clean;

	Clean = SanitizePugId(Request.GetVariable("PugId", ""));
	log("SWA: PugId '"$Clean$"' set on the travel URL.");
	return "?PugId="$Clean;
}

// The PugId of the running level, read from its URL (the same way GameEventsPublisher does).
function string CurrentPugId()
{
	local string url;
	local int p;

	url = Level.GetLocalURL();
	p = InStr(url, "?");
	if (p < 0)
		return "";
	return SanitizePugId(Level.Game.ParseOption(Mid(url, p), "PugId"));
}

function QueryCurrentGame(SWARequest Request, SWAResponse Response)
{
	local ListItem ExcludeMaps, IncludeMaps;
	local class<DeathMatchPlus> NewClass;
	local string NewGameType;

	if (Request.GetVariable("SwitchGameTypeAndMap", "") != "") {
		if (RejectBadPugId(Request, Response))
			return;
		Level.ServerTravel(Request.GetVariable("MapSelect")$"?game="$Request.GetVariable("GameTypeSelect")$"?mutator="$UsedMutators()$PugIdOption(Request), false);
		Response.Subst("Title", "Please Wait");
		Response.Subst("Message", "The server is now switching to map '"$Request.GetVariable("MapSelect")$"' and game type '"$Request.GetVariable("MapSelect")$"'.  Please allow 10-15 seconds while the server changes levels.");
		log("SWA: "$Request.UserName$"("$Request.ClientIP$") has switched map to '"$Request.GetVariable("MapSelect")$"' and game type to '"$Request.GetVariable("MapSelect")$"'.");
		IncludeUHTM(Response,MessageUHTM);
	}
	else if (Request.GetVariable("SwitchGameType", "") != "") {
		NewGameType = Request.GetVariable("GameTypeSelect");
		NewClass = class<DeathMatchPlus>(DynamicLoadObject(NewGameType, class'Class'));

		ReloadExcludeMaps(ExcludeMaps, NewGameType);
//Disabled in order to load all maps.
//		ReloadIncludeMaps(ExcludeMaps, IncludeMaps, NewGameType);

		Response.Subst("GameTypeButton", "");
		Response.Subst("MapButton", "<input type=\"submit\" name=\"SwitchGameTypeAndMap\" value=\"Switch\">");
		Response.Subst("GameTypeSelect", NewClass.default.GameName$"<input type=\"hidden\" name=\"GameTypeSelect\" value=\""$NewGameType$"\">");
		Response.Subst("MapSelect", GenerateMapListSelect(ExcludeMaps));
		Response.Subst("PostAction", CurrentGamePage);
		Response.Subst("PugId", CurrentPugId());
		IncludeUHTM(Response,CurrentGamePage$".uhtm");
	}
	else if (Request.GetVariable("SwitchMap", "") != "") {
		if (RejectBadPugId(Request, Response))
			return;
		Level.ServerTravel(Request.GetVariable("MapSelect")$"?game="$Level.Game.Class$"?mutator="$UsedMutators()$PugIdOption(Request), false);
		Response.Subst("Title", "Please Wait");
		Response.Subst("Message", "The server is now switching to map '"$Request.GetVariable("MapSelect")$"'.    Please allow 10-15 seconds while the server changes levels.");
		log("SWA: "$Request.UserName$"("$Request.ClientIP$") has switched map to '"$Request.GetVariable("MapSelect")$"'.");
		IncludeUHTM(Response,MessageUHTM);

	}
	else {
		ReloadExcludeMaps(ExcludeMaps, String(Level.Game.Class));
//Disabled in order to load all maps.
//		ReloadIncludeMaps(ExcludeMaps, IncludeMaps, String(Level.Game.Class));

		Response.Subst("MapButton", "<input type=\"submit\" name=\"SwitchMap\" value=\"Switch\">");
		if (Config.Privileges(Request.Username)>3 || (Config.Privileges(Request.Username)==2 && !bTournament) && Config.Privileges(Request.Username)!=0)
		{
			Response.Subst("GameTypeSelect", "<tr><td nowrap>Switch Game Type:</td><td nowrap><select name=\"GameTypeSelect\">"$GenerateGameTypeOptions(String(Level.Game.Class))$"</select></td>");
			Response.Subst("GameTypeButton", "<td width=\"1%%\"><input type=\"submit\" name=\"SwitchGameType\" value=\"Switch\"></td>");
		}
		Response.Subst("MapSelect", GenerateMapListSelect(ExcludeMaps, Left(string(Level), InStr(string(Level), "."))$".unr") );		Response.Subst("PostAction", CurrentGamePage);
		Response.Subst("PugId", CurrentPugId());
		IncludeUHTM(Response,CurrentGamePage$".uhtm");
	}
}

function QueryCurrentConsole(SWARequest Request, SWAResponse Response)
{
	local String SendStr, OutStr;

	SendStr = Request.GetVariable("SendText", "");
	if (SendStr != "")
	{
		if (Left(SendStr, 4) ~= "say ")
		{
				Spectator2.BroadcastMessage(Request.UserName$"(Web): "$Mid(SendStr, 4));
				log("SWA: "$Request.UserName$"("$Request.ClientIP$") has sent a message to server's console('"$Mid(SendStr, 4)$"').");
				Spectator2.LastMessageWindow = Level.TimeSeconds - 20;
		}
		else if(Left(SendStr, 7) ~= "mutate " && Config.Privileges(Request.Username)>3)
		{
				Spectator.ServerMutate(Mid(SendStr, 7));
				log("SWA: "$Request.UserName$"("$Request.ClientIP$") has used a mutate command('"$Mid(SendStr, 7)$"').");
		}
		else if(Left(SendStr, 6) ~= "admin " && Config.Privileges(Request.Username)==5)
		{
				OutStr = Level.ConsoleCommand(SendStr);
				if (OutStr != "")
					Spectator.AddMessage(None, OutStr, 'Console');
				log("SWA: "$Request.UserName$"("$Request.ClientIP$") has used a command('"$SendStr$"').");
		}
		else
		{
			if (Config.Privileges(Request.Username)==5)
			{
				OutStr = Level.ConsoleCommand(SendStr);
				if (OutStr != "")
					Spectator.AddMessage(None, OutStr, 'Console');
				log("SWA: "$Request.UserName$"("$Request.ClientIP$") has used a command('"$SendStr$"').");
			}
		}
	}

	Response.Subst("LogURI", CurrentConsoleLogPage);
	Response.Subst("SayURI", CurrentConsoleSendPage);
	IncludeUHTM(Response,CurrentConsolePage$".uhtm");
}

function QueryCurrentConsoleLog(SWARequest Request, SWAResponse Response)
{
	local ListItem TempItem;
	local String LogSubst, LogStr;
	local int i;

	for (TempItem = Spectator.MessageList; TempItem != None; TempItem = TempItem.Next)
	{
		if(TempItem.Data!="")
			LogSubst = LogSubst$"&gt; "$FixHTML(TempItem.Data)$"<br>";
	}

	Response.Subst("LogText", LogSubst);
	IncludeUHTM(Response,CurrentConsoleLogPage$".uhtm");
}

function QueryCurrentConsoleSend(SWARequest Request, SWAResponse Response)
{
	Response.Subst("DefaultSendText", DefaultSendText);
	Response.Subst("PostAction", CurrentConsolePage);
	IncludeUHTM(Response,CurrentConsoleSendPage$".uhtm");
}

function QueryRestartPage(SWARequest Request, SWAResponse Response)
{
	Level.ServerTravel(Left(string(Level), InStr(string(Level), "."))$".unr"$"?game="$Level.Game.Class$"?mutator="$UsedMutators(), false);
	Response.Subst("Title", "Please Wait");
	Response.Subst("Message", "The server is now restarting the current map.  Please allow 10-15 seconds while the server changes levels.");
	log("SWA: "$Request.UserName$"("$Request.ClientIP$") has restarted the current map !");
	IncludeUHTM(Response,MessageUHTM);
}

function QueryCurrentMutators(SWARequest Request, SWAResponse Response)
{
	local ListItem TempItem;
	local int Count, i;

	if (Request.GetVariable("AddMutator", "") != "")
	{
		Count = Request.GetVariableCount("ExcludeMutatorsSelect");
		for (i=0; i<Count; i++)
		{
			if (ExcludeMutators != None)
			{
				TempItem = ExcludeMutators.DeleteElement(ExcludeMutators, Request.GetVariableNumber("ExcludeMutatorsSelect", i));
				if (TempItem != None)
				{
					TempItem.bJustMoved = true;
					if (IncludeMutators == None)
						IncludeMutators = TempItem;
					else
						IncludeMutators.AddElement(TempItem);
				}
				else
					Log("SWA: Exclude mutator not found: "$Request.GetVariableNumber("ExcludeMutatorsSelect", i));
			}
		}
	}
	else if (Request.GetVariable("DelMutator", "") != "") {
		Count = Request.GetVariableCount("IncludeMutatorsSelect");
		for (i=0; i<Count; i++)
		{
			if (IncludeMutators != None)
			{
				TempItem = IncludeMutators.DeleteElement(IncludeMutators, Request.GetVariableNumber("IncludeMutatorsSelect", i));
				if (TempItem != None)
				{
					TempItem.bJustMoved = true;
					if (ExcludeMutators == None)
						ExcludeMutators = TempItem;
					else
						ExcludeMutators.AddSortedElement(ExcludeMutators, TempItem);
				}
				else
					Log("SWA: Include mutator not found: "$Request.GetVariableNumber("IncludeMutatorsSelect", i));
			}
		}
	}
	else if (Request.GetVariable("AddAllMutators", "") != "")
	{
		while (ExcludeMutators != None)
		{
			TempItem = ExcludeMutators.DeleteElement(ExcludeMutators);
			if (TempItem != None)
			{
				TempItem.bJustMoved = true;
				if (IncludeMutators == None)
					IncludeMutators = TempItem;
				else
					IncludeMutators.AddElement(TempItem);
			}
		}
	}
	else if (Request.GetVariable("DelAllMutators", "") != "")
	{
		while (IncludeMutators != None)
		{
			TempItem = IncludeMutators.DeleteElement(IncludeMutators);
			if (TempItem != None)
			{
				TempItem.bJustMoved = true;
				if (ExcludeMutators == None)
					ExcludeMutators = TempItem;
				else
					ExcludeMutators.AddSortedElement(ExcludeMutators, TempItem);
			}
		}
	}
	else if (Request.GetVariable("UpdateOther", "") != "")
		UpdateURLMutators(Request.GetVariable("OtherMutators"));

	Response.Subst("ExcludeMutatorsOptions", GenerateMutatorListSelect(ExcludeMutators));
	Response.Subst("IncludeMutatorsOptions", GenerateMutatorListSelect(IncludeMutators));
	Response.Subst("OtherMutators", URLMutators);

	Response.Subst("PostAction", CurrentMutatorsPage);
	IncludeUHTM(Response,CurrentMutatorsPage$".uhtm");
}

function QueryCurrentRules(SWARequest Request, SWAResponse Response)
{
	local String GamePassword, MaxPlayers, MaxSpectators, MuteSpectators;

	MaxPlayers = Level.ConsoleCommand("get engine.gameinfo MaxPlayers");
	MaxSpectators = Level.ConsoleCommand("get engine.gameinfo MaxSpectators");
	GamePassword = Level.ConsoleCommand("get engine.gameinfo GamePassword");
	MuteSpectators =Level.ConsoleCommand("get engine.gameinfo bMuteSpectators");

	if (Request.GetVariable("Apply", "") != "")
	{
		MaxPlayers = Request.GetVariable("MaxPlayers", "");
		MaxSpectators = Request.GetVariable("MaxSpectators", "");
		GamePassword = Request.GetVariable("GamePassword", "");
		MuteSpectators = Request.GetVariable("MuteSpectators", "false");
		Level.ConsoleCommand("set engine.gameinfo MaxPlayers "$MaxPlayers);
		Level.ConsoleCommand("set engine.gameinfo MaxSpectators "$MaxSpectators);
		Level.ConsoleCommand("set engine.gameinfo GamePassword "$GamePassword);
		Level.ConsoleCommand("set engine.gameinfo bMuteSpectators "$MuteSpectators);
		log("SWA: "$Request.UserName$"("$Request.ClientIP$") has changed CurrentRules to MaxPlayers="$MaxPlayers$", MaxSpectators="$MaxSpectators$", GamePassword="$GamePassword$", MuteSpectators="$MuteSpectators);
	}
	Response.Subst("GamePassword", GamePassword);
	Response.Subst("MaxPlayers", MaxPlayers);
	Response.Subst("MaxSpectators", MaxSpectators);
	if(MuteSpectators~="true")
	Response.Subst("MuteSpectators", " checked");
	else
	Response.Subst("MuteSpectators", "");

	Response.Subst("PostAction", CurrentRulesPage);
	IncludeUHTM(Response,CurrentRulesPage$".uhtm");
}

function QueryCurrentQuickSet(SWARequest Request, SWAResponse Response)
{
	local ListItem ExcludeMaps, IncludeMaps;
	local string NewGameType, GameType, GamePassword;
	local int ArrayNum;
	local class<GameInfo> GameClass;
	local String Map;

	if (Request.GetVariable("SwitchGameTypeAndMap", "") != "")
	{
		ArrayNum = int(Request.GetVariable("GameTypeSelect"));
		GameType = Config.SelElem(Config.QuickSetConf[ArrayNum], 3);
		GameClass = class<GameInfo>(DynamicLoadObject(GameType, class'Class'));
		if(Config.SelElem(Config.QuickSetConf[ArrayNum], 4)~="true")
			Level.ConsoleCommand("set "$Config.SelElem(Config.QuickSetConf[ArrayNum], 3)$" bTournament True");
		else if(Config.SelElem(Config.QuickSetConf[ArrayNum], 4)~="false" || Config.SelElem(Config.QuickSetConf[ArrayNum], 4)~="")
			Level.ConsoleCommand("set "$Config.SelElem(Config.QuickSetConf[ArrayNum], 3)$" bTournament False");
		Level.ConsoleCommand("set engine.gameinfo GamePassword "$Request.GetVariable("GamePassword"));

		class<DeathMatchPlus>(GameClass).Default.MaxPlayers = int(String(min(max(int(Request.GetVariable("PlayersSelect")), 0),32)));

		class<DeathMatchPlus>(GameClass).Default.MaxSpectators = int(String(max(int(Request.GetVariable("SpecSelect")), 0)));

		class<DeathMatchPlus>(GameClass).Default.bMultiWeaponStay = bool(Config.SelElem(Config.QuickSetConf[ArrayNum], 9));

		class<DeathMatchPlus>(GameClass).Default.bTournament = bool(Config.SelElem(Config.QuickSetConf[ArrayNum], 4));

		if (class<DeathMatchPlus>(GameClass) != None && class<Assault>(GameClass) == None)
    		if (class<TeamGamePlus>(GameClass) != None)
    			class<TeamGamePlus>(GameClass).Default.GoalTeamScore = float(String(max(int(Config.SelElem(Config.QuickSetConf[ArrayNum], 5)), 0)));
	    	else
    			class<DeathMatchPlus>(GameClass).Default.FragLimit = float(String(max(int(Config.SelElem(Config.QuickSetConf[ArrayNum], 5)), 0)));

		if(class<LastManStanding>(GameClass) == None){
			class<DeathMatchPlus>(GameClass).Default.TimeLimit = float(String(max(int(Config.SelElem(Config.QuickSetConf[ArrayNum], 6)), 0)));
			class<DeathMatchPlus>(GameClass).Default.bForceRespawn = bool(Config.SelElem(Config.QuickSetConf[ArrayNum], 8));
			}

		if(class<TeamGamePlus>(GameClass) != None && !ClassIsChildOf( GameClass, class'CTFGame' ) && !ClassIsChildOf( GameClass, class'Assault' ) )
			class<TeamGamePlus>(GameClass).Default.MaxTeams = Min(Max(int(Config.SelElem(Config.QuickSetConf[ArrayNum], 11)), 2), 4);

		if (class<TeamGamePlus>(GameClass) != None){
   			class<TeamGamePlus>(GameClass).Default.FriendlyFireScale = float(String(min(max(int(Config.SelElem(Config.QuickSetConf[ArrayNum], 10)), 0), 100)))/100.0;
			class<TeamGamePlus>(GameClass).Default.bPlayersBalanceTeams = bool(Config.SelElem(Config.QuickSetConf[ArrayNum], 7));}

		switch (Config.SelElem(Config.QuickSetConf[ArrayNum], 12)) {
		case "0":
			class<DeathMatchPlus>(GameClass).Default.bMegaSpeed = false;
			class<DeathMatchPlus>(GameClass).Default.bHardCoreMode = false;
			break;
		case "1":
			class<DeathMatchPlus>(GameClass).Default.bMegaSpeed = false;
			class<DeathMatchPlus>(GameClass).Default.bHardCoreMode = true;
			break;
		case "2":
			class<DeathMatchPlus>(GameClass).Default.bMegaSpeed = true;
			class<DeathMatchPlus>(GameClass).Default.bHardCoreMode = true;
			break;
			}

		class<DeathMatchPlus>(GameClass).Default.GameSpeed = min(max(int(Config.SelElem(Config.QuickSetConf[ArrayNum], 13)), 10), 200) / 100.0;

		class<DeathMatchPlus>(GameClass).Default.AirControl = min(max(int(Config.SelElem(Config.QuickSetConf[ArrayNum], 14)), 0), 100) / 100.0;

		class<DeathMatchPlus>(GameClass).Default.bUseTranslocator = bool(Config.SelElem(Config.QuickSetConf[ArrayNum], 15));


		GameClass.Static.StaticSaveConfig();

		if(ArrayNum==0 || Config.SelElem(Config.QuickSetConf[ArrayNum], 18)~="True")
		{
			Level.ConsoleCommand("set engine.gameinfo MaxPlayers "$Config.SelElem(Config.QuickSetConf[ArrayNum], 16));
			Level.ConsoleCommand("set engine.gameinfo MaxSpectators "$Config.SelElem(Config.QuickSetConf[ArrayNum], 17));
		}
		if(ArrayNum==0)
			Level.ConsoleCommand("set engine.gameinfo GamePassword");
		Map=Request.GetVariable("MapSelect");
		Level.ServerTravel(Map$"?game="$GameType$"?mutator="$Config.SelElem(Config.QuickSetConf[ArrayNum], 2)$"?PugId=", false); // clears any previous PUG id
		Response.Subst("Title", "Please Wait");
		Response.Subst("Message", "The server is now switching to map '"$Map$"' and custom set game type to '"$Config.SelElem(Config.QuickSetConf[ArrayNum], 1)$"'.  Please allow 10-15 seconds while the server changes levels.");
		log("SWA: "$Request.UserName$"("$Request.ClientIP$") has switched to a QuickSet Mode '"$Config.SelElem(Config.QuickSetConf[ArrayNum], 1)$"'.");
		IncludeUHTM(Response,MessageUHTM);
	}
	else if (Request.GetVariable("SwitchGameType", "") != "" ) {

		ArrayNum = int(Request.GetVariable("GameTypeSelect"));
		ReloadExcludeMaps(ExcludeMaps, Config.SelElem(Config.QuickSetConf[ArrayNum], 3));

		if(GenerateMapListSelect(ExcludeMaps)!="<option value=\"\">*** None ***</option>")
		{
			Response.Subst("GameTypeButton", "");
			if(ArrayNum == 0)
				Response.Subst("RestartButton", "<input type=\"submit\" name=\"SwitchGameTypeAndMap\" value=\"Set and Restart\">");
			else if(Config.SelElem(Config.QuickSetConf[ArrayNum], 18)~="true")
				//that's not really a map select button but that was easier this way :)
				//go directly to the password part
				Response.Subst("MapButton", "<input type=\"submit\" name=\"Password\" value=\"Next\">");
			else
				Response.Subst("MapButton", "<input type=\"submit\" name=\"Players\" value=\"Next\">");
			Response.Subst("GameTypeSelect", Config.SelElem(Config.QuickSetConf[ArrayNum], 1)$"<input type=\"hidden\" name=\"GameTypeSelect\" value=\""$ArrayNum$"\">");
			Response.Subst("MapSelect", "<td nowrap width=\"50\">Map:</td><td><select name=\"MapSelect\">"$GenerateMapListSelect(ExcludeMaps)$"</select></td>");
			Response.Subst("PostAction", CurrentQuickSetPage);
			IncludeUHTM(Response,CurrentQuickSetPage$".uhtm");
		}
		else
		{
			Response.Subst("Title", "Error");
			Response.Subst("Message", "GameType not properly set or there are no maps.");
			IncludeUHTM(Response,MessageUHTM);
		}
	}
	else if (Request.GetVariable("Players", "") != "") {
		ArrayNum = int(Request.GetVariable("GameTypeSelect"));
		Response.Subst("GameTypeButton", "");
		Response.Subst("MapButton", "");
		Response.Subst("GameTypeSelect", Config.SelElem(Config.QuickSetConf[ArrayNum], 1)$"<input type=\"hidden\" name=\"GameTypeSelect\" value=\""$ArrayNum$"\">");
		Response.Subst("MapSelect", "<td nowrap width=\"50\">Map:</td><td nowrap>"$Left(Request.GetVariable("MapSelect"), Len(Request.GetVariable("MapSelect")) - 4)$"<input type=\"hidden\" name=\"MapSelect\" value=\""$Request.GetVariable("MapSelect")$"\"></td>");
		Response.Subst("PlayersButton", "<input type=\"submit\" name=\"Password\" value=\"Next\">");
		Response.Subst("PlayersSelect", "<td nowrap>Players/Spec:</td><td><input type=\"text\" name=\"PlayersSelect\" maxlength=\"2\" size=\"3\" value=\""$Level.ConsoleCommand("get engine.gameinfo MaxPlayers")$"\">");
		Response.Subst("SpecSelect", "<select name=\"SpecSelect\"><option value=\"0\">No Spec</option><option value=\"1\">1</option><option value=\"2\">2</option><option value=\"3\">3</option><option value=\"4\">4</option></select></td>");
		Response.Subst("PostAction", CurrentQuickSetPage);
		IncludeUHTM(Response,CurrentQuickSetPage$".uhtm");
	}
	else if (Request.GetVariable("Password", "") != "") {
		ArrayNum = int(Request.GetVariable("GameTypeSelect"));
		GamePassword = Level.ConsoleCommand("get engine.gameinfo GamePassword");
		Response.Subst("GameTypeButton", "");
		Response.Subst("MapButton", "");
		Response.Subst("GameTypeSelect", Config.SelElem(Config.QuickSetConf[ArrayNum], 1)$"<input type=\"hidden\" name=\"GameTypeSelect\" value=\""$ArrayNum$"\">");
		Response.Subst("MapSelect", "<td nowrap width=\"50\">Map:</td><td nowrap>"$Left(Request.GetVariable("MapSelect"), Len(Request.GetVariable("MapSelect")) - 4)$"<input type=\"hidden\" name=\"MapSelect\" value=\""$Request.GetVariable("MapSelect")$"\"></td>");
//		Response.Subst("MapSelect", "<td nowrap>Switch Map:</td><td><select name=\"MapSelect\">"$Request.GetVariable("MapSelect")$"<input type=\"hidden\" name=\"MapSelect\" value=\""$Request.GetVariable("MapSelect")$"\"></select></td>");
		Response.Subst("PlayersButton", "");
		//quick way to test if we were in the player set part
		if(Request.GetVariable("SpecSelect") != "")
		{
			Response.Subst("PlayersSelect", "<td nowrap width=\"50\">Players/Spec:</td><td>"$String(min(max(int(Request.GetVariable("PlayersSelect")), 0),32))$"<input type=\"hidden\" name=\"PlayersSelect\" value=\""$String(min(max(int(Request.GetVariable("PlayersSelect")), 0),32))$"\">");
			Response.Subst("SpecSelect", " - "$Request.GetVariable("SpecSelect")$"<input type=\"hidden\" name=\"SpecSelect\" value=\""$Request.GetVariable("SpecSelect")$"\"></td></td>");
		}
		Response.Subst("Password", "<td nowrap width=\"50\">Password</td><td><input type=\"text\" name=\"GamePassword\" size=\"25\" value=\""$GamePassword$"\"></td>");
		Response.Subst("PasswordButton", "<input type=\"submit\" name=\"Ready\" value=\"Next\">");
		Response.Subst("PostAction", CurrentQuickSetPage);
		IncludeUHTM(Response,CurrentQuickSetPage$".uhtm");
	}
	else if (Request.GetVariable("Ready", "") != "" ) {
		ArrayNum = int(Request.GetVariable("GameTypeSelect"));
		Response.Subst("GameTypeButton", "");
		Response.Subst("MapButton", "");
		Response.Subst("GameTypeSelect", Config.SelElem(Config.QuickSetConf[ArrayNum], 1)$"<input type=\"hidden\" name=\"GameTypeSelect\" value=\""$ArrayNum$"\">");
		Response.Subst("MapSelect", "<td nowrap width=\"50\">Map:</td><td nowrap>"$Left(Request.GetVariable("MapSelect"), Len(Request.GetVariable("MapSelect")) - 4)$"<input type=\"hidden\" name=\"MapSelect\" value=\""$Request.GetVariable("MapSelect")$"\"></td>");
		Response.Subst("PlayersButton", "");
		if(Request.GetVariable("SpecSelect") != "")
		{
			Response.Subst("PlayersSelect", "<td nowrap width=\"50\">Players/Spec:</td><td>"$String(min(max(int(Request.GetVariable("PlayersSelect")), 0),32))$"<input type=\"hidden\" name=\"PlayersSelect\" value=\""$String(min(max(int(Request.GetVariable("PlayersSelect")), 0),32))$"\">");
			Response.Subst("SpecSelect", " - "$Request.GetVariable("SpecSelect")$"<input type=\"hidden\" name=\"SpecSelect\" value=\""$Request.GetVariable("SpecSelect")$"\"></td></td>");
		}
		Response.Subst("Password", "<td nowrap width=\"50\">Password:</td><td>"$Request.GetVariable("GamePassword")$"<input type=\"hidden\" name=\"GamePassword\" value=\""$Request.GetVariable("GamePassword")$"\"></td>");
		Response.Subst("PasswordButton", "");
		Response.Subst("RestartButton", "<input type=\"submit\" name=\"SwitchGameTypeAndMap\" value=\"Set and Restart\">");
		Response.Subst("PostAction", CurrentQuickSetPage);
		IncludeUHTM(Response,CurrentQuickSetPage$".uhtm");
	}
	else if(GenerateQuickSetOptions()!=""){
//Disabled in order to load all maps.
//		ReloadIncludeMaps(ExcludeMaps, IncludeMaps, String(Level.Game.Class));

		Response.Subst("GameTypeButton", "<input type=\"submit\" name=\"SwitchGameType\" value=\"Switch\">");
		Response.Subst("MapButton", "");
		Response.Subst("GameTypeSelect", "<select name=\"GameTypeSelect\">"$GenerateQuickSetOptions()$"</select>");
		Response.Subst("MapSelect", "");
		Response.Subst("PostAction", CurrentQuickSetPage);
		IncludeUHTM(Response,CurrentQuickSetPage$".uhtm");
	}
	else
		Response.SendText("ERROR: No QuickSet Options are set !.");
}

function QueryCurrentMvrControl(SWARequest Request, SWAResponse Response)
{
	local String Status, MuteString, PubComsString;

	if (Request.GetVariable("Start", "") != "")
		Spectator.ServerMutate("mvr start", True);
	else if(Request.GetVariable("Stop", "") != "")
		Spectator.ServerMutate("mvr stop", True);
	else if(Request.GetVariable("Restart", "") != "")
		Spectator.ServerMutate("mvr restart", True);
	else if(Request.GetVariable("MuteOutPut", "") != "")
		Spectator.ServerMutate("mvr muteoutput", True);
	else if(Request.GetVariable("PubComs", "") != "")
		Spectator.ServerMutate("mvr pubcoms", True);
	else if(Request.GetVariable("Apply", "") != "")
	{
		if(class<TeamGamePlus>(Level.Game.class) != None)
		{
			Spectator.ServerMutate("mvr set TeamRed "$Request.GetVariable("TeamRed"), True);
			Spectator.ServerMutate("mvr set TeamBlue "$Request.GetVariable("TeamBlue"), True);
			if(!ClassIsChildOf( Level.Game.Class, class'CTFGame' ) && !ClassIsChildOf( Level.Game.Class, class'Assault' ))
			{
				if(class<TeamGamePlus>(Level.Game.class).default.MaxTeams>2)
					Spectator.ServerMutate("mvr set TeamGreen "$Request.GetVariable("TeamGreen"), True);

				if(class<TeamGamePlus>(Level.Game.class).default.MaxTeams>3)
					Spectator.ServerMutate("mvr set TeamGold "$Request.GetVariable("TeamGold"), True);
			}
		}
	}
	else if(Request.GetVariable("Reset", "") != "")
	{
		Spectator.ServerMutate("mvr set TeamRed Red Team", True);
		Spectator.ServerMutate("mvr set TeamBlue Blue Team", True);
		Spectator.ServerMutate("mvr set TeamGreen Green Team", True);
		Spectator.ServerMutate("mvr set TeamGold Gold Team", True);
	}

	Status=Spectator.ServerMutate("mvr status", True);
	if(Status=="")
		Status="Not responding";
	if(Spectator.ServerMutate("mvr mutestatus", True) == "1")
		MuteString="UnMute";
	else
		MuteString="Mute";
	if(Spectator.ServerMutate("mvr pubcomsstatus", True) == "1")
		PubComsString="Disable";
	else
		PubComsString="Enable";

	if(class<TeamGamePlus>(Level.Game.class) != None)
	{
		Response.Subst("TeamRed", "<tr><td>Name of Team Red</td><td><input type=\"text\" name=\"teamRed\" size=\"20\" value=\""$Spectator.ServerMutate("mvr get TeamRed", True)$"\"></td></tr>");
		Response.Subst("TeamBlue", "<tr><td>Name of Team Blue</td><td><input type=\"text\" name=\"teamBlue\" size=\"20\" value=\""$Spectator.ServerMutate("mvr get TeamBlue", True)$"\"></td></tr>");
		if(!ClassIsChildOf( Level.Game.Class, class'CTFGame' ) && !ClassIsChildOf( Level.Game.Class, class'Assault' ))
		{
			if(class<TeamGamePlus>(Level.Game.class).default.MaxTeams>2)
				Response.Subst("TeamGreen","<tr><td>Name of Team Green</td><td><input type=\"text\" name=\"teamGreen\" size=\"20\" value=\""$Spectator.ServerMutate("mvr get TeamGreen", True)$"\"></td></tr>");

			if(class<TeamGamePlus>(Level.Game.class).default.MaxTeams>3)
				Response.Subst("TeamGold", "<tr><td>Name of Team Gold</td><td><input type=\"text\" name=\"teamGold\" size=\"20\" value=\""$Spectator.ServerMutate("mvr get TeamGold", True)$"\"></td></tr>");
		}
	}
	Response.Subst("MuteString", MuteString);
	Response.Subst("PubComsString", PubComsString);
	Response.Subst("Status", Status);
	Response.Subst("PostAction", CurrentMvrControlPage);
	IncludeUHTM(Response,CurrentMvrControlPage$".uhtm");
}

//*****************************************************************************
function QueryDefaults(SWARequest Request, SWAResponse Response)
{
	local String GameType, PageStr;

	// if no gametype specified use the first one in the list
	GameType = Request.GetVariable("GameType", String(Level.Game.Class));

	// if no page specified, use the first one
	PageStr = Request.GetVariable("Page", BlankPage);

	Response.Subst("IndexURI", 	DefaultsMenuPage$"?GameType="$GameType$"&Page="$PageStr);
	Response.Subst("MainURI", 	PageStr$"?GameType="$GameType);

	IncludeUHTM(Response,DefaultsPage$".uhtm");
	Response.ClearSubst();
}

function QueryDefaultsMenu(SWARequest Request, SWAResponse Response)
{
	local String GameType, Page, TempStr, MapsClass, RulesClass, SettingsClass, BotsClass, IPPolicyClass, RestartClass, PasswordClass,OPBanListClass, EditUTListClass, EditOPListClass, DynaListClass, EditDynaListClass;

	BanPage = 0;
	GameType = Request.GetVariable("GameType");
	Page = Request.GetVariable("Page");

	if (GameType == "")
		GameType = String(Level.Game.Class);

	if (Request.GetVariable("GameTypeSet", "") != "")
	{
		TempStr = Request.GetVariable("GameTypeSelect", GameType);
		if (!(TempStr ~= GameType))
			GameType = TempStr;
	}

	// set post action
	Response.Subst("PostAction", DefaultsPage);


	// set currently used gametype
	Response.Subst("GameType", GameType);

	// set currently active page
	Response.Subst("Page", Page);

	// set background colors
	Response.Subst("DefaultClass", DefaultClass);	// for unused tabs

	MapsClass=DefaultClass;
	RulesClass=DefaultClass;
	SettingsClass=DefaultClass;
	BotsClass=DefaultClass;
	IPPolicyClass=DefaultClass;
	RestartClass=DefaultClass;
	PasswordClass=DefaultClass;
	EditUTListClass=DefaultClass;
	OPBanListClass=DefaultClass;
	EditOPListClass=DefaultClass;
	DynaListClass=DefaultClass;
	EditDynaListClass=DefaultClass;

	switch(Page) {
	case DefaultsMapsPage:
		MapsClass=HighlightedClass; break;
	case DefaultsRulesPage:
		RulesClass=HighlightedClass; break;
	case DefaultsSettingsPage:
		SettingsClass=HighlightedClass; break;
	case DefaultsBotsPage:
		BotsClass=HighlightedClass; break;
	case DefaultsIPPolicyPage:
		IPPolicyClass=HighlightedClass; break;
	case DefaultsChangePasswordPage:
		PasswordClass=HighlightedClass; break;
	case DefaultsRestartPage:
		RestartClass=HighlightedClass; break;
	case EditUTList:
		EditUTListClass=HighlightedClass; break;
	case OPBanList:
		OPBanListClass=HighlightedClass; break;
	case EditOPList:
		EditOPListClass=HighlightedClass; break;
	case DynaList:
		DynaListClass=HighlightedClass; break;
	case EditDynaList:
		EditDynaListClass=HighlightedClass; break;
	}

	// Set URIs
	if (Config.Privileges(Request.Username)>3)
	{
		Response.Subst("GameTypeSel", 	"<tr align=\"left\"><td nowrap><font color=\"#FFFFFF\">Game Type:</font></td><td align=\"right\"><input type=\"submit\" name=\"GameTypeSet\" value=\"Select\"></td></tr><tr><td colspan=\"2\"><select name=\"GameType\">"$GenerateGameTypeOptions(GameType)$"</select></td></tr>");
		Response.Subst("Maps", 		"<tr><td colspan=\"2\" class=\""$MapsClass$"\"><a href=\""$DefaultsPage$"?GameType="$GameType$"&Page="$DefaultsMapsPage$"\" target=\"_parent\">Map List</a></td></tr>");
		Response.Subst("Rules", 	"<tr><td colspan=\"2\" class=\""$RulesClass$"\"><a href=\""$DefaultsPage$"?GameType="$GameType$"&Page="$DefaultsRulesPage$"\" target=\"_parent\">Rules</a></td></tr>");
		Response.Subst("Settings", 	"<tr><td colspan=\"2\" class=\""$SettingsClass$"\"><a href=\""$DefaultsPage$"?GameType="$GameType$"&Page="$DefaultsSettingsPage$"\" target=\"_parent\">Settings</a></td></tr>");
		Response.Subst("Bots", 		"<tr><td colspan=\"2\" class=\""$BotsClass$"\"><a href=\""$DefaultsPage$"?GameType="$GameType$"&Page="$DefaultsBotsPage$"\" target=\"_parent\">Bots</td></tr><tr><td colspan=\"2\">&nbsp;</td></tr>");
		Response.Subst("Restart", 	"<tr><td colspan=\"2\">&nbsp;</td></tr><tr><td colspan=\"2\" class=\""$RestartClass$"\"><a href=\""$DefaultsPage$"?GameType="$GameType$"&Page="$DefaultsRestartPage$"\" target=\"_parent\">Restart Level</a></td></tr>");
	}

	if(Config.Privileges(Request.Username)>2 || (Config.Privileges(Request.Username)<3 && !bTournament && Config.Privileges(Request.Username)!=0))
		Response.Subst("IPPolicy", 	"<tr><td colspan=\"2\" class=\""$IPPolicyClass$"\"><a href=\""$DefaultsPage$"?GameType="$GameType$"&Page="$DefaultsIPPolicyPage$"\" target=\"_parent\">IP Policy</a></td></tr>");

	Response.Subst("Password", 	"<tr><td colspan=\"2\" class=\""$PasswordClass$"\"><a href=\""$DefaultsPage$"?GameType="$GameType$"&Page="$DefaultsChangePasswordPage$"\" target=\"_parent\">Change Password</a></td></tr>");

	if (opmain != none && (Config.Privileges(Request.Username)>2 || (Config.Privileges(Request.Username)<3 && !bTournament && Config.Privileges(Request.Username)!=0)))
	{
		Response.Subst("EditUTList",	"<tr align=\"left\"><td><font color=\"#FFFFFF\">Mass Edit:</font></td><tr><td colspan=\"2\" class=\""$EditUTListClass$"\"><a href=\""$DefaultsPage$"?GameType="$GameType$"&Page="$EditUTList$"\" target=\"_parent\">UT Policy</a></td></tr>");
		Response.Subst("OPBanList",	"<tr><td colspan=\"2\" class=\""$OPBanListClass$"\"><a href=\""$DefaultsPage$"?GameType="$GameType$"&Page="$OPBanList$"\" target=\"_parent\">OPBan Policy</a></td></tr>");
		Response.Subst("EditOPList",	"<tr><td colspan=\"2\" class=\""$EditOPListClass$"\"><a href=\""$DefaultsPage$"?GameType="$GameType$"&Page="$EditOPList$"\" target=\"_parent\">OPBan Policy</a></td></tr>");
		Response.Subst("DynaList",	"<tr><td colspan=\"2\" class=\""$DynaListClass$"\"><a href=\""$DefaultsPage$"?GameType="$GameType$"&Page="$DynaList$"\" target=\"_parent\">Dynamic Policy</a></td></tr>");
		Response.Subst("EditDynaList",	"<tr><td colspan=\"2\" class=\""$EditDynaListClass$"\"><a href=\""$DefaultsPage$"?GameType="$GameType$"&Page="$EditDynaList$"\" target=\"_parent\">Dynamic Policy</a></td></tr><tr><td colspan=\"2\">&nbsp;</td></tr>");
	}

	IncludeUHTM(Response,DefaultsMenuPage$".uhtm");
	Response.ClearSubst();
}

function QueryDefaultsMaps(SWARequest Request, SWAResponse Response)
{
	local String GameType, MapListType;
	local ListItem ExcludeMaps, IncludeMaps, TempItem;
	local int i, Count, MoveCount;

	// load saved entries from the page
	GameType = Request.GetVariable("GameType");	// provided by index page
	MapListType = Request.GetVariable("MapListType", "Custom");

	ReloadExcludeMaps(ExcludeMaps, GameType);
	ReloadIncludeMaps(ExcludeMaps, IncludeMaps, GameType);


	if (Request.GetVariable("MapListSet", "") != "") {
		MapListType = Request.GetVariable("MapListSelect", "Custom");
		if (MapListType != "Custom")
		{
			ApplyMapList(ExcludeMaps, IncludeMaps, GameType, MapListType);

			UpdateDefaultMaps(GameType, IncludeMaps);
		}
	}
	else if (Request.GetVariable("AddMap", "") != "") {
		Count = Request.GetVariableCount("ExcludeMapsSelect");
		for (i=0; i<Count; i++)
		{
			if (ExcludeMaps != None)
			{
				TempItem = ExcludeMaps.DeleteElement(ExcludeMaps, Request.GetVariableNumber("ExcludeMapsSelect", i));
				if (TempItem != None)
				{
					TempItem.bJustMoved = true;
					if (IncludeMaps == None)
						IncludeMaps = TempItem;
					else
						IncludeMaps.AddElement(TempItem);
				}
				else
					Log("SWA: Exclude map not found: "$Request.GetVariableNumber("ExcludeMapsSelect", i));
			}
		}
		MapListType = "Custom";
		UpdateDefaultMaps(GameType, IncludeMaps);
	}
	else if (Request.GetVariable("DelMap", "") != "" && Request.GetVariableCount("IncludeMapsSelect") > 0) {
		Count = Request.GetVariableCount("IncludeMapsSelect");
		for (i=0; i<Count; i++)
		{
			if (IncludeMaps != None)
			{
				TempItem = IncludeMaps.DeleteElement(IncludeMaps, Request.GetVariableNumber("IncludeMapsSelect", i));
				if (TempItem != None)
				{
					TempItem.bJustMoved = true;
					if (ExcludeMaps == None)
						ExcludeMaps = TempItem;
					else
						ExcludeMaps.AddSortedElement(ExcludeMaps, TempItem);
				}
				else
					Log("SWA: Include map not found: "$Request.GetVariableNumber("IncludeMapsSelect", i));
			}
		}
		MapListType = "Custom";
		UpdateDefaultMaps(GameType, IncludeMaps);
	}
	else if (Request.GetVariable("AddAllMap", "") != "") {
		while (ExcludeMaps != None)
		{
			TempItem = ExcludeMaps.DeleteElement(ExcludeMaps);
			if (TempItem != None)
			{
				TempItem.bJustMoved = true;
				if (IncludeMaps == None)
					IncludeMaps = TempItem;
				else
					IncludeMaps.AddElement(TempItem);
			}
		}
		MapListType = "Custom";
		UpdateDefaultMaps(GameType, IncludeMaps);
	}
	else if (Request.GetVariable("DelAllMap", "") != "") {
		while (IncludeMaps != None)
		{
			TempItem = IncludeMaps.DeleteElement(IncludeMaps);
			if (TempItem != None)
			{
				TempItem.bJustMoved = true;
				if (ExcludeMaps == None)
					ExcludeMaps = TempItem;
				else
					ExcludeMaps.AddSortedElement(ExcludeMaps, TempItem);
			}
		}
		MapListType = "Custom";
		UpdateDefaultMaps(GameType, IncludeMaps);	// IncludeMaps should be None now.
	}
	else if (Request.GetVariable("MoveMap", "") != "") {
		MoveCount = int(Abs(float(Request.GetVariable("MoveMapCount"))));
		if (MoveCount != 0) {
			Count = Request.GetVariableCount("IncludeMapsSelect");
			if (Request.GetVariable("MoveMap") ~= "Down") {
				for (TempItem = IncludeMaps; TempItem.Next != None; TempItem = TempItem.Next);
				for (TempItem = TempItem; TempItem != None; TempItem = TempItem.Prev) {
					for (i=0; i<Count; i++) {
						if (TempItem.Data ~= Request.GetVariableNumber("IncludeMapsSelect", i)) {
							TempItem.bJustMoved = true;
							IncludeMaps.MoveElementDown(IncludeMaps, TempItem, MoveCount);
							break;
						}
					}
				}
			}
			else {
				for (TempItem = IncludeMaps; TempItem != None; TempItem = TempItem.Next) {
					for (i=0; i<Count; i++) {
						if (TempItem.Data ~= Request.GetVariableNumber("IncludeMapsSelect", i)) {
							TempItem.bJustMoved = true;
							IncludeMaps.MoveElementUp(IncludeMaps, TempItem, MoveCount);
							break;
						}
					}
				}
			}

			UpdateDefaultMaps(GameType, IncludeMaps);
		}
	}

	// Start output here

	Response.Subst("MapListType", MapListType);

	// Generate maplist options
	Response.Subst("MapListOptions", GenerateMapListOptions(GameType, MapListType));

	// Generate map selects
	Response.Subst("ExcludeMapsOptions", GenerateMapListSelect(ExcludeMaps));
	Response.Subst("IncludeMapsOptions", GenerateMapListSelect(IncludeMaps));

	Response.Subst("PostAction", DefaultsMapsPage);
	Response.Subst("GameType", GameType);
	IncludeUHTM(Response,DefaultsMapsPage$".uhtm");
	Response.ClearSubst();
}

function QueryDefaultsRules(SWARequest Request, SWAResponse Response)
{
	local String GameType, FragName, FragLimit, TimeLimit, MaxTeams, FriendlyFire, PlayersBalanceTeams, ForceRespawn;
	local String MaxPlayers, MaxSpectators, WeaponsStay, Tournament;
	local class<GameInfo> GameClass;

	GameType = Request.GetVariable("GameType", GameTypeList.Data);
	GameClass = class<GameInfo>(DynamicLoadObject(GameType, class'Class'));

	MaxPlayers = Request.GetVariable("MaxPlayers", String(class<DeathMatchPlus>(GameClass).Default.MaxPlayers));
	MaxPlayers = String(max(int(MaxPlayers), 0));
	class<DeathMatchPlus>(GameClass).Default.MaxPlayers = int(MaxPlayers);
	Response.Subst("MaxPlayers", MaxPlayers);

	MaxSpectators = Request.GetVariable("MaxSpectators", String(class<DeathMatchPlus>(GameClass).Default.MaxSpectators));
	MaxSpectators = String(max(int(MaxSpectators), 0));
	class<DeathMatchPlus>(GameClass).Default.MaxSpectators = int(MaxSpectators);
	Response.Subst("MaxSpectators", MaxSpectators);

	WeaponsStay = String(class<DeathMatchPlus>(GameClass).Default.bMultiWeaponStay);
	Tournament = String(class<DeathMatchPlus>(GameClass).Default.bTournament);
	if(	class<TeamGamePlus>(GameClass) != None )
		PlayersBalanceTeams = String(class<TeamGamePlus>(GameClass).Default.bPlayersBalanceTeams);

	if(	class<LastManStanding>(GameClass) == None )
		ForceRespawn = String(class<DeathMatchPlus>(GameClass).Default.bForceRespawn);

	if (Request.GetVariable("Apply", "") != "")
	{
		if(	class<TeamGamePlus>(GameClass) != None )
		{
			PlayersBalanceTeams = Request.GetVariable("PlayersBalanceTeams", "false");
			class<TeamGamePlus>(GameClass).Default.bPlayersBalanceTeams = PlayersBalanceTeams ~= "true";
		}
		if(	class<LastManStanding>(GameClass) == None )
		{
			ForceRespawn = Request.GetVariable("ForceRespawn", "false");
			class<DeathMatchPlus>(GameClass).Default.bForceRespawn = bool(ForceRespawn);
		}
		WeaponsStay = Request.GetVariable("WeaponsStay", "false");
		class<DeathMatchPlus>(GameClass).Default.bMultiWeaponStay = bool(WeaponsStay);
		Tournament = Request.GetVariable("Tournament", "false");
		class<DeathMatchPlus>(GameClass).Default.bTournament = bool(Tournament);
	}

	if (WeaponsStay ~= "true") {
		Response.Subst("WeaponsStay", " checked");
	}
	if (Tournament ~= "true") {
		Response.Subst("Tournament", " checked");
	}
	if(	class<LastManStanding>(GameClass) == None )
	{
		if (ForceRespawn ~= "true")
			ForceRespawn = " checked";
		else
			ForceRespawn = "";
		Response.Subst("ForceRespawnSubst", "<tr><td>Force Respawn</td><td width=\"1%\"><input type=\"checkbox\" name=\"ForceRespawn\" value=\"true\""$ForceRespawn$"></td></tr>");
	}

	if(	class<TeamGamePlus>(GameClass) != None )
	{
		if (PlayersBalanceTeams ~= "true")
			PlayersBalanceTeams = " checked";
		else
			PlayersBalanceTeams = "";
		Response.Subst("BalanceSubst", "<tr><td>Force Balanced Teams</td><td width=\"1%\"><input type=\"checkbox\" name=\"PlayersBalanceTeams\" value=\"true\""$PlayersBalanceTeams$"></td></tr>");
	}

	if (class<DeathMatchPlus>(GameClass) != None && class<Assault>(GameClass) == None) {
	    	if (class<TeamGamePlus>(GameClass) != None) {
    		FragLimit = Request.GetVariable("FragLimit", String(class<TeamGamePlus>(GameClass).Default.GoalTeamScore));
		FragLimit = String(max(int(FragLimit), 0));
		class<TeamGamePlus>(GameClass).Default.GoalTeamScore = float(FragLimit);
    		FragName = "Max Team Score";
    	}
    	else {
    		FragLimit = Request.GetVariable("FragLimit", String(class<DeathMatchPlus>(GameClass).Default.FragLimit));
    		FragLimit = String(max(int(FragLimit), 0));
    		class<DeathMatchPlus>(GameClass).Default.FragLimit = float(FragLimit);
    		FragName = "Frag Limit";
    	}

    	Response.Subst("FragSubst", "<tr><td>"$FragName$"</td><td width=\"1%\"><input type=\"text\" name=\"FragLimit\" maxlength=\"3\" size=\"3\" value=\""$FragLimit$"\"></td></tr>");

		if(class<LastManStanding>(GameClass) == None)
		{
    		TimeLimit = Request.GetVariable("TimeLimit", String(class<DeathMatchPlus>(GameClass).Default.TimeLimit));
    		TimeLimit = String(max(int(TimeLimit), 0));
			Response.Subst("TimeLimitSubst", "<tr><td>Time Limit</td><td width=\"1%\"><input type=\"text\" name=\"TimeLimit\" maxlength=\"3\" size=\"3\" value=\""$TimeLimit$"\"></td></tr>");
			class<DeathMatchPlus>(GameClass).Default.TimeLimit = float(TimeLimit);
		}
	}

	if(class<TeamGamePlus>(GameClass) != None && !ClassIsChildOf( GameClass, class'CTFGame' ) && !ClassIsChildOf( GameClass, class'Assault' ) ) {
   		MaxTeams = Request.GetVariable("MaxTeams", String(class<TeamGamePlus>(GameClass).Default.MaxTeams));
   		MaxTeams = String(max(int(MaxTeams), 0));
   		class<TeamGamePlus>(GameClass).Default.MaxTeams = Min(Max(int(MaxTeams), 2), 4);
		Response.Subst("TeamSubst", "<tr><td>Max Teams</td><td width=\"1%\"><input type=\"text\" name=\"MaxTeams\" maxlength=\"2\" size=\"2\" value="$MaxTeams$"></td><td></tr>");
	}

	if (class<TeamGamePlus>(GameClass) != None) {
   		FriendlyFire = Request.GetVariable("FriendlyFire", String(class<TeamGamePlus>(GameClass).Default.FriendlyFireScale * 100));
		FriendlyFire = String(min(max(int(FriendlyFire), 0), 100));
   		class<TeamGamePlus>(GameClass).Default.FriendlyFireScale = float(FriendlyFire)/100.0;
		Response.Subst("FriendlyFireSubst", "<tr><td>Friendly Fire: [0-100]%</td><td width=\"1%\"><input type=\"text\" name=\"FriendlyFire\" maxlength=\"3\" size=\"3\" value=\""$FriendlyFire$"\"></td></tr>");
    }

    Response.Subst("PostAction", DefaultsRulesPage);
   	Response.Subst("GameType", GameType);
    IncludeUHTM(Response,DefaultsRulesPage$".uhtm");
	Response.ClearSubst();

	GameClass.Static.StaticSaveConfig();
}

function QueryDefaultsSettings(SWARequest Request, SWAResponse Response)
{
	local String GameType, UseTranslocator, TickRate;
	local class<GameInfo> GameClass;
	local int GameStyle, GameSpeed, AirControl;

	GameType = Request.GetVariable("GameType", GameTypeList.Data);
	GameClass = class<GameInfo>(DynamicLoadObject(GameType, class'Class'));

	if(Config.bTickrateInSettings)
	{
		if(Level.ConsoleCommand("get UTMenu.UTServerSetupPage bLanPlay") ~= "true" )
			TickRate = Level.ConsoleCommand("get IpDrv.TcpNetDriver LanServerMaxTickRate");
		else
			TickRate = Level.ConsoleCommand("get IpDrv.TcpNetDriver NetServerMaxTickRate");
	}

	if (class<DeathMatchPlus>(GameClass).Default.bMegaSpeed == true)
		GameStyle=1;
	if (class<DeathMatchPlus>(GameClass).Default.bHardCoreMode == true)
		GameStyle+=1;

	switch (Request.GetVariable("GameStyle", String(GameStyle))) {
	case "0":
		class<DeathMatchPlus>(GameClass).Default.bMegaSpeed = false;
		class<DeathMatchPlus>(GameClass).Default.bHardCoreMode = false;
		Response.Subst("Normal", " selected"); break;
		break;
	case "1":
		class<DeathMatchPlus>(GameClass).Default.bMegaSpeed = false;
		class<DeathMatchPlus>(GameClass).Default.bHardCoreMode = true;
		Response.Subst("HardCore", " selected"); break;
	case "2":
		class<DeathMatchPlus>(GameClass).Default.bMegaSpeed = true;
		class<DeathMatchPlus>(GameClass).Default.bHardCoreMode = true;
		Response.Subst("Turbo", " selected"); break;
	}

	GameSpeed = class<DeathMatchPlus>(GameClass).Default.GameSpeed * 100.0;
	AirControl = class<DeathMatchPlus>(GameClass).Default.AirControl * 100.0;
	UseTranslocator = String(class<DeathMatchPlus>(GameClass).Default.bUseTranslocator);

	if (Request.GetVariable("Apply", "") != "") {

		if(Config.bTickRateInSettings)
			TickRate = String(min(max(int(Request.GetVariable("TickRate")), 10), 99));
		GameSpeed = min(max(int(Request.GetVariable("GameSpeed", String(GameSpeed))), 10), 200);
		class<DeathMatchPlus>(GameClass).Default.GameSpeed = GameSpeed / 100.0;

		AirControl = min(max(int(Request.GetVariable("AirControl", String(AirControl))), 0), 100);
		class<DeathMatchPlus>(GameClass).Default.AirControl = AirControl / 100.0;

		UseTranslocator = Request.GetVariable("UseTranslocator", "false");
		class<DeathMatchPlus>(GameClass).Default.bUseTranslocator = bool(UseTranslocator);

		GameClass.Static.StaticSaveConfig();

		Level.ConsoleCommand("set BotPack.DeathMatchPlus MinPlayers "$string(Min(Max(int(Request.GetVariable("MinPlayers", String(0))), 0), 16)));
		if(Config.bTickRateInSettings)
		{
			if(Level.ConsoleCommand("get UTMenu.UTServerSetupPage bLanPlay") ~= "true" )
				Level.ConsoleCommand("set IpDrv.TcpNetDriver LanServerMaxTickRate "$TickRate);
			else
				Level.ConsoleCommand("set IpDrv.TcpNetDriver NetServerMaxTickRate "$TickRate);
		}
	}

	Response.Subst("GameSpeed", String(GameSpeed));
	Response.Subst("AirControl", String(AirControl));
	if (UseTranslocator ~= "true")
		Response.Subst("UseTranslocator", " checked");
	if (Config.bTickrateInSettings)
		Response.Subst("Tickrate", "    <tr><td nowrap width=\"1%%\">TickRate</td><td><input type=\"text\" name=\"TickRate\" size=\"3\" maxlength=\"2\" value=\""$TickRate$"\"></td></tr>");
	Response.Subst("MinPlayers", string(DeathMatchPlus(Level.Game).MinPlayers));
	Response.Subst("PostAction", DefaultsSettingsPage);
	Response.Subst("GameType", GameType);
	IncludeUHTM(Response,DefaultsSettingsPage$".uhtm");
	Response.ClearSubst();
}

function QueryDefaultsBots(SWARequest Request, SWAResponse Response)
{
	local String GameType, AutoAdjustSkill, RandomOrder, BalanceTeams, DumbDown;
	local class<GameInfo> GameClass;
	local class<ChallengeBotInfo> BotConfig;
	local int BotDifficulty, MinPlayers;

	GameType = Request.GetVariable("GameType", GameTypeList.Data);
	GameClass = class<GameInfo>(DynamicLoadObject(GameType, class'Class'));
	BotConfig = class<DeathMatchPlus>(GameClass).Default.BotConfigType;

	if (Request.GetVariable("Apply", "") != "") {
		BotDifficulty = int(Request.GetVariable("BotDifficulty", String(BotDifficulty)));
		BotConfig.Default.Difficulty = BotDifficulty;

		MinPlayers = min(max(int(Request.GetVariable("MinPlayers", String(MinPlayers))), 0), 16);
		class<DeathMatchPlus>(GameClass).Default.MinPlayers = MinPlayers;

		AutoAdjustSkill = Request.GetVariable("AutoAdjustSkill", "false");
		BotConfig.Default.bAdjustSkill = bool(AutoAdjustSkill);

		RandomOrder = Request.GetVariable("RandomOrder", "false");
		BotConfig.Default.bRandomOrder = bool(RandomOrder);

		if (class<TeamGamePlus>(GameClass) != None) {
			BalanceTeams = Request.GetVariable("BalanceTeams", "false");
			class<TeamGamePlus>(GameClass).Default.bBalanceTeams = bool(BalanceTeams);

			if (class<Domination>(GameClass) != None) {
				DumbDown = Request.GetVariable("DumbDown", "true");
				class<Domination>(GameClass).Default.bDumbDown = bool(Dumbdown);
			}
		}
		BotConfig.Static.StaticSaveConfig();
		GameClass.Static.StaticSaveConfig();
	}

	BotDifficulty = BotConfig.Default.Difficulty;
	MinPlayers = class<DeathMatchPlus>(GameClass).Default.MinPlayers;
	AutoAdjustSkill = String(BotConfig.Default.bAdjustSkill);
	RandomOrder = String(BotConfig.Default.bRandomOrder);

	if (class<TeamGamePlus>(GameClass) != None)
		BalanceTeams = String(class<TeamGamePlus>(GameClass).Default.bBalanceTeams);

	if (class<Domination>(GameClass) != None)
		DumbDown = String(class<Domination>(GameClass).Default.bDumbDown);


	Response.Subst("BotDifficulty"$BotDifficulty, " selected");
	Response.Subst("MinPlayers", String(MinPlayers));

	if (AutoAdjustSkill ~= "true")
		Response.Subst("AutoAdjustSkill", " checked");
	if (RandomOrder ~= "true")
		Response.Subst("RandomOrder", " checked");

	if (class<TeamGamePlus>(GameClass) != None) {
		if (BalanceTeams ~= "true")
			BalanceTeams = " checked";
		else
			BalanceTeams = "";
		Response.Subst("BalanceSubst", "<tr><td>Bots Balance Teams</td><td width=\"1%\"><input type=\"checkbox\" name=\"BalanceTeams\" value=\"true\""$BalanceTeams$"></td></tr>");

		if (class<Domination>(GameClass) != None) {
			if (DumbDown ~= "false")
				DumbDown = " checked";
			else
				DumbDown = "";
			Response.Subst("DumbDownSubst", "<tr><td>Enhanced AI</td><td width=\"1%\"><input type=\"checkbox\" name=\"DumbDown\" value=\"false\""$DumbDown$"></td></tr>");
		}
	}
	Response.Subst("PostAction", DefaultsBotsPage);
	Response.Subst("GameType", GameType);
	IncludeUHTM(Response,DefaultsBotsPage$".uhtm");
	Response.ClearSubst();
}

function QueryDefaultsIPPolicy(SWARequest Request, SWAResponse Response)
{
	local int i, j;

	if(Request.GetVariable("Update") != "")
	{
		i = int(Request.GetVariable("PolicyNo", "-1"));
		if(i == -1)
			for(i = 0; i<50 && Level.Game.IPPolicies[i] != ""; i++);
		if(i < 50)
			Level.Game.IPPolicies[i] = Request.GetVariable("AcceptDeny")$","$Request.GetVariable("IPMask");
		Level.Game.SaveConfig();
	}

	if(Request.GetVariable("Delete") != "")
	{
		i = int(Request.GetVariable("PolicyNo", "-1"));

		if(i > 0)
		{
			for(i = i; i<49 && Level.Game.IPPolicies[i] != ""; i++)
				Level.Game.IPPolicies[i] = Level.Game.IPPolicies[i + 1];

			if(i == 49)
				Level.Game.IPPolicies[49] = "";
			Level.Game.SaveConfig();
		}
	}

	IncludeUHTM(Response,DefaultsIPPolicyPage$"-h.uhtm");
	for(i=0; i<50 && Level.Game.IPPolicies[i] != ""; i++)
	{
		j = InStr(Level.Game.IPPolicies[i], ",");
		if(Left(Level.Game.IPPolicies[i], j) ~= "DENY")
		{
			Response.Subst("AcceptCheck", "");
			Response.Subst("DenyCheck", "checked");
		}
		else
		{
			Response.Subst("AcceptCheck", "checked");
			Response.Subst("DenyCheck", "");
		}
		Response.Subst("IPMask", Mid(Level.Game.IPPolicies[i], j+1));
		Response.Subst("PostAction", DefaultsIPPolicyPage$"?PolicyNo="$string(i));
		IncludeUHTM(Response,DefaultsIPPolicyPage$"-d.uhtm", true);
	}
	Response.Subst("PostAction", DefaultsIPPolicyPage);
	IncludeUHTM(Response,DefaultsIPPolicyPage$"-f.uhtm", true);
}

function QueryDefaultsChangePassword(SWARequest Request, SWAResponse Response)
{
  local String NewPassword1;
  local String NewPassword2;

  if (Request.GetVariable("Apply", "") != "")
  {
    NewPassword1 = Request.GetVariable("NewPassword", "");
    NewPassword2 = Request.GetVariable("ConfNewPassword", "");

    if (NewPassword1 == "")
    {
      Response.Subst("Title", "Error");
      Response.Subst("Message", "Blank passwords are not allowed - please retry using a sensible password.");
      IncludeUHTM(Response,MessageUHTM);

    }
    else if (NewPassword1 != NewPassword2)
    {
      Response.Subst("Title", "Error");
      Response.Subst("Message", "Passwords do not match, please retry.");
      IncludeUHTM(Response,MessageUHTM);
    }
    else
    {
      Config.ChangePassword(Request.Username, NewPassword1, true);
      Response.Subst("Title", "Success");
      Response.Subst("Message", "Your password has changed. Please remember this the next time you connect to web admin!");
      IncludeUHTM(Response,MessageUHTM);
    }
  }
  else
  {
    Response.Subst("PostAction", DefaultsChangePasswordPage);
    Response.Subst("Username", Request.Username);
    IncludeUHTM(Response,DefaultsChangePasswordPage$".uhtm");
  }
}


function QuerySuperAdminWebAdmin(SWARequest Request, SWAResponse Response)
{
  local int i;
  local String temp;
  local String temp2;
  local String Password1;
  local String Password2;
  local String Username;

  if (Request.GetVariable("Add", "") != "")
  {
    IncludeUHTM(Response,SuperAdminWebAdminPage2$".uhtm");
  }
  else if (Request.GetVariable("Add2", "") != "")
  {
    Username = Request.GetVariable("Username", "");
    Password1 = Request.GetVariable("Password", "");
    Password2 = Request.GetVariable("ConfPassword", "");

    temp = "";
    if (UserName == "")
    {
      temp = "Please enter a username and try again.";
    }
    else if (Password1 == "")
    {
      temp = "Blank passwords are not allowed - please retry using a sensible password.";
    }
    else if (Password1 != Password2)
    {
      temp = "Passwords do not match, please retry.";
    }

    if (temp != "")
    {
      Response.Subst("Title", "Error");
      Response.Subst("Message", temp);
      IncludeUHTM(Response,MessageUHTM);
    }
    else
    {
      i = Config.AddUser(Username, Password1, int(Request.GetVariable("Priv")));

      if (i == 0)
      {
        temp2 = "Success";
        temp = "User has been successfully added.";
      }
      else if (i == 1)
      {
        temp2 = "Error";
        temp = "Username already exists.";
      }
      else
      {
        temp2 = "Error";
        temp = "You already have a maximum of 50 users defined.";
      }
      Response.Subst("Title", temp2);
      Response.Subst("Message", temp);
      IncludeUHTM(Response,MessageUHTM);
    }
  }
  else if (Request.GetVariable("Edit", "") != "")
  {
    if (Request.GetVariable("UserSelect", "") != "")
    {
	Username = Request.GetVariable("UserSelect", "");

      Response.Subst(string(Config.Privileges(UserName)), " checked");

      Response.Subst("Username", Username);
//      Response.Subst("Password", Config.GetPassword(Username));
//      Response.Subst("ConfPassword", Config.GetPassword(Username));


      IncludeUHTM(Response,SuperAdminWebAdminPage3$".uhtm");
    }
    else
    {
      Response.Subst("Title", "Error");
      Response.Subst("Message", "Please select a user to edit.");
      IncludeUHTM(Response,MessageUHTM);
    }
  }
  else if (Request.GetVariable("EditApply", "") != "")
  {
    // Check passwords
    Username = Request.GetVariable("Username", "");

    Password1 = Request.GetVariable("Password", "");
    Password2 = Request.GetVariable("ConfPassword", "");

    if (Password1 != Password2)
    {
      Response.Subst("Title", "Error");
      Response.Subst("Message", "Passwords do not match, please retry.");
      IncludeUHTM(Response,MessageUHTM);
    }
    else if(Password1 != "")
    {
      Config.ChangePassword(Username, Password1, true);

	Config.ChangePrivileges(UserName, int(Request.GetVariable("Priv")));
	Config.SaveConfig();

      Response.Subst("Title", "Success");
      Response.Subst("Message", "User settings have been modified.");
      IncludeUHTM(Response,MessageUHTM);
    }
  }
  else if (Request.GetVariable("Delete", "") != "")
  {
    if (Request.GetVariable("UserSelect", "") != "")
    {
      if (Config.DeleteUser(Request.GetVariable("UserSelect", "")) == 0)
      {
        temp2 = "Success";
        temp = "User deleted.";
      }
      else
      {
        temp2 = "Error";
        temp = "No such user exists.";
      }
      Response.Subst("Title", temp2);
      Response.Subst("Message", temp);
      IncludeUHTM(Response,MessageUHTM);
    }
    else
    {
      Response.Subst("Title", "Error");
      Response.Subst("Message", "Please select a user to delete.");
      IncludeUHTM(Response,MessageUHTM);
    }
  }
  else
  {
    temp = "<tr><td>Username</td></tr>";
    for (i=0;i<50;i++)
    {
    	if(Config.Userlist[i] != "")
    	{
			temp2 = Config.SelElem(Config.UserList[i], 1);
			temp = temp $ "<tr><td><input type=\"radio\" name=\"UserSelect\" value=\"" $ temp2 $ "\">" $ temp2$"</td><td></td></tr>";
		}
    }
    Response.Subst("UserList", Temp);

    IncludeUHTM(Response,SuperAdminWebAdminPage$".uhtm");
  }
}

/*function QuerySuperAdminWebAdminConfig(SWARequest Request, SWAResponse Response)
{
	Response.Subst("bEnabled", Level.ConsoleCommand("get UWeb.WebServer bEnabled");
	Response.Subst("MaxConnections", Level.ConsoleCommand("get UWeb.WebServer MaxConnections");
	Response.Subst("ListenPort", Level.ConsoleCommand("get UWeb.WebServer ListenPort");
	Response.Subst("AdminRealm", Config.AdminRealm);
	Response.Subst("ServerURL", Config.ServerURL);
}*/

//--------------------------------------------------------------------------------------------------------

function QuerySuperAdmin(SWARequest Request, SWAResponse Response)
{
	local String Page;

	// if no page specified, use the default
	Page = Request.GetVariable("Page", BlankPage);

	Response.Subst("IndexURI", 	SuperAdminMenuPage$"?Page="$Page);
	Response.Subst("MainURI", 	Page);

	IncludeUHTM(Response,SuperAdminPage$".uhtm");
	Response.ClearSubst();
}

function QuerySuperAdminMenu(SWARequest Request, SWAResponse Response)
{
	local String Page, OPBanOptionsClass, MvrConfigClass, ASCConfigClass;

	Page = Request.GetVariable("Page", SuperAdminPage);

	// set background colors
	Response.Subst("ServerClass",	DefaultClass);
	Response.Subst("WebAdminClass", DefaultClass);
	Response.Subst("RestartClass", DefaultClass);
	Response.Subst("QuickSetConfigClass", DefaultClass);
	OPBanOptionsClass=DefaultClass;
	MvrConfigClass=DefaultClass;
	ASCConfigClass=DefaultClass;

	switch(Page)
	{
	case SuperAdminServerPage:
		Response.Subst("ServerClass", HighlightedClass); break;
	case SuperAdminWebAdminPage:
		Response.Subst("WebAdminClass", HighlightedClass); break;
	case SuperAdminRestartPage:
		Response.Subst("RestartClass", HighlightedClass); break;
	case SuperAdminQuickSetConfigPage:
		Response.Subst("QuickSetConfigClass", HighlightedClass); break;
	case OPBanOptions:
		OPBanOptionsClass=HighlightedClass; break;
	case SuperAdminMvrConfigPage:
		MvrConfigClass=HighlightedClass; break;
	case SuperAdminASCConfigPage:
		ASCConfigClass=HighlightedClass; break;
	}

	// Set URIs
	Response.Subst("ServerURI", 	SuperAdminPage$"?Page="$SuperAdminServerPage);
	Response.Subst("WebAdminURI", 	SuperAdminPage$"?Page="$SuperAdminWebAdminPage);
	Response.Subst("RestartURI", 	SuperAdminPage$"?Page="$SuperAdminRestartPage);
	Response.Subst("QuickSetConfigURI", SuperAdminPage$"?Page="$SuperAdminQuickSetConfigPage);
	if (opmain!=none)
		Response.Subst("OPBanOptions",	"<tr><td colspan=\"2\" class=\""$OPBanOptionsClass$"\"><a href=\""$SuperAdminPage$"?Page="$OPBanOptions$"\" target=\"_parent\">OPBan Options</a></td></tr>");
	if(MVR2Enabled)
		Response.Subst("MvrConfig", "<tr><td class=\""$MvrConfigClass$"\"><a href=\""$SuperAdminPage$"?Page="$SuperAdminMvrConfigPage$"\" target=\"_parent\">Mvr Config</a></td>");
	if(ASCActor != None)
		Response.Subst("ASCConfig", "<tr><td class=\""$ASCConfigClass$"\"><a href=\""$SuperAdminPage$"?Page="$SuperAdminASCConfigPage$"\" target=\"_parent\">ASC Config</a></td>");

	IncludeUHTM(Response,SuperAdminMenuPage$".uhtm");
	Response.ClearSubst();
}

function QuerySuperAdminServer(SWARequest Request, SWAResponse Response)
{
	local String ServerName, AdminName, AdminEmail, MOTDLine1, MOTDLine2, MOTDLine3, MOTDLine4, GamePassword, AdminPassword;
	local bool bDoUplink, bWorldLog;
	local string Tickrate, MaxClientRate;

	ServerName = class'Engine.GameReplicationInfo'.default.ServerName;
	AdminName = class'Engine.GameReplicationInfo'.default.AdminName;
	AdminEmail = class'Engine.GameReplicationInfo'.default.AdminEmail;
	MOTDLine1 = class'Engine.GameReplicationInfo'.default.MOTDLine1;
	MOTDLine2 = class'Engine.GameReplicationInfo'.default.MOTDLine2;
	MOTDLine3 = class'Engine.GameReplicationInfo'.default.MOTDLine3;
	MOTDLine4 = class'Engine.GameReplicationInfo'.default.MOTDLine4;
	AdminPassword = Level.ConsoleCommand("get engine.gameinfo AdminPassword");
	GamePassword = Level.ConsoleCommand("get engine.gameinfo GamePassword");
	if(Level.ConsoleCommand("get UTMenu.UTServerSetupPage bLanPlay") ~= "true" )
		TickRate = Level.ConsoleCommand("get IpDrv.TcpNetDriver LanServerMaxTickRate");
	else
		TickRate = Level.ConsoleCommand("get IpDrv.TcpNetDriver NetServerMaxTickRate");

	MaxClientRate = Level.ConsoleCommand("get IpDrv.TcpNetDriver MaxClientRate");
	bDoUplink = class'UdpServerUplink'.default.DoUplink;
	bWorldLog = Level.Game.Default.bWorldLog;

	if (Request.GetVariable("Apply", "") != "")
	{
		ServerName = Request.GetVariable("ServerName", "");
		AdminName = Request.GetVariable("AdminName", "");
		AdminEmail = Request.GetVariable("AdminEmail", "");
		MOTDLine1 = Request.GetVariable("MOTDLine1", "");
		MOTDLine2 = Request.GetVariable("MOTDLine2", "");
		MOTDLine3 = Request.GetVariable("MOTDLine3", "");
		MOTDLine4 = Request.GetVariable("MOTDLine4", "");
		bDoUplink = bool(Request.GetVariable("DoUplink", "false"));
		bWorldLog = bool(Request.GetVariable("WorldLog", "false"));
		AdminPassword = Request.GetVariable("AdminPassword", "");
		GamePassword = Request.GetVariable("GamePassword", "");
		TickRate = String(min(max(int(Request.GetVariable("TickRate")), 10), 99));
		MaxClientRate = String(min(max(int(Request.GetVariable("MaxClientRate")), 1000), 30000));

		class'Engine.GameReplicationInfo'.Default.ServerName = ServerName;
		class'Engine.GameReplicationInfo'.Default.AdminName = AdminName;
		class'Engine.GameReplicationInfo'.Default.AdminEmail = AdminEmail;
		class'Engine.GameReplicationInfo'.Default.MOTDline1 = MOTDLine1;
		class'Engine.GameReplicationInfo'.Default.MOTDline2 = MOTDLine2;
		class'Engine.GameReplicationInfo'.Default.MOTDline3 = MOTDLine3;
		class'Engine.GameReplicationInfo'.Default.MOTDline4 = MOTDLine4;
		class'Engine.GameReplicationInfo'.Static.StaticSaveConfig();

		class'UdpServerUplink'.default.DoUplink = bDoUplink;
		class'UdpServerUplink'.Static.StaticSaveConfig();

		Level.Game.Default.bWorldLog = bWorldLog;
		Level.Game.Static.StaticSaveConfig();

		Level.ConsoleCommand("set engine.gameinfo GamePassword "$GamePassword);
		Level.ConsoleCommand("set engine.gameinfo AdminPassword "$AdminPassword);
		if(Level.ConsoleCommand("get UTMenu.UTServerSetupPage bLanPlay") ~= "true" )
			Level.ConsoleCommand("set IpDrv.TcpNetDriver LanServerMaxTickRate "$TickRate);
		else
			Level.ConsoleCommand("set IpDrv.TcpNetDriver NetServerMaxTickRate "$TickRate);
		Level.ConsoleCommand("set IpDrv.TcpNetDriver MaxClientRate "$MaxClientRate);
	}

	Response.Subst("ServerName", ServerName);
	Response.Subst("AdminName", AdminName);
	Response.Subst("AdminEmail", AdminEmail);
	Response.Subst("MOTDLine1", MOTDLine1);
	Response.Subst("MOTDLine2", MOTDLine2);
	Response.Subst("MOTDLine3", MOTDLine3);
	Response.Subst("MOTDLine4", MOTDLine4);
	Response.Subst("AdminPassword", AdminPassword);
	Response.Subst("GamePassword", GamePassword);
	Response.Subst("TickRate", TickRate);
	Response.Subst("MaxClientRate", MaxClientRate);

	if (bDoUplink)
		Response.Subst("DoUplink", " checked");
	if (bWorldLog)
		Response.Subst("WorldLog", " checked");

	Response.Subst("PostAction", SuperAdminServerPage);
	IncludeUHTM(Response,SuperAdminServerPage$".uhtm");
}

function QuerySuperAdminQuickSetConfig(SWARequest Request, SWAResponse Response)
{
	local int i;
	local class<GameInfo> GameClass;
	local String OptName;
	local String Mutators;
	local String Game;
	local String Tour;
	local String MaxScore;
	local String TimeLimit;
	local String BalanceTeams;
	local String ForceRespawn;
	local String WeaponsStay;
	local String FriendlyFire;
	local String MaxTeams;
	local String GameStyle;
	local String GameSpeed;
	local String AirControl;
	local String Trans;
	local String PlayersSelect;
	local String SpecSelect;
	local string ForcePlayersSet;

	if (Request.GetVariable("Apply", "") != "")
	{
		for (i=0;i<20;i++)
		{
			if (Request.GetVariable("GameType"$i) != "")
				GameClass = class<GameInfo>(DynamicLoadObject(Request.GetVariable("GameType"$i), class'Class'));
			OptName=Request.GetVariable("Name"$i);
			if(Request.GetVariable("GameType"$i)!="")
				Game=Request.GetVariable("GameType"$i);
			else
				Game="";
			Mutators=Request.GetVariable("Mutators"$i);
			Tour=Request.GetVariable("Tournament"$i);
			if (class<DeathMatchPlus>(GameClass) != None && class<Assault>(GameClass) == None && Request.GetVariable("GameType"$i) != "")
				MaxScore=String(max(int(Request.GetVariable("MaxScore"$i)), 0));
			else
				MaxScore="N/A";
			if(class<LastManStanding>(GameClass) == None && Request.GetVariable("GameType"$i) != "")
				TimeLimit=String(max(int(Request.GetVariable("TimeLimit"$i)), 0));
			else
				TimeLimit="N/A";
			if(class<TeamGamePlus>(GameClass) != None && Request.GetVariable("GameType"$i) != "")
			{
				if(Caps(Request.GetVariable("BalanceTeams"$i))!="TRUE")
					BalanceTeams="false";
				else
					BalanceTeams=Request.GetVariable("BalanceTeams"$i);
				FriendlyFire=String(min(max(int(Request.GetVariable("FriendlyFire"$i)), 0), 100));
			}
			else
			{
				BalanceTeams="false";
				FriendlyFire="N/A";
			}
			if(Caps(Request.GetVariable("ForceRespawn"$i))!="TRUE")
				ForceRespawn="false";
			else
				ForceRespawn=Request.GetVariable("ForceRespawn"$i);
			if(Caps(Request.GetVariable("WeaponsStay"$i))!="TRUE")
				WeaponsStay="false";
			else
				WeaponsStay=Request.GetVariable("WeaponsStay"$i);
			if((class<TeamGamePlus>(GameClass) != None && !ClassIsChildOf( GameClass, class'CTFGame' ) && !ClassIsChildOf( GameClass, class'Assault' )) && Request.GetVariable("GameType"$i) != "")
				MaxTeams=String(Min(Max(int(Request.GetVariable("MaxTeams"$i)), 2), 4));
			else
				MaxTeams="N/A";
			GameStyle=Request.GetVariable("GameStyle"$i);
			GameSpeed=String(min(max(int(Request.GetVariable("GameSpeed"$i)), 10), 200));
			AirControl=String(min(max(int(Request.GetVariable("AirControl"$i)), 0), 100));
			if(Caps(Request.GetVariable("Trans"$i))!="TRUE")
				Trans="false";
			else
				Trans=Request.GetVariable("Trans"$i);
			PlayersSelect=String(min(max(int(Request.GetVariable("PlayersSelect"$i)), 0), 32));
			SpecSelect=Request.GetVariable("SpecSelect"$i);
			ForcePlayersSet=Request.GetVariable("ForcePlayersSet"$i);
			Config.QuickSetConf[i]=OptName$":"$Mutators$":"$Game$":"$Tour$":"$MaxScore$":"$TimeLimit$":"$BalanceTeams$":"$ForceRespawn$":"$WeaponsStay$":"$FriendlyFire$":"$MaxTeams$":"$GameStyle$":"$GameSpeed$":"$AirControl$":"$Trans$":"$PlayersSelect$":"$SpecSelect$":"$ForcePlayersSet;
		}
		Config.SaveConfig();
	}
	for (i=0;i<20;i++)
	{
		Response.Subst("Name"$i, Config.SelElem(Config.QuickSetConf[i], 1));
		if(Config.SelElem(Config.QuickSetConf[i], 3)!="")
			Response.Subst("GameType"$i, "<select name=\"GameType"$i$"\"><option value=\"NotSet\"></option>"$GenerateGameTypeOptions(Config.SelElem(Config.QuickSetConf[i], 3))$"</select>");
		else
			Response.Subst("GameType"$i, "<select name=\"GameType"$i$"\"><option value=\"\" selected></option>"$GenerateGameTypeOptions("")$"</select>");
		Response.Subst("Mutators"$i, Config.SelElem(Config.QuickSetConf[i], 2));
		if(Config.SelElem(Config.QuickSetConf[i], 4)~="True")
			Response.Subst("Tournament"$i, " checked");
		else
			Response.Subst("Tournament"$i, "");
		Response.Subst("MaxScore"$i, Config.SelElem(Config.QuickSetConf[i], 5));
		Response.Subst("TimeLimit"$i, Config.SelElem(Config.QuickSetConf[i], 6));
		if(Config.SelElem(Config.QuickSetConf[i], 7)~="True")
			Response.Subst("BalanceTeams"$i, " checked");
		else
			Response.Subst("BalanceTeams"$i, "");
		if(Config.SelElem(Config.QuickSetConf[i], 8)~="True")
			Response.Subst("ForceRespawn"$i, " checked");
		else
			Response.Subst("ForceRespawn"$i, "");
		if(Config.SelElem(Config.QuickSetConf[i], 9)~="True")
			Response.Subst("WeaponsStay"$i, " checked");
		else
			Response.Subst("WeaponsStay"$i, "");
		if(Config.SelElem(Config.QuickSetConf[i], 10)!="N/A")
			Response.Subst("FriendlyFire"$i, String(min(max(int(Config.SelElem(Config.QuickSetConf[i], 10)), 0), 100)));
		else
			Response.Subst("FriendlyFire"$i, "N/A");
		Response.Subst("MaxTeams"$i, Config.SelElem(Config.QuickSetConf[i], 11));
		switch (Config.SelElem(Config.QuickSetConf[i], 12))
		{
			case "0":
				Response.Subst("Normal"$i, " selected"); break;
			case "1":
				Response.Subst("HardCore"$i, " selected"); break;
			case "2":
				Response.Subst("Turbo"$i, " selected"); break;
			default:
				Response.Subst("HardCore"$i, " selected"); break;
		}
		Response.Subst("GameSpeed"$i, Config.SelElem(Config.QuickSetConf[i], 13));
		Response.Subst("AirControl"$i, Config.SelElem(Config.QuickSetConf[i], 14));
		if(Config.SelElem(Config.QuickSetConf[i], 15)~="True")
			Response.Subst("Trans"$i, " checked");
		else
			Response.Subst("Trans"$i, "");
		Response.Subst("PlayersSelect"$i, Config.SelElem(Config.QuickSetConf[i], 16));
		switch (Config.SelElem(Config.QuickSetConf[i], 17))
		{
			case "0":
				Response.Subst("0SpecSelect"$i, "selected"); break;
			case "1":
				Response.Subst("1SpecSelect"$i, "selected"); break;
			case "2":
				Response.Subst("2SpecSelect"$i, "selected"); break;
			case "3":
				Response.Subst("3SpecSelect"$i, "selected"); break;
			case "4":
				Response.Subst("4SpecSelect"$i, "selected"); break;
		}
		if(i!=0)
		{
			if(Config.SelElem(Config.QuickSetConf[i], 18)~="True")
				Response.Subst("ForcePlayersSet"$i, " checked");
			else
				Response.Subst("ForcePlayersSet"$i, "");
		}
	}
	Response.Subst("ApplyButton", "<input type=\"submit\" name=\"Apply\" value=\"Apply\">");
	Response.Subst("PostAction", SuperAdminQuickSetConfigPage);
	IncludeUHTM(Response,SuperAdminQuickSetConfigPage$".uhtm");
}

function QuerySuperAdminMvrConfig(SWARequest Request, SWAResponse Response)
{
	if (Request.GetVariable("Apply", "") != "")
	{
		Spectator.ServerMutate("mvr set AdminPassword "$Request.GetVariable("AdminPassword"));
		Spectator.ServerMutate("mvr set ServerAddr "$Request.GetVariable("ServerAddr"));
		Spectator.ServerMutate("mvr set ServerPort "$Request.GetVariable("ServerPort"));
		Spectator.ServerMutate("mvr set AntiFloodDelay "$Request.GetVariable("AntiFloodDelay"));
		Spectator.ServerMutate("mvr set Channel "$Request.GetVariable("Channel"));
		Spectator.ServerMutate("mvr set NickName "$Request.GetVariable("NickName"));
		Spectator.ServerMutate("mvr set bUseLogin "$Request.GetVariable("bUseLogin"));
		Spectator.ServerMutate("mvr set UserName "$Request.GetVariable("UserName"));
		Spectator.ServerMutate("mvr set Password "$Request.GetVariable("Password"));
		Spectator.ServerMutate("mvr set bSecondaryLink "$Request.GetVariable("bSecondaryLink"));
		Spectator.ServerMutate("mvr set NickName2 "$Request.GetVariable("NickName2"));
		Spectator.ServerMutate("mvr set UserName2 "$Request.GetVariable("UserName2"));
		Spectator.ServerMutate("mvr set Password2 "$Request.GetVariable("Password2"));
		Spectator.ServerMutate("mvr set bUseAuth "$Request.GetVariable("bUseAuth"));
		Spectator.ServerMutate("mvr set AuthName "$Request.GetVariable("AuthName"));
		Spectator.ServerMutate("mvr set AuthPassword "$Request.GetVariable("AuthPassword"));
		Spectator.ServerMutate("mvr set Perform1 "$Request.GetVariable("Perform1"));
		Spectator.ServerMutate("mvr set Perform2 "$Request.GetVariable("Perform2"));
		Spectator.ServerMutate("mvr set Perform3 "$Request.GetVariable("Perform3"));
		Spectator.ServerMutate("mvr set bExtra1on1Stats "$Request.GetVariable("bExtra1on1Stats"));
		Spectator.ServerMutate("mvr set bPublicSay "$Request.GetVariable("bPublicSay"));
	}
	Response.Subst("AdminPassword", Spectator.ServerMutate("mvr get AdminPassword", True));
	Response.Subst("ServerAddr", Spectator.ServerMutate("mvr get ServerAddr", True));
	Response.Subst("ServerPort", Spectator.ServerMutate("mvr get ServerPort", True));
	Response.Subst("AntiFloodDelay", Spectator.ServerMutate("mvr get AntiFloodDelay", True));
	Response.Subst("Channel", Spectator.ServerMutate("mvr get Channel", True));
	Response.Subst("NickName", Spectator.ServerMutate("mvr get Nickname", True));
	if(Spectator.ServerMutate("mvr get bUseLogin", True) ~= "True")
		Response.Subst("bUseLogin", " checked");
	Response.Subst("UserName", Spectator.ServerMutate("mvr get Username", True));
	Response.Subst("Password", Spectator.ServerMutate("mvr get Password", True));
	if(Spectator.ServerMutate("mvr get bSecondaryLink", True) ~= "True")
		Response.Subst("bSecondaryLink", " checked");
	Response.Subst("NickName2", Spectator.ServerMutate("mvr get Nickname2", True));
	Response.Subst("UserName2", Spectator.ServerMutate("mvr get Username2", True));
	Response.Subst("Password2", Spectator.ServerMutate("mvr get Password2", True));
	if(Spectator.ServerMutate("mvr get bUseAuth", True) ~= "True")
		Response.Subst("bUseAuth", " checked");
	Response.Subst("AuthName", Spectator.ServerMutate("mvr get AuthName", True));
	Response.Subst("AuthPassword", Spectator.ServerMutate("mvr get AuthPassword", True));
	Response.Subst("Perform1", Spectator.ServerMutate("mvr get Perform1", True));
	Response.Subst("Perform2", Spectator.ServerMutate("mvr get Perform2", True));
	Response.Subst("Perform3", Spectator.ServerMutate("mvr get Perform3", True));
   	if(Spectator.ServerMutate("mvr get bExtra1on1Stats", True) ~= "True")
		Response.Subst("bExtra1on1Stats", " checked");
	if(Spectator.ServerMutate("mvr get bPublicSay", True) ~= "True")
		Response.Subst("bPublicSay", " checked");


	Response.Subst("PostAction", SuperAdminMvrConfigPage);
	IncludeUHTM(Response,SuperAdminMvrConfigPage$".uhtm");
}

function QuerySuperAdminASCConfig(SWARequest Request, SWAResponse Response)
{
	if (Request.GetVariable("Apply", "") != "")
	{
		ASCActor.SetPropertyText("Lvl1Limit", Request.GetVariable("Lvl1Limit"));
		ASCActor.SetPropertyText("Lvl3Limit", Request.GetVariable("Lvl3Limit"));
		ASCActor.SetPropertyText("ShowLevelJoin", boolstring(Request.GetVariable("ShowLevelJoin")));
		ASCActor.SetPropertyText("bASCboot", boolstring(Request.GetVariable("bASCboot")));
		ASCActor.SetPropertyText("RespawnPTime", Request.GetVariable("RespawnPTime"));
		ASCActor.SetPropertyText("bRespawnerCanDamage", boolstring(Request.GetVariable("bRespawnerCanDamage")));
		ASCActor.SetPropertyText("bExpireOnPickup", boolstring(Request.GetVariable("bExpireOnPickup")));
		ASCActor.SetPropertyText("bTeamKillP", boolstring(Request.GetVariable("bTeamKillP")));
		ASCActor.SetPropertyText("bFragP", boolstring(Request.GetVariable("bFragP")));
		ASCActor.SetPropertyText("bTeamBalance", boolstring(Request.GetVariable("bTeamBalance")));
		ASCActor.SetPropertyText("bBlockBadSwitches", boolstring(Request.GetVariable("bBlockBadSwitches")));
		ASCActor.SetPropertyText("AutoBalance", Request.GetVariable("AutoBalance"));
		ASCActor.SetPropertyText("PTag", Request.GetVariable("PTag"));
		ASCActor.SetPropertyText("s_password", Request.GetVariable("s_password"));
		ASCActor.SetPropertyText("s_passcount", Request.GetVariable("s_passcount"));
		ASCActor.SetPropertyText("bAllowSpec", boolstring(Request.GetVariable("bAllowSpec")));
		ASCActor.SetPropertyText("s_MaxPlayers", Request.GetVariable("s_MaxPlayers"));
		ASCActor.SetPropertyText("bKickIdlers", boolstring(Request.GetVariable("bKickIdlers")));
		ASCActor.SetPropertyText("KickTime", Request.GetVariable("KickTime"));
		ASCActor.SetPropertyText("bAntiLag", boolstring(Request.GetVariable("bAntiLag")));
		ASCActor.SetPropertyText("maxPacketLoss", Request.GetVariable("maxPacketLoss"));
		ASCActor.SetPropertyText("maxPing", Request.GetVariable("maxPing"));
		ASCActor.SetPropertyText("SpamSecs", Request.GetVariable("SpamSecs"));
		ASCActor.SetPropertyText("Advertise", Request.GetVariable("Advertise"));
		ASCActor.SetPropertyText("bRemoteAccess", boolstring(Request.GetVariable("bRemoteAccess")));
		ASCActor.SetPropertyText("bUseLogging", boolstring(Request.GetVariable("bUseLogging")));
		ASCActor.SaveConfig();
	}
	Response.Subst("Lvl1Limit", ASCActor.GetPropertyText("Lvl1Limit"));
	Response.Subst("Lvl3Limit", ASCActor.GetPropertyText("Lvl3Limit"));
	if(ASCActor.GetPropertyText("ShowLevelJoin") ~= "true")
		Response.Subst("ShowLevelJoin", " checked");
	if(ASCActor.GetPropertyText("bASCboot") ~= "true")
		Response.Subst("bASCboot", " checked");
	Response.Subst("RespawnPTime", ASCActor.GetPropertyText("RespawnPTime"));
	if(ASCActor.GetPropertyText("bRespawnerCanDamage") ~= "true")
		Response.Subst("bRespawnerCanDamage", " checked");
	if(ASCActor.GetPropertyText("bExpireOnPickup") ~= "true")
		Response.Subst("bExpireOnPickup", " checked");
	if(ASCActor.GetPropertyText("bTeamKillP") ~= "true")
		Response.Subst("bTeamKillP", " checked");
	if(ASCActor.GetPropertyText("bFragP") ~= "true")
		Response.Subst("bFragP", " checked");
	if(ASCActor.GetPropertyText("bTeamBalance") ~= "true")
		Response.Subst("bTeamBalance", " checked");
	if(ASCActor.GetPropertyText("bBlockBadSwitches") ~= "true")
		Response.Subst("bBlockBadSwitches", " checked");
	Response.Subst("AutoBalance", ASCActor.GetPropertyText("AutoBalance"));
	Response.Subst("PTag", ASCActor.GetPropertyText("PTag"));
	Response.Subst("s_password", ASCActor.GetPropertyText("s_password"));
	Response.Subst("s_passcount", ASCActor.GetPropertyText("s_passcount"));
	if(ASCActor.GetPropertyText("bAllowSpec") ~= "true")
		Response.Subst("bAllowSpec", " checked");
	Response.Subst("s_MaxPlayers", ASCActor.GetPropertyText("s_MaxPlayers"));
	if(ASCActor.GetPropertyText("bKickIdlers") ~= "true")
		Response.Subst("bKickIdlers", " checked");
	Response.Subst("KickTime", ASCActor.GetPropertyText("KickTime"));
	if(ASCActor.GetPropertyText("bAntiLag") ~= "true")
		Response.Subst("bAntiLag", " checked");
	Response.Subst("maxPacketLoss", ASCActor.GetPropertyText("maxPacketLoss"));
	Response.Subst("maxPing", ASCActor.GetPropertyText("maxPing"));
	Response.Subst("SpamSecs", ASCActor.GetPropertyText("SpamSecs"));
	Response.Subst("SpamSecs", ASCActor.GetPropertyText("SpamSecs"));
	switch(ASCActor.GetPropertyText("Advertise"))
	{
		case "0":
			Response.Subst("AdNone", " selected"); break;
		case "1":
			Response.Subst("AdStart", " selected"); break;
		case "2":
			Response.Subst("AdEnd", " selected"); break;
	}
	if(ASCActor.GetPropertyText("bRemoteAccess") ~= "true")
		Response.Subst("bRemoteAccess", " checked");
	if(ASCActor.GetPropertyText("bUseLogging") ~= "true")
		Response.Subst("bUseLogging", " checked");

	Response.Subst("PostAction", SuperAdminASCConfigPage);
	IncludeUHTM(Response,SuperAdminASCConfigPage$".uhtm");
}

function QueryBanlist(SWARequest Request, SWAResponse Response)
{
	local int	i, j, RangeBase;
	local int	PolicyCount, MaxBans;

	MaxBans = ArrayCount(opconf.IPPolicies);

	// A range button is pressed - set the appropriate range
	if (Request.GetVariable("B1", "") != "")
		BanPage = 0;
	else if (Request.GetVariable("B51", "") != "")
		BanPage = 1;
	else if (Request.GetVariable("B101", "") != "")
		BanPage = 2;
	else if (Request.GetVariable("B151", "") != "")
		BanPage = 3;
	else if (Request.GetVariable("B201", "") != "")
		BanPage = 4;


	// A policy is changed
	if (Request.GetVariable("Update") != "")
		{
		i = int(Request.GetVariable("PolicyNo", "-1"));
		if (i == -1)
			for (i = 0; i < MaxBans && opconf.IPPolicies[i] != ""; i++);
		if (i < MaxBans)
			opconf.IPPolicies[i] = Request.GetVariable("AcceptDeny")$","$Request.GetVariable("IPMask");
		opconf.SaveConfig();
		}

	// A policy is deleted
	if (Request.GetVariable("Delete") != "")
		{
		i = int(Request.GetVariable("PolicyNo", "-1"));

		if (i > 0)
			{
			for (i = i; i < MaxBans-1 && opconf.IPPolicies[i] != ""; i++)
				opconf.IPPolicies[i] = opconf.IPPolicies[i + 1];

			if (i == MaxBans-1)
				opconf.IPPolicies[i] = "";
			opconf.SaveConfig();
			}
		}

	// Change the range select buttons so
	// only ranges with policies in can be selected

	for (i = 0; i < MaxBans; i += 50)
		{
		if (opconf.IPPolicies[i] != "")
			Response.Subst("B"$i$"type", "submit");
		else
			{
			if (BanPage > i / 50)	// make sure page is within range
				BanPage = i / 50;
			Response.Subst("B"$i$"type", "hidden");
			}
		}

	// Show the IPPolicies for the page range
	RangeBase = BanPage * 50;
	Response.Subst("Range", RangeBase + 1 $ " - " $ RangeBase + 50);
	IncludeUHTM(Response,"ob_ippolicy-h.uhtm");
	for (i = RangeBase; i < RangeBase + 50 && opconf.IPPolicies[i] != ""; i++)
		{
		j = InStr(opconf.IPPolicies[i], ",");
		if (Left(opconf.IPPolicies[i], j) ~= "DENY")
			{
			Response.Subst("AcceptCheck", "");
			Response.Subst("DenyCheck", "checked");
			}
		else
			{
			Response.Subst("AcceptCheck", "checked");
			Response.Subst("DenyCheck", "");
			}
		Response.Subst("IPMask", Mid(opconf.IPPolicies[i], j + 1));
		Response.Subst("PostAction", "banlist?PolicyNo="$string(i));
		IncludeUHTM(Response,"ob_ippolicy-d.uhtm", true);
		}
	Response.Subst("PostAction", "banlist");
	// Only put a 'new' button on the last page
	if ((BanPage + 1 >= MaxBans / 50) || (opconf.IPPolicies[(BanPage + 1) * 50] == ""))
		IncludeUHTM(Response,"ob_ippolicy-s.uhtm", true);
	IncludeUHTM(Response,"ob_ippolicy-f.uhtm", true);
}

function QueryDynalist(SWARequest Request, SWAResponse Response)
{
	local int	i, j, k, RangeBase;
	local int	PolicyCount, MaxBans;
	local int	DayTemp, MapTemp;
	local string IPTemp, comment;

	MaxBans = ArrayCount(opconf.DynaPolicies);

	// A range button is pressed - set the appropriate range
	if (Request.GetVariable("B1", "") != "")
		DynaPage = 0;
	else if (Request.GetVariable("B51", "") != "")
		DynaPage = 1;
	else if (Request.GetVariable("B101", "") != "")
		DynaPage = 2;
	else if (Request.GetVariable("B151", "") != "")
		DynaPage = 3;
	else if (Request.GetVariable("B201", "") != "")
		DynaPage = 4;


	// A policy is changed
	if (Request.GetVariable("Update") != "")
		{
		i = int(Request.GetVariable("PolicyNo", "-1"));
		if (i == -1)
			for (i = 0; i < MaxBans && opconf.DynaPolicies[i] != ""; i++);
		if (i < MaxBans)
			{
			opconf.ExtractDynaData(i, IPTemp, DayTemp, MapTemp, comment);
			DayTemp = int(Request.GetVariable("DayCount"));
			MapTemp = int(Request.GetVariable("MapCount"));
			comment = Request.GetVariable("Reason")$":"$SepRight(comment);

			IPTemp = Request.GetVariable("IPMask");
			if (IPTemp != "")
			    {
			    if (comment != "")
			        opconf.DynaPolicies[i] = IPTemp$"="$DayTemp$","$MapTemp$"!"$comment;
			    else
			        opconf.DynaPolicies[i] = IPTemp$"="$DayTemp$","$MapTemp;
			    }
			}
		opconf.SaveConfig();
		}

	// A policy is deleted
	if (Request.GetVariable("Delete") != "")
		{
		i = int(Request.GetVariable("PolicyNo", "-1"));

		if (i >= 0)
			{
			for (i = i; i < MaxBans-1 && opconf.DynaPolicies[i] != ""; i++)
				opconf.DynaPolicies[i] = opconf.DynaPolicies[i + 1];

			if (i == MaxBans-1)
				opconf.DynaPolicies[i] = "";
			opconf.SaveConfig();
			}
		}

	// Change the range select buttons so
	// only ranges with policies in can be selected

	for (i = 0; i < MaxBans; i += 50)
		{
		if (opconf.DynaPolicies[i] != "")
			Response.Subst("B"$i$"type", "submit");
		else
			{
			if (DynaPage > i / 50)	// make sure page is within range
				DynaPage = i / 50;
			Response.Subst("B"$i$"type", "hidden");
			}
		}

	// Show the IPPolicies for the page range
	RangeBase = DynaPage * 50;
	Response.Subst("Range", RangeBase + 1 $ " - " $ RangeBase + 50);
	if(UTGLEnabled)
		Response.Subst("NickLog", "Nick/Login");
	else
		Response.Subst("NickLog", "Nick");
	IncludeUHTM(Response,"ob_ipdyna-h.uhtm");
	for (i = RangeBase; i < RangeBase + 50 && opconf.DynaPolicies[i] != ""; i++)
		{
		opconf.ExtractDynaData(i, IPTemp, DayTemp, MapTemp, comment);
		Response.Subst("IPMask", IPTemp);
		Response.Subst("DayCount", string(DayTemp));
		Response.Subst("MapCount", string(MapTemp));
		Response.Subst("Reason", FixHTML(SepLeft(comment)));
		Response.Subst("Ident", FixHTML(SepRight(comment)));
		Response.Subst("PostAction", "dynalist?PolicyNo="$string(i));
		IncludeUHTM(Response,"ob_ipdyna-d.uhtm", true);
		}
	Response.Subst("PostAction", "dynalist");
	// Only put a 'new' button on the last page
	if ((DynaPage + 1 >= MaxBans / 50) || (opconf.DynaPolicies[(DynaPage + 1) * 50] == ""))
		{
		Response.Subst("DayCount", string(opconf.DefBanDays));
		Response.Subst("MapCount", string(opconf.DefBanMaps));
		Response.Subst("Comment", "");
		IncludeUHTM(Response,"ob_ipdyna-s.uhtm", true);
		}
	IncludeUHTM(Response,"ob_ipdyna-f.uhtm", true);
}

function QueryOptions(SWARequest Request, SWAResponse Response)
{
	local bool CleanList, KickPLayers, Announce, SysIni;
	local string sAutoPass, sAutoName;

	// Load up the current options
	CleanList = opconf.bCleanPolicy;
	KickPlayers = opconf.bKickPlayers;
	Announce = opconf.bAnnounceKicks;
	SysIni = opmain.bUseSystemIni;
	sAutoPass = opconf.sAutoPass;
	sAutoName = opconf.sAutoName;

	// An update...
	if (Request.GetVariable("Apply", "") != "")
		{
		// Get the web page options data
		CleanList = bool(Request.GetVariable("DoCleanup", "false"));
		KickPlayers = bool(Request.GetVariable("DoKick", "false"));
		Announce = bool(Request.GetVariable("DoAnnounce", "false"));
		sAutoPass = Request.GetVariable("AutoPass", "");
		sAutoName = Request.GetVariable("AutoName", "");
		if (!opmain.bLockIniChoice)	// Don't change ini file if not allowed
			SysIni = bool(Request.GetVariable("UseSysIni", "false"));

		// Change the application options
		opconf.bCleanPolicy = CleanList;
		opconf.bKickPlayers = KickPlayers;
		opconf.bAnnounceKicks = Announce;
		opconf.sAutoPass = sAutoPass;
		opconf.sAutoName = sAutoName;
		if (!opmain.bLockIniChoice)	// Don't change ini file if not allowed
			{
			opmain.bUseSystemIni = SysIni;
			opmain.SaveConfig();
			}

		opconf.SaveConfig();
		}

	// Set the display to match the current options
	if (CleanList)
		Response.Subst("DoCleanup", " checked");
	if (KickPLayers)
		Response.Subst("DoKick", " checked");
	if (Announce)
		Response.Subst("DoAnnounce", " checked");
	if (SysIni)
		Response.Subst("UseSysIni", " checked");
	Response.Subst("AutoName", sAutoName);
	Response.Subst("AutoPass", sAutoPass);

	if (opmain.bLockIniChoice)
		Response.Subst("IniLock", "Locked");
	else
		Response.Subst("IniLock", "Requires level restart");

	Response.Subst("PostAction", OPBanOptions);
	IncludeUHTM(Response,"ob_options.uhtm");
}

// Gah! Generic mass edit list function. UT doesn't allow passing of a
// static array to functions, so we have to work out which one it is and
// explicitly specify it every time...
function QueryEditList(SWARequest Request, SWAResponse Response, bool bIsOPList)
{
	local int 		i, j, k, ItemCnt, MaxCount, DropCount;
	local string 	EditListData, ItemData, policy, ListName;

	if (bIsOPList)
		{
		ListName = "OPBan";
		MaxCount = ArrayCount(opconf.IPPolicies);
		}
	else
		{
		ListName = "UT";
		MaxCount = ArrayCount(Level.Game.IPPolicies);
		}

	if (Request.GetVariable("Apply", "") != "")
		{
		// Make sure the browser does scripting
		if (Request.GetVariable("Check", "") != "")
			{
			Response.Subst("SmallTitle", "Mass Edit Problem");
			Response.Subst("Title", "No browser scripting available");
			Response.Subst("Message", "You were told, but would you listen? Hahaha...bonk");
			IncludeUHTM(Response,"message.uhtm");
			return;
			}

		ItemCnt = Request.GetVariableCount("AddressData");

		j = 1;	// Start at policy 1 (0 is always ACCEPT/DENY *)
		DropCount = ItemCnt;
		for (i = 0; i < ItemCnt; i++)
			{
			if (j >= MaxCount)	// don't overrun policy store
				break;

			// Get next policy to store
			ItemData = Request.GetVariableNumber("AddressData", ItemCnt - 1 - i);
			// check it really is a policy
			k = InStr(ItemData, ",");
			if (k == -1)	// No ',' means invalid policy
				{
				DropCount--;
				continue;
				}
			policy = Left(ItemData, k);		// Get policy type
			if ((policy ~= "DENY") || (policy ~= "ACCEPT"))
				{
				// good policy so store and point to next
				if (bIsOPList)
					opconf.IPPolicies[j] = ItemData;
				else
					Level.Game.IPPolicies[j] = ItemData;
				j++;
				}
			else
				DropCount--;
			}

		DropCount = DropCount + 1 - j;	// Remember if any got dropped
		ItemCnt = j - 1;	// Fix real count (excluding invalid items)

		// Clear the rest of the policies (if any)
		while (j < MaxCount)
			{
			if (bIsOPList)
				opconf.IPPolicies[j] = "";
			else
				Level.Game.IPPolicies[j] = "";
			j++;
			}
		if (bIsOPList)
			opconf.SaveConfig();
		else
			Level.Game.SaveConfig();


		Response.Subst("Title", ListName$" policy");
		if (DropCount > 0)
			{
			Response.Subst("SmallTitle", "Mass Edit Problem");
			Response.Subst("Message", "Last "$DropCount$" items dropped - only "$MaxCount - 1$" allowed.");
			Log(opconf.sApplication$": "$ListName$" policy updated with "$ItemCnt$" items ("$DropCount$" dropped).");
			}
		else
			{
			Response.Subst("SmallTitle", "Mass Edit");
			Response.Subst("Message", ItemCnt $" policies stored, space for " $(MaxCount - 1) - ItemCnt$" left.");
			Log(opconf.sApplication$": "$ListName$" policy updated with "$ItemCnt$" items.");
			}
		IncludeUHTM(Response,"message.uhtm");
		return;
		}

	if (bIsOPList)
		{
		for (i = 1; i < MaxCount && opconf.IPPolicies[i] != ""; i++)
			EditListData = EditListData$Chr(13)$opconf.IPPolicies[i];
		}
	else
		{
		for (i = 1; i < MaxCount && Level.Game.IPPolicies[i] != ""; i++)
			EditListData = EditListData$Chr(13)$Level.Game.IPPolicies[i];
		}


	Response.Subst("SmallTitle", "Mass Edit");
	Response.Subst("Title", ListName$" Policy");
	Response.Subst("EditListData", EditListData);
	if (bIsOPList)
		Response.Subst("PostAction", "editOPlist");
	else
		Response.Subst("PostAction", "editUTlist");
	IncludeUHTM(Response,"ob_editlist.uhtm");
}

function QueryEditDynaList(SWARequest Request, SWAResponse Response)
{
    local int        i, j, k, ItemCnt, MaxCount, DropCount;
    local string     EditListData, ItemData;

    MaxCount = ArrayCount(opconf.DynaPolicies);

    if (Request.GetVariable("Apply", "") != "")
        {
		// Make sure the browser does scripting
		if (Request.GetVariable("Check", "") != "")
			{
			Response.Subst("SmallTitle", "Mass Edit Problem");
			Response.Subst("Title", "No browser scripting available");
			Response.Subst("Message", "You were told, but would you listen? Hahaha...bonk");
			IncludeUHTM(Response,"message.uhtm");
			return;
			}

		ItemCnt = Request.GetVariableCount("AddressData");

		j = 0;
		DropCount = ItemCnt;
		for (i = 0; i < ItemCnt; i++)
		    {
		    if (j >= MaxCount)
                break;

            ItemData = Request.GetVariableNumber("AddressData", ItemCnt - 1 - i);
            if (InStr(ItemData,"=") == -1)
                {
                DropCount--;
                continue;
                }
            if (InStr(ItemData,",") == -1)
                {
                DropCount--;
                continue;
                }
            opconf.DynaPolicies[j] = ItemData;
            j++;
		    }

        DropCount = DropCount - j;
        ItemCnt = j;

        while (j < MaxCount)
            {
            opconf.DynaPolicies[j] = "";
            j++;
            }

        opconf.SaveConfig();

		Response.Subst("Title", "Dynamic policy");
		if (DropCount > 0)
			{
			Response.Subst("SmallTitle", "Mass Edit Problem");
			Response.Subst("Message", "Last "$DropCount$" items dropped - only "$MaxCount$" allowed.");
			Log(opconf.sApplication$": Dynamic policy updated with "$ItemCnt$" items ("$DropCount$" dropped).");
			}
		else
			{
			Response.Subst("SmallTitle", "Mass Edit");
			Response.Subst("Message", ItemCnt $" policies stored, space for " $(MaxCount) - ItemCnt$" left.");
			Log(opconf.sApplication$": Dynamic policy updated with "$ItemCnt$" items.");
			}
		IncludeUHTM(Response,"message.uhtm");
		return;
        }

    for (i = 0; i < MaxCount && opconf.DynaPolicies[i] != ""; i++)
        EditListData = EditListData$Chr(13)$opconf.DynaPolicies[i];

    Response.Subst("SmallTitle", "Mass Edit");
    Response.Subst("Title", "Dynamic Policy");
    Response.Subst("EditListData", EditListData);
    Response.Subst("PostAction", EditDynaList);
    IncludeUHTM(Response,"ob_editdyna.uhtm");
}


// The generic automatons 'page' for the mass edit list
// Again, because UT doesn't allow static array passing,
// selecting and specifying the list is done every time
// it's accessed.
function QueryAutoList(SWARequest Request, SWAResponse Response, bool bIsOPList)
{
	local int 		i, j, k, ItemCnt, MaxCount, DropCount;
	local string 	EditListData, ItemData, policy, ListName;

	if (bIsOPList)
		{
		ListName = "OP";
		MaxCount = ArrayCount(opconf.IPPolicies);
		}
	else
		{
		ListName = "UT";
		MaxCount = ArrayCount(Level.Game.IPPolicies);
		}

	if (Request.GetVariable("Apply", "") != "")
		{
		ItemCnt = Request.GetVariableCount("AddressData");

		j = 1;	// Start at policy 1 (0 is always ACCEPT/DENY *)
		DropCount = ItemCnt;
		for (i = 0; i < ItemCnt; i++)
			{
			if (j >= MaxCount)	// don't overrun policy store
				break;

			// Get next policy to store
			ItemData = Request.GetVariableNumber("AddressData", ItemCnt - 1 - i);
			// check it really is a policy
			k = InStr(ItemData, ",");
			if (k == -1)	// No ',' means invalid policy
				{
				DropCount--;
				continue;
				}
			policy = Left(ItemData, k);		// Get policy type
			if ((policy ~= "DENY") || (policy ~= "ACCEPT"))
				{
				// good policy so store and point to next
				if (bIsOPList)
					opconf.IPPolicies[j] = ItemData;
				else
					Level.Game.IPPolicies[j] = ItemData;
				j++;
				}
			else
				DropCount--;
			}

		DropCount = DropCount + 1 - j;	// Remember if any got dropped
		ItemCnt = j - 1;	// Fix real count (excluding invalid items)

		// Clear the rest of the policies (if any)
		while (j < MaxCount)
			{
			if (bIsOPList)
				opconf.IPPolicies[j] = "";
			else
				Level.Game.IPPolicies[j] = "";
			j++;
			}
		if (bIsOPList)
			opconf.SaveConfig();
		else
			Level.Game.SaveConfig();

		if (DropCount > 0)
			Log(opconf.sApplication$": "$ListName$" policy auto-updated with "$ItemCnt$" items ("$DropCount$" dropped).");
		else
			Log(opconf.sApplication$": "$ListName$" policy auto-updated with "$ItemCnt$" items.");
		}

	Response.SendText(opconf.sApplication$Chr(13)$opconf.sVersion$Chr(13)$ListName);

	if (bIsOPList)
		{
		for (i = 1; i < MaxCount && opconf.IPPolicies[i] != ""; i++)
			Response.SendText(opconf.IPPolicies[i]);
		}
	else
		{
		for (i = 1; i < MaxCount && Level.Game.IPPolicies[i] != ""; i++)
			Response.SendText(Level.Game.IPPolicies[i]);
		}

	Response.SendText("---");
}

// The automatons 'page' for the dynamic ban list.
function QueryAutoDynaList(SWARequest Request, SWAResponse Response)
{
    local int        Maxcount, DropCount, ItemCnt, i, j, k;
    local string     EditListData, ItemData, Policy;

    MaxCount = ArrayCount(opconf.DynaPolicies);

    if (request.GetVariable("Apply", "") != "")
        {
        ItemCnt = Request.GetVariableCount("AddressData");

        j = 0;    // Dynamic ban list starts at 0
        DropCount = ItemCnt;
        for (i = 0; i < ItemCnt; i++)
            {
            if (j >= MaxCount)   // Don't go past the end!
                break;

            // Next item to store
            ItemData = Request.GetVariableNumber("AddressData", ItemCnt - 1 - i);
            // Check it's at least notionally valid - contains the '=' and ','
            // delimeters ('!' is optional)
            if (InStr(ItemData,"=") == -1)
                {
                DropCount--;
                continue;
                }
            if (InStr(ItemData,",") == -1)
                {
                DropCount--;
                continue;
                }
            // Probably OK if we get here, so store it verbatim
            opconf.DynaPolicies[j] = ItemData;
            j++;
            }

        DropCount = DropCount - j;    // Remember if any got dropped
        ItemCnt = j;                  // Fix real count (excl invalid items)

        // Clear the rest of the array
        while (j < MaxCount)
            {
            opconf.DynaPolicies[j] = "";
            j++;
            }

        // Commit the changes
        opconf.SaveConfig();

        if (DropCount > 0)
            Log(opconf.sApplication$": Dynamic ban list auto-updated with "$ItemCnt$" items ("$DropCount$" dropped).");
        }

    Response.SendText(opconf.sApplication$Chr(13)$opconf.sVersion$Chr(13)$"Dynamic");

    for (i = 0; i < MaxCount && opconf.DynaPolicies[i] != ""; i++)
        Response.SendText(opconf.DynaPolicies[i]);

    Response.SendText("---");
}

static final function string GetStrTime(int Time)
{
	local int m;
	local int s;

	m = (Time % 3600) / 60;
	s = Time % 60;

	if(s<10)
		return string(m)$":0"$string(s);
	else
		return string(m)$":"$string(s);
}

function string FixHTML(string Str)
{
	return ReplaceText(ReplaceText(ReplaceText(Str, "&", "&amp;"), "<", "&lt;"), ">", "&gt;");
}

static final function string ReplaceText(coerce string Text, coerce string Replace, coerce string With)
{
    local int i;
    local string Output;

    i = InStr(Text, Replace);
    while (i != -1)
	{
        Output = Output$Left(Text, i)$With;
        Text = Mid(Text, i+Len(Replace));
        i = InStr(Text, Replace);
    }
    Output = Output$Text;
    return Output;
}

static final function string boolstring(string In)
{
	return string(bool(In));
}

static final function string SepRight(string Input)
{
	local int pos;

	pos = InStr(Input, ":");
	if(pos != -1)
		return Right(Input, len(Input)-pos-1);
	else
		return "";
}

static final function string SepLeft(string Input)
{
	local int pos;
	pos = InStr(Input, ":");
	if(pos != -1)
		return Left(Input, pos);
	else
		return "";
}

function CheckApps()
{
	local Actor OutActor;
	local string Apps;

	if(!ActorsChecked)
	{
		ActorsChecked=True;
		if (Spectator.ServerMutate("getglstatus", true)=="True")
		{
			UTGLEnabled=True;
			Apps=Apps$",UTGL";
		}
		if (Spectator.ServerMutate("mvrstatus", true)=="True")
		{
			MVR2Enabled=True;
			Apps=Apps$",MvReporter2";
		}
		foreach Level.Game.AllActors(class'Actor', OutActor)
		{
			if(!EMEnabled)
				if (InStr( string( OutActor.class), "EasyMute") != -1)
				{
					EMEnabled=True;
					Apps=Apps$",EasyMute";
				}
			if(!UTDCEnabled && !Config.bForceUTDCModeOff)
				if (InStr( string( OutActor.class), "UTDCv") != -1)
				{
					UTDCEnabled=True;
					Apps=Apps$",UTDC";
					log("SWA: UTDC Found, screenshot function active.");
				}
			if(ASCActor == None)
				if(InStr( string( OutActor.class), ".asc_server") != -1)
				{
					ASCActor=OutActor;
					Apps=Apps$",ASC";
				}
			if((UTDCEnabled || Config.bForceUTDCModeOff) && EMEnabled && ASCActor != None)
				break;
		}
		foreach Level.Game.AllActors(class'Actor', OutActor, 'IpToCountry')
		{
			bIpToCountry=True;
			IpToCountry=OutActor;
			Apps=Apps$",IpToCountry";
			break;
		}
		log("SWA: Apps compatibility("$Mid(Apps, 1)$")");
	}
}

function int ElementsNum(string Str)
{
	local int StrLenght;
	local int StrTemp;
	local int CommaNum;

	StrLenght=Len(Str);

	CommaNum=0;
	for(StrTemp=1;StrTemp<=StrLenght;StrTemp++)
	{
		if(Right(Left(Str, StrTemp),1)==",")
			CommaNum++;
	}
	return CommaNum+1;
}

function string SelElem(string Str, int Elem)
{
	local int StrLenght;
	local int StrTemp;
	local int CommaLoc[20];
	local int i;

	i=1;
	StrLenght=Len(Str);

	for(StrTemp=1;StrTemp<StrLenght;StrTemp++)
	{
		if(Right(Left(Str, StrTemp),1)==",")
		{
			if(i>20)
				break;
			CommaLoc[i]=StrTemp;
			i++;
		}
	}
	if(Elem==1)
		return Left(Str,CommaLoc[1]-1);
	else if(Elem==ElementsNum(Str) && Right(Str,1)==",")
		return "";
	else if(Elem==ElementsNum(Str))
		return Right(Str,StrLenght-CommaLoc[Elem-1]);
	else if(Elem > 1 && Elem <= ElementsNum(Str))
		return SelElem(Mid(Str, CommaLoc[Elem-1]), 1);
}

defaultproperties
{
      Pi(0)=(Player=None,PRI=None,PlayerID=0,LastShot="",LastShotDate="",shotstate=0,bUTDCIOS=False)
      Pi(1)=(Player=None,PRI=None,PlayerID=0,LastShot="",LastShotDate="",shotstate=0,bUTDCIOS=False)
      Pi(2)=(Player=None,PRI=None,PlayerID=0,LastShot="",LastShotDate="",shotstate=0,bUTDCIOS=False)
      Pi(3)=(Player=None,PRI=None,PlayerID=0,LastShot="",LastShotDate="",shotstate=0,bUTDCIOS=False)
      Pi(4)=(Player=None,PRI=None,PlayerID=0,LastShot="",LastShotDate="",shotstate=0,bUTDCIOS=False)
      Pi(5)=(Player=None,PRI=None,PlayerID=0,LastShot="",LastShotDate="",shotstate=0,bUTDCIOS=False)
      Pi(6)=(Player=None,PRI=None,PlayerID=0,LastShot="",LastShotDate="",shotstate=0,bUTDCIOS=False)
      Pi(7)=(Player=None,PRI=None,PlayerID=0,LastShot="",LastShotDate="",shotstate=0,bUTDCIOS=False)
      Pi(8)=(Player=None,PRI=None,PlayerID=0,LastShot="",LastShotDate="",shotstate=0,bUTDCIOS=False)
      Pi(9)=(Player=None,PRI=None,PlayerID=0,LastShot="",LastShotDate="",shotstate=0,bUTDCIOS=False)
      Pi(10)=(Player=None,PRI=None,PlayerID=0,LastShot="",LastShotDate="",shotstate=0,bUTDCIOS=False)
      Pi(11)=(Player=None,PRI=None,PlayerID=0,LastShot="",LastShotDate="",shotstate=0,bUTDCIOS=False)
      Pi(12)=(Player=None,PRI=None,PlayerID=0,LastShot="",LastShotDate="",shotstate=0,bUTDCIOS=False)
      Pi(13)=(Player=None,PRI=None,PlayerID=0,LastShot="",LastShotDate="",shotstate=0,bUTDCIOS=False)
      Pi(14)=(Player=None,PRI=None,PlayerID=0,LastShot="",LastShotDate="",shotstate=0,bUTDCIOS=False)
      Pi(15)=(Player=None,PRI=None,PlayerID=0,LastShot="",LastShotDate="",shotstate=0,bUTDCIOS=False)
      Pi(16)=(Player=None,PRI=None,PlayerID=0,LastShot="",LastShotDate="",shotstate=0,bUTDCIOS=False)
      Pi(17)=(Player=None,PRI=None,PlayerID=0,LastShot="",LastShotDate="",shotstate=0,bUTDCIOS=False)
      Pi(18)=(Player=None,PRI=None,PlayerID=0,LastShot="",LastShotDate="",shotstate=0,bUTDCIOS=False)
      Pi(19)=(Player=None,PRI=None,PlayerID=0,LastShot="",LastShotDate="",shotstate=0,bUTDCIOS=False)
      Pi(20)=(Player=None,PRI=None,PlayerID=0,LastShot="",LastShotDate="",shotstate=0,bUTDCIOS=False)
      Pi(21)=(Player=None,PRI=None,PlayerID=0,LastShot="",LastShotDate="",shotstate=0,bUTDCIOS=False)
      Pi(22)=(Player=None,PRI=None,PlayerID=0,LastShot="",LastShotDate="",shotstate=0,bUTDCIOS=False)
      Pi(23)=(Player=None,PRI=None,PlayerID=0,LastShot="",LastShotDate="",shotstate=0,bUTDCIOS=False)
      Pi(24)=(Player=None,PRI=None,PlayerID=0,LastShot="",LastShotDate="",shotstate=0,bUTDCIOS=False)
      Pi(25)=(Player=None,PRI=None,PlayerID=0,LastShot="",LastShotDate="",shotstate=0,bUTDCIOS=False)
      Pi(26)=(Player=None,PRI=None,PlayerID=0,LastShot="",LastShotDate="",shotstate=0,bUTDCIOS=False)
      Pi(27)=(Player=None,PRI=None,PlayerID=0,LastShot="",LastShotDate="",shotstate=0,bUTDCIOS=False)
      Pi(28)=(Player=None,PRI=None,PlayerID=0,LastShot="",LastShotDate="",shotstate=0,bUTDCIOS=False)
      Pi(29)=(Player=None,PRI=None,PlayerID=0,LastShot="",LastShotDate="",shotstate=0,bUTDCIOS=False)
      Pi(30)=(Player=None,PRI=None,PlayerID=0,LastShot="",LastShotDate="",shotstate=0,bUTDCIOS=False)
      Pi(31)=(Player=None,PRI=None,PlayerID=0,LastShot="",LastShotDate="",shotstate=0,bUTDCIOS=False)
      Spectator=None
      Spectator2=None
      Path=""
      ListenPort=0
      bListen=False
      WebServer=None
      opconf=None
      Config=None
      Level=None
      opmain=None
      GameTypeList=None
      IncludeMaps=None
      ExcludeMaps=None
      IncludeMutators=None
      ExcludeMutators=None
      OtherMutators=None
      URLMutators=""
      MenuPage="menu"
      RootPage="root"
      WelcomePage="welcomepage"
      BlankPage="blankpage"
      CurrentPage="current"
      CurrentMenuPage="current_menu"
      CurrentIndexPage="current_index"
      CurrentPlayersPage="current_players"
      CurrentGamePage="current_game"
      CurrentConsolePage="current_console"
      CurrentConsoleLogPage="current_console_log"
      CurrentConsoleSendPage="current_console_send"
      DefaultSendText="say "
      CurrentMutatorsPage="current_mutators"
      CurrentRestartPage="current_restart"
      CurrentRulesPage="current_rules"
      CurrentQuickSetPage="current_quickset"
      CurrentMvrControlPage="current_mvrcontrol"
      DefaultsPage="defaults"
      DefaultsMenuPage="defaults_menu"
      DefaultsMapsPage="defaults_maps"
      DefaultsRulesPage="defaults_rules"
      DefaultsSettingsPage="defaults_settings"
      DefaultsBotsPage="defaults_bots"
      DefaultsIPPolicyPage="defaults_ippolicy"
      DefaultsRestartPage="defaults_restart"
      DefaultsChangePasswordPage="defaults_changepassword"
      SuperAdminPage="superadmin"
      SuperAdminMenuPage="superadmin_menu"
      SuperAdminServerPage="superadmin_server"
      SuperAdminWebAdminPage="superadmin_adminwebadmin1"
      SuperAdminWebAdminPage2="superadmin_adminwebadmin2"
      SuperAdminWebAdminPage3="superadmin_adminwebadmin3"
      SuperAdminRestartPage="superadmin_restart"
      SuperAdminQuickSetConfigPage="superadmin_quicksetconfig"
      SuperAdminMvrConfigPage="superadmin_mvrconfig"
      SuperAdminASCConfigPage="superadmin_ascconfig"
      OPBanList="banlist"
      DynaList="DynaList"
      OPBanOptions="ob_options"
      EditOPList="editOPList"
      EditUTList="editUTList"
      EditDynaList="editDynaList"
      MessageUHTM="message.uhtm"
      DefaultClass="normalmenu"
      HighlightedClass="selectedmenu"
      ActorsChecked=False
      UTGLEnabled=False
      UTDCEnabled=False
      EMEnabled=False
      OPBanEnabled=False
      MVR2Enabled=False
      bBTScores=False
      ASCActor=None
      IpToCountry=None
      bIpToCountry=False
      bTournament=False
      BanPage=0
      DynaPage=0
}
