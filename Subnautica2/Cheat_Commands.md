# SUBNAUTICA 2 - MASTER CHEAT DOCUMENT

Everything discovered for the 2026-07-22 Steam early-access build.
Runs entirely through Cheat Engine's Lua Engine - no in-game console, no mods required.

---

## HOW IT WORKS - read this once

There are THREE ways to fire a cheat, because different cheats live in different places.

1. **String console** - `cheat("name")`. Reaches the 292 native commands. Handles arguments.
   This is your default. A handful of commands crash through it (see the crash list).
2. **Vtable direct** - `fly()` / `noclip()` / `callIdx(N)`. For the movement cheats that crash
   through the string console. Needs the guard patches applied (the session script does this).
3. **Memory patches** - the guard unlock and the free-placement patch. Byte edits, not calls.

**The ~37 Blueprint commands cannot be reached at all** from Cheat Engine. They share one
bytecode entry point and need ProcessEvent marshalling. They're listed at the end, flagged,
so you know they exist and know not to waste time on them here. Reaching them needs a UE4SS mod.

---

## STEP 1 - session startup (paste once per save load)

Load fully into your save, attach CE to `Subnautica2-Win64-Shipping.exe`, open Memory View →
Tools → Lua Engine, paste this whole block, Execute. You should see CM, PC and IMPL all non-zero.

```lua
local LOGPATH   = [[C:\Program Files (x86)\Steam\steamapps\common\Subnautica2\Subnautica2\Binaries\Win64\ue4ss\UE4SS.log]]
local THUNK_OFF = 0x6D4F5C0
BASE = getAddress("Subnautica2-Win64-Shipping.exe")
CM, PC, IMPL, CALLS = nil, nil, nil, {}
local GUARDS = { 0x6E090DF, 0x6E0CE98, 0x6E17F80, 0x6E23850,
                 0x6E2A4B8, 0x6E35210, 0x6E548F0, 0x6E5C83D }
ORIGINALS = ORIGINALS or {}
local fh = io.open(LOGPATH, 'r'); local last
if fh then for line in fh:lines() do
  local h = line:match('Constructed CheatManager %[0x(%x+)%]'); if h then last = h end
end fh:close() end
if last then CM = tonumber(last,16); PC = readPointer(CM + 0x20) end
do local a = BASE + THUNK_OFF
  for i = 0, 0x200 do
    local b = readBytes(a+i,1,false)
    if b == 0xC3 then break end
    if b == 0xE8 then
      local t = a+i+5+readInteger(a+i+1,true); local off = t-BASE
      if off>0 and off<0xDBCF000 then table.insert(CALLS,t)
        if off>0x6000000 and off<0x7800000 and not IMPL then IMPL=t end end
    end end end
function cheat(cmd)
  if not PC or not IMPL then print('not ready') return end
  local n=#cmd+1; local buf=allocateMemory(n*2+16)
  for i=1,#cmd do writeSmallInteger(buf+(i-1)*2, string.byte(cmd,i)) end
  writeSmallInteger(buf+#cmd*2,0)
  local f=allocateMemory(16); writeQword(f,buf); writeInteger(f+8,n); writeInteger(f+12,n)
  executeCodeEx(0,nil,IMPL,PC,f); print('> '..cmd)
end
function cheats(...) for _,c in ipairs({...}) do cheat(c) end end
function callIdx(idx)
  if not CM then print('no CM') return end
  local vt=readPointer(CM); if not vt or vt==0 then print('bad vtable') return end
  local fn=readPointer(vt+idx*8); if not fn or fn<0x10000 then print('idx '..idx..' empty') return end
  executeCodeEx(0,nil,fn,CM); print('idx '..idx)
end
function fly() callIdx(91) end
function noclip() callIdx(93) end
function unlock()
  local n=0
  for _,off in ipairs(GUARDS) do
    local a=BASE+off; local b=readBytes(a,1,false)
    if b==0x75 then ORIGINALS[off]=b; writeBytes(a,0xEB); n=n+1
    elseif b~=0xEB then print(string.format('SKIP %X found %02X',off,b or 0)) end
  end; print('guards patched: '..n)
end
function relock() for off,b in pairs(ORIGINALS) do writeBytes(BASE+off,b) end ORIGINALS={} print('restored') end
unlock()
print(string.format('CM %X   PC %X   IMPL %X', CM or 0, PC or 0, IMPL or 0))
```

