///////////////////////////////////////////////////////////////////////////
//
// Unreal Tournament Ban List Extender
// -----------------------------------
//
// Programmed by PurplePants@purplemetalflake.co.uk
//
// Copyright © PurplePants, 2002-2004
//
// Configuration class (SuperWebAdmin.OPBanConfig)
//
// This config actor provides the base for the derived
// actors that use specific config files. Do not use this
// class!
//
//////////////////////////////////////////////////////////////////////////

class OPBanConfig extends Actor;

var string	sApplication, sVersion;

var config string	IPPolicies[250];
var config string   DynaPolicies[250];

var config bool		bCleanPolicy;
var config bool		bKickPlayers;
var config bool		bAnnounceKicks;
var config string	AnnounceTag;

var config int      DefBanMaps;       // Default ban map count
var config int      DefBanDays;       // Default ban day count
var config int      CheckDay;         // Day we last checked what day it is

// Name/pass for automatons
var config string	sAutoName;
var config string	sAutoPass;

// Clean up the UT banlist
function CleanBans()
{
	local int	i, j, IPcnt;
	local int	MaxBans, MaxUTBans;

	MaxBans = ArrayCount(IPPolicies) - 1;
	MaxUTBans = ArrayCount(Level.Game.IPPolicies) - 1;

	Log(sApplication $ ": Cleaning Bans (" $MaxBans$" max)");

	// Start by counting
	for (IPcnt = 0; IPcnt <= MaxUTBans && Level.Game.IPPolicies[IPcnt] != ""; IPcnt++) ;

	// A list with less than 10 slots spare requires cleaning
	if (IPcnt > (MaxUTBans - 10))
		{
		// Nip through the extended list looking for the start of the empties
		for (i = 0; i < MaxBans && IPcnt > (MaxUTBans - 10); i++)
			{
			// Copy all the excess to the extended list....
			if (IPPolicies[i] == "")
				{
				// ...from the start of the UT list
				IPPolicies[i] = Level.Game.IPPolicies[1];
				Log(sApplication $ ": moved policy " $IPPolicies[i]);
				// Move later policies to replace the ones we took out
				for (j = 1; j < MaxUTBans; j++)	// 0 = ACCEPT * - don't remove this!
					{
					Level.Game.IPPolicies[j] = Level.Game.IPPolicies[j + 1];
					}
				Level.Game.IPPolicies[MaxUTBans] = "";
				IPcnt--;
				}
			}
		Level.Game.SaveConfig();
		SaveConfig();
		}
}

// CheckDynaPolicy - given an IP address, run through the dynamic banlist
// to see if there's a match, returning the array index of the ban if found
// or -1 if there is no match
function int CheckDynaPolicy(string Address)
{
    local int  i, marker, MaxBans;

    MaxBans = ArrayCount(DynaPolicies);

    for (i = 0; i < MaxBans; i++)
		{
		marker = InStr(DynaPolicies[i], "*");
		if (marker != -1)
			{
			if (Left(Address, marker) == Left(DynaPolicies[i], marker))
				return(i);
			}
		else
			{
			marker = InStr(DynaPolicies[i], "=");
			if (marker > 0)
				{
				if (Address == Left(DynaPolicies[i], marker))
					return(i);
				}
			else
				return(-1);
			}
		}

    return(-1);
}

