-- The full-size view of a single pet or mount.
local _, ns = ...

local MODEL_FILL = 0.6
local MODEL_FILL_WITH_RIDER = 0.45

local DetailMixin = {}

function ns.CreateDetail(parent, journal)
	local detail = Mixin(CreateFrame("Frame", nil, parent), DetailMixin)
	detail.journal = journal

	local background = detail:CreateTexture(nil, "BACKGROUND")
	background:SetAllPoints()
	background:SetTexture("Interface\\PetBattles\\MountJournal-BG")
	background:SetTexCoord(0, 0.78515625, 0, 1)

	local scene = CreateFrame("ModelScene", nil, detail, "WrappedAndUnwrappedModelScene")
	scene:SetAllPoints()
	scene:HookScript("OnMouseUp", function() detail:Unwrap() end)
	detail.scene = scene

	local buttonLevel = scene:GetFrameLevel() + 5
	CreateFrame("Button", nil, scene, "RotateOrbitCameraLeftButtonTemplate"):SetFrameLevel(buttonLevel)
	CreateFrame("Button", nil, scene, "RotateOrbitCameraRightButtonTemplate"):SetFrameLevel(buttonLevel)

	local overlay = CreateFrame("Frame", nil, detail)
	overlay:SetAllPoints()
	overlay:SetFrameLevel(buttonLevel)

	detail.icon = overlay:CreateTexture(nil, "ARTWORK")
	detail.icon:SetSize(38, 38)
	detail.icon:SetPoint("TOPLEFT", 20, -18)

	detail.name = overlay:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
	detail.name:SetPoint("LEFT", detail.icon, "RIGHT", 10, 0)

	detail.info = overlay:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	detail.info:SetPoint("TOPLEFT", detail.icon, "BOTTOMLEFT", 0, -10)
	detail.info:SetWidth(210)
	detail.info:SetJustifyH("LEFT")
	detail.info:SetSpacing(2)

	local hint = overlay:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	hint:SetPoint("BOTTOM", 0, 5)
	hint:SetText("Drag to rotate, scroll to zoom, right-drag to move")

	local favorite = CreateFrame("Button", nil, overlay)
	favorite:SetSize(28, 28)
	favorite:SetPoint("TOPRIGHT", -20, -20)
	favorite:SetNormalAtlas("PetJournal-FavoritesIcon")
	favorite:SetScript("OnClick", function() journal:ToggleFavorite(detail.item.id) end)
	favorite:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText(detail.item.isFavorite and BATTLE_PET_UNFAVORITE or BATTLE_PET_FAVORITE)
		GameTooltip:Show()
	end)
	favorite:SetScript("OnLeave", GameTooltip_Hide)
	detail.favorite = favorite

	detail.summon = CreateFrame("Button", nil, detail, "UIPanelButtonTemplate")
	detail.summon:SetSize(160, 22)
	detail.summon:SetPoint("BOTTOM", journal.frame, "BOTTOM", 0, 3)
	detail.summon:SetScript("OnClick", function()
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		journal:Use(detail.item.id)
	end)

	local rider = journal.collection.rider
	if rider then
		local toggle = CreateFrame("CheckButton", nil, overlay, "UICheckButtonTemplate")
		toggle:SetPoint("BOTTOMRIGHT", -8, 4)
		toggle:SetScript("OnShow", function(self) self:SetChecked(rider.IsShown()) end)
		toggle:SetScript("OnClick", function(self)
			rider.SetShown(self:GetChecked())
			detail:SetItem(detail.item, true)
		end)
		local label = toggle:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
		label:SetPoint("RIGHT", toggle, "LEFT")
		label:SetText(MOUNT_JOURNAL_PLAYER)
	end

	detail:Hide()
	return detail
end

-- Updates the text and buttons, and loads the model only if it changed (or reload is set),
-- so journal updates don't reset the camera.
function DetailMixin:SetItem(item, reload)
	local journal, collection = self.journal, self.journal.collection
	local old = self.item
	self.item = item

	self.icon:SetTexture(item.icon)
	self.name:SetText(item.name)

	local lines = {}
	if item.speciesName then
		table.insert(lines, item.speciesName)
	end
	if item.typeName then
		table.insert(lines, GRAY_FONT_COLOR:WrapTextInColorCode(item.typeName))
	end
	if item.sourceText ~= "" then
		table.insert(lines, item.sourceText)
	end
	if item.description ~= "" then
		table.insert(lines, "\n" .. NORMAL_FONT_COLOR:WrapTextInColorCode(item.description))
	end
	self.info:SetText(table.concat(lines, "\n"))

	self.favorite:GetNormalTexture():SetDesaturated(not item.isFavorite)
	self.favorite:SetAlpha(item.isFavorite and 1 or 0.5)
	self.favorite:SetEnabled(collection.CanFavorite(item.id))
	self.summon:SetText(journal:GetUseText(item))
	self.summon:SetEnabled(item.needsFanfare or collection.CanUse(item.id))

	if reload or not old or old.id ~= item.id or old.displayID ~= item.displayID then
		local showRider = collection.rider and collection.rider.IsShown()
		ns.ShowModel(self.scene, collection, item, showRider and MODEL_FILL_WITH_RIDER or MODEL_FILL)
		if showRider then
			collection.rider.Attach(self.scene, item)
		end
		ns.EnableFreeCamera(self.scene)
	end
end

function DetailMixin:Unwrap()
	local id = self.item.id
	if self.scene:IsUnwrapAnimating() or not self.item.needsFanfare then
		return
	end
	self.scene:StartUnwrapAnimation(function()
		local collection = self.journal.collection
		collection.ClearFanfare(id)
		local item = collection.Get(id)
		if item and self.item.id == id then
			self:SetItem(item, true)
		end
		self.journal:Refresh()
	end)
end
