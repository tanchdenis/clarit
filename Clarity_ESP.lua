-- Clarity UI: paste this complete file into your executor.
local Library = (function()
-- Clarity UI | client-side Luau UI library. No game logic is included.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local Http = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Library = { Version = "1.4.3" }
local Window, Tab, Section = {}, {}, {}
Window.__index, Tab.__index, Section.__index = Window, Tab, Section
local C = {
    Background = Color3.fromRGB(19, 19, 19), Border = Color3.fromRGB(34, 34, 34),
    Text = Color3.fromRGB(235, 235, 235), Muted = Color3.fromRGB(100, 100, 100),
    Field = Color3.fromRGB(30, 30, 30), Accent = Color3.fromRGB(0, 211, 159),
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
local bgFrames = setmetatable({}, { __mode = "k" })
local function frame(parent, x, y, w, h, color, z)
    local obj = create("Frame", parent, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
        BackgroundColor3 = color or C.Background, ZIndex = z or 2 })
    if color == nil or color == C.Background then bgFrames[obj] = true end
    return obj
end
local function button(parent, x, y, w, h, z)
    return create("TextButton", parent, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
        Text = "", BackgroundTransparency = 1, AutoButtonColor = false, ZIndex = z or 5 })
end
local function gradient(obj, top, bottom, rotation)
    -- UIGradient multiplies its colors by the GuiObject color. Keep the base white.
    obj.BackgroundColor3 = Color3.new(1, 1, 1)
    bgFrames[obj] = nil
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
    -- two layers: a hard 1px shadow and a softer 2px one (toggled live via Window:SetTextShadow)
    local layers = { { dx = 1, dy = 1, t = 0.05, z = 1 }, { dx = 2, dy = 2, t = 0.6, z = 2 } }
    obj.ZIndex = obj.ZIndex + 1
    for _, layer in ipairs(layers) do
        layer.obj = create("TextLabel", obj.Parent, { Name = "TextShadow", BackgroundTransparency = 1,
            TextColor3 = Color3.new(0, 0, 0), TextStrokeTransparency = 1, Active = false })
    end
    local props = { "Text", "Size", "AnchorPoint", "Rotation", "Visible", "TextSize", "FontFace",
        "TextXAlignment", "TextYAlignment", "TextTruncate", "TextWrapped", "TextScaled", "RichText",
        "LineHeight", "MaxVisibleGraphemes" }
    local function sync()
        if w._destroyed then return false end
        if not obj.Parent then return false end
        local p = obj.Position
        for _, layer in ipairs(layers) do
            local shadow = layer.obj
            for _, key in ipairs(props) do shadow[key] = obj[key] end
            shadow.Visible = obj.Visible and w.TextShadow ~= false
            shadow.Parent = obj.Parent
            shadow.Position = UDim2.new(p.X.Scale, p.X.Offset + layer.dx, p.Y.Scale, p.Y.Offset + layer.dy)
            shadow.ZIndex = math.max(1, obj.ZIndex - layer.z)
            shadow.TextTransparency = math.max(obj.TextTransparency, layer.t)
        end
        return true
    end
    sync()
    table.insert(w._shadowSyncs, sync)
    if #w._shadowSyncs > 300 then
        -- drop syncs of destroyed labels (dropdown popups create many)
        local alive = {}
        for _, fn in ipairs(w._shadowSyncs) do if fn() ~= false then table.insert(alive, fn) end end
        w._shadowSyncs = alive
    end
    connect(w, obj.Changed, sync, popup)
    connect(w, obj.Destroying, function()
        for _, layer in ipairs(layers) do layer.obj:Destroy() end
    end, popup)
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
        local done = prepare and prepare(input)
        w._drag = { Input = input, Touch = input.UserInputType == Enum.UserInputType.Touch, Apply = fn, Popup = popup == true,
            Done = type(done) == "function" and done or nil }
        fn(point(input))
    end, popup)
end
local function finishDrag(w)
    local drag = w._drag
    w._drag = nil
    if drag and drag.Done then drag.Done() end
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
    -- small pixel font for the graph's axis numbers
    local okTick, errTick = pcall(function()
        local tick = asset("smallest_pixel-7.ttf", "https://raw.githubusercontent.com/aap27781-commits/hhhh/main/smallest_pixel-7.ttf")
        local family = { name = "Clarity Pixel", faces = {
            { name = "Regular", weight = 400, style = "normal", assetId = tick },
        } }
        local path = directory .. "/pixel-family.json"
        fs.Write(path, Http:JSONEncode(family))
        result.TickFont = Font.new(fs.Asset(path), Enum.FontWeight.Regular)
    end)
    if not okTick then table.insert(result.Errors, tostring(errTick)) end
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
        _tabs = {}, _layouts = {}, _floats = {}, _accentHooks = {}, _shadowSyncs = {}, _rowInfo = {}, Flags = {},
        TitleColor1 = options.TitleColor1 or Color3.fromRGB(150, 255, 90), TitleColor2 = options.TitleColor2 or Color3.fromRGB(0, 225, 205),
        TitleAnimate = options.TitleAnimate ~= false, Opacity = 0, Accent = options.Accent or C.Accent, TextSize = math.max(12, options.TextSize or 12),
        TextShadow = options.TextShadow ~= false, Resizable = options.Resizable ~= false,
        MinWidth = options.MinWidth or 420, MinHeight = options.MinHeight or 320,
        MaxWidth = options.MaxWidth or 1200, MaxHeight = options.MaxHeight or 1000,
        Font = options.Font or assets.Font, BoldFont = options.BoldFont or assets.BoldFont,
        TickFont = options.TickFont or assets.TickFont,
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
    w.RootGradient = gradient(w.Root, Color3.fromRGB(21, 21, 21), Color3.fromRGB(18, 18, 18))
    local screen = viewport(w)
    local initial = w.Root.Position
    w:_place(screen.X * initial.X.Scale + initial.X.Offset, screen.Y * initial.Y.Scale + initial.Y.Offset)
    local titleLabel = label(w, w.Root, options.Title or "clarity", 7, 4, 100, true)
    local suffix = options.TitleSuffix == nil and ".wtf" or options.TitleSuffix
    if suffix ~= "" then
        -- animated suffix: per-letter gradient that flows and a smooth wave
        local holder = create("Frame", w.Root, { Name = "TitleSuffix", BackgroundTransparency = 1,
            Position = UDim2.fromOffset(7, 4), Size = UDim2.fromOffset(0, 16),
            AutomaticSize = Enum.AutomaticSize.X, ZIndex = 4 })
        create("UIListLayout", holder, { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder })
        local letters = {}
        for i = 1, #suffix do
            local ch = suffix:sub(i, i)
            local cell = create("Frame", holder, { BackgroundTransparency = 1, Size = UDim2.fromOffset(0, 16),
                AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = i, ZIndex = 4 })
            local function make(color, x, y, z)
                local t = create("TextLabel", cell, { Text = ch, BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(0, 16),
                    AutomaticSize = Enum.AutomaticSize.X, TextColor3 = color, TextSize = w.TextSize,
                    Font = Enum.Font.ArialBold, TextYAlignment = Enum.TextYAlignment.Center,
                    TextStrokeTransparency = 1, ZIndex = z })
                if w.BoldFont then t.FontFace = w.BoldFont end
                return t
            end
            letters[i] = { static = ch == ".", main = make(ch == "." and C.Text or w.Accent, 0, 0, 5), shadow = make(Color3.new(0, 0, 0), 1, 1, 4) }
        end
        local function place() holder.Position = UDim2.fromOffset(7 + titleLabel.TextBounds.X, 4) end
        place()
        connect(w, titleLabel:GetPropertyChangedSignal("TextBounds"), place)
        local t0 = os.clock()
        connect(w, RunService.RenderStepped, function()
            if not w.Visible then return end
            local t = os.clock() - t0
            for i, l in ipairs(letters) do
                l.shadow.Visible = w.TextShadow ~= false
                if not l.static then
                    local y, a = 0, (i - 1) / math.max(1, #letters - 1)
                    if w.TitleAnimate then
                        y = math.sin(t * 3 + i * 0.7) * 2
                        a = (math.sin(t * 1.6 - i * 0.8) + 1) / 2
                    end
                    l.main.Position = UDim2.fromOffset(0, y)
                    l.shadow.Position = UDim2.fromOffset(1, y + 1)
                    l.main.TextColor3 = w.TitleColor1:Lerp(w.TitleColor2, a)
                end
            end
        end)
    end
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
        if drag and (input == drag.Input or (not drag.Touch and input.UserInputType == Enum.UserInputType.MouseButton1)) then finishDrag(w) end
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
        finishDrag(w); w:_cancelCapture()
        for _, bind in ipairs(w._binds) do if bind.Value.Mode == "on hotkey" then bind:_active(false) end end
    end)
    connect(w, w.Gui:GetPropertyChangedSignal("AbsoluteSize"), function()
        finishDrag(w); w:SetSize(w.Width, w.Height)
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
function Window:SetAccent(color)
    self.Accent = color
    for _, fn in ipairs(self._accentHooks) do fn(color) end
    for _, control in pairs(self._controls) do
        if control.Kind == "toggle" or control.Kind == "dropdown" or control.Kind == "keybind" then
            control:Set(control.Value, true)
        end
    end
end
function Window:SetBackground(color)
    C.Background = color
    for obj in pairs(bgFrames) do obj.BackgroundColor3 = color end
    if self.RootGradient then
        self.RootGradient.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.03), color)
    end
end
function Window:SetOpacity(alpha)
    self.Opacity = math.clamp(alpha, 0, 0.9)
    self.Root.BackgroundTransparency = self.Opacity
    for _, tab in ipairs(self._tabs) do tab.Page.BackgroundTransparency = self.Opacity end
end
function Window:SetTextShadow(on)
    self.TextShadow = on == true
    local alive = {}
    for _, fn in ipairs(self._shadowSyncs) do
        if fn() ~= false then table.insert(alive, fn) end
    end
    self._shadowSyncs = alive
end
function Window:_relayout()
    for _, fn in ipairs(self._layouts) do fn() end
end
function Window:ClosePopup()
    disconnect(self._popupConnections)
    self._colorRefresh = nil
    if self._popup then self._popup:Destroy(); self._popup = nil end
    if self._drag and self._drag.Popup then self._drag = nil end
end

function Window:_open(anchor, width, height, flat)
    local pos, size = anchor.AbsolutePosition, anchor.AbsoluteSize
    width = width or math.floor(size.X + 0.5)
    local x, y = math.floor(pos.X + 0.5), math.floor(pos.Y + size.Y + 0.5) + 2
    local screen = viewport(self)
    local below, above = screen.Y - y - 3, pos.Y - 5
    if flat then
        -- lists open downward; flip up only when there is clearly more room above
        if height > below and above > below then
            return self:_openAt(x, pos.Y - math.min(height, above) - 2, width, math.min(height, above), flat)
        end
        return self:_openAt(x, y, width, math.min(height, math.max(18, below)), flat)
    end
    -- panels (color picker) keep their full size: below, else above, else clamped to the screen
    if height > below and height <= above then
        return self:_openAt(x, pos.Y - height - 2, width, height, flat)
    end
    return self:_openAt(x, y, width, height, flat)
end
function Window:_openAt(x, y, width, height, flat, flipY)
    self:ClosePopup()
    local screen = viewport(self)
    width, height = math.min(width, screen.X), math.min(height, screen.Y)
    local backdrop = button(self.Gui, 0, 0, screen.X, screen.Y, 50)
    self._popup = backdrop
    local panel = frame(backdrop, math.clamp(x, 0, math.max(0, screen.X - width)),
        math.clamp(y, 0, math.max(0, screen.Y - height)), width, height, flat and C.Field or C.Background, 51)
    panel.Active = true
    if flat then
        -- dropdown list: flat dark block, no border (as in the reference)
        gradient(panel, Color3.fromRGB(32, 32, 32), Color3.fromRGB(26, 26, 26))
    else
        -- keybind mode menu: dark panel with thin border
        outline(panel, Color3.fromRGB(46, 46, 46))
    end
    connect(self, backdrop.MouseButton1Click, function() self:ClosePopup() end, true)
    return panel
