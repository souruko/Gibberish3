--=================================================================================================
--= Utility Functions        
--= ===============================================================================================
--= global library for utility functions
--=================================================================================================

---------------------------------------------------------------------------------------------------
-- math round function
---------------------------------------------------------------------------------------------------
_G.math.round = function( value )
	return math.floor( value + 0.5 );
end
---------------------------------------------------------------------------------------------------


---------------------------------------------------------------------------------------------------
-- screen ratio to pixel ( for loading position )
---------------------------------------------------------------------------------------------------
function ScreenRatioToPixel( left, top )

    return math.round( left * Options.ScreenWidth ), math.round( top * Options.ScreenHeight )

end
---------------------------------------------------------------------------------------------------

---------------------------------------------------------------------------------------------------
-- pixel to screen ratio ( for saving position )
---------------------------------------------------------------------------------------------------
function PixelToScreenRatio( left, top )

    return (left / Options.ScreenWidth), (top / Options.ScreenHeight)

end
---------------------------------------------------------------------------------------------------

---------------------------------------------------------------------------------------------------
-- keep a window inside the screen ( for loading and dragging )
-- the far edge is applied first so a window bigger than the screen keeps its
-- top left corner on screen instead of hanging off the top
---------------------------------------------------------------------------------------------------
function ClampToScreen( left, top, width, height )

    if left > Options.ScreenWidth - width then
        left = Options.ScreenWidth - width
    end

    if top > Options.ScreenHeight - height then
        top = Options.ScreenHeight - height
    end

    if left < 0 then
        left = 0
    end

    if top < 0 then
        top = 0
    end

    return left, top

end
---------------------------------------------------------------------------------------------------

---------------------------------------------------------------------------------------------------
-- keep the drag handle of a panel reachable ( for windows that can only be
-- moved by their title bar ). the window itself may hang off the left or right
-- edge - forcing a panel wider than the screen fully inside would pin it in
-- place - but HANDLE_VISIBLE pixels of the bar stay on screen and it can never
-- go above the top edge, where there would be no way to grab it again
---------------------------------------------------------------------------------------------------
local HANDLE_VISIBLE = 80

function ClampHandleToScreen( left, top, width, handle_height )

    if left > Options.ScreenWidth - HANDLE_VISIBLE then
        left = Options.ScreenWidth - HANDLE_VISIBLE
    end

    if left < HANDLE_VISIBLE - width then
        left = HANDLE_VISIBLE - width
    end

    if top > Options.ScreenHeight - handle_height then
        top = Options.ScreenHeight - handle_height
    end

    if top < 0 then
        top = 0
    end

    return left, top

end
---------------------------------------------------------------------------------------------------

---------------------------------------------------------------------------------------------------
-- set the draw order of a control again
-- a control that was detached and re-attached ( recycled timers ) loses its draw order, while the
-- lua side still holds the old value and lotro drops a setter that does not change anything, so the
-- value has to change once before it is set to the wanted one
---------------------------------------------------------------------------------------------------
function ForceZOrder( control, zOrder )

    if control == nil then
        return
    end

    control:SetZOrder( zOrder + 100 )
    control:SetZOrder( zOrder )

end
---------------------------------------------------------------------------------------------------

---------------------------------------------------------------------------------------------------
-- attach the windows inside a timer to that timer again ( recycled timers )
-- a window inside a timer only draws above the timer while the timer itself is in the listbox, so
-- a recycled timer draws bar and text behind frame and icon until its windows are attached again,
-- in the same order a new timer builds them
-- lotro drops a setter that does not change anything, so size, position and visibility are cleared
-- before the timer writes them again in Resize / ApplyZOrder
---------------------------------------------------------------------------------------------------
function RestoreInnerWindows( element, windows )

    for i = 1, #windows do

        local window = windows[i]

        window:SetParent( nil )
        window:SetParent( element )

        window:SetVisible( false )
        window:SetSize( 0, 0 )
        window:SetPosition( 0, 0 )

    end

    element:Resize()
    element:ApplyZOrder()

    for i = 1, #windows do
        windows[i]:SetVisible( true )
    end

end
---------------------------------------------------------------------------------------------------

---------------------------------------------------------------------------------------------------
-- fix get tourbine color from data
---------------------------------------------------------------------------------------------------
function ColorFix( color )

    if color == nil then
        return nil --Turbine.UI.Color.Black
    end

    return Turbine.UI.Color(color.R, color.G, color.B)

