-- Clarity UI: paste this complete file into your executor.
local Library = (function()
-- Clarity UI | client-side Luau UI library. No game logic is included.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local Http = game:GetService("HttpService")
local Library = { Version = "1.4.1" }
local Window, Tab, Section = {}, {}, {}
Window.__index, Tab.__index, Section.__index = Window, Tab, Section
local C = {
    Background = Color3.fromRGB(22, 20, 22), Border = Color3.fromRGB(35, 33, 35),
    Text = Color3.fromRGB(235, 235, 235), Muted = Color3.fromRGB(103, 100, 102),
    Field = Color3.fromRGB(31, 29, 31), Accent = Color3.fromRGB(0, 211, 159),
}
local function create(class, parent, properties)
    local obj = Instance.new(class)
    if obj:IsA("GuiObject") then obj.BorderSizePixel = 0 end
    for key, value in pairs(properties or {}) do
        obj[key] = (key == "ZIndex" and obj:IsA("GuiObject")) and value * 2 or value
    end
    obj.Parent = parent
    return obj
end
local function frame(parent, x, y, w, h, color, z)
    return create("Frame", parent, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
        BackgroundColor3 = color or C.Background, ZIndex = z or 2 })
end
local function button(parent, x, y, w, h, z)
    return create("TextButton", parent, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
        Text = "", BackgroundTransparency = 1, AutoButtonColor = false, ZIndex = z or 5 })
end
local function gradient(obj, top, bottom, rotation)
    -- UIGradient multiplies its colors by the GuiObject color. Keep the base white.
    obj.BackgroundColor3 = Color3.new(1, 1, 1)
    return create("UIGradient", obj, { Color = ColorSequence.new(top, bottom), Rotation = rotation or 90 })
end
local function finite(n) return type(n) == "number" and n == n and math.abs(n) < math.huge end
local function copy(v)
    if type(v) ~= "table" then return v end
    local out = {}; for k, item in pairs(v) do out[k] = copy(item) end; return out
end
local function emit(callback, ...)
    if not callback then return end
    local args = table.pack(...)
    task.spawn(function()
        local ok, err = pcall(callback, table.unpack(args, 1, args.n))
        if not ok then warn("[Clarity callback] " .. tostring(err)) end
    end)
end
local function connect(w, signal, fn, popup)
    local conn = signal:Connect(fn)
    table.insert(popup and w._popupConnections or w._connections, conn)
    return conn
end
local function disconnect(list)
    for _, conn in ipairs(list) do conn:Disconnect() end
    table.clear(list)
end
local function outline(obj, color)
    return create("UIStroke", obj, { Color = color or C.Border, Thickness = 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border, LineJoinMode = Enum.LineJoinMode.Miter })
end
local function textShadow(w, obj, popup)
    if not w.TextShadow then return end
    local shadow = create("TextLabel", obj.Parent, { Name = "TextShadow", BackgroundTransparency = 1,
        TextColor3 = Color3.new(0, 0, 0), TextStrokeTransparency = 1, Active = false })
    obj.ZIndex = obj.ZIndex + 1
    local props = { "Text", "Size", "AnchorPoint", "Rotation", "Visible", "TextSize", "FontFace",
        "TextXAlignment", "TextYAlignment", "TextTruncate", "TextWrapped", "TextScaled", "RichText",
        "LineHeight", "MaxVisibleGraphemes" }
    local function sync()
        if w._destroyed then return end
        for _, key in ipairs(props) do shadow[key] = obj[key] end
        shadow.Parent = obj.Parent
        local p = obj.Position
        shadow.Position = UDim2.new(p.X.Scale, p.X.Offset + 1, p.Y.Scale, p.Y.Offset + 1)
        shadow.ZIndex = obj.ZIndex - 1
        shadow.TextTransparency = math.max(obj.TextTransparency, 0.15)
    end
    sync()
    connect(w, obj.Changed, sync, popup)
    connect(w, obj.Destroying, function() shadow:Destroy() end, popup)
end
local function label(w, parent, text, x, y, width, bold, z)
    local obj = create("TextLabel", parent, { Name = "Text", Text = text, Position = UDim2.fromOffset(x, y),
        Size = UDim2.fromOffset(width, 16), BackgroundTransparency = 1,
        TextColor3 = C.Text, TextSize = w.TextSize, TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center, Font = bold and Enum.Font.ArialBold or Enum.Font.Arial,
        ZIndex = z or 4, RichText = false, TextStrokeTransparency = 1 })
    local font = bold and w.BoldFont or w.Font
    if font then obj.FontFace = font end
    textShadow(w, obj, (z or 4) >= 50)
    return obj
end
local function layout(w, fn)
    table.insert(w._layouts, fn); fn()
end
local function viewport(w)
    local size = w.Gui.AbsoluteSize
    if size.X > 0 and size.Y > 0 then return size end
    local camera = workspace.CurrentCamera
    return camera and camera.ViewportSize or Vector2.new(1920, 1080)
end
local function attachment(w, row, width)
    local info = w._rowInfo[row]
    info.Reserved = info.Reserved + width
    local holder = frame(row, 0, 0, width, 17, C.Background, 5)
    holder.BackgroundTransparency = 1
    holder.Position = UDim2.new(1, -info.Reserved, 0, 0)
    if info.Hit then info.Hit.Size = UDim2.new(1, -info.Reserved, 0, 17) end
    if info.Label then info.Label.Size = UDim2.new(1, -info.Reserved - info.Label.Position.X.Offset - 3, 0, 16) end
    return holder
end
local function checker(parent, x, y, width, height, z)
    local bg = frame(parent, x, y, width, height, Color3.fromRGB(170, 170, 170), z)
    for cy = 0, math.ceil(height / 4) - 1 do
        for cx = 0, math.ceil(width / 4) - 1 do
            if (cx + cy) % 2 == 0 then
                frame(bg, cx * 4, cy * 4, math.min(4, width - cx * 4), math.min(4, height - cy * 4), Color3.fromRGB(95, 95, 95), z)
            end
        end
    end
    return bg
end

local function inputName(input)
    if input.UserInputType == Enum.UserInputType.Keyboard then return input.KeyCode.Name end
    local name = input.UserInputType.Name
    if name == "MouseButton1" or name == "MouseButton2" or name == "MouseButton3" then return name end
end
local function validKey(key)
    if key == "None" or key == "MouseButton1" or key == "MouseButton2" or key == "MouseButton3" then return true end
    if type(key) ~= "string" or key == "Unknown" then return false end
    local ok, item = pcall(function() return Enum.KeyCode[key] end)
    return ok and item ~= nil
