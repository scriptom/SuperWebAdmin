/*
    SuperWebAdmin 0.97c
    Copyright (C) 2004-2006 Damian "Rush" Kaczmarek

    This program is free software; you can redistribute and/or modify
    it under the terms of the Open Unreal Mod License version 1.1.
*/

class SWAConnection expands WebConnection;

var SWAServer WebServer;
var string ReceivedData;

var SWARequest Request;
var SWAResponse Response;
var SuperServerAdmin SWAApplication;
var WebApplication Application;

var int RawBytesExpecting;

event Accepted()
{
	WebServer = SWAServer(Owner);

	SetTimer(30, False);
}

event Closed()
{
	Destroy();
}

event Timer()
{
	Close();
}

event ReceivedText( string Text )
{
	local int i;
	local string S;

	ReceivedData = ReceivedData $ Text;
	if(RawBytesExpecting > 0)
	{
		RawBytesExpecting -= Len(Text);
		CheckRawBytes();

		return;
	}

	// remove a LF which arrived in a new packet
	// and thus didn't get cleaned up by the code below
	if(Left(ReceivedData, 1) == Chr(10))
		ReceivedData = Mid(ReceivedData, 1);
	i = InStr(ReceivedData, Chr(13));
	while(i != -1)
	{
		S = Left(ReceivedData, i);
		i++;
		// check for any LF following the CR.
		if(Mid(ReceivedData, i, 1) == Chr(10))
			i++;

		ReceivedData = Mid(ReceivedData, i);

		ReceivedLine(S);

		if(LinkState != STATE_Connected)
			return;
		if(RawBytesExpecting > 0)
		{
			CheckRawBytes();
			return;
		}

		i = InStr(ReceivedData, Chr(13));
	}
}

function ReceivedLine(string S)
{
	if(Left(S, 4) ~= "GET ")
		ProcessGet(S);
	else if(Left(S, 5) ~= "POST ")
		ProcessPost(S);
	else if(S == "")
		EndOfHeaders();
	else if(Request != None)
		Request.ProcessHeaderString(S);
}

function ProcessGet(string S)
{
	local int i;
	local string D;

	//ignore the search engines :P we don't anyone to sniff here, do we ?
	if(InStr(S, "robots.txt") != -1)
		Close();

	if(Request == None)
		CreateResponseObject();

	Request.RequestType = Request_GET;
	S = Mid(S, 4);
	while(Left(S, 1) == " ")
		S = Mid(S, 1);

	i = InStr(S, " ");

	if(i != -1)
		S = Left(S, i);

	i = InStr(S, "?");
	if(i != -1)
	{
		Request.DecodeFormData(Mid(S, i+1));
		S = Left(S, i);
	}

	Application = WebServer.GetApplication(S, Request.URI);
	if(Application == None)
	{
		SWAApplication = WebServer.SWA;
		Request.URI = S;
	}
}

function ProcessPost(string S)
{
	local int i;

	if(Request == None)
		CreateResponseObject();

	Request.RequestType = Request_POST;

	S = Mid(S, 5);
	while(Left(S, 1) == " ")
		S = Mid(S, 1);

	i = InStr(S, " ");

	if(i != -1)
		S = Left(S, i);

	i = InStr(S, "?");
	if(i != -1)
	{
		Request.DecodeFormData(Mid(S, i+1));
		S = Left(S, i);
	}

	Application = WebServer.GetApplication(S, Request.URI);
	if(Application == None)
	{
		SWAApplication = WebServer.SWA;
		Request.URI = S;
	}
}

function CreateResponseObject()
{
	local string ClientIP;
	local int i;

	Request = new(None) class'SWARequest';

	ClientIP = IpAddrToString(RemoteAddr);
	i = InStr(ClientIP, ":");
	if(i != -1)
		ClientIP = Left(ClientIP, i);

	Request.ClientIP = ClientIP;

	Response = new(None) class'SWAResponse';
	Response.Request = Request;
	Response.Connection = Self;
}

function EndOfHeaders()
{
	if(Response == None)
	{
		CreateResponseObject();
		Response.HTTPError(400); // Bad Request
		Cleanup();
		return;
	}

//	if(Application == None)
//	{
//		Response.HTTPError(404); // FNF
//		Cleanup();
//		return;
//	}

	if(Request.ContentLength != 0 && Request.RequestType == Request_POST)
	{
		RawBytesExpecting = Request.ContentLength;
		RawBytesExpecting -= Len(ReceivedData);
		CheckRawBytes();
	}
	else
	{
		if(Application != None)
			Application.Query(Request, Response);
		else
			SWAApplication.Query(Request, Response);
		Cleanup();
	}
}

function CheckRawBytes()
{
	if(RawBytesExpecting <= 0)
	{
		if(!(Request.ContentType ~= "application/x-www-form-urlencoded"))
		{
			Log("SWA: Unknown form data content-type: "$Request.ContentType);
			Response.HTTPError(400); // Can't deal with this type of form data
		}
		else
		{
			Request.DecodeFormData(ReceivedData);
			if(Application != None)
				Application.Query(Request, Response);
			else
				SWAApplication.Query(Request, Response);
			ReceivedData = "";
		}
		Cleanup();
	}
}

function Cleanup()
{
	if(Request != None)
		Request = None;

	if(Response != None)
	{
		Response.Connection = None;
		Response = None;
	}

	if(Application != None)
		Application = None;

	Close();
}

defaultproperties
{
      WebServer=None
      ReceivedData=""
      Request=None
      Response=None
      SWAApplication=None
      Application=None
      RawBytesExpecting=0
}