---

## STEP 2 - after ANY save change, death, or level load

The PlayerController is destroyed and rebuilt. Your old PC points at freed memory and the next
`cheat()` WILL crash. Run this to refresh it (BASE and IMPL stay valid):

```lua
local fh = io.open([[C:\Program Files (x86)\Steam\steamapps\common\Subnautica2\Subnautica2\Binaries\Win64\ue4ss\UE4SS.log]], "r")
local last; for line in fh:lines() do
  local h = line:match('Constructed CheatManager %[0x(%x+)%]'); if h then last=h end
end fh:close()
PC = readPointer(tonumber(last,16) + 0x20)
unlock()
print(string.format('PC refreshed %X', PC or 0))
```

---

## MOVEMENT - use these, NOT cheat()

These crash through the string console. Vtable route only. Needs guards patched (startup does it).

```lua
fly()          -- toggle flight
noclip()       -- toggle noclip / pass through walls and the map boundary
callIdx(94)    -- god mode, if cheat("God") ever fails
```

**Never run `callIdx(95)`** - it freezes the game with no recovery.

### PLAYER STATE

God/Invisible/FastSwim are toggles - run again to turn off. UnlockAllBioAbilities gives every biomod at once.

```lua
cheat("God")
cheat("Kill")
cheat("Heal <HealAmount>")
cheat("HealTarget <HealAmount>")
cheat("Damage <DamageAmount>")
cheat("MyHealth <Value>")
cheat("Oxygen")
cheat("Hunger")
cheat("Thirst")
cheat("Attr <AttributeName> <AttributeValue>")
cheat("Unstuck")
cheat("Blind")
cheat("Invisible")
cheat("FastSwim")
cheat("SwimSpeed <NewSpeed>")
cheat("Speed <NewTimeDilation>")
cheat("TogglePlayerCharacter")
cheat("GiveAbility <AbilityName>")
cheat("RemoveAbility <AbilityName>")
cheat("GiveEffect <EffectName>")
cheat("UnlockAllBioAbilities")
```

### ITEMS, UNLOCKS, CURRENCY

A WRONG item/biomod NAME CRASHES THE GAME. Prefer the no-argument ones (SpawnAll, UnlockAll, EquipAll). See the separate item-names file before typing a name into Item/Spawn/Give.

```lua
cheat("Item <ItemNameAndQuantity>")
cheat("Spawn <ItemNameAndQuantity>")
cheat("Give <ItemNameAndQuantity>")
cheat("Equip <TagName>")
cheat("EquipAll")
cheat("SpawnAll")
cheat("StartingItems")
cheat("HasItemType <ItemType> <ReturnValue>")
cheat("AddCurrency <Currency> <Amount>")
cheat("Unlock <UnlockableName>")
cheat("UnlockAll")
cheat("UnlockAllRecipes")
cheat("UnlockAllDatabank")
cheat("GiveAllForPinned")
cheat("AddBiomod <BiomodName>")
cheat("ClearBiomods")
```

### TELEPORT & COORDINATES

Run DumpAllGotoNames first - it prints every valid Goto name to the log. Warp takes numbers so it's crash-safe; Goto takes a name so only use names from the dump.

```lua
cheat("Goto <LocationName>")
cheat("GotoAll <SecondsToWait>")
cheat("Warp <X> <Y> <Z>")
cheat("Coords <Coordinates>")
cheat("GetCoords")
cheat("CameraCoords <Coordinates>")
cheat("EditorCameraCoords <Coordinates>")
cheat("DumpAllGotoNames")
cheat("PlayerStart <PlayerStartTag>")
```

### BUILDING

NoCost = free materials. FreeBuild = placement freedom. UnlimitedPower = no power draw. Many Base* are TOGGLES with no on-screen feedback - run each ONCE and test before adding another, or you lose track of state. See the free-placement memory patch below for pieces that won't connect.