end
local function point(input) return Vector2.new(input.Position.X, input.Position.Y) end
local function beginDrag(w, target, fn, popup, prepare)
    connect(w, target.InputBegan, function(input)
        if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
        if w._drag then return end
        if prepare then prepare(input) end
        w._drag = { Input = input, Touch = input.UserInputType == Enum.UserInputType.Touch, Apply = fn, Popup = popup == true }
        fn(point(input))
    end, popup)
end
local function fraction(obj, pos)
    local p, size = obj.AbsolutePosition, obj.AbsoluteSize
    return math.clamp((pos.X - p.X) / math.max(1, size.X), 0, 1),
        math.clamp((pos.Y - p.Y) / math.max(1, size.Y), 0, 1)
end

-- Executor assets are optional. Supply functions explicitly, or use common globals.
-- Only fonts/images are downloaded; remote Lua is never evaluated here.
function Library.LoadAssets(options)
    options = options or {}
    local fs = options.FileSystem or { Read = readfile, Write = writefile, Exists = isfile,
        MakeFolder = makefolder, IsFolder = isfolder, Asset = getcustomasset or getsynasset }
    local result = { Errors = {}, Images = {} }
    if type(fs.Write) ~= "function" or type(fs.Asset) ~= "function" then
        table.insert(result.Errors, "writefile/getcustomasset unavailable; using built-in fonts and gradients")
        return result
    end
    local directory = options.Folder or "clarity-ui/assets"
    if fs.MakeFolder then
        local path = ""
        for part in directory:gmatch("[^/]+") do
            path = path == "" and part or path .. "/" .. part
            if not fs.IsFolder or not fs.IsFolder(path) then pcall(fs.MakeFolder, path) end
        end
    end
    local fetch = options.HttpGet or function(url) return game:HttpGet(url) end
    local function asset(name, url)
        local path = directory .. "/" .. name
        if not fs.Exists or not fs.Exists(path) then fs.Write(path, fetch(url)) end
        return fs.Asset(path)
    end
    local ok, err = pcall(function()
        local regular = asset("regular.ttf", "https://raw.githubusercontent.com/tanchdenis/clarit/main/assets/regular.ttf")
        local bold = asset("bold.ttf", "https://raw.githubusercontent.com/tanchdenis/clarit/main/assets/bold.ttf")
        local family = { name = "Clarity Tahoma", faces = {
            { name = "Regular", weight = 400, style = "normal", assetId = regular },
            { name = "Bold", weight = 700, style = "normal", assetId = bold },
        } }
        local path = directory .. "/family.json"
        fs.Write(path, Http:JSONEncode(family))
        local id = fs.Asset(path)
        result.Font = Font.new(id, Enum.FontWeight.Regular)
        result.BoldFont = Font.new(id, Enum.FontWeight.Bold)
    end)
    if not ok then table.insert(result.Errors, tostring(err)) end
    for _, name in ipairs({ "saturation", "value", "hue" }) do
        local success, value = pcall(asset, name .. ".png", "https://raw.githubusercontent.com/tanchdenis/clarit/main/assets/" .. name .. ".png")
        if success then result.Images[name] = value else table.insert(result.Errors, tostring(value)) end
    end
    return result
end

function Library:CreateWindow(options)
    options = options or {}
    local assets = options.Assets or {}
    local w = setmetatable({ _connections = {}, _popupConnections = {}, _controls = {}, _binds = {},
        _tabs = {}, _layouts = {}, _rowInfo = {}, Flags = {}, Accent = options.Accent or C.Accent, TextSize = math.max(12, options.TextSize or 12),
        TextShadow = options.TextShadow ~= false, Resizable = options.Resizable ~= false,
        MinWidth = options.MinWidth or 420, MinHeight = options.MinHeight or 320,
        MaxWidth = options.MaxWidth or 1200, MaxHeight = options.MaxHeight or 1000,
        Font = options.Font or assets.Font, BoldFont = options.BoldFont or assets.BoldFont,
        Images = assets.Images or {}, ToggleKey = options.ToggleKey or Enum.KeyCode.Insert, Visible = true,
        Width = options.Width or 480, Height = options.Height or 540 }, Window)
    assert(w.MinWidth >= 420 and w.MinHeight >= 320 and w.MaxWidth >= w.MinWidth and w.MaxHeight >= w.MinHeight, "Invalid window size limits")
    local parent = options.Parent
    if not parent and type(gethui) == "function" then
        local ok, value = pcall(gethui); if ok then parent = value end
    end
    parent = parent or Players.LocalPlayer:WaitForChild("PlayerGui")
    w.Gui = create("ScreenGui", parent, { Name = "ClarityUI", ResetOnSpawn = false, IgnoreGuiInset = true,
        DisplayOrder = options.DisplayOrder or 100, ZIndexBehavior = Enum.ZIndexBehavior.Global })
    w.Root = frame(w.Gui, 0, 0, w.Width, w.Height, C.Background, 1)
    w.Root.Position = options.Position or UDim2.new(0.5, -w.Width / 2, 0.5, -w.Height / 2)
    gradient(w.Root, Color3.fromRGB(26, 24, 26), Color3.fromRGB(20, 19, 21))
    local screen = viewport(w)
    local initial = w.Root.Position
    w:_place(screen.X * initial.X.Scale + initial.X.Offset, screen.Y * initial.Y.Scale + initial.Y.Offset)
    label(w, w.Root, options.Title or "clarity", 7, 4, 100, true)
    local header = button(w.Root, 0, 0, w.Width, 23, 3)
    header.Name = "DragHandle"; header.Size = UDim2.new(1, 0, 0, 23)
    local start, origin
    beginDrag(w, header, function(pos)
        local p = origin + pos - start
        w:_place(p.X, p.Y)
    end, false, function(input)
        w:ClosePopup(); w:_cancelCapture()
        start, origin = point(input), w._position
    end)
    w.TabBar = frame(w.Root, 110, 4, w.Width - 119, 18, C.Background, 4)
    w.TabBar.BackgroundTransparency = 1
    w.TabBar.Size = UDim2.new(1, -119, 0, 18)
    create("UIListLayout", w.TabBar, { FillDirection = Enum.FillDirection.Horizontal,
        HorizontalAlignment = Enum.HorizontalAlignment.Right, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8) })
    if w.Resizable then
        local grip = button(w.Root, 0, 0, 16, 16, 20)
        grip.Name = "ResizeHandle"; grip.Position = UDim2.new(1, -17, 1, -17)
        -- Invisible corner hit area keeps resizing available.
        local resizeStart, startSize
        beginDrag(w, grip, function(pos)
            local delta = pos - resizeStart
            w._drag.Resize = true
            w:SetSize(startSize.X + delta.X, startSize.Y + delta.Y)
        end, false, function(input)
            w:ClosePopup(); w:_cancelCapture()
            resizeStart = point(input); startSize = Vector2.new(w.Width, w.Height)
        end)
    end

    connect(w, UIS.InputChanged, function(input)
        local drag = w._drag
        if drag and ((drag.Touch and input == drag.Input) or (not drag.Touch and input.UserInputType == Enum.UserInputType.MouseMovement)) then
            drag.Apply(point(input))
        end
    end)
    connect(w, UIS.InputEnded, function(input)
        local drag = w._drag
        if drag and (input == drag.Input or (not drag.Touch and input.UserInputType == Enum.UserInputType.MouseButton1)) then w._drag = nil end
        local key = inputName(input)
        for _, bind in ipairs(w._binds) do
            if key == bind.Value.Key and bind.Value.Mode == "on hotkey" then bind:_active(false) end
        end
    end)
    connect(w, UIS.InputBegan, function(input, processed)
        if w._capture then
            local bind, key = w._capture, inputName(input)
            if key then
                w._capture = nil
                if key == "Escape" then bind:_draw()
                else bind:Set({ Key = (key == "Backspace" or key == "Delete") and "None" or key, Mode = bind.Value.Mode }) end
            end
            return
        end
        if input.KeyCode == Enum.KeyCode.Escape and w._popup then w:ClosePopup(); return end
        if processed or UIS:GetFocusedTextBox() then return end
        if input.KeyCode == w.ToggleKey then w:SetVisible(not w.Visible); return end
        local key = inputName(input)
        for _, bind in ipairs(w._binds) do
            if key == bind.Value.Key then
                if bind.Value.Mode == "toggle" then bind:_active(not bind.Active)
                elseif bind.Value.Mode == "on hotkey" then bind:_active(true) end
            end
        end
    end)
    connect(w, UIS.WindowFocusReleased, function()
        w._drag = nil; w:_cancelCapture()
        for _, bind in ipairs(w._binds) do if bind.Value.Mode == "on hotkey" then bind:_active(false) end end
    end)
    connect(w, w.Gui:GetPropertyChangedSignal("AbsoluteSize"), function()
        w._drag = nil; w:SetSize(w.Width, w.Height)
    end)
    connect(w, w.Gui.Destroying, function() w:Destroy() end)
    w:SetSize(w.Width, w.Height)
    return w
