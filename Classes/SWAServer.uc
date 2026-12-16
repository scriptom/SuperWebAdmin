/*
    SuperWebAdmin 0.97c
    Copyright (C) 2004-2006 Damian "Rush" Kaczmarek

    This program is free software; you can redistribute and/or modify
    it under the terms of the Open Unreal Mod License version 1.1.
*/

class SWAServer expands WebServer;

var SuperServerAdmin SWA;

var int ConnectionCount;
var SWAConfig Config;
var SWAPlayerNotify PlayerNotify;

var WebApplication ExtApplications[10]; // I know that I could use Applications[], but I will use that var for some other things

/*function bool CheckExternalPages(WebRequest Request, WebResponse Response)
{
	local int i, j, k;
	local string sURI, sPath;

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

	sURI=Mid(Request.URI, 1);
	for(i=0;i<10;i++)
	{
		if(Applications[i] == None)
			continue;

		sPath=Applications[i].Path;
		if(InStr(sPath, sURI) != -1)
		{
			for(j=0;i<Config.ElementsNum(sPath, ",");j++)
			{
				if(Config.SepLeft(Config.SelElem(sURI, j+1, ",")) ~= sURI)
				{
					Applications[i].Query(Request, Response);
					return true;
				}
			}
		}
	}
	return false;
}*/

function BeginPlay()
{
	local int i;
	local class<WebApplication> ApplicationClass;
	local IpAddr l;
	local string s;

	Config=new(None) class'SWAConfig';

	for(i=0;i<10;i++)
	{
		if(Config.Applications[i] == "")
			break;

		ApplicationClass = class<WebApplication>(DynamicLoadObject(Config.Applications[i], class'Class'));
		if(ApplicationClass != None)
		{
			ExtApplications[i] = New(None) ApplicationClass;
			ExtApplications[i].Level = Level;
			ExtApplications[i].WebServer = Self;
			ExtApplications[i].Path = ApplicationPaths[i];
			ExtApplications[i].Init();
		}
	}
	SWA = spawn(class'SuperServerAdmin');
	SWA.Config = Config;
	SWA.Level = Level;
	SWA.WebServer = Self;
	SWA.Path = "/";
	if(Config.bOPBanEnabled || !Config.bForceUTDCModeOff)
	{
		PlayerNotify = spawn(class'SWAPlayerNotify');
		PlayerNotify.SWA = SWA;
		PlayerNotify.Config = Config;
	}
	SWA.ListenPort=BindPort( Config.ListenPort );
	SWA.bListen=Listen();
	SWA.Init();
	Log("SWA: SuperWebAdmin "$class'SWAVersion'.default.Version$" (build "$class'SWAVersion'.default.Build$") loaded.");
}

event Destroyed()
{
	Super.Destroyed();
	if(PlayerNotify != None)
		PlayerNotify.Destroy();
	SWA.Cleanup();
	SWA.Level = None;
	SWA.WebServer = None;
	SWA = None;
}

event GainedChild( Actor C )
{
//	Super.GainedChild(C);
	ConnectionCount++;

	// if too many connections, close down listen.
	if(Config.MaxConnections > 0 && ConnectionCount > Config.MaxConnections && LinkState == STATE_Listening)
	{
		Log("SWA: Too many connections, reached limit of "$Config.MaxConnections$" - closing down Listen.");
		Close();
	}
}

event LostChild( Actor C )
{
//	Super.LostChild(C);
	ConnectionCount--;

	// if closed due to too many connections, start listening again.
	if(ConnectionCount >= Config.MaxConnections && LinkState != STATE_Listening)
	{
		Log("SWA: Listening again - connections have been closed.");
		Listen();
	}
}

function string FixIpAddr(string IP)
{
	local IpAddr Addr;
	local int i;
	local String StrAddr;

	if(!StringToIpAddr(IP, Addr))
		return "";
	StrAddr=IpAddrToString(Addr);
	i = InStr(StrAddr, ":");
	if(i != -1)
		StrAddr = Left(StrAddr, i);
	else
		return "";
	return StrAddr;
}

function WebApplication GetApplication(string URI, out string SubURI)
{
	local int i, l;

	SubURI = "";
	for(i=0;i<10;i++)
	{
		if(Config.ApplicationPaths[i] != "")
		{
			l = Len(Config.ApplicationPaths[i]);
			if(Left(URI, l) == Config.ApplicationPaths[i] && (Len(URI) == l || Mid(URI, l, 1) == "/"))
			{
				SubURI = Mid(URI, l);
				return ExtApplications[i];
			}
		}
	}
	return None;
}

defaultproperties
{
      SWA=None
      ConnectionCount=0
      Config=None
      PlayerNotify=None
      ExtApplications(0)=None
      ExtApplications(1)=None
      ExtApplications(2)=None
      ExtApplications(3)=None
      ExtApplications(4)=None
      ExtApplications(5)=None
      ExtApplications(6)=None
      ExtApplications(7)=None
      ExtApplications(8)=None
      ExtApplications(9)=None
      AcceptClass=Class'SuperWebAdmin.SWAConnection'
}
