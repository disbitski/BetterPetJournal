-- Shows a pet or mount in a ModelScene and fits the camera to it, whatever its size.
local _, ns = ...

local MAX_PITCH = 1.3

local function FitCamera(scene, actor, fill)
	local camera = scene:GetActiveCamera()
	local width, height = scene:GetSize()
	if not camera or camera:GetCameraType() ~= "OrbitCamera" or width == 0 or height == 0 then
		return
	end
	local x1, y1, z1, x2, y2, z2 = actor:GetActiveBoundingBox()
	if not x1 then
		return -- invisible model
	end

	local scale = actor:GetScale()
	-- The model turns, so its width on screen is somewhere between its sides and its diagonal.
	local modelWidth = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2) * scale * 0.85
	local modelHeight = (z2 - z1) * scale
	if modelWidth <= 0 and modelHeight <= 0 then
		return
	end

	-- The field of view spans the scene's diagonal.
	local diagonal = math.sqrt(width * width + height * height)
	local viewPerDistance = 2 * math.tan(scene:GetCameraFieldOfView() / 2)
	local distance = math.max(modelWidth * diagonal / width, modelHeight * diagonal / height)
		/ (viewPerDistance * fill) + modelWidth / 4

	scene:SetCameraNearClip(distance * 0.02)
	scene:SetCameraFarClip(distance * 20)

	camera:SetTargetSpline(nil)
	camera:SetOrientationSpline(nil)
	camera:SetTarget(0, 0, 0)
	camera:SetMinZoomDistance(distance * 0.4)
	camera:SetMaxZoomDistance(distance * 1.8)
	camera:SetZoomDistance(distance)
	camera:SnapAllInterpolatedValues()
end

-- fill: how much of the scene the model should take up, from 0 to 1.
function ns.ShowModel(scene, collection, item, fill)
	scene:ClearScene()
	if not item.displayID then
		return
	end

	scene:SetFromModelSceneID(item.sceneID, true)

	local actor = scene:GetActorByTag("unwrapped")
	if not actor then
		return
	end
	actor:SetModelByCreatureDisplayID(item.displayID)
	collection.Animate(actor, item)
	scene:PrepareForFanfare(item.needsFanfare)

	local wrappedActor = scene:GetActorByTag("wrapped")
	for _, part in pairs({ actor, wrappedActor }) do
		part:SetUseCenterForOrigin(true, true, true)
		part:SetPosition(0, 0, 0)
	end

	-- New pets and mounts are still gift-wrapped, so fit the camera to the box instead.
	local visibleActor = item.needsFanfare and wrappedActor or actor
	-- Runs once the model has loaded and its scale is final.
	visibleActor:SetOnSizeChangedCallback(function()
		FitCamera(scene, visibleActor, fill)
	end)
	if visibleActor:IsLoaded() then
		FitCamera(scene, visibleActor, fill)
	end
end

-- Left-drag rotates freely, right-drag moves the model, the wheel zooms.
function ns.EnableFreeCamera(scene)
	local camera = scene:GetActiveCamera()
	if not camera or camera:GetCameraType() ~= "OrbitCamera" then
		return
	end
	camera.SetPitch = function(self, pitch)
		OrbitCameraMixin.SetPitch(self, Clamp(pitch, -MAX_PITCH, MAX_PITCH))
	end
	camera:SetLeftMouseButtonYMode(ORBIT_CAMERA_MOUSE_MODE_PITCH_ROTATION, true)
	camera:SetRightMouseButtonXMode(ORBIT_CAMERA_MOUSE_PAN_HORIZONTAL, true)
	camera:SetRightMouseButtonYMode(ORBIT_CAMERA_MOUSE_PAN_VERTICAL, true)
end