end

function Window:_cancelCapture()
    local bind = self._capture; self._capture = nil
    if bind then bind:_draw() end
end
function Window:_place(x, y)
    local screen = viewport(self)
    self._position = Vector2.new(math.floor(math.clamp(x, 3, math.max(3, screen.X - self.Width - 3)) + 0.5),
        math.floor(math.clamp(y, 3, math.max(3, screen.Y - self.Height - 3)) + 0.5))
    self.Root.Position = UDim2.fromOffset(self._position.X, self._position.Y)
end
function Window:SetSize(width, height)
    assert(finite(width) and finite(height), "Window size must be finite")
    self:ClosePopup()
    local screen = viewport(self)
    local minW, minH = math.min(self.MinWidth, math.max(1, screen.X - 6)), math.min(self.MinHeight, math.max(1, screen.Y - 6))
    local maxW, maxH = math.min(self.MaxWidth, math.max(1, screen.X - 6)), math.min(self.MaxHeight, math.max(1, screen.Y - 6))
    local pos = self._position
    -- During resize the top-left stays fixed. Programmatic changes may reposition to fit.
    if self._drag and self._drag.Resize then
        maxW = math.max(minW, math.min(maxW, screen.X - pos.X - 3))
        maxH = math.max(minH, math.min(maxH, screen.Y - pos.Y - 3))
    end
    self.Width = math.floor(math.clamp(width, minW, maxW) + 0.5)
    self.Height = math.floor(math.clamp(height, minH, maxH) + 0.5)
    self.Root.Size = UDim2.fromOffset(self.Width, self.Height)
    self:_place(pos.X, pos.Y)
    for _, fn in ipairs(self._layouts) do fn() end
    return self
end
function Window:ClosePopup()
    disconnect(self._popupConnections)
    self._colorRefresh = nil
    if self._popup then self._popup:Destroy(); self._popup = nil end
    if self._drag and self._drag.Popup then self._drag = nil end
end

function Window:_open(anchor, width, height)
    self:ClosePopup()
    local screen = viewport(self)
    width, height = math.min(width, screen.X), math.min(height, screen.Y)
    local pos = anchor.AbsolutePosition
    local y = pos.Y + anchor.AbsoluteSize.Y + 2
    if y + height > screen.Y then y = pos.Y - height - 2 end
    local backdrop = button(self.Gui, 0, 0, screen.X, screen.Y, 50)
    self._popup = backdrop
    local panel = frame(backdrop, math.clamp(pos.X, 0, math.max(0, screen.X - width)),
        math.clamp(y, 0, math.max(0, screen.Y - height)), width, height, C.Background, 51)
    panel.Active = true
    outline(panel)
    connect(self, backdrop.MouseButton1Click, function() self:ClosePopup() end, true)
    return panel
end
function Window:SetVisible(visible)
    self.Visible = visible == true; self.Root.Visible = self.Visible
    self:ClosePopup(); self._drag = nil
    self:_cancelCapture()
end
function Window:Destroy()
    if self._destroyed then return end
    self._destroyed = true
    self:ClosePopup(); self._capture = nil; self._drag = nil
    for _, bind in ipairs(self._binds) do bind:_active(false) end
    disconnect(self._connections)
    if self.Gui then self.Gui:Destroy() end