// CheckIPPolicy - given an IP address, run through the extended banlist
// to see if there's a match, returning aye (==OK) or nay (==ban)
function bool CheckIPPolicy(string Address)
{
	local int i, j, LastMatchingPolicy;
	local string Policy, Mask;
	local bool bAcceptAddress, bAcceptPolicy;
	local int	MaxBans;

	MaxBans = ArrayCount(IPPolicies);

	// strip port number
	j = InStr(Address, ":");
	if (j != -1)
		Address = Left(Address, j);

	bAcceptAddress = True;
	for (i=0; i<MaxBans && IPPolicies[i] != ""; i++)
		{
		j = InStr(IPPolicies[i], ",");
		if (j==-1)
			continue;
		Policy = Left(IPPolicies[i], j);
		Mask = Mid(IPPolicies[i], j+1);
		if (Policy ~= "ACCEPT")
			bAcceptPolicy = True;
		else
			if (Policy ~= "DENY")
			bAcceptPolicy = False;
		else
			continue;

		j = InStr(Mask, "*");
		if (j != -1)
			{
			if (Left(Mask, j) == Left(Address, j))
				{
				bAcceptAddress = bAcceptPolicy;
				LastMatchingPolicy = i;
				}
			}
		else
			{
			if (Mask == Address)
				{
				bAcceptAddress = bAcceptPolicy;
				LastMatchingPolicy = i;
				}
			}
		}

	return (bAcceptAddress);
}

// Deal with updating dynamic ban periods. Called whenever a day or map has
// passed, this function figures out if any dynamic ban has expired and, if
// so, removes 'em from the ban list.
function AdjustDynaPeriods(bool OneDay, bool OneMap)
{
    local int        i, j;
    local int        MaxBans;
    local string     IP;
    local int        Days, Maps;
    local string     comment;

    MaxBans = ArrayCount(DynaPolicies) - 1;

    Log(sApplication $ ": Adjustin Bans ("$(MaxBans - 1)$" max) Days: "$OneDay$", Maps: "$OneMap);

    for (i = 0; i <= MaxBans; i++)
        {
        // Run through the dynamic ban array.
        // Get the data for this ban...
        ExtractDynaData(i, IP, Days, Maps, comment);

        // No IP address means end of list
        if (IP == "")
           break;

        // Deal with a day period...
        if (OneDay)
           {
           if (Days > 0)
              Days--;
           }

        // And/or a map period...
        if (OneMap)
           {
           if (Maps > 0)
              Maps--;
           }

        // No day or map counts means any ban has expired, so...
        if ((Days == 0) && (Maps == 0))
           {
           Log(sApplication$": Removing expired ban - "$IP);

           // Move all hogher bans down over this one
           for (j = i; j < MaxBans; j++)
               DynaPolicies[j] = DynaPolicies[j + 1];

           // Blank out where last ban was
           DynaPolicies[MaxBans] = "";

           // Rerun loop to check the one we just moved down!
           if (i > 0)
              i--;
           }
        else
            SetDynaData(i, IP, Days, Maps, comment); // No ban expired, so update details
        }

    SaveConfig();         // Make sure the system remembers our changes!
}

// Retrieve the ban data associate with some entry in the dynamic ban list.
function ExtractDynaData(int BanIndex, out string IP, out int Days, out int Maps, out string comment)
{
    local int        IPDelim, DaysDelim, MapsDelim;
    local string     BanData;

    IP = "";
    Days = 0;
    Maps = 0;

    if (BanIndex < ArrayCount(DynaPolicies))
        {
        BanData = DynaPolicies[BanIndex];
        IPDelim = InStr(BanData, "=");
        if (IPDelim > 0)
            {
            IP = Left(DynaPolicies[BanIndex], IPDelim);
            DaysDelim = InStr(BanData, ",");
            MapsDelim = InStr(BanData, "!");
            if (DaysDelim > 0)
                {
                Days = int(Mid(BanData, IPDelim + 1, DaysDelim - IPDelim - 1));
                if (MapsDelim > 0)
                    {
                    Maps = int(Mid(BanData, DaysDelim + 1, MapsDelim - DaysDelim - 1));
                    comment = Mid(BanData, MapsDelim + 1);
                    }
                else
                    {
                    Maps = int(Mid(BanData, DaysDelim + 1));
                    comment = "";
                    }
                }
            }
        }
}

// Set the ban data associated with a particular item in the dynamic ban list
function SetDynaData(int BanIndex, string IP, int Days, int Maps, string comment)
{
    if (BanIndex < ArrayCount(DynaPolicies))
        {
        if (comment == "")
            DynaPolicies[BanIndex] = IP$"="$Days$","$Maps;
        else
            DynaPolicies[BanIndex] = IP$"="$Days$","$Maps$"!"$comment;
        SaveConfig();
        }
}

