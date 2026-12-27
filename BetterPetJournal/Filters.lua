-- Searching, filtering and sorting, shared by pets and mounts.
--
-- Pets.lua and Mounts.lua each define a "collection". Its GetAll and Get functions return items:
--   id, name, speciesName (if the name is custom), typeName, icon, source, sourceText, description,
--   isFavorite, isActive, needsFanfare (still gift-wrapped), wrongFaction, displayID, sceneID
local _, ns = ...

local DEFAULT_SORT = "name"

-- The label before the first colon of a source text ("Vendor", "Drop", ...).
-- Pets on Forever have no API for their source, and this works in every language.
function ns.GetSourceLabel(sourceText)
	local text = (sourceText or ""):gsub("|cn[^:]*:", ""):gsub("|c%x%x%x%x%x%x%x%x", "")
		:gsub("|r", ""):gsub("|T.-|t", ""):gsub("|n", "\n")
	local line = text:match("^%s*([^\n]+)")
	if not line then
		return OTHER
	end
	local label = line:match("^(.-)%s*:") or line:match("^(.-)%s*\239\188\154") or line -- the second is a full-width colon
	return label ~= "" and label or OTHER
end

-- Saved per collection. Filters list what is hidden, so newly learned pets and mounts show up.
function ns.InitSettings()
	local db = BetterPetJournalDB or {}
	if db.hiddenTypes then
		-- Version 0.1 only had pets.
		if db.sortBy == "type" then
			db.sortBy = "typeName"
		end
		db = { pets = db }
	end
	BetterPetJournalDB = db
	for _, collection in ipairs(ns.collections) do
		local settings = db[collection.key] or {}
		db[collection.key] = settings
		for _, filter in ipairs(collection.filters) do
			settings[filter.setting] = settings[filter.setting] or {}
		end
		settings.sortBy = settings.sortBy or DEFAULT_SORT
		collection.db = settings
	end
end

function ns.IsDefaultFilters(collection)
	local db = collection.db
	for _, filter in ipairs(collection.filters) do
		if next(db[filter.setting]) then
			return false
		end
	end
	return not db.favoritesOnly and db.sortBy == DEFAULT_SORT
end

function ns.ResetFilters(collection)
	local db = collection.db
	for _, filter in ipairs(collection.filters) do
		wipe(db[filter.setting])
	end
	db.favoritesOnly = nil
	db.sortBy = DEFAULT_SORT
end

local function Contains(text, search)
	return text ~= nil and text:lower():find(search, 1, true) ~= nil
end

local function Matches(collection, item, search)
	if collection.db.favoritesOnly and not item.isFavorite then
		return false
	end
	for _, filter in ipairs(collection.filters) do
		if collection.db[filter.setting][item[filter.field]] then
			return false
		end
	end
	return search == "" or Contains(item.name, search) or Contains(item.speciesName, search)
		or Contains(item.sourceText, search)
end

function ns.FilterItems(collection, items, searchText)
	local search = strtrim(searchText):lower()
	local shown = {}
	for _, item in ipairs(items) do
		if Matches(collection, item, search) then
			table.insert(shown, item)
		end
	end

	-- Favorites always come first, as in the default journals.
	local sortField = collection.db.sortBy
	table.sort(shown, function(a, b)
		if a.isFavorite ~= b.isFavorite then
			return a.isFavorite
		elseif a[sortField] ~= b[sortField] then
			return a[sortField] < b[sortField]
		elseif a.name ~= b.name then
			return a.name < b.name
		end
		return a.id < b.id
	end)
	return shown
end

-- Returns { {key, name, count}, ... } for each value of the filter's field, sorted by name.
function ns.GetFilterOptions(filter, items)
	local options, byKey = {}, {}
	for _, item in ipairs(items) do
		local key = item[filter.field]
		if not byKey[key] then
			byKey[key] = { key = key, name = filter.nameField and item[filter.nameField] or key, count = 0 }
			table.insert(options, byKey[key])
		end
		byKey[key].count = byKey[key].count + 1
	end
	table.sort(options, function(a, b) return a.name < b.name end)
	return options
end