end
---------------------------------------------------------------------------------------------------

---------------------------------------------------------------------------------------------------
-- fix get tourbine color from data
---------------------------------------------------------------------------------------------------
local size_item = Turbine.UI.Control()
function GetImageSize( image )

    if image == nil then
        return 32, 32
    end

	if SafeSetBackground( size_item, image ) == false then
		return 32, 32
	end
	size_item:SetStretchMode(2)

	return size_item:GetSize()

end
---------------------------------------------------------------------------------------------------

---------------------------------------------------------------------------------------------------
-- put a picture on a control without letting a bad one take the plugin down
--
-- SetBackground raises an error when the client cannot load the picture: an
-- external file that is missing, misspelled or in a format LOTRO does not read
-- (only .tga and .jpg). Unprotected, that error aborts whatever built the
-- timer, and the plugin stops working. Here the control falls back to the
-- blank icon instead, and each bad path is reported once in the chat.
--
-- Returns true when the picture was set, false when the fallback was used.
---------------------------------------------------------------------------------------------------
local reportedBadImages = {}
function SafeSetBackground( control, image )

	if pcall( control.SetBackground, control, image ) then
		return true
	end

	local blank = IconID ~= nil and IconID.Blank or nil
	pcall( control.SetBackground, control, blank )

	local key = tostring( image )
	if reportedBadImages[ key ] == nil then
		reportedBadImages[ key ] = true
		Turbine.Shell.WriteLine( "Gibberish3: image could not be loaded: " .. key )
	end

	return false

end
---------------------------------------------------------------------------------------------------

---------------------------------------------------------------------------------------------------
-- put an image on a control so it can be drawn at a size other than its own
--
-- The order of these three calls is the whole point of this function and must
-- not be tidied away. Since update 49.6 the stretch mode takes the picture's
-- size from whatever is on the control at the moment the mode is set, so
-- setting the mode first - on a control with no picture yet - latches nothing,
-- and every SetSize afterwards leaves the picture at its own size. That is why
-- a timer larger than its icon drew the icon small in the corner.
--
-- So: the picture first, then mode 2 to snap the control to the picture's own
-- size, then mode 1 to switch to stretching the picture to the control. The
-- caller gives the control its real size afterwards and the picture follows.
--
-- This is how PrimePlugins draws every one of its icons.
---------------------------------------------------------------------------------------------------
function SetStretchedImage( control, image )

	SafeSetBackground( control, image )
	control:SetStretchMode( 2 )
	control:SetStretchMode( 1 )

end
---------------------------------------------------------------------------------------------------

---------------------------------------------------------------------------------------------------
-- allow a control to stretch the picture it is given
--
-- Update 49.6 draws a picture at its own size on a control that has no edge
-- attachments, however large the control is. This is what the release notes
-- mean by "must be used for controls with stretch modes in order for the
-- control to correctly scale with UI scaling", and it is the difference
-- between an icon that fills its timer and one that sits in the corner of it.
--
-- Same / Same / Opposite / Opposite pins the control to its own top left and
-- leaves its size alone: the right and bottom edges keep their distance from
-- the parent's *left* and *top*, so a parent being resized does not drag this
-- control with it. The layout code goes on setting the size itself, exactly as
-- it did, and only the stretching changes.
--
-- Called once, where the control is built. Does nothing on a client older than
-- 49.6, which stretched pictures without being asked.
---------------------------------------------------------------------------------------------------
function AttachImageEdges( control )

	if Turbine.UI.EdgeAttachmentType == nil then
		return
	end

	control:AttachEdges( Turbine.UI.EdgeAttachmentType.Same,
	                     Turbine.UI.EdgeAttachmentType.Same,
	                     Turbine.UI.EdgeAttachmentType.Opposite,
	                     Turbine.UI.EdgeAttachmentType.Opposite )

end
---------------------------------------------------------------------------------------------------

---------------------------------------------------------------------------------------------------
-- resolve a timer icon value, applying the external-image path prefix if enabled
---------------------------------------------------------------------------------------------------
function ResolveTimerIcon( icon, useExternalImage )

    if useExternalImage == true and type( icon ) == "string" then
        -- forgive the usual typing slips: spaces around the name, Windows
        -- backslashes, a leading slash
        icon = string.gsub( icon, "^%s+", "" )
        icon = string.gsub( icon, "%s+$", "" )
        icon = string.gsub( icon, "\\", "/" )
        icon = string.gsub( icon, "^/+", "" )
        if icon ~= "" then
            return "Gibberish3/IMAGES/" .. icon
        end
        return nil
    end

    return icon