```lua
cheat("FreeBuild")
cheat("UnlimitedPower")
cheat("UnlimitedBattery")
cheat("FastBuild <Value>")
cheat("NoCost")
cheat("BaseToggleSupportCheck")
cheat("BaseAllowIllegalBuilds")
cheat("BaseToggleFreePlacement")
cheat("BaseForceRecomputeLegality")
cheat("BaseForceRecomputeSelection")
cheat("BaseRegenerateMeshes")
cheat("BasePrintAllStructures")
cheat("BaseRefundStructure <BaseIndex> <StructureId>")
cheat("SetStoredPower <Amount>")
```

### TIME & WEATHER

Day/Night/DayOnly/FreezeTime are safe no-arg. SetTimeOfDay takes a number (crash-safe). PrintAllWeatherTypes lists valid names for SetCurrentWeather.

```lua
cheat("Day")
cheat("Night")
cheat("DayNight <NewTime>")
cheat("DayOnly <ShouldStopTransition>")
cheat("SetTimeOfDay <NewTimeString>")
cheat("SetDayNumber <NewDayNumber>")
cheat("FreezeTime")
cheat("UnfreezeTime")
cheat("Slowmode")
cheat("EnableWeather <bEnabled>")
cheat("SetCurrentWeather <WeatherName>")
cheat("SetNextWeather <WeatherName>")
cheat("GoToNextWeather")
cheat("PrintAllWeatherTypes")
cheat("ToggleFog")
```

### CREATURES & ACTORS

SpawnCreature/KillAllOfClass take a name - crash risk. DestroyCreatures/KillAll/ListAllActors are no-arg and safe.

```lua
cheat("SpawnCreature <CreatureNameAndQuantity>")
cheat("DestroyCreatures <CreatureName> <Amount>")
cheat("KillAll")
cheat("KillAllOfClass <ClassName>")
cheat("DestroyAllActorsOfClass <ClassName>")
cheat("UnpossessAllCreatures")
cheat("ListAllActors <Filter>")
cheat("WorldPopRemove <ResourceName>")
```

### CAMERA

ToggleFreeCam is the detached fly-camera - great for scouting out of bounds without the fly() crash risk. SetFOV takes a number.

```lua
cheat("ToggleFreeCam")
cheat("AttachFreeCam")
cheat("ClearFreeCamAttachment")
cheat("ObserverCamera")
cheat("ThirdPerson")
cheat("AttachCamera")
cheat("LockCameraAxis <Axis>")
cheat("ClearLockedCameraAxis")
cheat("SetFOV <Angle>")
```

### UI & HUD

HideHud is a clean toggle for screenshots. NOTE: ToggleDebugUI only toggles a hide-flag, it does NOT open the dev menu - don't bother with it.

```lua
cheat("HideHud")
cheat("ShowPDA")
cheat("HideModal")
cheat("CloseDiag")
cheat("ClearNotifications")
cheat("NotifyAll <InfoString>")
cheat("NotifyPlayer <InfoString> <PrintLog>")
cheat("Sensitivity <Multiplier>")
cheat("InvertMouse")
cheat("GridScale <Scale>")
```

### SUBMARINE

RepairSubmarine and DefloodSubmarine are the useful ones if your sub is damaged or flooded.

```lua
cheat("RepairSubmarine")
cheat("DamageSubmarine <Damage>")
cheat("DefloodSubmarine")
cheat("WreckTrident")
cheat("ToggleSubRandomPilot")
```

### STORY & EVENTS

UnlockStoryGoal takes a goal name (crash risk). The Debugger ones are no-arg and print state.

```lua
cheat("UnlockStoryGoal <TagName>")
cheat("StoryGoalDebugger <TagName>")
cheat("ClearDialogue")
cheat("StartDynamicEvent <EventName>")
cheat("DynamicEventDebugger <TagName>")
cheat("SentryEvent <Message>")
```

### SAVES & GAME STATE

SaveGame/AutoSaveGame before risky experiments. ToggleSaveBlocking can stop the game overwriting a save while you test.

```lua
cheat("SaveGame <Index>")
cheat("LoadGame <Slot> <Checkpoint>")
cheat("AutoSaveGame")
cheat("NewGame")
cheat("ContinueGame")
cheat("DisplaySaveSlots <SaveSlots>")
cheat("OpenSavesFolder")
cheat("ToggleAutoSave")
cheat("ToggleSaveBlocking")
cheat("SetAutoSaveDuration <Duration>")
```

### MACROS, HISTORY, DEBUG

