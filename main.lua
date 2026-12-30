-- Pilot Browser for Tacview
-- Menu-only implementation. No drawing over the 3D view.
--
-- Uses only documented Tacview Lua APIs.
-- Tested for Lua syntax here, but not executed inside Tacview.

local Tacview = require("Tacview187")

Tacview.AddOns.Current.SetTitle("Pilot Browser")
Tacview.AddOns.Current.SetVersion("0.1.0")
Tacview.AddOns.Current.SetAuthor("ChatGPT & Havhingstor")

local Telemetry = Tacview.Telemetry
local UI = Tacview.UI
local Menus = UI.Menus
local Context = Tacview.Context

local CONFIG = {
	activeOnly = false,
	search = nil,
	airOnly = false,
}

local lastList = {}
local lastDialog

-- Table Dialog Function

local DIALOG_ACTION = {
	SELECT = 1,
	FIRST = 2,
	LAST = 3,
}

local function CreateTableDialog(title, columns, rows, mainButtonCallbacks, mainButtonTitles)
	-- columns: { "Pilot", "Callsign", "Aircraft", "ID", "First", "Last" }
	--
	-- rows: {
	--     { "Pilot 1", "VIPER11", "F-16C", "1234", "12:00", "12:30",
	--       function(action) ... end
	--     },
	-- }

	local ROW_HEIGHT = 15
	local VERTICAL_TEXT_OFFSET = 3
	local HEADER_HEIGHT = 15
	local ROWS_PER_PAGE = 15
	local PADDING = 10
	local ACTION_WIDTH = 35
	local ACTION_WIDTH_LONG = 70
	local CHAR_WIDTH = 4

	local currentPage = 1

	-- Calculate column widths
	local columnWidths = {}
	local tableWidth = 0

	for i, name in ipairs(columns) do
		local charNum = #name

		for _, row in ipairs(rows) do
			charNum = math.max(charNum, #tostring(row[i] or ""))
		end

		local width = charNum * CHAR_WIDTH + PADDING
		columnWidths[i] = width
		tableWidth = tableWidth + width
	end

	tableWidth = tableWidth + ACTION_WIDTH * 3
	tableWidth = math.max(tableWidth, ACTION_WIDTH * 4 + ACTION_WIDTH_LONG * 4 + PADDING)

	local function ShowPage()
		if lastDialog then
			UI.DialogBox.Hide(lastDialog)
		end

		local totalPages = math.max(1, math.ceil(#rows / ROWS_PER_PAGE))

		currentPage = math.min(currentPage, totalPages)

		local height = PADDING * 3 + HEADER_HEIGHT + (ROWS_PER_PAGE + 1) * ROW_HEIGHT

		lastDialog = UI.DialogBox.Create(title, tableWidth + PADDING * 2, height, "GenericTableDialog")

		local x = PADDING
		local y = PADDING

		-- Headers
		for i, column in ipairs(columns) do
			UI.DialogBox.AddText(
				lastDialog,
				column,
				x,
				y + VERTICAL_TEXT_OFFSET,
				columnWidths[i],
				HEADER_HEIGHT - VERTICAL_TEXT_OFFSET
			)

			x = x + columnWidths[i]
		end

		y = y + HEADER_HEIGHT

		-- Rows
		local first = (currentPage - 1) * ROWS_PER_PAGE + 1
		local last = math.min(first + ROWS_PER_PAGE - 1, #rows)

		for i = first, last do
			local row = rows[i]
			x = PADDING

			-- Data columns
			for columnIndex = 1, #columns do
				UI.DialogBox.AddText(
					lastDialog,
					tostring(row[columnIndex] or ""),
					x,
					y + VERTICAL_TEXT_OFFSET,
					columnWidths[columnIndex],
					ROW_HEIGHT - VERTICAL_TEXT_OFFSET
				)

				x = x + columnWidths[columnIndex]
			end

			-- Action buttons
			for _, action in ipairs({
				DIALOG_ACTION.SELECT,
				DIALOG_ACTION.FIRST,
				DIALOG_ACTION.LAST,
			}) do
				local callback = row[#columns + 1]

				UI.DialogBox.AddButton(
					lastDialog,
					({
						[DIALOG_ACTION.SELECT] = "Select",
						[DIALOG_ACTION.FIRST] = "First",
						[DIALOG_ACTION.LAST] = "Last",
					})[action],
					x,
					y,
					ACTION_WIDTH,
					ROW_HEIGHT,
					function()
						if callback then
							callback(action)
						end
					end
				)

				x = x + ACTION_WIDTH
			end

			y = y + ROW_HEIGHT
		end

		x = PADDING
		y = height - ROW_HEIGHT - PADDING

		-- Pagination
		UI.DialogBox.AddButton(lastDialog, "Previous", x, y, ACTION_WIDTH, ROW_HEIGHT, function()
			if currentPage > 1 then
				currentPage = currentPage - 1
				ShowPage()
				UI.DialogBox.Show(lastDialog)
			end
		end)

		x = x + ACTION_WIDTH

		local pageText = string.format("%d / %d", currentPage, totalPages)
		local actualWidth = #pageText * CHAR_WIDTH
		local widthOffset = math.ceil((ACTION_WIDTH - actualWidth) / 2)

		UI.DialogBox.AddText(
			lastDialog,
			pageText,
			x + widthOffset,
			y + VERTICAL_TEXT_OFFSET,
			ACTION_WIDTH - widthOffset,
			ROW_HEIGHT - VERTICAL_TEXT_OFFSET
		)

		x = x + ACTION_WIDTH

		UI.DialogBox.AddButton(lastDialog, "Next", x, y, ACTION_WIDTH, ROW_HEIGHT, function()
			if currentPage < totalPages then
				currentPage = currentPage + 1
				ShowPage()
				UI.DialogBox.Show(lastDialog)
			end
		end)

		x = x + ACTION_WIDTH + PADDING

		local refreshFunction = mainButtonCallbacks[1]
		local resetFilter = mainButtonCallbacks[2]
		local currentFilter = mainButtonCallbacks[3]
		local airFilter = mainButtonCallbacks[4]
		local textFilter = mainButtonCallbacks[5]

		local refreshTitle = mainButtonTitles[1]
		local resetTitle = mainButtonTitles[2]
		local currentTitle = mainButtonTitles[3]
		local airTitle = mainButtonTitles[4]
		local textTitle = mainButtonTitles[5]

		if refreshFunction and refreshTitle then
			UI.DialogBox.AddButton(lastDialog, refreshTitle, x, y, ACTION_WIDTH, ROW_HEIGHT, function()
				refreshFunction()
			end)

			x = x + ACTION_WIDTH
		end

		if refreshFunction and resetFilter and resetTitle then
			UI.DialogBox.AddButton(lastDialog, resetTitle, x, y, ACTION_WIDTH_LONG, ROW_HEIGHT, function()
				resetFilter()
				refreshFunction()
			end)

			x = x + ACTION_WIDTH_LONG
		end

		if refreshFunction and currentFilter and currentTitle then
			UI.DialogBox.AddButton(lastDialog, currentTitle, x, y, ACTION_WIDTH_LONG, ROW_HEIGHT, function()
				currentFilter()
				refreshFunction()
			end)

			x = x + ACTION_WIDTH_LONG
		end

		if refreshFunction and airFilter and airTitle then
			UI.DialogBox.AddButton(lastDialog, airTitle, x, y, ACTION_WIDTH_LONG, ROW_HEIGHT, function()
				airFilter()
				refreshFunction()
			end)

			x = x + ACTION_WIDTH_LONG
		end

		if refreshFunction and textFilter and textTitle then
			UI.DialogBox.AddButton(lastDialog, textTitle, x, y, ACTION_WIDTH_LONG, ROW_HEIGHT, function()
				textFilter()
				refreshFunction()
			end)

			x = x + ACTION_WIDTH_LONG
		end

		UI.DialogBox.Show(lastDialog)
	end

	ShowPage()

	return lastDialog
end

-- End of Table Dialog

local pilotIndex = Telemetry.GetObjectsTextPropertyIndex("Pilot", false)
local callsignIndex = Telemetry.GetObjectsTextPropertyIndex("CallSign", false)

local objects = {}
local lastBuiltSignature

local function isNonEmpty(value)
	return type(value) == "string" and value:match("%S") ~= nil
end

local function fitsFilter(object)
	if CONFIG.search then
		local pattern = CONFIG.search:lower()

		local pilot = tostring(object.pilot or ""):lower()
		local callsign = tostring(object.callsign or ""):lower()
		local aircraft = tostring(object.aircraft or ""):lower()
		local id = tostring(object.id or ""):lower()

		return pilot:find(pattern, 1, true)
			or callsign:find(pattern, 1, true)
			or aircraft:find(pattern, 1, true)
			or id:find(pattern, 1, true)
	end

	return true
end

local function selectAndJump(object, absoluteTime)
	Context.SetAbsoluteTime(absoluteTime)
	Context.SetSelectedObject(0, object.handle)
end

local function getLatestTextSample(handle, propertyIndex)
	if propertyIndex == Telemetry.InvalidPropertyIndex then
		return nil
	end

	local count = Telemetry.GetTextSampleCount(handle, propertyIndex) or 0
	local latestValue
	local latestTime = -math.huge

	for sampleIndex = 0, count - 1 do
		local value, sampleTime = Telemetry.GetTextSampleFromIndex(handle, sampleIndex, propertyIndex)

		if isNonEmpty(value) and sampleTime and sampleTime >= latestTime then
			latestValue = value
			latestTime = sampleTime
		end
	end

	return latestValue
end

local function getObjectData(handle)
	local pilot = getLatestTextSample(handle, pilotIndex)
	local isntAir = not Telemetry.AnyGivenTagActive(Telemetry.GetCurrentTags(handle), Telemetry.Tags.Air)
	if not isNonEmpty(pilot) or (CONFIG.airOnly and isntAir) then
		return nil
	end

	local callsign = getLatestTextSample(handle, callsignIndex)
	local firstSeen, lastSeen = Telemetry.GetLifeTime(handle)

	return {
		handle = handle,
		id = Telemetry.GetObjectId(handle),
		pilot = pilot,
		callsign = callsign,
		aircraft = Telemetry.GetCurrentShortName(handle) or "Unknown",
		firstSeen = firstSeen,
		lastSeen = lastSeen,
	}
end

local function getActiveObjectSet()
	local active = {}
	local activeHandles = Context.GetActiveObjectList() or {}

	for _, handle in ipairs(activeHandles) do
		active[handle] = true
	end

	return active
end

local function collectObjects()
	local result = {}
	local active = CONFIG.activeOnly and getActiveObjectSet() or nil

	if Telemetry.IsEmpty() then
		objects = result
		return objects
	end

	local objectCount = Telemetry.GetObjectCount() or 0
	for index = 0, objectCount - 1 do
		local handle = Telemetry.GetObjectHandleByIndex(index)

		if handle and (not active or active[handle]) then
			local object = getObjectData(handle)
			if object and fitsFilter(object) then
				result[#result + 1] = object
			end
		end
	end

	table.sort(result, function(a, b)
		local aPilot = a.pilot:lower()
		local bPilot = b.pilot:lower()

		if aPilot ~= bPilot then
			return aPilot < bPilot
		end

		local aTime = a.firstSeen
		local bTime = b.firstSeen
		if aTime and bTime and aTime ~= bTime then
			return aTime < bTime
		end

		local aId = tostring(a.id or "")
		local bId = tostring(b.id or "")
		if aId ~= bId then
			return aId < bId
		end

		return tostring(a.handle) < tostring(b.handle)
	end)

	objects = result
	return objects
end

local function formatTime(value)
	if not value then
		return "-"
	end

	if value == Telemetry.BeginningOfTime then
		value, _ = Telemetry.GetDataTimeRange()
	elseif value == Telemetry.EndOfTime then
		_, value = Telemetry.GetDataTimeRange()
	end

	local formatted = UI.Format.AbsoluteTimeToISOText(value)
	return formatted and tostring(formatted):sub(12, 19) or "-"
end

local function buildColumns(list)
	local hasCallsign = false

	for _, object in ipairs(list) do
		if isNonEmpty(object.callsign) then
			hasCallsign = true
			break
		end
	end

	local columns = {
		{ key = "pilot", title = "PILOT" },
	}

	if hasCallsign then
		columns[#columns + 1] = { key = "callsign", title = "CALLSIGN" }
	end

	columns[#columns + 1] = { key = "aircraft", title = "AIRCRAFT" }
	columns[#columns + 1] = { key = "id", title = "ID" }
	columns[#columns + 1] = { key = "firstSeenText", title = "FIRST SEEN" }
	columns[#columns + 1] = { key = "lastSeenText", title = "LAST SEEN" }

	for _, object in ipairs(list) do
		object.firstSeenText = formatTime(object.firstSeen)
		object.lastSeenText = formatTime(object.lastSeen)

		for _, column in ipairs(columns) do
			local value = object[column.key]
			if column.key == "id" then
				value = tostring(value or "-")
			elseif column.key == "callsign" then
				value = isNonEmpty(value) and value or "-"
			else
				value = tostring(value or "-")
			end

			object[column.key .. "Display"] = value
		end
	end

	return columns
end

local function makeSignature(list)
	local parts = { CONFIG.activeOnly and "active" or "all" }

	for _, object in ipairs(list) do
		parts[#parts + 1] = table.concat({
			tostring(object.handle),
			tostring(object.id),
			object.pilot,
			tostring(object.callsign or ""),
			tostring(object.firstSeen or ""),
			tostring(object.lastSeen or ""),
		}, "\t")
	end

	return table.concat(parts, "\n")
end

local function selectObject(object)
	-- The API documents objectIndex 0 as the primary selected object.
	Context.SetSelectedObject(0, object.handle)
end

local function buildAircraftList()
	local list = collectObjects()
	local signature = makeSignature(list)

	if signature == lastBuiltSignature then
		Tacview.Log.Info("Pilot Browser: aircraft list is already up to date (", #list, " objects).")
		return
	end

	lastList = {}
	lastBuiltSignature = nil

	if #list == 0 then
		Tacview.Log.Info("Pilot Browser: no objects with a non-empty Pilot property found (with the current filters).")
		return
	end

	local columns = buildColumns(list)

	for _, object in ipairs(list) do
		local values = {}

		for _, column in ipairs(columns) do
			values[#values + 1] = object[column.key .. "Display"]
		end

		values[#values + 1] = function(action)
			if action == DIALOG_ACTION.FIRST then
				selectAndJump(object, object.firstSeen)
			elseif action == DIALOG_ACTION.LAST then
				selectAndJump(object, object.lastSeen)
			else
				selectObject(object)
			end
		end

		lastList[#lastList + 1] = values
	end

	lastBuiltSignature = signature

	Tacview.Log.Info("Pilot Browser: generated list for ", #list, " pilot-bearing object(s).")
end

local function showTableDialog()
	buildAircraftList()
	local airOnly = CONFIG.airOnly and " (Air Only)" or ""
	local scope = CONFIG.activeOnly and string.format(" (active at %s)", formatTime(Context.GetAbsoluteTime())) or ""
	local search = CONFIG.search and string.format(" (filter: %s)", CONFIG.search) or ""
	local title = string.format("Pilots%s%s%s (%d)", airOnly, scope, search, lastList and #lastList or 0)
	local header = { "Pilot" }

	if lastList and #lastList > 0 and #lastList[1] > 6 then
		header[#header + 1] = "Callsign"
	end

	header[#header + 1] = "Aircraft"
	header[#header + 1] = "ID"
	header[#header + 1] = "First"
	header[#header + 1] = "Last"

	local mainButtonCallbacks = {
		showTableDialog,
		function()
			CONFIG.activeOnly = false
			CONFIG.airOnly = false
			CONFIG.search = nil
		end,
		function()
			CONFIG.activeOnly = not CONFIG.activeOnly
		end,
		function()
			CONFIG.airOnly = not CONFIG.airOnly
		end,
		function()
			local input = UI.MessageBox.InputText(
				"Pilot Browser",
				"Filter by pilot, callsign, aircraft type or object ID:",
				CONFIG.search or ""
			)

			if not input then
				return
			end

			if input ~= "" then
				CONFIG.search = input
			else
				CONFIG.search = nil
			end
		end,
	}

	local mainButtonTitles = {
		"Refresh",
		"Reset Filters",
	}

	if CONFIG.activeOnly then
		mainButtonTitles[#mainButtonTitles + 1] = "Turn Active Filter Off"
	else
		mainButtonTitles[#mainButtonTitles + 1] = "Turn Active Filter On"
	end

	if CONFIG.airOnly then
		mainButtonTitles[#mainButtonTitles + 1] = "Turn Air Filter Off"
	else
		mainButtonTitles[#mainButtonTitles + 1] = "Turn Air Filter On"
	end

	mainButtonTitles[#mainButtonTitles + 1] = "Set text filter..."

	lastDialog = CreateTableDialog(title, header, lastList or {}, mainButtonCallbacks, mainButtonTitles)
end

Menus.AddCommand(nil, "Pilot Browser", function()
	showTableDialog()
end)

Tacview.Log.Info(
	"Pilot Browser 0.1.0 loaded. Open Add-ons > Pilot Browser and choose 'Show pilots' after loading a recording."
)
