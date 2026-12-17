/*
    SuperWebAdmin 0.97c
    Copyright (C) 2004-2006 Damian "Rush" Kaczmarek

    This program is free software; you can redistribute and/or modify
    it under the terms of the Open Unreal Mod License version 1.1.
*/

class SWAResponse expands WebResponse;

var SWAConnection Connection;
var bool bSentText; // used to warn headers already sent
var bool bSentResponse;
var bool bSendStarted;
var bool bTestmode;
var bool bUTDCScreenshot;

var string EncInput;
var int EncCount;
var byte DecBuffer[255];
var int DecBufferCount;
var WebRequest Request;

event SendText(string Text, optional bool bNoCRLF)
{
	if(!bSentText)
	{
		SendStandardHeaders();
		bSentText = True;
	}

	if(bNoCRLF)
		Connection.SendText(Text);
	else
		Connection.SendText(Text$Chr(13)$Chr(10));
}

function DecodeScreenshot(string File)
{
	local int last;
	bUTDCScreenshot=True;
	IncludeBinaryFile(File);
	Base64DecodeSend();
	if(EncInput != "")
	{
		Connection.SendBinary(DecBufferCount, DecBuffer);
		DecBufferCount=0;
		EncInput="";
	}
	bUTDCScreenshot=False;
}

event SendBinary(int Count, byte B[255])
{
	local int i, SecBCount;
	local byte SecB[255];
	local byte NullPos;
	local string Temp, Temp2;

	if(bTestmode)
		bSendStarted=True;
	else if(bUTDCScreenshot)
	{
		for(i=0;i<Count;i++)
			if((Chr(B[i]) >= "A" && Chr(B[i]) <= "Z") || (Chr(B[i]) >= "a" && Chr(B[i]) <= "z") || (Chr(B[i]) >= "0" && Chr(B[i]) <= "9") || Chr(B[i]) == "=" || Chr(B[i]) == "/" || Chr(B[i]) == "+")
			{
				EncInput = EncInput$Chr(B[i]);
				if(++EncCount == 4096)
				{
					Base64DecodeSend();
					EncInput = "";
					EncCount=0;
				}
			}
	}
	else
		Connection.SendBinary(Count, B);
}

function bool CheckSendStarted()
{
	local bool temp;

	temp=bSendStarted;
	bSendStarted=False;
	return temp;
}

function HTTPHeader(string Header)
{
//	if(bSentText)
//		Log("Can't send headers - already called SendText()");

	Connection.SendText(Header$Chr(13)$Chr(10));
}

function SendStandardHeaders( optional string ContentType, optional bool bCache )
{
	if(ContentType == "")
		ContentType = "text/html";
	if(!bSentResponse)
		HTTPResponse("HTTP/1.1 200 OK");
	HTTPHeader("Server: SuperWebAdmin Web Server "$class'SWAVersion'.default.Version$" ("$class'SWAVersion'.default.Build$") by [es]Rush & telfakiu a.k.a. D4RR3N");
	HTTPHeader("Content-Type: "$ContentType);
	if(ContentType=="text/html")
		HTTPHeader("Cache-Control: no-cache");
	HTTPHeader("Connection: Close"); /* server does not support KeepAlive */
	HTTPHeader("");
	bSentText = True;
}

function bool FileExists(string File)
{
	if(File == "")
		return false;

	bTestmode = True;
	IncludeBinaryFile(File);
	//Base64DecodeSend();
	bTestmode = False;
	return CheckSendStarted();
}

/* The version using native code - smth is wrong */
/*function Base64DecodeSend()
{
	local int i;
	local byte B[255];

	log("1 -"$Left(EncInput, 100));
	EncInput=Request.DecodeBase64(EncInput);
	log("2 - "$Left(EncInput, 100));

	for(i=0;i<255;i++)
	{
		B[i]=asc(Left(EncInput, 1));
		EncInput=Mid(EncInput, 1);
		if(i==254 || EncInput == "")
		{
			Connection.SendBinary(i, B);
			if(EncInput == "")
				return;
		}
	}
}*/