History prints the command history shipped in the build - sometimes reveals the exact syntax the devs used. RunMacro takes a macro name.

```lua
cheat("RunMacro <MacroName>")
cheat("History")
cheat("Clear")
cheat("SaveDebugCommandHistory <ExecutedCommands>")
cheat("LoadDebugCommandHistory <ReturnValue>")
cheat("ListAllObjectUFunctions <Object>")
cheat("IsServer <ReturnValue>")
cheat("Ping")
cheat("SetPlayerName <PlayerName>")
cheat("BugIt <ScreenShotDescription>")
cheat("BugItGo <X> <Y> <Z> <Pitch> <Yaw> <Roll>")
cheat("FlushLog")
cheat("LogLoc")
```

### EVERYTHING ELSE (native, reachable via cheat)

Less-common or debug commands. No-arg unless a <placeholder> is shown.

```lua
cheat("AIDirectorDebugger <TagName>")
cheat("AddCue <TagName>")
cheat("AddCueTarget <TagName>")
cheat("AddGlobalTag <TagName>")
cheat("AddGlobalTagInternal <Tag>")
cheat("AddTag <TagName>")
cheat("AddTagInternal <Tag> <TargetToAddTo>")
cheat("AddToDebugCommandHistory <ExecutedCommand>")
cheat("AddVerticalForce <Force>")
cheat("BaseEnablePieceDebugMesh")
cheat("BaseLogNoWFCMatches")
cheat("BaseLogPlacementOverlaps")
cheat("BaseShowCellBorders <Mode>")
cheat("BaseShowCellRotations <Mode>")
cheat("BaseShowDeconstructCellSelection")
cheat("BaseShowDeconstructGroups")
cheat("BaseShowInvalidMatches")
cheat("BaseShowOverlapVolumes")
cheat("BaseToggleBuilderTraceDebug")
cheat("BaseToggleCellDebug")
cheat("BaseToggleSelectionDebug")
cheat("BaseToggleSelectionHighlight")
cheat("BioBedAssign <BedNumber>")
cheat("BioBedSpawn <BedNumber>")
cheat("BioBedUnassign")
cheat("BugItStringCreator <ViewLocation> <ViewRotation> <GoString> <LocString>")
cheat("BuildAllForPSO")
cheat("BuilderShowPlacementDebug")
cheat("ChangeSize <F>")
cheat("CheatScript <ScriptName>")
cheat("CinematicsVolume <Multiplier>")
cheat("ClearDebugCommandHistory")
cheat("ClearSaves")
cheat("ClearScannedActors")
cheat("CrashClient")
cheat("CrashClientWithMemoryCorruption")
cheat("CrashClientWithNullPointerException")
cheat("CrashClientWithStackOverflow")
cheat("CrashServer")
cheat("CrashServerWithNullPointerException")
cheat("CycleAbilitySystemDebug")
cheat("CycleSelectedWindowTab")
cheat("DamageTarget <DamageAmount>")
cheat("DebugCapsuleSweep")
cheat("DebugCapsuleSweepCapture")
cheat("DebugCapsuleSweepChannel <Channel>")
cheat("DebugCapsuleSweepClear")
cheat("DebugCapsuleSweepComplex <bTraceComplex>")
cheat("DebugCapsuleSweepPawn")
cheat("DebugCapsuleSweepSize <HalfHeight> <Radius>")
cheat("DebugDrawStimulus")
cheat("DestroyAll <aClass>")
cheat("DestroyAllPawnsExceptTarget")
cheat("DestroyPawns <aClass>")
cheat("DestroyServerStatReplicator")
cheat("DestroyTarget")
cheat("DisableDebugCamera")
cheat("DisableUGC <bDisabled>")
cheat("DumpChatState")
cheat("DumpOnlineSessionState")
cheat("DumpPartyState")
cheat("DumpVoiceMutingState")
cheat("EnableDebugCamera")
cheat("EnsureClient")
cheat("EquipAll_EquipNext")
cheat("ExecuteCue <TagName>")
cheat("ExecuteCueTarget <TagName>")
cheat("ExecuteForAll <Cmd>")
cheat("Fly")
cheat("ForceProcessExit")
cheat("ForceQuickProcessExit")
cheat("ForwardToServer <OutputPins>")
cheat("FreezeFrame <Delay>")
cheat("GameCaptureSettings")
cheat("GetCameraCoords")
cheat("GetPlayerController <ReturnValue>")
cheat("Ghost")
cheat("GotoAll_GotoNext")
cheat("GotoBioBed")
cheat("HasGlobalTag <Tag> <ReturnValue>")
cheat("HasTag <Tag> <ReturnValue>")
cheat("KickPlayer <PlayerName>")
cheat("MuteAudio <ShouldMute>")
cheat("NewGameOfMode <GameModeAlias>")
cheat("NoClip")
cheat("OnPlayerEndPlayed <Player> <EndPlayReason>")
cheat("OnlyLoadLevel <PackageName>")
cheat("OverallVolume <Multiplier>")
cheat("PlayVideoTour <JsonFilename>")
cheat("PlayersOnly")
cheat("PrintTargetActorMemoryFootprint")
cheat("ReceiveEndPlay")
cheat("ReceiveInitCheatManager")
cheat("RecordVideoTour <Filename>")
cheat("RemediateTarget")
cheat("RemoveCue <TagName>")
cheat("RemoveCueTarget <TagName>")
cheat("RemoveGlobalTag <TagName>")
cheat("RemoveGlobalTagInternal <Tag>")
cheat("RemoveTag <TagName>")
cheat("RemoveTagInternal <Tag> <TargetToRemoveFrom>")
cheat("RunNextMacroCommand")
cheat("ScanAllForPSO")
cheat("ScanAll_ScanNext")
cheat("ServerToggleAILogging")
cheat("ServerTraceSend <Channels>")
cheat("ServerTraceStop")
cheat("SetAperture <Aperture>")
cheat("SetApplicationScale <Scale>")
cheat("SetFocusDistance <Distance>")
cheat("SetInteractionHighlightEnabled <Enabled>")
cheat("SetMouseSensitivityToDefault")
cheat("SetOrbitAttached <Orbit>")
cheat("SetProcessorUpdateMultiplier <ProcessorUpdateMultiplier>")
cheat("SetSelectedFromCurrentPlayer")
cheat("SetSelectedFromHoverTarget")
cheat("SetSensorWidth <Width>")
cheat("SetWorldOrigin")
cheat("SimulateNetworkDisconnect")
cheat("SimulateNetworkReconnect")
cheat("Slomo <NewTimeDilation>")
cheat("SpawnAll_SpawnNext")
cheat("SpawnServerStatReplicator")
cheat("StopVideoTour")
cheat("StreamLevelIn <PackageName>")
cheat("StreamLevelOut <PackageName>")
cheat("Summon <ClassName>")
cheat("Teleport")
cheat("TestCollisionDistance")
cheat("TestNotifyLocalPlayer <SeverityLevel>")
cheat("ToggleAILogging")
cheat("ToggleCameraAnimations")
cheat("ToggleDebugCamera")
cheat("ToggleDebugInfoVisibility")
cheat("ToggleDebugUI")
cheat("ToggleFlashingLights")
cheat("ToggleGameCaptureMode")
cheat("ToggleGlobalTag <TagName>")
cheat("ToggleGlobalTagInternal <Tag>")
cheat("ToggleImGuiCursor")
cheat("ToggleServerStatReplicatorClientOverwrite")
cheat("ToggleServerStatReplicatorUpdateStatNet")
cheat("ToggleTag <TagName>")
cheat("ToggleTagInternal <Tag> <TargetToToggle>")
cheat("ToggleUnpublished")
cheat("Trigger <TriggerName>")
cheat("UnlockAllBiomodSlots")
cheat("UpdateSafeArea")
cheat("VideoToursRunTest <Filename>")
cheat("ViewActor <ActorName>")
cheat("ViewClass <DesiredClass>")
cheat("ViewPlayer <S>")
cheat("ViewSelf")
cheat("Walk")
cheat("ffe <bAffectsLeftLarge> <bAffectsLeftSmall> <bAffectsRightLarge> <bAffectsRightSmall> <Intensity>")
cheat("surface")
```