end
function Window:Tab(name)
    local tab = setmetatable({ Window = self, Name = name, _next = { 0, 0 } }, Tab)
    tab.Button = button(self.TabBar, 0, 0, math.max(20, math.ceil(#name * self.TextSize * 0.52)), 16, 6)
    tab.Button.LayoutOrder = #self._tabs + 1
    tab.Label = label(self, tab.Button, name, 0, -1, tab.Button.Size.X.Offset, false, 7)
    tab.Line = frame(tab.Button, 0, 17, tab.Button.Size.X.Offset, 1, self.Accent, 7)
    connect(self, tab.Label:GetPropertyChangedSignal("TextBounds"), function()
        local width = math.max(20, math.ceil(tab.Label.TextBounds.X))
        tab.Button.Size = UDim2.fromOffset(width, 18)
        tab.Label.Size = UDim2.fromOffset(width, 16)
        tab.Line.Size = UDim2.fromOffset(width, 1)
    end)
    tab.Page = frame(self.Root, 12, 25, self.Width - 24, self.Height - 37, C.Background, 2)
    tab.Page.Size = UDim2.new(1, -24, 1, -37)
    local colWidth = math.floor((self.Width - 30) / 2)
    tab.Columns = {}
    for col = 1, 2 do
        tab.Columns[col] = create("ScrollingFrame", tab.Page, { Position = UDim2.fromOffset((col - 1) * (colWidth + 6), 0),
            Size = UDim2.new(0, colWidth, 1, 0), BackgroundTransparency = 1, BorderSizePixel = 0,
            ScrollBarThickness = 1, ScrollBarImageColor3 = C.Muted, CanvasSize = UDim2.fromOffset(0, 0),
            AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y, ZIndex = 2 })
        tab.Columns[col].Position = UDim2.new((col - 1) * 0.5, (col - 1) * 3, 0, 0)
        tab.Columns[col].Size = UDim2.new(0.5, -3, 1, 0)
        outline(tab.Columns[col], Color3.fromRGB(23, 21, 22))
    end
    table.insert(self._tabs, tab)
    connect(self, tab.Button.MouseButton1Click, function() tab:Select() end)
    if #self._tabs == 1 then tab:Select() else tab.Page.Visible = false; tab.Line.Visible = false; tab.Label.TextColor3 = C.Muted end
    return tab
end
function Tab:Select()
    self.Window:ClosePopup(); self.Window:_cancelCapture()
    for _, tab in ipairs(self.Window._tabs) do
        local active = tab == self
        tab.Page.Visible, tab.Line.Visible = active, active
        tab.Label.TextColor3 = active and C.Text or C.Muted
    end
end
function Tab:Section(options)
    options = options or {}
    local col = options.Side == "right" and 2 or 1
    local y = options.Y or self._next[col]
    local height = options.Height or 230
    self._next[col] = math.max(self._next[col], y + height + 10)
    local section = setmetatable({ Window = self.Window, Tab = self, Name = options.Name or "settings", _y = 17 }, Section)
    section.Frame = frame(self.Columns[col], 10, y, section:Width(), height, C.Background, 3)
    section.Frame.Size = UDim2.new(1, -20, 0, height)
    section.Frame.ClipsDescendants = true
    gradient(section.Frame, Color3.fromRGB(24, 22, 24), Color3.fromRGB(20, 19, 21))
    local title = label(self.Window, section.Frame, section.Name, 0, 0, section:Width(), true)
    title.Size = UDim2.new(1, 0, 0, 16)
    return section
end
function Section:Width() return math.floor((self.Window.Width - 30) / 2) - 20 end
function Section:_row(height)
    local row = frame(self.Frame, 0, self._y, self:Width(), height, C.Background, 3)
    row.Size = UDim2.new(1, 0, 0, height)
    self.Window._rowInfo[row] = { Reserved = 0 }
    self._y = self._y + height
    if self._y > self.Frame.Size.Y.Offset then self.Frame.Size = UDim2.new(1, -20, 0, self._y) end
    return row
end
function Section:Space(px) self._y = self._y + (px or 8) end
function Section:Label(text)
    local obj = label(self.Window, self:_row(17), text, 0, 0, self:Width())
    obj.Size = UDim2.new(1, 0, 0, 16)
    return obj
end
function Section:Divider(text)
    local row = self:_row(20)
    local line = frame(row, 0, 8, 0, 1, C.Border, 4); line.Size = UDim2.new(1, 0, 0, 1)
    local width = #text * self.Window.TextSize * 0.55 + 5
    frame(row, 0, 0, width, 17, C.Background, 4)
    label(self.Window, row, text, 0, 0, width, true, 5)
end

function Section:_control(options, kind, normalize, draw)
    local w = self.Window
    local id = options.Flag or (self.Tab.Name .. "/" .. self.Name .. "/" .. (options.Name or kind))
    assert(not w._controls[id], "Duplicate control flag: " .. id)
    local control = { Flag = id, Kind = kind, Window = w, Callback = options.Callback }
    function control:Normalize(value) return normalize(value) end
    function control:Get() return copy(self.Value) end
    function control:Set(value, silent)
        local normalized, err = normalize(value)
        assert(normalized ~= nil, err or ("Invalid " .. kind .. " value"))
        self.Value = copy(normalized); w.Flags[id] = copy(normalized); draw(normalized)
        if not silent then emit(self.Callback, copy(normalized)) end
        return self
    end
    w._controls[id] = control
    return control
end

function Section:Toggle(options)
    options = options or {}
    local row, w = self:_row(17), self.Window
    local shadow = frame(row, 1, 7, 6, 6, Color3.fromRGB(5, 5, 5), 4)
    shadow.BackgroundTransparency = 0.2
    local box = frame(row, 0, 6, 6, 6, C.Field, 5)
    create("UIStroke", box, { Color = Color3.fromRGB(17, 16, 18), Thickness = 1 })
    local title = label(w, row, options.Name or "toggle", 12, 0, self:Width() - 12)
    title.Size = UDim2.new(1, -12, 0, 16); title.TextTruncate = Enum.TextTruncate.AtEnd
    local hit = button(row, 0, 0, self:Width(), 17, 5)
    hit.Size = UDim2.new(1, 0, 0, 17)
    w._rowInfo[row].Hit, w._rowInfo[row].Label = hit, title
    local control = self:_control(options, "toggle", function(v)
        if type(v) == "boolean" then return v end
        return nil, "Toggle expects boolean"
    end, function(v) box.BackgroundColor3 = v and (options.Color or w.Accent) or C.Field end)
    control.Row, control.Hit = row, hit
    control:Set(options.Default == true, true)
    connect(w, hit.MouseButton1Click, function() control:Set(not control.Value) end)
    function control:Keybind(o) return self.Section:_keybind(o or {}, self.Row, self.Hit) end
    function control:Colorpicker(o) return self.Section:_colorpicker(o or {}, self.Row, self.Hit) end
    control.Colorbox = control.Colorpicker
    control.Bind = control.Keybind
    control.Section = self
    return control
end

function Section:Slider(options)
    options = options or {}
    local lo, hi, step = options.Min or 0, options.Max or 100, options.Step or 1
    assert(finite(lo) and finite(hi) and finite(step) and hi > lo and step > 0, "Invalid slider range")
    local row, w = self:_row(23), self.Window
    local title = label(w, row, options.Name or "slider", 0, 0, 100)
    title.TextTruncate = Enum.TextTruncate.AtEnd
    local valueLabel = label(w, row, "", 0, 0, 100)
    valueLabel.TextXAlignment = Enum.TextXAlignment.Right
    local track = frame(row, 0, 18, 100, 3, Color3.fromRGB(12, 11, 13), 4)
    gradient(track, Color3.fromRGB(29, 27, 30), Color3.fromRGB(9, 9, 10))
    local fill = frame(track, 0, 0, 0, 3, w.Accent, 5)
    gradient(fill, Color3.fromRGB(0, 175, 139), Color3.fromRGB(0, 221, 169), 0)
    local hit = button(row, 0, 0, 100, 23, 6)
    local control = self:_control(options, "slider", function(v)
        if not finite(v) then return nil, "Slider expects finite number" end
        return math.clamp(lo + math.floor((math.clamp(v, lo, hi) - lo) / step + 0.5) * step, lo, hi)
    end, function(v)
        fill.Size = UDim2.new((v - lo) / (hi - lo), 0, 1, 0)
        valueLabel.Text = options.Format and options.Format(v) or (string.format("%.4g", v) .. (options.Suffix or ""))
    end)
    control:Set(options.Default or lo, true)
    layout(w, function()
        local width = math.min(options.Width or self:Width() - 69, self:Width() - 4)
        local valueWidth = math.max(35, #valueLabel.Text * w.TextSize * 0.55)
        title.Size = UDim2.fromOffset(math.max(0, width - valueWidth - 4), 16)
        valueLabel.Size = UDim2.fromOffset(width, 16)
        track.Size = UDim2.fromOffset(width, 3); hit.Size = UDim2.fromOffset(width, 23)
    end)
    connect(w, valueLabel:GetPropertyChangedSignal("Text"), function()
        local width = hit.Size.X.Offset
        title.Size = UDim2.fromOffset(math.max(0, width - math.max(35, #valueLabel.Text * w.TextSize * 0.55) - 4), 16)
    end)
    beginDrag(w, hit, function(pos) local x = fraction(hit, pos); control:Set(lo + x * (hi - lo)) end)
    return control
end

function Section:Dropdown(options)
    options = options or {}
    local row, w = self:_row(39), self.Window
    local items, width = table.clone(options.Items or {}), options.Width or self:Width() - 69
    assert(#items > 0, "Dropdown requires items")
    for _, item in ipairs(items) do assert(type(item) == "string", "Dropdown items must be strings") end
    local caption = label(w, row, options.Name or "select", 0, 0, width)
    caption.TextTruncate = Enum.TextTruncate.AtEnd
    local field = frame(row, 0, 18, width, 18, C.Field, 4)
    -- Flat field, matching the reference
    gradient(field, Color3.fromRGB(35, 33, 35), Color3.fromRGB(27, 25, 27))
    local text = label(w, field, "", 4, 0, width - 8, false, 5)
    local hit = button(field, 0, 0, width, 18, 6)
    hit.Size = UDim2.fromScale(1, 1)
    text.Size = UDim2.new(1, -8, 1, 0)
    layout(w, function()
        width = math.min(options.Width or self:Width() - 69, self:Width() - 4)
        field.Size = UDim2.fromOffset(width, 18)
        caption.Size = UDim2.fromOffset(width, 16)
    end)
    local control = self:_control(options, "dropdown", function(v)
        if options.Multi then
            if type(v) ~= "table" then return nil, "Multi dropdown expects array" end
            local selected, out = {}, {}
            for k, item in pairs(v) do
                if type(k) ~= "number" or k < 1 or k % 1 ~= 0 or not table.find(items, item) then return nil, "Unknown dropdown item" end
                selected[item] = true
            end
            for _, item in ipairs(items) do if selected[item] then table.insert(out, item) end end
            return out
        end
        if table.find(items, v) then return v end
        return nil, "Unknown dropdown item"
    end, function(v) text.Text = options.Multi and (#v > 0 and table.concat(v, ", ") or "...") or v end)
    text.TextTruncate = Enum.TextTruncate.AtEnd
    control:Set(options.Default or (options.Multi and {} or items[1]), true)
    connect(w, hit.MouseButton1Click, function()
        local panel = w:_open(field, width, math.min(#items * 18 + 4, 184))
        local scroll = create("ScrollingFrame", panel, { Position = UDim2.fromOffset(2, 2), Size = UDim2.new(1, -4, 1, -4),
            BackgroundTransparency = 1, ScrollBarThickness = 1, CanvasSize = UDim2.fromOffset(0, #items * 18), ZIndex = 52 })
        for i, item in ipairs(items) do
            local b = button(scroll, 0, (i - 1) * 18, width - 4, 18, 53)
            local t = label(w, b, item, 2, 0, width - 8, false, 54)
            local function redraw()
                local selected = options.Multi and table.find(control.Value, item) ~= nil or control.Value == item
                b.BackgroundTransparency = selected and 0 or 1; b.BackgroundColor3 = C.Field
                t.TextColor3 = selected and w.Accent or C.Text
            end
            redraw()
            connect(w, b.MouseButton1Click, function()
                if options.Multi then
                    local value = control:Get(); local index = table.find(value, item)
                    if index then table.remove(value, index) else table.insert(value, item) end
                    control:Set(value); redraw()
                else control:Set(item); w:ClosePopup() end
            end, true)
        end
    end)
    return control
end

local modes = { "on hotkey", "toggle", "always on" }
function Section:_keybind(options, row)
    local w = self.Window
    local holder = attachment(w, row, 62)
    local text = label(w, holder, "[none]", 0, 0, 58, false, 6)
    text.TextXAlignment = Enum.TextXAlignment.Right
    local hit = button(holder, 0, 0, 62, 17, 7)
    hit.Name = "BindHit"
    local control
    control = self:_control(options, "keybind", function(v)
        if type(v) ~= "table" or not validKey(v.Key) or not table.find(modes, v.Mode) then return nil, "Invalid keybind" end
        return { Key = v.Key, Mode = v.Mode }
    end, function(v)
        if control then
            local same = control._lastKey == v.Key and control._lastMode == v.Mode
            control._lastKey, control._lastMode = v.Key, v.Mode
            if not same then control:_active(v.Mode == "always on") end
            control:_draw()
        end
    end)
    function control:_draw()
        local capturing = w._capture == self
        text.Text = capturing and "[...]" or "[" .. self.Value.Key:gsub("MouseButton", "m"):lower() .. "]"
        text.TextColor3 = capturing and w.Accent or (self.Active and C.Text or C.Muted)
    end
    function control:_active(active)
        if self.Active == active then return end
        self.Active = active
        if self.Value then self:_draw() end
        emit(options.OnActive, active)
    end
    control:Set({ Key = options.Key or "None", Mode = options.Mode or "on hotkey" }, true)
    table.insert(w._binds, control)
    connect(w, hit.MouseButton1Click, function()
        w:ClosePopup(); w:_cancelCapture()
        w._capture = control; control:_draw()
    end)
    connect(w, hit.MouseButton2Click, function()
        w:_cancelCapture()
        local panel = w:_open(hit, 96, 58)
        for i, mode in ipairs(modes) do
            local b = button(panel, 2, (i - 1) * 18 + 2, 92, 18, 53)
            local t = label(w, b, mode, 4, 1, 84, false, 54)
            b.BackgroundColor3 = C.Field
            b.BackgroundTransparency = mode == control.Value.Mode and 0 or 1
            t.TextColor3 = mode == control.Value.Mode and w.Accent or C.Text
            connect(w, b.MouseEnter, function() b.BackgroundTransparency = 0 end, true)
            connect(w, b.MouseLeave, function() b.BackgroundTransparency = mode == control.Value.Mode and 0 or 1 end, true)
            connect(w, b.MouseButton1Click, function()
                control:Set({ Key = control.Value.Key, Mode = mode }); w:ClosePopup()
            end, true)
        end
    end)
    return control
end
function Section:Keybind(options)
    options = options or {}
    local row = self:_row(17)
    local title = label(self.Window, row, options.Name or "keybind", 0, 0, self:Width())
    title.TextTruncate = Enum.TextTruncate.AtEnd
    self.Window._rowInfo[row].Label = title
    return self:_keybind(options, row)
end
Section.Bind = Section.Keybind

function Section:_colorpicker(options, row, toggleHit)
    local w = self.Window
    local holder = attachment(w, row, 26)
    local bg = checker(holder, 3, 4, 18, 9, 6)
    outline(bg, Color3.fromRGB(8, 8, 8))
    local swatch = frame(bg, 0, 0, 18, 9, w.Accent, 7)
    local hit = button(holder, 0, 0, 26, 17, 8)
    hit.Name = "ColorHit"

    local control = self:_control(options, "color", function(v)
        if typeof(v) == "Color3" then return { Color = v, Alpha = 1 } end
        if type(v) ~= "table" or typeof(v.Color) ~= "Color3" or not finite(v.Alpha) then return nil, "Color expects Color3 or {Color, Alpha}" end
        return { Color = v.Color, Alpha = math.clamp(v.Alpha, 0, 1) }
    end, function(v)
        swatch.BackgroundColor3 = v.Color; swatch.BackgroundTransparency = 1 - v.Alpha
        if w._colorRefresh then w._colorRefresh(row, v) end
    end)
    control:Set({ Color = options.Default or w.Accent, Alpha = options.Alpha or 1 }, true)
    connect(w, hit.MouseButton1Click, function()
        local panel = w:_open(swatch, 222, 222)
        local h, s, v = control.Value.Color:ToHSV()
        local alpha = control.Value.Alpha
        local sv = frame(panel, 5, 5, 200, 200, Color3.fromHSV(h, 1, 1), 52)
        local white = frame(sv, 0, 0, 200, 200, Color3.new(1, 1, 1), 53)
        create("UIGradient", white, { Transparency = NumberSequence.new(0, 1) })
        local black = frame(sv, 0, 0, 200, 200, Color3.new(0, 0, 0), 54)
        create("UIGradient", black, { Transparency = NumberSequence.new(1, 0), Rotation = 90 })
        local hue = frame(panel, 209, 5, 7, 200, Color3.new(1, 1, 1), 52)
        local keys = {}
        for i = 0, 6 do table.insert(keys, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6, 1, 1))) end
        create("UIGradient", hue, { Color = ColorSequence.new(keys), Rotation = 90 })
        if w.Images.hue then
            create("ImageLabel", hue, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
                Image = w.Images.hue, ZIndex = 53 })
        end
        -- Native gradients are the reliable fallback when local image assets cannot load.
        local alphaBackground = checker(panel, 5, 209, 200, 8, 52)
        local alphaBar = frame(alphaBackground, 0, 0, 200, 8, control.Value.Color, 53)
        create("UIGradient", alphaBar, { Transparency = NumberSequence.new(1, 0) })
        outline(sv, Color3.fromRGB(6, 6, 6)); outline(hue, Color3.fromRGB(6, 6, 6)); outline(alphaBackground, Color3.fromRGB(6, 6, 6))
        local marker = frame(sv, 0, 0, 3, 3, Color3.new(1, 1, 1), 58)
        marker.AnchorPoint = Vector2.new(0.5, 0.5)
        create("UIStroke", marker, { Color = Color3.new(0, 0, 0), Thickness = 1 })
        local hm = frame(hue, -1, 0, 9, 2, Color3.new(1, 1, 1), 58)
        local am = frame(alphaBar, 0, -1, 1, 10, Color3.new(0, 0, 0), 58)
        local updating = false
        local function draw()
            local color = Color3.fromHSV(h, s, v)
            sv.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
            marker.Position = UDim2.fromOffset(math.clamp(s * 200, 1, 199), math.clamp((1 - v) * 200, 1, 199))
            hm.Position = UDim2.fromOffset(-1, math.clamp(h * 200, 0, 198))
            am.Position = UDim2.fromOffset(math.clamp(alpha * 200, 0, 199), -1)
            alphaBar.BackgroundColor3 = color
            updating = true
            control:Set({ Color = color, Alpha = alpha })
            updating = false
        end
        w._colorRefresh = function(owner, value)
            if owner ~= row or updating then return end
            local nh, ns, nv = value.Color:ToHSV()
            -- Preserve the chosen hue through white/black, where HSV has no unique hue.
            if ns > 0 and nv > 0 then h = nh end
            if nv > 0 then s = ns end
            v, alpha = nv, value.Alpha
            sv.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
            alphaBar.BackgroundColor3 = value.Color
            marker.Position = UDim2.fromOffset(math.clamp(s * 200, 1, 199), math.clamp((1 - v) * 200, 1, 199))
            hm.Position = UDim2.fromOffset(-1, math.clamp(h * 200, 0, 198))
            am.Position = UDim2.fromOffset(math.clamp(alpha * 200, 0, 199), -1)
        end
        beginDrag(w, button(sv, 0, 0, 200, 200, 59), function(pos)
            local x, y = fraction(sv, pos); s, v = x, 1 - y; draw()
        end, true)
        beginDrag(w, button(hue, -2, 0, 11, 200, 59), function(pos)
            local _, y = fraction(hue, pos); h = y; draw()
        end, true)
        beginDrag(w, button(alphaBar, 0, -2, 200, 12, 59), function(pos)
            alpha = fraction(alphaBar, pos); draw()
        end, true)
        -- Initialize cursors without firing a callback just for opening the picker.
        marker.Position = UDim2.fromOffset(math.clamp(s * 200, 1, 199), math.clamp((1 - v) * 200, 1, 199))
        hm.Position = UDim2.fromOffset(-1, math.clamp(h * 200, 0, 198))
        am.Position = UDim2.fromOffset(math.clamp(alpha * 200, 0, 199), -1)
    end)
    return control
end
function Section:Colorpicker(options)
    options = options or {}
    local row = self:_row(17)
    local title = label(self.Window, row, options.Name or "color", 0, 0, self:Width())
    title.TextTruncate = Enum.TextTruncate.AtEnd
    self.Window._rowInfo[row].Label = title
    return self:_colorpicker(options, row)
end
Section.Colorbox = Section.Colorpicker
function Section:Textbox(options)
    options = options or {}
    local row, w = self:_row(39), self.Window
    label(w, row, options.Name or "text", 0, 0, self:Width())
    local field = frame(row, 0, 18, self:Width() - 4, 18, C.Field, 4); -- Flat field, matching the reference
    local input = create("TextBox", field, { Position = UDim2.fromOffset(4, 0), Size = UDim2.new(1, -8, 1, 0),
        BackgroundTransparency = 1, TextColor3 = C.Text, TextSize = w.TextSize, Text = "",
        Font = Enum.Font.Arial, TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false, ZIndex = 5 })
    if w.Font then input.FontFace = w.Font end
    textShadow(w, input)
    layout(w, function() field.Size = UDim2.fromOffset(math.min(options.Width or self:Width() - 69, self:Width() - 4), 18) end)
    local control = self:_control(options, "text", function(v)
        if type(v) == "string" and #v <= (options.MaxLength or 256) then return v end
        return nil, "Invalid text length/type"
    end, function(v) input.Text = v end)
    control:Set(options.Default or "", true)
    connect(w, input.FocusLost, function()
        local v = control:Normalize(input.Text)
        if v then control:Set(v) else input.Text = control.Value end
    end)
    return control
end

function Section:Button(options)
    options = options or {}
    local row, w = self:_row(21), self.Window
    local b = button(row, 0, 1, options.Width or self:Width() - 69, 18, 5)
    outline(b)
    layout(w, function() b.Size = UDim2.fromOffset(math.min(options.Width or self:Width() - 69, self:Width() - 4), 18) end)
    b.BackgroundTransparency = 0; b.BackgroundColor3 = C.Field
    gradient(b, Color3.new(1, 1, 1), Color3.fromRGB(180, 180, 180))
    local text = label(w, b, options.Name or "button", 4, 1, b.Size.X.Offset - 8, false, 6)
    text.Size = UDim2.new(1, -8, 0, 16)
    text.TextXAlignment = Enum.TextXAlignment.Center
    connect(w, b.MouseButton1Click, function() emit(options.Callback) end)
    return b
end

function Window:ExportConfig()
    local values = {}
    for id, control in pairs(self._controls) do
        local value = control:Get()
        if control.Kind == "color" then value = { R = value.Color.R, G = value.Color.G, B = value.Color.B, Alpha = value.Alpha } end
        values[id] = { Kind = control.Kind, Value = value }
    end
    return Http:JSONEncode({ Version = 1, Values = values })
end
function Window:ImportConfig(json, silent)
    local ok, decoded = pcall(Http.JSONDecode, Http, json)
    if not ok or type(decoded) ~= "table" or decoded.Version ~= 1 or type(decoded.Values) ~= "table" then return false, "Invalid config format" end
    local pending = {}
    for id, entry in pairs(decoded.Values) do
        local control = self._controls[id]
        if control then
            if type(entry) ~= "table" or entry.Kind ~= control.Kind then return false, "Type mismatch: " .. id end
            local value = entry.Value
            if control.Kind == "color" then
                if type(value) ~= "table" or not finite(value.R) or not finite(value.G) or not finite(value.B) or not finite(value.Alpha) then return false, "Invalid color: " .. id end
                if value.R < 0 or value.R > 1 or value.G < 0 or value.G > 1 or value.B < 0 or value.B > 1 or value.Alpha < 0 or value.Alpha > 1 then return false, "Color outside range: " .. id end
                value = { Color = Color3.new(value.R, value.G, value.B), Alpha = value.Alpha }
            end
            local normalized, err = control:Normalize(value)
            if normalized == nil then return false, id .. ": " .. tostring(err) end
            table.insert(pending, { Control = control, Value = normalized })
        end
    end
    self:ClosePopup()
    for _, item in ipairs(pending) do item.Control:Set(item.Value, true) end
    if not silent then for _, item in ipairs(pending) do emit(item.Control.Callback, item.Control:Get()) end end
    return true
end
local function configPath(name)
    assert(type(name) == "string" and #name > 0 and #name <= 64 and name:match("^[%w_-]+$"), "Config name: letters, digits, _ or - only")
    return "clarity-ui/configs/" .. name .. ".json"
end
function Window:SaveConfig(name)
    local path = configPath(name)
    assert(type(writefile) == "function" and type(makefolder) == "function", "Executor filesystem unavailable")
    pcall(makefolder, "clarity-ui"); pcall(makefolder, "clarity-ui/configs")
    writefile(path, self:ExportConfig())
    return path
end
function Window:LoadConfig(name)
    assert(type(readfile) == "function", "Executor readfile unavailable")
    local ok, contents = pcall(readfile, configPath(name))
    if not ok then return false, tostring(contents) end
    return self:ImportConfig(contents)
end
return Library

end)()
-- Put the clarity-ui folder in your executor's workspace, then run this file.
local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/tanchdenis/clarit/main/Library.lua"))()
local assets = Library.LoadAssets()
for _, message in ipairs(assets.Errors) do warn("[Clarity assets] " .. message) end

local env = type(getgenv) == "function" and getgenv() or _G
if env.ClarityDemo then env.ClarityDemo:Destroy() end
local window = Library:CreateWindow({ Title = "clarity", Assets = assets, TextSize = 12,
    TextShadow = true, Resizable = true,
    Width = 480, Height = 540, ToggleKey = Enum.KeyCode.Insert })
env.ClarityDemo = window

-- These controls demonstrate UI state only; they do not modify gameplay.
local aimbot = window:Tab("aimbot")
local visuals = window:Tab("visuals")
local misc = window:Tab("misc")
local skins = window:Tab("skins")
local demos = window:Tab("demos")
local players = window:Tab("players")

local general = aimbot:Section({ Name = "general", Side = "left", Height = 240 })
general:Toggle({ Name = "enable aimbot", Flag = "aim_enabled" })
general:Toggle({ Name = "silent aim", Flag = "silent_aim" })
general:Toggle({ Name = "backtrack", Flag = "backtrack" })
general:Toggle({ Name = "zeus bug", Flag = "zeus" }):Keybind({ Flag = "zeus_key" })
general:Toggle({ Name = "auto pistol", Flag = "auto_pistol" })

local trigger = aimbot:Section({ Name = "triggerbot", Side = "left", Y = 250, Height = 242 })
trigger:Toggle({ Name = "enable triggerbot", Flag = "trigger_enabled" }):Keybind({ Flag = "trigger_key" })
trigger:Dropdown({ Name = "hitboxes", Flag = "trigger_hitboxes", Multi = true, Items = { "head", "chest", "stomach", "arms", "legs" } })
trigger:Slider({ Name = "min damage", Flag = "trigger_damage", Min = 1, Max = 100, Default = 1, Suffix = "hp" })
trigger:Divider("filters")
trigger:Toggle({ Name = "filter flashes", Flag = "filter_flashes" })
trigger:Toggle({ Name = "filter smokes", Flag = "filter_smokes" })
trigger:Toggle({ Name = "filter teammates", Flag = "filter_teammates" })

local settings = aimbot:Section({ Name = "settings", Side = "right", Height = 492 })
settings:Dropdown({ Name = "weapon", Flag = "weapon", Items = { "pistol", "rifle", "sniper", "smg", "shotgun" } })
settings:Toggle({ Name = "enable for pistol", Flag = "pistol_enabled" })
settings:Toggle({ Name = "nonsticky", Flag = "nonsticky" })
settings:Toggle({ Name = "disable target switching", Flag = "no_switch" })
settings:Slider({ Name = "smoothing amount", Flag = "smooth", Min = 0, Max = 100 })
settings:Slider({ Name = "field of view", Flag = "fov", Min = 0, Max = 180, Suffix = " degrees" })
settings:Slider({ Name = "autowall min damage", Flag = "autowall_damage", Min = 1, Max = 100, Suffix = " hp" })
settings:Toggle({ Name = "autowall if lethal", Flag = "lethal" })
settings:Slider({ Name = "rcs x", Flag = "rcs_x", Min = 0, Max = 100, Suffix = "%" })
settings:Slider({ Name = "rcs y", Flag = "rcs_y", Min = 0, Max = 100, Suffix = "%" })
settings:Dropdown({ Name = "hitboxes", Flag = "aim_hitboxes", Multi = true, Items = { "head", "chest", "stomach", "arms", "legs" } })

local esp = visuals:Section({ Name = "players", Side = "left", Height = 492 })
esp:Toggle({ Name = "box esp", Flag = "box_esp", Default = true, Color = Color3.fromRGB(105, 124, 209) }):Colorpicker({ Flag = "box_color", Default = Color3.fromRGB(105, 124, 209) })
esp:Dropdown({ Name = "box type", Flag = "box_type", Items = { "default", "corners" } })
esp:Toggle({ Name = "health text", Flag = "health_text" })
esp:Toggle({ Name = "name", Flag = "name_esp" })
esp:Toggle({ Name = "weapon", Flag = "weapon_esp" })
esp:Colorbox({ Name = "accent", Flag = "selected_color", Default = Color3.fromRGB(0, 211, 159) })
local world = visuals:Section({ Name = "world", Side = "right", Height = 492 })
world:Toggle({ Name = "enabled", Flag = "world_enabled" })
world:Colorpicker({ Name = "tint", Flag = "world_tint", Default = Color3.fromRGB(0, 211, 159) })
world:Slider({ Name = "brightness", Flag = "brightness", Min = 0, Max = 100, Default = 50, Suffix = "%" })

local other = misc:Section({ Name = "general", Height = 492 })
other:Toggle({ Name = "watermark", Flag = "watermark", Default = true })
other:Keybind({ Name = "example bind", Flag = "demo_bind", Key = "MouseButton3", Mode = "toggle",
    OnActive = function(active) print("[Clarity] example bind:", active) end })
local config = misc:Section({ Name = "config", Side = "right", Height = 492 })
local configName = config:Textbox({ Name = "config name", Flag = "config_name", Default = "default", MaxLength = 64 })
local status = config:Label("ready")
local function report(fn)
    local ok, result, err = pcall(fn)
    status.Text = ok and result ~= false and "done" or "error (see console)"
    if not ok or result == false then warn("[Clarity config] " .. tostring(err or result)) end
end
config:Button({ Name = "save", Callback = function() report(function() return window:SaveConfig(configName:Get()) end) end })
config:Button({ Name = "load", Callback = function() report(function() return window:LoadConfig(configName:Get()) end) end })
config:Space(8)
config:Button({ Name = "unload", Callback = function() window:Destroy(); env.ClarityDemo = nil end })

local cosmetic = skins:Section({ Name = "appearance", Height = 492 })
cosmetic:Dropdown({ Name = "preset", Flag = "skin_preset", Items = { "default", "classic", "custom" } })
cosmetic:Colorpicker({ Name = "color", Flag = "skin_color", Default = Color3.fromRGB(0, 211, 159) })
local demo = demos:Section({ Name = "demos", Height = 492 })
demo:Textbox({ Name = "name", Flag = "demo_name", Default = "example" })
demo:Button({ Name = "print current values", Callback = function() print(window:ExportConfig()) end })
local playerSettings = players:Section({ Name = "players", Height = 492 })
playerSettings:Dropdown({ Name = "selection", Flag = "player_selection", Items = { "local player", "all players" } })
playerSettings:Toggle({ Name = "highlight selection", Flag = "highlight_selection" })

return window
