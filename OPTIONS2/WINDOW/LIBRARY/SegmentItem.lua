-- One library tab's contents. The tab button itself lives in LIBRARY/Window.lua;
-- this is just the scrolling list behind it, shown only while its tab is active.

local SCROLL_W = 10

Options2.Library.SegmentItem = class(Turbine.UI.Control)
function Options2.Library.SegmentItem:Constructor(nameCtrl, nameDesc, library, typeIdx)
    Turbine.UI.Control.Constructor(self)

    self.library   = library
    self.typeIdx   = typeIdx
    self.controls  = {}
    self._nameCtrl = nameCtrl
    self._nameDesc = nameDesc
    self._count    = 0

    self:SetVisible(false)

    self.listbox = Turbine.UI.ListBox()
    self.listbox:SetParent(self)
    self.listbox:SetPosition(0, 0)
    self.listbox:SetBackColor(Options.Defaults.window.bg_sunken)
    self.listbox:SetMouseVisible(false)

    self.scrollbar = Turbine.UI.Lotro.ScrollBar()
    self.scrollbar:SetParent(self)
    self.scrollbar:SetPosition(0, 0)
    self.scrollbar:SetOrientation(Turbine.UI.Orientation.Vertical)
    self.scrollbar:SetWidth(SCROLL_W)
    self.listbox:SetVerticalScrollBar(self.scrollbar)
end

-- label for this segment's tab button, without the count
function Options2.Library.SegmentItem:GetTabText()
    return UTILS.GetText(self._nameCtrl, self._nameDesc)
end

function Options2.Library.SegmentItem:GetCount()
    return self._count
end

function Options2.Library.SegmentItem:LanguageChanged()
    for _, ctrl in ipairs(self.controls) do
        if ctrl.LanguageChanged ~= nil then ctrl:LanguageChanged() end
    end
end

function Options2.Library.SegmentItem:SizeChanged()
    local w, h = self:GetSize()
    if w <= 0 or h <= 0 then return end
    local list_w = w - SCROLL_W
    self.listbox:SetSize(list_w, h)
    self.scrollbar:SetPosition(list_w, 0)
    self.scrollbar:SetHeight(h)
    for i = 1, self.listbox:GetItemCount() do
        self.listbox:GetItem(i):SetWidth(list_w)
    end
end

local function by_token(a, b) return a.data.token < b.data.token end

-- Puts ctrl where Sort would have put it. The listbox is kept sorted by token
-- ( FillContent sorts it, and everything added later goes through here ), so a
-- binary search finds the place: the first row whose token is greater, after
-- any rows with the same token. That is a handful of comparisons instead of a
-- sort of the whole list for every new entry.
local function insert_sorted(listbox, ctrl)
    local token = ctrl.data.token or ""
    local lo, hi = 1, listbox:GetItemCount() + 1

    while lo < hi do
        local mid = math.floor((lo + hi) / 2)
        if token < (listbox:GetItem(mid).data.token or "") then
            hi = mid
        else
            lo = mid + 1
        end
    end

    if lo > listbox:GetItemCount() then
        listbox:AddItem(ctrl)
    else
        listbox:InsertItem(lo, ctrl)
    end
end

function Options2.Library.SegmentItem:SetList(list, filter)
    self.controls = {}
    self.listbox:ClearItems()
    for _, data in ipairs(list) do
        self.controls[#self.controls + 1] =
            Options2.Library.LibraryItem(data, self.typeIdx, self.library)
    end
    self._list  = list
    self._count = #list
    self:FillContent(filter or "")
end

function Options2.Library.SegmentItem:FillContent(text)
    self._filterText = text
    self.listbox:ClearItems()
    local list_w = math.max(0, self:GetWidth() - SCROLL_W)
    local lower  = string.lower(text)
    for _, ctrl in ipairs(self.controls) do
        if string.find(string.lower(ctrl.data.token or ""), lower, 1, true) then
            if list_w > 0 then ctrl:SetWidth(list_w) end
            self.listbox:AddItem(ctrl)
        end
    end
    self.listbox:Sort(by_token)
end

-- Adds only the entries appended to list since it was last set. While
-- recording, every new effect used to rebuild every row of the tab, a handful
-- of controls each, so the cost grew with everything collected so far. The
-- collections are only ever appended to, so the rows already built stay as
-- they are. Anything else, such as another list or one that shrank, gets the
-- full rebuild.
function Options2.Library.SegmentItem:SyncAppended(list)
    local count = self._count

    if list ~= self._list or #list < count
        or (count > 0 and self.controls[count].data ~= list[count]) then
        self:SetList(list, self._filterText)
        return
    end

    if #list == count then return end

    local list_w = math.max(0, self:GetWidth() - SCROLL_W)
    local lower  = string.lower(self._filterText or "")

    for i = count + 1, #list do
        local ctrl = Options2.Library.LibraryItem(list[i], self.typeIdx, self.library)
        self.controls[i] = ctrl
        if string.find(string.lower(ctrl.data.token or ""), lower, 1, true) then
            if list_w > 0 then ctrl:SetWidth(list_w) end
            insert_sorted(self.listbox, ctrl)
        end
    end

    self._count = #list
end

function Options2.Library.SegmentItem:Filter(text)
    self:FillContent(text)
end
