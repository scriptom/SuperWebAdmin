/*
    SuperWebAdmin 0.97c
    Copyright (C) 2004-2006 Damian "Rush" Kaczmarek

    This program is free software; you can redistribute and/or modify
    it under the terms of the Open Unreal Mod License version 1.1.
*/

class SuperServerAdminSpectator extends MessagingSpectator config;

struct PlayerMessage
{
	var PlayerReplicationInfo 	PRI;
	var String					Text;
	var Name					Type;
	var PlayerMessage 			Next;	// pointer to next message
};
var ListItem MessageList;

var byte ReceivedMsgNum;
var config byte ReceivedMsgMax;

var config bool bClientMessages;
var config bool bTeamMessages;
var config bool bVoiceMessages;
var config bool bLocalizedMessages;

var bool bBlockLog;
var String LastMsg;

var SuperServerAdmin SWA;

function AddMessage(PlayerReplicationInfo PRI, String S, name Type)
{
	local ListItem TempMsg;
	local int pos, shotstate;
	local string File, temp, Player;

	TempMsg = new(None) class'ListItem';

	pos=InStr(S," is not being checked because of uncompatible OS");
	if(pos != -1)
		SWA.SetUncompatibleOS(Mid(Left(S,pos), 15));
	else if(InStr(S, "screenshot file")!=-1)
	{
		pos=InStr(S,SWA.Config.UTDCLogDir);
		File=Mid(S, pos+len(SWA.Config.UTDCLogDir));
		while(Left(File, 1) == "/")
			File=Mid(File,1);
		pos=InStr(S,"] [");
		temp=Right(S, len(S)-pos-3);
		pos=InStr(temp,"] Creating screenshot file");
		if(pos != -1)
			shotstate=1;
		else
		{
			pos=InStr(temp,"] Finished screenshot file");
			if(pos != -1)
				shotstate=2;
		}
		Player=Left(temp, pos);
		SWA.SetLastShot(Player, File);
		SWA.SetShotState(Player, shotstate);
	}

	if(bBlockLog)
	{
		LastMsg=S;
		bBlockLog=False;
		return;
	}

	TempMsg.Data = FormatMessage(PRI, S, Type);

	if (MessageList == None)
		MessageList = TempMsg;
	else
		MessageList.AddElement(TempMsg);

	if ((ReceivedMsgNum++) >= ReceivedMsgMax)
		MessageList.DeleteElement(MessageList); // delete the first element
}


function String FormatMessage(PlayerReplicationInfo PRI, String Text, name Type)
{
	local String Message;

	// format Say and TeamSay messages
	if (PRI != None) {
		if (Type == 'Say')
			Message = PRI.PlayerName$": "$Text;
		else if (Type == 'TeamSay')
			Message = "["$PRI.PlayerName$"]: "$Text;
		else
			Message = "("$Type$") "$Text;
	}
	else if (Type == 'Console')
		Message = Text;
	else
		Message = "("$Type$") "$Text;

	return Message;
}

function ClientMessage( coerce string S, optional name Type, optional bool bBeep )
{
	if (bClientMessages)
		AddMessage(None, S, Type);
}

function TeamMessage( PlayerReplicationInfo PRI, coerce string S, name Type, optional bool bBeep )
{
	if (bTeamMessages)
		AddMessage(PRI, S, Type);
}

function ClientVoiceMessage(PlayerReplicationInfo Sender, PlayerReplicationInfo Recipient, name messagetype, byte messageID)
{
	// do nothing?
}

function ReceiveLocalizedMessage( class<LocalMessage> Message, optional int Switch, optional PlayerReplicationInfo RelatedPRI_1, optional PlayerReplicationInfo RelatedPRI_2, optional Object OptionalObject )
{
	// do nothing?
}

function string ServerMutate(string MutateString, optional bool OutPut)
{
	local String Str;
	local Mutator Mut;

	if(OutPut)
		bBlockLog=True;
	Mut = Level.Game.BaseMutator;
//	While(Mut.NextMutator!=None)
//	{
		Mut.Mutate(MutateString, Self);
//		Mut = Mut.NextMutator;
//	}

	Str=LastMsg;

	if(OutPut)
	{
		return Str;
	}
	else
		return "";
}

defaultproperties
{
      MessageList=None
      ReceivedMsgNum=0
      ReceivedMsgMax=32
      bClientMessages=True
      bTeamMessages=True
      bVoiceMessages=False
      bLocalizedMessages=True
      bBlockLog=False
      LastMsg=""
      SWA=None
}
