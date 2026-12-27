-- The pet collection. See Filters.lua for the fields of an item.
local _, ns = ...

local Pets = {
	key = "pets",
	frameName = "PetJournal",
	columns = 4, cardWidth = 159, cardHeight = 160,
	emptyText = "No pets to show",
	filters = {
		{ title = TYPE, field = "petType", nameField = "typeName", setting = "hiddenTypes" },
		{ title = SOURCES, field = "source", setting = "hiddenSources" },
	},
	sorts = { { "name", NAME }, { "typeName", TYPE }, { "source", SOURCES } },
	defaultParts = { "LeftInset", "RightInset", "searchBox", "FilterDropdown", "ScrollBox", "ScrollBar",
		"PetCard", "SummonButton" },
	events = { "PET_JOURNAL_LIST_UPDATE", "PET_JOURNAL_PET_DELETED", "COMPANION_UPDATE" },
}
ns.collections = { Pets }

function Pets.Get(petID)
	local speciesID, customName, _, _, _, displayID, isFavorite, name, icon, petType, _, sourceText, description =
		C_PetJournal.GetPetInfoByPetID(petID)
	if not speciesID then
		return nil
	end
	local _, summonError = C_PetJournal.GetPetSummonInfo(petID)
	return {
		id = petID,
		speciesID = speciesID,
		name = customName or name or "",
		speciesName = customName and name,
		petType = petType or 0,
		typeName = petType and _G["BATTLE_PET_NAME_" .. petType] or OTHER,
		icon = icon,
		source = ns.GetSourceLabel(sourceText),
		sourceText = sourceText or "",
		description = description or "",
		isFavorite = isFavorite or false,
		isActive = C_PetJournal.IsCurrentlySummoned(petID),
		needsFanfare = C_PetJournal.PetNeedsFanfare(petID) or false,
		wrongFaction = summonError == Enum.PetJournalError.InvalidFaction,
		displayID = displayID,
		sceneID = C_PetJournal.GetPetModelSceneInfoBySpeciesID(speciesID),
	}
end

function Pets.GetAll()
	local pets = {}
	for _, petID in ipairs(C_PetJournal.GetOwnedPetIDs()) do
		local pet = not C_PetJournal.PetIsRevoked(petID) and Pets.Get(petID)
		if pet then
			table.insert(pets, pet)
		end
	end
	return pets
end

function Pets.Animate(actor)
	actor:SetAnimationBlendOperation(Enum.ModelBlendOperation.None)
	actor:SetAnimation(0, -1)
end

function Pets.Use(petID)
	if C_PetJournal.IsCurrentlySummoned(petID) then
		C_PetJournal.DismissSummonedPet(petID)
	else
		C_PetJournal.SummonPetByGUID(petID)
	end
end

function Pets.GetUseText(petID)
	return C_PetJournal.IsCurrentlySummoned(petID) and PET_DISMISS or BATTLE_PET_SUMMON
end

function Pets.CanUse(petID)
	return C_PetJournal.PetIsSummonable(petID)
end

function Pets.GetError(petID)
	return (select(3, C_PetJournal.GetPetSummonInfo(petID)))
end

function Pets.ClearFanfare(petID)
	C_PetJournal.ClearFanfare(petID)
end

function Pets.CanFavorite()
	return C_PetJournal.IsJournalUnlocked()
end

function Pets.SetFavorite(petID, isFavorite)
	C_PetJournal.SetFavorite(petID, isFavorite and 1 or 0)
end

function Pets.Pickup(petID)
	C_PetJournal.PickupPet(petID)
end

function Pets.GetLink(petID)
	-- Forever only offers pet links by journal index.
	for index = 1, C_PetJournal.GetNumPets() do
		if C_PetJournal.GetPetInfoByIndex(index) == petID then
			return C_PetJournal.GetNonBattlePetLinkByIndex(index)
		end
	end
end

-- "New pet" alerts and pet links ask the journal to show one pet.
function Pets.HookSelection(open)
	hooksecurefunc("PetJournal_SelectPet", function(_, petID) open(petID) end)
	hooksecurefunc("PetJournal_SelectSpecies", function(_, speciesID)
		for _, pet in ipairs(Pets.GetAll()) do
			if pet.speciesID == speciesID then
				open(pet.id)
				return
			end
		end
	end)
end
