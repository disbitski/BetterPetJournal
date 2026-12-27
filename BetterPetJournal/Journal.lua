-- Replaces the contents of a default journal tab with a grid, a toolbar and a full-size view.
local _, ns = ...

local SPACING = 8

local JournalMixin = {}

-- Rebuilds from the game's data.
function JournalMixin:Refresh()
	if not self.frame:IsVisible() then
		return
	end
	self.items = self.collection.GetAll()

	if self.detail:IsShown() then
		local item = self.collection.Get(self.detail.item.id)
		if item then
			self.detail:SetItem(item)
		else
			self:ShowGrid() -- it's gone
		end
	end

	local shown = ns.FilterItems(self.collection, self.items, self.searchText)
	self:UpdateGrid(shown)
	self.grid.emptyText:SetShown(#shown == 0)
	self.grid.count:SetShown(#shown < #self.items)
	self.grid.count:SetFormattedText("Showing %d of %d", #shown, #self.items)
end

-- Several updates can arrive at once; handle them together.
function JournalMixin:QueueRefresh()
	if not self.refreshPending then
		self.refreshPending = true
		C_Timer.After(0, function()
			self.refreshPending = false
			self:Refresh()
		end)
	end
end

-- Replacing the scroll box's data reloads every model, so only do it when the items or their
-- order changed. Otherwise update the tiles in place.
function JournalMixin:UpdateGrid(shown)
	local elements, ids = {}, {}
	wipe(self.itemsByID)
	for i, item in ipairs(shown) do
		self.itemsByID[item.id] = item
		elements[i] = { id = item.id }
		ids[i] = item.id
	end

	local scrollBox = self.grid.scrollBox
	local key = table.concat(ids, ",")
	if key == self.shownKey then
		scrollBox:ForEachFrame(function(card, element)
			card:Init(self, self.itemsByID[element.id])
		end)
	else
		self.shownKey = key
		scrollBox:SetDataProvider(CreateDataProvider(elements), ScrollBoxConstants.RetainScrollPosition)
	end
end

function JournalMixin:SetGridShown(shown)
	self.grid:SetShown(shown)
	self.searchBox:SetShown(shown)
	self.filterButton:SetShown(shown)
	self.detail:SetShown(not shown)
	self.backButton:SetShown(not shown)
end

function JournalMixin:ShowGrid()
	self:SetGridShown(true)
end

function JournalMixin:Open(id)
	local item = id and self.collection.Get(id)
	if item then
		GameTooltip:Hide()
		self:SetGridShown(false)
		self.detail:SetItem(item, true)
	end
end

-- Actions ------------------------------------------------------------------

function JournalMixin:Use(id)
	local item = self.collection.Get(id)
	if not item then
		return
	elseif item.needsFanfare then
		if not self.detail:IsShown() then
			self:Open(id)
		end
		self.detail:Unwrap()
	else
		self.collection.Use(id)
	end
end

function JournalMixin:GetUseText(item)
	return item.needsFanfare and UNWRAP or self.collection.GetUseText(item.id)
end

function JournalMixin:ToggleFavorite(id)
	local item = self.collection.Get(id)
	if item then
		self.collection.SetFavorite(id, not item.isFavorite)
		self:QueueRefresh()
	end
end

function JournalMixin:ShowItemMenu(owner, id)
	local item = self.collection.Get(id)
	if not item then
		return
	end
	MenuUtil.CreateContextMenu(owner, function(_, root)
		root:SetTag("MENU_BETTER_PET_JOURNAL_ITEM")
		local use = root:CreateButton(self:GetUseText(item), function() self:Use(id) end)
		use:SetEnabled(item.needsFanfare or self.collection.CanUse(id))
		if not item.needsFanfare then
			local text = item.isFavorite and BATTLE_PET_UNFAVORITE or BATTLE_PET_FAVORITE
			local favorite = root:CreateButton(text, function() self:ToggleFavorite(id) end)
			favorite:SetEnabled(self.collection.CanFavorite(id))
		end
	end)
end

-- Filter menu --------------------------------------------------------------

function JournalMixin:AddFilterSubmenu(root, filter)
	local hidden = self.collection.db[filter.setting]
	local options = ns.GetFilterOptions(filter, self.items)
	local submenu = root:CreateButton(filter.title)
	submenu:CreateButton(CHECK_ALL, function()
		wipe(hidden)
		self:Refresh()
		return MenuResponse.Refresh
	end)
	submenu:CreateButton(UNCHECK_ALL, function()
		for _, option in ipairs(options) do
			hidden[option.key] = true
		end
		self:Refresh()
		return MenuResponse.Refresh
	end)
	for _, option in ipairs(options) do
		submenu:CreateCheckbox(("%s (%d)"):format(option.name, option.count),
			function() return not hidden[option.key] end,
			function()
				hidden[option.key] = not hidden[option.key] or nil
				self:Refresh()
			end)
	end
end

function JournalMixin:SetupFilterMenu(root)
	root:SetTag("MENU_BETTER_PET_JOURNAL_FILTER")
	local db = self.collection.db

	root:CreateCheckbox(FAVORITES, function() return db.favoritesOnly == true end, function()
		db.favoritesOnly = not db.favoritesOnly or nil
		self:Refresh()
	end)
	for _, filter in ipairs(self.collection.filters) do
		self:AddFilterSubmenu(root, filter)
	end

	local sortMenu = root:CreateButton(RAID_FRAME_SORT_LABEL)
	for _, option in ipairs(self.collection.sorts) do
		sortMenu:CreateRadio(option[2], function(key) return db.sortBy == key end, function(key)
			db.sortBy = key
			self:Refresh()
		end, option[1])
	end
end

-- Creation -----------------------------------------------------------------

function JournalMixin:CreateGrid(parent)
	local grid = CreateFrame("Frame", nil, parent)

	local background = grid:CreateTexture(nil, "BACKGROUND")
	background:SetAllPoints()
	background:SetColorTexture(0, 0, 0, 0.6)

	local scrollBox = CreateFrame("Frame", nil, grid, "WowScrollBoxList")
	scrollBox:SetPoint("TOPLEFT", 6, -6)
	scrollBox:SetPoint("BOTTOMRIGHT", -20, 4)
	grid.scrollBox = scrollBox

	local scrollBar = CreateFrame("EventFrame", nil, grid, "MinimalScrollBar")
	scrollBar:SetPoint("TOPLEFT", scrollBox, "TOPRIGHT", 6, -2)
	scrollBar:SetPoint("BOTTOMLEFT", scrollBox, "BOTTOMRIGHT", 6, 2)

	local collection = self.collection
	local view = CreateScrollBoxListGridView(collection.columns, 0, 0, 0, 0, SPACING, SPACING)
	view:SetElementSize(collection.cardWidth, collection.cardHeight)
	view:SetElementInitializer("BetterPetJournalCardTemplate", function(card, element)
		card:Init(self, self.itemsByID[element.id])
	end)
	ScrollUtil.InitScrollBoxListWithScrollBar(scrollBox, scrollBar, view)

	grid.emptyText = grid:CreateFontString(nil, "OVERLAY", "GameFontDisableLarge")
	grid.emptyText:SetPoint("CENTER")
	grid.emptyText:SetText(collection.emptyText)

	grid.count = grid:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	grid.count:SetPoint("BOTTOM", self.frame, "BOTTOM", 0, 9)
	return grid
end

function JournalMixin:CreateToolbar(root)
	local searchBox = CreateFrame("EditBox", nil, root, "SearchBoxTemplate")
	searchBox:SetSize(170, 20)
	searchBox:SetPoint("TOPLEFT", 76, -35)
	searchBox:SetAutoFocus(false)
	searchBox:HookScript("OnTextChanged", function()
		if self.searchText ~= searchBox:GetText() then
			self.searchText = searchBox:GetText()
			self:Refresh()
		end
	end)
	self.searchBox = searchBox

	local filterButton = CreateFrame("DropdownButton", nil, root, "WowStyle1FilterDropdownTemplate")
	filterButton.resizeToText = false
	filterButton:SetWidth(90)
	filterButton:SetPoint("TOPRIGHT", -16, -36)
	filterButton:SetIsDefaultCallback(function() return ns.IsDefaultFilters(self.collection) end)
	filterButton:SetDefaultCallback(function()
		ns.ResetFilters(self.collection)
		self:Refresh()
	end)
	filterButton:SetupMenu(function(_, menu) self:SetupFilterMenu(menu) end)
	self.filterButton = filterButton

	local backButton = CreateFrame("Button", nil, root, "UIPanelButtonTemplate")
	backButton:SetSize(90, 22)
	backButton:SetPoint("TOPLEFT", 72, -34)
	backButton:SetText("< " .. BACK)
	backButton:SetScript("OnClick", function()
		PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
		self:ShowGrid()
	end)
	self.backButton = backButton
end

function ns.ReplaceJournal(collection)
	local frame = _G[collection.frameName]
	local journal = Mixin({
		collection = collection,
		frame = frame,
		items = {},
		itemsByID = {},
		searchText = "",
	}, JournalMixin)

	for _, key in ipairs(collection.defaultParts) do
		local part = frame[key]
		part:Hide()
		part:HookScript("OnShow", part.Hide)
	end

	local root = CreateFrame("Frame", nil, frame)
	root:SetAllPoints()
	local inset = CreateFrame("Frame", nil, root, "InsetFrameTemplate")
	inset:SetPoint("TOPLEFT", 4, -60)
	inset:SetPoint("BOTTOMRIGHT", -6, 26)

	journal:CreateToolbar(root)
	journal.grid = journal:CreateGrid(inset)
	journal.detail = ns.CreateDetail(inset, journal)
	for _, pane in ipairs({ journal.grid, journal.detail }) do
		pane:SetPoint("TOPLEFT", 3, -3)
		pane:SetPoint("BOTTOMRIGHT", -3, 3)
	end
	journal:ShowGrid()

	for _, event in ipairs(collection.events) do
		root:RegisterEvent(event)
	end
	root:SetScript("OnEvent", function() journal:QueueRefresh() end)

	frame:HookScript("OnShow", function()
		journal:ShowGrid()
		journal:Refresh()
	end)
	collection.HookSelection(function(id) journal:Open(id) end)
	return journal
end
