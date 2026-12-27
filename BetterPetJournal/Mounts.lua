-- The mount collection. See Filters.lua for the fields of an item.
local _, ns = ...

local MOUNT_SELF_IDLE_ANIMATION = 618

local Mounts = {
	key = "mounts",
	frameName = "MountJournal",
	columns = 2, cardWidth = 326, cardHeight = 246,
	emptyText = "No mounts to show",
	filters = {
		{ title = SOURCES, field = "source", setting = "hiddenSources" },
	},
	sorts = { { "name", NAME }, { "source", SOURCES } },
	defaultParts = { "LeftInset", "BottomLeftInset", "RightInset", "searchBox", "FilterDropdown", "ScrollBox",
		"ScrollBar", "MountDisplay", "MountButton" },
	events = { "MOUNT_JOURNAL_USABILITY_CHANGED", "MOUNT_JOURNAL_SEARCH_UPDATED", "COMPANION_LEARNED",
		"COMPANION_UNLEARNED", "COMPANION_UPDATE", "PLAYER_REGEN_ENABLED" },
}
table.insert(ns.collections, Mounts)

function Mounts.Get(mountID)
	local name, _, icon, isActive, _, _, isFavorite, _, _, hideOnChar, isCollected =
		C_MountJournal.GetMountInfoByID(mountID)
	if not isCollected or hideOnChar then
		return nil
	end
	local displayID, description, sourceText, isSelfMount, _, sceneID = C_MountJournal.GetMountInfoExtraByID(mountID)
	if not displayID then
		-- Mounts with several looks only list them here.
		local displays = C_MountJournal.GetMountAllCreatureDisplayInfoByID(mountID)
		displayID = displays and displays[1] and displays[1].creatureDisplayID
	end
	return {
		id = mountID,
		name = name or "",
		icon = icon,
		source = ns.GetSourceLabel(sourceText),
		sourceText = sourceText or "",
		description = description or "",
		isFavorite = isFavorite or false,
		isActive = isActive,
		needsFanfare = C_MountJournal.NeedsFanfare(mountID),
		isSelfMount = isSelfMount,
		displayID = displayID,
		sceneID = sceneID,
	}
end

function Mounts.GetAll()
	local mounts = {}
	for _, mountID in ipairs(C_MountJournal.GetMountIDs()) do
		local mount = Mounts.Get(mountID)
		if mount then
			table.insert(mounts, mount)
		end
	end
	return mounts
end

function Mounts.Animate(actor, mount)
	if mount.isSelfMount then
		actor:SetAnimationBlendOperation(Enum.ModelBlendOperation.None)
		actor:SetAnimation(MOUNT_SELF_IDLE_ANIMATION)
	else
		actor:SetAnimationBlendOperation(Enum.ModelBlendOperation.Anim)
		actor:SetAnimation(0)
	end
end

local function IsActive(mountID)
	return (select(4, C_MountJournal.GetMountInfoByID(mountID)))
end

function Mounts.Use(mountID)
	if IsActive(mountID) then
		C_MountJournal.Dismiss()
	else
		C_MountJournal.SummonByID(mountID)
	end
end

function Mounts.GetUseText(mountID)
	return IsActive(mountID) and BINDING_NAME_DISMOUNT or MOUNT
end

function Mounts.CanUse(mountID)
	return IsActive(mountID) or (select(5, C_MountJournal.GetMountInfoByID(mountID)))
end

function Mounts.GetError(mountID)
	local checkIndoors = true
	return (select(2, C_MountJournal.GetMountUsabilityByID(mountID, checkIndoors)))
end

function Mounts.ClearFanfare(mountID)
	C_MountJournal.ClearFanfare(mountID)
end

-- Favorites and dragging need the mount's index in the default journal's list.
local function GetIndex(mountID)
	for index = 1, C_MountJournal.GetNumDisplayedMounts() do
		if C_MountJournal.GetDisplayedMountID(index) == mountID then
			return index
		end
	end
end

function Mounts.CanFavorite(mountID)
	local index = GetIndex(mountID)
	return index ~= nil and (select(2, C_MountJournal.GetIsFavorite(index)))
end

function Mounts.SetFavorite(mountID, isFavorite)
	local index = GetIndex(mountID)
	if index then
		C_MountJournal.SetIsFavorite(index, isFavorite)
	end
end

function Mounts.Pickup(mountID)
	local index = GetIndex(mountID)
	if index then
		C_MountJournal.Pickup(index)
	end
end

function Mounts.GetLink(mountID)
	return C_MountJournal.GetMountLink((select(2, C_MountJournal.GetMountInfoByID(mountID))))
end

-- "New mount" alerts ask the journal to show one mount.
function Mounts.HookSelection(open)
	hooksecurefunc("MountJournal_SelectByMountID", open)
end

-- The default journal's option to show your character riding the mount.
Mounts.rider = {}

function Mounts.rider.IsShown()
	return GetCVarBool("mountJournalShowPlayer")
end

function Mounts.rider.SetShown(shown)
	SetCVar("mountJournalShowPlayer", shown and 1 or 0)
end

function Mounts.rider.Attach(scene, mount)
	local mountActor = scene:GetActorByTag("unwrapped")
	local animID, spellVisualKitID, disableRider = select(7, C_MountJournal.GetMountInfoExtraByID(mount.id))
	if mountActor and not disableRider and not mount.needsFanfare then
		scene:AttachPlayerToMount(mountActor, animID, mount.isSelfMount, false, spellVisualKitID,
			PlayerUtil.ShouldUseNativeFormInModelScene())
	end
end