/* My own Base64Decode code */
function Base64DecodeSend()
{
	local string output;
	local byte chr1, chr2, chr3;
	local byte enc1, enc2, enc3, enc4;
	local int i, strlen;
	local string keyStr;

	strlen = len(EncInput);
	keyStr = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/=";
	i = 0;

	do {
		enc1 = InStr(keyStr, Mid(EncInput, i++, 1));
		enc2 = InStr(keyStr, Mid(EncInput, i++, 1));
		enc3 = InStr(keyStr, Mid(EncInput, i++, 1));
		enc4 = InStr(keyStr, Mid(EncInput, i++, 1));

		chr1 = (enc1 << 2) | (enc2 >> 4);
		chr2 = ((enc2 & 15) << 4) | (enc3 >> 2);
		chr3 = ((enc3 & 3) << 6) | enc4;

		DecBuffer[DecBufferCount++]=chr1;
		if(DecBufferCount==255)
		{
			Connection.SendBinary(DecBufferCount, DecBuffer);
			DecBufferCount=0;
		}
		if (enc3 != 64)
		{
			DecBuffer[DecBufferCount++]=chr2;
			if(DecBufferCount==255)
			{
				Connection.SendBinary(DecBufferCount, DecBuffer);
				DecBufferCount=0;
			}
		}
		if (enc4 != 64)
		{
			DecBuffer[DecBufferCount++]=chr3;
			if(DecBufferCount==255)
			{
				Connection.SendBinary(DecBufferCount, DecBuffer);
				DecBufferCount=0;
			}
		}

		chr1 = 0; chr2 = 0; chr3 = 0;
		enc1 = 0; enc2 = 0; enc3 = 0; enc4 = 0;
	} until (i >= strlen);
}


function FailAuthentication(string Realm)
{
        HTTPError(401, Realm);
}

function HTTPError(int ErrorNum, optional string Data)
{
	switch(ErrorNum)
	{
		case 400:
			HTTPResponse("HTTP/1.1 400 Bad Request");
			SendText("<TITLE>400 Bad Request</TITLE><H1>400 Bad Request</H1>If you got this error from a standard web browser, please mail jack@epicgames.com and submit a bug report.");
			break;
		case 401:
			HTTPResponse("HTTP/1.1 401 Unauthorized");
			HTTPHeader("WWW-authenticate: basic realm=\""$Data$"\"");
			SendText("<title>401 Unauthorized</title><h1>401 Unauthorized</h1>");
			break;
		case 404:
			HTTPResponse("HTTP/1.1 404 Object Not Found");
			SendText("<h1>404 File Not Found</TITLE><H1>404 File Not Found</h1>The URL you requested was not found.");
			break;
		default:
			break;
	}
}

function HTTPResponse(string Header)
{
	HTTPHeader(Header);
	bSentResponse = True;
}