---

## MEMORY PATCHES (byte edits, not commands)

### Guard unlock - REQUIRED for fly()/noclip()
Already applied by the startup script's `unlock()`. Turns the 8 "disabled in this build"
checks from jne into jmp. `relock()` reverts. Re-applied every session automatically.

### Free-placement - for base pieces that won't connect
Ports the TooManyRooms mod patches (GPL-3.0, github.com/Zeusfail/Too-Many-Rooms) to this
Steam build. Removes the placement collision/surface checks. Paste after startup:

```lua
do
  local B = getAddress('Subnautica2-Win64-Shipping.exe')
  FP_ORIG = FP_ORIG or {}
  local function patch(off, new)
    local a = B + off
    if not FP_ORIG[off] then local o={} for i=0,#new-1 do o[i]=readBytes(a+i,1,false) end FP_ORIG[off]=o end
    for i=0,#new-1 do writeBytes(a+i, new[i+1]) end
    print(string.format('patched %X', off))
  end
  patch(0x6DEAA05, {0xC6,0x81,0x48,0x01,0x00,0x00,0x01})  -- collision (Steam: mov [rcx+148],r14b)
  patch(0x6DEAA8D, {0x90,0x90,0x90,0x90,0x90,0x90,0x90})  -- surface
end
-- undo:  for off,o in pairs(FP_ORIG) do for i,b in pairs(o) do writeBytes(getAddress('Subnautica2-Win64-Shipping.exe')+off+i,b) end end FP_ORIG={}
```

