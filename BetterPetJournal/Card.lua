-- One tile in the grid.
local _, ns = ...

local MODEL_FILL = 0.85
local BORDER = CreateColor(0.45, 0.35, 0.2)
local BORDER_HOVER = CreateColor(1, 0.82, 0)
local BORDER_ACTIVE = CreateColor(0.3, 0.9, 0.3)

BetterPetJournalCardMixin = {}

function BetterPetJournalCardMixin:OnLoad()
	self:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	self:RegisterForDrag("LeftButton")
	self:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14 })
	self.Overlay:SetFrameLevel(self:GetFrameLevel() + 5)
	-- Let clicks and hovering reach the tile.
	self.Scene:EnableMouse(false)
end

function BetterPetJournalCardMixin:Init(journal, item)
	local old = self.item
	self.journal, self.item = journal, item
	if not old or old.id ~= item.id or old.displayID ~= item.displayID
		or old.needsFanfare ~= item.needsFanfare then
		ns.ShowModel(self.Scene, journal.collection, item, MODEL_FILL)
	end

	self.Overlay.Name:SetText(item.name)
	self.Overlay.Name:SetTextColor((item.wrongFaction and RED_FONT_COLOR or NORMAL_FONT_COLOR):GetRGB())
	self.Overlay.Favorite:SetShown(item.isFavorite)
	self.Overlay.New:SetShown(item.needsFanfare)
	self:UpdateBorder()
end

function BetterPetJournalCardMixin:UpdateBorder()
	local color = self.isHovered and BORDER_HOVER or self.item.isActive and BORDER_ACTIVE or BORDER
	self:SetBackdropBorderColor(color:GetRGB())
end

function BetterPetJournalCardMixin:OnEnter()
	self.isHovered = true
	self:UpdateBorder()

	local item = self.item
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetText(item.name, 1, 1, 1)
	if item.speciesName then
		GameTooltip:AddLine(item.speciesName)
	end
	if item.typeName then
		GameTooltip:AddLine(item.typeName, 0.6, 0.6, 0.6)
	end
	if item.sourceText ~= "" then
		GameTooltip:AddLine(item.sourceText, 1, 1, 1, true)
	end
	local errorText = self.journal.collection.GetError(item.id)
	if errorText and errorText ~= "" then
		GameTooltip_AddErrorLine(GameTooltip, errorText, true)
	end
	GameTooltip:AddLine("Click to view. Right-click for options.", 0.1, 1, 0.1)
	GameTooltip:Show()
end

function BetterPetJournalCardMixin:OnLeave()
	self.isHovered = false
	self:UpdateBorder()
	GameTooltip:Hide()
end

function BetterPetJournalCardMixin:OnClick(button)
	local journal, id = self.journal, self.item.id
	if IsModifiedClick("CHATLINK") then
		local link = journal.collection.GetLink(id)
		if link then
			ChatFrameUtil.InsertLink(link)
		end
	elseif button == "RightButton" then
		journal:ShowItemMenu(self, id)
	elseif GetCursorInfo() then
		ClearCursor()
	else
		PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
		journal:Open(id)
	end
end

-- Pets and mounts can be dragged to an action bar, as in the default journals.
function BetterPetJournalCardMixin:OnDragStart()
	self.journal.collection.Pickup(self.item.id)
end