// Add a dynamic ban
function int AddDynaBan(string IP, int BanDays, int BanMaps, string comment)
{
    local int        i, MaxBans;
    local string     sTemp;

    for (i = 0; i < ArrayCount(DynaPolicies); i++)
        {
        if (DynaPolicies[i] == "")
            {
            SetDynaData(i, IP, BanDays, BanMaps, comment);
            sTemp = "Added ban - "$IP$" Days/Maps = "$BanDays$"/"$BanMaps$" "$comment;
            SaveConfig();         // Make sure the system remembers our changes!
            log(sApplication$": "$sTemp);
            return(i);
            }
        }
    sTemp = "Unable to add new ban ("$IP$") - list full";
    log(sApplication$": "$sTemp);
    return(-1);
}

function int AddIPPolicy(string IP, bool bDeny)
{
    local int        i, MaxBans;
    local string     sTemp, sPolicy;

    if (bDeny)
       sPolicy = "DENY";
    else
       sPolicy = "ACCEPT";

    for (i = 0; i < ArrayCount(IPPolicies); i++)
        {
        if (IPPolicies[i] == "")
            {
            IPPolicies[i] = sPolicy$","$IP;
            sTemp = "Added policy - "$sPolicy$","$IP;
            SaveConfig();         // Make sure the system remembers our changes!
            log(sApplication$": "$sTemp);
            return(i);
            }
        }
    sTemp = "Unable to add new policy ("$sPolicy$","$IP$") - list full";
    log(sApplication$": "$sTemp);
    return(-1);

}

function KickPlayer(PlayerPawn Target, int BanIndex)
{
    local string        BanIP, PlayerIP, PlayerNick;
    local int           BanDays, BanMaps;
    local string        sTemp, comment;

    PlayerNick = Target.PlayerReplicationInfo.PlayerName;
    PlayerIP = Target.GetPlayerNetworkAddress();
    PlayerIP = Left(PlayerIP, InStr(PlayerIP,":"));

    if (BanIndex != -1)
        {
        ExtractDynaData(BanIndex, BanIP, BanDays, BanMaps, comment);
        sTemp = "kicked "$PlayerIP$" ("$PlayerNick$") - banned (days/maps = "$BanDays$"/"$BanMaps$")";
        }
    else
        sTemp = "kicked "$PlayerIP$" ("$PlayerNick$")";
    Target.ClientMessage("You are currently banned on this server.");
    log(sApplication$": "$sTemp$" "$comment);
    if (bAnnounceKicks)
       BroadcastMessage(AnnounceTag$": "$sTemp);
    Target.Destroy();
}