NOTE: the surface NOP has been linked to a crash when combined with NoCost. If you crash,
apply collision only (drop the second patch line) and test.

---

## THINGS THAT CRASH - do not do these

- `cheat("fly")`, `cheat("noclip")` - use fly()/noclip() instead
- `cheat("ToggleDebugUI")`, `cheat("ToggleDebug")` - UI commands crash the dispatcher
- Any Item/Spawn/Goto/AddTag/SpawnCreature with a NAME that doesn't exist
- `cheat("Spawn Tadpole")` - Tadpole isn't an item; it crashed
- `callIdx(95)` - freezes the game
- Guessing gameplay tag names - a bad tag derefs null and crashes

SAFE RULE OF THUMB: no-argument commands rarely crash. Name-argument commands crash on a bad name.

---

## BLUEPRINT COMMANDS - CANNOT be run from Cheat Engine (37)

These exist but share one bytecode entry point; the string dispatcher can't resolve them
(confirmed: cheat("GotoLifepod") does nothing, cheat("ToggleDebug") does nothing).
Reaching them needs a UE4SS mod with ProcessEvent marshalling. Listed for completeness:

```
AddAdaptations
CancelAllPlayerSyncAnims
CollectorLeviathan
CollectorLeviathanNoNest
Customize
CycleReflex
DrawTargetClassName
Equipment
ExecuteUbergraph_BP_SN2CheatManager
ExpandInventory
ExpandToolbar
GotoLastDeath
GotoLifepod
GotoTadpole
HideSignals
HideSpeedlines
Nameplates
OnLifepodVideoEnd
OnLifepodVideoOpened
PlayLifepodVideo
PlayVideo
RepeatCheats
ShowCharacterSelect
ShowIngameFeedback
ShowLoadingScreen
ShowLoadingScreenAsEvent
ShowRadialMenuTest
ShowSignals
ShowTutorial_OpenPDA
SpawnLight
ToggleBlightSignals
ToggleBodyFlashlight
ToggleDebug
ToggleEdgeOfWorldCollision
ToggleEdgeOfWorldDebugVisibility
ToggleSignals
UnlockAllDialogueLogs
```

The dev menu itself is the widget WBP_CheatInput_C (its buttons are GodButton, ItemButton,
GotoButton, DiagSonar, DiagMap etc). It's pushed from Blueprint via CommonUI - no code-side
opener exists, so it can only be summoned by a mod creating the widget and adding it to viewport.

---

## WHEN A GAME PATCH BREAKS EVERYTHING

Every offset here is tied to the 2026-07-22 build. After a patch:
1. Load a save, press Dump Objects in the UE4SS window.
2. Search the new dump for `SN2PlayerController:Cheat`, read its [f:] value → new THUNK_OFF.
3. Re-run the guard finder (scan the module for lea pointing at the "disabled in this build"
   literal; the jne sits 2 bytes above each) → new GUARDS offsets.
4. Re-run the +0x148 write scan near the surface landmark → new free-placement offsets.
Ten minutes with the method, versus starting from scratch.