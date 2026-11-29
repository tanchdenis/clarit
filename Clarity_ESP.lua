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

    control.Holder = holder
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
    function preview:GetModel() return current end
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
esp:Toggle({ Name = "Name", Flag = "esp_name", Default = true }):Colorbox({ Flag = "esp_name_color", Default = Color3.fromRGB(255,255,255), Alpha = 0.35 })
esp:Toggle({ Name = "Skeleton", Flag = "esp_skeleton" }):Colorbox({ Flag = "esp_skeleton_color", Default = Color3.fromRGB(255,255,255), Alpha = 1 })
esp:Toggle({ Name = "Weapon", Flag = "esp_weapon" }):Colorbox({ Flag = "esp_weapon_color", Default = Color3.fromRGB(255,255,255), Alpha = 0.35 })
esp:Toggle({ Name = "Weapon Icon", Flag = "esp_weapon_icon" }):Colorbox({ Flag = "esp_weapon_icon_color", Default = Color3.fromRGB(255,255,255), Alpha = 1 })
esp:Toggle({ Name = "Distance", Flag = "esp_distance" }):Colorbox({ Flag = "esp_distance_color", Default = Color3.new(1,1,1), Alpha = 0.35 })
local ammoToggle = esp:Toggle({ Name = "Ammo bar", Flag = "esp_ammo_bar" })
local ammoType = esp:Dropdown({ Name = "Ammo bar type", Flag = "esp_ammo_bar_type",
    Items = { "static", "dynamic", "gradient" }, Default = "static" })
esp:Toggle({ Name = "Ammo text", Flag = "esp_ammo_text" }):Colorbox({ Flag = "esp_ammo_text_color", Default = Color3.fromRGB(255,255,255), Alpha = 0.35 })
esp:Toggle({ Name = "Box", Flag = "esp_box", Default = true }):Colorbox({ Flag = "esp_box_color", Default = Color3.fromRGB(255,255,255), Alpha = 1 })
local boxType = esp:Dropdown({ Name = "Box type", Flag = "esp_box_type",
    Items = { "box", "corner" }, Default = "box" })
esp:Dropdown({ Name = "Box sizing", Flag = "esp_box_sizing",
    Items = { "bounding", "static" }, Default = "bounding" })
esp:Toggle({ Name = "Box fill", Flag = "esp_box_fill" }):Colorbox({ Flag = "esp_box_fill_color", Default = Color3.fromRGB(80,170,255), Alpha = 0.25 })
esp:Toggle({ Name = "Box glow", Flag = "esp_box_glow" }):Colorbox({ Flag = "esp_box_glow_color", Default = Color3.fromRGB(255,255,255), Alpha = 0.2 })
local cornerY = esp._y
esp:Slider({ Name = "Corner Size", Flag = "esp_corner_size", Min = 10, Max = 40,
    Default = 24, Suffix = "%" })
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
local healthToggle = esp:Toggle({ Name = "Health Bar", Flag = "esp_health_bar" })
local healthType = esp:Dropdown({ Name = "Health bar type", Flag = "esp_health_bar_type",
    Items = { "static", "dynamic", "gradient" }, Default = "dynamic" })
esp:Toggle({ Name = "Health Text", Flag = "esp_health_text", Default = true }):Colorbox({ Flag = "esp_health_text_color", Default = Color3.fromRGB(255,255,255), Alpha = 0.35 })
for _, child in ipairs(esp.Frame:GetChildren()) do
    if child:IsA("Frame") and child.Position.Y.Offset > cornerY then
        table.insert(laterRows, { Row = child, X = child.Position.X.Offset, Y = child.Position.Y.Offset })
    end
end
cornerVisibility()
local previewSection = visuals:Section({ Name = "preview", Side = "right", Height = 392 })

-- Three swatches share the toggle row; no extra toggles or rows.
local function barColors(toggle, typeControl, prefix, fullColor)
    local colors={}
    for i,color in ipairs({fullColor,Color3.fromRGB(255,200,0),Color3.fromRGB(255,70,70)}) do
        colors[i]=toggle:Colorbox({Flag=prefix..'_color'..i,Default=color})
    end
    local function refresh()
        local three=typeControl.Value~='static'
        for i,c in ipairs(colors) do c.Holder.Visible=three or i==1 end
        local info=window._rowInfo[toggle.Row]
        local width=three and 78 or 26
        info.Reserved=width
        info.Hit.Size=UDim2.new(1,-width,0,17)
        info.Label.Size=UDim2.new(1,-width-15,0,16)
    end
    typeControl.Callback=refresh
    refresh()