end
---------------------------------------------------------------------------------------------------

---------------------------------------------------------------------------------------------------
-- format timer 
---------------------------------------------------------------------------------------------------
function TimerFormat( seconds, format )

    -- plain seconds
    if format == NumberFormat.Seconds then

        return tostring( math.floor(seconds) )

    -- minutes and seconds
    elseif format == NumberFormat.Minutes then

        if seconds <= 0 then
            return "00:00";
        else

            local mins = string.format("%02.f", math.floor(seconds/60));
            local secs = string.format("%02.f", math.floor(seconds - mins *60));
            return mins..":"..secs
        end

    -- one decimal place
    elseif format == NumberFormat.OneDecimal then

        -- local value =  tostring( math.floor(seconds * 10) / 10)
        local value = string.format("%.1f", seconds)

        return value

    end

end
---------------------------------------------------------------------------------------------------

---------------------------------------------------------------------------------------------------
-- get localized text
function GetText( control, description )

    local text 

    if control == nil or description == nil or Data.options.language == nil then
        text = ""
    else
        text = L[ Data.options.language ][ control ][ description ]

        if text == nil then
            text = ""
        end
    end

    return  text

end
---------------------------------------------------------------------------------------------------

---------------------------------------------------------------------------------------------------
-- 
function TextToColor( text )

    text = string.gsub(text, " ", "")

    local list = Split(text, ",")

    if #list ~= 3 then
        return nil --{ R=0, G=0, B=0 }

    end

    local r = tonumber( list[1] )
    local g = tonumber( list[2] )
    local b = tonumber( list[3] )

    if r == nil or g == nil or b == nil then
        return nil
    end

    -- fix values
    if r > 255 then
        r = 255
    end

    if r < 0 then
        r = 0
    end
    
    if g > 255 then
        g = 255
    end
  
    if g < 0 then
        g = 0
    end

    if b > 255 then
        b = 255
    end
  
    if b < 0 then
        b = 0
    end

    local color = {}
    color.R = r / 255
    color.G = g / 255
    color.B = b / 255

    return color

end
---------------------------------------------------------------------------------------------------

---------------------------------------------------------------------------------------------------
-- 
function ColorToText( color )

    if color == nil then
        return nil
    end

    local r, g, b

    r = tostring( math.floor( 255 * color.R ) )
    g = tostring( math.floor( 255 * color.G ) )
    b = tostring( math.floor( 255 * color.B ) )

    return r .. ", " .. g .. ", " .. b

end
---------------------------------------------------------------------------------------------------

---------------------------------------------------------------------------------------------------
-- split a string s at delimiter
function Split(s, delimiter)
    local result = {};
    for match in (s..delimiter):gmatch("(.-)"..delimiter) do
        table.insert(result, match);
    end
    return result;
end
---------------------------------------------------------------------------------------------------

---------------------------------------------------------------------------------------------------
-- convert string to bool
function ToBool( string )
    return (string == "true")
end
---------------------------------------------------------------------------------------------------

---------------------------------------------------------------------------------------------------
-- returns string with targets
function ListOfTargetsToString( list )

    local string = ""

    for index, value in ipairs(list) do
        string = string .. value .. ";"
    end

    return string

end
---------------------------------------------------------------------------------------------------

---------------------------------------------------------------------------------------------------
-- returns list of targets
function StringOfTargetsToList( text )

    text = string.gsub(text, "%s*;%s*", ";")

    local list = Split( text, ";" )
    local return_list = {}

    for index, value in ipairs(list) do
        if value ~= "" then
            return_list[#return_list+1] = value
        end
    end
   
    return return_list

end
---------------------------------------------------------------------------------------------------

---------------------------------------------------------------------------------------------------
-- returns a deep copy of a given table 
function _G.deepcopy(object)
    local lookup_table = {}
    local function _copy(object)
        if type(object) ~= "table" then
            return object
        elseif lookup_table[object] then
            return lookup_table[object]
        end
        local new_table = {}
        lookup_table[object] = new_table
        for index, value in pairs(object) do
            new_table[_copy(index)] = _copy(value)
        end
        return setmetatable(new_table, getmetatable(object))
    end
    return _copy(object)
end
---------------------------------------------------------------------------------------------------