local _, ns = ...

EventUtil.ContinueOnAddOnLoaded("BetterPetJournal", function()
	ns.InitSettings()
	-- Blizzard loads its journals the first time they are opened.
	EventUtil.ContinueOnAddOnLoaded("Blizzard_Collections", function()
		ns.journals = {}
		for _, collection in ipairs(ns.collections) do
			ns.journals[collection.key] = ns.ReplaceJournal(collection)
		end
	end)
end)