end
function Window:SetVisible(visible)
    self.Visible = visible == true; self.Root.Visible = self.Visible
    for _, sec in ipairs(self._floats) do sec.Frame.Visible = self.Visible end
    self:ClosePopup(); finishDrag(self)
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
    local tab = setmetatable({ Window = self, Name = name, Order = { {}, {} } }, Tab)
    tab.Button = button(self.TabBar, 0, 0, math.max(20, math.ceil(#name * self.TextSize * 0.52)), 16, 6)
    tab.Button.LayoutOrder = #self._tabs + 1
    tab.Label = label(self, tab.Button, name, 0, -1, tab.Button.Size.X.Offset, false, 7)
    tab.Strip = frame(tab.Button, 0, 17, tab.Button.Size.X.Offset, 1, Color3.fromRGB(36, 36, 36), 6)
    tab.Line = frame(tab.Button, 0, 17, tab.Button.Size.X.Offset, 1, self.Accent, 7)
    table.insert(self._accentHooks, function(c) tab.Line.BackgroundColor3 = c end)
    connect(self, tab.Label:GetPropertyChangedSignal("TextBounds"), function()
        local width = math.max(20, math.ceil(tab.Label.TextBounds.X))
        tab.Button.Size = UDim2.fromOffset(width, 18)
        tab.Label.Size = UDim2.fromOffset(width, 16)
        tab.Line.Size = UDim2.fromOffset(width, 1)
        tab.Strip.Size = UDim2.fromOffset(width, 1)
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
        outline(tab.Columns[col], Color3.fromRGB(23, 23, 23))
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
function Tab:_reflow(animate, skip)
    for col = 1, 2 do
        local y = 0
        for _, sec in ipairs(self.Order[col]) do
            local target = UDim2.new(0, 10, 0, y)
            sec.Slot = y
            if sec ~= skip then
                if sec._tween then sec._tween:Cancel(); sec._tween = nil end
                if animate then
                    sec._tween = TweenService:Create(sec.Frame, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = target })
                    sec._tween:Play()
                else
                    sec.Frame.Position = target
                end
            end
            y = y + sec.Frame.Size.Y.Offset + 10
        end
    end
end
function Tab:Section(options)
    options = options or {}
    local col = options.Side == "right" and 2 or 1
    local height = options.Height or 230
    local section = setmetatable({ Window = self.Window, Tab = self, Name = options.Name or "settings", _y = 17, Col = col }, Section)
    section.Frame = frame(self.Columns[col], 10, 0, section:Width(), height, C.Background, 3)
    section.Frame.Size = UDim2.new(1, -20, 0, height)
    section.Frame.ClipsDescendants = true
    section.Frame.BackgroundTransparency = 1
    local title = label(self.Window, section.Frame, section.Name, 0, 0, section:Width(), true)
    title.Size = UDim2.new(1, 0, 0, 16)
    title.TextSize = self.Window.TextSize
    title.Position = UDim2.fromOffset(0, 0)
    title.TextColor3 = Color3.new(1, 1, 1)
    section.Title = title
    table.insert(self.Order[col], section)
    self:_reflow()
    section:_enableDrag(title)
    section:_enableResize()
    return section
end
local function bumpZ(frameObj, delta)
    frameObj.ZIndex = frameObj.ZIndex + delta
    for _, o in ipairs(frameObj:GetDescendants()) do
        -- text shadows follow their label automatically
        if o:IsA("GuiObject") and o.Name ~= "TextShadow" then o.ZIndex = o.ZIndex + delta end
    end
end
local GRIP_IDLE = Color3.fromRGB(62, 62, 62)
-- panel look used while a section is floating or being dragged
function Section:_style(on)
    local f = self.Frame
    f.BackgroundTransparency = on and 0 or 1
    f.BackgroundColor3 = Color3.fromRGB(22, 22, 22)
    if on and not self._stroke then self._stroke = outline(f, Color3.fromRGB(42, 42, 42)) end
    if self._stroke then self._stroke.Enabled = on end
    if self.Grip then self.Grip.Visible = on and self.Floating == true end
end
function Section:_enableDrag(title)
    local w = self.Window
    local handle = button(self.Frame, 0, 0, #self.Name * 7 + 4, 16, 7)
    handle.Name = "SectionHandle"
    connect(w, title:GetPropertyChangedSignal("TextBounds"), function()
        handle.Size = UDim2.fromOffset(math.ceil(title.TextBounds.X) + 4, 16)
    end)
    local start, grab
    beginDrag(w, handle, function(pos)
        if not self._lifted then
            if (pos - start).Magnitude < 3 then return end
            self:_lift()
        end
        self:_dragTo(pos, grab)
    end, false, function(input)
        w:ClosePopup(); w:_cancelCapture()
        start = point(input)
        grab = start - self.Frame.AbsolutePosition
        return function() if self._lifted then self:_drop() end end
    end)
end
-- resize slider (bottom-right corner), only for floating sections
function Section:_enableResize()
    local w = self.Window
    local grip = button(self.Frame, 0, 0, 12, 12, 9)
    grip.Name = "ResizeGrip"
    grip.Position = UDim2.new(1, -12, 1, -12)
    grip.Visible = false
    local mark = frame(grip, 3, 3, 6, 6, GRIP_IDLE, 10)
    self.Grip = grip
    local start, startSize
    beginDrag(w, grip, function(pos)
        local d = pos - start
        local nw = math.clamp(startSize.X + d.X, 150, 700)
        local nh = math.clamp(startSize.Y + d.Y, math.max(40, self._y + 2), 900)
        local widthChanged = nw ~= self.Frame.Size.X.Offset
        self.Frame.Size = UDim2.fromOffset(nw, nh)
        if widthChanged then w:_relayout() end
    end, false, function(input)
        w:ClosePopup(); w:_cancelCapture()
        start = point(input)
        startSize = Vector2.new(self.Frame.Size.X.Offset, self.Frame.Size.Y.Offset)
        mark.BackgroundColor3 = w.Accent
        return function() mark.BackgroundColor3 = GRIP_IDLE end
    end)
end
function Section:_lift()
    local w, f = self.Window, self.Frame
    local abs, size = f.AbsolutePosition, f.AbsoluteSize
    self._lifted = true
    self.InOrder = not self.Floating
    if self._tween then self._tween:Cancel(); self._tween = nil end
    f.Parent = w.Gui
    f.Size = UDim2.fromOffset(size.X, f.Size.Y.Offset)
    f.Position = UDim2.fromOffset(abs.X, abs.Y)
    bumpZ(f, 100)
    self:_style(true)
    self.Title.TextColor3 = w.Accent
end
function Section:_dragTo(pos, grab)
    local w, tab, f = self.Window, self.Tab, self.Frame
    f.Position = UDim2.fromOffset(pos.X - grab.X, pos.Y - grab.Y)
    local page = tab.Page
    local pp, ps = page.AbsolutePosition, page.AbsoluteSize
    local over = w.Visible and page.Visible and pos.X >= pp.X and pos.X <= pp.X + ps.X
        and pos.Y >= pp.Y and pos.Y <= pp.Y + ps.Y
    if not over then
        -- outside the menu: leave the column so the others close the gap
        if self.InOrder then
            table.remove(tab.Order[self.Col], table.find(tab.Order[self.Col], self))
            self.InOrder = false
            tab:_reflow(true, self)
        end
        return
    end
    local y = f.AbsolutePosition.Y
    local col = (f.AbsolutePosition.X + f.AbsoluteSize.X / 2) < (pp.X + ps.X / 2) and 1 or 2
    local column = tab.Columns[col]
    local top = column.AbsolutePosition.Y - column.CanvasPosition.Y
    local centerY = y + f.AbsoluteSize.Y / 2
    local idx = 1
    for _, sec in ipairs(tab.Order[col]) do
        if sec ~= self and centerY > top + (sec.Slot or 0) + sec.Frame.Size.Y.Offset / 2 then idx = idx + 1 end
    end
    local current = self.InOrder and table.find(tab.Order[self.Col], self)
    if not self.InOrder or col ~= self.Col or idx ~= current then
        if self.InOrder then table.remove(tab.Order[self.Col], current) end
        table.insert(tab.Order[col], math.min(idx, #tab.Order[col] + 1), self)
        self.Col, self.InOrder = col, true
        tab:_reflow(true, self)
    end
end
function Section:_drop()
    local w, tab, f = self.Window, self.Tab, self.Frame
    self._lifted = false
    bumpZ(f, -100)
    self.Title.TextColor3 = Color3.new(1, 1, 1)
    local height = f.Size.Y.Offset
    if self.InOrder then
        -- dock into the column
        if self.Floating then
            bumpZ(f, -30)
            self.Floating = false
            table.remove(w._floats, table.find(w._floats, self))
        end
        local column = tab.Columns[self.Col]
        local abs = f.AbsolutePosition
        f.Parent = column
        f.Size = UDim2.new(1, -20, 0, height)
        local ca = column.AbsolutePosition
        f.Position = UDim2.fromOffset(abs.X - ca.X, abs.Y - ca.Y + column.CanvasPosition.Y)
        self:_style(false)
        w:_relayout()
        tab:_reflow(true)
    else
        -- leave it floating where it was dropped
        if not self.Floating then
            bumpZ(f, 30)
            self.Floating = true
            table.insert(w._floats, self)
        end
        local screen = viewport(w)
        local abs = f.AbsolutePosition
        f.Position = UDim2.fromOffset(math.clamp(abs.X, 0, math.max(0, screen.X - 40)), math.clamp(abs.Y, 0, math.max(0, screen.Y - 20)))
        self:_style(true)
        w:_relayout()
        tab:_reflow(true)
    end
end
function Section:Width()
    if self.Floating and self.Frame then return self.Frame.Size.X.Offset end
    return math.floor((self.Window.Width - 30) / 2) - 20
end
-- every field/slider/button spans the same width, so right edges line up with the section
function Section:_fill(options)
    local full = self:Width() - 4
    return options.Width and math.min(options.Width, full) or full
end
function Section:_row(height)
    local row = frame(self.Frame, 0, self._y, self:Width(), height, C.Background, 3)
    row.Size = UDim2.new(1, 0, 0, height)
    row.BackgroundTransparency = 1
    self.Window._rowInfo[row] = { Reserved = 0 }
    self._y = self._y + height
    if self._y > self.Frame.Size.Y.Offset then
        self.Frame.Size = self.Floating and UDim2.fromOffset(self.Frame.Size.X.Offset, self._y) or UDim2.new(1, -20, 0, self._y)
        if self.Tab.Order and not self._lifted then self.Tab:_reflow() end
    end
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
    local width = #text * self.Window.TextSize * 0.55 + 5
    local line = frame(row, width, 8, 0, 1, C.Border, 4); line.Size = UDim2.new(1, -width, 0, 1)
    label(self.Window, row, text, 0, 0, width, true, 5)
end

function Section:_control(options, kind, normalize, draw)
    local w = self.Window
    local id = options.Flag or (self.Tab.Name .. "/" .. self.Name .. "/" .. (options.Name or kind))
    assert(not w._controls[id], "Duplicate control flag: " .. id)
    local control = { Flag = id, Kind = kind, Window = w, Callback = options.Callback, NoSave = options.NoSave }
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
    local shadow = frame(row, 1, 6, 7, 7, Color3.fromRGB(5, 5, 5), 4)
    shadow.BackgroundTransparency = 0.2
    local box = frame(row, 0, 5, 7, 7, C.Field, 5)
    create("UIStroke", box, { Color = Color3.fromRGB(17, 17, 17), Thickness = 1 })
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
    local track = frame(row, 0, 18, 100, 3, Color3.fromRGB(12, 12, 12), 4)
    gradient(track, Color3.fromRGB(28, 28, 28), Color3.fromRGB(9, 9, 9))
    local fill = frame(track, 0, 0, 0, 3, w.Accent, 5)
    local fillGradient = gradient(fill, Color3.fromRGB(0, 175, 139), Color3.fromRGB(0, 221, 169), 0)
    local function tint(c)
        fillGradient.Color = ColorSequence.new(c:Lerp(Color3.new(0, 0, 0), 0.18), c:Lerp(Color3.new(1, 1, 1), 0.08))
    end
    tint(w.Accent); table.insert(w._accentHooks, tint)
    local hit = button(row, 0, 0, 100, 23, 6)
    local control = self:_control(options, "slider", function(v)
        if not finite(v) then return nil, "Slider expects finite number" end
        return math.clamp(lo + math.floor((math.clamp(v, lo, hi) - lo) / step + 0.5) * step, lo, hi)
    end, function(v)
        fill.Size = UDim2.new((v - lo) / (hi - lo), 0, 1, 0)
        valueLabel.Text = options.Format and options.Format(v) or (string.format("%.4g", v) .. (options.Suffix or ""))
    end)
    control:Set(options.Default or lo, true)
    local function fit()
        local width = self:_fill(options)
        title.Size = UDim2.fromOffset(math.max(0, width - valueLabel.TextBounds.X - 8), 16)
        valueLabel.Size = UDim2.fromOffset(width, 16)
        track.Size = UDim2.fromOffset(width, 3); hit.Size = UDim2.fromOffset(width, 23)
    end
    layout(w, fit)
    connect(w, valueLabel:GetPropertyChangedSignal("TextBounds"), fit)
    beginDrag(w, hit, function(pos) local x = fraction(hit, pos); control:Set(lo + x * (hi - lo)) end)
    return control
end

function Section:Dropdown(options)
    options = options or {}
    local row, w = self:_row(39), self.Window
    local items, width = table.clone(options.Items or {}), options.Width or 136
    assert(#items > 0, "Dropdown requires items")
    for _, item in ipairs(items) do assert(type(item) == "string", "Dropdown items must be strings") end
    local caption = label(w, row, options.Name or "select", 0, 0, width)
    caption.TextTruncate = Enum.TextTruncate.AtEnd
    local field = frame(row, 0, 18, width, 18, C.Field, 4)
    -- Flat field, matching the reference
    gradient(field, Color3.fromRGB(34, 34, 34), Color3.fromRGB(27, 27, 27))
    local text = label(w, field, "", 4, 0, width - 8, false, 5)
    local hit = button(field, 0, 0, width, 18, 6)
    hit.Size = UDim2.fromScale(1, 1)
    text.Size = UDim2.new(1, -8, 1, 0)
    layout(w, function()
        width = self:_fill(options)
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
    function control:SetItems(list)
        local new = {}
        for _, v in ipairs(list) do if type(v) == "string" then table.insert(new, v) end end
        if #new == 0 then new = { options.Empty or "none" } end
        items = new
        local cur = self.Value
        if options.Multi then
            local keep = {}
            for _, v in ipairs(cur) do if table.find(items, v) then table.insert(keep, v) end end
            cur = keep
        elseif not table.find(items, cur) then cur = items[1] end
        self:Set(cur, true)
    end
    connect(w, hit.MouseButton1Click, function()
        local panel = w:_open(field, field.AbsoluteSize.X, math.min(#items * 18, 180), true)
        local scroll = create("ScrollingFrame", panel, { Position = UDim2.fromOffset(0, 0), Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1, ScrollBarThickness = 1, ScrollBarImageColor3 = C.Muted,
            CanvasSize = UDim2.fromOffset(0, #items * 18), ZIndex = 52 })
        for i, item in ipairs(items) do
            local b = button(scroll, 0, (i - 1) * 18, 1, 18, 53)
            b.Size = UDim2.new(1, 0, 0, 18)
            local t = label(w, b, item, 4, 1, 0, false, 54)
            t.Size = UDim2.new(1, -8, 0, 16)
            local hover = false
            local function redraw()
                local selected = options.Multi and table.find(control.Value, item) ~= nil
                b.BackgroundColor3 = Color3.fromRGB(44, 44, 44)
                b.BackgroundTransparency = hover and 0 or 1
                t.TextColor3 = selected and w.Accent or C.Text
            end
            redraw()
            connect(w, b.MouseEnter, function() hover = true; redraw() end, true)
            connect(w, b.MouseLeave, function() hover = false; redraw() end, true)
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
        local width, rowH = 74, 18
        local height = #modes * rowH
        local p, sz = hit.AbsolutePosition, hit.AbsoluteSize
        -- same flat list as the dropdowns, right-aligned under the [key] text
        local panel = w:_openAt(math.floor(p.X + sz.X - width + 0.5), math.floor(p.Y + sz.Y + 0.5) + 2, width, height, true)
        for i, mode in ipairs(modes) do
            local b = button(panel, 0, (i - 1) * rowH, width, rowH, 53)
            local t = label(w, b, mode, 4, 1, width - 8, false, 54)
            b.BackgroundColor3 = Color3.fromRGB(44, 44, 44)
            b.BackgroundTransparency = 1
            t.TextColor3 = mode == control.Value.Mode and w.Accent or C.Text
            connect(w, b.MouseEnter, function() b.BackgroundTransparency = 0 end, true)
            connect(w, b.MouseLeave, function() b.BackgroundTransparency = 1 end, true)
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

-- color text helpers ---------------------------------------------------------
local clipboardFallback = ""
local function copyText(text)
    clipboardFallback = text
    if type(setclipboard) == "function" then pcall(setclipboard, text) end
end
local function pasteText()
    if type(getclipboard) == "function" then
        local ok, text = pcall(getclipboard)
        if ok and type(text) == "string" and text ~= "" then return text end
    end
    return clipboardFallback
end
local function byte(n) return math.clamp(math.floor(n * 255 + 0.5), 0, 255) end
local function shortNumber(n) return tostring(tonumber(string.format("%.2f", n))) end
local function toRGB(c) return byte(c.R) .. ", " .. byte(c.G) .. ", " .. byte(c.B) end
local function toRGBA(c, a) return toRGB(c) .. ", " .. shortNumber(a) end
local function toHex(c, a)
    local out = string.format("#%02X%02X%02X", byte(c.R), byte(c.G), byte(c.B))
    if a < 0.995 then out = out .. string.format("%02X", byte(a)) end
    return out
end
-- accepts #RGB, #RRGGBB, #RRGGBBAA, "255, 0, 0" and "255, 0, 0, 0.88"
local function parseColor(text)
    if type(text) ~= "string" then return nil end
    text = text:match("^%s*(.-)%s*$")
    local hex = text:match("^#?(%x+)$")
    if hex and (#hex == 3 or #hex == 6 or #hex == 8) then
        if #hex == 3 then hex = hex:gsub(".", "%0%0") end
        local r, g, b = tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16)
        local a = #hex == 8 and tonumber(hex:sub(7, 8), 16) / 255 or nil
        return Color3.fromRGB(r, g, b), a
    end
    local nums = {}
    for n in text:gmatch("%d+%.?%d*") do table.insert(nums, tonumber(n)) end
    if #nums < 3 then return nil end
    local a = nums[4]
    if a then a = math.clamp(a > 1 and a / 255 or a, 0, 1) end
    return Color3.fromRGB(math.clamp(nums[1], 0, 255), math.clamp(nums[2], 0, 255), math.clamp(nums[3], 0, 255)), a
end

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

    local function pasteColor()
        local c, a = parseColor(pasteText())
        if not c then c, a = parseColor(clipboardFallback) end
        if c then control:Set({ Color = c, Alpha = a or control.Value.Alpha }) end
        return c ~= nil
    end

    -- right click: copy / paste menu
    connect(w, hit.MouseButton2Click, function()
        w:_cancelCapture()
        local items = {
            { "copy color", function() copyText(toRGBA(control.Value.Color, control.Value.Alpha)) end },
            { "paste color", pasteColor },
            { "copy hex", function() copyText(toHex(control.Value.Color, control.Value.Alpha)) end },
            { "copy rgb", function() copyText(toRGB(control.Value.Color)) end },
        }
        local width, rowH = 92, 18
        local p, sz = hit.AbsolutePosition, hit.AbsoluteSize
        local panel = w:_openAt(math.floor(p.X + sz.X - width + 0.5), math.floor(p.Y + sz.Y + 0.5) + 2, width, #items * rowH, true)
        for i, item in ipairs(items) do
            local b = button(panel, 0, (i - 1) * rowH, width, rowH, 53)
            local t = label(w, b, item[1], 4, 1, width - 8, false, 54)
            b.BackgroundColor3 = Color3.fromRGB(44, 44, 44)
            b.BackgroundTransparency = 1
            connect(w, b.MouseEnter, function() b.BackgroundTransparency = 0 end, true)
            connect(w, b.MouseLeave, function() b.BackgroundTransparency = 1 end, true)
            connect(w, b.MouseButton1Click, function() item[2](); w:ClosePopup() end, true)
        end
    end)

    -- left click: picker
    connect(w, hit.MouseButton1Click, function()
        local panel = w:_open(swatch, 222, 272)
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
        local alphaBackground = checker(panel, 5, 209, 200, 8, 52)
        local alphaBar = frame(alphaBackground, 0, 0, 200, 8, control.Value.Color, 53)
        create("UIGradient", alphaBar, { Transparency = NumberSequence.new(1, 0) })
        outline(sv, Color3.fromRGB(6, 6, 6)); outline(hue, Color3.fromRGB(6, 6, 6)); outline(alphaBackground, Color3.fromRGB(6, 6, 6))
        local marker = frame(sv, 0, 0, 3, 3, Color3.new(1, 1, 1), 58)
        marker.AnchorPoint = Vector2.new(0.5, 0.5)
        create("UIStroke", marker, { Color = Color3.new(0, 0, 0), Thickness = 1 })
        local hm = frame(hue, -1, 0, 9, 2, Color3.new(1, 1, 1), 58)
        local am = frame(alphaBar, 0, -1, 1, 10, Color3.new(0, 0, 0), 58)

        -- single text field; "Aa" switches between rgba and hex
        local mode = "rgba"
        local function formatColor(c, a)
            if mode == "hex" then return toHex(c, a) end
            return toRGBA(c, a)
        end
        local fieldFrame = frame(panel, 5, 223, 212, 18, C.Field, 52)
        gradient(fieldFrame, Color3.fromRGB(34, 34, 34), Color3.fromRGB(27, 27, 27))
        local colorBox = create("TextBox", fieldFrame, { Position = UDim2.fromOffset(4, 0), Size = UDim2.new(1, -34, 1, 0),
            BackgroundTransparency = 1, TextColor3 = C.Text, TextSize = w.TextSize, Text = "",
            Font = Enum.Font.Arial, TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false, ZIndex = 54 })
        if w.Font then colorBox.FontFace = w.Font end
        textShadow(w, colorBox, true)
        local modeButton = button(fieldFrame, 182, 0, 30, 18, 55)
        local modeLabel = label(w, modeButton, "Aa", 0, 1, 30, false, 56)
        modeLabel.TextXAlignment = Enum.TextXAlignment.Center
        modeLabel.TextColor3 = C.Muted
        connect(w, modeButton.MouseEnter, function() modeLabel.TextColor3 = C.Text end, true)
        connect(w, modeButton.MouseLeave, function() modeLabel.TextColor3 = C.Muted end, true)

        local function place()
            sv.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
            marker.Position = UDim2.fromOffset(math.clamp(s * 200, 1, 199), math.clamp((1 - v) * 200, 1, 199))
            hm.Position = UDim2.fromOffset(-1, math.clamp(h * 200, 0, 198))
            am.Position = UDim2.fromOffset(math.clamp(alpha * 200, 0, 199), -1)
            alphaBar.BackgroundColor3 = Color3.fromHSV(h, s, v)
        end
        local function syncText()
            local c, a = control.Value.Color, control.Value.Alpha
            if not colorBox:IsFocused() then colorBox.Text = formatColor(c, a) end
        end
        local updating = false
        local function commit()
            place()
            updating = true
            control:Set({ Color = Color3.fromHSV(h, s, v), Alpha = alpha })
            updating = false
            syncText()
        end
        local function setFromColor(c, a)
            local nh, ns, nv = c:ToHSV()
            -- keep the chosen hue/saturation where HSV has no unique value (white/black)
            if ns > 0 and nv > 0 then h = nh end
            if nv > 0 then s = ns end
            v = nv
            if a then alpha = a end
            commit()
        end
        w._colorRefresh = function(owner, value)
            if owner ~= row or updating then return end
            local nh, ns, nv = value.Color:ToHSV()
            if ns > 0 and nv > 0 then h = nh end
            if nv > 0 then s = ns end
            v, alpha = nv, value.Alpha
            place(); syncText()
        end
        connect(w, colorBox.FocusLost, function()
            local c, a = parseColor(colorBox.Text)
            if c then setFromColor(c, a) end
            syncText()
        end, true)
        connect(w, modeButton.MouseButton1Click, function()
            mode = mode == "rgba" and "hex" or "rgba"
            syncText()
        end, true)

        -- copy / paste buttons
        local function smallButton(x, text, fn)
            local b = button(panel, x, 247, 104, 18, 53)
            outline(b)
            b.BackgroundTransparency = 0; b.BackgroundColor3 = C.Field
            gradient(b, Color3.fromRGB(39, 39, 39), Color3.fromRGB(27, 27, 27))
            local t = label(w, b, text, 0, 1, 104, false, 54)
            t.TextXAlignment = Enum.TextXAlignment.Center
            connect(w, b.MouseButton1Click, fn, true)
        end
        smallButton(5, "copy", function() copyText(formatColor(control.Value.Color, control.Value.Alpha)) end)
        smallButton(113, "paste", function()
            local c, a = parseColor(pasteText())
            if not c then c, a = parseColor(clipboardFallback) end
            if c then setFromColor(c, a) end
        end)

        beginDrag(w, button(sv, 0, 0, 200, 200, 59), function(pos)
            local x, y = fraction(sv, pos); s, v = x, 1 - y; commit()
        end, true)
        beginDrag(w, button(hue, -2, 0, 11, 200, 59), function(pos)
            local _, y = fraction(hue, pos); h = y; commit()
        end, true)
        beginDrag(w, button(alphaBar, 0, -2, 200, 12, 59), function(pos)
            alpha = (fraction(alphaBar, pos)); commit()
        end, true)
        place(); syncText()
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
    local row, w = self:_row(options.NoName and 21 or 39), self.Window
    if not options.NoName then label(w, row, options.Name or "text", 0, 0, self:Width()) end
    local field = frame(row, 0, options.NoName and 0 or 18, self:Width() - 4, 18, C.Field, 4); -- Flat field, matching the reference
    local input = create("TextBox", field, { Position = UDim2.fromOffset(4, 0), Size = UDim2.new(1, -8, 1, 0),
        BackgroundTransparency = 1, TextColor3 = C.Text, TextSize = w.TextSize, Text = "",
        PlaceholderText = options.Placeholder or "", PlaceholderColor3 = C.Muted,
        Font = Enum.Font.Arial, TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false, ZIndex = 5 })
    if w.Font then input.FontFace = w.Font end
    textShadow(w, input)
    layout(w, function() field.Size = UDim2.fromOffset(self:_fill(options), 18) end)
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
    local b = button(row, 0, 1, options.Width or 136, 18, 5)
    outline(b)
    layout(w, function() b.Size = UDim2.fromOffset(self:_fill(options), 18) end)
    b.BackgroundTransparency = 0; b.BackgroundColor3 = C.Field
    gradient(b, Color3.fromRGB(39, 39, 39), Color3.fromRGB(27, 27, 27))
    local text = label(w, b, options.Name or "button", 4, 1, b.Size.X.Offset - 8, false, 6)
    text.Size = UDim2.new(1, -8, 0, 16)
    text.TextXAlignment = Enum.TextXAlignment.Center
    connect(w, b.MouseButton1Click, function() emit(options.Callback) end)
    return b
end

-- curve / graph editor --------------------------------------------------------
local curveModes = { "smooth", "linear", "step" }
local function curveNormalize(v, xMax, yMax)
    if type(v) ~= "table" then return nil, "Curve expects a table" end
    local raw, mode = v.Points or v, v.Mode
    if mode == nil then mode = "smooth" end
    if not table.find(curveModes, mode) then return nil, "Unknown curve mode" end
    if type(raw) ~= "table" or #raw < 2 then return nil, "Curve needs at least 2 points" end
    if #raw > 64 then return nil, "Too many curve points" end
    local pts = {}
    for i, p in ipairs(raw) do
        local x, y
        if type(p) == "table" then x, y = p.x or p.X or p[1], p.y or p.Y or p[2] end
        if not finite(x) or not finite(y) then return nil, "Invalid curve point" end
        pts[i] = { x = math.clamp(x, 0, xMax), y = math.clamp(y, 0, yMax), i = i }
    end
    table.sort(pts, function(a, b) if a.x ~= b.x then return a.x < b.x end return a.i < b.i end)
    local eps = xMax * 0.002
    for i = 2, #pts do
        if pts[i].x < pts[i - 1].x + eps then pts[i].x = pts[i - 1].x + eps end
    end
    if pts[#pts].x > xMax + 1e-9 then return nil, "Curve x values must be increasing" end
    local out = {}
    for i, p in ipairs(pts) do out[i] = { x = p.x, y = p.y } end
    return { Points = out, Mode = mode }
end
-- returns f(x) -> y for the given points; "smooth" is a monotone cubic (no overshoot)
local function curveSampler(points, mode)
    local n = #points
    local tangents
    if mode == "smooth" then
        local d = {}
        for k = 1, n - 1 do
            d[k] = (points[k + 1].y - points[k].y) / math.max(1e-9, points[k + 1].x - points[k].x)
        end
        tangents = { [1] = d[1], [n] = d[n - 1] }
        for k = 2, n - 1 do
            tangents[k] = (d[k - 1] * d[k] <= 0) and 0 or (d[k - 1] + d[k]) / 2
        end
        for k = 1, n - 1 do
            if d[k] == 0 then
                tangents[k], tangents[k + 1] = 0, 0
            else
                local a, b = tangents[k] / d[k], tangents[k + 1] / d[k]
                local s = a * a + b * b
                if s > 9 then
                    local tau = 3 / math.sqrt(s)
                    tangents[k], tangents[k + 1] = tau * a * d[k], tau * b * d[k]
                end
            end
        end
    end
    return function(x)
        if x <= points[1].x then return points[1].y end
        if x >= points[n].x then return points[n].y end
        local k = 1
        while points[k + 1].x < x do k = k + 1 end
        local p1, p2 = points[k], points[k + 1]
        if mode == "step" then return p1.y end
        local h = math.max(1e-9, p2.x - p1.x)
        local t = (x - p1.x) / h
        if mode == "linear" then return p1.y + (p2.y - p1.y) * t end
        local t2, t3 = t * t, t * t * t
        return (2 * t3 - 3 * t2 + 1) * p1.y + (t3 - 2 * t2 + t) * h * tangents[k]
            + (-2 * t3 + 3 * t2) * p2.y + (t3 - t2) * h * tangents[k + 1]
    end
end

function Section:Curve(options)
    options = options or {}
    local w = self.Window
    local xMax, yMax = options.XMax or options.Max or 100, options.YMax or options.Max or 100
    assert(finite(xMax) and finite(yMax) and xMax > 0 and yMax > 0, "Invalid curve range")
    local eps = xMax * 0.002
    local plotH = options.Height or 130
    local PY = 19
    local row = self:_row(plotH + 67)
    local width = self:_fill(options)
    local plotW = math.max(40, width)
    local selected, dragIndex, grab = nil, nil, Vector2.zero
    local control

    local title = label(w, row, options.Name or "curve", 0, 0, width)
    title.TextTruncate = Enum.TextTruncate.AtEnd

    -- plot area: background, grid, axis numbers (inside the box), clipped line layer, point markers
    local plot = frame(row, 0, PY, plotW, plotH, Color3.fromRGB(23, 23, 23), 4)
    outline(plot, Color3.fromRGB(8, 8, 8))
    local gridColor = Color3.fromRGB(34, 34, 34)
    for i = 1, 4 do
        local gv = frame(plot, 0, 0, 1, 1, gridColor, 5)
        gv.Position = UDim2.new(i / 5, 0, 0, 0); gv.Size = UDim2.new(0, 1, 1, 0)
        local gh = frame(plot, 0, 0, 1, 1, gridColor, 5)
        gh.Position = UDim2.new(0, 0, i / 5, 0); gh.Size = UDim2.new(1, 0, 0, 1)
    end
    local tickFont = options.TickFont or w.TickFont
    local function tick(text)
        local t = create("TextLabel", plot, { Name = "Tick", Text = text, BackgroundTransparency = 1,
            Size = UDim2.fromOffset(30, 10), TextColor3 = C.Muted, TextSize = 9, Font = Enum.Font.Arial,
            TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
            TextStrokeTransparency = 1, Active = false, ZIndex = 5 })
        if tickFont then t.FontFace = tickFont end
        return t
    end
    local yTicks, xTicks = {}, {}
    for i = 0, 5 do
        yTicks[i] = tick(shortNumber(yMax * i / 5))
        if i > 0 then xTicks[i] = tick(shortNumber(xMax * i / 5)) end
    end
    local lineLayer = frame(plot, 0, 0, 1, 1, Color3.new(0, 0, 0), 6)
    lineLayer.Size = UDim2.fromScale(1, 1)
    lineLayer.BackgroundTransparency = 1; lineLayer.ClipsDescendants = true
    local segments, dots = {}, {}

    -- "x, y" field + add / remove
    local y0 = PY + plotH + 4
    local coordField = frame(row, 0, y0, 100, 18, C.Field, 4)
    gradient(coordField, Color3.fromRGB(34, 34, 34), Color3.fromRGB(27, 27, 27))
    local coordBox = create("TextBox", coordField, { Position = UDim2.fromOffset(4, 0), Size = UDim2.new(1, -8, 1, 0),
        BackgroundTransparency = 1, TextColor3 = C.Text, TextSize = w.TextSize, Text = "", PlaceholderText = "x, y",
        PlaceholderColor3 = C.Muted, Font = Enum.Font.Arial, TextXAlignment = Enum.TextXAlignment.Left,
        ClearTextOnFocus = false, ZIndex = 5 })
    if w.Font then coordBox.FontFace = w.Font end
    textShadow(w, coordBox)
    local function smallButton(text)
        local b = button(row, 0, y0, 52, 18, 5)
        outline(b)
        b.BackgroundTransparency = 0; b.BackgroundColor3 = C.Field
        gradient(b, Color3.fromRGB(39, 39, 39), Color3.fromRGB(27, 27, 27))
        local t = label(w, b, text, 0, 1, 52, false, 6)
        t.TextXAlignment = Enum.TextXAlignment.Center
        return b
    end
    local addButton, removeButton = smallButton("add"), smallButton("remove")

    -- interpolation mode "dropdown"
    local modeField = frame(row, 0, y0 + 22, 100, 18, C.Field, 4)
    gradient(modeField, Color3.fromRGB(34, 34, 34), Color3.fromRGB(27, 27, 27))
    local modeText = label(w, modeField, "", 4, 0, 100, false, 5)
    local plus = label(w, modeField, "+", 0, 0, 12, false, 5)
    plus.TextXAlignment = Enum.TextXAlignment.Center; plus.TextColor3 = C.Muted
    local modeHit = button(modeField, 0, 0, 100, 18, 6)
    modeHit.Size = UDim2.fromScale(1, 1)

    local function toPx(x, y) return x / xMax * plotW, (1 - y / yMax) * plotH end

    local function draw(v)
        local pts = v.Points
        local n = #pts
        -- point markers
        while #dots < n do
            local d = frame(plot, 0, 0, 5, 5, Color3.new(1, 1, 1), 8)
            create("UIStroke", d, { Color = Color3.new(0, 0, 0), Thickness = 1 })
            table.insert(dots, d)
        end
        while #dots > n do dots[#dots]:Destroy(); table.remove(dots) end
        for i, p in ipairs(pts) do
            local px, py = toPx(p.x, p.y)
            dots[i].Position = UDim2.fromOffset(math.floor(px + 0.5) - 2, math.floor(py + 0.5) - 2)
            dots[i].BackgroundColor3 = (i == selected) and w.Accent or Color3.new(1, 1, 1)
        end
        -- polyline in data space
        local poly = {}
        if pts[1].x > 0 then table.insert(poly, { 0, pts[1].y }) end
        if v.Mode == "step" then
            for k = 1, n do
                table.insert(poly, { pts[k].x, pts[k].y })
                if k < n then table.insert(poly, { pts[k + 1].x, pts[k].y }) end
            end
        elseif v.Mode == "linear" then
            for k = 1, n do table.insert(poly, { pts[k].x, pts[k].y }) end
        else
            local sample = curveSampler(pts, "smooth")
            local steps = math.clamp(math.floor(plotW / 3), 24, 120)
            local x1, xn = pts[1].x, pts[n].x
            for s = 0, steps do
                local x = x1 + (xn - x1) * s / steps
                table.insert(poly, { x, sample(x) })
            end
        end
        if pts[n].x < xMax then table.insert(poly, { xMax, pts[n].y }) end
        -- thin rotated frames make up the line
        local count = #poly - 1
        for i = 1, count do
            local seg = segments[i]
            if not seg then
                seg = frame(lineLayer, 0, 0, 1, 1, w.Accent, 6)
                seg.AnchorPoint = Vector2.new(0.5, 0.5)
                segments[i] = seg
            end
            local ax, ay = toPx(poly[i][1], poly[i][2])
            local bx, by = toPx(poly[i + 1][1], poly[i + 1][2])
            local dx, dy = bx - ax, by - ay
            local len = math.sqrt(dx * dx + dy * dy)
            seg.Visible = len > 0.01
            seg.BackgroundColor3 = w.Accent
            seg.Position = UDim2.new((ax + bx) / 2 / plotW, 0, (ay + by) / 2 / plotH, 0)
            local rot = math.atan2(dy, dx)
            seg.Rotation = math.deg(rot)
            if math.abs(math.sin(rot)) < 0.05 or math.abs(math.cos(rot)) < 0.05 then
                -- (almost) straight pieces stay a crisp 1px
                seg.Size = UDim2.fromOffset(math.floor(len + 1), 1)
            else
                -- slanted pieces are anti-aliased, so a sub-pixel height keeps them thin
                seg.Size = UDim2.new((len + 0.6) / plotW, 0, 0.7 / plotH, 0)
            end
        end
        for i = count + 1, #segments do segments[i].Visible = false end
        modeText.Text = v.Mode
        if not coordBox:IsFocused() then
            coordBox.Text = selected and pts[selected]
                and (shortNumber(pts[selected].x) .. ", " .. shortNumber(pts[selected].y)) or ""
        end
    end

    control = self:_control(options, "curve", function(v) return curveNormalize(v, xMax, yMax) end, draw)
    function control:Evaluate(x)
        return curveSampler(self.Value.Points, self.Value.Mode)(math.clamp(x, 0, xMax))
    end
    control:Set(options.Default or { { 0, 0 }, { xMax * 0.22, yMax * 0.9 }, { xMax * 0.62, yMax * 0.3 },
        { xMax * 0.76, yMax * 0.72 }, { xMax, yMax } }, true)

    local function movePoint(i, x, y)
        local v = control:Get()
        local pts = v.Points
        if not pts[i] then return end
        local lo = i > 1 and pts[i - 1].x + eps or 0
        local hi = i < #pts and pts[i + 1].x - eps or xMax
        pts[i].x = math.clamp(x, lo, math.max(lo, hi))
        pts[i].y = math.clamp(y, 0, yMax)
        control:Set(v)
    end

    -- mouse: grab the nearest point (within 9px) and drag it
    local hit = button(plot, 0, 0, 1, 1, 9)
    hit.Size = UDim2.fromScale(1, 1)
    beginDrag(w, hit, function(pos)
        if not dragIndex then return end
        local p, size = hit.AbsolutePosition, hit.AbsoluteSize
        local fx = math.clamp((pos.X + grab.X - p.X) / math.max(1, size.X), 0, 1)
        local fy = math.clamp((pos.Y + grab.Y - p.Y) / math.max(1, size.Y), 0, 1)
        movePoint(dragIndex, fx * xMax, (1 - fy) * yMax)
    end, false, function(input)
        local pos, origin, size = point(input), hit.AbsolutePosition, hit.AbsoluteSize
        local best, bestDist
        for i, p in ipairs(control.Value.Points) do
            local at = Vector2.new(origin.X + p.x / xMax * size.X, origin.Y + (1 - p.y / yMax) * size.Y)
            local d = (at - pos).Magnitude
            if d <= 9 and (not bestDist or d <= bestDist) then best, bestDist, grab = i, d, at - pos end
        end
        dragIndex = best
        if best then selected = best; draw(control.Value) end
        return function() dragIndex = nil end
    end)

    connect(w, coordBox.FocusLost, function()
        if selected then
            local nums = {}
            for n in coordBox.Text:gmatch("-?%d+%.?%d*") do table.insert(nums, tonumber(n)) end
            if #nums >= 2 then movePoint(selected, nums[1], nums[2]) end
        end
        draw(control.Value)
    end)

    connect(w, addButton.MouseButton1Click, function()
        local v = control:Get()
        local pts = v.Points
        if #pts >= 64 then return end
        local k
        if selected and selected < #pts then k = selected
        elseif selected and selected == #pts then k = #pts - 1
        else
            local gap = -1
            for i = 1, #pts - 1 do
                local g = pts[i + 1].x - pts[i].x
                if g > gap then gap, k = g, i end
            end
        end
        if pts[k + 1].x - pts[k].x < eps * 4 then return end
        local x = (pts[k].x + pts[k + 1].x) / 2
        table.insert(pts, k + 1, { x = x, y = curveSampler(pts, v.Mode)(x) })
        selected = k + 1
        control:Set(v)
    end)
    connect(w, removeButton.MouseButton1Click, function()
        local v = control:Get()
        if not selected or #v.Points <= 2 then return end
        table.remove(v.Points, selected)
        selected = math.min(selected, #v.Points)
        control:Set(v)
    end)

    connect(w, modeHit.MouseButton1Click, function()
        local panel = w:_open(modeField, modeField.AbsoluteSize.X, #curveModes * 18, true)
        for i, item in ipairs(curveModes) do
            local b = button(panel, 0, (i - 1) * 18, 1, 18, 53)
            b.Size = UDim2.new(1, 0, 0, 18)
            local t = label(w, b, item, 4, 1, 0, false, 54)
            t.Size = UDim2.new(1, -8, 0, 16)
            local hover = false
            local function redraw()
                b.BackgroundColor3 = Color3.fromRGB(44, 44, 44)
                b.BackgroundTransparency = hover and 0 or 1
                t.TextColor3 = control.Value.Mode == item and w.Accent or C.Text
            end
            redraw()
            connect(w, b.MouseEnter, function() hover = true; redraw() end, true)
            connect(w, b.MouseLeave, function() hover = false; redraw() end, true)
            connect(w, b.MouseButton1Click, function()
                local v = control:Get(); v.Mode = item
                control:Set(v); w:ClosePopup()
            end, true)
        end
    end)

    table.insert(w._accentHooks, function() draw(control.Value) end)
    layout(w, function()
        width = self:_fill(options)
        plotW = math.max(40, width)
        plot.Size = UDim2.fromOffset(plotW, plotH)
        for i, t in pairs(yTicks) do
            local y = i == 5 and 2 or (i == 0 and plotH - 12 or math.floor(plotH * (1 - i / 5)) - 5)
            t.Position = UDim2.fromOffset(3, y)
        end
        for i, t in pairs(xTicks) do
            local px = math.floor(plotW * i / 5)
            if i == 5 then
                t.TextXAlignment = Enum.TextXAlignment.Right
                t.Position = UDim2.fromOffset(plotW - 33, plotH - 12)
            else
                t.TextXAlignment = Enum.TextXAlignment.Center
                t.Position = UDim2.fromOffset(px - 15, plotH - 12)
            end
        end
        title.Size = UDim2.fromOffset(width, 16)
        local fieldW = width - 112
        coordField.Size = UDim2.fromOffset(fieldW, 18)
        addButton.Position = UDim2.fromOffset(fieldW + 4, y0)
        removeButton.Position = UDim2.fromOffset(fieldW + 60, y0)
        modeField.Size = UDim2.fromOffset(width, 18)
        modeText.Size = UDim2.fromOffset(width - 24, 16)
        plus.Position = UDim2.fromOffset(width - 16, 0)
        draw(control.Value)
    end)
    return control
end
Section.Graph = Section.Curve

-- model preview (ViewportFrame) -------------------------------------------------
function Section:Preview(options)
    options = options or {}
    local w = self.Window
    local lp = Players.LocalPlayer
    local base = options.Flag or "preview"
    local height = options.Height or 240
    local row = self:_row(height)
    local box = frame(row, 0, 1, self:_fill(options), height - 4, Color3.fromRGB(17, 17, 17), 4)
    gradient(box, Color3.fromRGB(26, 26, 26), Color3.fromRGB(14, 14, 14))
    outline(box, Color3.fromRGB(8, 8, 8))
    local viewport = create("ViewportFrame", box, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
        Ambient = Color3.fromRGB(150, 150, 150), LightColor = Color3.fromRGB(220, 220, 220),
        LightDirection = Vector3.new(0.3, -0.5, 1), ZIndex = 5 })
    local cam = create("Camera", viewport, { FieldOfView = 30 })
    viewport.CurrentCamera = cam
    local worldModel = create("WorldModel", viewport)
    local floor = create("Folder", worldModel, { Name = "Floor" })
    local status = label(w, box, "", 0, math.floor(height / 2) - 10, 100, false, 7)
    status.TextXAlignment = Enum.TextXAlignment.Center; status.TextColor3 = C.Muted
    local note = label(w, box, "", 0, height - 24, 100, false, 7)
    note.TextXAlignment = Enum.TextXAlignment.Center; note.TextColor3 = C.Muted
    local hit = button(box, 0, 0, 1, 1, 9)
    hit.Size = UDim2.fromScale(1, 1)
    layout(w, function()
        local width = self:_fill(options)
        box.Size = UDim2.fromOffset(width, height - 4)
        status.Size = UDim2.fromOffset(width, 16)
        note.Size = UDim2.fromOffset(width, 16)
    end)

    local current, token, track = nil, 0, nil
    -- orbit camera: the real values (yaw/pitch/dist) glide towards the targets (ty/tp/td)
    local DEFAULT_PITCH = 0.12
    local orbit = { yaw = 0, pitch = DEFAULT_PITCH, dist = 10, ty = 0, tp = DEFAULT_PITCH, td = 10,
        center = Vector3.zero, base = 10 }
    local function applyCamera()
        local cp = math.cos(orbit.pitch)
        local offset = Vector3.new(math.sin(orbit.yaw) * cp, math.sin(orbit.pitch), -math.cos(orbit.yaw) * cp)
        cam.CFrame = CFrame.lookAt(orbit.center + offset * orbit.dist, orbit.center)
    end
    local function resetView()
        orbit.ty, orbit.tp, orbit.td = 0, DEFAULT_PITCH, orbit.base
    end
    local reload, playEmote
    local function setStatus(text) status.Text = text or "" end

    -- controls (same look as everything else, saved in configs)
    local modelControl = self:Dropdown({ Name = "model", Flag = base .. "_model", Items = { "player", "custom" },
        Default = options.Model or "player", Callback = function() reload() end })
    local nameControl = self:Textbox({ NoName = true, Flag = base .. "_name", Placeholder = "username or user id",
        Default = options.Name or (lp and lp.Name) or "", Callback = function()
            if modelControl.Value == "custom" then reload() end
        end })
    local emoteControl = self:Textbox({ NoName = true, Flag = base .. "_emote", Placeholder = "emote animation id",
        Default = options.Emote or "", Callback = function() playEmote() end })
    local speedControl = self:Slider({ Name = "emote speed", Flag = base .. "_speed", Min = 0.1, Max = 3, Step = 0.05,
        Default = 1, Format = function(v) return string.format("%.2fx", v) end,
        Callback = function(v) if track then pcall(function() track:AdjustSpeed(v) end) end end })
    local loopControl = self:Toggle({ Name = "loop emote", Flag = base .. "_loop", Default = true,
        Callback = function(v)
            if track then pcall(function() track.Looped = v end) end
            if v and not track then playEmote() end
        end })

    -- emotes ------------------------------------------------------------------
    local emoteToken, activeAnimator, manualStep = 0, nil, false
    local noteToken = 0
    local function setNote(text, seconds)
        noteToken = noteToken + 1
        local my = noteToken
        note.Text = text or ""
        if text and seconds then
            task.delay(seconds, function() if my == noteToken and not w._destroyed then note.Text = "" end end)
        end
    end
    local function stopEmote()
        emoteToken = emoteToken + 1
        manualStep = false
        if track then pcall(function() track:Stop(0); track:Destroy() end); track = nil end
    end
    -- loads the animation and waits until the engine actually has its data
    local function loadTrack(animator, animationId)
        local animation = create("Animation", nil, { AnimationId = animationId })
        local ok, loaded = pcall(function() return animator:LoadAnimation(animation) end)
        if not ok or not loaded then return nil end
        local waited = 0
        while loaded.Length <= 0 and waited < 2.5 do task.wait(0.1); waited = waited + 0.1 end
        if loaded.Length <= 0 then pcall(function() loaded:Destroy() end); return nil end
        return loaded
    end
    -- fallback for animations the client may not play by id: download the asset
    -- ourselves and register it for local playback
    local function registeredId(id)
        local ok, objects = pcall(function() return game:GetObjects("rbxassetid://" .. id) end)
        if not ok or type(objects) ~= "table" then return nil end
        for _, object in ipairs(objects) do
            local sequence = object:IsA("KeyframeSequence") and object or object:FindFirstChildWhichIsA("KeyframeSequence", true)
            if sequence then
                local okRegister, content = pcall(function()
                    return game:GetService("KeyframeSequenceProvider"):RegisterKeyframeSequence(sequence)
                end)
                if okRegister and content then
                    if typeof(content) == "string" then return content end
                    local okUri, uri = pcall(function() return content.Uri end)
                    return okUri and uri or tostring(content)
                end
            end
            local animation = object:IsA("Animation") and object or object:FindFirstChildWhichIsA("Animation", true)
            if animation and animation.AnimationId ~= "" then return animation.AnimationId end
        end
    end
    function playEmote()
        stopEmote()
        local my = emoteToken
        local id = tostring(emoteControl.Value or ""):match("%d+")
        local m = current
        local humanoid = m and m:FindFirstChildOfClass("Humanoid")
        if not id or not humanoid then setNote(nil); return end
        if humanoid.RigType == Enum.HumanoidRigType.R6 then
            setNote("emotes need an R15 rig", 4)
            return
        end
        setNote("loading emote...")
        task.spawn(function()
            local animator = humanoid:FindFirstChildOfClass("Animator") or create("Animator", humanoid)
            local loaded = loadTrack(animator, "rbxassetid://" .. id)
            if not loaded and my == emoteToken then
                local fallback = registeredId(id)
                if fallback and my == emoteToken then loaded = loadTrack(animator, fallback) end
            end
            if my ~= emoteToken or current ~= m then
                if loaded then pcall(function() loaded:Destroy() end) end
                return
            end
            if not loaded then
                setNote("emote failed to load (check the id)", 5)
                warn("[Clarity preview] emote " .. id .. " could not be loaded")
                return
            end
            track = loaded
            setNote(nil)
            pcall(function()
                track.Looped = loopControl.Value == true
                track.Priority = Enum.AnimationPriority.Action
                track:Play(0.1, 1, speedControl.Value)
            end)
            -- some clients do not advance animators that live inside a ViewportFrame:
            -- if the track does not move, step it ourselves
            task.wait(0.5)
            if my == emoteToken and track == loaded and loaded.IsPlaying and loaded.TimePosition == 0 then
                activeAnimator, manualStep = animator, true
            end
        end)
    end

    local function buildFloor(y)
        floor:ClearAllChildren()
        local range, step = 24, 2
        for d = -range, range, step do
            for _, along in ipairs({ true, false }) do
                local axis = d == 0
                local color = Color3.fromRGB(52, 52, 52)
                if axis then color = along and Color3.fromRGB(104, 52, 52) or Color3.fromRGB(52, 72, 112) end
                create("Part", floor, { Anchored = true, CanCollide = false, CanTouch = false, CastShadow = false,
                    Material = Enum.Material.SmoothPlastic, Color = color,
                    Transparency = axis and 0.25 or math.clamp(0.1 + 0.85 * math.abs(d) / range, 0, 0.95),
                    Size = along and Vector3.new(range * 2, 0.05, 0.05) or Vector3.new(0.05, 0.05, range * 2),
                    Position = along and Vector3.new(0, y, d) or Vector3.new(d, y, 0) })
            end
        end
    end
    local function frameCamera(m)
        local cf, size = m:GetBoundingBox()
        local tall = math.max(size.Y, 4)
        orbit.center = cf.Position
        orbit.base = tall * 0.5 / math.tan(math.rad(cam.FieldOfView / 2)) * 1.3 + size.Z / 2
        resetView()
        orbit.yaw, orbit.pitch, orbit.dist = orbit.ty, orbit.tp, orbit.td
        applyCamera()
        buildFloor(cf.Position.Y - size.Y / 2)
    end
    local function mount(m)
        for _, d in ipairs(m:GetDescendants()) do
            if d:IsA("LuaSourceContainer") then d:Destroy() end
        end
        local humanoid = m:FindFirstChildOfClass("Humanoid")
        if humanoid then
            pcall(function()
                humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
                humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
            end)
        end
        local root = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
        if root then m.PrimaryPart = root; root.Anchored = true end
        m.Parent = worldModel
        m:PivotTo(CFrame.new())
        current = m
        frameCamera(m)
        playEmote()
    end
    local function clearModel()
        stopEmote()
        if current then current:Destroy(); current = nil end
    end
    function reload()
        token = token + 1
        local my = token
        clearModel()
        setStatus("loading...")
        task.spawn(function()
            local ok, result = pcall(function()
                if modelControl.Value == "player" then
                    local char = lp.Character or lp.CharacterAdded:Wait()
                    char.Archivable = true
                    for _, d in ipairs(char:GetDescendants()) do pcall(function() d.Archivable = true end) end
                    return assert(char:Clone(), "character can't be cloned")
                end
                local text = tostring(nameControl.Value):match("^%s*(.-)%s*$")
                assert(text ~= "", "enter a username or user id")
                local userId = tonumber(text) or Players:GetUserIdFromNameAsync(text)
                local description = Players:GetHumanoidDescriptionFromUserId(userId)
                return Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
            end)
            if w._destroyed or my ~= token then
                if ok and typeof(result) == "Instance" then result:Destroy() end
                return
            end
            if not ok then
                setStatus("failed to load")
                warn("[Clarity preview] " .. tostring(result))
                return
            end
            setStatus("")
            mount(result)
        end)
    end

    -- drag: orbit horizontally + vertically, wheel: zoom, right click: reset view
    local last
    beginDrag(w, hit, function(pos)
        if last then
            orbit.ty = orbit.ty + (pos.X - last.X) * 0.012
            orbit.tp = math.clamp(orbit.tp + (pos.Y - last.Y) * 0.01, -0.3, 1.45)
        end
        last = pos
    end, false, function()
        last = nil
        return function() last = nil end
    end)
    local function zoom(factor)
        orbit.td = math.clamp(orbit.td * factor, orbit.base * 0.35, orbit.base * 2.2)
    end
    -- the page is a ScrollingFrame: freeze it while the cursor is over the preview so the
    -- mouse wheel only zooms
    local frozen = {}
    local function unfreeze()
        for _, scroller in ipairs(frozen) do
            if scroller.Parent then scroller.ScrollingEnabled = true end
        end
        table.clear(frozen)
    end
    local function freeze()
        unfreeze()
        local scroller = hit:FindFirstAncestorOfClass("ScrollingFrame")
        while scroller do
            if scroller.ScrollingEnabled then
                scroller.ScrollingEnabled = false
                table.insert(frozen, scroller)
            end
            scroller = scroller:FindFirstAncestorOfClass("ScrollingFrame")
        end
    end
    local function shown()
        local object = hit
        while object and object:IsA("GuiObject") do
            if not object.Visible then return false end
            object = object.Parent
        end
        return true
    end
    connect(w, hit.MouseEnter, freeze)
    connect(w, hit.MouseLeave, unfreeze)
    connect(w, hit.MouseWheelForward, function() zoom(0.9) end)
    connect(w, hit.MouseWheelBackward, function() zoom(1 / 0.9) end)
    connect(w, hit.MouseButton2Click, resetView)
    connect(w, RunService.RenderStepped, function(dt)
        -- safety: never leave the page frozen if the preview got hidden under the cursor
        if #frozen > 0 and not (w.Visible and shown()) then unfreeze() end
        if manualStep and activeAnimator and track and track.IsPlaying then
            pcall(function() activeAnimator:StepAnimations(dt) end)
        end
    end)
    -- smoothing (frame-rate independent)
    connect(w, RunService.RenderStepped, function(dt)
        if not current or not w.Visible then return end
        local dy, dp, dd = orbit.ty - orbit.yaw, orbit.tp - orbit.pitch, orbit.td - orbit.dist
        if math.abs(dy) + math.abs(dp) + math.abs(dd) < 1e-4 then return end
        local a = 1 - math.exp(-dt * 14)
        orbit.yaw = orbit.yaw + dy * a
        orbit.pitch = orbit.pitch + dp * a
        orbit.dist = orbit.dist + dd * a
        applyCamera()
    end)
    if lp then
        connect(w, lp.CharacterAdded, function()
            if modelControl.Value == "player" then task.wait(1); reload() end
        end)
    end

    local preview = { Viewport = viewport, Model = modelControl, Name = nameControl, Emote = emoteControl,
        Speed = speedControl, Loop = loopControl }
    function preview:Refresh() reload() end
    function preview:SetView(yaw, pitch)
        orbit.ty = yaw or orbit.ty
        orbit.tp = math.clamp(pitch or orbit.tp, -0.3, 1.45)
    end
    function preview:ResetView() resetView() end
    function preview:PlayEmote(id) emoteControl:Set(tostring(id), true); playEmote() end
    function preview:StopEmote() stopEmote() end
    reload()
    return preview
end


function Window:ExportConfig()
    local values = {}
    for id, control in pairs(self._controls) do
        if not control.NoSave then
        local value = control:Get()
        if control.Kind == "color" then value = { R = value.Color.R, G = value.Color.G, B = value.Color.B, Alpha = value.Alpha } end
        values[id] = { Kind = control.Kind, Value = value }
        end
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
function Window:ListConfigs()
    local out = {}
    if type(listfiles) ~= "function" then return out end
    local ok, files = pcall(listfiles, "clarity-ui/configs")
    if not ok or type(files) ~= "table" then return out end
    for _, f in ipairs(files) do
        local name = tostring(f):match("([^/\\]+)%.json$")
        if name then table.insert(out, name) end
    end
    table.sort(out)
    return out
end
function Window:DeleteConfig(name)
    local path = configPath(name)
    assert(type(delfile) == "function", "Executor delfile unavailable")
    if type(isfile) == "function" and not isfile(path) then return false, "Config not found" end
    delfile(path)
    return true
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
local assets = Library.LoadAssets()
for _, message in ipairs(assets.Errors) do warn("[Clarity assets] " .. message) end

local env = type(getgenv) == "function" and getgenv() or _G
if env.ClarityDemo then env.ClarityDemo:Destroy() end
local window = Library:CreateWindow({ Title = "clarity", TitleSuffix = ".wtf", Assets = assets, TextSize = 12,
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
local settingsTab = window:Tab("settings")

local general = aimbot:Section({ Name = "general", Side = "left", Height = 240 })
general:Toggle({ Name = "enable aimbot", Flag = "aim_enabled" })
general:Toggle({ Name = "silent aim", Flag = "silent_aim" })
general:Toggle({ Name = "backtrack", Flag = "backtrack" })
general:Toggle({ Name = "zeus bug", Flag = "zeus" }):Keybind({ Flag = "zeus_key" })
general:Toggle({ Name = "auto pistol", Flag = "auto_pistol" })

local trigger = aimbot:Section({ Name = "triggerbot", Side = "left", Height = 242 })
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

local esp = visuals:Section({ Name = "players", Side = "left", Height = 640 })
local enabled = esp:Toggle({ Name = "Enabled", Flag = "esp_enabled", Default = false })
enabled:Keybind({ Flag = "esp_bind", Key = "None", Mode = "toggle",
    OnActive = function(active) enabled:Set(active) end })
esp:Toggle({ Name = "Name", Flag = "esp_name", Default = true })
esp:Toggle({ Name = "Skeleton", Flag = "esp_skeleton" })
esp:Toggle({ Name = "Weapon", Flag = "esp_weapon" })
esp:Toggle({ Name = "Weapon Icon", Flag = "esp_weapon_icon" })
esp:Toggle({ Name = "Ammo bar", Flag = "esp_ammo_bar" })
esp:Dropdown({ Name = "Ammo bar type", Flag = "esp_ammo_bar_type",
    Items = { "static", "dynamic", "gradient" }, Default = "static" })
esp:Toggle({ Name = "Ammo text", Flag = "esp_ammo_text" })
esp:Toggle({ Name = "Box", Flag = "esp_box", Default = true })
local boxType = esp:Dropdown({ Name = "Box type", Flag = "esp_box_type",
    Items = { "box", "corner" }, Default = "box" })
esp:Dropdown({ Name = "Box sizing", Flag = "esp_box_sizing",
    Items = { "bounding", "static" }, Default = "bounding" })
esp:Toggle({ Name = "Box fill", Flag = "esp_box_fill" })
esp:Toggle({ Name = "Box glow", Flag = "esp_box_glow" })
local cornerY = esp._y
esp:Slider({ Name = "Corner Size", Flag = "esp_corner_size", Min = 10, Max = 50,
    Default = 25, Suffix = "%" })
local cornerRow
for _, child in ipairs(esp.Frame:GetChildren()) do
    if child:IsA("Frame") and child.Position.Y.Offset == cornerY then cornerRow = child end
end
local laterRows = {}
local function cornerVisibility()
    local shown = boxType:Get() == "corner"
    if cornerRow then cornerRow.Visible = shown end
    for _, item in ipairs(laterRows) do
        item.Row.Position = UDim2.fromOffset(item.X, item.Y - (shown and 0 or 23))
    end
end
boxType.Callback = cornerVisibility
esp:Toggle({ Name = "Health Bar", Flag = "esp_health_bar" })
esp:Dropdown({ Name = "Health bar type", Flag = "esp_health_bar_type",
    Items = { "static", "dynamic", "gradient" }, Default = "dynamic" })
esp:Toggle({ Name = "Health Text", Flag = "esp_health_text", Default = true })
for _, child in ipairs(esp.Frame:GetChildren()) do
    if child:IsA("Frame") and child.Position.Y.Offset > cornerY then
        table.insert(laterRows, { Row = child, X = child.Position.X.Offset, Y = child.Position.Y.Offset })
    end
end
cornerVisibility()
local previewSection = visuals:Section({ Name = "preview", Side = "right", Height = 285 })
-- Clarity ESP: one painter is used for both live players and the preview.
local EspPlayers = game:GetService("Players")
local EspRun = game:GetService("RunService")
local EspCamera = workspace.CurrentCamera
local EspSmallFont = Enum.Font.Code
local EspSmallFace
do
    local ok, face = pcall(function()
        local path = "clarity-ui/assets/smallest_pixel-7.ttf"
        local family = "clarity-ui/assets/smallest_pixel.font"
        if type(writefile) ~= "function" or type(getcustomasset or getsynasset) ~= "function" then return end
        local asset = getcustomasset or getsynasset
        if type(makefolder) == "function" then pcall(makefolder, "clarity-ui"); pcall(makefolder, "clarity-ui/assets") end
        if not isfile or not isfile(path) then
            writefile(path, game:HttpGet("https://raw.githubusercontent.com/i77lhm/storage/main/fonts/smallest_pixel-7.ttf"))
        end
        writefile(family, game:GetService("HttpService"):JSONEncode({name="Clarity Smallest Pixel",faces={
            {name="Regular",weight=400,style="normal",assetId=asset(path)}
        }}))
        return Font.new(asset(family))
    end)
    if ok then EspSmallFace = face end
end
local function ui(class,parent,props)
    local o=Instance.new(class)
    if o:IsA("GuiObject") then o.BorderSizePixel=0 end
    for k,v in pairs(props or {}) do o[k]=v end
    o.Parent=parent
    return o
end
local function line(parent,x1,y1,x2,y2,color,thick,z)
    local dx,dy=x2-x1,y2-y1
    local len=math.sqrt(dx*dx+dy*dy)
    if len<0.5 then return end
    ui("Frame",parent,{Position=UDim2.fromOffset((x1+x2)/2,(y1+y2)/2),
        AnchorPoint=Vector2.new(0.5,0.5),Size=UDim2.fromOffset(len,thick or 1),
        Rotation=math.deg(math.atan2(dy,dx)),BackgroundColor3=color,ZIndex=z or 3})
end
local function smallText(parent,text,x,y,width,align,z)
    local t=ui("TextLabel",parent,{BackgroundTransparency=1,Position=UDim2.fromOffset(x,y),
        Size=UDim2.fromOffset(width,10),Text=tostring(text),TextColor3=Color3.new(1,1,1),
        TextSize=7,Font=EspSmallFont,TextXAlignment=align or Enum.TextXAlignment.Center,
        TextStrokeColor3=Color3.new(0,0,0),TextStrokeTransparency=0,ZIndex=z or 5})
    if EspSmallFace then t.FontFace=EspSmallFace end
    return t
end
local function paintEsp(parent,size,data,preview)
    local f=window.Flags
    local W,H=size.X,size.Y
    local boxColor=Color3.fromRGB(235,235,235)
    local function stroke(x1,y1,x2,y2,color,thick)
        line(parent,x1,y1,x2,y2,Color3.new(0,0,0),(thick or 1)+2,3)
        line(parent,x1,y1,x2,y2,color,thick or 1,4)
    end
    if f.esp_box_fill then
        ui("Frame",parent,{Size=UDim2.fromOffset(W,H),BackgroundColor3=boxColor,
            BackgroundTransparency=0.84,ZIndex=1})
    end
    if f.esp_box_glow then
        for pad=4,12,4 do
            local glow=ui("Frame",parent,{Position=UDim2.fromOffset(-pad,-pad),
                Size=UDim2.fromOffset(W+pad*2,H+pad*2),BackgroundTransparency=1,ZIndex=1})
            ui("UIStroke",glow,{Color=boxColor,Thickness=pad,Transparency=0.88})
        end
    end
    if f.esp_box then
        if f.esp_box_type=="corner" then
            local n=math.floor(math.min(W,H)*(f.esp_corner_size or 25)/100)
            for _,p in ipairs({{0,0,1,1},{W,0,-1,1},{0,H,1,-1},{W,H,-1,-1}}) do
                stroke(p[1],p[2],p[1]+p[3]*n,p[2],boxColor,1)
                stroke(p[1],p[2],p[1],p[2]+p[4]*n,boxColor,1)
            end
        else
            stroke(0,0,W,0,boxColor,1);stroke(W,0,W,H,boxColor,1)
            stroke(W,H,0,H,boxColor,1);stroke(0,H,0,0,boxColor,1)
        end
    end
    if f.esp_skeleton then
        local c=Color3.fromRGB(225,225,225)
        local pts=data.Joints or {head={W*.5,H*.12},neck={W*.5,H*.23},hip={W*.5,H*.56},
            ls={W*.27,H*.27},rs={W*.73,H*.27},le={W*.18,H*.43},re={W*.82,H*.43},
            lh={W*.15,H*.59},rh={W*.85,H*.59},lk={W*.38,H*.76},rk={W*.62,H*.76},
            lf={W*.35,H*.96},rf={W*.65,H*.96}}
        for _,pair in ipairs({{"head","neck"},{"neck","ls"},{"neck","rs"},{"neck","hip"},
            {"ls","le"},{"le","lh"},{"rs","re"},{"re","rh"},
            {"hip","lk"},{"lk","lf"},{"hip","rk"},{"rk","rf"}}) do
            local a,b=pts[pair[1]],pts[pair[2]]
            if a and b then stroke(a[1],a[2],b[1],b[2],c,1) end
        end
    end
    if f.esp_name then
        local name=ui("TextLabel",parent,{Position=UDim2.fromOffset(-35,-19),Size=UDim2.fromOffset(W+70,15),
            BackgroundTransparency=1,Text=data.Name or "Player",TextSize=12,Font=Enum.Font.ArialBold,
            TextColor3=Color3.new(1,1,1),TextXAlignment=Enum.TextXAlignment.Center,ZIndex=6})
        if window.BoldFont then name.FontFace=window.BoldFont end
        local shadow=name:Clone();shadow.Name="NameShadow";shadow.TextColor3=Color3.new(0,0,0)
        shadow.Position=UDim2.fromOffset(-34,-18);shadow.ZIndex=5;shadow.Parent=parent
    end
    local bottom=H+4
    if f.esp_weapon and (preview or data.Weapon~="") then smallText(parent,data.Weapon or "weapon",-22,bottom,W+44);bottom=bottom+11 end
    if f.esp_weapon_icon then
        local texture=data.Icon
        if texture and texture~="" then
            local icon=ui("ImageLabel",parent,{Image=texture,BackgroundTransparency=1,
                Position=UDim2.fromOffset(W/2-8,bottom),Size=UDim2.fromOffset(16,16),ZIndex=6})
            local shadow=icon:Clone();shadow.Name="WeaponIconShadow";shadow.ImageColor3=Color3.new(0,0,0)
            shadow.ImageTransparency=0.45;shadow.Position=UDim2.fromOffset(W/2-7,bottom+1)
            shadow.ZIndex=5;shadow.Parent=parent
        elseif preview then
            ui("Frame",parent,{Position=UDim2.fromOffset(W/2-7,bottom+3),
                Size=UDim2.fromOffset(14,7),BackgroundColor3=Color3.fromRGB(210,210,210),ZIndex=6})
        end
        bottom=bottom+17
    end
    local hasAmmo=preview or (type(data.Ammo)=="number" and type(data.MaxAmmo)=="number" and data.MaxAmmo>0)
    local ammo=hasAmmo and math.clamp((data.Ammo or 18)/math.max(data.MaxAmmo or 30,1),0,1) or 0
    if f.esp_ammo_bar and hasAmmo then
        local bar=ui("Frame",parent,{Position=UDim2.fromOffset(0,bottom),Size=UDim2.fromOffset(W,3),
            BackgroundColor3=Color3.fromRGB(20,20,20),ZIndex=3})
        local fill=ui("Frame",bar,{Size=UDim2.new(ammo,0,1,0),
            BackgroundColor3=Color3.fromRGB(80,170,255),ZIndex=4})
        if f.esp_ammo_bar_type=="gradient" then
            fill.BackgroundColor3=Color3.new(1,1,1)
            ui("UIGradient",fill,{Color=ColorSequence.new(Color3.fromRGB(40,110,220),Color3.fromRGB(110,210,255))})
        elseif f.esp_ammo_bar_type=="dynamic" then fill.BackgroundColor3=Color3.fromRGB(255*(1-ammo),155+100*ammo,80) end
        bottom=bottom+5
    end
    if f.esp_ammo_text and hasAmmo then smallText(parent,tostring(math.floor(data.Ammo or 18)),W-28,bottom,28,Enum.TextXAlignment.Right);bottom=bottom+10 end
    if f.esp_health_bar then
        local hp=math.clamp((data.Health or 75)/math.max(data.MaxHealth or 100,1),0,1)
        local bg=ui("Frame",parent,{Position=UDim2.fromOffset(-6,0),Size=UDim2.fromOffset(3,H),
            BackgroundColor3=Color3.fromRGB(15,15,15),ZIndex=3})
        local bar=ui("Frame",bg,{Position=UDim2.new(0,0,1-hp,0),Size=UDim2.new(1,0,hp,0),
            BackgroundColor3=f.esp_health_bar_type=="static" and Color3.fromRGB(65,220,80)
                or Color3.fromRGB(255*(1-hp),255*hp,35),ZIndex=4})
        if f.esp_health_bar_type=="gradient" then
            bar.BackgroundColor3=Color3.new(1,1,1)
            ui("UIGradient",bar,{Color=ColorSequence.new(Color3.fromRGB(240,65,55),Color3.fromRGB(65,220,80)),Rotation=90})
        end
        if f.esp_health_text then smallText(parent,math.floor(data.Health or 75),-30,math.max(0,H*(1-hp)-5),22,Enum.TextXAlignment.Right) end
    elseif f.esp_health_text then smallText(parent,math.floor(data.Health or 75),-25,0,22,Enum.TextXAlignment.Right) end
end
local function newEspBox(parent,position,size,data,preview)
    local holder=ui("Frame",parent,{Position=UDim2.fromOffset(position.X,position.Y),
        Size=UDim2.fromOffset(size.X,size.Y),BackgroundTransparency=1,ZIndex=2})
    paintEsp(holder,size,data,preview)
    return holder
end
local espOverlay=ui("ScreenGui",window.Gui.Parent,{Name="ClarityESP",ResetOnSpawn=false,
    IgnoreGuiInset=true,DisplayOrder=window.Gui.DisplayOrder-1,ZIndexBehavior=Enum.ZIndexBehavior.Global})
local previewRow=previewSection:_row(260)
local previewCanvas=ui("Frame",previewRow,{Size=UDim2.fromOffset(200,250),
    BackgroundColor3=Color3.fromRGB(18,18,18),ZIndex=3})
local function refreshPreview()
    if not previewCanvas.Parent then return end
    previewCanvas:ClearAllChildren()
    local width=previewCanvas.AbsoluteSize.X
    if width<1 then width=200 end
    local W,H=math.min(window.Flags.esp_box_sizing=="static" and 72 or 85,width*.34),155
    newEspBox(previewCanvas,Vector2.new(math.floor((width-W)/2),36),Vector2.new(W,H),
        {Name="Preview",Weapon="weapon",Ammo=18,MaxAmmo=30,Health=75,MaxHealth=100},true)
end
previewSection.Window._layouts[#previewSection.Window._layouts+1]=function()
    previewCanvas.Size=UDim2.fromOffset(math.max(170,previewSection:Width()-4),250)
    refreshPreview()
end
previewCanvas.Size=UDim2.fromOffset(math.max(170,previewSection:Width()-4),250)
local espTimer=0
local espConnection=EspRun.RenderStepped:Connect(function(dt)
    espTimer=espTimer+dt
    if espTimer<1/20 then return end
    espTimer=0
    refreshPreview()
    espOverlay:ClearAllChildren()
    if not window.Flags.esp_enabled then return end
    local camera=workspace.CurrentCamera
    if not camera then return end
    for _,player in ipairs(EspPlayers:GetPlayers()) do
        if player~=EspPlayers.LocalPlayer then
            local character=player.Character
            local humanoid=character and character:FindFirstChildOfClass("Humanoid")
            if humanoid and humanoid.Health>0 then
                local ok,cf,extent=pcall(function() return character:GetBoundingBox() end)
                if ok then
                    local minX,minY,maxX,maxY=math.huge,math.huge,-math.huge,-math.huge
                    local visible=false
                    local sx,sy,sz=extent.X/2,extent.Y/2,extent.Z/2
                    for _,x in ipairs({-sx,sx}) do for _,y in ipairs({-sy,sy}) do for _,z in ipairs({-sz,sz}) do
                        local p,on=camera:WorldToViewportPoint((cf*CFrame.new(x,y,z)).Position)
                        if p.Z>0 then minX=math.min(minX,p.X);minY=math.min(minY,p.Y)
                            maxX=math.max(maxX,p.X);maxY=math.max(maxY,p.Y);visible=visible or on end
                    end end end
                    if visible and maxX>minX and maxY>minY then
                        local bw,bh=maxX-minX,maxY-minY
                        if window.Flags.esp_box_sizing=="static" then
                            local cx,cy=(minX+maxX)/2,(minY+maxY)/2
                            bw,bh=80,160;minX,minY=cx-40,cy-80
                        end
                        local tool=character:FindFirstChildOfClass("Tool")
                        local ammo=tool and (tool:GetAttribute("Ammo") or tool:FindFirstChild("Ammo"))
                        if typeof(ammo)=="Instance" then ammo=ammo.Value end
                        local maxAmmo=tool and (tool:GetAttribute("MaxAmmo") or tool:FindFirstChild("MaxAmmo"))
                        if typeof(maxAmmo)=="Instance" then maxAmmo=maxAmmo.Value end
                        local joints={}
                        local names={head="Head",neck="UpperTorso",hip="LowerTorso",
                            ls="LeftUpperArm",rs="RightUpperArm",le="LeftLowerArm",re="RightLowerArm",
                            lh="LeftHand",rh="RightHand",lk="LeftUpperLeg",rk="RightUpperLeg",
                            lf="LeftFoot",rf="RightFoot"}
                        for key,partName in pairs(names) do
                            local part=character:FindFirstChild(partName)
                            if part then
                                local p=camera:WorldToViewportPoint(part.Position)
                                if p.Z>0 then joints[key]={p.X-minX,p.Y-minY} end
                            end
                        end
                        local r6={ls="Left Arm",rs="Right Arm",le="Left Arm",re="Right Arm",
                            lh="Left Arm",rh="Right Arm",lk="Left Leg",rk="Right Leg",
                            lf="Left Leg",rf="Right Leg"}
                        for key,partName in pairs(r6) do
                            if not joints[key] then
                                local part=character:FindFirstChild(partName)
                                if part then
                                    local p=camera:WorldToViewportPoint(part.Position)
                                    if p.Z>0 then joints[key]={p.X-minX,p.Y-minY} end
                                end
                            end
                        end
                        if not joints.neck then
                            local torso=character:FindFirstChild("Torso")
                            if torso then
                                local p=camera:WorldToViewportPoint(torso.Position)
                                joints.neck={p.X-minX,p.Y-minY};joints.hip=joints.neck
                            end
                        end
                        newEspBox(espOverlay,Vector2.new(minX,minY),Vector2.new(bw,bh),{
                            Name=player.DisplayName or player.Name,Weapon=tool and tool.Name or "",
                            Icon=tool and tool.TextureId or "",Ammo=tonumber(ammo),MaxAmmo=tonumber(maxAmmo),
                            Health=humanoid.Health,MaxHealth=humanoid.MaxHealth,Joints=joints},false)
                    end
                end
            end
        end
    end
end)
window.Gui.Destroying:Connect(function()
    espConnection:Disconnect();espOverlay:Destroy()
end)

local world = visuals:Section({ Name = "world", Side = "right", Height = 492 })
world:Toggle({ Name = "enabled", Flag = "world_enabled" })
world:Colorpicker({ Name = "tint", Flag = "world_tint", Default = Color3.fromRGB(0, 211, 159) })
world:Slider({ Name = "brightness", Flag = "brightness", Min = 0, Max = 100, Default = 50, Suffix = "%" })

local other = misc:Section({ Name = "general", Height = 492 })
other:Toggle({ Name = "watermark", Flag = "watermark", Default = true })
other:Keybind({ Name = "example bind", Flag = "demo_bind", Key = "MouseButton3", Mode = "toggle",
    OnActive = function(active) print("[Clarity] example bind:", active) end })
-- settings tab: config system
local cfg = settingsTab:Section({ Name = "config", Side = "left", Height = 236 })
local nameBox
local cfgList = cfg:Dropdown({ Name = "configs", Flag = "cfg_list", NoSave = true, Items = { "none" }, Empty = "none",
    Callback = function(v) if nameBox and v ~= "none" then nameBox:Set(v, true) end end })
nameBox = cfg:Textbox({ Name = "config name", Flag = "cfg_name", NoSave = true, Default = "default", MaxLength = 32 })
local status = cfg:Label("ready")
local function refresh() cfgList:SetItems(window:ListConfigs()) end
local function selected()
    local v = cfgList:Get()
    return v ~= "none" and v or nil
end
local function report(okText, fn)
    local ok, result, err = pcall(fn)
    if ok and result ~= false then status.Text = okText
    else
        status.Text = "error (see console)"
        warn("[Clarity config] " .. tostring(ok and err or result))
    end
end
cfg:Button({ Name = "load", Callback = function()
    local name = selected(); if not name then status.Text = "select a config"; return end
    report("loaded " .. name, function() return window:LoadConfig(name) end)
end })
cfg:Button({ Name = "save", Callback = function()
    local name = selected(); if not name then status.Text = "select a config"; return end
    report("saved " .. name, function() return window:SaveConfig(name) end)
end })
cfg:Button({ Name = "create", Callback = function()
    local name = nameBox:Get()
    report("created " .. name, function()
        window:SaveConfig(name); refresh(); cfgList:Set(name, true); return true
    end)
end })
cfg:Button({ Name = "delete", Callback = function()
    local name = selected(); if not name then status.Text = "select a config"; return end
    report("deleted " .. name, function() local ok, err = window:DeleteConfig(name); refresh(); return ok, err end)
end })
cfg:Button({ Name = "refresh", Callback = function() refresh(); status.Text = "list updated" end })
refresh()

local theme = settingsTab:Section({ Name = "theme", Side = "right", Height = 196 })
local themeItems = {}
local function themed(control, default)
    table.insert(themeItems, { control = control, default = default })
    return control
end
local ACCENT, BG = Color3.fromRGB(0, 211, 159), Color3.fromRGB(19, 19, 19)
local T1, T2 = Color3.fromRGB(150, 255, 90), Color3.fromRGB(0, 225, 205)
themed(theme:Colorpicker({ Name = "accent", Flag = "ui_accent", Default = ACCENT,
    Callback = function(v) window:SetAccent(v.Color) end }), ACCENT)
themed(theme:Colorpicker({ Name = "background", Flag = "ui_background", Default = BG,
    Callback = function(v) window:SetBackground(v.Color) end }), BG)
themed(theme:Colorpicker({ Name = "title color 1", Flag = "ui_title1", Default = T1,
    Callback = function(v) window.TitleColor1 = v.Color end }), T1)
themed(theme:Colorpicker({ Name = "title color 2", Flag = "ui_title2", Default = T2,
    Callback = function(v) window.TitleColor2 = v.Color end }), T2)
themed(theme:Toggle({ Name = "animated title", Flag = "ui_title_anim", Default = true,
    Callback = function(v) window.TitleAnimate = v end }), true)
themed(theme:Toggle({ Name = "text shadow", Flag = "ui_shadow", Default = true,
    Callback = function(v) window:SetTextShadow(v) end }), true)
themed(theme:Slider({ Name = "window opacity", Flag = "ui_opacity", Min = 0, Max = 60, Default = 0, Suffix = "%",
    Callback = function(v) window:SetOpacity(v / 100) end }), 0)
themed(theme:Keybind({ Name = "menu key", Flag = "ui_menukey", Key = "Insert", Mode = "on hotkey",
    Callback = function(v)
        local ok, code = pcall(function() return Enum.KeyCode[v.Key] end)
        -- never accept "None": the menu could not be reopened
        if ok and code and code ~= Enum.KeyCode.None then window.ToggleKey = code end
    end }), { Key = "Insert", Mode = "on hotkey" })
theme:Button({ Name = "reset theme", Callback = function()
    for _, item in ipairs(themeItems) do item.control:Set(item.default) end
    status.Text = "theme reset"
end })

local menu = settingsTab:Section({ Name = "menu", Side = "right", Height = 150 })
menu:Button({ Name = "copy config", Callback = function()
    if type(setclipboard) == "function" then setclipboard(window:ExportConfig()); status.Text = "copied"
    else status.Text = "clipboard unavailable" end
end })
menu:Button({ Name = "import from clipboard", Callback = function()
    if type(getclipboard) ~= "function" then status.Text = "clipboard unavailable"; return end
    local ok, err = window:ImportConfig(getclipboard())
    status.Text = ok and "imported" or "error (see console)"
    if not ok then warn("[Clarity config] " .. tostring(err)) end
end })
menu:Space(8)
menu:Button({ Name = "unload", Callback = function() window:Destroy(); env.ClarityDemo = nil end })

local cosmetic = skins:Section({ Name = "appearance", Height = 492 })
cosmetic:Dropdown({ Name = "preset", Flag = "skin_preset", Items = { "default", "classic", "custom" } })
cosmetic:Colorpicker({ Name = "color", Flag = "skin_color", Default = Color3.fromRGB(0, 211, 159) })
local demo = demos:Section({ Name = "demos", Height = 492 })
demo:Textbox({ Name = "name", Flag = "demo_name", Default = "example" })
demo:Curve({ Name = "graph", Flag = "demo_curve" })
demo:Button({ Name = "print current values", Callback = function() print(window:ExportConfig()) end })
local playerSettings = players:Section({ Name = "players", Height = 492 })
playerSettings:Dropdown({ Name = "selection", Flag = "player_selection", Items = { "local player", "all players" } })
playerSettings:Toggle({ Name = "highlight selection", Flag = "highlight_selection" })

return window