end
barColors(ammoToggle,ammoType,'esp_ammo',Color3.fromRGB(80,170,255))
barColors(healthToggle,healthType,'esp_health',Color3.fromRGB(0,255,42))
local modelPreview = previewSection:Preview({ Flag = "preview" })
window.ESPPreview=modelPreview
-- ESP renderer and model/data adapters extracted from the supplied vec2 rewrite.
-- Clarity supplies controls, lifecycle and a camera adapter for its ORIGINAL model preview.
;(function()

local RunService=game:GetService('RunService')
local Library={Flags={}}
local RuntimeSession={}
local runtimeObjects={}
local function TrackConnection(c) table.insert(window._connections,c);return c end
local function TrackRuntimeObject(o) table.insert(runtimeObjects,o);return o end
local function getTargetingColor() return nil end
local esp_container=TrackRuntimeObject(Instance.new('ScreenGui'))
esp_container.Name='ClarityVec2ESP'
esp_container.ResetOnSpawn=false
esp_container.IgnoreGuiInset=true
esp_container.DisplayOrder=10000
esp_container.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
esp_container.Parent=game:GetService('Players').LocalPlayer:WaitForChild('PlayerGui')
local previewOverlay=Instance.new('Frame')
previewOverlay.Name='Vec2ESPOverlay'
previewOverlay.BackgroundTransparency=1
previewOverlay.Size=UDim2.fromScale(1,1)
previewOverlay.ClipsDescendants=true
previewOverlay.ZIndex=12
previewOverlay.Parent=modelPreview.Viewport.Parent
local function previewCamera()
    local camera=modelPreview.Viewport.CurrentCamera
    local size=modelPreview.Viewport.AbsoluteSize
    local adapter={CFrame=camera.CFrame,ViewportSize=size,FieldOfView=camera.FieldOfView}
    function adapter:WorldToViewportPoint(position)
        local point=self.CFrame:PointToObjectSpace(position)
        local depth=-point.Z
        local scale=size.Y/(2*math.tan(math.rad(self.FieldOfView)*.5))
        local x=size.X*.5+point.X*scale/math.max(depth,.001)
        local y=size.Y*.5-point.Y*scale/math.max(depth,.001)
        return Vector3.new(x,y,depth),depth>0 and x>=0 and x<=size.X and y>=0 and y<=size.Y
    end
    return adapter
end
local esp_table
local loaded_plrs={}
local esp={}
function esp.create_obj(class,properties,list)
    local o=Instance.new(class)
    for k,v in pairs(properties) do o[k]=v end
    if list then table.insert(list,o) end
    return o
end
local ESP_FONT_FALLBACK=Font.fromEnum(Enum.Font.Code)
local ESP_FONT_SIZE,ESP_HEALTH_FONT_SIZE,ESP_NAME_FONT_SIZE=7,7,12
local ESP_FONT_FACE=ESP_FONT_FALLBACK
local ESP_HEALTH_FONT_FACE=ESP_FONT_FACE
local ESP_NAME_FONT_FACE=window.BoldFont or Font.fromEnum(Enum.Font.ArialBold)
do
    local ok,face=pcall(function()
        local path='clarity-ui/assets/smallest_pixel-7.ttf'
        local family='clarity-ui/assets/smallest_pixel.font'
        local asset=getcustomasset or getsynasset
        if not writefile or not asset then return end
        if makefolder then pcall(makefolder,'clarity-ui');pcall(makefolder,'clarity-ui/assets') end
        if not isfile or not isfile(path) then writefile(path,game:HttpGet('https://raw.githubusercontent.com/i77lhm/storage/main/fonts/smallest_pixel-7.ttf')) end
        writefile(family,game:GetService('HttpService'):JSONEncode({name='Clarity Smallest Pixel',faces={{name='Regular',weight=400,style='normal',assetId=asset(path)}}}))
        return Font.new(asset(family))
    end)
    if ok and face then ESP_FONT_FACE=face;ESP_HEALTH_FONT_FACE=face end
end
local function nativeWeaponInfo(tool,model)
    if not tool then return nil end
    local info={name=tool.Name,icon=tool.TextureId,clipSize=tonumber(tool:GetAttribute('MaxAmmo') or tool:GetAttribute('ClipSize') or tool:GetAttribute('MagazineSize') or tool:GetAttribute('MaxMag'))}
    local icon=tool:GetAttribute('WeaponIcon') or tool:GetAttribute('Icon')
    if icon then info.icon=tostring(icon) end
    if info.icon and info.icon:match('^%d+$') then info.icon='rbxassetid://'..info.icon end
    return info
end


local function HealthColorAt(topColor, middleColor, bottomColor, ratio)
    ratio = math.clamp(tonumber(ratio) or 0, 0, 1)
    topColor = topColor or Color3.fromRGB(0, 255, 42)
    middleColor = middleColor or Color3.fromRGB(255, 200, 0)
    bottomColor = bottomColor or Color3.fromRGB(255, 0, 0)
    if ratio <= 0.5 then
        return bottomColor:Lerp(middleColor, ratio * 2)
    end
    return middleColor:Lerp(topColor, (ratio - 0.5) * 2)
end

local function IsEspNameShadowEnabled()
    local entry = Library.Flags and Library.Flags["Esp Name Shadow"]
    if entry and entry.Value ~= nil then
        return entry.Value == true
    end
    return true
end

-- Roblox TextLabel has no native drop-shadow property. This creates a second,
-- offset TextLabel behind each ESP name and mirrors the source label's layout.
local ESP_NAME_SHADOWS = setmetatable({}, { __mode = "k" })
local ESP_NAME_SHADOW_PROPERTIES = {
    "Text", "Position", "Size", "AnchorPoint", "Rotation", "Visible", "ZIndex", "TextTransparency",
    "TextSize", "Font", "FontFace", "TextXAlignment", "TextYAlignment",
    "TextWrapped", "TextScaled", "RichText", "TextDirection", "TextTruncate",
    "MaxVisibleGraphemes", "LineHeight"
}

local function IsEspNameLabel(Object)
    return Object and (Object.Name == "ESPName" or Object.Name == "ESPDisplayName")
end

local function IsEspNameShadowLabel(Object)
    return Object and Object.Name == "ESPNameShadow"
end

local function GetEspNameShadowStyle()
    local ColorControl = Library.Flags and Library.Flags["Esp Name Shadow Color"]
    local Color = ColorControl and typeof(ColorControl.Color) == "Color3"
        and ColorControl.Color or Color3.new(0, 0, 0)
    local Transparency = ColorControl and tonumber(ColorControl.Transparency) or 0.25
    local OffsetControl = Library.Flags and Library.Flags["Esp Name Shadow Offset"]
    local Offset = OffsetControl and tonumber(OffsetControl.Value) or 1.5
    return Color, math.clamp(Transparency, 0, 1), math.clamp(Offset, 0, 6)
end

local function SyncEspNameShadow(Source)
    if not IsEspNameLabel(Source) or not Source.Parent then return end

    local Record = ESP_NAME_SHADOWS[Source]
    if not Record then
        local CloneOK, Shadow = pcall(function()
            local Clone = Source:Clone()
            for _, Child in ipairs(Clone:GetChildren()) do
                pcall(function() Child:Destroy() end)
            end
            Clone.Name = "ESPNameShadow"
            Clone.BackgroundTransparency = 1
            Clone.BorderSizePixel = 0
            Clone.TextStrokeTransparency = 1
            Clone.Parent = Source.Parent
            return Clone
        end)
        if not CloneOK or not Shadow then return end

        Record = { Object = Shadow, Connections = {} }
        ESP_NAME_SHADOWS[Source] = Record
        -- Raise the original text one layer so the offset duplicate always stays behind it.
        pcall(function() Source.ZIndex = (tonumber(Source.ZIndex) or 1) + 1 end)

        for _, Property in ipairs(ESP_NAME_SHADOW_PROPERTIES) do
            local SignalOK, Signal = pcall(function()
                return Source:GetPropertyChangedSignal(Property)
            end)
            if SignalOK and Signal then
                local ConnectOK, Connection = pcall(function()
                    return TrackConnection(Signal:Connect(function()
                        if Source and Source.Parent then
                            SyncEspNameShadow(Source)
                        end
                    end))
                end)
                if ConnectOK and Connection then
                    Record.Connections[#Record.Connections + 1] = Connection
                end
            end
        end
        local AncestryOK, AncestryConnection = pcall(function()
            return TrackConnection(Source.AncestryChanged:Connect(function(_, Parent)
                if not Parent then
                    local Current = ESP_NAME_SHADOWS[Source]
                    if Current and Current.Object then
                        pcall(function() Current.Object:Destroy() end)
                    end
                    ESP_NAME_SHADOWS[Source] = nil
                end
            end))
        end)
        if AncestryOK and AncestryConnection then
            Record.Connections[#Record.Connections + 1] = AncestryConnection
        end
    end

    local Shadow = Record.Object
    if not Shadow or not Shadow.Parent then return end
    local Enabled = IsEspNameShadowEnabled()
    local Color, Transparency, Offset = GetEspNameShadowStyle()

    for _, Property in ipairs(ESP_NAME_SHADOW_PROPERTIES) do
        pcall(function()
            Shadow[Property] = Source[Property]
        end)
    end
    pcall(function()
        Shadow.Name = "ESPNameShadow"
        Shadow.Parent = Source.Parent
        Shadow.BackgroundTransparency = 1
        Shadow.BorderSizePixel = 0
        Shadow.TextStrokeTransparency = 1
        Shadow.TextColor3 = Color
        Shadow.TextTransparency = 1 - (1 - Transparency) * (1 - (tonumber(Source.TextTransparency) or 0))
        Shadow.Position = Source.Position + UDim2.fromOffset(Offset, Offset)
        Shadow.ZIndex = math.max(1, (tonumber(Source.ZIndex) or 1) - 1)
        Shadow.Visible = Enabled and Source.Visible and Source.Text ~= ""
        Shadow.Active = false
        Shadow.Selectable = false
    end)
end

    local _CFramenew              = CFrame.new
    local _Vector2new             = Vector2.new
    local _Vector3new             = Vector3.new
    local _FindFirstChild         = game.FindFirstChild
    local _FindFirstChildOfClass  = game.FindFirstChildOfClass
    local _Vector3zeromin         = Vector3.zero.Min
    local _Vector2zeromin         = Vector2.zero.Min
    local _Vector3zeromax         = Vector3.zero.Max
    local _Vector2zeromax         = Vector2.zero.Max
    local _VectorToObjectSpace    = CFrame.new().VectorToObjectSpace
    local _IsA                    = game.IsA
    local unpack                  = table.unpack
    local tablecreate             = table.create
    local mathround               = math.round
    local mathfloor               = math.floor

    local esp_workspace = game:GetService("Workspace")
    local esp_plrs      = game:GetService("Players")
    local esp_lplr      = esp_plrs.LocalPlayer


    local function getCamera()   return esp_workspace.CurrentCamera end
    local function getGuiInset() return game:GetService("GuiService"):GetGuiInset() end

    esp_table  = {}
    loaded_plrs = {}

    -- The target experience uses custom live Rig models under Workspace.Players.
    -- The model hierarchy supplies transforms; optional server metadata is separately gated.
    esp_table.get_character = function(player)
        return player and player.Character or nil -- Game.Rig's Body model
    end
    esp_table.get_root = function(player, character)
        local parts = player and player.RigData and player.RigData.parts
        if type(parts) == "table" then
            local root = parts.LowerTorso or parts.UpperTorso or parts.HumanoidRootPart
                or parts.Torso or parts.Root or parts.RootPart or parts.Head
            if root then return root end
            for _, part in pairs(parts) do
                if part and part.Parent and _IsA(part, "BasePart") then return part end
            end
        end
        if character then
            return _FindFirstChild(character, "HumanoidRootPart")
                or _FindFirstChild(character, "LowerTorso")
                or _FindFirstChild(character, "UpperTorso")
                or _FindFirstChild(character, "Torso")
                or _FindFirstChild(character, "Head")
        end
        return nil
    end
    esp_table.get_humanoid = function(player)
        return player and player.State or nil -- model attributes, optionally enriched by Server Check
    end
    esp_table.get_health = function(player, character, state)
        if player and player.CSSNative and player.Humanoid then
            return math.max(0, player.Humanoid.Health), math.max(1, player.Humanoid.MaxHealth)
        end
        if player and player._Vec2HealthCharacter ~= character then
            player._Vec2HealthCharacter = character
            player._Vec2LastHealth = nil
        end
        if type(state) ~= "table" then
            local cached = player and tonumber(player._Vec2LastHealth)
            return cached, cached ~= nil and 100 or nil
        end
        local rawHealth = tonumber(state.health)
        if rawHealth == nil then
            rawHealth = player and tonumber(player._Vec2LastHealth)
        end
        if rawHealth == nil then return nil, nil end
        local health = math.clamp(rawHealth, 0, 100)
        if bit32.band(tonumber(state.flags) or 0, 8) ~= 0 then health = 0 end
        if player then player._Vec2LastHealth = health end
        return health, 100
    end
    local function normalizeEspTeamValue(value)
        if value == nil then return nil end
        if typeof(value) == "Instance" then
            local ok, name = pcall(function() return value.Name end)
            if ok and type(name) == "string" and name ~= "" then return name end
        elseif type(value) == "table" then
            value = value.TeamName or value.teamName or value.Team or value.team or value.Name or value.name
            if value == nil then return nil end
            if typeof(value) == "Instance" then
                local ok, name = pcall(function() return value.Name end)
                if ok then value = name end
            end
        end
        local result = tostring(value)
        return result ~= "" and result or nil
    end

    esp_table.get_team = function(player)
        if not player then return false end
        if player.CSSNative then
            local role = esp_lplr:GetAttribute("RoundRole")
            if role and player.Role then return role == player.Role end
            return player.Owner ~= nil and esp_lplr.Team ~= nil and player.Owner.Team == esp_lplr.Team
        end

        -- This experience's authoritative team data is the custom Player
        -- attribute and the GameClient Roster record ("T" / "CT"), not Roblox
        -- Team instances. Keep native Team/TeamColor strictly as fallbacks.
        local localTeam
        pcall(function() localTeam = normalizeEspTeamValue(esp_lplr:GetAttribute("Team")) end)
        if not localTeam and esp_lplr.Character then
            pcall(function() localTeam = normalizeEspTeamValue(esp_lplr.Character:GetAttribute("Team")) end)
        end
        if not localTeam then localTeam = normalizeEspTeamValue(RuntimeSession.ESPTeam) end
        if not localTeam then localTeam = normalizeEspTeamValue(esp_lplr.Team) end

        local state = type(player.State) == "table" and player.State or nil
        local roster = type(player.Roster) == "table" and player.Roster or nil
        local playerTeam = roster and normalizeEspTeamValue(
            roster.team or roster.Team or roster.teamName or roster.TeamName
        ) or nil
        if not playerTeam and type(player.Team) == "string" then
            playerTeam = normalizeEspTeamValue(player.Team)
        end
        if not playerTeam and state then playerTeam = normalizeEspTeamValue(state.team) end
        if not playerTeam and player.Model then
            pcall(function() playerTeam = normalizeEspTeamValue(player.Model:GetAttribute("Team")) end)
        end
        if not playerTeam then playerTeam = normalizeEspTeamValue(player.Team) end

        if localTeam and playerTeam then
            return string.lower(localTeam) == string.lower(playerTeam)
        end

        local localTeamObject, playerTeamObject
        pcall(function() localTeamObject = esp_lplr.Team end)
        pcall(function() playerTeamObject = player.Team end)
        if localTeamObject and playerTeamObject and localTeamObject == playerTeamObject then
            return true
        end
        local localTeamColor, playerTeamColor
        pcall(function() localTeamColor = esp_lplr.TeamColor end)
        pcall(function() playerTeamColor = player.TeamColor end)
        return localTeamColor ~= nil and playerTeamColor ~= nil and localTeamColor == playerTeamColor
    end
    esp_table.get_gun = function(player)
        local weapon = player and player.WeaponInfo
        if type(weapon) == "table" then
            return weapon.name or weapon.model or weapon.displayName
        end
        local state = player and player.State
        if type(state) == "table" then
            return state.weaponName or state.weapon or state.itemName
        end
        return nil
    end

    esp_table.registered_flags = {}
    local function makeEspProfile()
        return {
            main_settings = {
                fade_time = 0.25, dead_fade = true, team_check = false, dead_check = true, dist_check = true,
                server_check = false,
                priority_only = false, max_distance = 2000, skeleton_rate = 1 / 144, refresh_rate = 144,
                gradient_rotate = 0, gradient_rotate_enabled = false, gradient_spin = false, gradient_speed = 90,
                holder_spin = false, holder_speed = 0,
            },
            enabled = false,
            box = false, box_fill = false, box_glow = false,
            box_type = "Box", box_sizing = "Bounding",
            box_corner_length = 24, box_corner_thickness = 1,
            health_bar = false, health_bar_thickness = 2, health_bar_type = "Dynamic", name = false,
            display_name = false, avatar = false, avatar_size = 32, avatar_position = "Left",
            weapon_icon_size = 36,
            health_text = true, health_text_mode = "Inside", distance = false, weapon = false,
            weapon_icon = false, ammo_bar = false, ammo_count = false,
            ammo_bar_type = "Static",
            -- [1..3] are full/mid/low ammo colors; [4..6] are picker transparencies.
            -- The default matches the blue horizontal ammo strip in the ESP reference.
            ammo_color = {
                Color3.fromRGB(80, 170, 255), Color3.fromRGB(255, 200, 0), Color3.fromRGB(255, 80, 80),
                0, 0, 0,
            },
            ammo_bar_outline_color = { Color3.new(0, 0, 0), 0 },
            ammo_bar_background_color = { Color3.fromRGB(22, 22, 22), 0 },
            ammo_bar_thickness = 2, ammo_bar_gap = 2,
            skeleton = false, flags = false, body_flags = {}, simple_flags = {}, chams = false,
            box_color         = { Color3.new(1,1,1), Color3.new(1,1,1), 0 },
            box_outline_color = { Color3.new(0,0,0), 0 },
            box_fill_color    = { Color3.fromRGB(80,170,255), Color3.fromRGB(180,80,255), 0.72, 0.82 },
            box_glow_color    = { Color3.new(1,1,1), Color3.new(1,1,1), 0.25, 0.25 },
            box_glow_size     = 24,
            box_glow_transparency = 0.8,
            -- Semantic profile order: full health at top (green), mid health (yellow), low health at bottom (red).
            health_bar_color  = { Color3.fromRGB(0,255,42), Color3.fromRGB(255,200,0), Color3.fromRGB(255,0,0) },
            health_bar_outline_color = { Color3.new(0, 0, 0), 0 },
            health_bar_background_color = { Color3.fromRGB(22, 22, 22), 0 },
            name_color        = { Color3.new(1,1,1), 0 },
            health_text_color = { Color3.new(1,1,1), 0 },
            distance_color    = { Color3.new(1,1,1), 0 },
            weapon_color      = { Color3.new(1,1,1), 0 },
            weapon_icon_color = { Color3.new(1,1,1), 0 },
            ammo_count_color = { Color3.new(1,1,1), 0 },
            skeleton_color    = { Color3.new(1,1,1), 0 },
            flags_color       = { Color3.new(1,1,1), 0 },
            box_rotation      = 0,
            chams_color       = { Color3.new(1,1,1), 0.61 },
            outline_color     = { Color3.fromRGB(255, 0, 105), 0.21 },
            chams_mode        = "Classic Chams",
            chams_highlight_fill_color = Color3.fromRGB(120, 200, 255),
            chams_highlight_fill_transparency = 0.25,
            chams_highlight_outline_color = Color3.new(1, 1, 1),
            chams_highlight_outline_transparency = 0,
            chams_highlight_depth_mode = "Occluded",
            chams_material_style = "ForceField", "ForceField (Classic)",
            chams_material_color = Color3.fromRGB(120, 200, 255),
            chams_material_color_alpha = 0,
            chams_material_transparency = 0,
            chams_material_animation = "Disabled",
            chams_material_animation_speed = 1,
            chams_material_animation_strength = 0.55,
            chams_glow_factor = 1.75,
            chams_glow_enabled = false,
            chams_shading = false,
            inline_shade = "Default",
            outline_shade = "Default",
        }
    end
    esp_table.settings = {
        team = makeEspProfile(),
        enemy = makeEspProfile(),
    }


    local VERTICES = {
        _Vector3new(-1,-1,-1), _Vector3new(-1,1,-1), _Vector3new(-1,1,1), _Vector3new(-1,-1,1),
        _Vector3new(1,-1,-1),  _Vector3new(1,1,-1),  _Vector3new(1,1,1),  _Vector3new(1,-1,1),
    }
    local skeleton_order = {
        LeftFoot="LeftLowerLeg", LeftLowerLeg="LeftUpperLeg", LeftUpperLeg="LowerTorso",
        RightFoot="RightLowerLeg", RightLowerLeg="RightUpperLeg", RightUpperLeg="LowerTorso",
        LeftHand="LeftLowerArm", LeftLowerArm="LeftUpperArm", LeftUpperArm="UpperTorso",
        RightHand="RightLowerArm", RightLowerArm="RightUpperArm", RightUpperArm="UpperTorso",
        LowerTorso="UpperTorso", UpperTorso="Head",
        ["Left Arm"]="Torso", ["Right Arm"]="Torso", ["Left Leg"]="Torso", ["Right Leg"]="Torso", Torso="Head",
    }

    local function isBodyPart(name)
        return name=="Head" or name:find("Torso") or name:find("Leg")
            or name:find("Arm") or name:find("Hand") or name:find("Foot")
    end

    local function getBoundingBox(parts)
        local min, max
        for _, part in pairs(parts) do
            local cf, sz = part[1], part[2]
            min = _Vector3zeromin(min or cf.Position, (cf - sz*0.5).Position)
            max = _Vector3zeromax(max or cf.Position, (cf + sz*0.5).Position)
        end
        if not min or not max then return _CFramenew(), _Vector3new() end
        local center = (min+max)*0.5
        return _CFramenew(center, _Vector3new(center.X, center.Y, max.Z)), max-min
    end


    local function calculateCorners(cframe, size)
        local cam = getCamera()
        if not cam then
            return { topLeft=Vector2.zero, topRight=Vector2.zero,
                     bottomLeft=Vector2.zero, bottomRight=Vector2.zero, corners={} }
        end
        local corners = tablecreate(#VERTICES)
        for i, v in ipairs(VERTICES) do
            local s = cam:WorldToViewportPoint((cframe + size*0.5*v).Position)
            corners[i] = _Vector2new(s.X, s.Y)
        end
        if #corners == 0 then
            return { topLeft=Vector2.zero, topRight=Vector2.zero,
                     bottomLeft=Vector2.zero, bottomRight=Vector2.zero, corners={} }
        end
        local mn = _Vector2zeromin(cam.ViewportSize, unpack(corners))
        local mx = _Vector2zeromax(Vector2.zero,     unpack(corners))
        return {
            corners     = corners,
            topLeft     = _Vector2new(mn.X, mn.Y),
            topRight    = _Vector2new(mx.X, mn.Y),
            bottomLeft  = _Vector2new(mn.X, mx.Y),
            bottomRight = _Vector2new(mx.X, mx.Y),
        }
    end

    -- Corner-style 2D ESP box. Each corner has a dark outline and a colored core.
    local function createCornerBoxSegments(parent, objectList)
        local segments = {}
        for i = 1, 8 do
            segments[i] = {
                outline = esp.create_obj("Frame", {
                    Parent = parent, ZIndex = 4, BorderSizePixel = 0,
                    BackgroundColor3 = Color3.new(0, 0, 0),
                    BackgroundTransparency = 0, Visible = false,
                }, objectList),
                color = esp.create_obj("Frame", {
                    Parent = parent, ZIndex = 5, BorderSizePixel = 0,
                    BackgroundColor3 = Color3.new(1, 1, 1),
                    BackgroundTransparency = 0, Visible = false,
                }, objectList),
            }
        end
        return segments
    end

    local function updateCornerBoxSegments(segments, enabled, width, height, color, outlineColor, transparency, outlineTransparency, lengthPercent, thickness)
        if not segments then return end
        width = math.max(tonumber(width) or 0, 0)
        height = math.max(tonumber(height) or 0, 0)
        local visible = enabled == true and width >= 2 and height >= 2
        local minDimension = math.max(1, math.min(width, height))
        local percent = math.clamp(tonumber(lengthPercent) or 24, 10, 40)
        local maxLength = math.max(1, math.floor(minDimension * 0.45))
        local cornerLength = math.clamp(math.floor(minDimension * percent / 100), 1, maxLength)
        local maxThickness = math.max(1, math.min(3, minDimension))
        local core = math.clamp(tonumber(thickness) or 1, 1, maxThickness)
        local edge = core + 1
        local length = cornerLength
        -- Each colored corner is only 1-3 px thick by default; the dark outline
        -- adds a single pixel around it instead of the old 4 px heavy border.
        local layouts = {
            { UDim2.new(0, -1, 0, -1),             UDim2.new(0, length + 2, 0, edge), UDim2.new(0, 0, 0, 0),             UDim2.new(0, length, 0, core) },
            { UDim2.new(0, -1, 0, -1),             UDim2.new(0, edge, 0, length + 2), UDim2.new(0, 0, 0, 0),             UDim2.new(0, core, 0, length) },
            { UDim2.new(1, -length - 1, 0, -1),    UDim2.new(0, length + 2, 0, edge), UDim2.new(1, -length, 0, 0),    UDim2.new(0, length, 0, core) },
            { UDim2.new(1, -edge + 1, 0, -1),      UDim2.new(0, edge, 0, length + 2), UDim2.new(1, -core, 0, 0),      UDim2.new(0, core, 0, length) },
            { UDim2.new(0, -1, 1, -edge + 1),      UDim2.new(0, length + 2, 0, edge), UDim2.new(0, 0, 1, -core),      UDim2.new(0, length, 0, core) },
            { UDim2.new(0, -1, 1, -length - 1),    UDim2.new(0, edge, 0, length + 2), UDim2.new(0, 0, 1, -length),    UDim2.new(0, core, 0, length) },
            { UDim2.new(1, -length - 1, 1, -edge + 1), UDim2.new(0, length + 2, 0, edge), UDim2.new(1, -length, 1, -core), UDim2.new(0, length, 0, core) },
            { UDim2.new(1, -edge + 1, 1, -length - 1), UDim2.new(0, edge, 0, length + 2), UDim2.new(1, -core, 1, -length), UDim2.new(0, core, 0, length) },
        }
        for i, segment in ipairs(segments) do
            local layout = layouts[i]
            segment.outline.Position = layout[1]
            segment.outline.Size = layout[2]
            segment.outline.BackgroundColor3 = outlineColor or Color3.new(0, 0, 0)
            segment.outline.BackgroundTransparency = math.clamp(tonumber(outlineTransparency) or 0, 0, 1)
            segment.outline.Visible = visible
            segment.color.Position = layout[3]
            segment.color.Size = layout[4]
            segment.color.BackgroundColor3 = color or Color3.new(1, 1, 1)
            segment.color.BackgroundTransparency = transparency or 0
            segment.color.Visible = visible
        end
    end

    local function resolveScreenBox(camera, root, corners, sizing)
        local position, size
        if sizing == "Static" then
            -- Slightly widened and heightened Static silhouette (1.46 x 2.55 studs),
            -- projected using screen height, depth and FOV; top edge sits a little higher.
            if not root then return nil, nil end
            local rootScreen = camera:WorldToViewportPoint(root.Position)
            local depth = math.max(tonumber(rootScreen.Z) or 0, 0.1)
            local viewportHeight = math.max(camera.ViewportSize.Y, 1)
            local fieldOfView = math.clamp(tonumber(camera.FieldOfView) or 70, 1, 120)
            local scale = (viewportHeight * 1.5) /
                (depth * 2 * math.tan(math.rad(fieldOfView) * 0.5))
            local staticWidth = 1.46 * scale
            local staticHeight = 2.55 * scale
            position = Vector2.new(
                math.floor(rootScreen.X - staticWidth * 0.5),
                math.floor(rootScreen.Y - staticHeight * 0.42)
            )
            size = Vector2.new(math.floor(staticWidth), math.floor(staticHeight))
        else
            if not corners then return nil, nil end
            position = corners.topLeft
            size = corners.bottomRight - corners.topLeft
        end
        return position, size
    end

    local GameESPBridge = {
        Initialized = false,
        Proxies = {},
        Snapshots = {},
        Net = nil,
        SkeetUI = nil,
        Weapons = nil,
        PlayerList = nil,
        SnapConnection = nil,
        RosterConnection = nil,
        Roster = nil,
        GameDataPipelineActive = false,
        RefreshElapsed = 0,
        LastWarning = nil,
    }
    local WeaponIconOutlineOffsets = {
        { -1, -1 }, { 0, -1 }, { 1, -1 }, { -1, 0 },
        { 1, 0 }, { -1, 1 }, { 0, 1 }, { 1, 1 },
    }
    local WeaponIconEffectsCache = {
        Outline = true,
        OutlineColor = Color3.new(0, 0, 0),
        OutlineTransparency = 0,
        OutlineThickness = 1,
        Shadow = true,
        ShadowColor = Color3.new(0, 0, 0),
        ShadowTransparency = 0.35,
        ShadowOffset = 1.5,
    }
    local WeaponIconEffectsReadAt = 0
    local function ReadWeaponIconEffects()
        local Now = os.clock()
        if Now - WeaponIconEffectsReadAt < 0.1 then
            return WeaponIconEffectsCache
        end
        local Controls = Library and Library.Flags or {}
        local function ReadToggle(Name, Default)
            local Control = Controls[Name]
            if not Control then return Default end
            local Value
            pcall(function() Value = Control.Value end)
            if Value == nil then return Default end
            return Value == true
        end
        local function ReadColor(Name, DefaultColor, DefaultTransparency)
            local Control = Controls[Name]
            if not Control then return DefaultColor, DefaultTransparency end
            local Color, Transparency
            pcall(function()
                Color = Control.Color
                Transparency = Control.Transparency
            end)
            if typeof(Color) ~= "Color3" then Color = DefaultColor end
            return Color, math.clamp(tonumber(Transparency) or DefaultTransparency, 0, 1)
        end
        WeaponIconEffectsCache.Outline = ReadToggle("Esp Weapon Icon Outline", true)
        WeaponIconEffectsCache.OutlineColor, WeaponIconEffectsCache.OutlineTransparency = ReadColor(
            "Esp Weapon Icon Outline Color", Color3.new(0, 0, 0), 0
        )
        local ThicknessControl = Controls["Esp Weapon Icon Outline Thickness"]
        WeaponIconEffectsCache.OutlineThickness = math.clamp(
            tonumber(ThicknessControl and ThicknessControl.Value) or 1, 1, 3
        )
        WeaponIconEffectsCache.Shadow = ReadToggle("Esp Weapon Icon Shadow", true)
        WeaponIconEffectsCache.ShadowColor, WeaponIconEffectsCache.ShadowTransparency = ReadColor(
            "Esp Weapon Icon Shadow Color", Color3.new(0, 0, 0), 0.35
        )
        local OffsetControl = Controls["Esp Weapon Icon Shadow Offset"]
        WeaponIconEffectsCache.ShadowOffset = math.clamp(
            tonumber(OffsetControl and OffsetControl.Value) or 1.5, 0, 5
        )
        WeaponIconEffectsReadAt = Now
        return WeaponIconEffectsCache
    end


local readProxyDeathState
local create_esp, destroy_esp

create_esp = function(plr_instance)
    if loaded_plrs[plr_instance] then return end
    local plr = {obj={},connections={}}
    loaded_plrs[plr_instance] = plr
    local obj = plr.obj
    local parent = plr_instance.Preview and previewOverlay or esp_container
    local settings = esp_table.settings.enemy
    local main_settings = settings.main_settings
    local function getCamera() return plr_instance.Preview and previewCamera() or workspace.CurrentCamera end
    local function calculateCorners(cframe,size)
        local camera=getCamera()
        local mn,mx=Vector2.new(math.huge,math.huge),Vector2.new(-math.huge,-math.huge)
        for _,v in ipairs(VERTICES) do
            local p=camera:WorldToViewportPoint((cframe+size*0.5*v).Position)
            if p.Z<=0 then return nil end
            local xy=Vector2.new(p.X,p.Y); mn=mn:Min(xy); mx=mx:Max(xy)
        end
        return {topLeft=mn,bottomRight=mx}
    end

        local main_holder = esp.create_obj("Frame", {
            Parent=parent, ZIndex=2, BorderSizePixel=0,
            Size=UDim2.fromScale(0,0), Position=UDim2.fromScale(0,0),
            BackgroundTransparency=1, Visible=false,
        }, obj)
        local box_glow = esp.create_obj("ImageLabel", {
            Parent=main_holder, ZIndex=0, BorderSizePixel=0,
            BackgroundTransparency=1, Image="http://www.roblox.com/asset/?id=18245826428",
            ImageTransparency=0.8, ScaleType=Enum.ScaleType.Slice,
            SliceCenter=Rect.new(21,21,79,79),
            Position=UDim2.new(0,-24,0,-24), Size=UDim2.new(1,47,1,47),
            Visible=false,
        }, obj)
        local box_fill = esp.create_obj("Frame", {
            Parent=main_holder, ZIndex=0, BorderSizePixel=0,
            Position=UDim2.new(0,1,0,1), Size=UDim2.new(1,-2,1,-2),
            BackgroundColor3=Color3.fromRGB(80,170,255),
            BackgroundTransparency=0, Visible=false,
        }, obj)
        local box_fill_gradient = esp.create_obj("UIGradient", {
            Parent=box_fill, Rotation=90,
            Color=ColorSequence.new(Color3.fromRGB(80,170,255), Color3.fromRGB(180,80,255)),
            Transparency=NumberSequence.new(0,0),
        }, obj)
        local box_holder = esp.create_obj("Frame", {
            Parent=main_holder, ZIndex=1, BorderSizePixel=0,
            Size=UDim2.new(1,-2,1,-2), Position=UDim2.new(0,1,0,1),
            BackgroundTransparency=1,
        }, obj)
        local box_outline_holder = esp.create_obj("Frame", {
            Parent=main_holder, ZIndex=-1, BorderSizePixel=0,
            BackgroundColor3=Color3.new(1,1,1),
            Size=UDim2.new(1,-4,1,-4), Position=UDim2.new(0,2,0,2),
            BackgroundTransparency=1,
        }, obj)
        local main_box = esp.create_obj("UIStroke", {
            Parent=box_holder, ApplyStrokeMode=Enum.ApplyStrokeMode.Border,
            LineJoinMode=Enum.LineJoinMode.Miter, Color=Color3.new(1,1,1),
        }, obj)
        local main_box_color = esp.create_obj("UIGradient", {
            Parent=main_box,
            Color=ColorSequence.new{
                ColorSequenceKeypoint.new(0, Color3.new(1,1,1)),
                ColorSequenceKeypoint.new(1, Color3.new(1,1,1)),
            },
        }, obj)
        local main_box_outline_1 = esp.create_obj("UIStroke", {
            Parent=main_holder, ApplyStrokeMode=Enum.ApplyStrokeMode.Border,
            LineJoinMode=Enum.LineJoinMode.Miter, Color=Color3.new(),
        }, obj)
        local main_box_outline_2 = esp.create_obj("UIStroke", {
            Parent=box_outline_holder, ApplyStrokeMode=Enum.ApplyStrokeMode.Border,
            LineJoinMode=Enum.LineJoinMode.Miter, Color=Color3.new(),
        }, obj)
        local corner_box_segments = createCornerBoxSegments(main_holder, obj)
        local main_name = esp.create_obj("TextLabel", {
            Name="ESPName", Parent=main_holder, TextStrokeTransparency=0, BorderSizePixel=0,
            TextSize=ESP_FONT_SIZE, FontFace = ESP_FONT_FACE or Font.fromEnum(Enum.Font.Code), TextColor3=Color3.new(1,1,1),
            BackgroundTransparency=1, AnchorPoint=Vector2.new(0.5,0),
            Size=UDim2.new(0,10000,0,13), Text=plr_instance.Name,
            Position=UDim2.new(0.5,0,0,-17),
        }, obj)
        local main_display_name = esp.create_obj("TextLabel", {
            Name="ESPDisplayName", Parent=main_holder, TextStrokeTransparency=0, BorderSizePixel=0,
            TextSize=ESP_FONT_SIZE, FontFace=ESP_FONT_FACE or Font.fromEnum(Enum.Font.Code),
            TextColor3=Color3.new(1,1,1), BackgroundTransparency=1,
            AnchorPoint=Vector2.new(0.5,0), Size=UDim2.new(0,10000,0,13),
            Text=plr_instance.DisplayName or plr_instance.Name,
            Position=UDim2.new(0.5,0,0,-32), Visible=false,
        }, obj)
        local avatar_image = esp.create_obj("ImageLabel", {
            Parent=main_holder, BackgroundTransparency=1, BorderSizePixel=0,
            Size=UDim2.fromOffset(32,32), Position=UDim2.new(0,-38,0,-8),
            Image="rbxthumb://type=AvatarHeadShot&id=" .. tostring(plr_instance.UserId) .. "&w=150&h=150",
            ScaleType=Enum.ScaleType.Crop, Visible=false,
        }, obj)

        local main_distance = esp.create_obj("TextLabel", {
            Parent=main_holder, TextStrokeTransparency=0, BorderSizePixel=0,
            TextSize=ESP_FONT_SIZE, FontFace=ESP_FONT_FACE or ESP_FONT_FALLBACK, TextColor3=Color3.new(1,1,1),
            BackgroundTransparency=1, AnchorPoint=Vector2.new(0.5,0),
            Size=UDim2.new(0,320,0,13), Text="0m",
            TextXAlignment=Enum.TextXAlignment.Center, TextYAlignment=Enum.TextYAlignment.Center,
            TextScaled=false, TextWrapped=false,
            Position=UDim2.new(0.5,0,1,1),
        }, obj)
        local main_weapon = esp.create_obj("TextLabel", {
            Name="ESPWeaponName", Parent=main_holder, ZIndex=5, TextStrokeTransparency=0, BorderSizePixel=0,
            TextSize=ESP_FONT_SIZE, FontFace=ESP_FONT_FACE or ESP_FONT_FALLBACK, TextColor3=Color3.new(1,1,1),
            BackgroundTransparency=1, AnchorPoint=Vector2.new(0.5,0),
            Size=UDim2.new(0,320,0,ESP_FONT_SIZE + 4), Text="",
            TextXAlignment=Enum.TextXAlignment.Center, TextYAlignment=Enum.TextYAlignment.Center,
            TextScaled=false, TextWrapped=false,
            Position=UDim2.new(0.5,0,1,14),
        }, obj)
        -- Icon shadow and eight offset silhouettes create a real image-shaped
        -- outline instead of a rectangular UIStroke around the icon's bounds.
        plr.weapon_icon_shadow_image = esp.create_obj("ImageLabel", {
            Name="ESPWeaponIconShadow", Parent=main_holder, ZIndex=3,
            BackgroundTransparency=1, BorderSizePixel=0,
            AnchorPoint=Vector2.new(0.5,0), Position=UDim2.new(0.5,1,1,10),
            Size=UDim2.fromOffset(36,12), ScaleType=Enum.ScaleType.Fit,
            Image="", ImageColor3=Color3.new(0,0,0), ImageTransparency=0.35,
            Visible=false,
        }, obj)
        plr.weapon_icon_outline_images = {}
        for OutlineIndex = 1, 8 do
            plr.weapon_icon_outline_images[OutlineIndex] = esp.create_obj("ImageLabel", {
                Name="ESPWeaponIconOutline", Parent=main_holder, ZIndex=4,
                BackgroundTransparency=1, BorderSizePixel=0,
                AnchorPoint=Vector2.new(0.5,0), Position=UDim2.new(0.5,0,1,9),
                Size=UDim2.fromOffset(36,12), ScaleType=Enum.ScaleType.Fit,
                Image="", ImageColor3=Color3.new(0,0,0), ImageTransparency=0,
                Visible=false,
            }, obj)
        end
        local weapon_icon_image = esp.create_obj("ImageLabel", {
            Parent=main_holder, ZIndex=5, BackgroundTransparency=1, BorderSizePixel=0,
            AnchorPoint=Vector2.new(0.5,0), Position=UDim2.new(0.5,0,1,9),
            Size=UDim2.fromOffset(36,12), ScaleType=Enum.ScaleType.Fit,
            Image="", Visible=false,
        }, obj)
        local ammo_bar_holder = esp.create_obj("Frame", {
            Parent=main_holder, ZIndex=3, BackgroundColor3=Color3.fromRGB(22,22,22),
            BorderSizePixel=0, AnchorPoint=Vector2.new(0.5,0),
            Position=UDim2.new(0.5,0,1,3), Size=UDim2.fromOffset(80,5), Visible=false,
        }, obj)
        local ammo_bar_outline = esp.create_obj("UIStroke", {
            Parent=ammo_bar_holder, ApplyStrokeMode=Enum.ApplyStrokeMode.Border,
            LineJoinMode=Enum.LineJoinMode.Miter, Thickness=1,
            Color=Color3.new(0, 0, 0), Transparency=0,
        }, obj)
        -- Same hierarchy as Health Bar: Holder (background + outline) -> Track -> Fill.
        -- The only difference is orientation: Ammo Fill expands horizontally from left to right.
        local main_ammo_bar = esp.create_obj("Frame", {
            Parent=ammo_bar_holder, ZIndex=3, BorderSizePixel=0,
            BackgroundTransparency=1, Size=UDim2.new(1,0,1,0),
            Position=UDim2.new(0,0,0,0), ClipsDescendants=true,
        }, obj)
        local ammo_bar_thing = esp.create_obj("Frame", {
            Parent=main_ammo_bar, ZIndex=4, BorderSizePixel=0,
            BackgroundColor3=Color3.fromRGB(80,170,255),
            AnchorPoint=Vector2.new(0,0), Position=UDim2.new(0,0,0,0),
            Size=UDim2.new(1,0,1,0),
        }, obj)
        local ammo_bar_gradient = esp.create_obj("UIGradient", {
            Parent=ammo_bar_thing, Rotation=0,
            Color=ColorSequence.new{
                ColorSequenceKeypoint.new(0, Color3.new(1,1,1)),
                ColorSequenceKeypoint.new(0.5, Color3.new(1,1,1)),
                ColorSequenceKeypoint.new(1, Color3.new(1,1,1)),
            },
        }, obj)
        local ammo_count_text = esp.create_obj("TextLabel", {
            Name="ESPAmmoCount", Parent=main_holder, ZIndex=5, BackgroundTransparency=1, BorderSizePixel=0,
            AnchorPoint=Vector2.new(0.5,0), Position=UDim2.new(0.5,0,1,8),
            Size=UDim2.fromOffset(100,ESP_FONT_SIZE + 4), Text="",
            TextColor3=Color3.new(1,1,1), TextSize=ESP_FONT_SIZE,
            FontFace=ESP_FONT_FACE or ESP_FONT_FALLBACK,
            TextXAlignment=Enum.TextXAlignment.Center, TextYAlignment=Enum.TextYAlignment.Center,
            TextStrokeTransparency=0, Visible=false,
        }, obj)
        -- ConstantPF-style health bar: dark full-height track, narrow fill that
        -- grows from the bottom, and HP text positioned at the fill's upper edge.
        local hpInitialThickness = math.clamp(esp_table.settings.enemy.health_bar_thickness or 2, 1, 3)
        local health_bar_holder = esp.create_obj("Frame", {
            Parent=main_holder, ZIndex=3, BackgroundColor3=Color3.fromRGB(22,22,22),
            BackgroundTransparency=0,
            Size=UDim2.new(0, hpInitialThickness, 1, 0),
            Position=UDim2.new(0, -7, 0, 0), BorderSizePixel=0,
        }, obj)
        local health_bar_outline = esp.create_obj("UIStroke", {
            Parent=health_bar_holder, ApplyStrokeMode=Enum.ApplyStrokeMode.Border,
            LineJoinMode=Enum.LineJoinMode.Miter, Thickness=1,
            Color=Color3.new(0, 0, 0), Transparency=0,
        }, obj)
        local main_health_bar = esp.create_obj("Frame", {
            Parent=health_bar_holder, ZIndex=3, BorderSizePixel=0,
            BackgroundTransparency=1, Size=UDim2.fromScale(1,1),
        }, obj)
        local health_bar_thing = esp.create_obj("Frame", {
            Parent=main_health_bar, ZIndex=4, BorderSizePixel=0,
            BackgroundColor3=Color3.fromRGB(0,255,42),
            Size=UDim2.new(1,0,1,0), Position=UDim2.new(0,0,0,0),
        }, obj)
        local main_health_text = esp.create_obj("TextLabel", {
            Name="HealthText", Parent=health_bar_thing, TextStrokeTransparency=0, BorderSizePixel=0,
            TextSize=ESP_HEALTH_FONT_SIZE, TextXAlignment=Enum.TextXAlignment.Right,
            TextYAlignment=Enum.TextYAlignment.Center,
            FontFace=ESP_HEALTH_FONT_FACE or ESP_FONT_FACE or ESP_FONT_FALLBACK,
            TextColor3=Color3.new(1,1,1), BackgroundTransparency=1,
            AnchorPoint=Vector2.new(1,0.5), Size=UDim2.new(0,36,0,math.max(10, (ESP_HEALTH_FONT_SIZE or 10) + 2)),
            Text="100", Position=UDim2.fromOffset(-8, 8), ZIndex=5,
        }, obj)
        local main_health_bar_color = esp.create_obj("UIGradient", {
            Parent=health_bar_thing, Rotation=90,
            Color=ColorSequence.new{
                ColorSequenceKeypoint.new(0, Color3.new(1,1,1)),
                ColorSequenceKeypoint.new(1, Color3.new(1,1,1)),
            },
        }, obj)


plr.Root = main_holder
local main_wireframe = plr_instance.Preview and {Visible=false} or esp.create_obj('WireframeHandleAdornment', {
    Name='ClarityVec2Skeleton',Parent=workspace,AlwaysOnTop=true,CFrame=CFrame.new(),Scale=Vector3.one,Thickness=1,
    Color3=Color3.new(1,1,1),Transparency=0,Visible=false,
},obj)
local team_check,dead_check,dist_check,skeleton_rate,max_distance,update_skeleton,weapon_enabled,box_rotation,gradient_rotate,gradient_spin,gradient_speed,holder_spin,holder_speed,refreshInterval
local function applyEspTextOutline(label)
    label.TextStrokeColor3=Color3.new(0,0,0)
    label.TextStrokeTransparency=(label.Name=='ESPName' or label.Name=='ESPDisplayName') and 1 or 0
end

        function plr:forceupdate()
            local targetColor = getTargetingColor(plr_instance)
            team_check    = main_settings.team_check
            dead_check    = main_settings.dead_check
            dist_check    = main_settings.dist_check
            skeleton_rate = main_settings.skeleton_rate <= 0 and 1e-10 or main_settings.skeleton_rate
            max_distance  = main_settings.max_distance
            refreshInterval = 1 / math.max(tonumber(main_settings.refresh_rate) or 144, 1)
            update_skeleton = settings.skeleton
            weapon_enabled  = settings.weapon
            box_rotation    = settings.box_rotation
            gradient_rotate = main_settings.gradient_rotate or 0
            gradient_spin   = main_settings.gradient_spin
            gradient_speed  = main_settings.gradient_speed or 0
            holder_spin     = main_settings.holder_spin
            holder_speed    = main_settings.holder_speed

            local useCornerBox = settings.box_type == "Corner"
            local boxOutline = settings.box_outline_color or { Color3.new(0, 0, 0), 0 }
            local boxOutlineColor = boxOutline[1] or Color3.new(0, 0, 0)
            local boxOutlineTransparency = math.clamp(tonumber(boxOutline[2]) or 0, 0, 1)
            main_box.Enabled          = settings.box and not useCornerBox
            main_box_outline_1.Enabled = settings.box and not useCornerBox
            main_box_outline_2.Enabled = settings.box and not useCornerBox
            main_box.Transparency          = settings.box_color[3]
            main_box_outline_1.Transparency = boxOutlineTransparency
            main_box_outline_2.Transparency = boxOutlineTransparency
            -- Priority/Whitelist tint only the box face; outline color stays independent.
            main_box_outline_1.Color = boxOutlineColor
            main_box_outline_2.Color = boxOutlineColor
            main_box_color.Rotation = (main_settings.gradient_rotate_enabled and (main_settings.gradient_rotate or 0) or 0)
            main_box_color.Color = targetColor and ColorSequence.new(targetColor) or ColorSequence.new{
                ColorSequenceKeypoint.new(0, settings.box_color[1]),
                ColorSequenceKeypoint.new(1, settings.box_color[2]),
            }
            box_fill.Visible = settings.box_fill
            box_fill.BackgroundColor3 = targetColor or settings.box_fill_color[1]
            box_fill.BackgroundTransparency = 0
            box_fill_gradient.Color = targetColor and ColorSequence.new(targetColor) or ColorSequence.new{
                ColorSequenceKeypoint.new(0, settings.box_fill_color[1]),
                ColorSequenceKeypoint.new(1, settings.box_fill_color[2]),
            }
            box_fill_gradient.Transparency = NumberSequence.new(
                settings.box_fill_color[3] or 0.72,
                settings.box_fill_color[4] or 0.82
            )
            box_fill_gradient.Rotation = (main_settings.gradient_rotate_enabled and (main_settings.gradient_rotate or 0) or 0)
            if settings.box and settings.box_glow then
                local glowSize = math.clamp(tonumber(settings.box_glow_size) or 24, 4, 40)
                box_glow.Parent = main_holder
                box_glow.Position = UDim2.new(0, -glowSize, 0, -glowSize)
                box_glow.Size = UDim2.new(1, glowSize * 2 - 1, 1, glowSize * 2 - 1)
                box_glow.ImageColor3 = targetColor or settings.box_glow_color[1]
                box_glow.ImageTransparency = math.clamp(tonumber(settings.box_glow_transparency) or 0.8, 0, 1)
                box_glow.Visible = true
            else
                box_glow.Visible = false
                box_glow.Parent = nil
            end
            local hpThickness = math.clamp(tonumber(settings.health_bar_thickness) or 2, 1, 3)
            -- Small fallback gap until the first projected box size is available.
            local hpGap = 2
            health_bar_holder.Size = UDim2.new(0, hpThickness, 1, 0)
            health_bar_holder.Position = UDim2.new(0, -(hpThickness + hpGap), 0, 0)
            health_bar_holder.ClipsDescendants = true
            health_bar_holder.Visible = settings.health_bar
            main_health_bar.Size = UDim2.new(1, 0, 1, 0)
            main_health_bar.ClipsDescendants = true
            main_health_bar.BackgroundTransparency = 1
            health_bar_thing.Parent = main_health_bar
            main_health_text.Visible          = false
            main_health_text.FontFace         = ESP_HEALTH_FONT_FACE or ESP_FONT_FACE or ESP_FONT_FALLBACK
            main_health_text.TextSize         = ESP_HEALTH_FONT_SIZE or ESP_FONT_SIZE
            main_health_text.TextColor3       = targetColor or settings.health_text_color[1]
            main_health_text.TextTransparency = settings.health_text_color[2]
            applyEspTextOutline(main_health_text, false)
            main_health_text.TextSize = ESP_HEALTH_FONT_SIZE or ESP_FONT_SIZE
            main_name.Visible          = settings.name
            main_name.TextColor3       = targetColor or settings.name_color[1]
            main_name.FontFace         = ESP_NAME_FONT_FACE or ESP_FONT_FACE or ESP_FONT_FALLBACK
            main_name.TextSize         = ESP_NAME_FONT_SIZE or ESP_FONT_SIZE
            main_name.TextTransparency = settings.name_color[2]
            applyEspTextOutline(main_name, false)
            main_display_name.Visible = settings.display_name == true
            local displayColor = settings.display_name_color or settings.name_color or {Color3.new(1,1,1), 0}
            main_display_name.TextColor3 = targetColor or displayColor[1] or Color3.new(1,1,1)
            main_display_name.TextTransparency = displayColor[2] or 0
            main_display_name.FontFace = ESP_NAME_FONT_FACE or ESP_FONT_FACE or ESP_FONT_FALLBACK
            main_display_name.TextSize = ESP_NAME_FONT_SIZE or ESP_FONT_SIZE
            applyEspTextOutline(main_display_name, false)
            avatar_image.Visible = settings.avatar == true
            avatar_image.ImageColor3 = targetColor or Color3.new(1, 1, 1)
            local avatarSize = math.clamp(settings.avatar_size or 32, 16, 64)
            avatar_image.Size = UDim2.fromOffset(avatarSize, avatarSize)
            avatar_image.Position = settings.avatar_position == "Right"
                and UDim2.new(1, 6, 0, 0) or UDim2.new(0, -avatarSize - 6, 0, 0)
            main_distance.Visible          = settings.distance
            main_distance.FontFace         = ESP_FONT_FACE or ESP_FONT_FALLBACK
            main_distance.TextSize         = ESP_FONT_SIZE
            main_distance.TextColor3       = targetColor or settings.distance_color[1]
            main_distance.TextTransparency = settings.distance_color[2]
            main_weapon.Visible          = settings.weapon
            main_weapon.FontFace         = ESP_FONT_FACE or ESP_FONT_FALLBACK
            main_weapon.TextSize         = ESP_FONT_SIZE
            main_weapon.TextScaled       = false
            main_weapon.TextWrapped      = false
            main_weapon.TextColor3       = targetColor or settings.weapon_color[1]
            main_weapon.TextTransparency = settings.weapon_color[2]
            main_wireframe.Visible      = settings.skeleton
            main_wireframe.Color3       = targetColor or settings.skeleton_color[1]
            main_wireframe.Transparency = settings.skeleton_color[2]

SyncEspNameShadow(main_name)
end


local skeletonLines={}
local hpOutlineAlpha=esp.create_obj('UIGradient',{Parent=health_bar_outline,Rotation=90},obj)
local hpTrackAlpha=esp.create_obj('UIGradient',{Parent=health_bar_holder,Rotation=90},obj)
local ammoOutlineAlpha=esp.create_obj('UIGradient',{Parent=ammo_bar_outline,Rotation=0},obj)
local ammoTrackAlpha=esp.create_obj('UIGradient',{Parent=ammo_bar_holder,Rotation=0},obj)
function plr:restoreAfterDeath() end
function plr:togglevis(value) main_holder.Visible=value;main_wireframe.Visible=value and update_skeleton and not plr_instance.Preview end
function plr:render(delta)
    main_wireframe.Visible=false
    if not settings.enabled or not plr_instance.Character or (plr_instance.Preview and (not window.Visible or not visuals.Page.Visible)) then main_holder.Visible=false; return end
    local character=plr_instance.Character
    local root=esp_table.get_root(plr_instance,character)
    local _cam=getCamera()
    if not root or not _cam then main_holder.Visible=false; return end
    local humanoid=esp_table.get_humanoid(plr_instance)
    local humanoid_health,humanoid_max_health=esp_table.get_health(plr_instance,character,humanoid)
    if humanoid_health and humanoid_health<=0 then main_holder.Visible=false;return end
    local humanoid_distance=(_cam.CFrame.Position-root.Position).Magnitude
    local screenPoint,onScreen=_cam:WorldToViewportPoint(root.Position)
    if not onScreen or screenPoint.Z<=0 then main_holder.Visible=false;return end
    local _inset=Vector2.zero
    local useServerPosition=false
    local modelOrigin=root.Position
    local get_gun=esp_table.get_gun

            local cache, count = {}, 0
            local rigParts = plr_instance.RigData and plr_instance.RigData.parts
            if type(rigParts) == "table" then
                for partName, part in pairs(rigParts) do
                    if part and part.Parent and _IsA(part, "BasePart") and isBodyPart(partName) then
                        cache[partName] = { part.CFrame, part.Size }
                        count += 1
                    end
                end
            elseif character and typeof(character) == "Instance" then
                -- Support nested Body/Proxy model layouts. Read only actual
                -- BasePart transforms from the local rig hierarchy.
                local childrenOK, characterChildren = pcall(function() return character:GetDescendants() end)
                if childrenOK and type(characterChildren) == "table" then
                    for _, part in ipairs(characterChildren) do
                        if part and part.Parent and _IsA(part, "BasePart") and isBodyPart(part.Name) then
                            cache[part.Name] = { part.CFrame, part.Size }
                            count += 1
                        end
                    end
                end
            end

            if count <= 0 then
                plr:togglevis(false)
                return
            end

            local corners
            if count > 0 then
                local boundsCFrame, boundsSize = getBoundingBox(cache)
                corners = calculateCorners(boundsCFrame, boundsSize)
            end
            plr:togglevis(true)

            local boxRoot = root
            if not boxRoot then
                for _, part in pairs(plr_instance.RigData and plr_instance.RigData.parts or {}) do
                    if part and part.Parent and _IsA(part, "BasePart") then
                        boxRoot = part
                        break
                    end
                end
            end
            local pos, size = resolveScreenBox(_cam, boxRoot, corners, settings.box_sizing)
            if not pos or not size then plr:togglevis(false) return end
            if useServerPosition then
                local modelScreen = _cam:WorldToViewportPoint(modelOrigin)
                pos += _Vector2new(screenPoint.X - modelScreen.X, screenPoint.Y - modelScreen.Y)
            end
            main_holder.Position = UDim2.fromOffset(math.floor(pos.X - _inset.X + 0.5), math.floor(pos.Y - _inset.Y + 0.5))
            main_holder.Size = UDim2.fromOffset(math.floor(size.X + 0.5), math.floor(size.Y + 0.5))
            local currentTargetColor = getTargetingColor(plr_instance)
            updateCornerBoxSegments(
                corner_box_segments,
                settings.box and settings.box_type == "Corner",
                size.X, size.Y,
                currentTargetColor or settings.box_color[1],
                (settings.box_outline_color and settings.box_outline_color[1]) or Color3.new(0, 0, 0),
                settings.box_color[3],
                (settings.box_outline_color and settings.box_outline_color[2]) or 0,
                settings.box_corner_length,
                settings.box_corner_thickness
            )
            main_holder.Rotation = holder_spin and tick() * (holder_speed or 0) % 360 or 0
            -- Gradient rotate sets a static angle; Gradient spin adds animation independently.
            local baseGradientAngle = main_settings.gradient_rotate_enabled and (main_settings.gradient_rotate or 0) or 0
            local spinOffset = main_settings.gradient_spin and ((tick() * (main_settings.gradient_speed or 0)) % 360) or 0
            local gradientAngle = (baseGradientAngle + spinOffset) % 360
            main_box_color.Rotation = gradientAngle
            box_fill_gradient.Rotation = gradientAngle

            main_distance.Text = mathround(humanoid_distance) .. "m"
            -- Lower ESP elements use one centered vertical stack. This keeps
            -- distance, weapon metadata and ammunition from overlapping when
            -- individual toggles are enabled in different combinations.
            local underFontSize = math.clamp(tonumber(ESP_FONT_SIZE) or 9, 4, 24)
            local underLineHeight = underFontSize + 4
            main_distance.TextSize = underFontSize
            main_distance.Size = UDim2.fromOffset(math.max(120, math.min(320, size.X + 80)), underLineHeight)
            main_distance.TextXAlignment = Enum.TextXAlignment.Center
            main_distance.TextYAlignment = Enum.TextYAlignment.Center
            main_distance.TextScaled = false
            main_distance.TextWrapped = false
            main_weapon.TextSize = underFontSize
            main_weapon.TextXAlignment = Enum.TextXAlignment.Left
            main_weapon.TextYAlignment = Enum.TextYAlignment.Center
            main_weapon.TextScaled = false
            main_weapon.TextWrapped = false
            main_name.Text = tostring(plr_instance.Name or "")
            main_display_name.Text = tostring(plr_instance.DisplayName or plr_instance.Name or "")
            main_display_name.Position = UDim2.new(0.5, 0, 0, -32)
            if plr_instance._AvatarUserId ~= plr_instance.UserId then
                plr_instance._AvatarUserId = plr_instance.UserId
                if tonumber(plr_instance.UserId) and tonumber(plr_instance.UserId) > 0 then
                    avatar_image.Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(plr_instance.UserId) .. "&w=150&h=150"
                else
                    avatar_image.Image = ""
                end
            end
            if avatar_image.Visible then
                local avatarSize = math.clamp(settings.avatar_size or 32, 16, 64)
                avatar_image.Size = UDim2.fromOffset(avatarSize, avatarSize)
                -- Keep the square avatar directly beside the username text.
                -- TextBounds gives the rendered username width, so the image follows
                -- the text instead of being pinned to the ESP box edge.
                local usernameWidth = main_name.TextBounds.X
                local usernameCenterY = -17
                local avatarY = usernameCenterY - math.floor((avatarSize - 13) / 2)
                if settings.avatar_position == "Right" then
                    avatar_image.AnchorPoint = Vector2.new(0, 0)
                    avatar_image.Position = UDim2.new(0.5, math.floor(usernameWidth / 2) + 5, 0, avatarY)
                else
                    avatar_image.AnchorPoint = Vector2.new(1, 0)
                    avatar_image.Position = UDim2.new(0.5, -math.floor(usernameWidth / 2) - 5, 0, avatarY)
                end
            end

            do
                local weaponInfo = plr_instance.WeaponInfo
                local gameState = plr_instance.State or {}
                local gun = get_gun(plr_instance, character, humanoid)
                main_weapon.Text = gun and string.upper(tostring(gun)) or ""

                local clipSize = tonumber(type(weaponInfo) == "table" and weaponInfo.clipSize)
                    or tonumber(gameState.clipSize) or 0
                local clip = math.max(0, tonumber(gameState.clip) or 0)
                local reserve = math.max(0, tonumber(gameState.reserve) or 0)
                local hasAmmo = clipSize > 0
                local ammoRatio = hasAmmo and math.clamp(clip / clipSize, 0, 1) or 0
                local ammoColors = settings.ammo_color or {}
                local ammoTop = ammoColors[1] or Color3.fromRGB(0, 255, 42)
                local ammoMiddle = ammoColors[2] or Color3.fromRGB(255, 200, 0)
                local ammoBottom = ammoColors[3] or Color3.fromRGB(255, 0, 0)
                local ammoTopAlpha = math.clamp(tonumber(ammoColors[4]) or 0, 0, 1)
                local ammoMiddleAlpha = math.clamp(tonumber(ammoColors[5]) or 0, 0, 1)
                local ammoBottomAlpha = math.clamp(tonumber(ammoColors[6]) or 0, 0, 1)
                local ammoBarType = tostring(settings.ammo_bar_type or "Static")
                if ammoBarType ~= "Static" and ammoBarType ~= "Dynamic" and ammoBarType ~= "Gradient" then
                    ammoBarType = "Static"
                end
                local ammoBackground = settings.ammo_bar_background_color or { Color3.fromRGB(22, 22, 22), 0 }
                local ammoOutline = settings.ammo_bar_outline_color or { Color3.new(0, 0, 0), 0 }

                local showAmmoBar = settings.ammo_bar == true and hasAmmo
                local showAmmoCount = settings.ammo_count == true and hasAmmo
                local showWeapon = weapon_enabled and gun ~= nil
                local showWeaponIcon = settings.weapon_icon == true
                    and gun ~= nil and type(weaponInfo) == "table"
                    and type(weaponInfo.icon) == "string" and weaponInfo.icon ~= ""

                -- Match the reference layout: ammo bar directly beneath the box,
                -- count below the bar, then the weapon icon and weapon name.
                local stackY = 2
                local stackGap = 2
                -- Bind the Ammo Bar directly to the live ESP box width.
                -- Scale=1 makes its left and right edges track main_holder exactly
                -- as the box grows/shrinks with distance, camera angle and pose.
                local barWidth = math.max(1, tonumber(size.X) or 1)
                local barHeight = math.clamp(tonumber(settings.ammo_bar_thickness) or 2, 1, 3)
                local barGap = math.clamp(tonumber(settings.ammo_bar_gap) or 2, 0, 8)
                local barOuterHeight = barHeight

                -- Same Health Bar construction, rotated horizontally:
                -- dark track, black outline, clipped fill growing left-to-right.
                -- Use parent-relative width, not a clamped pixel width.
                ammo_bar_holder.Visible = showAmmoBar
                ammo_bar_holder.AnchorPoint = Vector2.new(0, 0)
                ammo_bar_holder.Size = UDim2.new(1, 0, 0, barOuterHeight)
                ammo_bar_holder.Position = UDim2.new(0, 0, 1, stackY)
                ammo_bar_holder.BackgroundColor3 = ammoBackground[1] or Color3.fromRGB(22, 22, 22)
                ammo_bar_holder.BackgroundTransparency = math.clamp(tonumber(ammoBackground[2]) or 0, 0, 1)
                ammo_bar_holder.ClipsDescendants = true
                ammo_bar_outline.Thickness = 1
                ammo_bar_outline.Color = ammoOutline[1] or Color3.new(0, 0, 0)
                ammo_bar_outline.Transparency = math.clamp(tonumber(ammoOutline[2]) or 0, 0, 1)
                main_ammo_bar.AnchorPoint = Vector2.new(0, 0)
                main_ammo_bar.Position = UDim2.new(0, 0, 0, 0)
                main_ammo_bar.Size = UDim2.new(1, 0, 1, 0)
                main_ammo_bar.ClipsDescendants = true
                -- Exact Health Bar flow with the fill axis rotated: Health uses
                -- AnchorPoint (0,1) and fills upward; Ammo uses (0,0) and fills rightward.
                ammo_bar_thing.AnchorPoint = Vector2.new(0, 0)
                ammo_bar_thing.Position = UDim2.new(0, 0, 0, 0)
                ammo_bar_thing.Size = UDim2.new(1, 0, 1, 0)

                -- Match Health Bar's frame-delta smoothing and reset when the
                -- observed player changes weapons (no old-magazine interpolation).
                if plr.ammoWeaponName ~= gun then
                    plr.ammoWeaponName = gun
                    plr.ammoFillRatio = ammoRatio
                end
                local previousAmmoFill = math.clamp(tonumber(plr.ammoFillRatio) or ammoRatio, 0, 1)
                local ammoSmoothAlpha = math.clamp((tonumber(delta) or (1 / 60)) * 14, 0, 1)
                local visualAmmoRatio = math.clamp(
                    previousAmmoFill + (ammoRatio - previousAmmoFill) * ammoSmoothAlpha, 0, 1
                )
                plr.ammoFillRatio = visualAmmoRatio
                ammo_bar_thing.Size = UDim2.new(visualAmmoRatio, 0, 1, 0)

                -- The color modes mirror Health Bar's Static / Dynamic /
                -- Gradient behavior. Gradient runs left-to-right so the full-
                -- full-ammo color stays at the RIGHT end of the horizontal gradient.
                local ammoTargetColor = getTargetingColor(plr_instance)
                if ammoTargetColor then
                    ammo_bar_gradient.Enabled = false
                    ammo_bar_thing.BackgroundColor3 = ammoTargetColor
                    ammo_bar_thing.BackgroundTransparency = 0
                elseif ammoBarType == "Dynamic" then
                    local dynamicAlpha = visualAmmoRatio <= 0.5
                        and (ammoBottomAlpha + (ammoMiddleAlpha - ammoBottomAlpha) * visualAmmoRatio * 2)
                        or (ammoMiddleAlpha + (ammoTopAlpha - ammoMiddleAlpha) * (visualAmmoRatio - 0.5) * 2)
                    ammo_bar_gradient.Enabled = false
                    ammo_bar_thing.BackgroundColor3 = HealthColorAt(ammoTop, ammoMiddle, ammoBottom, visualAmmoRatio)
                    ammo_bar_thing.BackgroundTransparency = math.clamp(dynamicAlpha, 0, 1)
                elseif ammoBarType == "Gradient" then
                    local leftColor, middleColor, rightColor = ammoBottom, ammoMiddle, ammoTop
                    local leftAlpha, middleAlpha, rightAlpha = ammoBottomAlpha, ammoMiddleAlpha, ammoTopAlpha
                    ammo_bar_gradient.Enabled = true
                    ammo_bar_thing.BackgroundColor3 = Color3.new(1, 1, 1)
                    ammo_bar_thing.BackgroundTransparency = 0
                    ammo_bar_gradient.Rotation = 0
                    ammo_bar_gradient.Color = ColorSequence.new{
                        ColorSequenceKeypoint.new(0, leftColor),
                        ColorSequenceKeypoint.new(0.5, middleColor),
                        ColorSequenceKeypoint.new(1, rightColor),
                    }
                    ammo_bar_gradient.Transparency = NumberSequence.new{
                        NumberSequenceKeypoint.new(0, math.clamp(leftAlpha, 0, 1)),
                        NumberSequenceKeypoint.new(0.5, math.clamp(middleAlpha, 0, 1)),
                        NumberSequenceKeypoint.new(1, math.clamp(rightAlpha, 0, 1)),
                    }
                else
                    ammo_bar_gradient.Enabled = false
                    ammo_bar_thing.BackgroundColor3 = ammoTop
                    ammo_bar_thing.BackgroundTransparency = ammoTopAlpha
                end
                if showAmmoBar then
                    stackY = stackY + barOuterHeight + barGap
                end

                ammo_count_text.Visible = showAmmoCount
                ammo_count_text.Text = string.format("%d / %d", clip, reserve)
                ammo_count_text.TextColor3 = getTargetingColor(plr_instance) or settings.ammo_count_color[1]
                ammo_count_text.TextTransparency = settings.ammo_count_color[2] or 0
                ammo_count_text.TextSize = underFontSize
                ammo_count_text.FontFace = ESP_FONT_FACE or ESP_FONT_FALLBACK
                ammo_count_text.TextScaled = false
                ammo_count_text.TextWrapped = false
                ammo_count_text.Size = UDim2.fromOffset(math.max(70, math.min(180, barWidth)), underLineHeight)
                ammo_count_text.AnchorPoint = Vector2.new(0.5, 0)
                ammo_count_text.Position = UDim2.new(0.5, 0, 1, stackY)
                if showAmmoCount then
                    stackY = stackY + underLineHeight + stackGap
                end

                -- Put the icon on its own centered row, followed by the weapon
                -- name on a separate row, matching the supplied screenshot.
                local iconSize = math.clamp(tonumber(settings.weapon_icon_size) or 36, 12, 96)
                local iconWidth = showWeaponIcon and iconSize or 0
                local iconHeight = showWeaponIcon and math.max(4, math.floor(iconSize / 3 + 0.5)) or 0
                weapon_icon_image.Visible = showWeaponIcon
                weapon_icon_image.Image = showWeaponIcon and weaponInfo.icon or ""
                weapon_icon_image.ImageColor3 = getTargetingColor(plr_instance) or settings.weapon_icon_color[1]
                weapon_icon_image.ImageTransparency = settings.weapon_icon_color[2] or 0
                weapon_icon_image.AnchorPoint = Vector2.new(0.5, 0)
                weapon_icon_image.Size = UDim2.fromOffset(iconWidth, iconHeight)
                weapon_icon_image.Position = UDim2.new(0.5, 0, 1, stackY)

                local iconEffects = ReadWeaponIconEffects()
                local iconAsset = showWeaponIcon and weaponInfo.icon or ""
                local shadowImage = plr.weapon_icon_shadow_image
                if shadowImage then
                    shadowImage.Visible = showWeaponIcon and iconEffects.Shadow
                    shadowImage.Image = iconAsset
                    shadowImage.ImageColor3 = iconEffects.ShadowColor
                    shadowImage.ImageTransparency = iconEffects.ShadowTransparency
                    shadowImage.Size = UDim2.fromOffset(iconWidth, iconHeight)
                    shadowImage.Position = UDim2.new(
                        0.5, iconEffects.ShadowOffset, 1, stackY + iconEffects.ShadowOffset
                    )
                end
                for OutlineIndex, OutlineImage in ipairs(plr.weapon_icon_outline_images or {}) do
                    local Offset = WeaponIconOutlineOffsets[OutlineIndex]
                    OutlineImage.Visible = showWeaponIcon and iconEffects.Outline
                    OutlineImage.Image = iconAsset
                    OutlineImage.ImageColor3 = iconEffects.OutlineColor
                    OutlineImage.ImageTransparency = iconEffects.OutlineTransparency
                    OutlineImage.Size = UDim2.fromOffset(iconWidth, iconHeight)
                    OutlineImage.Position = UDim2.new(
                        0.5, Offset[1] * iconEffects.OutlineThickness,
                        1, stackY + Offset[2] * iconEffects.OutlineThickness
                    )
                end
                if showWeaponIcon then
                    stackY = stackY + iconHeight + 1
                end

                main_weapon.Visible = showWeapon
                if showWeapon then
                    main_weapon.AnchorPoint = Vector2.new(0.5, 0)
                    main_weapon.TextSize = underFontSize
                    main_weapon.FontFace = ESP_FONT_FACE or ESP_FONT_FALLBACK
                    main_weapon.TextScaled = false
                    main_weapon.TextWrapped = false
                    main_weapon.Size = UDim2.fromOffset(math.max(70, math.min(220, size.X + 40)), underLineHeight)
                    main_weapon.Position = UDim2.new(0.5, 0, 1, stackY)
                    main_weapon.TextXAlignment = Enum.TextXAlignment.Center
                    main_weapon.TextColor3 = getTargetingColor(plr_instance) or settings.weapon_color[1] or Color3.new(1, 1, 1)
                    main_weapon.TextTransparency = settings.weapon_color[2] or 0
                    stackY = stackY + underLineHeight + stackGap
                end

                -- Distance remains available, but is placed after the weapon
                -- stack so it cannot push the ammo bar away from the box edge.
                if main_distance.Visible then
                    main_distance.Position = UDim2.new(0.5, 0, 1, stackY)
                    stackY = stackY + underLineHeight + stackGap
                end
            end -- scoped weapon/ammo layout locals

            local healthRatio = 0
            if humanoid_health ~= nil and humanoid_max_health and humanoid_max_health > 0 then
                healthRatio = math.clamp(humanoid_health / humanoid_max_health, 0, 1)
            end
            -- Keep the health track exactly the height of the current ESP box.
            -- Anchor the fill to the bottom edge so rounding/smoothing cannot
            -- make it extend above or below the box.
            local hpThickness = math.clamp(tonumber(settings.health_bar_thickness) or 2, 1, 3)
            local insideHealthText = settings.health_text_mode == "Inside"
            -- Distance-based spacing: far = 4 px, medium = 3 px, close = 2 px.
            local hpGap = humanoid_distance >= 150 and 3 or (humanoid_distance >= 60 and 3 or 3)
            health_bar_holder.Size = UDim2.new(0, hpThickness, 1, 0)
            health_bar_holder.Position = UDim2.new(0, -(hpThickness + hpGap), 0, 0)
            -- The fill stays clipped to the narrow track. In Inside mode only
            -- the text may overflow horizontally over the track.
            health_bar_holder.ClipsDescendants = not insideHealthText
            local healthBackground = settings.health_bar_background_color or { Color3.fromRGB(22, 22, 22), 0 }
            local healthOutline = settings.health_bar_outline_color or { Color3.new(0, 0, 0), 0 }
            health_bar_holder.BackgroundColor3 = healthBackground[1] or Color3.fromRGB(22, 22, 22)
            health_bar_holder.BackgroundTransparency = math.clamp(tonumber(healthBackground[2]) or 0, 0, 1)
            health_bar_outline.Color = healthOutline[1] or Color3.new(0, 0, 0)
            health_bar_outline.Transparency = math.clamp(tonumber(healthOutline[2]) or 0, 0, 1)
            main_health_bar.Size = UDim2.new(1, 0, 1, 0)
            main_health_bar.ClipsDescendants = true
            -- Keep smoothing state outside the GUI Size property. This avoids
            -- frame-to-frame feedback when the track/text is reparented or resized.
            if plr.healthFillCharacter ~= character then
                plr.healthFillCharacter = character
                plr.healthFillRatio = healthRatio
            end
            local previousFill = math.clamp(tonumber(plr.healthFillRatio) or healthRatio, 0, 1)
            local healthDelta = math.clamp(tonumber(delta) or (1 / 60), 0, 0.12)
            local smoothAlpha = 1 - math.exp(-healthDelta * 10)
            local smoothedFill = math.clamp(previousFill + (healthRatio - previousFill) * smoothAlpha, 0, 1)
            if math.abs(healthRatio - smoothedFill) < 0.0005 then
                smoothedFill = healthRatio
            end
            plr.healthFillRatio = smoothedFill
            health_bar_thing.AnchorPoint = Vector2.new(0, 1)
            health_bar_thing.Size = UDim2.new(1, 0, smoothedFill, 0)
            health_bar_thing.Position = UDim2.new(0, 0, 1, 0)
            -- Keep the health number at its configured font size at every distance.
            do
                local hpTextSize = tonumber(ESP_HEALTH_FONT_SIZE) or tonumber(ESP_FONT_SIZE) or 8
                main_health_text.TextSize = hpTextSize
                main_health_text.Size = UDim2.fromOffset(48, hpTextSize + 4)
                main_health_text.TextScaled = false
                main_health_text.TextWrapped = false
            end
            main_health_text.TextYAlignment = Enum.TextYAlignment.Center
            if insideHealthText then
                main_health_text.Parent = health_bar_holder
                main_health_text.AnchorPoint = Vector2.new(0.5, 0.5)
                main_health_text.TextXAlignment = Enum.TextXAlignment.Center
                main_health_text.Position = UDim2.new(0.5, 0, 1 - smoothedFill, 0)
                main_health_text.ZIndex = 10
            else
                health_bar_holder.ClipsDescendants = true
                main_health_text.Parent = main_holder
                main_health_text.AnchorPoint = Vector2.new(1, 0.5)
                main_health_text.TextXAlignment = Enum.TextXAlignment.Right
                main_health_text.Position = UDim2.new(0, -(hpThickness + hpGap + 2), 1 - smoothedFill, 0)
            end
            main_health_text.Text = humanoid_health and tostring(math.ceil(humanoid_health)) or "???"
            main_health_text.Visible = settings.health_bar and settings.health_text and humanoid_health ~= nil and humanoid_max_health ~= nil and humanoid_health < humanoid_max_health

            health_bar_thing.BackgroundTransparency = settings.health_bar_color[4] or 0
            local targetColor = getTargetingColor(plr_instance)
            if targetColor then
                main_health_bar_color.Enabled = false
                main_health_bar_color.Parent = nil
                health_bar_thing.BackgroundColor3 = targetColor
            else
                -- Visible picker order is bottom/middle/top; profile storage is top/middle/bottom.
                local healthTop = settings.health_bar_color[1] or Color3.fromRGB(0, 255, 42)
                local healthMiddle = settings.health_bar_color[2] or Color3.fromRGB(255, 200, 0)
                local healthBottom = settings.health_bar_color[3] or Color3.fromRGB(255, 0, 0)
                local barStyle = settings.health_bar_type or "Dynamic"
                if barStyle == "Dynamic" then
                    main_health_bar_color.Enabled = false
                    main_health_bar_color.Parent = nil
                    health_bar_thing.BackgroundColor3 = HealthColorAt(healthTop, healthMiddle, healthBottom, healthRatio)
                    local a,b,c=settings.health_bar_color[4] or 0,settings.health_bar_color[5] or 0,settings.health_bar_color[6] or 0
                    health_bar_thing.BackgroundTransparency=healthRatio<=.5 and (c+(b-c)*healthRatio*2) or (b+(a-b)*(healthRatio-.5)*2)
                elseif barStyle == "Gradient" then
                    main_health_bar_color.Parent = health_bar_thing
                    main_health_bar_color.Enabled = true
                    health_bar_thing.BackgroundColor3 = Color3.new(1, 1, 1)
                    main_health_bar_color.Color = ColorSequence.new{
                        ColorSequenceKeypoint.new(0, healthTop),
                        ColorSequenceKeypoint.new(0.5, healthMiddle),
                        ColorSequenceKeypoint.new(1, healthBottom),
                    }
                    main_health_bar_color.Rotation = 90
                    health_bar_thing.BackgroundTransparency=0
                    main_health_bar_color.Transparency=NumberSequence.new{NumberSequenceKeypoint.new(0,settings.health_bar_color[4] or 0),NumberSequenceKeypoint.new(.5,settings.health_bar_color[5] or 0),NumberSequenceKeypoint.new(1,settings.health_bar_color[6] or 0)}
                else
                    main_health_bar_color.Enabled = false
                    main_health_bar_color.Parent = nil
                    -- Static mode uses the full-health (top) color picker.
                    health_bar_thing.BackgroundColor3 = healthTop
                end
            end
            main_health_text.TextColor3 = targetColor or settings.health_text_color[1]
            main_health_text.TextTransparency = targetColor and 0 or (settings.health_text_color[2] or 0)



-- Vec2 skeleton_order / pair construction; project the pairs into the same UI
-- surface as the box, so it also works over Clarity's WorldModel preview.
local n=0
if update_skeleton and plr_instance.Preview then
    for part_name,info in pairs(cache) do
        local parent_info=cache[skeleton_order[part_name]]
        if parent_info then
            local a=_cam:WorldToViewportPoint(info[1].Position)
            local b=_cam:WorldToViewportPoint(parent_info[1].Position)
            if a.Z>0 and b.Z>0 then
                n+=1
                local line=skeletonLines[n]
                if not line then line=esp.create_obj('Frame',{Parent=main_holder,BorderSizePixel=0,AnchorPoint=Vector2.new(.5,.5),ZIndex=6},obj);skeletonLines[n]=line end
                local av,bv=Vector2.new(a.X,a.Y),Vector2.new(b.X,b.Y)
                local d=bv-av;local middle=(av+bv)*.5-pos
                line.Position=UDim2.fromOffset(middle.X,middle.Y)
                line.Size=UDim2.fromOffset(d.Magnitude,1)
                line.Rotation=math.deg(math.atan2(d.Y,d.X))
                line.BackgroundColor3=settings.skeleton_color[1];line.BackgroundTransparency=settings.skeleton_color[2];line.Visible=true
            end
        end
    end
end
for i=n+1,#skeletonLines do skeletonLines[i].Visible=false end
if not plr_instance.Preview then
    main_wireframe:Clear()
    main_wireframe.Visible=update_skeleton and main_holder.Visible
    if update_skeleton then
        -- Original vec2 root-relative WireframeHandleAdornment renderer.
        local root_pos=root.CFrame
        main_wireframe.Adornee=root
        local points,counter={},0
        for part_name,info in pairs(cache) do
            local parent_part=skeleton_order[part_name]
            local parent_info=parent_part and cache[parent_part]
            if not parent_info then continue end
            points[counter+1]=_VectorToObjectSpace(root_pos,info[1].Position-root_pos.Position)
            points[counter+2]=_VectorToObjectSpace(root_pos,parent_info[1].Position-root_pos.Position)
            counter+=2
        end
        main_wireframe:AddLines(points)
    end
end
-- Alpha is opacity in Clarity and transparency in vec2. Keep effects coupled.
for _,text in ipairs({main_distance,main_weapon,ammo_count_text,main_health_text}) do
    text.TextStrokeTransparency=text.TextTransparency
end
local iconAlpha=weapon_icon_image.ImageTransparency
plr.weapon_icon_shadow_image.ImageTransparency=1-(1-iconAlpha)*(1-.35)
for _,outline in ipairs(plr.weapon_icon_outline_images) do outline.ImageTransparency=iconAlpha end
local hpAlpha=settings.health_bar_type=='Gradient' and math.min(settings.health_bar_color[4],settings.health_bar_color[5],settings.health_bar_color[6]) or health_bar_thing.BackgroundTransparency
health_bar_outline.Transparency=1-.35*(1-hpAlpha)
health_bar_holder.BackgroundTransparency=1-.35*(1-hpAlpha)
local ammoAlpha=settings.ammo_bar_type=='Gradient' and math.min(settings.ammo_color[4],settings.ammo_color[5],settings.ammo_color[6]) or ammo_bar_thing.BackgroundTransparency
ammo_bar_outline.Transparency=1-.35*(1-ammoAlpha)
ammo_bar_holder.BackgroundTransparency=1-.35*(1-ammoAlpha)
local function effectAlpha(outlineGradient,trackGradient,outline,track,palette,gradientMode,reverse)
    outlineGradient.Enabled=gradientMode;trackGradient.Enabled=gradientMode
    if gradientMode then
        local a,b,c=palette[4] or 0,palette[5] or 0,palette[6] or 0
        if reverse then a,c=c,a end
        local sequence=NumberSequence.new{NumberSequenceKeypoint.new(0,a),NumberSequenceKeypoint.new(.5,b),NumberSequenceKeypoint.new(1,c)}
        outlineGradient.Transparency=sequence;trackGradient.Transparency=sequence
        outline.Transparency=.65;track.BackgroundTransparency=.65
    end
end
effectAlpha(hpOutlineAlpha,hpTrackAlpha,health_bar_outline,health_bar_holder,settings.health_bar_color,settings.health_bar_type=='Gradient',false)
effectAlpha(ammoOutlineAlpha,ammoTrackAlpha,ammo_bar_outline,ammo_bar_holder,settings.ammo_color,settings.ammo_bar_type=='Gradient',true)

SyncEspNameShadow(main_name)
end
plr:forceupdate()
end

destroy_esp=function(proxy)
    local plr=loaded_plrs[proxy];if not plr then return end
    for _,c in ipairs(plr.connections) do c:Disconnect() end
    for _,o in ipairs(plr.obj) do o:Destroy() end
    loaded_plrs[proxy]=nil
end

    -- Model-first adapter for this experience.
    -- Live parts provide box dimensions and skeleton shape. Server Check optionally
    -- offsets the existing Vec2 overlay to the snapshot's authoritative server origin.
    -- Health, team, weapon and ammo data are acquired independently of this toggle.
    local function makeGamePlayerProxy(model)
        local added = Instance.new("BindableEvent")
        local removing = Instance.new("BindableEvent")
        TrackRuntimeObject(added)
        TrackRuntimeObject(removing)
        return {
            Model = model,
            Slot = nil,
            Name = model and model.Name or "Player",
            DisplayName = model and model.Name or "Player",
            UserId = 0,
            Team = nil,
            TeamColor = nil,
            Character = nil,
            State = {},
            WeaponInfo = nil,
            VisualsOff = false,
            CharacterAdded = added.Event,
            CharacterRemoving = removing.Event,
            _CharacterAddedEvent = added,
            _CharacterRemovingEvent = removing,
            _AvatarUserId = nil,
        }
    end

    local function setGameProxyCharacter(proxy, body)
        if proxy.Character == body then return end
        local previous = proxy.Character
        if previous and proxy._CharacterRemovingEvent then
            pcall(function() proxy._CharacterRemovingEvent:Fire(previous) end)
        end
        proxy.Character = body
        if body and proxy._CharacterAddedEvent then
            pcall(function() proxy._CharacterAddedEvent:Fire(body) end)
        end
    end

    local GameModelFieldAliases = {
        health = { health=true, currenthealth=true, ihealth=true, healthcurrent=true },
        armor = { armor=true, iarmor=true, armour=true, currentarmor=true },
        flags = { flags=true, playerflags=true, iflags=true },
        weaponId = { weaponid=true, weapon_id=true, weapon=true, heldweaponid=true, iweaponid=true, equippedweaponid=true },
        weaponKey = { weaponkey=true, itemid=true, iitemid=true, itemkey=true, helditemid=true },
        weaponName = { weaponname=true, weapon_name=true, heldweapon=true, itemname=true, displayweaponname=true },
        weaponInfo = { weaponinfo=true, weaponmetadata=true, heldweaponinfo=true },
        clip = { clip=true, ammo=true, currentammo=true, magazine=true, iclip=true, icliplocal=true, currentclip=true, clipammo=true, magazineammo=true, roundsinmagazine=true },
        reserve = { reserve=true, reserveammo=true, totalreserve=true, backupammo=true, ireserve=true, reservecount=true, spareammo=true },
        clipSize = { clipsize=true, magazinesize=true, maxclip=true, maxammo=true, magazinecapacity=true, ammocapacity=true, capacity=true },
        duck = { duck=true, duckamount=true, crouchamount=true },
        team = { team=true, teamname=true, teamid=true },
        visualsOff = { visualsoff=true, espdisabled=true, hideesp=true },
        dead = { dead=true, isdead=true, idead=true, deadstate=true, eliminated=true },
        alive = { alive=true, isalive=true },
        icon = { weaponicon=true, icon=true, iconid=true, weaponiconid=true },
    }

    local function applyModelField(state, rawName, value)
        if value == nil then return end
        local key = string.lower(tostring(rawName)):gsub("[%s_%-]", "")
        for field, aliases in pairs(GameModelFieldAliases) do
            if aliases[key] then
                if field == "weaponId" and type(value) == "table" then
                    state.weaponInfo = value
                    state.weaponName = value.name or value.Name or value.displayName or value.DisplayName
                    state.weaponKey = value.id or value.Id or value.key or value.Key
                elseif field == "weaponId" and tonumber(value) == nil then
                    state.weaponName = tostring(value)
                elseif field == "weaponKey" then
                    state.weaponKey = tostring(value)
                elseif field == "weaponInfo" and type(value) == "table" then
                    state.weaponInfo = value
                elseif field == "health" or field == "armor" or field == "flags"
                    or field == "weaponId" or field == "clip" or field == "reserve"
                    or field == "clipSize" or field == "duck" then
                    local numeric = tonumber(value)
                    if numeric ~= nil then state[field] = numeric end
                elseif field == "visualsOff" or field == "dead" or field == "alive" then
                    state[field] = value == true or value == 1
                else
                    state[field] = value
                end
                return
            end
        end
    end

    local function readModelPlayerState(model, body, partContainer)
        local state = {}
        local function readAttributes(container)
            if not container or typeof(container) ~= "Instance" then return end
            local ok, attributes = pcall(function() return container:GetAttributes() end)
            if ok and type(attributes) == "table" then
                for name, value in pairs(attributes) do
                    applyModelField(state, name, value)
                end
            end
        end
        readAttributes(model)
        readAttributes(body)
        if partContainer ~= body then readAttributes(partContainer) end

        if model and typeof(model) == "Instance" then
            local ok, descendants = pcall(function() return model:GetDescendants() end)
            if ok and type(descendants) == "table" then
                for _, object in ipairs(descendants) do
                    if object and object:IsA("ValueBase") then
                        local valueOK, value = pcall(function() return object.Value end)
                        if valueOK then applyModelField(state, object.Name, value) end
                    end
                end
            end
        end
        return state
    end

    readProxyDeathState = function(proxy, humanoid)
        local state = proxy and proxy.State
        if type(state) == "table" then
            if state.dead ~= nil then return state.dead == true, true end
            if state.alive ~= nil then return state.alive ~= true, true end
            local health = tonumber(state.health)
            if health ~= nil then return health <= 0, true end
        end
        if humanoid then
            local ok, health = pcall(function() return tonumber(humanoid.Health) end)
            if ok and health ~= nil then return health <= 0, true end
        end
        return false, false
    end

    local function readCategoryToggle(category, flag, defaultValue)
        local groups = Library and Library.Flags
        local group = type(groups) == "table" and groups[category]
        local control = type(group) == "table" and group[flag]
        if not control then return defaultValue end
        local ok, value = pcall(function() return control.Value end)
        if ok and value ~= nil then return value == true end
        return defaultValue
    end

    local function getEspCategory(proxy)
        return esp_table.get_team(proxy) and "Team" or "Enemy"
    end

    local function ensureWeaponCatalog()
        if GameESPBridge.Initialized then return true end
        local replicated = game:GetService("ReplicatedStorage")
        local gameFolder = replicated:FindFirstChild("Game")
        local weaponsModule = gameFolder and gameFolder:FindFirstChild("Weapons")
        if not weaponsModule then return false end
        local ok, weapons = pcall(require, weaponsModule)
        if not ok or type(weapons) ~= "table" then return false end
        GameESPBridge.Weapons = weapons
        GameESPBridge.Initialized = true
        return true
    end

    -- Load the game's local Roster and optional PlayerList metadata helper.
    -- Snap/Roster feeds are read continuously; Server Check only selects position.
    local function ensureLocalPlayerMetadata()
        local replicated = game:GetService("ReplicatedStorage")
        local gameFolder = replicated:FindFirstChild("Game")
        if not GameESPBridge.SkeetUI then
            local skeetModule = replicated:FindFirstChild("SkeetUI")
            if skeetModule then
                local ok, result = pcall(require, skeetModule)
                if ok and type(result) == "table" then GameESPBridge.SkeetUI = result end
            end
        end
        if not GameESPBridge.PlayerList then
            local listModule = gameFolder and gameFolder:FindFirstChild("PlayerList")
            if listModule then
                local ok, result = pcall(require, listModule)
                if ok and type(result) == "table" and type(result.Get) == "function" then
                    GameESPBridge.PlayerList = result
                end
            end
        end
        if type(GameESPBridge.Roster) ~= "table" and GameESPBridge.SkeetUI
            and type(GameESPBridge.SkeetUI.Roster) == "table" then
            GameESPBridge.Roster = GameESPBridge.SkeetUI.Roster
        end
        return GameESPBridge.PlayerList ~= nil or GameESPBridge.Roster ~= nil
    end

    local function disconnectGameDataPipeline()
        if GameESPBridge.SnapConnection then
            pcall(function() GameESPBridge.SnapConnection:Disconnect() end)
        end
        if GameESPBridge.RosterConnection then
            pcall(function() GameESPBridge.RosterConnection:Disconnect() end)
        end
        GameESPBridge.SnapConnection = nil
        GameESPBridge.RosterConnection = nil
        GameESPBridge.GameDataPipelineActive = false
        table.clear(GameESPBridge.Snapshots)
        GameESPBridge.Roster = nil
    end

    local function updateGameDataPipeline()
        -- Game data is continuously read, regardless of the Server Check toggle.
        if GameESPBridge.GameDataPipelineActive then return true end

        local replicated = game:GetService("ReplicatedStorage")
        local gameFolder = replicated:FindFirstChild("Game")
        local netModule = gameFolder and gameFolder:FindFirstChild("Net")
        local skeetModule = replicated:FindFirstChild("SkeetUI")
        local playerListModule = gameFolder and gameFolder:FindFirstChild("PlayerList")
        if not (netModule and skeetModule) then
            return false
        end

        local netOK, net = pcall(require, netModule)
        local uiOK, skeetUI = pcall(require, skeetModule)
        local listOK, playerList = false, nil
        if playerListModule then
            listOK, playerList = pcall(require, playerListModule)
        end
        if not netOK or type(net) ~= "table" or type(net.UnpackSnap) ~= "function"
            or type(net.Remotes) ~= "function" then
            return false
        end
        if not uiOK or type(skeetUI) ~= "table" then
            return false
        end
        if not listOK or type(playerList) ~= "table" or type(playerList.Get) ~= "function" then
            playerList = nil -- Optional metadata only; does not gate Snap/Roster decoding.
        end

        local remotesOK, remotes = pcall(net.Remotes)
        if not remotesOK or type(remotes) ~= "table" then return false end
        local snapRemote = remotes.Snap
        local rosterRemote = remotes.Roster
        if not (snapRemote and snapRemote.OnClientEvent) then return false end

        GameESPBridge.Net = net
        GameESPBridge.SkeetUI = skeetUI
        GameESPBridge.PlayerList = playerList
        GameESPBridge.Roster = type(skeetUI.Roster) == "table" and skeetUI.Roster or nil

        GameESPBridge.SnapConnection = TrackConnection(snapRemote.OnClientEvent:Connect(function(packet)
            local decodeOK, decoded = pcall(net.UnpackSnap, packet)
            if not decodeOK or type(decoded) ~= "table" or type(decoded.others) ~= "table" then return end
            for _, state in pairs(decoded.others) do
                local slot = tonumber(state and state.slot)
                if slot then
                    local serverOrigin = state and state.origin
                    if typeof(serverOrigin) == "CFrame" then
                        serverOrigin = serverOrigin.Position
                    end
                    if typeof(serverOrigin) ~= "Vector3" then
                        serverOrigin = nil
                    end
                    GameESPBridge.Snapshots[slot] = {
                        source = "Game.Net.UnpackSnap",
                        receivedAt = os.clock(),
                        tick = tonumber(decoded.tick),
                        slot = slot,
                        origin = serverOrigin,
                        flags = tonumber(state.flags),
                        health = tonumber(state.health),
                        armor = tonumber(state.armor),
                        weaponId = tonumber(state.weaponId),
                        clip = tonumber(state.clip),
                        reserve = tonumber(state.reserve),
                        duck = tonumber(state.duckAmount) or 0,
                    }
                end
            end
        end))

        if rosterRemote and rosterRemote.OnClientEvent then
            GameESPBridge.RosterConnection = TrackConnection(rosterRemote.OnClientEvent:Connect(function(incomingRoster)
                if type(incomingRoster) ~= "table" then return end
                local normalized = {}
                for rawSlot, record in pairs(incomingRoster) do
                    local slot = tonumber(rawSlot)
                    if slot and type(record) == "table" then normalized[slot] = record end
                end
                for slot in pairs(GameESPBridge.Snapshots) do
                    if normalized[slot] == nil then GameESPBridge.Snapshots[slot] = nil end
                end
                GameESPBridge.Roster = normalized
            end))
        end

        GameESPBridge.GameDataPipelineActive = true
        return true
    end

    local function findPlayerObjectByName(name)
        local direct = esp_plrs:FindFirstChild(name)
        if direct and direct:IsA("Player") then return direct end
        for _, player in ipairs(esp_plrs:GetPlayers()) do
            if player.Name == name then return player end
        end
        return nil
    end

    local function findServerRecord(name, model)
        local modelSlot
        pcall(function()
            modelSlot = tonumber(model:GetAttribute("Slot")) or tonumber(model:GetAttribute("PlayerSlot"))
        end)
        local roster = GameESPBridge.Roster
        if type(roster) == "table" then
            if modelSlot then
                local direct = roster[modelSlot] or roster[tostring(modelSlot)]
                if type(direct) == "table" then
                    local directName = tostring(direct.name or direct.Name or direct.username or direct.Username or "")
                    if directName == "" or directName == name then return modelSlot, direct end
                end
            end
            for rawSlot, record in pairs(roster) do
                if type(record) == "table" then
                    local recordName = tostring(record.name or record.Name or record.username or record.Username or "")
                    if recordName == name then
                        return tonumber(rawSlot) or tonumber(record.slot) or tonumber(record.Slot) or modelSlot, record
                    end
                end
            end
        end
        return modelSlot, nil
    end

    -- Resolve a comparable body root from either the live game rig or the Roblox Character.
    local function findComparableRigRoot(model)
        if not model then return nil end
        for _, partName in ipairs({
            "HumanoidRootPart", "LowerTorso", "UpperTorso", "Torso",
            "RootPart", "Root", "Head"
        }) do
            local part
            pcall(function() part = model:FindFirstChild(partName, true) end)
            if part and part:IsA("BasePart") then return part end
        end
        local primary
        pcall(function()
            if model:IsA("Model") then primary = model.PrimaryPart end
        end)
        if primary and primary:IsA("BasePart") then return primary end
        local firstPart
        pcall(function() firstPart = model:FindFirstChildWhichIsA("BasePart", true) end)
        return firstPart
    end

    -- Some places keep a separate rendered rig in Workspace.Players rather than
    -- assigning that model as Player.Character. In that case names/attributes may
    -- be absent, but the local rendered rig tracks the Roblox Character's body pose.
    local function matchesLocalCharacterPose(model)
        local localPlayer = esp_lplr
        local localCharacter
        pcall(function() localCharacter = localPlayer and localPlayer.Character end)
        if not model or not localCharacter then return false end
        if model == localCharacter then return true end
        local relatedOK, related = pcall(function()
            return model:IsDescendantOf(localCharacter) or localCharacter:IsDescendantOf(model)
        end)
        if relatedOK and related then return true end

        local modelRoot = findComparableRigRoot(model)
        local characterRoot = findComparableRigRoot(localCharacter)
        if not modelRoot or not characterRoot then return false end

        local distance
        local facingDot
        local poseOK = pcall(function()
            distance = (modelRoot.Position - characterRoot.Position).Magnitude
            facingDot = modelRoot.CFrame.LookVector:Dot(characterRoot.CFrame.LookVector)
        end)
        if not poseOK or type(distance) ~= "number" then return false end

        -- Exact/same-tick clone match: strongest signal, even if part names differ.
        if distance <= 0.18 and (facingDot == nil or facingDot >= 0.55) then
            return true
        end

        -- For slightly interpolated replicas, require multiple body parts to track
        -- the same pose. This avoids excluding an enemy merely standing nearby.
        local matchingParts = 0
        for _, partName in ipairs({ "Head", "UpperTorso", "LowerTorso", "Torso", "HumanoidRootPart" }) do
            local localPart, targetPart
            pcall(function()
                localPart = localCharacter:FindFirstChild(partName, true)
                targetPart = model:FindFirstChild(partName, true)
            end)
            if localPart and targetPart and localPart:IsA("BasePart") and targetPart:IsA("BasePart") then
                local samePose = false
                pcall(function()
                    samePose = (localPart.Position - targetPart.Position).Magnitude <= 1.1
                end)
                if samePose then matchingParts += 1 end
            end
        end
        return distance <= 1.1 and matchingParts >= 2
            and (facingDot == nil or facingDot >= 0.55)
    end

    -- This place's own GameClient creates synthetic rigs under workspace.Players.
    -- Remote rigs use the roster username as Model.Name, but the local rendered
    -- body is explicitly named "Local"; the optional local decoy is "LocalFake".
    -- This is the authoritative discriminator for this place. Do not use pose
    -- proximity for models in this folder: an enemy can stand beside the local rig.
    local function isGameClientLocalRig(model)
        if not model or typeof(model) ~= "Instance" then return false end

        local playersFolder = esp_workspace:FindFirstChild("Players")
        if not playersFolder or model.Parent ~= playersFolder then return false end

        local rigName = tostring(model.Name or "")
        if rigName ~= "Local" and rigName ~= "LocalFake" then
            -- Every other direct child of this folder is a roster-backed remote rig.
            return false
        end

        -- Avoid excluding a real remote player if their Roblox username happens
        -- to match one of the game's internal local-rig labels.
        local matchingPlayer = findPlayerObjectByName(rigName)
        return matchingPlayer == nil or matchingPlayer == esp_lplr
    end

    -- Identify the local user's rig. This place's Workspace.Players convention
    -- is checked first; generic Player/Character/UserId/Slot identity is retained
    -- for ordinary Roblox character models outside that synthetic-rig folder.
    local function isLocalGamePlayerRig(model, name, modelSlot, localSlot)
        local localPlayer = esp_lplr
        if not localPlayer or not model then return false end

        local playersFolder = esp_workspace:FindFirstChild("Players")
        if playersFolder and model.Parent == playersFolder then
            return isGameClientLocalRig(model)
        end

        local localName = tostring(localPlayer.Name or "")
        local localDisplayName = tostring(localPlayer.DisplayName or "")
        local localUserId = tonumber(localPlayer.UserId)
        local localNames = {}
        if localName ~= "" then localNames[string.lower(localName)] = true end
        if localDisplayName ~= "" then localNames[string.lower(localDisplayName)] = true end

        local candidateNames = { tostring(name or ""), tostring(model.Name or "") }
        for _, candidate in ipairs(candidateNames) do
            local lowered = string.lower(candidate)
            if lowered ~= "" and (localNames[lowered]
                or (localUserId and candidate == tostring(localUserId))) then
                return true
            end
            if candidate ~= "" then
                local playerObject = findPlayerObjectByName(candidate)
                if playerObject == localPlayer then return true end
            end
        end

        local character
        pcall(function() character = localPlayer.Character end)
        if character then
            if model == character then return true end
            local relatedOK, related = pcall(function()
                return model:IsDescendantOf(character) or character:IsDescendantOf(model)
            end)
            if relatedOK and related then return true end
        end
        local characterPlayerOK, characterPlayer = pcall(function()
            return esp_plrs:GetPlayerFromCharacter(model)
        end)
        if characterPlayerOK and characterPlayer == localPlayer then return true end

        -- Search identity attributes and ValueBases on the outer rig and its nested Body/Proxy parts.
        if localUserId then
            local userIdKeys = {
                userid = true, playeruserid = true, owneruserid = true,
                iuserid = true, creatoruserid = true, accountuserid = true,
            }
            local nameKeys = {
                username = true, playername = true, ownername = true,
                accountname = true, displayname = true, playerdisplayname = true,
            }
            local containers = { model }
            local descendantsOK, descendants = pcall(function() return model:GetDescendants() end)
            if descendantsOK and type(descendants) == "table" then
                for _, object in ipairs(descendants) do
                    containers[#containers + 1] = object
                end
            end
            for _, container in ipairs(containers) do
                if container and typeof(container) == "Instance" then
                    local attributesOK, attributes = pcall(function() return container:GetAttributes() end)
                    if attributesOK and type(attributes) == "table" then
                        for attributeName, attributeValue in pairs(attributes) do
                            local key = string.lower(tostring(attributeName)):gsub("[%s_%-]", "")
                            if userIdKeys[key] and tonumber(attributeValue) == localUserId then
                                return true
                            elseif nameKeys[key] and localNames[string.lower(tostring(attributeValue))] then
                                return true
                            end
                        end
                    end
                    if container:IsA("ObjectValue") then
                        local value
                        pcall(function() value = container.Value end)
                        if value == localPlayer or (character and value == character) then return true end
                    elseif container:IsA("ValueBase") then
                        local key = string.lower(tostring(container.Name)):gsub("[%s_%-]", "")
                        local value
                        pcall(function() value = container.Value end)
                        if userIdKeys[key] and tonumber(value) == localUserId then
                            return true
                        elseif nameKeys[key] and localNames[string.lower(tostring(value))] then
                            return true
                        end
                    end
                end
            end
        end

        local resolvedSlot, rosterRecord = findServerRecord(tostring(name or model.Name or ""), model)
        resolvedSlot = resolvedSlot or modelSlot
        if localSlot and resolvedSlot and tonumber(resolvedSlot) == tonumber(localSlot) then
            return true
        end

        if type(rosterRecord) == "table" and localUserId then
            local rosterUserId = tonumber(rosterRecord.userId or rosterRecord.UserId
                or rosterRecord.userid or rosterRecord.UserID or rosterRecord.playerUserId
                or rosterRecord.ownerUserId or rosterRecord.PlayerUserId)
            if rosterUserId and rosterUserId == localUserId then return true end
        end
        if type(rosterRecord) == "table" then
            local rosterName = tostring(rosterRecord.name or rosterRecord.Name
                or rosterRecord.username or rosterRecord.Username or "")
            local rosterDisplayName = tostring(rosterRecord.displayName or rosterRecord.DisplayName or "")
            if localNames[string.lower(rosterName)]
                or (rosterDisplayName ~= "" and localNames[string.lower(rosterDisplayName)]) then
                return true
            end
        end

        return matchesLocalCharacterPose(model)
    end

    -- Shared guard for model ESP, arrows and NPC fallback. Called again at render
    -- time because the game's roster/attributes may arrive after the first scan.
    esp_table.is_local_player_proxy = function(proxy)
        if not proxy then return false end
        if proxy.CSSNative then
            return proxy.Owner == esp_lplr or proxy.Character == esp_lplr.Character
        end
        if proxy == esp_lplr then return true end
        local model = proxy.Model or proxy.Character or proxy
        if not model or typeof(model) ~= "Instance" then return false end
        local proxyName = tostring(proxy.Name or model.Name or "")
        local proxySlot = tonumber(proxy.Slot)
        return isLocalGamePlayerRig(model, proxyName, proxySlot, GameESPBridge.LocalSlot) == true
    end

    local function mergeMissingState(primary, fallback)
        if type(primary) ~= "table" then primary = {} end
        if type(fallback) == "table" then
            for key, value in pairs(fallback) do
                if primary[key] == nil and key ~= "origin" then
                    primary[key] = value
                end
            end
        end
        return primary
    end

    local function normalizeLocalMetadata(raw)
        local normalized = {}
        if type(raw) ~= "table" then return normalized end
        for key, value in pairs(raw) do
            applyModelField(normalized, key, value)
        end
        for _, nestedName in ipairs({ "state", "State", "data", "Data", "playerState", "PlayerState" }) do
            local nested = raw[nestedName]
            if type(nested) == "table" then
                for key, value in pairs(nested) do
                    applyModelField(normalized, key, value)
                end
            end
        end
        return normalized
    end

    local function readLocalPlayerMetadata(slot, rosterRecord)
        local localState = normalizeLocalMetadata(rosterRecord)
        local playerList = GameESPBridge.PlayerList
        if slot and playerList and type(playerList.Get) == "function" then
            local ok, playerState = pcall(playerList.Get, slot, rosterRecord)
            if ok and type(playerState) == "table" then
                localState = mergeMissingState(localState, normalizeLocalMetadata(playerState))
            end
        end
        return localState
    end

    local function getRosterTeam(record)
        if type(record) ~= "table" then return nil end
        return normalizeEspTeamValue(record.team or record.Team or record.teamName
            or record.TeamName or record.teamId or record.TeamId or record.faction)
    end

    -- CSS Zombie Survival uses native Characters and ZombieBots, not Game.Rig.
    local function refreshCSSPlayers()
        local present = {}
        local function visit(model, owner)
            if not model or model == esp_lplr.Character or owner == esp_lplr
                or not model:IsDescendantOf(esp_workspace)
                or model:GetAttribute("SourceNativeCorpse") == true then return end
            local humanoid = model:FindFirstChildOfClass("Humanoid")
            if not humanoid then return end
            present[model] = true
            local proxy = GameESPBridge.Proxies[model]
            if not proxy then
                proxy = makeGamePlayerProxy(model)
                proxy.CSSNative = true
                GameESPBridge.Proxies[model] = proxy
            end
            proxy.Owner = owner
            proxy.Name = owner and owner.Name or model.Name
            proxy.DisplayName = owner and owner.DisplayName or model.Name
            proxy.UserId = owner and owner.UserId or 0
            proxy.Team = owner and owner.Team or nil
            proxy.TeamColor = owner and owner.TeamColor or nil
            proxy.Role = (owner and owner:GetAttribute("RoundRole"))
                or model:GetAttribute("RoundRole") or (not owner and "Zombie" or nil)
            proxy.Humanoid = humanoid
            local parts = {}
            -- Direct R15/R6 parts take priority over accessory/weapon descendants.
            for _, part in ipairs(model:GetChildren()) do
                if part:IsA("BasePart") then parts[part.Name] = part end
            end
            local skeleton = model:FindFirstChild("SourceNativeSkeleton")
            if skeleton then
                for _, part in ipairs(skeleton:GetDescendants()) do
                    if part:IsA("BasePart") and not parts[part.Name] then parts[part.Name] = part end
                end
            end
            proxy.RigData = {parts = parts, Model = model, Container = model}
            setGameProxyCharacter(proxy, model)
            proxy.State = {health = humanoid.Health, maxHealth = humanoid.MaxHealth,
                dead = humanoid.Health <= 0, team = proxy.Role}
            local tool = model:FindFirstChildOfClass("Tool")
            proxy.WeaponInfo = nativeWeaponInfo(tool, model)
            if tool then
                proxy.State.weaponName = tool.Name
                proxy.State.clip = tonumber(tool:GetAttribute("CurrentMag"))
                proxy.State.reserve = tonumber(tool:GetAttribute("CurrentReserve"))
                local toolState=readModelPlayerState(tool,tool,tool)
                proxy.State=mergeMissingState(proxy.State,toolState)
                proxy.State.clip=proxy.State.clip or tonumber(tool:GetAttribute("Ammo"))
                proxy.State.clipSize=proxy.WeaponInfo and proxy.WeaponInfo.clipSize
            end
            local dead = humanoid.Health <= 0
            proxy._DeathObserved = dead
            proxy._DeathFadeAllowed = dead and readCategoryToggle(getEspCategory(proxy), "Esp Dead Fade", true)
            if not dead and loaded_plrs[proxy] then loaded_plrs[proxy]:restoreAfterDeath() end
            if not loaded_plrs[proxy] and os.clock() >= (proxy._CreateRetryAt or 0) then
                local ok, err = pcall(create_esp, proxy)
                if not ok then
                    pcall(destroy_esp, proxy)
                    proxy._CreateRetryAt = os.clock() + 1
                    if proxy._LastCreateError ~= tostring(err) then
                        proxy._LastCreateError = tostring(err)
                        warn("[Vec2 CSS ESP] " .. tostring(err))
                    end
                end
            end
        end
        for _, player in ipairs(esp_plrs:GetPlayers()) do visit(player.Character, player) end
        local bots = esp_workspace:FindFirstChild("ZombieBots")
        if bots then
            for _, model in ipairs(bots:GetChildren()) do
                if model:IsA("Model") then visit(model, esp_plrs:GetPlayerFromCharacter(model)) end
            end
        end
        for model, proxy in pairs(GameESPBridge.Proxies) do
            if not present[model] then
                destroy_esp(proxy, proxy._DeathObserved and proxy._DeathFadeAllowed)
                if proxy._CharacterAddedEvent then proxy._CharacterAddedEvent:Destroy() end
                if proxy._CharacterRemovingEvent then proxy._CharacterRemovingEvent:Destroy() end
                GameESPBridge.Proxies[model] = nil
            end
        end
    end

    local function refreshGameESPPlayers()
        if game.PlaceId == 83440863421402 or game:GetService("ReplicatedStorage"):FindFirstChild("CSSPort") then
            refreshCSSPlayers()
            return
        end
        ensureWeaponCatalog()
        ensureLocalPlayerMetadata()
        local playersFolder = esp_workspace:FindFirstChild("Players")
        if not playersFolder then refreshCSSPlayers(); return end

        -- Always read the game's Snap/Roster feeds for health, team, weapon,
        -- ammo and server origin. Server Check only selects the position source
        -- used by the existing Vec2 renderer; it never gates game-data reads.
        updateGameDataPipeline()
        if GameESPBridge.SkeetUI and type(GameESPBridge.SkeetUI.Roster) == "table" then
            GameESPBridge.Roster = GameESPBridge.SkeetUI.Roster
        end

        local localSlot
        pcall(function()
            localSlot = tonumber(esp_lplr:GetAttribute("Slot"))
                or tonumber(esp_lplr:GetAttribute("PlayerSlot"))
        end)
        local roster = GameESPBridge.Roster
        local localRoster = type(roster) == "table" and (
            (localSlot and (roster[localSlot] or roster[tostring(localSlot)]))
            or roster[esp_lplr.Name]
        ) or nil

        -- If Slot is not replicated onto the Player, recover it from the local
        -- roster identity (username/display name/UserId) before filtering models.
        if type(roster) == "table" and not localSlot then
            local localUserId = tonumber(esp_lplr.UserId)
            local localName = tostring(esp_lplr.Name or "")
            local localDisplayName = tostring(esp_lplr.DisplayName or "")
            for rawSlot, record in pairs(roster) do
                if type(record) == "table" then
                    local recordUserId = tonumber(record.userId or record.UserId
                        or record.userid or record.UserID or record.playerUserId)
                    local recordName = tostring(record.name or record.Name
                        or record.username or record.Username or "")
                    local recordDisplayName = tostring(record.displayName or record.DisplayName or "")
                    if (localUserId and recordUserId == localUserId)
                        or recordName == localName
                        or (localDisplayName ~= "" and recordDisplayName == localDisplayName) then
                        localSlot = tonumber(rawSlot) or tonumber(record.slot) or tonumber(record.Slot)
                        localRoster = record
                        break
                    end
                end
            end
        end
        GameESPBridge.LocalSlot = localSlot
        GameESPBridge.LocalRoster = localRoster
        local localMetadata = readLocalPlayerMetadata(localSlot, localRoster)
        local localRosterTeam = getRosterTeam(localRoster) or normalizeEspTeamValue(localMetadata.team)
        if localRosterTeam then RuntimeSession.ESPTeam = localRosterTeam end
        local present = {}

        for _, rigModel in ipairs(playersFolder:GetChildren()) do
            if rigModel and (rigModel:IsA("Model") or rigModel:IsA("Folder")) then
                local name = tostring(rigModel.Name or "")
                -- Resolved copies have their own hitbox renderer.
                if string.sub(name, -11) == " (resolved)" then continue end
                local modelSlot
                pcall(function()
                    modelSlot = tonumber(rigModel:GetAttribute("Slot"))
                        or tonumber(rigModel:GetAttribute("PlayerSlot"))
                end)
                local earlyBody = rigModel:FindFirstChild("Body")
                local earlyProxy = rigModel:FindFirstChild("Proxy")
                local hasRigParts = false
                if earlyBody or earlyProxy then
                    hasRigParts = true
                else
                    local partOK, firstPart = pcall(function() return rigModel:FindFirstChildWhichIsA("BasePart", true) end)
                    hasRigParts = partOK and firstPart ~= nil
                end
                local isLocalRig = isLocalGamePlayerRig(rigModel, name, modelSlot, localSlot)
                if isLocalRig then
                    local staleProxy = GameESPBridge.Proxies[rigModel]
                    if staleProxy then
                        destroy_esp(staleProxy)
                        if staleProxy._CharacterAddedEvent then pcall(function() staleProxy._CharacterAddedEvent:Destroy() end) end
                        if staleProxy._CharacterRemovingEvent then pcall(function() staleProxy._CharacterRemovingEvent:Destroy() end) end
                        GameESPBridge.Proxies[rigModel] = nil
                    end
                end
                if name ~= "" and not isLocalRig and hasRigParts then
                    local proxy = GameESPBridge.Proxies[rigModel]
                    if not proxy then
                        proxy = makeGamePlayerProxy(rigModel)
                        GameESPBridge.Proxies[rigModel] = proxy
                    end
                    present[rigModel] = true

                    proxy.Model = rigModel
                    proxy.Name = name
                    proxy.DisplayName = name
                    local playerObject = findPlayerObjectByName(name)
                    if playerObject then
                        proxy.DisplayName = playerObject.DisplayName or name
                        proxy.UserId = tonumber(playerObject.UserId) or 0
                        proxy.Team = playerObject.Team
                        proxy.TeamColor = playerObject.TeamColor
                        if not modelSlot then
                            pcall(function() modelSlot = tonumber(playerObject:GetAttribute("Slot")) end)
                        end
                        if typeof(proxy.Team) == "Instance" then
                            pcall(function() proxy.Team = proxy.Team.Name end)
                        end
                    else
                        pcall(function()
                            proxy.UserId = tonumber(rigModel:GetAttribute("UserId")) or 0
                            proxy.DisplayName = tostring(rigModel:GetAttribute("DisplayName") or name)
                        end)
                    end
                    if type(proxy.Team) ~= "string" or proxy.Team == "" then
                        pcall(function() proxy.Team = rigModel:GetAttribute("Team") end)
                    end

                    local slot, rosterRecord = findServerRecord(name, rigModel)
                    slot = slot or modelSlot
                    if slot then proxy.Slot = slot end
                    proxy.Roster = rosterRecord
                    local rosterTeam = getRosterTeam(rosterRecord)
                    if type(rosterRecord) == "table" then
                        local rosterUserId = tonumber(rosterRecord.userId or rosterRecord.UserId or rosterRecord.userid)
                        if rosterUserId and rosterUserId > 0 then proxy.UserId = rosterUserId end
                        local rosterDisplayName = rosterRecord.displayName or rosterRecord.DisplayName
                        if type(rosterDisplayName) == "string" and rosterDisplayName ~= "" then
                            proxy.DisplayName = rosterDisplayName
                        end
                    end
                    if rosterTeam then proxy.Team = rosterTeam end

                    local body = rigModel:FindFirstChild("Body")
                    if body and not body:IsA("Model") then body = nil end
                    local partContainer = rigModel:FindFirstChild("Proxy") or body or rigModel
                    local function collectRigParts(container)
                        local result = {}
                        if container and container:IsA("BasePart") then
                            result[container.Name] = container
                        end
                        if container then
                            local partOK, descendants = pcall(function() return container:GetDescendants() end)
                            if partOK and type(descendants) == "table" then
                                for _, part in ipairs(descendants) do
                                    if part:IsA("BasePart") then result[part.Name] = part end
                                end
                            end
                        end
                        return result
                    end
                    local parts = collectRigParts(partContainer)
                    if next(parts) == nil and body and partContainer ~= body then
                        partContainer = body
                        parts = collectRigParts(partContainer)
                    end
                    proxy.RigData = { parts = parts, Model = rigModel, Container = partContainer }
                    setGameProxyCharacter(proxy, rigModel)

                    local modelState = readModelPlayerState(rigModel, body, partContainer)
                    -- Roblox Player.Character can expose locally replicated attributes
                    -- even when the rendered rig is a separate model in Workspace.Players.
                    if playerObject and playerObject.Character then
                        local playerCharacterState = readModelPlayerState(playerObject.Character,
                            playerObject.Character:FindFirstChild("Body"),
                            playerObject.Character:FindFirstChild("Proxy") or playerObject.Character)
                        modelState = mergeMissingState(modelState, playerCharacterState)
                    end
                    local localMetadata = readLocalPlayerMetadata(slot, rosterRecord)
                    proxy.State = mergeMissingState(modelState, localMetadata)

                    -- Exact fields from this place's Game.Net.UnpackSnap:
                    -- origin, duckAmount, flags, health, armor, weaponId, clip, reserve.
                    -- State fields always enrich the proxy; Server Check only decides
                    -- whether the saved server origin drives screen positioning.
                    local snapshot = slot and GameESPBridge.Snapshots[slot] or nil
                    if type(snapshot) == "table" then
                        proxy.ServerOrigin = snapshot.origin
                        proxy.ServerDuck = snapshot.duck
                        if snapshot.health ~= nil then proxy.State.health = snapshot.health end
                        if snapshot.armor ~= nil then proxy.State.armor = snapshot.armor end
                        if snapshot.flags ~= nil then proxy.State.flags = snapshot.flags end
                        if snapshot.weaponId ~= nil then proxy.State.weaponId = snapshot.weaponId end
                        if snapshot.clip ~= nil then proxy.State.clip = snapshot.clip end
                        if snapshot.reserve ~= nil then proxy.State.reserve = snapshot.reserve end
                        if snapshot.duck ~= nil then proxy.State.duck = snapshot.duck end
                        proxy._GameSnapshotTick = snapshot.tick
                        proxy._GameSnapshotAt = snapshot.receivedAt
                    end

                    -- GameClient's Roster record is the authoritative T/CT value.
                    if rosterTeam then
                        proxy.Team = rosterTeam
                        proxy.State.team = rosterTeam
                    elseif proxy.State.team ~= nil and (type(proxy.Team) ~= "string" or proxy.Team == "") then
                        proxy.Team = normalizeEspTeamValue(proxy.State.team)
                    end

                    local category = getEspCategory(proxy)

                    local modelHumanoid
                    pcall(function()
                        modelHumanoid = rigModel:FindFirstChildOfClass("Humanoid")
                            or (body and body:FindFirstChildWhichIsA("Humanoid", true))
                    end)
                    local deadNow, deathKnown = readProxyDeathState(proxy, modelHumanoid)
                    if deadNow then
                        proxy._DeathObserved = true
                        proxy._DeathFadeAllowed = readCategoryToggle(category, "Esp Dead Fade", true)
                    elseif deathKnown then
                        proxy._DeathObserved = false
                        proxy._DeathFadeAllowed = false
                        local currentRecord = loaded_plrs[proxy]
                        if currentRecord and type(currentRecord.restoreAfterDeath) == "function" then
                            currentRecord:restoreAfterDeath()
                        end
                    end

                    local weaponId = tonumber(proxy.State.weaponId)
                    local weaponKey = proxy.State.weaponKey
                    local weaponCatalog = GameESPBridge.Weapons
                    local byId = weaponCatalog and (weaponCatalog.ById or weaponCatalog.byId)
                    local weaponInfo = weaponId ~= nil and byId
                        and (byId[weaponId] or byId[tostring(weaponId)]) or nil
                    if not weaponInfo then
                        weaponInfo = type(proxy.State.weaponInfo) == "table" and proxy.State.weaponInfo or nil
                    end
                    if not weaponInfo and byId and weaponKey then
                        weaponInfo = byId[weaponKey] or byId[tostring(weaponKey)]
                    end
                    if type(weaponInfo) ~= "table" and type(proxy.State.weaponName) == "string" then
                        weaponInfo = {
                            name = proxy.State.weaponName,
                            icon = type(proxy.State.icon) == "string" and proxy.State.icon or nil,
                            clipSize = tonumber(proxy.State.clipSize) or 0,
                        }
                    end
                    if type(weaponInfo) == "table" then
                        -- Normalize common case variants without changing the source catalog.
                        local iconValue = weaponInfo.icon or weaponInfo.Icon or weaponInfo.image or weaponInfo.Image
                            or weaponInfo.iconId or weaponInfo.IconId
                        if type(iconValue) == "number" then
                            iconValue = "rbxassetid://" .. tostring(math.floor(iconValue))
                        elseif type(iconValue) == "string" and iconValue:match("^%d+$") then
                            iconValue = "rbxassetid://" .. iconValue
                        end
                        weaponInfo = {
                            name = weaponInfo.name or weaponInfo.Name or weaponInfo.displayName or weaponInfo.DisplayName
                                or weaponInfo.model or weaponInfo.Model or proxy.State.weaponName,
                            icon = iconValue,
                            clipSize = tonumber(weaponInfo.clipSize or weaponInfo.ClipSize
                                or weaponInfo.magazineSize or weaponInfo.MagazineSize
                                or weaponInfo.ammoCapacity or weaponInfo.AmmoCapacity or weaponInfo.capacity)
                                or tonumber(proxy.State.clipSize) or 0,
                        }
                    end
                    proxy.WeaponInfo = weaponInfo

                    if not loaded_plrs[proxy] and os.clock() >= (proxy._CreateRetryAt or 0) then
                        local createOK, createError = pcall(create_esp, proxy)
                        if not createOK or not loaded_plrs[proxy] then
                            pcall(destroy_esp, proxy)
                            proxy._CreateRetryAt = os.clock() + 1
                            local warning = "model ESP init failed: " .. tostring(createError or "renderer was not registered")
                            if GameESPBridge.LastWarning ~= warning then
                                GameESPBridge.LastWarning = warning
                                pcall(warn, "[Vec2 RBLX ESP] " .. warning)
                            end
                        end
                    end
                end
            end
        end

        for model, proxy in pairs(GameESPBridge.Proxies) do
            if not present[model] then
                destroy_esp(proxy, proxy._DeathObserved == true and proxy._DeathFadeAllowed == true)
                if proxy._CharacterAddedEvent then pcall(function() proxy._CharacterAddedEvent:Destroy() end) end
                if proxy._CharacterRemovingEvent then pcall(function() proxy._CharacterRemovingEvent:Destroy() end) end
                GameESPBridge.Proxies[model] = nil
            end
        end
    end

    esp_table.get_players = function()
        return GameESPBridge.Proxies
    end

    esp_table.destroy_all = function()
        for _, player in pairs(GameESPBridge.Proxies) do
            destroy_esp(player)
            if player._CharacterAddedEvent then pcall(function() player._CharacterAddedEvent:Destroy() end) end
            if player._CharacterRemovingEvent then pcall(function() player._CharacterRemovingEvent:Destroy() end) end
        end
        table.clear(GameESPBridge.Proxies)
        disconnectGameDataPipeline()
        GameESPBridge.Initialized = false
        GameESPBridge.Weapons = nil
        GameESPBridge.Net = nil
        GameESPBridge.PlayerList = nil
        GameESPBridge.SkeetUI = nil
        esp_table.__loaded = false
        if esp_table.__bridge_connection then
            pcall(function() esp_table.__bridge_connection:Disconnect() end)
        end
        esp_table.__bridge_connection = nil
    end

    esp_table.load = function()
        if esp_table.__loaded then return end
        esp_table.__loaded = true
        pcall(refreshGameESPPlayers)
        esp_table.__bridge_connection = TrackConnection(RunService.Heartbeat:Connect(function(deltaTime)
            GameESPBridge.RefreshElapsed += deltaTime
            -- Model membership changes infrequently; live position is read from
            -- part.CFrame every RenderStepped inside the existing Vec2 renderer.
            if GameESPBridge.RefreshElapsed < 0.08 then return end
            GameESPBridge.RefreshElapsed = 0
            local OK, ErrorMessage = pcall(refreshGameESPPlayers)
            if not OK then
                local message = tostring(ErrorMessage)
                if GameESPBridge.LastWarning ~= message then
                    GameESPBridge.LastWarning = message
                    pcall(warn, "[Vec2 RBLX ESP] " .. message)
                end
            end
        end))
    end

    esp_table.icaca = function()
        for _, v in pairs(loaded_plrs) do
            if type(v) == "table" and type(v.forceupdate) == "function" then
                task.spawn(function()
                    if type(v.forceupdate) == "function" then pcall(v.forceupdate, v) end
                end)
            end
        end
    end





-- Translate Clarity controls into vec2's native profile without maintaining a
-- separate preview renderer. Both surfaces read this exact same profile.
local mapping={enabled='esp_enabled',name='esp_name',distance='esp_distance',skeleton='esp_skeleton',weapon='esp_weapon',weapon_icon='esp_weapon_icon',ammo_bar='esp_ammo_bar',ammo_count='esp_ammo_text',box='esp_box',box_fill='esp_box_fill',box_glow='esp_box_glow',health_bar='esp_health_bar',health_text='esp_health_text'}
local revision=''
local function syncProfile()
    local profile=esp_table.settings.enemy
    local signature={}
    for key,flag in pairs(mapping) do
        profile[key]=window.Flags[flag]==true
        table.insert(signature,tostring(profile[key]))
    end
    for key,flag in pairs({box_type='esp_box_type',box_sizing='esp_box_sizing',ammo_bar_type='esp_ammo_bar_type',health_bar_type='esp_health_bar_type'}) do
        local value=tostring(window.Flags[flag] or '')
        profile[key]=value:sub(1,1):upper()..value:sub(2)
        table.insert(signature,profile[key])
    end
    local function color(flag,fallback)
        local v=window.Flags[flag]
        local c=type(v)=='table' and v.Color or fallback
        local a=type(v)=='table' and (1-v.Alpha) or 0
        table.insert(signature,tostring(c)..':'..tostring(a))
        return c,a
    end
    for key,flag in pairs({name_color='esp_name_color',distance_color='esp_distance_color',skeleton_color='esp_skeleton_color',weapon_color='esp_weapon_color',weapon_icon_color='esp_weapon_icon_color',ammo_count_color='esp_ammo_text_color',health_text_color='esp_health_text_color'}) do
        local c,a=color(flag,Color3.new(1,1,1));profile[key]={c,a}
    end
    local box,boxAlpha=color('esp_box_color',Color3.new(1,1,1))
    profile.box_color={box,box,boxAlpha};profile.box_outline_color={Color3.new(0,0,0),boxAlpha}
    local fill,fillAlpha=color('esp_box_fill_color',box)
    profile.box_fill_color={fill,fill,fillAlpha,fillAlpha}
    local glow,glowAlpha=color('esp_box_glow_color',box)
    profile.box_glow_color={glow,glow,glowAlpha,glowAlpha}
    profile.box_glow_transparency=1-(1-glowAlpha)*(1-boxAlpha)
    for _,entry in ipairs({{'ammo_color','esp_ammo'},{'health_bar_color','esp_health'}}) do
        local palette={}
        for i=1,3 do
            local c,a=color(entry[2]..'_color'..i,Color3.new(1,1,1))
            palette[i]=c;palette[i+3]=a
        end
        profile[entry[1]]=palette
    end
    profile.box_corner_length=tonumber(window.Flags.esp_corner_size) or 24
    profile.health_text_mode='Inside'
    table.insert(signature,tostring(profile.box_corner_length))
    local nextRevision=table.concat(signature,'|')
    if nextRevision~=revision then
        revision=nextRevision
        for _,record in pairs(loaded_plrs) do record:forceupdate() end
    end
end
esp_table.settings.team=esp_table.settings.enemy
local previewProxy={Preview=true,Name='preview',DisplayName='preview',UserId=0,State={health=75,maxHealth=100,clip=24,reserve=90,clipSize=30},WeaponInfo={name='weapon',clipSize=30}}
local function updatePreviewProxy()
    local model=modelPreview:GetModel()
    previewProxy.Character=model
    previewProxy.Model=model
    previewProxy.Name=modelPreview.Name.Value~='' and modelPreview.Name.Value or game:GetService('Players').LocalPlayer.Name
    if model then
        local parts={}
        for _,part in ipairs(model:GetDescendants()) do
            if part:IsA('BasePart') and isBodyPart(part.Name) then parts[part.Name]=part end
        end
        previewProxy.RigData={parts=parts}
        -- Prefer real weapon metadata (including its actual icon) for the model.
        local info=nativeWeaponInfo(model:FindFirstChildOfClass('Tool'),model)
        if not info then
            for _,proxy in pairs(GameESPBridge.Proxies) do
                if proxy.WeaponInfo and proxy.WeaponInfo.icon and proxy.WeaponInfo.icon~='' then info=proxy.WeaponInfo;break end
            end
        end
        if info then previewProxy.WeaponInfo=info end
        if not loaded_plrs[previewProxy] then create_esp(previewProxy) end
    end
end
syncProfile()
esp_table.load()
local previewElapsed=1
TrackConnection(RunService.RenderStepped:Connect(function(dt)
    syncProfile()
    previewElapsed+=dt
    if previewElapsed>=.1 then previewElapsed=0;updatePreviewProxy() end
    for proxy,record in pairs(loaded_plrs) do
        local ok,err=pcall(record.render,record,dt)
        if not ok then
            record.Root.Visible=false
            if record.LastError~=tostring(err) then record.LastError=tostring(err);warn('[Clarity Vec2 ESP] '..tostring(err)) end
        else record.LastError=nil end
    end
end))
window.ESP={Source='vec2',Records=loaded_plrs,Profiles=esp_table.settings,Preview=previewProxy}
local destroyWindow=window.Destroy
function window:Destroy()
    if self._destroyed then return end
    esp_table.destroy_all()
    destroy_esp(previewProxy)
    for _,o in ipairs(runtimeObjects) do o:Destroy() end
    previewOverlay:Destroy()
    destroyWindow(self)
end


end)()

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