defaultproperties
{
      sApplication=""
      sVersion=""
      IPPolicies(0)=""
      IPPolicies(1)=""
      IPPolicies(2)=""
      IPPolicies(3)=""
      IPPolicies(4)=""
      IPPolicies(5)=""
      IPPolicies(6)=""
      IPPolicies(7)=""
      IPPolicies(8)=""
      IPPolicies(9)=""
      IPPolicies(10)=""
      IPPolicies(11)=""
      IPPolicies(12)=""
      IPPolicies(13)=""
      IPPolicies(14)=""
      IPPolicies(15)=""
      IPPolicies(16)=""
      IPPolicies(17)=""
      IPPolicies(18)=""
      IPPolicies(19)=""
      IPPolicies(20)=""
      IPPolicies(21)=""
      IPPolicies(22)=""
      IPPolicies(23)=""
      IPPolicies(24)=""
      IPPolicies(25)=""
      IPPolicies(26)=""
      IPPolicies(27)=""
      IPPolicies(28)=""
      IPPolicies(29)=""
      IPPolicies(30)=""
      IPPolicies(31)=""
      IPPolicies(32)=""
      IPPolicies(33)=""
      IPPolicies(34)=""
      IPPolicies(35)=""
      IPPolicies(36)=""
      IPPolicies(37)=""
      IPPolicies(38)=""
      IPPolicies(39)=""
      IPPolicies(40)=""
      IPPolicies(41)=""
      IPPolicies(42)=""
      IPPolicies(43)=""
      IPPolicies(44)=""
      IPPolicies(45)=""
      IPPolicies(46)=""
      IPPolicies(47)=""
      IPPolicies(48)=""
      IPPolicies(49)=""
      IPPolicies(50)=""
      IPPolicies(51)=""
      IPPolicies(52)=""
      IPPolicies(53)=""
      IPPolicies(54)=""
      IPPolicies(55)=""
      IPPolicies(56)=""
      IPPolicies(57)=""
      IPPolicies(58)=""
      IPPolicies(59)=""
      IPPolicies(60)=""
      IPPolicies(61)=""
      IPPolicies(62)=""
      IPPolicies(63)=""
      IPPolicies(64)=""
      IPPolicies(65)=""
      IPPolicies(66)=""
      IPPolicies(67)=""
      IPPolicies(68)=""
      IPPolicies(69)=""
      IPPolicies(70)=""
      IPPolicies(71)=""
      IPPolicies(72)=""
      IPPolicies(73)=""
      IPPolicies(74)=""
      IPPolicies(75)=""
      IPPolicies(76)=""
      IPPolicies(77)=""
      IPPolicies(78)=""
      IPPolicies(79)=""
      IPPolicies(80)=""
      IPPolicies(81)=""
      IPPolicies(82)=""
      IPPolicies(83)=""
      IPPolicies(84)=""
      IPPolicies(85)=""
      IPPolicies(86)=""
      IPPolicies(87)=""
      IPPolicies(88)=""
      IPPolicies(89)=""
      IPPolicies(90)=""
      IPPolicies(91)=""
      IPPolicies(92)=""
      IPPolicies(93)=""
      IPPolicies(94)=""
      IPPolicies(95)=""
      IPPolicies(96)=""
      IPPolicies(97)=""
      IPPolicies(98)=""
      IPPolicies(99)=""
      IPPolicies(100)=""
      IPPolicies(101)=""
      IPPolicies(102)=""
      IPPolicies(103)=""
      IPPolicies(104)=""
      IPPolicies(105)=""
      IPPolicies(106)=""
      IPPolicies(107)=""
      IPPolicies(108)=""
      IPPolicies(109)=""
      IPPolicies(110)=""
      IPPolicies(111)=""
      IPPolicies(112)=""
      IPPolicies(113)=""
      IPPolicies(114)=""
      IPPolicies(115)=""
      IPPolicies(116)=""
      IPPolicies(117)=""
      IPPolicies(118)=""
      IPPolicies(119)=""
      IPPolicies(120)=""
      IPPolicies(121)=""
      IPPolicies(122)=""
      IPPolicies(123)=""
      IPPolicies(124)=""
      IPPolicies(125)=""
      IPPolicies(126)=""
      IPPolicies(127)=""
      IPPolicies(128)=""
      IPPolicies(129)=""
      IPPolicies(130)=""
      IPPolicies(131)=""
      IPPolicies(132)=""
      IPPolicies(133)=""
      IPPolicies(134)=""
      IPPolicies(135)=""
      IPPolicies(136)=""
      IPPolicies(137)=""
      IPPolicies(138)=""
      IPPolicies(139)=""
      IPPolicies(140)=""
      IPPolicies(141)=""
      IPPolicies(142)=""
      IPPolicies(143)=""
      IPPolicies(144)=""
      IPPolicies(145)=""
      IPPolicies(146)=""
      IPPolicies(147)=""
      IPPolicies(148)=""
      IPPolicies(149)=""
      IPPolicies(150)=""
      IPPolicies(151)=""
      IPPolicies(152)=""
      IPPolicies(153)=""
      IPPolicies(154)=""
      IPPolicies(155)=""
      IPPolicies(156)=""
      IPPolicies(157)=""
      IPPolicies(158)=""
      IPPolicies(159)=""
      IPPolicies(160)=""
      IPPolicies(161)=""
      IPPolicies(162)=""
      IPPolicies(163)=""
      IPPolicies(164)=""
      IPPolicies(165)=""
      IPPolicies(166)=""
      IPPolicies(167)=""
      IPPolicies(168)=""
      IPPolicies(169)=""
      IPPolicies(170)=""
      IPPolicies(171)=""
      IPPolicies(172)=""
      IPPolicies(173)=""
      IPPolicies(174)=""
      IPPolicies(175)=""
      IPPolicies(176)=""
      IPPolicies(177)=""
      IPPolicies(178)=""
      IPPolicies(179)=""
      IPPolicies(180)=""
      IPPolicies(181)=""
      IPPolicies(182)=""
      IPPolicies(183)=""
      IPPolicies(184)=""
      IPPolicies(185)=""
      IPPolicies(186)=""
      IPPolicies(187)=""
      IPPolicies(188)=""
      IPPolicies(189)=""
      IPPolicies(190)=""
      IPPolicies(191)=""
      IPPolicies(192)=""
      IPPolicies(193)=""
      IPPolicies(194)=""
      IPPolicies(195)=""
      IPPolicies(196)=""
      IPPolicies(197)=""
      IPPolicies(198)=""
      IPPolicies(199)=""
      IPPolicies(200)=""
      IPPolicies(201)=""
      IPPolicies(202)=""
      IPPolicies(203)=""
      IPPolicies(204)=""
      IPPolicies(205)=""
      IPPolicies(206)=""
      IPPolicies(207)=""
      IPPolicies(208)=""
      IPPolicies(209)=""
      IPPolicies(210)=""
      IPPolicies(211)=""
      IPPolicies(212)=""
      IPPolicies(213)=""
      IPPolicies(214)=""
      IPPolicies(215)=""
      IPPolicies(216)=""
      IPPolicies(217)=""
      IPPolicies(218)=""
      IPPolicies(219)=""
      IPPolicies(220)=""
      IPPolicies(221)=""
      IPPolicies(222)=""
      IPPolicies(223)=""
      IPPolicies(224)=""
      IPPolicies(225)=""
      IPPolicies(226)=""
      IPPolicies(227)=""
      IPPolicies(228)=""
      IPPolicies(229)=""
      IPPolicies(230)=""
      IPPolicies(231)=""
      IPPolicies(232)=""
      IPPolicies(233)=""
      IPPolicies(234)=""
      IPPolicies(235)=""
      IPPolicies(236)=""
      IPPolicies(237)=""
      IPPolicies(238)=""
      IPPolicies(239)=""
      IPPolicies(240)=""
      IPPolicies(241)=""
      IPPolicies(242)=""
      IPPolicies(243)=""
      IPPolicies(244)=""
      IPPolicies(245)=""
      IPPolicies(246)=""
      IPPolicies(247)=""
      IPPolicies(248)=""
      IPPolicies(249)=""
      DynaPolicies(0)=""
      DynaPolicies(1)=""
      DynaPolicies(2)=""
      DynaPolicies(3)=""
      DynaPolicies(4)=""
      DynaPolicies(5)=""
      DynaPolicies(6)=""
      DynaPolicies(7)=""
      DynaPolicies(8)=""
      DynaPolicies(9)=""
      DynaPolicies(10)=""
      DynaPolicies(11)=""
      DynaPolicies(12)=""
      DynaPolicies(13)=""
      DynaPolicies(14)=""
      DynaPolicies(15)=""
      DynaPolicies(16)=""
      DynaPolicies(17)=""
      DynaPolicies(18)=""
      DynaPolicies(19)=""
      DynaPolicies(20)=""
      DynaPolicies(21)=""
      DynaPolicies(22)=""
      DynaPolicies(23)=""
      DynaPolicies(24)=""
      DynaPolicies(25)=""
      DynaPolicies(26)=""
      DynaPolicies(27)=""
      DynaPolicies(28)=""
      DynaPolicies(29)=""
      DynaPolicies(30)=""
      DynaPolicies(31)=""
      DynaPolicies(32)=""
      DynaPolicies(33)=""
      DynaPolicies(34)=""
      DynaPolicies(35)=""
      DynaPolicies(36)=""
      DynaPolicies(37)=""
      DynaPolicies(38)=""
      DynaPolicies(39)=""
      DynaPolicies(40)=""
      DynaPolicies(41)=""
      DynaPolicies(42)=""
      DynaPolicies(43)=""
      DynaPolicies(44)=""
      DynaPolicies(45)=""
      DynaPolicies(46)=""
      DynaPolicies(47)=""
      DynaPolicies(48)=""
      DynaPolicies(49)=""
      DynaPolicies(50)=""
      DynaPolicies(51)=""
      DynaPolicies(52)=""
      DynaPolicies(53)=""
      DynaPolicies(54)=""
      DynaPolicies(55)=""
      DynaPolicies(56)=""
      DynaPolicies(57)=""
      DynaPolicies(58)=""
      DynaPolicies(59)=""
      DynaPolicies(60)=""
      DynaPolicies(61)=""
      DynaPolicies(62)=""
      DynaPolicies(63)=""
      DynaPolicies(64)=""
      DynaPolicies(65)=""
      DynaPolicies(66)=""
      DynaPolicies(67)=""
      DynaPolicies(68)=""
      DynaPolicies(69)=""
      DynaPolicies(70)=""
      DynaPolicies(71)=""
      DynaPolicies(72)=""
      DynaPolicies(73)=""
      DynaPolicies(74)=""
      DynaPolicies(75)=""
      DynaPolicies(76)=""
      DynaPolicies(77)=""
      DynaPolicies(78)=""
      DynaPolicies(79)=""
      DynaPolicies(80)=""
      DynaPolicies(81)=""
      DynaPolicies(82)=""
      DynaPolicies(83)=""
      DynaPolicies(84)=""
      DynaPolicies(85)=""
      DynaPolicies(86)=""
      DynaPolicies(87)=""
      DynaPolicies(88)=""
      DynaPolicies(89)=""
      DynaPolicies(90)=""
      DynaPolicies(91)=""
      DynaPolicies(92)=""
      DynaPolicies(93)=""
      DynaPolicies(94)=""
      DynaPolicies(95)=""
      DynaPolicies(96)=""
      DynaPolicies(97)=""
      DynaPolicies(98)=""
      DynaPolicies(99)=""
      DynaPolicies(100)=""
      DynaPolicies(101)=""
      DynaPolicies(102)=""
      DynaPolicies(103)=""
      DynaPolicies(104)=""
      DynaPolicies(105)=""
      DynaPolicies(106)=""
      DynaPolicies(107)=""
      DynaPolicies(108)=""
      DynaPolicies(109)=""
      DynaPolicies(110)=""
      DynaPolicies(111)=""
      DynaPolicies(112)=""
      DynaPolicies(113)=""
      DynaPolicies(114)=""
      DynaPolicies(115)=""
      DynaPolicies(116)=""
      DynaPolicies(117)=""
      DynaPolicies(118)=""
      DynaPolicies(119)=""
      DynaPolicies(120)=""
      DynaPolicies(121)=""
      DynaPolicies(122)=""
      DynaPolicies(123)=""
      DynaPolicies(124)=""
      DynaPolicies(125)=""
      DynaPolicies(126)=""
      DynaPolicies(127)=""
      DynaPolicies(128)=""
      DynaPolicies(129)=""
      DynaPolicies(130)=""
      DynaPolicies(131)=""
      DynaPolicies(132)=""
      DynaPolicies(133)=""
      DynaPolicies(134)=""
      DynaPolicies(135)=""
      DynaPolicies(136)=""
      DynaPolicies(137)=""
      DynaPolicies(138)=""
      DynaPolicies(139)=""
      DynaPolicies(140)=""
      DynaPolicies(141)=""
      DynaPolicies(142)=""
      DynaPolicies(143)=""
      DynaPolicies(144)=""
      DynaPolicies(145)=""
      DynaPolicies(146)=""
      DynaPolicies(147)=""
      DynaPolicies(148)=""
      DynaPolicies(149)=""
      DynaPolicies(150)=""
      DynaPolicies(151)=""
      DynaPolicies(152)=""
      DynaPolicies(153)=""
      DynaPolicies(154)=""
      DynaPolicies(155)=""
      DynaPolicies(156)=""
      DynaPolicies(157)=""
      DynaPolicies(158)=""
      DynaPolicies(159)=""
      DynaPolicies(160)=""
      DynaPolicies(161)=""
      DynaPolicies(162)=""
      DynaPolicies(163)=""
      DynaPolicies(164)=""
      DynaPolicies(165)=""
      DynaPolicies(166)=""
      DynaPolicies(167)=""
      DynaPolicies(168)=""
      DynaPolicies(169)=""
      DynaPolicies(170)=""
      DynaPolicies(171)=""
      DynaPolicies(172)=""
      DynaPolicies(173)=""
      DynaPolicies(174)=""
      DynaPolicies(175)=""
      DynaPolicies(176)=""
      DynaPolicies(177)=""
      DynaPolicies(178)=""
      DynaPolicies(179)=""
      DynaPolicies(180)=""
      DynaPolicies(181)=""
      DynaPolicies(182)=""
      DynaPolicies(183)=""
      DynaPolicies(184)=""
      DynaPolicies(185)=""
      DynaPolicies(186)=""
      DynaPolicies(187)=""
      DynaPolicies(188)=""
      DynaPolicies(189)=""
      DynaPolicies(190)=""
      DynaPolicies(191)=""
      DynaPolicies(192)=""
      DynaPolicies(193)=""
      DynaPolicies(194)=""
      DynaPolicies(195)=""
      DynaPolicies(196)=""
      DynaPolicies(197)=""
      DynaPolicies(198)=""
      DynaPolicies(199)=""
      DynaPolicies(200)=""
      DynaPolicies(201)=""
      DynaPolicies(202)=""
      DynaPolicies(203)=""
      DynaPolicies(204)=""
      DynaPolicies(205)=""
      DynaPolicies(206)=""
      DynaPolicies(207)=""
      DynaPolicies(208)=""
      DynaPolicies(209)=""
      DynaPolicies(210)=""
      DynaPolicies(211)=""
      DynaPolicies(212)=""
      DynaPolicies(213)=""
      DynaPolicies(214)=""
      DynaPolicies(215)=""
      DynaPolicies(216)=""
      DynaPolicies(217)=""
      DynaPolicies(218)=""
      DynaPolicies(219)=""
      DynaPolicies(220)=""
      DynaPolicies(221)=""
      DynaPolicies(222)=""
      DynaPolicies(223)=""
      DynaPolicies(224)=""
      DynaPolicies(225)=""
      DynaPolicies(226)=""
      DynaPolicies(227)=""
      DynaPolicies(228)=""
      DynaPolicies(229)=""
      DynaPolicies(230)=""
      DynaPolicies(231)=""
      DynaPolicies(232)=""
      DynaPolicies(233)=""
      DynaPolicies(234)=""
      DynaPolicies(235)=""
      DynaPolicies(236)=""
      DynaPolicies(237)=""
      DynaPolicies(238)=""
      DynaPolicies(239)=""
      DynaPolicies(240)=""
      DynaPolicies(241)=""
      DynaPolicies(242)=""
      DynaPolicies(243)=""
      DynaPolicies(244)=""
      DynaPolicies(245)=""
      DynaPolicies(246)=""
      DynaPolicies(247)=""
      DynaPolicies(248)=""
      DynaPolicies(249)=""
      bCleanPolicy=True
      bKickPlayers=True
      bAnnounceKicks=True
      AnnounceTag="OPBan"
      DefBanMaps=0
      DefBanDays=5
      CheckDay=0
      sAutoName=""
      sAutoPass=""
}