defaultproperties
{
      Connection=None
      bSentText=False
      bSentResponse=False
      bSendStarted=False
      bTestmode=False
      bUTDCScreenshot=False
      EncInput=""
      EncCount=0
      DecBuffer(0)=0
      DecBuffer(1)=0
      DecBuffer(2)=0
      DecBuffer(3)=0
      DecBuffer(4)=0
      DecBuffer(5)=0
      DecBuffer(6)=0
      DecBuffer(7)=0
      DecBuffer(8)=0
      DecBuffer(9)=0
      DecBuffer(10)=0
      DecBuffer(11)=0
      DecBuffer(12)=0
      DecBuffer(13)=0
      DecBuffer(14)=0
      DecBuffer(15)=0
      DecBuffer(16)=0
      DecBuffer(17)=0
      DecBuffer(18)=0
      DecBuffer(19)=0
      DecBuffer(20)=0
      DecBuffer(21)=0
      DecBuffer(22)=0
      DecBuffer(23)=0
      DecBuffer(24)=0
      DecBuffer(25)=0
      DecBuffer(26)=0
      DecBuffer(27)=0
      DecBuffer(28)=0
      DecBuffer(29)=0
      DecBuffer(30)=0
      DecBuffer(31)=0
      DecBuffer(32)=0
      DecBuffer(33)=0
      DecBuffer(34)=0
      DecBuffer(35)=0
      DecBuffer(36)=0
      DecBuffer(37)=0
      DecBuffer(38)=0
      DecBuffer(39)=0
      DecBuffer(40)=0
      DecBuffer(41)=0
      DecBuffer(42)=0
      DecBuffer(43)=0
      DecBuffer(44)=0
      DecBuffer(45)=0
      DecBuffer(46)=0
      DecBuffer(47)=0
      DecBuffer(48)=0
      DecBuffer(49)=0
      DecBuffer(50)=0
      DecBuffer(51)=0
      DecBuffer(52)=0
      DecBuffer(53)=0
      DecBuffer(54)=0
      DecBuffer(55)=0
      DecBuffer(56)=0
      DecBuffer(57)=0
      DecBuffer(58)=0
      DecBuffer(59)=0
      DecBuffer(60)=0
      DecBuffer(61)=0
      DecBuffer(62)=0
      DecBuffer(63)=0
      DecBuffer(64)=0
      DecBuffer(65)=0
      DecBuffer(66)=0
      DecBuffer(67)=0
      DecBuffer(68)=0
      DecBuffer(69)=0
      DecBuffer(70)=0
      DecBuffer(71)=0
      DecBuffer(72)=0
      DecBuffer(73)=0
      DecBuffer(74)=0
      DecBuffer(75)=0
      DecBuffer(76)=0
      DecBuffer(77)=0
      DecBuffer(78)=0
      DecBuffer(79)=0
      DecBuffer(80)=0
      DecBuffer(81)=0
      DecBuffer(82)=0
      DecBuffer(83)=0
      DecBuffer(84)=0
      DecBuffer(85)=0
      DecBuffer(86)=0
      DecBuffer(87)=0
      DecBuffer(88)=0
      DecBuffer(89)=0
      DecBuffer(90)=0
      DecBuffer(91)=0
      DecBuffer(92)=0
      DecBuffer(93)=0
      DecBuffer(94)=0
      DecBuffer(95)=0
      DecBuffer(96)=0
      DecBuffer(97)=0
      DecBuffer(98)=0
      DecBuffer(99)=0
      DecBuffer(100)=0
      DecBuffer(101)=0
      DecBuffer(102)=0
      DecBuffer(103)=0
      DecBuffer(104)=0
      DecBuffer(105)=0
      DecBuffer(106)=0
      DecBuffer(107)=0
      DecBuffer(108)=0
      DecBuffer(109)=0
      DecBuffer(110)=0
      DecBuffer(111)=0
      DecBuffer(112)=0
      DecBuffer(113)=0
      DecBuffer(114)=0
      DecBuffer(115)=0
      DecBuffer(116)=0
      DecBuffer(117)=0
      DecBuffer(118)=0
      DecBuffer(119)=0
      DecBuffer(120)=0
      DecBuffer(121)=0
      DecBuffer(122)=0
      DecBuffer(123)=0
      DecBuffer(124)=0
      DecBuffer(125)=0
      DecBuffer(126)=0
      DecBuffer(127)=0
      DecBuffer(128)=0
      DecBuffer(129)=0
      DecBuffer(130)=0
      DecBuffer(131)=0
      DecBuffer(132)=0
      DecBuffer(133)=0
      DecBuffer(134)=0
      DecBuffer(135)=0
      DecBuffer(136)=0
      DecBuffer(137)=0
      DecBuffer(138)=0
      DecBuffer(139)=0
      DecBuffer(140)=0
      DecBuffer(141)=0
      DecBuffer(142)=0
      DecBuffer(143)=0
      DecBuffer(144)=0
      DecBuffer(145)=0
      DecBuffer(146)=0
      DecBuffer(147)=0
      DecBuffer(148)=0
      DecBuffer(149)=0
      DecBuffer(150)=0
      DecBuffer(151)=0
      DecBuffer(152)=0
      DecBuffer(153)=0
      DecBuffer(154)=0
      DecBuffer(155)=0
      DecBuffer(156)=0
      DecBuffer(157)=0
      DecBuffer(158)=0
      DecBuffer(159)=0
      DecBuffer(160)=0
      DecBuffer(161)=0
      DecBuffer(162)=0
      DecBuffer(163)=0
      DecBuffer(164)=0
      DecBuffer(165)=0
      DecBuffer(166)=0
      DecBuffer(167)=0
      DecBuffer(168)=0
      DecBuffer(169)=0
      DecBuffer(170)=0
      DecBuffer(171)=0
      DecBuffer(172)=0
      DecBuffer(173)=0
      DecBuffer(174)=0
      DecBuffer(175)=0
      DecBuffer(176)=0
      DecBuffer(177)=0
      DecBuffer(178)=0
      DecBuffer(179)=0
      DecBuffer(180)=0
      DecBuffer(181)=0
      DecBuffer(182)=0
      DecBuffer(183)=0
      DecBuffer(184)=0
      DecBuffer(185)=0
      DecBuffer(186)=0
      DecBuffer(187)=0
      DecBuffer(188)=0
      DecBuffer(189)=0
      DecBuffer(190)=0
      DecBuffer(191)=0
      DecBuffer(192)=0
      DecBuffer(193)=0
      DecBuffer(194)=0
      DecBuffer(195)=0
      DecBuffer(196)=0
      DecBuffer(197)=0
      DecBuffer(198)=0
      DecBuffer(199)=0
      DecBuffer(200)=0
      DecBuffer(201)=0
      DecBuffer(202)=0
      DecBuffer(203)=0
      DecBuffer(204)=0
      DecBuffer(205)=0
      DecBuffer(206)=0
      DecBuffer(207)=0
      DecBuffer(208)=0
      DecBuffer(209)=0
      DecBuffer(210)=0
      DecBuffer(211)=0
      DecBuffer(212)=0
      DecBuffer(213)=0
      DecBuffer(214)=0
      DecBuffer(215)=0
      DecBuffer(216)=0
      DecBuffer(217)=0
      DecBuffer(218)=0
      DecBuffer(219)=0
      DecBuffer(220)=0
      DecBuffer(221)=0
      DecBuffer(222)=0
      DecBuffer(223)=0
      DecBuffer(224)=0
      DecBuffer(225)=0
      DecBuffer(226)=0
      DecBuffer(227)=0
      DecBuffer(228)=0
      DecBuffer(229)=0
      DecBuffer(230)=0
      DecBuffer(231)=0
      DecBuffer(232)=0
      DecBuffer(233)=0
      DecBuffer(234)=0
      DecBuffer(235)=0
      DecBuffer(236)=0
      DecBuffer(237)=0
      DecBuffer(238)=0
      DecBuffer(239)=0
      DecBuffer(240)=0
      DecBuffer(241)=0
      DecBuffer(242)=0
      DecBuffer(243)=0
      DecBuffer(244)=0
      DecBuffer(245)=0
      DecBuffer(246)=0
      DecBuffer(247)=0
      DecBuffer(248)=0
      DecBuffer(249)=0
      DecBuffer(250)=0
      DecBuffer(251)=0
      DecBuffer(252)=0
      DecBuffer(253)=0
      DecBuffer(254)=0
      DecBufferCount=0
      Request=None
}
