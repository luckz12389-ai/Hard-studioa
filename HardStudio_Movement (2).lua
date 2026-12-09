-- HS STUDIOS • Movement (carregador com aviso de erro)
local function notify(title, body)
	pcall(function()
		game:GetService("StarterGui"):SetCore("SendNotification", { Title = title, Text = body, Duration = 6 })
	end)
end

local function showFailure(message)
	warn("HS STUDIOS: " .. tostring(message))
	notify("HS STUDIOS", "Erro ao iniciar. Veja a caixa na tela.")
	pcall(function()
		local gui = Instance.new("ScreenGui")
		gui.Name = "HSLoaderError"
		gui.ResetOnSpawn = false
		gui.DisplayOrder = 3000
		gui.Parent = (gethui and gethui()) or game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
		local box = Instance.new("Frame")
		box.Size = UDim2.fromOffset(460, 250)
		box.Position = UDim2.new(0.5, -230, 0.5, -125)
		box.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
		box.Parent = gui
		local label = Instance.new("TextLabel")
		label.Size = UDim2.new(1, -20, 1, -60)
		label.Position = UDim2.fromOffset(10, 8)
		label.BackgroundTransparency = 1
		label.TextColor3 = Color3.new(1, 1, 1)
		label.Font = Enum.Font.Code
		label.TextSize = 12
		label.TextWrapped = true
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextYAlignment = Enum.TextYAlignment.Top
		label.Text = "HS STUDIOS - erro ao iniciar\n\n" .. tostring(message)
		label.Parent = box
		local function button(caption, x, action)
			local b = Instance.new("TextButton")
			b.Size = UDim2.new(0.5, -15, 0, 36)
			b.Position = UDim2.new(x, x == 0 and 10 or 5, 1, -46)
			b.BackgroundColor3 = Color3.fromRGB(225, 28, 36)
			b.TextColor3 = Color3.new(1, 1, 1)
			b.Text = caption
			b.Parent = box
			b.Activated:Connect(action)
		end
		button("Copiar erro", 0, function()
			local copy = setclipboard or toclipboard
			if copy then pcall(copy, tostring(message)) end
		end)
		button("Fechar", 0.5, function() gui:Destroy() end)
	end)
end

notify("HS STUDIOS", "Carregando...")

local SOURCE = [=======[
--[[
	Hard Studio • Movement
	Gravador e repetidor de movimentos + animações
]]

--==================== CONFIGURAÇÃO ====================--
-- Link RAW do ícone no GitHub
local ICON_URL = "https://raw.githubusercontent.com/luckz12389-ai/Hard-studioa/main/HS%20Natal%20congelado.png"
local ICON_FILE = "HS Natal congelado.png"
local FOLDER = "HardStudio_Movement"
local FPS = 60
local MAX_SECONDS = 600

--==================== SERVIÇOS ====================--
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local LP = Players.LocalPlayer

--==================== MOTOR DE REPLAY ====================--
-- Este mesmo texto é usado pelo hub e copiado para o código exportado
local ENGINE_SOURCE = [==[
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local LP = Players.LocalPlayer
local Engine = {}

function Engine.toCF(a)
	return CFrame.new(a[1], a[2], a[3]) * CFrame.Angles(a[4], a[5], a[6])
end

function Engine.yawOnly(cf)
	local look = cf.LookVector
	return CFrame.new(cf.Position) * CFrame.Angles(0, math.atan2(-look.X, -look.Z), 0)
end

function Engine.joints(character)
	local list = {}
	for _, obj in ipairs(character:GetDescendants()) do
		if (obj:IsA("Motor6D") or obj.ClassName == "AnimationConstraint")
			and not obj:FindFirstAncestorWhichIsA("Accessory")
			and not obj:FindFirstAncestorWhichIsA("Tool") then
			list[obj.Parent.Name .. "." .. obj.Name] = obj
		end
	end
	return list
end

-- Anda (sem teleportar) até o ponto onde a gravação começou
local function walkTo(humanoid, root, target, cancelled)
	local function flat(a, b)
		return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
	end
	local function arrived()
		return flat(root.Position, target) <= 1.5 and math.abs(root.Position.Y - target.Y) <= 4
	end

	for _ = 1, 4 do
		if cancelled() then return false end
		if arrived() then return true end

		local points = { { Position = target } }
		pcall(function()
			local path = game:GetService("PathfindingService"):CreatePath({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = true })
			path:ComputeAsync(root.Position, target)
			if path.Status == Enum.PathStatus.Success then
				points = path:GetWaypoints()
				table.insert(points, { Position = target })
			end
		end)

		for i, point in ipairs(points) do
			if cancelled() then return false end
			local reach = i == #points and 1.2 or 2.5
			if point.Action == Enum.PathWaypointAction.Jump then humanoid.Jump = true end
			humanoid:MoveTo(point.Position)
			local clock, stuck, last = 0, 0, root.Position
			while flat(root.Position, point.Position) > reach do
				clock = clock + RunService.Heartbeat:Wait()
				if cancelled() then return false end
				if clock >= 0.6 then
					if flat(root.Position, last) < 0.5 then
						stuck = stuck + 1
						humanoid.Jump = true
					else
						stuck = 0
					end
					clock, last = 0, root.Position
					if stuck >= 3 then break end
					humanoid:MoveTo(point.Position)
				end
			end
			if stuck >= 3 then break end
		end
	end
	return arrived()
end

-- opts: loop, speed, relative, anims, poses, onStatus, onFinish (loop e speed podem mudar durante o replay)
function Engine.play(data, opts)
	local character = LP.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (humanoid and root and data and data.frames and #data.frames > 1) then
		return nil
	end

	local frames = data.frames
	local duration = frames[#frames].t
	local animator = humanoid:FindFirstChildOfClass("Animator")
	local animate = character:FindFirstChild("Animate")
	local useAnims = opts.anims and animator and #data.anims > 0
	local usePoses = opts.poses and #data.joints > 0

	local elapsed = 0
	local finished = false
	local session = nil -- limpeza do trecho em reprodução
	local controller = {}

	local function status(text)
		if opts.onStatus then opts.onStatus(text) end
	end

	local function endSession()
		if session then
			session()
			session = nil
		end
	end

	function controller.stop(reason)
		if finished then return end
		finished = true
		endSession()
		if root.Parent then humanoid:MoveTo(root.Position) end
		if opts.onFinish then opts.onFinish(reason) end
	end

	function controller.progress()
		return math.clamp(elapsed / duration, 0, 1)
	end

	local function cancelled()
		if not finished and (not root.Parent or humanoid.Health <= 0) then controller.stop() end
		return finished
	end

	local function replay(base, onEnd)
		local animateWasOn = false
		if useAnims or usePoses then
			if animate and animate:IsA("BaseScript") then
				animateWasOn = not animate.Disabled
				animate.Disabled = true
			end
			if animator then
				for _, track in ipairs(animator:GetPlayingAnimationTracks()) do track:Stop(0) end
			end
		end

		local loaded = {}
		if useAnims then
			for i, info in ipairs(data.anims) do
				local success, track = pcall(function()
					local animation = Instance.new("Animation")
					animation.AnimationId = info.id
					local t = animator:LoadAnimation(animation)
					t.Priority = Enum.AnimationPriority[info.priority]
					t.Looped = info.looped
					return t
				end)
				if success then loaded[i] = track end
			end
		end

		local joints = usePoses and Engine.joints(character) or {}
		local autoRotate = humanoid.AutoRotate
		humanoid.AutoRotate = false

		local index, alpha, currentTool = 1, 0, nil
		local connections, solid = {}, {}
		elapsed = 0

		session = function()
			for _, c in ipairs(connections) do c:Disconnect() end
			for _, track in pairs(loaded) do pcall(function() track:Stop(0.1) end) end
			for _, joint in pairs(joints) do pcall(function() joint.Transform = CFrame.new() end) end
			for part in pairs(solid) do pcall(function() part.CanCollide = true end) end
			if humanoid.Parent then humanoid.AutoRotate = autoRotate end
			if root.Parent then
				root.AssemblyLinearVelocity = Vector3.new()
				root.AssemblyAngularVelocity = Vector3.new()
			end
			if animateWasOn and animate.Parent then animate.Disabled = false end
		end

		local function applyAnims(frame)
			local active = {}
			for _, entry in ipairs(frame.a) do
				local track = loaded[entry[1]]
				if track then
					active[entry[1]] = true
					local weight = math.max(entry[3], 0.001)
					if not track.IsPlaying then
						track:Play(0.1, weight, entry[4])
						track.TimePosition = entry[2]
					end
					track:AdjustWeight(weight, 0.05)
					track:AdjustSpeed(entry[4] * (opts.speed or 1))
					local drift = math.abs(track.TimePosition - entry[2])
					local length = track.Length or 0
					if data.anims[entry[1]].looped and length > 0 then
						drift = math.min(drift, math.abs(length - drift))
					end
					if drift > 0.15 then track.TimePosition = entry[2] end
				end
			end
			for i, track in pairs(loaded) do
				if not active[i] and track.IsPlaying then track:Stop(0.1) end
			end
		end

		local function applyTool(frame)
			if frame.f == currentTool then return end
			currentTool = frame.f
			if frame.f == 0 then
				humanoid:UnequipTools()
				return
			end
			local backpack = LP:FindFirstChildOfClass("Backpack")
			local tool = backpack and backpack:FindFirstChild(data.tools[frame.f])
			if tool then humanoid:EquipTool(tool) end
		end

		local function place()
			local a, b = frames[index], frames[index + 1]
			local step = math.max(b.t - a.t, 0.0001)
			alpha = math.clamp((elapsed - a.t) / step, 0, 1)
			local from, to = base * Engine.toCF(a.c), base * Engine.toCF(b.c)
			root.CFrame = from:Lerp(to, alpha)
			root.AssemblyLinearVelocity = (to.Position - from.Position) / step * (opts.speed or 1)
			root.AssemblyAngularVelocity = Vector3.new()
		end

		table.insert(connections, RunService.Heartbeat:Connect(function(dt)
			if cancelled() then return end
			elapsed = elapsed + dt * (opts.speed or 1)
			local ended = elapsed >= duration
			if ended then elapsed = duration end
			while index < #frames - 1 and frames[index + 1].t <= elapsed do
				index = index + 1
			end
			place()
			if useAnims then applyAnims(frames[index]) end
			applyTool(frames[index])
			if ended then onEnd() end
		end))

		-- Sem colisão durante o replay: nada empurra o personagem para fora do trajeto gravado
		table.insert(connections, RunService.Stepped:Connect(function()
			for _, part in ipairs(character:GetDescendants()) do
				if part:IsA("BasePart") and part.CanCollide then
					solid[part] = true
					part.CanCollide = false
				end
			end
			if not usePoses then return end
			local a, b = frames[index], frames[index + 1]
			for i, name in ipairs(data.joints) do
				local joint = joints[name]
				local p, q = a.p and a.p[i], b.p and b.p[i]
				if joint and p and q then
					local from = p == 0 and CFrame.new() or Engine.toCF(p)
					local to = q == 0 and CFrame.new() or Engine.toCF(q)
					joint.Transform = from:Lerp(to, alpha)
				end
			end
		end))
	end

	local function cycle()
		if cancelled() then return end
		local base
		if opts.relative then
			base = Engine.yawOnly(root.CFrame)
		else
			base = Engine.toCF(data.origin)
			local start = base * Engine.toCF(frames[1].c)
			status("Andando até o início...")
			if not walkTo(humanoid, root, start.Position, cancelled) then
				controller.stop("Não consegui andar até o início. Chegue mais perto.")
				return
			end
			-- ajuste suave de posição e direção antes de começar
			local from, clock = root.CFrame, 0
			while clock < 0.25 do
				clock = clock + RunService.Heartbeat:Wait()
				if cancelled() then return end
				root.CFrame = from:Lerp(start, math.min(clock / 0.25, 1))
				root.AssemblyLinearVelocity = Vector3.new()
			end
		end
		status("Reproduzindo...")
		replay(base, function()
			endSession()
			if opts.loop then
				task.defer(cycle)
			else
				controller.stop()
			end
		end)
	end

	task.defer(cycle)
	return controller
end

return Engine
]==]

local Engine = loadstring(ENGINE_SOURCE)()

-- Evita duas cópias do hub abertas
local env = (getgenv and getgenv()) or _G
if env.HardStudioClose then pcall(env.HardStudioClose) end

--==================== ESTADO ====================--
local settings = { loop = false, speed = 1, relative = false, anims = true, poses = false }
local recording = nil     -- conexão da gravação
local data = nil          -- última gravação
local controller = nil    -- replay ativo
local alive = true

local function round(n)
	return math.floor(n * 1000 + 0.5) / 1000
end

local function packCF(cf)
	local p = cf.Position
	local x, y, z = cf:ToEulerAnglesXYZ()
	return { round(p.X), round(p.Y), round(p.Z), round(x), round(y), round(z) }
end

--==================== GRAVAÇÃO ====================--
local function stopRecording()
	if recording then
		recording:Disconnect()
		recording = nil
	end
end

local function startRecording(onUpdate, onEnd)
	local character = LP.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (humanoid and root) then return false end

	local origin = Engine.yawOnly(root.CFrame)
	local new = { version = 1, origin = packCF(origin), anims = {}, joints = {}, tools = {}, frames = {} }
	local animIndex, toolIndex, jointList = {}, {}, {}

	if settings.poses then
		for name, joint in pairs(Engine.joints(character)) do
			table.insert(new.joints, name)
			table.insert(jointList, joint)
		end
	end

	local time, nextSample = 0, 0
	-- Stepped roda depois das animações, então as poses já estão atualizadas
	recording = RunService.Stepped:Connect(function(_, dt)
		if not root.Parent or humanoid.Health <= 0 or time > MAX_SECONDS then
			stopRecording()
			onEnd()
			return
		end
		if #new.frames > 0 then time = time + dt end
		if time < nextSample then return end
		nextSample = time + 1 / FPS - 0.002

		local frame = { t = round(time), c = packCF(origin:ToObjectSpace(root.CFrame)), a = {}, f = 0 }

		local animator = humanoid:FindFirstChildOfClass("Animator")
		if settings.anims and animator then
			local used = {}
			for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
				local id = track.Animation and track.Animation.AnimationId
				if id and id ~= "" and track.WeightCurrent > 0.01 then
					local key = id .. track.Priority.Name
					if not animIndex[key] then
						table.insert(new.anims, { id = id, priority = track.Priority.Name, looped = track.Looped })
						animIndex[key] = #new.anims
					end
					if not used[key] then
						used[key] = true
						table.insert(frame.a, { animIndex[key], round(track.TimePosition), round(track.WeightCurrent), round(track.Speed) })
					end
				end
			end
		end

		local tool = character:FindFirstChildOfClass("Tool")
		if tool then
			if not toolIndex[tool.Name] then
				table.insert(new.tools, tool.Name)
				toolIndex[tool.Name] = #new.tools
			end
			frame.f = toolIndex[tool.Name]
		end

		if #jointList > 0 then
			frame.p = {}
			for i, joint in ipairs(jointList) do
				local cf = joint.Transform
				if cf == CFrame.new() then
					frame.p[i] = 0
				else
					frame.p[i] = packCF(cf)
				end
			end
		end

		table.insert(new.frames, frame)
		data = new
		onUpdate(time, #new.frames)
	end)
	return true
end

--==================== EXPORTAÇÃO ====================--
local function buildExport(recordData, buttonName)
	local json = HttpService:JSONEncode(recordData)
	local parts = {
		"-- HS STUDIOS • Movimento (executa direto, sem botão)",
		"local Engine = (function()",
		ENGINE_SOURCE,
		"end)()",
		"",
		"local DATA = game:GetService(\"HttpService\"):JSONDecode([=====[" .. json .. "]=====])",
		"local NAME = " .. string.format("%q", buttonName),
		"local OPTIONS = { loop = " .. tostring(settings.loop) .. ", speed = " .. tostring(settings.speed)
			.. ", relative = " .. tostring(settings.relative) .. ", anims = " .. tostring(settings.anims)
			.. ", poses = " .. tostring(settings.poses)
			.. ", onFinish = function(reason) if reason then warn(reason) end end }",
		[==[
-- Executar de novo interrompe a rota anterior e recomeça
local env = (getgenv and getgenv()) or _G
if env.HSMovimentoAtual then pcall(env.HSMovimentoAtual.stop) end

local controller = Engine.play(DATA, OPTIONS)
env.HSMovimentoAtual = controller
if not controller then warn("HS STUDIOS: personagem não encontrado") end
return controller
]==],
	}
	return table.concat(parts, "\n")
end

--==================== ARQUIVOS ====================--
local hasFiles = writefile and readfile and isfile and makefolder and isfolder and listfiles

local function ensureFolder()
	if hasFiles and not isfolder(FOLDER) then makefolder(FOLDER) end
end

local function cleanName(text)
	local name = string.gsub(text or "", "[^%w%-_ ]", "")
	if name == "" then name = "movimento_" .. os.time() end
	return string.sub(name, 1, 40)
end

local function loadIcon()
	local getAsset = getcustomasset or getsynasset
	if not (getAsset and hasFiles) then return nil end
	local success, asset = pcall(function()
		ensureFolder()
		local path = FOLDER .. "/icon_natal.png"
		if isfile(ICON_FILE) then return getAsset(ICON_FILE) end
		if not string.find(ICON_URL, "SEU_USUARIO", 1, true) then
			local body = game:HttpGet(ICON_URL)
			assert(string.sub(body, 2, 4) == "PNG", "o link não é um PNG (use o link RAW)")
			writefile(path, body)
		end
		if isfile(path) then return getAsset(path) end
		return nil
	end)
	if success then return asset end
	warn("Hard Studio: ícone não carregou: " .. tostring(asset))
	return nil
end

--==================== AUTO JJs (painel próprio) ====================--
local function startJacks()
    if env.HardStudioJJClose then pcall(env.HardStudioJJClose) end

    -- Executar no Delta
    -- Xz Hub — Auto Polichinelo
    -- Filtro: botão redondo + texto contendo "tap"

    local Players = game:GetService("Players")
    local player = Players.LocalPlayer
    local playerGui = player:WaitForChild("PlayerGui")

    local active = false
    local lastClick = 0

    -- Padrões de humanização
    local DEFAULT_MIN = 0.6
    local DEFAULT_MAX = 0.9
    local HARD_MIN = 0.3
    local HARD_MAX = 1.0

    local MIN_DELAY = DEFAULT_MIN
    local MAX_DELAY = DEFAULT_MAX

    -- ===== Funções do minigame =====

    local function fireButton(btn)
        local fired = false
        for _, conn in ipairs(getconnections(btn.MouseButton1Click) or {}) do
            pcall(function() conn:Fire() end)
            fired = true
        end
        if not fired then
            for _, conn in ipairs(getconnections(btn.Activated) or {}) do
                pcall(function() conn:Fire() end)
            end
        end
    end

    local function isRound(btn)
        local corner = btn:FindFirstChildOfClass("UICorner")
        if corner then
            local radius = corner.CornerRadius
            local minSide = math.min(btn.AbsoluteSize.X, btn.AbsoluteSize.Y)
            if radius.Scale >= 0.4 then return true end
            if radius.Offset >= minSide * 0.4 then return true end
        end
        if btn:IsA("ImageButton") then return true end
        return false
    end

    local function hasTapText(btn)
        local text = ""
        if btn:IsA("TextButton") then text = btn.Text end
        local label = btn:FindFirstChildWhichIsA("TextLabel")
        if label then text = text .. " " .. label.Text end
        return string.find(string.lower(text), "tap") ~= nil
    end

    local function isCandidate(btn)
        if not btn:IsA("GuiButton") then return false end
        if not btn.Visible then return false end
        if not isRound(btn) then return false end
        if not hasTapText(btn) then return false end
        return true
    end

    local function randomDelay()
        local lo = MIN_DELAY
        local hi = MAX_DELAY
        if hi > HARD_MAX then hi = HARD_MAX end
        if lo < HARD_MIN then lo = HARD_MIN end
        if lo >= hi then lo = math.max(HARD_MIN, hi - 0.01) end
        return lo + math.random() * (hi - lo)
    end

    local function scanAndClick()
        if not active then return end
        if tick() - lastClick < randomDelay() then return end

        for _, obj in ipairs(playerGui:GetDescendants()) do
            if isCandidate(obj) then
                if not obj:GetAttribute("AutoDone") then
                    obj:SetAttribute("AutoDone", true)
                    fireButton(obj)
                    lastClick = tick()
                    return
                end
            end
        end
    end

    -- ===== GUI (HS STUDIOS) =====

    for _, name in ipairs({ "XzHubGui", "HSJJsGui" }) do
        local old = playerGui:FindFirstChild(name)
        if old then old:Destroy() end
    end

    local UserInputService = game:GetService("UserInputService")
    local TweenService = game:GetService("TweenService")

    local RED = Color3.fromRGB(235, 35, 45)
    local DARK_RED = Color3.fromRGB(135, 8, 20)
    local GREEN = Color3.fromRGB(50, 215, 110)
    local DARK_GREEN = Color3.fromRGB(15, 120, 60)
    local SLATE = Color3.fromRGB(62, 62, 76)
    local SLATE_DARK = Color3.fromRGB(36, 36, 46)
    local BG = Color3.fromRGB(14, 14, 18)
    local CARD = Color3.fromRGB(27, 27, 34)
    local WHITE = Color3.fromRGB(255, 255, 255)
    local GRAY = Color3.fromRGB(165, 165, 178)

    local function make(class, props, parent)
        local obj = Instance.new(class)
        for k, v in pairs(props) do obj[k] = v end
        obj.Parent = parent
        return obj
    end

    local function round(obj, radius)
        make("UICorner", { CornerRadius = UDim.new(0, radius) }, obj)
    end

    local function text(parent, value, size, color, pos, dim, align)
        return make("TextLabel", {
            BackgroundTransparency = 1, Text = value, TextSize = size, TextColor3 = color, Position = pos, Size = dim,
            Font = Enum.Font.GothamBold, TextXAlignment = align or Enum.TextXAlignment.Left,
        }, parent)
    end

    -- botão com degradê, contorno e efeito de toque
    local function prettyButton(parent, caption, pos, dim, radius, textSize)
        local b = make("TextButton", { Text = "", AutoButtonColor = false, Position = pos, Size = dim, BackgroundColor3 = WHITE, BorderSizePixel = 0 }, parent)
        round(b, radius)
        local gradient = make("UIGradient", { Rotation = 90 }, b)
        make("UIStroke", { Color = WHITE, Transparency = 0.82, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
        local title = text(b, caption, textSize, WHITE, UDim2.new(), UDim2.fromScale(1, 1), Enum.TextXAlignment.Center)
        local scale = make("UIScale", {}, b)
        local function press(value)
            TweenService:Create(scale, TweenInfo.new(0.1), { Scale = value }):Play()
        end
        b.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then press(0.93) end
        end)
        b.InputEnded:Connect(function() press(1) end)
        local function paint(top, bottom)
            gradient.Color = ColorSequence.new(top, bottom)
        end
        paint(SLATE, SLATE_DARK)
        return b, title, paint
    end

    local screenGui = make("ScreenGui", { Name = "HSJJsGui", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, IgnoreGuiInset = true, DisplayOrder = 999 }, playerGui)

    local function draggable(handle, target)
        local dragging, dragStart, startPos, moved = false, nil, nil, false
        handle.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                dragging, moved, dragStart, startPos = true, false, input.Position, target.Position
                input.Changed:Connect(function()
                    if input.UserInputState == Enum.UserInputState.End then dragging = false end
                end)
            end
        end)
        UserInputService.InputChanged:Connect(function(input)
            if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
                local delta = input.Position - dragStart
                if math.abs(delta.X) > 3 or math.abs(delta.Y) > 3 then moved = true end
                target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
            end
        end)
        return function() return moved end
    end

    -- botão flutuante
    local floatBtn, floatText, paintFloat = prettyButton(screenGui, "JJs", UDim2.new(0, 20, 0.5, -28), UDim2.fromOffset(56, 56), 28, 15)
    paintFloat(RED, DARK_RED)
    local floatMoved = draggable(floatBtn, floatBtn)
    floatBtn.Visible = false -- o painel só abre pelo hub (aba Tools)

    -- painel
    local mainFrame = make("Frame", { Position = UDim2.new(0, 90, 0.5, -125), Size = UDim2.fromOffset(250, 250), BackgroundColor3 = BG, BorderSizePixel = 0, Active = true, Visible = false }, screenGui)
    round(mainFrame, 18)
    make("UIStroke", { Color = RED, Thickness = 1.5, Transparency = 0.15 }, mainFrame)

    local header = make("Frame", { Size = UDim2.new(1, 0, 0, 50), BackgroundTransparency = 1, Active = true }, mainFrame)
    local titleTop = text(header, "HS STUDIOS", 17, WHITE, UDim2.fromOffset(14, 9), UDim2.new(1, -110, 0, 18))
    local titleSub = text(header, "Auto JJs", 11, RED, UDim2.fromOffset(14, 30), UDim2.new(1, -110, 0, 13))
    local statusText = text(header, "OFF", 12, GRAY, UDim2.new(1, -92, 0, 0), UDim2.new(0, 40, 1, 0), Enum.TextXAlignment.Right)
    local hideBtn, _, paintHide = prettyButton(header, "✕", UDim2.new(1, -40, 0, 11), UDim2.fromOffset(28, 28), 14, 12)
    paintHide(RED, DARK_RED)
    draggable(header, mainFrame)

    local function repoImage(fileName)
        local getAsset = getcustomasset or getsynasset
        if not (getAsset and writefile and isfile) then return nil end
        local success, asset = pcall(function()
            local cache = "HS_" .. fileName
            local got, body = pcall(function()
                return game:HttpGet("https://raw.githubusercontent.com/luckz12389-ai/Hard-studioa/main/" .. fileName)
            end)
            if got and string.sub(body, 2, 4) == "PNG" then writefile(cache, body) end
            if isfile(cache) then return getAsset(cache) end
            if isfile(fileName) then return getAsset(fileName) end
            return nil
        end)
        if success then return asset end
        warn("HS STUDIOS: imagem não carregou: " .. tostring(asset))
        return nil
    end

    -- imagem do repositório no cabeçalho e no botão redondo (sem ela, fica o texto)
    local art = repoImage("AUTO_JJS_sem_fundo.png")
    local ring = nil
    if art then
        local function picture(parent, position, size)
            local image = Instance.new("ImageLabel")
            image.Image = art
            image.ImageRectOffset = Vector2.new(65, 325) -- corta a borda transparente
            image.ImageRectSize = Vector2.new(840, 495)
            image.ScaleType = Enum.ScaleType.Fit
            image.BackgroundTransparency = 1
            image.Position = position
            image.Size = size
            image.Parent = parent
        end
        picture(header, UDim2.fromOffset(10, 2), UDim2.fromOffset(82, 46))
        picture(floatBtn, UDim2.fromOffset(3, 3), UDim2.new(1, -6, 1, -6))
        titleTop.Visible = false
        titleSub.Visible = false
        floatText.Visible = false
        paintFloat(SLATE_DARK, BG)
        ring = Instance.new("UIStroke")
        ring.Color = RED
        ring.Thickness = 2.5
        ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        ring.Parent = floatBtn
    end


    local function field(caption, value, pos)
        local card = make("Frame", { Position = pos, Size = UDim2.new(0.5, -15, 0, 58), BackgroundColor3 = CARD, BorderSizePixel = 0 }, mainFrame)
        round(card, 12)
        text(card, caption, 10, GRAY, UDim2.fromOffset(0, 8), UDim2.new(1, 0, 0, 12), Enum.TextXAlignment.Center)
        local box = make("TextBox", { Position = UDim2.fromOffset(8, 25), Size = UDim2.new(1, -16, 0, 26), BackgroundColor3 = SLATE_DARK, TextColor3 = WHITE, Text = string.format("%.2f", value), Font = Enum.Font.GothamBlack, TextSize = 15, ClearTextOnFocus = false }, card)
        round(box, 8)
        return box
    end

    local minBox = field("MÍNIMO (seg)", DEFAULT_MIN, UDim2.fromOffset(10, 58))
    local maxBox = field("MÁXIMO (seg)", DEFAULT_MAX, UDim2.new(0.5, 5, 0, 58))
    text(mainFrame, "Permitido: " .. HARD_MIN .. " a " .. HARD_MAX .. " segundo", 10, GRAY, UDim2.fromOffset(0, 124), UDim2.new(1, 0, 0, 14), Enum.TextXAlignment.Center)

    local toggleBtn, toggleText, paintToggle = prettyButton(mainFrame, "INICIAR", UDim2.fromOffset(10, 148), UDim2.new(1, -20, 0, 56), 16, 18)
    paintToggle(RED, DARK_RED)
    text(mainFrame, "HS STUDIOS • v1.0", 9, GRAY, UDim2.new(0, 0, 1, -28), UDim2.new(1, 0, 0, 16), Enum.TextXAlignment.Center)

    -- ===== Validação =====
    local function readDelays()
        minBox.Text = (minBox.Text:gsub(",", "."))
        maxBox.Text = (maxBox.Text:gsub(",", "."))

        local lo = tonumber(minBox.Text)
        local hi = tonumber(maxBox.Text)

        if not lo or lo <= 0 then lo = DEFAULT_MIN end
        if lo < HARD_MIN then lo = HARD_MIN end

        if not hi or hi <= 0 then hi = DEFAULT_MAX end
        if hi > HARD_MAX then hi = HARD_MAX end

        if lo >= hi then
            lo = math.max(HARD_MIN, hi - 0.05)
        end

        MIN_DELAY = lo
        MAX_DELAY = hi

        minBox.Text = string.format("%.2f", lo)
        maxBox.Text = string.format("%.2f", hi)
    end

    minBox.FocusLost:Connect(function() readDelays() end)
    maxBox.FocusLost:Connect(function() readDelays() end)

    -- ===== Update visual =====
    local function updateUI()
        if active then
            toggleText.Text = "PARAR"
            paintToggle(SLATE, SLATE_DARK)
            paintFloat(GREEN, DARK_GREEN)
            statusText.Text = "ON"
            statusText.TextColor3 = GREEN
        else
            toggleText.Text = "INICIAR"
            paintToggle(RED, DARK_RED)
            paintFloat(RED, DARK_RED)
            statusText.Text = "OFF"
            statusText.TextColor3 = GRAY
        end
        if ring then
            paintFloat(SLATE_DARK, BG)
            ring.Color = active and GREEN or RED
        end
    end

    -- ============================================================
    -- BOTÕES
    -- ============================================================
    toggleBtn.MouseButton1Click:Connect(function()
        active = not active
        lastClick = 0
        if active then readDelays() end
        updateUI()
    end)

    -- ============================================================
    -- TOGGLE DA UI pelo botão flutuante
    -- ============================================================
    floatBtn.MouseButton1Click:Connect(function()
        -- Só alterna se NÃO foi arrastado
        if floatMoved() then return end
        mainFrame.Visible = not mainFrame.Visible
        floatText.Text = mainFrame.Visible and "×" or "JJs"
    end)

    hideBtn.MouseButton1Click:Connect(function()
        mainFrame.Visible = false
        floatText.Text = "JJs"
    end)

    -- ===== Loop principal =====
    task.spawn(function()
        while true do
            pcall(scanAndClick)
            task.wait(0.1)
        end
    end)

    env.HardStudioJJToggle = function() mainFrame.Visible = not mainFrame.Visible end
    env.HardStudioJJClose = function()
        active = false
        screenGui:Destroy()
    end
end

local jacksOk, jacksError = pcall(startJacks)
if not jacksOk then warn("Hard Studio (Auto JJs): " .. tostring(jacksError)) end

--==================== PEÇAS DE INTERFACE (estilo HS) ====================--
local function hsKit(connections)
	local RED, DARK_RED = Color3.fromRGB(235, 35, 45), Color3.fromRGB(135, 8, 20)
	local SLATE, SLATE_DARK = Color3.fromRGB(62, 62, 76), Color3.fromRGB(36, 36, 46)
	local BG, WHITE, GRAY = Color3.fromRGB(14, 14, 18), Color3.fromRGB(255, 255, 255), Color3.fromRGB(165, 165, 178)

	local function make(class, props, parent)
		local obj = Instance.new(class)
		for k, v in pairs(props) do obj[k] = v end
		obj.Parent = parent
		return obj
	end

	local function corner(obj, radius)
		make("UICorner", { CornerRadius = UDim.new(0, radius) }, obj)
	end

	local function text(parent, value, size, color, pos, dim, align)
		return make("TextLabel", {
			BackgroundTransparency = 1, Text = value, TextSize = size, TextColor3 = color, Position = pos, Size = dim,
			Font = Enum.Font.GothamBold, TextXAlignment = align or Enum.TextXAlignment.Left, TextWrapped = true,
		}, parent)
	end

	local function prettyButton(parent, caption, pos, dim, radius, textSize)
		local b = make("TextButton", { Text = "", AutoButtonColor = false, Position = pos, Size = dim, BackgroundColor3 = WHITE, BorderSizePixel = 0 }, parent)
		corner(b, radius)
		local gradient = make("UIGradient", { Rotation = 90 }, b)
		make("UIStroke", { Color = WHITE, Transparency = 0.82, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
		local title = text(b, caption, textSize, WHITE, UDim2.new(), UDim2.fromScale(1, 1), Enum.TextXAlignment.Center)
		local scale = make("UIScale", {}, b)
		local function press(value)
			TweenService:Create(scale, TweenInfo.new(0.1), { Scale = value }):Play()
		end
		b.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then press(0.93) end
		end)
		b.InputEnded:Connect(function() press(1) end)
		local function paint(top, bottom)
			gradient.Color = ColorSequence.new(top, bottom)
		end
		paint(SLATE, SLATE_DARK)
		return b, title, paint
	end

	local function draggable(handle, target)
		local dragging, start, origin, moved = false, nil, nil, false
		handle.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging, moved, start, origin = true, false, input.Position, target.Position
				input.Changed:Connect(function()
					if input.UserInputState == Enum.UserInputState.End then dragging = false end
				end)
			end
		end)
		table.insert(connections, UserInputService.InputChanged:Connect(function(input)
			if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
				local delta = input.Position - start
				if math.abs(delta.X) > 3 or math.abs(delta.Y) > 3 then moved = true end
				target.Position = UDim2.new(origin.X.Scale, origin.X.Offset + delta.X, origin.Y.Scale, origin.Y.Offset + delta.Y)
			end
		end))
		return function() return moved end
	end

	return {
		make = make, corner = corner, text = text, prettyButton = prettyButton, draggable = draggable,
		RED = RED, DARK_RED = DARK_RED, SLATE = SLATE, SLATE_DARK = SLATE_DARK, BG = BG, WHITE = WHITE, GRAY = GRAY,
	}
end

--==================== COMANDOS (painel TOOLS) ====================--
local function startTools()
	if env.HardStudioToolsClose then pcall(env.HardStudioToolsClose) end

	local connections = {}
	local kit = hsKit(connections)
	local make, round, text, prettyButton, draggable = kit.make, kit.corner, kit.text, kit.prettyButton, kit.draggable
	local RED, DARK_RED, SLATE_DARK, BG, WHITE = kit.RED, kit.DARK_RED, kit.SLATE_DARK, kit.BG, kit.WHITE

	local gui = make("ScreenGui", { Name = "HSToolsGui", ResetOnSpawn = false, DisplayOrder = 998, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, nil)
	if gethui then
		gui.Parent = gethui()
	elseif not pcall(function() gui.Parent = game:GetService("CoreGui") end) then
		gui.Parent = LP:WaitForChild("PlayerGui")
	end

	local bubble, bubbleText, paintBubble = prettyButton(gui, "CMD", UDim2.new(0, 20, 0.5, 38), UDim2.fromOffset(56, 56), 28, 13)
	paintBubble(RED, DARK_RED)
	local bubbleMoved = draggable(bubble, bubble)
	bubble.Visible = false -- o painel só abre pelo hub (aba Tools)

	local window = make("Frame", { Position = UDim2.new(0.5, -135, 0.5, -125), Size = UDim2.fromOffset(270, 250), BackgroundColor3 = BG, BorderSizePixel = 0, Active = true, Visible = false }, gui)
	round(window, 18)
	make("UIStroke", { Color = RED, Thickness = 1.5, Transparency = 0.15 }, window)

	local header = make("Frame", { Size = UDim2.new(1, 0, 0, 50), BackgroundTransparency = 1, Active = true }, window)
	local toolsTop = text(header, "HS STUDIOS", 17, WHITE, UDim2.fromOffset(14, 9), UDim2.new(1, -60, 0, 18))
	local toolsSub = text(header, "Comandos", 11, RED, UDim2.fromOffset(14, 30), UDim2.new(1, -60, 0, 13))
	local hide, _, paintHide = prettyButton(header, "✕", UDim2.new(1, -40, 0, 11), UDim2.fromOffset(28, 28), 14, 12)
	paintHide(RED, DARK_RED)
	draggable(header, window)

	local function repoImage(fileName)
	    local getAsset = getcustomasset or getsynasset
	    if not (getAsset and writefile and isfile) then return nil end
	    local success, asset = pcall(function()
	        local cache = "HS_" .. fileName
	        local got, body = pcall(function()
	            return game:HttpGet("https://raw.githubusercontent.com/luckz12389-ai/Hard-studioa/main/" .. fileName)
	        end)
	        if got and string.sub(body, 2, 4) == "PNG" then writefile(cache, body) end
	        if isfile(cache) then return getAsset(cache) end
	        if isfile(fileName) then return getAsset(fileName) end
	        return nil
	    end)
	    if success then return asset end
	    warn("HS STUDIOS: imagem não carregou: " .. tostring(asset))
	    return nil
	end

	-- imagem do repositório no cabeçalho e no botão redondo (sem ela, fica o texto)
	local art = repoImage("AUTO_VOLVERS_sem_fundo.png")
	local ring = nil
	if art then
	    local function picture(parent, position, size)
	        local image = Instance.new("ImageLabel")
	        image.Image = art
	        image.ImageRectOffset = Vector2.new(65, 325) -- corta a borda transparente
	        image.ImageRectSize = Vector2.new(865, 390)
	        image.ScaleType = Enum.ScaleType.Fit
	        image.BackgroundTransparency = 1
	        image.Position = position
	        image.Size = size
	        image.Parent = parent
	    end
	    picture(header, UDim2.fromOffset(10, 2), UDim2.fromOffset(104, 46))
	    picture(bubble, UDim2.fromOffset(3, 3), UDim2.new(1, -6, 1, -6))
	    toolsTop.Visible = false
	    toolsSub.Visible = false
	    bubbleText.Visible = false
	    paintBubble(SLATE_DARK, BG)
	    ring = Instance.new("UIStroke")
	    ring.Color = RED
	    ring.Thickness = 2.5
	    ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	    ring.Parent = bubble
	end

	local turning = false
	-- gira o personagem no lugar; ângulo positivo = esquerda, negativo = direita
	local function turn(degrees)
		if turning then return end
		local character = LP.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not (humanoid and root) or humanoid.Health <= 0 or humanoid.Sit then return end
		turning = true
		local autoRotate = humanoid.AutoRotate
		local success, err = pcall(function()
			humanoid.AutoRotate = false
			local rotation = root.CFrame - root.CFrame.Position
			local elapsed, duration = 0, math.abs(degrees) > 90 and 0.45 or 0.3
			while elapsed < duration do
				elapsed = elapsed + RunService.Heartbeat:Wait()
				local alpha = math.min(elapsed / duration, 1)
				root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, math.rad(degrees) * alpha, 0) * rotation
			end
		end)
		humanoid.AutoRotate = autoRotate
		turning = false
		if not success then warn(err) end
	end

	local function command(caption, degrees, pos, dim, main)
		local b, _, paint = prettyButton(window, caption, pos, dim, 12, 12)
		if main then paint(RED, DARK_RED) end
		b.Activated:Connect(function() turn(degrees) end)
	end

	local half = UDim2.new(0.5, -15, 0, 54)
	command("ESQUERDA\nVOLVER", 90, UDim2.fromOffset(10, 56), half, true)
	command("DIREITA\nVOLVER", -90, UDim2.new(0.5, 5, 0, 56), half, true)
	command("RETAGUARDA VOLVER", 180, UDim2.fromOffset(10, 118), UDim2.new(1, -20, 0, 54), true)
	command("OITAVA À\nESQUERDA", 45, UDim2.fromOffset(10, 180), half)
	command("OITAVA À\nDIREITA", -45, UDim2.new(0.5, 5, 0, 180), half)

	bubble.Activated:Connect(function()
		if bubbleMoved() then return end
		window.Visible = not window.Visible
	end)
	hide.Activated:Connect(function() window.Visible = false end)

	env.HardStudioToolsToggle = function() window.Visible = not window.Visible end
	env.HardStudioToolsClose = function()
		for _, c in ipairs(connections) do c:Disconnect() end
		gui:Destroy()
	end
end

local toolsOk, toolsError = pcall(startTools)
if not toolsOk then warn("Hard Studio (Comandos): " .. tostring(toolsError)) end

--==================== GRAVADOR DE MOVIMENTOS (UI própria) ====================--
local function startMovement(openHub)
	if env.HardStudioRecorderClose then pcall(env.HardStudioRecorderClose) end

	local connections = {}
	local kit = hsKit(connections)
	local make, corner, text, prettyButton, draggable = kit.make, kit.corner, kit.text, kit.prettyButton, kit.draggable
	local RED, DARK_RED, SLATE, SLATE_DARK, BG, WHITE, GRAY = kit.RED, kit.DARK_RED, kit.SLATE, kit.SLATE_DARK, kit.BG, kit.WHITE, kit.GRAY
	local CARD = Color3.fromRGB(27, 27, 34)

	local gui = make("ScreenGui", { Name = "HSRecorderGui", ResetOnSpawn = false, DisplayOrder = 997, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, nil)
	if gethui then
		gui.Parent = gethui()
	elseif not pcall(function() gui.Parent = game:GetService("CoreGui") end) then
		gui.Parent = LP:WaitForChild("PlayerGui")
	end

	local icon = loadIcon()

	-- botão redondo para abrir/fechar o gravador
	local bubble, bubbleText, paintBubble = prettyButton(gui, "REC", UDim2.new(0, 20, 0.5, 104), UDim2.fromOffset(56, 56), 28, 14)
	paintBubble(RED, DARK_RED)
	local bubbleMoved = draggable(bubble, bubble)
	bubble.Visible = false -- só aparece enquanto grava; o painel abre pelo hub (aba Tools)
	if icon then
		bubbleText.Visible = false
		paintBubble(SLATE_DARK, BG)
		corner(make("ImageLabel", { Image = icon, Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, -8), BackgroundTransparency = 1 }, bubble), 24)
		make("UIStroke", { Color = RED, Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, bubble)
	end

	--------------- janela ---------------
	local window = make("Frame", { Position = UDim2.new(0.5, -160, 0.5, -170), Size = UDim2.fromOffset(320, 340), BackgroundColor3 = BG, BorderSizePixel = 0, Active = true, Visible = false }, gui)
	corner(window, 20)
	make("UIStroke", { Color = RED, Thickness = 1.5, Transparency = 0.1 }, window)
	local glow = make("Frame", { Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = RED, BorderSizePixel = 0 }, window)
	make("UIGradient", { Color = ColorSequence.new(DARK_RED, RED), Rotation = 0 }, glow)

	local header = make("Frame", { Size = UDim2.new(1, 0, 0, 54), BackgroundTransparency = 1, Active = true }, window)
	local offset = 16
	if icon then
		corner(make("ImageLabel", { Image = icon, Position = UDim2.fromOffset(12, 9), Size = UDim2.fromOffset(38, 38), BackgroundTransparency = 1 }, header), 10)
		offset = 58
	end
	text(header, "HS STUDIOS", 17, WHITE, UDim2.fromOffset(offset, 10), UDim2.new(1, -offset - 90, 0, 19))
	text(header, "Movement • Gravador", 11, RED, UDim2.fromOffset(offset, 31), UDim2.new(1, -offset - 90, 0, 14))
	local hubButton = prettyButton(header, "⛶", UDim2.new(1, -78, 0, 13), UDim2.fromOffset(30, 30), 15, 14)
	local hide, _, paintHide = prettyButton(header, "✕", UDim2.new(1, -42, 0, 13), UDim2.fromOffset(30, 30), 15, 13)
	paintHide(RED, DARK_RED)
	draggable(header, window)

	-- cartão de status
	local statusCard = make("Frame", { Position = UDim2.fromOffset(12, 58), Size = UDim2.new(1, -24, 0, 42), BackgroundColor3 = CARD, BorderSizePixel = 0 }, window)
	corner(statusCard, 12)
	local dot = make("Frame", { Position = UDim2.fromOffset(12, 15), Size = UDim2.fromOffset(12, 12), BackgroundColor3 = GRAY, BorderSizePixel = 0 }, statusCard)
	corner(dot, 6)
	local status = text(statusCard, "Pronto para gravar", 12, WHITE, UDim2.fromOffset(32, 0), UDim2.new(1, -42, 1, 0))

	local function page()
		return make("Frame", { Position = UDim2.fromOffset(12, 108), Size = UDim2.new(1, -24, 0, 180), BackgroundTransparency = 1, Visible = false }, window)
	end
	local recordPage, optionsPage, savedPage = page(), page(), page()

	--------------- página GRAVAR ---------------
	local record, recordText, paintRecordColor = prettyButton(recordPage, "● GRAVAR", UDim2.new(), UDim2.new(1, 0, 0, 56), 14, 17)
	local half = UDim2.new(0.5, -4, 0, 52)
	local play, playText = prettyButton(recordPage, "▶ PLAY", UDim2.fromOffset(0, 64), half, 14, 14)
	local loop, loopText, paintLoopColor = prettyButton(recordPage, "LOOP: OFF", UDim2.new(0.5, 4, 0, 64), half, 14, 13)
	local copy, copyText, paintCopy = prettyButton(recordPage, "COPIAR ROTA", UDim2.fromOffset(0, 124), UDim2.new(1, 0, 0, 52), 14, 14)
	paintCopy(RED, DARK_RED)

	--------------- página AJUSTES ---------------
	local slower = prettyButton(optionsPage, "−", UDim2.new(), UDim2.fromOffset(52, 36), 12, 20)
	local speedText = text(optionsPage, "Velocidade: 1x", 13, WHITE, UDim2.fromOffset(52, 0), UDim2.new(1, -104, 0, 36), Enum.TextXAlignment.Center)
	local faster = prettyButton(optionsPage, "+", UDim2.new(1, -52, 0, 0), UDim2.fromOffset(52, 36), 12, 20)

	local function changeSpeed(step)
		settings.speed = math.max(0.25, math.min(2, (settings.speed or 1) + step))
		speedText.Text = "Velocidade: " .. string.gsub(tostring(settings.speed), "%.0$", "") .. "x"
	end
	slower.Activated:Connect(function() changeSpeed(-0.25) end)
	faster.Activated:Connect(function() changeSpeed(0.25) end)

	local function option(caption, key, y)
		local b, title, paint = prettyButton(optionsPage, "", UDim2.fromOffset(0, y), UDim2.new(1, 0, 0, 40), 12, 12)
		local function refresh()
			title.Text = caption .. (settings[key] and "  •  ON" or "  •  OFF")
			if settings[key] then paint(RED, DARK_RED) else paint(SLATE, SLATE_DARK) end
		end
		b.Activated:Connect(function()
			settings[key] = not settings[key]
			refresh()
		end)
		refresh()
	end
	option("Animações do jogo", "anims", 44)
	option("Poses exatas (antes de gravar)", "poses", 90)
	option("Repetir de onde estou", "relative", 136)

	--------------- página SALVOS ---------------
	local nameBox = make("TextBox", {
		Text = "", PlaceholderText = "Nome do movimento", ClearTextOnFocus = false, Size = UDim2.new(1, 0, 0, 32),
		BackgroundColor3 = CARD, TextColor3 = WHITE, PlaceholderColor3 = GRAY, Font = Enum.Font.GothamBold, TextSize = 13, BorderSizePixel = 0,
	}, savedPage)
	corner(nameBox, 12)
	local save, _, paintSave = prettyButton(savedPage, "SALVAR ROTA", UDim2.fromOffset(0, 38), UDim2.new(1, 0, 0, 30), 12, 12)
	paintSave(RED, DARK_RED)
	local linkBox = make("TextBox", {
		Text = "", PlaceholderText = "Link da rota (Pastebin raw)", ClearTextOnFocus = false, Position = UDim2.fromOffset(0, 72), Size = UDim2.new(0.62, -4, 0, 30),
		BackgroundColor3 = CARD, TextColor3 = WHITE, PlaceholderColor3 = GRAY, Font = Enum.Font.GothamBold, TextSize = 11, BorderSizePixel = 0, TextTruncate = Enum.TextTruncate.AtEnd,
	}, savedPage)
	corner(linkBox, 12)
	local loadLink, _, paintLoadLink = prettyButton(savedPage, "CARREGAR", UDim2.new(0.62, 0, 0, 72), UDim2.new(0.38, 0, 0, 30), 12, 11)
	paintLoadLink(RED, DARK_RED)
	local list = make("ScrollingFrame", { Position = UDim2.fromOffset(0, 108), Size = UDim2.new(1, 0, 0, 72), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4, CanvasSize = UDim2.new() }, savedPage)

	--------------- gravação e replay ---------------
	local function paint()
		recordText.Text = recording and "■ PARAR" or "● GRAVAR"
		bubble.Visible = recording ~= nil -- a bolha só aparece gravando, para poder parar
		if recording then paintRecordColor(RED, DARK_RED) else paintRecordColor(SLATE, SLATE_DARK) end
		playText.Text = controller and "■ PARAR" or "▶ PLAY"
		loopText.Text = settings.loop and "LOOP: ON" or "LOOP: OFF"
		if settings.loop then paintLoopColor(RED, DARK_RED) else paintLoopColor(SLATE, SLATE_DARK) end
		dot.BackgroundColor3 = recording and RED or (controller and Color3.fromRGB(50, 215, 110) or GRAY)
	end

	local function recordIdle()
		if not alive then return end
		paint()
		if data and #data.frames > 0 then
			status.Text = string.format("Gravado: %.1fs • %d quadros", data.frames[#data.frames].t, #data.frames)
		else
			status.Text = "Pronto para gravar"
		end
	end

	local function stopAll()
		if recording then
			stopRecording()
			recordIdle()
		end
		if controller then controller.stop() end
	end

	local function toggleRecord()
		if recording then
			stopRecording()
			recordIdle()
			return
		end
		if controller then controller.stop() end
		data = nil
		local started = startRecording(function(time, count)
			status.Text = string.format("Gravando %.1fs • %d quadros", time, count)
		end, recordIdle)
		paint()
		if not started then status.Text = "Personagem não encontrado" end
	end

	local function togglePlay()
		if controller then
			controller.stop()
			return
		end
		stopAll()
		if not (data and #data.frames > 1) then
			status.Text = "Grave ou carregue um movimento primeiro"
			return
		end
		settings.onStatus = function(message) status.Text = message end
		settings.onFinish = function(reason)
			controller = nil
			if alive then
				paint()
				status.Text = reason or "Replay finalizado"
			end
		end
		controller = Engine.play(data, settings)
		paint()
		status.Text = controller and "Preparando..." or "Não foi possível reproduzir"
	end

	local function copyRoute()
		if recording then
			stopRecording()
			recordIdle()
		end
		if not (data and #data.frames > 1) then
			status.Text = "Grave ou carregue um movimento primeiro"
			return
		end
		local name = cleanName(nameBox.Text)
		local code = HttpService:JSONEncode(data)
		local clipboard = setclipboard or toclipboard
		if clipboard and pcall(clipboard, code) then
			status.Text = string.format("Rota copiada (%d KB)", math.ceil(#code / 1024))
		elseif hasFiles and pcall(function()
			ensureFolder()
			writefile(FOLDER .. "/" .. name .. ".json", code)
		end) then
			status.Text = "Não copiou. Salvo em " .. name .. ".json"
		else
			status.Text = "Executor não permitiu copiar nem salvar"
		end
	end

	local items = {}
	local function refreshSaved()
		for i = #items, 1, -1 do items[i]:Destroy() end
		items = {}
		if not hasFiles then
			status.Text = "Executor sem suporte a arquivos"
			return
		end
		ensureFolder()
		for _, path in ipairs(listfiles(FOLDER)) do
			local name = string.match(path, "([^/\\]+)%.json$")
			if name then
				local b = prettyButton(list, name, UDim2.fromOffset(0, #items * 34), UDim2.new(1, -8, 0, 30), 10, 12)
				table.insert(items, b)
				b.Activated:Connect(function()
					stopAll()
					local success, result = pcall(function()
						return HttpService:JSONDecode(readfile(FOLDER .. "/" .. name .. ".json"))
					end)
					if success and type(result) == "table" and result.frames then
						data = result
						nameBox.Text = name
						recordIdle()
						status.Text = "Carregado: " .. name
					else
						status.Text = "Arquivo inválido"
					end
				end)
			end
		end
		list.CanvasSize = UDim2.fromOffset(0, #items * 34)
	end

	local function saveFiles()
		if not hasFiles then
			status.Text = "Executor sem suporte a arquivos"
			return
		end
		if recording then
			stopRecording()
			recordIdle()
		end
		if not (data and #data.frames > 1) then
			status.Text = "Nada para salvar"
			return
		end
		local name = cleanName(nameBox.Text)
		local success, err = pcall(function()
			ensureFolder()
			writefile(FOLDER .. "/" .. name .. ".json", HttpService:JSONEncode(data))
		end)
		if success then
			refreshSaved()
			status.Text = "Salvo: " .. name
		else
			status.Text = "Erro ao salvar (veja o console)"
			warn(err)
		end
	end

	local function loadFromLink()
		local url = string.gsub(linkBox.Text or "", "%s", "")
		if url == "" then
			status.Text = "Cole o link da rota"
			return
		end
		stopAll()
		status.Text = "Baixando rota..."
		local success, result = pcall(function()
			return HttpService:JSONDecode(game:HttpGet(url))
		end)
		if success and type(result) == "table" and type(result.frames) == "table" and #result.frames > 1 then
			data = result
			recordIdle()
			status.Text = string.format("Rota carregada: %.1fs • %d quadros", result.frames[#result.frames].t, #result.frames)
		else
			status.Text = "Link inválido (use o link raw da rota)"
		end
	end
	loadLink.Activated:Connect(function() task.spawn(loadFromLink) end)

	record.Activated:Connect(toggleRecord)
	play.Activated:Connect(togglePlay)
	copy.Activated:Connect(copyRoute)
	loop.Activated:Connect(function()
		settings.loop = not settings.loop
		paint()
	end)
	save.Activated:Connect(saveFiles)

	--------------- navegação ---------------
	local navigation = {}
	local function show(target)
		for _, entry in ipairs(navigation) do
			entry.page.Visible = entry.page == target
			if entry.page == target then entry.paint(RED, DARK_RED) else entry.paint(SLATE, SLATE_DARK) end
		end
		if target == savedPage then pcall(refreshSaved) end
	end
	for i, entry in ipairs({ { "GRAVAR", recordPage }, { "AJUSTES", optionsPage }, { "SALVOS", savedPage } }) do
		local b, _, paintTab = prettyButton(window, entry[1], UDim2.new(0, 12 + (i - 1) * 98, 1, -44), UDim2.fromOffset(92, 34), 12, 12)
		table.insert(navigation, { page = entry[2], paint = paintTab })
		b.Activated:Connect(function() show(entry[2]) end)
	end
	show(recordPage)
	paint()

	hubButton.Activated:Connect(function()
		window.Visible = false
		openHub()
	end)
	hide.Activated:Connect(function() window.Visible = false end)
	bubble.Activated:Connect(function()
		if bubbleMoved() then return end
		window.Visible = not window.Visible
	end)

	table.insert(connections, LP.CharacterAdded:Connect(stopAll))

	local movement = {}
	function movement.open() window.Visible = true end
	function movement.close()
		if not alive then return end
		stopAll()
		alive = false
		for _, c in ipairs(connections) do c:Disconnect() end
		gui:Destroy()
	end
	env.HardStudioRecorderClose = movement.close
	return movement
end

--==================== PARKOURS (rotas, hologramas e auto início) ====================--
local RED_ROUTE, ORANGE_ROUTE, BLUE_ROUTE = Color3.fromRGB(255, 60, 70), Color3.fromRGB(255, 176, 30), Color3.fromRGB(60, 200, 255)
local PARKOURS = {
	{
		name = "Parkour 1", image = "PARKOUR_1.png",
		routes = {
			{ name = "Sem Burla", desc = "PARA APG ENTRE OUTROS", url = "https://pastebin.com/raw/F2WEZqN7", color = RED_ROUTE },
			{ name = "Lento", url = "https://pastebin.com/raw/kxFqCtMb", color = ORANGE_ROUTE },
			{ name = "Rápido", url = "https://pastebin.com/raw/KWZWnbLn", color = BLUE_ROUTE },
		},
	},
	{
		name = "Parkour 2", image = "PARKOUR_2.png",
		routes = {
			{ name = "Rápido", url = "https://pastebin.com/raw/x4s4U0zr", color = BLUE_ROUTE },
			{ name = "Médio", url = "https://pastebin.com/raw/851fgH5Z", color = ORANGE_ROUTE },
			{ name = "Lento", url = "https://pastebin.com/raw/UVn2Zuvq", color = RED_ROUTE },
		},
	},
}
local ROUTES = {}
for _, group in ipairs(PARKOURS) do
	group.selected = group.routes[1]
	for _, route in ipairs(group.routes) do
		route.group = group
		route.label = group.name .. " • " .. route.name
		table.insert(ROUTES, route)
	end
end

local function startParkours()
	if env.HardStudioParkoursClose then pcall(env.HardStudioParkoursClose) end

	local connections = {}
	local kit = hsKit(connections)
	local make, corner, text, prettyButton, draggable = kit.make, kit.corner, kit.text, kit.prettyButton, kit.draggable
	local RED, DARK_RED, BG, WHITE = kit.RED, kit.DARK_RED, kit.BG, kit.WHITE

	local gui = make("ScreenGui", { Name = "HSParkoursGui", ResetOnSpawn = false, DisplayOrder = 996, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, nil)
	if gethui then
		gui.Parent = gethui()
	elseif not pcall(function() gui.Parent = game:GetService("CoreGui") end) then
		gui.Parent = LP:WaitForChild("PlayerGui")
	end

	local module = {}
	local holoOn, autoOn, radius, loopOn = false, false, 4, false
	local currentOpts = nil
	local function activeRoutes()
		local list = {}
		for _, group in ipairs(PARKOURS) do table.insert(list, group.selected) end
		return list
	end
	local current, currentRoute, token = nil, nil, 0
	local folder, holograms, armed = nil, {}, {}
	local closed = false

	--------------- aviso no topo ---------------
	local pill = make("Frame", { Position = UDim2.new(0.5, -150, 0, 12), Size = UDim2.fromOffset(300, 50), BackgroundColor3 = BG, BorderSizePixel = 0, Active = true, Visible = false }, gui)
	corner(pill, 14)
	make("UIStroke", { Color = RED, Thickness = 1.5, Transparency = 0.1 }, pill)
	local pillText = text(pill, "", 11, WHITE, UDim2.fromOffset(12, 4), UDim2.new(1, -104, 1, -8))
	local pillStop, _, paintStop = prettyButton(pill, "■ PARAR", UDim2.new(1, -86, 0, 9), UDim2.fromOffset(76, 32), 10, 11)
	paintStop(RED, DARK_RED)
	draggable(pill, pill)
	local pillToken = 0
	local function report(message, ended)
		pillToken = pillToken + 1
		local mine = pillToken
		pillText.Text = message
		pill.Visible = true
		if ended then
			task.delay(4, function()
				if mine == pillToken and pill.Parent then pill.Visible = false end
			end)
		end
	end

	--------------- download das rotas ---------------
	local function fetch(route)
		if route.data then return true end
		local success, result = pcall(function()
			return HttpService:JSONDecode(game:HttpGet(route.url))
		end)
		if success and type(result) == "table" and type(result.frames) == "table" and #result.frames > 1 and result.origin then
			route.data, route.err = result, nil
			return true
		end
		route.err = success and "rota inválida" or tostring(result)
		return false
	end

	local function startCFrame(route)
		return Engine.toCF(route.data.origin) * Engine.toCF(route.data.frames[1].c)
	end

	--------------- reprodução ---------------
	local function stopRoute()
		token = token + 1
		if current then
			current.stop()
		end
		current, currentRoute = nil, nil
	end

	function module.stop()
		stopRoute()
		pill.Visible = false
	end

	function module.play(route)
		if currentRoute == route then
			stopRoute()
			report(route.label .. ": parado", true)
			return
		end
		stopRoute()
		if controller then controller.stop() end
		currentRoute = route
		token = token + 1
		local mine = token
		report(route.label .. "\nBaixando rota...")
		task.spawn(function()
			local ok = fetch(route)
			if mine ~= token or closed then return end
			if not ok then
				currentRoute = nil
				report(route.label .. "\nNão consegui baixar a rota", true)
				warn("HS STUDIOS: " .. tostring(route.err))
				return
			end
			local started
			currentOpts = {
				loop = loopOn, speed = 1, relative = false, anims = true, poses = false,
				onStatus = function(message)
					if mine == token then report(route.label .. "\n" .. message) end
				end,
				onFinish = function(reason)
					if mine ~= token then return end
					current, currentRoute = nil, nil
					report(route.label .. "\n" .. (reason or "Rota finalizada"), true)
				end,
			}
			started = Engine.play(route.data, currentOpts)
			if mine ~= token then
				if started then started.stop() end
				return
			end
			current = started
			if not started then
				currentRoute = nil
				report(route.label .. "\nPersonagem não encontrado", true)
			end
		end)
	end
	pillStop.Activated:Connect(function()
		stopRoute()
		pill.Visible = false
	end)

	--------------- hologramas e linhas ---------------
	local function clearHolograms()
		if folder then folder:Destroy() end
		folder, holograms = nil, {}
	end

	local function buildLine(route, parent)
		local frames, base = route.data.frames, Engine.toCF(route.data.origin)
		local last
		local count = 0
		for i, frame in ipairs(frames) do
			local point = (base * Engine.toCF(frame.c)).Position
			if not last or (point - last).Magnitude >= 2.5 or i == #frames then
				if last and count < 500 then
					local length = (point - last).Magnitude
					if length > 0.05 then
						local segment = make("Part", {
							Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
							Material = Enum.Material.Neon, Color = route.color, Transparency = 0.25,
							Size = Vector3.new(0.3, 0.3, length),
							CFrame = CFrame.lookAt(last, point) * CFrame.new(0, 0, -length / 2),
						}, parent)
						count = count + 1
					end
				end
				last = point
			end
		end
	end

	local function buildHologram(route, parent)
		local character = LP.Character
		if not character then return end
		pcall(function() character.Archivable = true end)
		local clone = character:Clone()
		if not clone then return end
		for _, item in ipairs(clone:GetDescendants()) do
			if item:IsA("BasePart") then
				item.Anchored, item.CanCollide, item.CanQuery, item.CanTouch, item.Massless = true, false, false, false, true
				item.CastShadow = false
				item.Material = Enum.Material.Neon
				item.Color = route.color
				item.Transparency = item.Name == "HumanoidRootPart" and 1 or 0.45
				if item:IsA("MeshPart") then pcall(function() item.TextureID = "" end) end
			elseif item:IsA("Decal") or item:IsA("Texture") or item:IsA("Shirt") or item:IsA("Pants") or item:IsA("ShirtGraphic")
				or item:IsA("SurfaceAppearance") or item:IsA("LuaSourceContainer") or item:IsA("Sound") or item:IsA("ForceField")
				or item:IsA("Humanoid") or item:IsA("BillboardGui") then
				item:Destroy()
			end
		end
		local startCF = startCFrame(route)
		clone.Name = "HS_Holo_" .. route.label
		clone:PivotTo(startCF)
		clone.Parent = parent
		local root = clone:FindFirstChild("HumanoidRootPart") or clone.PrimaryPart
		if root then
			local board = make("BillboardGui", { Adornee = root, Size = UDim2.fromOffset(200, 36), StudsOffset = Vector3.new(0, 4.2, 0), AlwaysOnTop = true }, clone)
			local label = text(board, route.label, 14, WHITE, UDim2.new(), UDim2.fromScale(1, 1), Enum.TextXAlignment.Center)
			label.TextStrokeTransparency = 0.3
		end
		table.insert(holograms, { model = clone, cframe = startCF })
	end

	local function rebuildHolograms()
		clearHolograms()
		if not holoOn or closed then return end
		local mine = Instance.new("Folder")
		mine.Name = "HS_Parkour_Hologramas"
		mine.Parent = workspace
		folder = mine
		for _, route in ipairs(activeRoutes()) do
			task.spawn(function()
				if fetch(route) and folder == mine and not closed and route.group.selected == route then
					local success, err = pcall(function()
						buildLine(route, mine)
						buildHologram(route, mine)
					end)
					if not success then warn("HS STUDIOS (holograma " .. route.label .. "): " .. tostring(err)) end
				end
			end)
		end
	end

	function module.setHolograms(value)
		holoOn = value and true or false
		rebuildHolograms()
	end

	function module.setAuto(value)
		autoOn = value and true or false
		armed = {}
		if autoOn then
			for _, route in ipairs(activeRoutes()) do task.spawn(fetch, route) end
		end
	end

	function module.setLoop(value)
		loopOn = value and true or false
		if currentOpts then currentOpts.loop = loopOn end
	end

	function module.select(group, route)
		group.selected = route
		if autoOn then task.spawn(fetch, route) end
		if holoOn then rebuildHolograms() end
	end

	function module.setRadius(value)
		radius = tonumber(value) or 4
	end

	function module.reload()
		stopRoute()
		for _, route in ipairs(ROUTES) do route.data, route.err = nil, nil end
		rebuildHolograms()
		if autoOn then module.setAuto(true) end
	end

	-- hologramas flutuam devagar; auto início confere a distância
	local clock, check = 0, 0
	table.insert(connections, RunService.Heartbeat:Connect(function(dt)
		clock, check = clock + dt, check + dt
		for _, holo in ipairs(holograms) do
			if holo.model.Parent then
				holo.model:PivotTo(holo.cframe * CFrame.new(0, 0.35 + 0.25 * math.sin(clock * 2), 0))
			end
		end
		if check < 0.15 then return end
		check = 0
		if not autoOn or currentRoute then return end
		local character = LP.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not root or not humanoid or humanoid.Health <= 0 then return end
		for _, route in ipairs(activeRoutes()) do
			if route.data then
				local start = startCFrame(route).Position
				local flat = Vector3.new(root.Position.X - start.X, 0, root.Position.Z - start.Z).Magnitude
				local height = math.abs(root.Position.Y - start.Y)
				if flat > radius + 2 or height > 12 then
					armed[route] = true
				elseif armed[route] and flat <= radius and height <= 7 then
					armed[route] = false
					module.play(route)
					return
				end
			end
		end
	end))

	function module.close()
		if closed then return end
		closed = true
		stopRoute()
		clearHolograms()
		for _, c in ipairs(connections) do c:Disconnect() end
		gui:Destroy()
	end
	env.HardStudioParkoursClose = module.close
	return module
end

--==================== ESP (nome, vida, caixa, distância, linha e skeleton) ====================--
local function startEsp()
	if env.HardStudioEspClose then pcall(env.HardStudioEspClose) end

	local connections = {}
	local kit = hsKit(connections)
	local make = kit.make
	local RED = kit.RED
	local WHITE = kit.WHITE

	local function mount(gui)
		if gethui then
			gui.Parent = gethui()
		elseif not pcall(function() gui.Parent = game:GetService("CoreGui") end) then
			gui.Parent = LP:WaitForChild("PlayerGui")
		end
	end
	local gui = make("ScreenGui", { Name = "HSEspGui", ResetOnSpawn = false, DisplayOrder = 5, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, nil)
	mount(gui)
	local lineGui = make("ScreenGui", { Name = "HSEspLines", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 4, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, nil)
	mount(lineGui)

	local flags = { name = false, life = false, box = false, distance = false, line = false, skeleton = false }
	local maxDistance = 1000
	local entries = {}
	local closed = false

	local R15_BONES = {
		{ "Head", "UpperTorso" }, { "UpperTorso", "LowerTorso" },
		{ "UpperTorso", "LeftUpperArm" }, { "LeftUpperArm", "LeftLowerArm" }, { "LeftLowerArm", "LeftHand" },
		{ "UpperTorso", "RightUpperArm" }, { "RightUpperArm", "RightLowerArm" }, { "RightLowerArm", "RightHand" },
		{ "LowerTorso", "LeftUpperLeg" }, { "LeftUpperLeg", "LeftLowerLeg" }, { "LeftLowerLeg", "LeftFoot" },
		{ "LowerTorso", "RightUpperLeg" }, { "RightUpperLeg", "RightLowerLeg" }, { "RightLowerLeg", "RightFoot" },
	}
	local R6_BONES = {
		{ "Head", "Torso" }, { "Torso", "Left Arm" }, { "Torso", "Right Arm" }, { "Torso", "Left Leg" }, { "Torso", "Right Leg" },
	}

	local function removeEntry(player)
		local entry = entries[player]
		if not entry then return end
		entries[player] = nil
		if entry.board then entry.board:Destroy() end
		if entry.box then entry.box:Destroy() end
		for _, frame in ipairs(entry.lines) do frame:Destroy() end
	end

	local function createEntry(player, character)
		local anchor = character:FindFirstChild("Head") or character:FindFirstChild("HumanoidRootPart")
		if not anchor then return nil end
		local board = make("BillboardGui", {
			Name = "HSEsp", AlwaysOnTop = true, Size = UDim2.fromOffset(200, 50), StudsOffset = Vector3.new(0, 3.2, 0),
			Adornee = anchor, ResetOnSpawn = false, LightInfluence = 0,
		}, gui)
		make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Bottom }, board)
		local function line(order)
			return make("TextLabel", {
				BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 16), Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = WHITE,
				TextStrokeTransparency = 0.35, LayoutOrder = order, Text = "",
			}, board)
		end
		local box = make("SelectionBox", { Name = "HSEspBox", Adornee = character, Color3 = RED, LineThickness = 0.04, SurfaceTransparency = 1 }, gui)
		local entry = { character = character, board = board, box = box, name = line(1), life = line(2), distance = line(3), lines = {} }
		entries[player] = entry
		return entry
	end

	local function update()
		local anyOn = flags.name or flags.life or flags.box or flags.distance or flags.line or flags.skeleton
		local me = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
		local present = {}
		if anyOn and me then
			for _, player in ipairs(Players:GetPlayers()) do
				local character = player ~= LP and player.Character
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")
				local root = character and character:FindFirstChild("HumanoidRootPart")
				if humanoid and root and humanoid.Health > 0 then
					local distance = (root.Position - me.Position).Magnitude
					if distance <= maxDistance then
						present[player] = true
						local entry = entries[player]
						if entry and entry.character ~= character then
							removeEntry(player)
							entry = nil
						end
						entry = entry or createEntry(player, character)
						if entry then
							entry.humanoid = humanoid
							entry.root = root
							entry.name.Visible = flags.name
							entry.name.Text = tostring(player.DisplayName or player.Name)
							entry.life.Visible = flags.life
							local ratio = math.max(0, math.min(1, humanoid.Health / math.max(humanoid.MaxHealth, 1)))
							entry.life.Text = string.format("%d / %d HP", math.floor(humanoid.Health + 0.5), math.floor(humanoid.MaxHealth + 0.5))
							entry.life.TextColor3 = Color3.fromRGB(math.floor(255 * (1 - ratio)), math.floor(235 * ratio), 70)
							entry.distance.Visible = flags.distance
							entry.distance.Text = math.floor(distance + 0.5) .. " m"
							entry.box.Adornee = flags.box and character or nil
						end
					end
				end
			end
		end
		for player in pairs(entries) do
			if not present[player] then removeEntry(player) end
		end
	end

	-- linhas na tela (rodam todo quadro para não ficarem atrasadas)
	local function drawLine(entry, index, a, b, color, thickness)
		local frame = entry.lines[index]
		if not frame then
			frame = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), BorderSizePixel = 0, BackgroundColor3 = color }, lineGui)
			entry.lines[index] = frame
		end
		local dx, dy = b.X - a.X, b.Y - a.Y
		frame.BackgroundColor3 = color
		frame.Position = UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2)
		frame.Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy), thickness)
		frame.Rotation = math.deg(math.atan2(dy, dx))
		frame.Visible = true
	end

	local function drawScreen()
		local camera = workspace.CurrentCamera
		if not camera then return end
		local viewport = camera.ViewportSize
		local origin = { X = viewport.X / 2, Y = viewport.Y }
		for _, entry in pairs(entries) do
			local used = 0
			local character = entry.character
			if flags.line and entry.root and entry.root.Parent then
				local point = camera:WorldToViewportPoint(entry.root.Position)
				if point.Z > 0 then
					used = used + 1
					drawLine(entry, used, origin, { X = point.X, Y = point.Y }, RED, 1.5)
				end
			end
			if flags.skeleton and character and character.Parent then
				local bones = character:FindFirstChild("UpperTorso") and R15_BONES or R6_BONES
				for _, bone in ipairs(bones) do
					local partA, partB = character:FindFirstChild(bone[1]), character:FindFirstChild(bone[2])
					if partA and partB then
						local pa, pb = camera:WorldToViewportPoint(partA.Position), camera:WorldToViewportPoint(partB.Position)
						if pa.Z > 0 and pb.Z > 0 then
							used = used + 1
							drawLine(entry, used, { X = pa.X, Y = pa.Y }, { X = pb.X, Y = pb.Y }, WHITE, 1.5)
						end
					end
				end
			end
			for i = used + 1, #entry.lines do entry.lines[i].Visible = false end
		end
	end

	local clock = 0
	table.insert(connections, RunService.Heartbeat:Connect(function(dt)
		if closed then return end
		clock = clock + dt
		if clock >= 0.1 then
			clock = 0
			local success, err = pcall(update)
			if not success then warn("HS STUDIOS (ESP): " .. tostring(err)) end
		end
		if flags.line or flags.skeleton then
			local success, err = pcall(drawScreen)
			if not success then warn("HS STUDIOS (ESP linhas): " .. tostring(err)) end
		else
			for _, entry in pairs(entries) do
				for _, frame in ipairs(entry.lines) do frame.Visible = false end
			end
		end
	end))
	table.insert(connections, Players.PlayerRemoving:Connect(removeEntry))

	local module = {}
	function module.set(key, value) flags[key] = value and true or false end
	function module.setDistance(value) maxDistance = tonumber(value) or 1000 end
	function module.close()
		if closed then return end
		closed = true
		for _, c in ipairs(connections) do c:Disconnect() end
		gui:Destroy()
		lineGui:Destroy()
	end
	env.HardStudioEspClose = module.close
	return module
end

--==================== COMBAT (aim, hitbox e FOV) ====================--
local function startCombat()
	if env.HardStudioCombatClose then pcall(env.HardStudioCombatClose) end

	local connections = {}
	local kit = hsKit(connections)
	local make = kit.make
	local RED = kit.RED

	local gui = make("ScreenGui", { Name = "HSCombatGui", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 4, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, nil)
	if gethui then
		gui.Parent = gethui()
	elseif not pcall(function() gui.Parent = game:GetService("CoreGui") end) then
		gui.Parent = LP:WaitForChild("PlayerGui")
	end

	-- a mira do jogo fica no meio da tela, a ~42% da altura (conforme os prints)
	local settings = { head = false, torso = false, hitbox = false, fov = false, wall = false, radius = 120, smooth = 40, height = 42, hitboxSize = 8 }
	local closed = false

	local circle = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false, ZIndex = 5 }, gui)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, circle)
	make("UIStroke", { Color = RED, Thickness = 1.5, Transparency = 0.1 }, circle)
	local function paintCircle()
		circle.Size = UDim2.fromOffset(settings.radius * 2, settings.radius * 2)
		circle.Position = UDim2.new(0.5, 0, settings.height / 100, 0)
		circle.Visible = settings.fov
	end
	paintCircle()

	local function aimPart(character)
		if settings.head then
			return character:FindFirstChild("Head")
		end
		return character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso") or character:FindFirstChild("HumanoidRootPart")
	end

	local function visible(camera, part, character)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { LP.Character }
		local origin = camera.CFrame.Position
		local result = workspace:Raycast(origin, part.Position - origin, params)
		return result == nil or result.Instance:IsDescendantOf(character)
	end

	local function aim()
		if not (settings.head or settings.torso) then return end
		local camera = workspace.CurrentCamera
		if not camera then return end
		local viewport = camera.ViewportSize
		local cx, cy = viewport.X / 2, viewport.Y * settings.height / 100
		local bestPart, bestDistance
		for _, player in ipairs(Players:GetPlayers()) do
			local character = player ~= LP and player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local part = humanoid and humanoid.Health > 0 and aimPart(character)
			if part then
				local point = camera:WorldToViewportPoint(part.Position)
				if point.Z > 0 then
					local dx, dy = point.X - cx, point.Y - cy
					local distance = math.sqrt(dx * dx + dy * dy)
					if (not settings.fov or distance <= settings.radius) and (not bestDistance or distance < bestDistance) then
						if not settings.wall or visible(camera, part, character) then
							bestPart, bestDistance = part, distance
						end
					end
				end
			end
		end
		if not bestPart then return end
		local ray = camera:ViewportPointToRay(cx, cy)
		local current = ray.Direction.Unit
		local want = (bestPart.Position - camera.CFrame.Position).Unit
		local axis = current:Cross(want)
		local angle = math.acos(math.max(-1, math.min(1, current:Dot(want))))
		if axis.Magnitude < 1e-4 or angle < 1e-4 then return end
		local alpha = math.max(0.05, 1 - settings.smooth / 100)
		local rotation = CFrame.fromAxisAngle(axis.Unit, angle * alpha)
		local cf = camera.CFrame
		camera.CFrame = rotation * (cf - cf.Position) + cf.Position
	end

	-- hitbox expander (guarda o tamanho original para devolver depois)
	local originals = {}
	local function restore(root)
		local saved = originals[root]
		if not saved then return end
		originals[root] = nil
		if root.Parent then
			root.Size, root.Transparency, root.CanCollide = saved.size, saved.transparency, saved.collide
		end
	end
	local function restoreAll()
		for root in pairs(originals) do restore(root) end
	end
	local function updateHitbox()
		if not settings.hitbox then
			restoreAll()
			return
		end
		local wanted = Vector3.new(settings.hitboxSize, settings.hitboxSize, settings.hitboxSize)
		local seen = {}
		for _, player in ipairs(Players:GetPlayers()) do
			local character = player ~= LP and player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root then
				seen[root] = true
				if not originals[root] then
					originals[root] = { size = root.Size, transparency = root.Transparency, collide = root.CanCollide }
				end
				if root.Size ~= wanted then root.Size = wanted end
				root.Transparency = 0.7
				root.CanCollide = false
			end
		end
		for root in pairs(originals) do
			if not seen[root] then restore(root) end
		end
	end

	table.insert(connections, (RunService.RenderStepped or RunService.Heartbeat):Connect(function()
		if closed then return end
		local success, err = pcall(aim)
		if not success then warn("HS STUDIOS (Aim): " .. tostring(err)) end
	end))
	local clock = 0
	table.insert(connections, RunService.Heartbeat:Connect(function(dt)
		if closed then return end
		clock = clock + dt
		if clock < 0.2 then return end
		clock = 0
		local success, err = pcall(updateHitbox)
		if not success then warn("HS STUDIOS (Hitbox): " .. tostring(err)) end
	end))

	local module = {}
	function module.set(key, value)
		settings[key] = value and true or false
		paintCircle()
		if key == "hitbox" and not value then pcall(restoreAll) end
	end
	function module.setNumber(key, value)
		settings[key] = tonumber(value) or settings[key]
		paintCircle()
	end
	function module.close()
		if closed then return end
		closed = true
		pcall(restoreAll)
		for _, c in ipairs(connections) do c:Disconnect() end
		gui:Destroy()
	end
	env.HardStudioCombatClose = module.close
	return module
end

--==================== TROCAR NOME (só visual, só na sua tela) ====================--
local function startNameChanger()
	if env.HardStudioNameClose then pcall(env.HardStudioNameClose) end

	local connections = {}
	local active, newName = false, ""
	local original = {}   -- texto antes da troca
	local applied = {}    -- texto que a troca colocou
	local savedDisplay
	local clock = 0

	local function replacePlain(value, old, new)
		if old == "" then return value end
		local out, from = {}, 1
		while true do
			local first, last = string.find(value, old, from, true)
			if not first then break end
			table.insert(out, string.sub(value, from, first - 1))
			table.insert(out, new)
			from = last + 1
		end
		table.insert(out, string.sub(value, from))
		return table.concat(out)
	end

	local function swap(label)
		local current = label.Text
		if applied[label] == current then return end -- já trocado
		local result = current
		for _, old in ipairs({ LP.Name, LP.DisplayName }) do
			if old ~= "" and old ~= newName then result = replacePlain(result, old, newName) end
		end
		if result ~= current then
			original[label] = current
			applied[label] = result
			label.Text = result
		end
	end

	local function restoreAll()
		for label, text in pairs(original) do
			if label.Parent and label.Text == applied[label] then label.Text = text end
		end
		original, applied = {}, {}
		local humanoid = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
		if humanoid and savedDisplay then humanoid.DisplayName = savedDisplay end
		savedDisplay = nil
	end

	local function scan()
		if not active or newName == "" then return end
		local character = LP.Character
		if not character then return end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			if savedDisplay == nil then savedDisplay = humanoid.DisplayName end
			if humanoid.DisplayName ~= newName then humanoid.DisplayName = newName end
		end
		-- a plaquinha de nome em cima da cabeça fica dentro do personagem
		for _, item in ipairs(character:GetDescendants()) do
			if item:IsA("TextLabel") or item:IsA("TextButton") then swap(item) end
		end
	end

	table.insert(connections, RunService.Heartbeat:Connect(function(dt)
		clock = clock + dt
		if clock < 0.25 then return end
		clock = 0
		local success, err = pcall(scan)
		if not success then warn("HS STUDIOS (Nome): " .. tostring(err)) end
	end))

	local module = {}
	function module.apply(name)
		name = string.sub(tostring(name or ""), 1, 40)
		if name == "" then return false end
		if active then restoreAll() end
		newName, active = name, true
		pcall(scan)
		return true
	end
	function module.restore()
		active = false
		restoreAll()
	end
	function module.close()
		module.restore()
		for _, c in ipairs(connections) do c:Disconnect() end
	end
	env.HardStudioNameClose = module.close
	return module
end

--==================== INICIALIZAÇÃO COM AVISO DE ERRO ====================--
local currentStep, finished, errorGui = "iniciando", false, nil
local function step(name) currentStep = name end

-- Mostra o erro na tela, para não ficar só uma janela vazia
local function showError(message)
	warn("Hard Studio: " .. message)
	if errorGui then return end
	errorGui = Instance.new("ScreenGui")
	errorGui.Name = "HardStudioError"
	errorGui.ResetOnSpawn = false
	errorGui.DisplayOrder = 2000
	errorGui.Parent = (gethui and gethui()) or LP:WaitForChild("PlayerGui")
	local box = Instance.new("Frame")
	box.Size = UDim2.fromOffset(420, 230)
	box.Position = UDim2.new(0.5, -210, 0.5, -115)
	box.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
	box.Parent = errorGui
	local text = Instance.new("TextLabel")
	text.Size = UDim2.new(1, -20, 1, -60)
	text.Position = UDim2.fromOffset(10, 8)
	text.BackgroundTransparency = 1
	text.TextColor3 = Color3.new(1, 1, 1)
	text.Font = Enum.Font.Code
	text.TextSize = 12
	text.TextWrapped = true
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.TextYAlignment = Enum.TextYAlignment.Top
	text.ClipsDescendants = true
	text.Text = "HS STUDIOS - erro\n\n" .. message
	text.Parent = box
	local function errorButton(caption, x)
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(0.5, -15, 0, 36)
		b.Position = UDim2.new(x, x == 0 and 10 or 5, 1, -46)
		b.BackgroundColor3 = Color3.fromRGB(225, 28, 36)
		b.TextColor3 = Color3.new(1, 1, 1)
		b.Text = caption
		b.Parent = box
		return b
	end
	local copyButton = errorButton("Copiar erro", 0)
	copyButton.Activated:Connect(function()
		local copy = setclipboard or toclipboard
		if copy and pcall(copy, message) then copyButton.Text = "Copiado" end
	end)
	errorButton("Fechar", 0.5).Activated:Connect(function() errorGui:Destroy() end)
end

local function buildInterface()
	--==================== INTERFACE PRÓPRIA (estilo menu lateral flutuante) ====================--
	step("criando a interface")
	local connections = {}
	local kit = hsKit(connections)
	local make, corner, text, prettyButton, draggable = kit.make, kit.corner, kit.text, kit.prettyButton, kit.draggable
	local RED, DARK_RED, SLATE, SLATE_DARK, WHITE, GRAY = kit.RED, kit.DARK_RED, kit.SLATE, kit.SLATE_DARK, kit.WHITE, kit.GRAY
	local PANEL = Color3.fromRGB(14, 14, 17)
	local CARD = Color3.fromRGB(22, 22, 26)
	local ROW = Color3.fromRGB(31, 31, 37)
	local LINE = Color3.fromRGB(46, 46, 54)
	local XMAS_GREEN = Color3.fromRGB(38, 190, 100)
	local XMAS_GOLD = Color3.fromRGB(255, 205, 70)
	local XMAS_BLUE = Color3.fromRGB(80, 170, 255)

	local gui = make("ScreenGui", { Name = "HSHubGui", ResetOnSpawn = false, DisplayOrder = 995, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, nil)
	if gethui then
		gui.Parent = gethui()
	elseif not pcall(function() gui.Parent = game:GetService("CoreGui") end) then
		gui.Parent = LP:WaitForChild("PlayerGui")
	end

	local function medium(label)
		label.Font = Enum.Font.GothamMedium
		return label
	end

	-- animações (padrões de Rayfield, Fluent e Orion): se o Tween falhar, aplica o valor direto
	local function tween(object, seconds, properties, style, direction)
		local played = pcall(function()
			TweenService:Create(object, TweenInfo.new(seconds, style or Enum.EasingStyle.Quint, direction or Enum.EasingDirection.Out), properties):Play()
		end)
		if not played then
			for key, value in pairs(properties) do pcall(function() object[key] = value end) end
		end
	end

	local root, setOpen
	local movement = startMovement(function() if setOpen then setOpen(true) end end)
	local parkours = startParkours()
	local function safeModule(starter, label)
		local ok, module = pcall(starter)
		if ok and type(module) == "table" then return module end
		warn("HS STUDIOS: " .. label .. " não iniciou: " .. tostring(module))
		local stub = {}
		function stub.set() end
		function stub.setNumber() end
		function stub.setDistance() end
		function stub.close() end
		function stub.apply() return false end
		function stub.restore() end
		return stub
	end
	local esp = safeModule(startEsp, "ESP")
	local combat = safeModule(startCombat, "Combat")
	local namer = safeModule(startNameChanger, "Nome")
	local icon = loadIcon()

	local function loadBackground()
		local getAsset = getcustomasset or getsynasset
		if not (getAsset and writefile and isfile) then return nil end
		local success, asset = pcall(function()
			local file, cache = "HS_FUNDO.png", "HS_cache_FUNDO.png"
			local got, body = pcall(function()
				return game:HttpGet("https://raw.githubusercontent.com/luckz12389-ai/Hard-studioa/main/" .. file)
			end)
			if got and string.sub(body, 2, 4) == "PNG" then writefile(cache, body) end
			if isfile(cache) then return getAsset(cache) end
			if isfile(file) then return getAsset(file) end
			return nil
		end)
		if success then return asset end
		return nil
	end

	--------------- imagens do repositório ---------------
	local IMAGES = {
		["PARKOURS.png"] = { 79, 473, 839, 121 }, ["PARKOUR_1.png"] = { 80, 382, 835, 307 }, ["PARKOUR_2.png"] = { 80, 382, 835, 306 },
		["icon_home.png"] = { 43, 62, 426, 368 }, ["icon_parkour.png"] = { 57, 42, 420, 426 }, ["icon_esp.png"] = { 43, 112, 426, 288 },
		["icon_tools.png"] = { 94, 38, 324, 430 }, ["icon_combat.png"] = { 62, 62, 389, 348 }, ["icon_info.png"] = { 48, 48, 416, 416 },
	}
	local function repoImage(fileName)
		local getAsset = getcustomasset or getsynasset
		if not (getAsset and writefile and isfile) then return nil end
		local success, asset = pcall(function()
			local cache = "HS_" .. fileName
			local got, body = pcall(function()
				return game:HttpGet("https://raw.githubusercontent.com/luckz12389-ai/Hard-studioa/main/" .. fileName)
			end)
			if got and string.sub(body, 2, 4) == "PNG" then writefile(cache, body) end
			if isfile(cache) then return getAsset(cache) end
			if isfile(fileName) then return getAsset(fileName) end
			return nil
		end)
		if success then return asset end
		return nil
	end
	-- baixa em segundo plano; se a imagem não existir, o texto continua no lugar
	local pending = 0
	local function putImage(label, fileName, onLoaded)
		pending = pending + 1
		task.spawn(function()
			local asset = repoImage(fileName)
			pending = pending - 1
			if not (asset and label.Parent) then return end
			label.Image = asset
			local rect = IMAGES[fileName]
			if rect then
				label.ImageRectOffset = Vector2.new(rect[1], rect[2])
				label.ImageRectSize = Vector2.new(rect[3], rect[4])
			end
			if onLoaded then onLoaded() end
		end)
	end
	local function newImage(parent, position, size)
		return make("ImageLabel", { BackgroundTransparency = 1, Position = position, Size = size, ScaleType = Enum.ScaleType.Fit }, parent)
	end

	--------------- notificações (toasts que deslizam, estilo Rayfield) ---------------
	local toastHolder = make("Frame", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -16), Size = UDim2.fromOffset(240, 260), BackgroundTransparency = 1 }, gui)
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Bottom }, toastHolder)
	local toastOrder = 0
	local function notify(title, body)
		toastOrder = toastOrder + 1
		local slot = make("Frame", { Size = UDim2.new(1, 0, 0, 50), BackgroundTransparency = 1, LayoutOrder = toastOrder }, toastHolder)
		local toast = make("Frame", { Position = UDim2.fromOffset(260, 0), Size = UDim2.fromScale(1, 1), BackgroundColor3 = CARD, BorderSizePixel = 0 }, slot)
		corner(toast, 10)
		make("UIStroke", { Color = LINE, Transparency = 0.1 }, toast)
		corner(make("Frame", { Position = UDim2.fromOffset(6, 10), Size = UDim2.fromOffset(3, 30), BackgroundColor3 = RED, BorderSizePixel = 0 }, toast), 2)
		text(toast, tostring(title), 12, WHITE, UDim2.fromOffset(18, 8), UDim2.new(1, -26, 0, 16))
		medium(text(toast, tostring(body or ""), 10, GRAY, UDim2.fromOffset(18, 26), UDim2.new(1, -26, 0, 14)))
		tween(toast, 0.4, { Position = UDim2.fromOffset(0, 0) }, Enum.EasingStyle.Back)
		task.delay(2.6, function()
			tween(toast, 0.3, { Position = UDim2.fromOffset(260, 0) }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
			task.delay(0.35, function() slot:Destroy() end)
		end)
	end

	--------------- estrutura: menu lateral + painel ---------------
	root = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0), Size = UDim2.fromOffset(640, 350), BackgroundTransparency = 1, Visible = false }, gui)
	local rootScale = make("UIScale", { Scale = 1 }, root)
	local isOpen = false
	setOpen = function(visible)
		if visible == isOpen then return end
		isOpen = visible
		if visible then
			root.Visible = true
			rootScale.Scale = 0.88
			tween(rootScale, 0.38, { Scale = 1 }, Enum.EasingStyle.Back)
		else
			tween(rootScale, 0.16, { Scale = 0.9 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			task.delay(0.17, function()
				if not isOpen then root.Visible = false end
			end)
		end
	end

	local rail = make("Frame", { Position = UDim2.fromOffset(0, 10), Size = UDim2.fromOffset(60, 330), BackgroundColor3 = PANEL, BackgroundTransparency = 0.05, BorderSizePixel = 0, Active = true }, root)
	corner(rail, 14)
	make("UIStroke", { Color = LINE, Transparency = 0.1 }, rail)
	draggable(rail, root)

	local panel = make("Frame", { Position = UDim2.fromOffset(72, 0), Size = UDim2.fromOffset(568, 350), BackgroundColor3 = PANEL, BackgroundTransparency = 0.04, BorderSizePixel = 0, ClipsDescendants = true }, root)
	corner(panel, 16)
	local panelStroke = make("UIStroke", { Color = WHITE, Thickness = 1.5, Transparency = 0.15 }, panel)
	local normalStroke = ColorSequence.new({
		ColorSequenceKeypoint.new(0, RED), ColorSequenceKeypoint.new(0.35, LINE), ColorSequenceKeypoint.new(0.65, LINE), ColorSequenceKeypoint.new(1, RED),
	})
	local xmasStroke = ColorSequence.new({
		ColorSequenceKeypoint.new(0, RED), ColorSequenceKeypoint.new(0.25, XMAS_GREEN), ColorSequenceKeypoint.new(0.5, WHITE),
		ColorSequenceKeypoint.new(0.75, XMAS_GREEN), ColorSequenceKeypoint.new(1, RED),
	})
	local strokeGradient = make("UIGradient", { Color = xmasStroke }, panelStroke)
	table.insert(connections, RunService.Heartbeat:Connect(function()
		if isOpen then strokeGradient.Rotation = (os.clock() * 45) % 360 end
	end))
	local background = loadBackground()
	if background then
		make("ImageLabel", { Image = background, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ImageTransparency = 0.7, ScaleType = Enum.ScaleType.Crop }, panel)
	end

	-- barra de título
	local titlebar = make("Frame", { Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1, Active = true }, panel)
	draggable(titlebar, root)
	local textOffset = 16
	if icon then
		make("ImageLabel", { Image = icon, Position = UDim2.fromOffset(10, 5), Size = UDim2.fromOffset(34, 34), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit }, titlebar)
		textOffset = 52
	end
	text(titlebar, "HS STUDIOS", 14, WHITE, UDim2.fromOffset(textOffset, 14), UDim2.fromOffset(100, 16))
	local subtitle = medium(text(titlebar, "Movement", 10, GRAY, UDim2.fromOffset(textOffset + 100, 16), UDim2.fromOffset(110, 14)))
	subtitle.Text = "Feliz Natal ❄"
	subtitle.TextColor3 = XMAS_GREEN
	local hideButton, _, paintHide = prettyButton(titlebar, "✕", UDim2.new(1, -40, 0, 10), UDim2.fromOffset(28, 24), 12, 11)
	paintHide(RED, DARK_RED)

	--------------- clima natalino: luzes, neve, gorro e contagem ---------------
	local xmasOn, snowOn = true, true
	local function santaHat(parent, x, y, k)
		local hat = make("Frame", { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(30 * k, 26 * k), BackgroundTransparency = 1, ZIndex = 6 }, parent)
		local body = make("Frame", { Position = UDim2.fromOffset(4 * k, 1 * k), Size = UDim2.fromOffset(20 * k, 15 * k), BackgroundColor3 = RED, BorderSizePixel = 0, Rotation = -18, ZIndex = 6 }, hat)
		corner(body, math.floor(7 * k))
		local fur = make("Frame", { Position = UDim2.fromOffset(0, 13 * k), Size = UDim2.fromOffset(28 * k, 7 * k), BackgroundColor3 = WHITE, BorderSizePixel = 0, Rotation = -10, ZIndex = 7 }, hat)
		corner(fur, math.floor(4 * k))
		local ball = make("Frame", { Position = UDim2.fromOffset(18 * k, -2 * k), Size = UDim2.fromOffset(9 * k, 9 * k), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 7 }, hat)
		make("UICorner", { CornerRadius = UDim.new(1, 0) }, ball)
		return hat
	end
	local hats = {}
	-- o ícone novo já tem o gorro de Natal, então não desenhamos outro por cima

	-- fio de luzes piscando no topo do painel
	local lights = make("Frame", { Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1, ZIndex = 5, Active = false }, panel)
	local bulbColors = { RED, XMAS_GREEN, XMAS_GOLD, XMAS_BLUE }
	local bulbs = {}
	local bulbCount = 19
	for i = 1, bulbCount do
		local ratio = (i - 1) / (bulbCount - 1)
		local sag = math.sin(ratio * math.pi * 3) * 2.5
		local bulb = make("Frame", { Position = UDim2.new(ratio, -3, 0, 3 + sag), Size = UDim2.fromOffset(6, 9), BackgroundColor3 = bulbColors[(i - 1) % 4 + 1], BorderSizePixel = 0, ZIndex = 5 }, lights)
		make("UICorner", { CornerRadius = UDim.new(1, 0) }, bulb)
		bulbs[i] = bulb
	end

	-- neve caindo e neve no chão
	local snow = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 4, Active = false }, panel)
	local flakes = {}
	for i = 1, 30 do
		local size = 2 + (i % 4)
		local flake = make("Frame", { Size = UDim2.fromOffset(size, size), BackgroundColor3 = WHITE, BackgroundTransparency = 0.1 + (i % 5) * 0.1, BorderSizePixel = 0, ZIndex = 4 }, snow)
		make("UICorner", { CornerRadius = UDim.new(1, 0) }, flake)
		flakes[i] = { frame = flake, x = (i * 53) % 568, y = (i * 37) % 350, speed = 18 + (i % 6) * 9, sway = 6 + (i % 4) * 4, phase = i }
	end
	local ground = make("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 5), BackgroundColor3 = WHITE, BackgroundTransparency = 0.2, BorderSizePixel = 0, ZIndex = 4 }, snow)
	make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) }), Rotation = 90 }, ground)

	table.insert(connections, RunService.Heartbeat:Connect(function(dt)
		if not (isOpen and xmasOn) then return end
		local now = os.clock()
		for i, bulb in ipairs(bulbs) do
			bulb.BackgroundTransparency = 0.05 + 0.5 * (0.5 + 0.5 * math.sin(now * 3 + i * 1.3))
		end
		if not snowOn then return end
		for _, f in ipairs(flakes) do
			f.y = f.y + f.speed * dt
			if f.y > 352 then f.y = -6 end
			f.frame.Position = UDim2.fromOffset(f.x + math.sin(now * 0.9 + f.phase) * f.sway, f.y)
		end
	end))

	local function setXmas(on)
		xmasOn = on
		lights.Visible = on
		snow.Visible = on and snowOn
		for _, hat in ipairs(hats) do hat.Visible = on end
		strokeGradient.Color = on and xmasStroke or normalStroke
	end
	local function setSnow(on)
		snowOn = on
		snow.Visible = xmasOn and on
	end

	--------------- páginas ---------------
	local pages, railItems = {}, {}
	local tabLabel
	local function newPage(key)
		local page = make("ScrollingFrame", {
			Position = UDim2.fromOffset(0, 92), Size = UDim2.new(1, 0, 1, -92), BackgroundTransparency = 1, BorderSizePixel = 0,
			ScrollBarThickness = 3, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false,
		}, panel)
		make("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 14), PaddingBottom = UDim.new(0, 14) }, page)
		local holder = make("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, page)
		make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }, holder)
		local function column(order)
			local col = make("Frame", { Size = UDim2.new(0.5, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = order }, holder)
			make("UIListLayout", { Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }, col)
			return col
		end
		pages[key] = page
		return page, column(1), column(2)
	end

	local fadeCover
	local function showPage(key, title)
		for name, page in pairs(pages) do
			if name == key then
				if not page.Visible then
					page.Position = UDim2.fromOffset(0, 108)
					page.Visible = true
					tween(page, 0.38, { Position = UDim2.fromOffset(0, 92) })
					if fadeCover then
						fadeCover.BackgroundTransparency = 0.15
						tween(fadeCover, 0.34, { BackgroundTransparency = 1 })
					end
				end
			else
				page.Visible = false
			end
		end
		for name, item in pairs(railItems) do item.set(name == key) end
		tabLabel.Text = title
	end

	-- aba central com sublinhado
	local tab = make("Frame", { Position = UDim2.new(0.5, -62, 0, 46), Size = UDim2.fromOffset(124, 38), BackgroundColor3 = ROW, BorderSizePixel = 0 }, panel)
	corner(tab, 10)
	make("UIStroke", { Color = LINE, Transparency = 0.1 }, tab)
	tabLabel = text(tab, "Parkours", 12, WHITE, UDim2.new(), UDim2.new(1, 0, 1, -4), Enum.TextXAlignment.Center)
	fadeCover = make("Frame", { Position = UDim2.fromOffset(0, 92), Size = UDim2.new(1, 0, 1, -92), BackgroundColor3 = PANEL, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 8, Active = false }, panel)
	make("Frame", { Position = UDim2.new(0.5, -12, 1, -7), Size = UDim2.fromOffset(24, 3), BackgroundColor3 = RED, BorderSizePixel = 0 }, tab)

	--------------- blocos reutilizáveis ---------------
	local counters = setmetatable({}, { __mode = "k" })
	local function place(parent, obj)
		counters[parent] = (counters[parent] or 0) + 1
		obj.LayoutOrder = counters[parent]
		return obj
	end

	local function card(column, title)
		local frame = make("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = CARD, BackgroundTransparency = 0.1, BorderSizePixel = 0 }, column)
		place(column, frame)
		corner(frame, 12)
		make("UIStroke", { Color = LINE, Transparency = 0.2 }, frame)
		make("UIListLayout", { Padding = UDim.new(0, 7), SortOrder = Enum.SortOrder.LayoutOrder }, frame)
		make("UIPadding", { PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 12), PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }, frame)
		local titleLabel = text(frame, title, 12, WHITE, UDim2.new(), UDim2.new(1, 0, 0, 16))
		place(frame, titleLabel)
		return frame, titleLabel
	end

	local function checkbox(parent, caption, callback)
		local b = make("TextButton", { Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 26) }, parent)
		place(parent, b)
		medium(text(b, caption, 12, WHITE, UDim2.fromOffset(0, 0), UDim2.new(1, -46, 1, 0)))
		local track = make("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(34, 18), BackgroundColor3 = ROW, BorderSizePixel = 0 }, b)
		make("UICorner", { CornerRadius = UDim.new(1, 0) }, track)
		local stroke = make("UIStroke", { Color = LINE, Transparency = 0 }, track)
		local knob = make("Frame", { Position = UDim2.new(0, 3, 0.5, -6), Size = UDim2.fromOffset(12, 12), BackgroundColor3 = GRAY, BorderSizePixel = 0 }, track)
		make("UICorner", { CornerRadius = UDim.new(1, 0) }, knob)
		local value = false
		local function paint(animated)
			local seconds = animated and 0.22 or 0
			tween(track, seconds, { BackgroundColor3 = value and RED or ROW }, Enum.EasingStyle.Quint)
			tween(stroke, seconds, { Color = value and RED or LINE }, Enum.EasingStyle.Quint)
			tween(knob, seconds, { Position = UDim2.new(0, value and 19 or 3, 0.5, -6), BackgroundColor3 = value and WHITE or GRAY }, Enum.EasingStyle.Back)
		end
		b.Activated:Connect(function()
			value = not value
			paint(true)
			callback(value)
			notify(caption, value and "Ligado" or "Desligado")
		end)
		return function(newValue)
			value = newValue and true or false
			paint(true)
		end
	end

	local function slider(parent, caption, min, max, start, suffix, callback)
		local frame = make("Frame", { Size = UDim2.new(1, 0, 0, 38), BackgroundTransparency = 1 }, parent)
		place(parent, frame)
		medium(text(frame, caption, 11, GRAY, UDim2.new(), UDim2.new(1, -60, 0, 14)))
		local valueLabel = text(frame, "", 11, WHITE, UDim2.new(1, -60, 0, 0), UDim2.fromOffset(60, 14), Enum.TextXAlignment.Right)
		local track = make("TextButton", { Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(0, 20), Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1 }, frame)
		local bar = make("Frame", { Position = UDim2.new(0, 0, 0.5, -2), Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = ROW, BorderSizePixel = 0 }, track)
		corner(bar, 2)
		local fill = make("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = RED, BorderSizePixel = 0 }, bar)
		corner(fill, 2)
		local knob = make("Frame", { Size = UDim2.fromOffset(12, 12), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 0, 0.5, 0), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, bar)
		corner(knob, 6)
		local current
		local function set(value, silent)
			value = math.max(min, math.min(max, math.floor(value + 0.5)))
			if value == current then return end
			current = value
			local ratio = (value - min) / (max - min)
			tween(fill, 0.1, { Size = UDim2.new(ratio, 0, 1, 0) })
			tween(knob, 0.1, { Position = UDim2.new(ratio, 0, 0.5, 0) })
			valueLabel.Text = value .. suffix
			if not silent then callback(value) end
		end
		local function fromInput(position)
			local width = math.max(bar.AbsoluteSize.X, 1)
			set(min + (position.X - bar.AbsolutePosition.X) / width * (max - min))
		end
		local dragging = false
		track.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = true
				tween(knob, 0.15, { Size = UDim2.fromOffset(17, 17) }, Enum.EasingStyle.Back)
				fromInput(input.Position)
				input.Changed:Connect(function()
					if input.UserInputState == Enum.UserInputState.End then
						dragging = false
						tween(knob, 0.2, { Size = UDim2.fromOffset(12, 12) })
					end
				end)
			end
		end)
		table.insert(connections, UserInputService.InputChanged:Connect(function(input)
			if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
				fromInput(input.Position)
			end
		end))
		set(start, true)
		return set
	end

	local function actionRow(parent, caption, callback, accent)
		local base = accent and RED or ROW
		local hover = accent and Color3.fromRGB(255, 70, 80) or Color3.fromRGB(46, 46, 55)
		local b = make("TextButton", { Text = "", AutoButtonColor = false, BackgroundColor3 = base, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 32), ClipsDescendants = true }, parent)
		place(parent, b)
		corner(b, 8)
		local pressScale = make("UIScale", { Scale = 1 }, b)
		medium(text(b, caption, 12, WHITE, UDim2.fromOffset(12, 0), UDim2.new(1, -36, 1, 0)))
		local chevron = text(b, "›", 16, WHITE, UDim2.new(1, -26, 0, 0), UDim2.fromOffset(16, 32), Enum.TextXAlignment.Center)
		b.MouseEnter:Connect(function()
			tween(b, 0.15, { BackgroundColor3 = hover })
			tween(chevron, 0.15, { Position = UDim2.new(1, -22, 0, 0) })
		end)
		b.MouseLeave:Connect(function()
			tween(b, 0.2, { BackgroundColor3 = base })
			tween(chevron, 0.2, { Position = UDim2.new(1, -26, 0, 0) })
		end)
		b.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				tween(pressScale, 0.08, { Scale = 0.97 })
				local width = math.max(b.AbsoluteSize.X, 40)
				local ripple = make("Frame", {
					AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(input.Position.X - b.AbsolutePosition.X, input.Position.Y - b.AbsolutePosition.Y),
					Size = UDim2.fromOffset(0, 0), BackgroundColor3 = WHITE, BackgroundTransparency = 0.72, BorderSizePixel = 0, ZIndex = 3,
				}, b)
				make("UICorner", { CornerRadius = UDim.new(1, 0) }, ripple)
				tween(ripple, 0.5, { Size = UDim2.fromOffset(width * 2.2, width * 2.2), BackgroundTransparency = 1 })
				task.delay(0.55, function() ripple:Destroy() end)
			end
		end)
		b.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				tween(pressScale, 0.18, { Scale = 1 }, Enum.EasingStyle.Back)
			end
		end)
		b.Activated:Connect(callback)
		return b
	end

	--------------- Início ---------------
	local homePage, homeLeft, homeRight = newPage("Início")
	local welcome = card(homeLeft, "Bem-vindo")
	place(welcome, text(welcome, "Feliz Natal, " .. tostring(LP.DisplayName or LP.Name or "jogador") .. "! ❄", 15, WHITE, UDim2.new(), UDim2.new(1, 0, 0, 20)))
	local countdown = medium(text(welcome, "", 11, XMAS_GREEN, UDim2.new(), UDim2.new(1, 0, 0, 14)))
	place(welcome, countdown)
	pcall(function()
		local now = os.time()
		local year = tonumber(os.date("%Y", now))
		local target = os.time({ year = year, month = 12, day = 25, hour = 0 })
		local today = os.time({ year = year, month = tonumber(os.date("%m", now)), day = tonumber(os.date("%d", now)), hour = 0 })
		local days = math.floor((target - today) / 86400 + 0.5)
		if days == 0 then
			countdown.Text = "Hoje é Natal! Boas festas!"
		elseif days > 0 then
			countdown.Text = (days == 1 and "Falta 1 dia" or ("Faltam " .. days .. " dias")) .. " para o Natal"
		else
			local nextTarget = os.time({ year = year + 1, month = 12, day = 25, hour = 0 })
			countdown.Text = "Faltam " .. math.floor((nextTarget - today) / 86400 + 0.5) .. " dias para o próximo Natal"
		end
	end)
	place(welcome, medium(text(welcome, "Escolha um parkour, grave a sua rota ou abra as ferramentas.", 10, GRAY, UDim2.new(), UDim2.new(1, 0, 0, 28))))
	local summary = card(homeLeft, "Resumo")
	local function summaryLine()
		local label = medium(text(summary, "", 11, GRAY, UDim2.new(), UDim2.new(1, 0, 0, 14)))
		place(summary, label)
		return label
	end
	local summaryLines = { summaryLine(), summaryLine(), summaryLine(), summaryLine(), summaryLine() }
	local state = { holo = false, auto = false, loop = false }
	local function refreshSummary()
		for i, group in ipairs(PARKOURS) do
			summaryLines[i].Text = group.name .. "   •   " .. group.selected.name
		end
		summaryLines[3].Text = "Hologramas   •   " .. (state.holo and "ON" or "OFF")
		summaryLines[4].Text = "Auto iniciar   •   " .. (state.auto and "ON" or "OFF")
		summaryLines[5].Text = "Repetir em loop   •   " .. (state.loop and "ON" or "OFF")
	end
	local shortcuts = card(homeRight, "Atalhos")

	--------------- Parkours: menus de seleção ---------------
	local parkoursPage, parkoursLeft, parkoursRight = newPage("Parkours")
	local columns = { parkoursLeft, parkoursRight }
	local function parkourSlot(column, group)
		local slot, slotTitle = card(column, group.name)
		local picture = newImage(slot, UDim2.new(), UDim2.new(1, 0, 0, 74))
		place(slot, picture)
		putImage(picture, group.image, function() slotTitle.Visible = false end)
		place(slot, medium(text(slot, "Escolha a rota deste parkour", 10, GRAY, UDim2.new(), UDim2.new(1, 0, 0, 14))))

		local dropdown = make("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, slot)
		place(slot, dropdown)
		make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, dropdown)
		local head = make("TextButton", { Text = "", AutoButtonColor = false, BackgroundColor3 = ROW, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 34), LayoutOrder = 1 }, dropdown)
		corner(head, 8)
		make("UIStroke", { Color = LINE, Transparency = 0.2 }, head)
		local headDot = make("Frame", { Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(10, 10), BackgroundColor3 = group.selected.color, BorderSizePixel = 0 }, head)
		corner(headDot, 5)
		local headText = text(head, group.selected.name, 12, WHITE, UDim2.fromOffset(30, 0), UDim2.new(1, -56, 1, 0))
		local arrow = text(head, "▾", 14, GRAY, UDim2.new(1, -28, 0, 0), UDim2.fromOffset(20, 34), Enum.TextXAlignment.Center)
		local optionsHeight = #group.routes * 30 + 6
		local options = make("Frame", { Size = UDim2.new(1, 0, 0, 0), BackgroundColor3 = ROW, BorderSizePixel = 0, Visible = false, LayoutOrder = 2, ClipsDescendants = true }, dropdown)
		corner(options, 8)
		make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, options)
		make("UIPadding", { PaddingTop = UDim.new(0, 3), PaddingBottom = UDim.new(0, 3) }, options)
		local descLabel = medium(text(slot, "", 10, GRAY, UDim2.new(), UDim2.new(1, 0, 0, 14)))
		place(slot, descLabel)

		local isOpened = false
		local function choose(route)
			parkours.select(group, route)
			headText.Text = route.name
			tween(headDot, 0.25, { BackgroundColor3 = route.color })
			descLabel.Text = route.desc or ""
			isOpened = false
			tween(options, 0.2, { Size = UDim2.new(1, 0, 0, 0) })
			tween(arrow, 0.2, { Rotation = 0 })
			task.delay(0.21, function() if not isOpened then options.Visible = false end end)
			refreshSummary()
			notify(group.name, "Rota: " .. route.name)
		end
		for i, route in ipairs(group.routes) do
			local option = make("TextButton", { Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 30), LayoutOrder = i }, options)
			corner(make("Frame", { Position = UDim2.fromOffset(12, 10), Size = UDim2.fromOffset(10, 10), BackgroundColor3 = route.color, BorderSizePixel = 0 }, option), 5)
			medium(text(option, route.name, 12, WHITE, UDim2.fromOffset(30, 0), UDim2.new(1, -40, 1, 0)))
			option.Activated:Connect(function() choose(route) end)
		end
		head.Activated:Connect(function()
			isOpened = not isOpened
			if isOpened then
				options.Visible = true
				tween(options, 0.28, { Size = UDim2.new(1, 0, 0, optionsHeight) }, Enum.EasingStyle.Quint)
			else
				tween(options, 0.2, { Size = UDim2.new(1, 0, 0, 0) })
				task.delay(0.21, function() if not isOpened then options.Visible = false end end)
			end
			tween(arrow, 0.25, { Rotation = isOpened and 180 or 0 })
		end)
		descLabel.Text = group.selected.desc or ""

		actionRow(slot, "Iniciar " .. group.name, function()
			setOpen(false)
			parkours.play(group.selected)
			notify("Parkour", group.selected.name .. " iniciado")
		end, true)
		actionRow(slot, "Parar parkour", function() parkours.stop() end)
	end
	for i, group in ipairs(PARKOURS) do parkourSlot(columns[i], group) end
	-- imagem da aba Parkours no topo
	local banner = newImage(panel, UDim2.new(0.5, -110, 0, 48), UDim2.fromOffset(220, 34))
	banner.Visible = false

	for i, group in ipairs(PARKOURS) do
		actionRow(shortcuts, "Iniciar " .. group.name, function()
			setOpen(false)
			parkours.play(group.selected)
			notify("Parkour", group.selected.name .. " iniciado")
		end, i == 1)
	end
	actionRow(shortcuts, "Abrir gravador", function() setOpen(false) movement.open() end)
	actionRow(shortcuts, "Parar parkour", function() parkours.stop() end)

	--------------- Config Parkours ---------------
	local configLeft, configRight = parkoursLeft, parkoursRight
	local holoCard = card(configLeft, "Config Parkours")
	checkbox(holoCard, "Hologramas e linhas", function(value) state.holo = value parkours.setHolograms(value) refreshSummary() end)
	checkbox(holoCard, "Auto iniciar ao tocar", function(value) state.auto = value parkours.setAuto(value) refreshSummary() end)
	slider(holoCard, "Distância para iniciar", 2, 10, 4, " m", function(value) parkours.setRadius(value) end)
	local playCard = card(configLeft, "Reprodução")
	checkbox(playCard, "Repetir parkour em loop", function(value) state.loop = value parkours.setLoop(value) refreshSummary() end)
	local routesCard = card(configRight, "Rotas")
	actionRow(routesCard, "Recarregar rotas", function() parkours.reload() notify("Rotas", "Recarregando...") end)
	actionRow(routesCard, "Parar parkour", function() parkours.stop() end)

	--------------- TOOLS ---------------
	local toolsPage, toolsLeft, toolsRight = newPage("Tools")
	local recordCard = card(toolsLeft, "Gravação")
	actionRow(recordCard, "Abrir gravador", function() setOpen(false) movement.open() end, true)
	local jjCard = card(toolsLeft, "Minigame")
	actionRow(jjCard, "Abrir Auto JJs", function()
		setOpen(false)
		if env.HardStudioJJToggle then env.HardStudioJJToggle() end
	end)
	local turnCard = card(toolsRight, "Comandos")
	actionRow(turnCard, "Abrir painel de giros", function()
		setOpen(false)
		if env.HardStudioToolsToggle then env.HardStudioToolsToggle() end
	end)
	local nameCard = card(toolsRight, "Trocar nome")
	local nameBox = make("TextBox", {
		BackgroundColor3 = ROW, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 32), Font = Enum.Font.GothamMedium, TextSize = 12,
		TextColor3 = WHITE, PlaceholderText = "Novo nome", PlaceholderColor3 = GRAY, Text = "", ClearTextOnFocus = false,
		TextXAlignment = Enum.TextXAlignment.Left, ClipsDescendants = true,
	}, nameCard)
	place(nameCard, nameBox)
	corner(nameBox, 8)
	make("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }, nameBox)
	actionRow(nameCard, "Aplicar nome", function() notify("Nome", namer.apply(nameBox.Text) and "Aplicado" or "Digite um nome") end, true)
	actionRow(nameCard, "Restaurar nome", function() namer.restore() notify("Nome", "Restaurado") end)
	place(nameCard, medium(text(nameCard, "Muda só na sua tela. Os outros jogadores continuam vendo o nome real.", 10, GRAY, UDim2.new(), UDim2.new(1, 0, 0, 28))))

	--------------- ESP ---------------
	local espPage, espLeft, espRight = newPage("ESP")
	local overlay = card(espLeft, "ESP")
	checkbox(overlay, "Esp Name", function(value) esp.set("name", value) end)
	checkbox(overlay, "Esp Life", function(value) esp.set("life", value) end)
	checkbox(overlay, "Esp Box", function(value) esp.set("box", value) end)
	checkbox(overlay, "Esp Distance", function(value) esp.set("distance", value) end)
	checkbox(overlay, "Esp Line", function(value) esp.set("line", value) end)
	checkbox(overlay, "Esp Skeleton", function(value) esp.set("skeleton", value) end)
	local espOptions = card(espRight, "Opções")
	slider(espOptions, "Distância máxima", 100, 2000, 1000, " m", function(value) esp.setDistance(value) end)
	place(espOptions, medium(text(espOptions, "Mostra nome, vida, caixa, distância, linha e skeleton dos outros jogadores.", 10, GRAY, UDim2.new(), UDim2.new(1, 0, 0, 28))))

	--------------- Combat ---------------
	local combatBuilt, combatFailure = pcall(function()
		local combatPage, combatLeft, combatRight = newPage("Combat")
		local aimCard = card(combatLeft, "Aim")
		local setHead, setTorso
		setHead = checkbox(aimCard, "AimHead", function(value)
			if value then setTorso(false) combat.set("torso", false) end
			combat.set("head", value)
		end)
		setTorso = checkbox(aimCard, "AimTorso", function(value)
			if value then setHead(false) combat.set("head", false) end
			combat.set("torso", value)
		end)
		checkbox(aimCard, "Checar parede", function(value) combat.set("wall", value) end)
		slider(aimCard, "Suavidade", 1, 95, 40, "", function(value) combat.setNumber("smooth", value) end)
		local fovCard = card(combatLeft, "Aim FOV")
		checkbox(fovCard, "Aim FOV", function(value) combat.set("fov", value) end)
		slider(fovCard, "Tamanho do FOV", 30, 400, 120, " px", function(value) combat.setNumber("radius", value) end)
		slider(fovCard, "Altura da mira", 30, 60, 42, " %", function(value) combat.setNumber("height", value) end)
		local hitCard = card(combatRight, "Hitbox")
		checkbox(hitCard, "Hitbox Expander", function(value) combat.set("hitbox", value) end)
		slider(hitCard, "Tamanho da hitbox", 3, 25, 8, "", function(value) combat.setNumber("hitboxSize", value) end)
		place(hitCard, medium(text(hitCard, "Aumenta o corpo dos outros jogadores só para você.", 10, GRAY, UDim2.new(), UDim2.new(1, 0, 0, 28))))
		local aimInfo = card(combatRight, "Mira")
		place(aimInfo, medium(text(aimInfo, "A mira fica no centro, a 42% da altura da tela. Ajuste em Altura da mira se mudar.", 10, GRAY, UDim2.new(), UDim2.new(1, 0, 0, 40))))
	end)
	if not combatBuilt then warn("HS STUDIOS: aba Combat falhou: " .. tostring(combatFailure)) end

	--------------- Info ---------------
	local infoPage, infoLeft, infoRight = newPage("Info")
	local discordCard = card(infoLeft, "Discord")
	local discordLink = "https://discord.gg/m9RwQDAds"
	place(discordCard, medium(text(discordCard, discordLink, 11, WHITE, UDim2.new(), UDim2.new(1, 0, 0, 16))))
	local discordNote = medium(text(discordCard, "", 10, GRAY, UDim2.new(), UDim2.new(1, 0, 0, 14)))
	actionRow(discordCard, "Copiar link do Discord", function()
		local copy = setclipboard or toclipboard
		discordNote.Text = (copy and pcall(copy, discordLink)) and "Link copiado" or "Seu executor não permite copiar"
		notify("Discord", discordNote.Text)
	end, true)
	place(discordCard, discordNote)
	local themeCard = card(infoRight, "Tema")
	local setThemeSwitch = checkbox(themeCard, "Tema natalino", function(value) setXmas(value) end)
	local setSnowSwitch = checkbox(themeCard, "Neve caindo", function(value) setSnow(value) end)
	setThemeSwitch(true)
	setSnowSwitch(true)
	local aboutCard = card(infoRight, "Sobre")
	for _, line in ipairs({ "HS STUDIOS • Movement", "Rotas gravadas para parkour", "Use por sua conta e risco", "Só funciona no mapa da gravação" }) do
		place(aboutCard, medium(text(aboutCard, line, 10, GRAY, UDim2.new(), UDim2.new(1, 0, 0, 14))))
	end

	--------------- menu lateral ---------------
	local railEntries = {
		{ "Início", "⌂", "Início", "icon_home.png" }, { "Parkours", "▶", "Parkours", "icon_parkour.png" },
		{ "ESP", "◉", "ESP", "icon_esp.png" }, { "Combat", "✦", "Combat", "icon_combat.png" }, { "Tools", "■", "TOOLS", "icon_tools.png" }, { "Info", "i", "Info", "icon_info.png" },
	}
	local pageKeys = { ["Início"] = "Início", Parkours = "Parkours", ESP = "ESP", Combat = "Combat", Tools = "Tools", Info = "Info" }
	-- seletor que desliza até a aba escolhida (estilo Fluent)
	local selector = make("Frame", { Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(48, 46), BackgroundColor3 = ROW, BorderSizePixel = 0 }, rail)
	corner(selector, 10)
	local selectorBar = make("Frame", { Position = UDim2.fromOffset(0, 18), Size = UDim2.fromOffset(3, 22), BackgroundColor3 = RED, BorderSizePixel = 0 }, rail)
	corner(selectorBar, 2)
	for i, entry in ipairs(railEntries) do
		local y = 6 + (i - 1) * 48
		local b = make("TextButton", { Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(6, y), Size = UDim2.fromOffset(48, 46), BackgroundTransparency = 1, BorderSizePixel = 0 }, rail)
		corner(b, 10)
		local glyph = text(b, entry[2], 16, GRAY, UDim2.fromOffset(0, 6), UDim2.new(1, 0, 0, 20), Enum.TextXAlignment.Center)
		local image = newImage(b, UDim2.new(0.5, -11, 0, 5), UDim2.fromOffset(22, 22))
		image.ImageTransparency = 0.35
		putImage(image, entry[4], function() glyph.Visible = false end)
		local label = medium(text(b, entry[1], 9, GRAY, UDim2.fromOffset(0, 29), UDim2.new(1, 0, 0, 12), Enum.TextXAlignment.Center))
		local activeNow = false
		railItems[entry[1]] = { set = function(active)
			activeNow = active
			if active then
				tween(selector, 0.3, { Position = UDim2.fromOffset(6, y) }, Enum.EasingStyle.Quint)
				tween(selectorBar, 0.3, { Position = UDim2.fromOffset(0, y + 12) }, Enum.EasingStyle.Back)
			end
			tween(image, 0.2, { ImageTransparency = active and 0 or 0.35 })
			tween(glyph, 0.2, { TextColor3 = active and WHITE or GRAY })
			tween(label, 0.2, { TextColor3 = active and WHITE or GRAY })
		end }
		b.MouseEnter:Connect(function()
			if activeNow then return end
			tween(image, 0.15, { ImageTransparency = 0.1 })
			tween(label, 0.15, { TextColor3 = WHITE })
			tween(glyph, 0.15, { TextColor3 = WHITE })
		end)
		b.MouseLeave:Connect(function()
			if activeNow then return end
			tween(image, 0.2, { ImageTransparency = 0.35 })
			tween(label, 0.2, { TextColor3 = GRAY })
			tween(glyph, 0.2, { TextColor3 = GRAY })
		end)
		b.Activated:Connect(function() showPage(pageKeys[entry[1]], entry[3]) end)
	end
	local exitButton = prettyButton(rail, "Sair", UDim2.fromOffset(8, 296), UDim2.fromOffset(44, 24), 8, 10)

	--------------- bolha e encerramento ---------------
	local bubble, bubbleText, paintBubble = prettyButton(gui, "HS", UDim2.new(0, 20, 0.5, -94), UDim2.fromOffset(56, 56), 28, 15)
	paintBubble(RED, DARK_RED)
	local bubbleMoved = draggable(bubble, bubble)
	local bubbleScale = make("UIScale", { Scale = 1 }, bubble)
	if icon then
		bubbleText.Visible = false
		paintBubble(SLATE_DARK, PANEL)
		corner(make("ImageLabel", { Image = icon, Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, -8), BackgroundTransparency = 1 }, bubble), 24)
		make("UIStroke", { Color = RED, Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, bubble)
	end
	bubble.Activated:Connect(function()
		if bubbleMoved() then return end
		tween(bubbleScale, 0.12, { Scale = 0.85 })
		task.delay(0.12, function() tween(bubbleScale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back) end)
		setOpen(not isOpen)
	end)
	hideButton.Activated:Connect(function() setOpen(false) end)

	local cleanedUp = false
	local function cleanup()
		if cleanedUp then return end
		cleanedUp = true
		movement.close()
		parkours.close()
		esp.close()
		combat.close()
		namer.close()
		for _, c in ipairs(connections) do c:Disconnect() end
		gui:Destroy()
	end
	env.HardStudioClose = cleanup
	exitButton.Activated:Connect(cleanup)

	-- imagem da aba Parkours: aparece no lugar do título quando a página Parkours está aberta
	putImage(banner, "PARKOURS.png", function()
		banner.ImageTransparency = 0
	end)
	local baseShow = showPage
	showPage = function(key, title)
		baseShow(key, title)
		local hasBanner = key == "Parkours" and banner.Image ~= ""
		banner.Visible = hasBanner
		tab.Visible = not hasBanner
	end

	refreshSummary()
	showPage("Início", "Início")

	--------------- animação de carregamento ---------------
	local loader = make("Frame", { Position = UDim2.new(0.5, -140, 0.5, -64), Size = UDim2.fromOffset(280, 128), BackgroundColor3 = PANEL, BorderSizePixel = 0 }, gui)
	corner(loader, 18)
	make("UIStroke", { Color = RED, Thickness = 1.5, Transparency = 0.15 }, loader)
	if icon then
		corner(make("ImageLabel", { Image = icon, Position = UDim2.new(0.5, -22, 0, 12), Size = UDim2.fromOffset(44, 44), BackgroundTransparency = 1 }, loader), 11)
	end
	text(loader, "HS STUDIOS  ❄", 14, WHITE, UDim2.fromOffset(0, icon and 60 or 18), UDim2.new(1, 0, 0, 18), Enum.TextXAlignment.Center)
	local loaderStatus = medium(text(loader, "Carregando...", 10, GRAY, UDim2.fromOffset(0, icon and 80 or 40), UDim2.new(1, 0, 0, 14), Enum.TextXAlignment.Center))
	local loaderTrack = make("Frame", { Position = UDim2.new(0.5, -110, 1, -22), Size = UDim2.fromOffset(220, 6), BackgroundColor3 = ROW, BorderSizePixel = 0 }, loader)
	corner(loaderTrack, 3)
	local loaderFill = make("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = RED, BorderSizePixel = 0 }, loaderTrack)
	corner(loaderFill, 3)
	make("UIGradient", { Color = ColorSequence.new(RED, XMAS_GREEN) }, loaderFill)

	task.spawn(function()
		local elapsed = 0
		while not cleanedUp do
			elapsed = elapsed + (task.wait(0.03) or 0.03)
			local progress = math.min(elapsed / 1.4, 1)
			if pending > 0 and elapsed < 7 then progress = math.min(progress, 0.92) end
			loaderFill.Size = UDim2.new(progress, 0, 1, 0)
			loaderStatus.Text = progress < 0.45 and "Carregando imagens..." or (progress < 0.9 and "Preparando rotas..." or "Quase pronto...")
			if progress >= 1 then break end
		end
		if cleanedUp then return end
		-- o carregador encolhe e some, o hub abre com animação
		local scale = make("UIScale", { Scale = 1 }, loader)
		tween(scale, 0.22, { Scale = 0.8 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		task.wait(0.24)
		loader:Destroy()
		if not cleanedUp then
			setOpen(true)
			notify("Feliz Natal!", "Hub carregado")
		end
	end)
end

task.delay(20, function()
	if not finished then showError("Travou na etapa: " .. currentStep) end
end)

local success, failure = xpcall(buildInterface, function(err)
	return "Etapa: " .. currentStep .. "\n" .. tostring(err) .. "\n" .. debug.traceback()
end)
finished = true
if not success then showError(failure) end

]=======]

if not loadstring then
	showFailure("Seu executor não tem loadstring.")
	return
end
local compiled, compileError = loadstring(SOURCE, "=HardStudio")
if not compiled then
	showFailure("Erro de compilação:\n" .. tostring(compileError))
	return
end
local ok, runtimeError = xpcall(compiled, function(err)
	return tostring(err) .. "\n" .. debug.traceback()
end)
if not ok then showFailure("Erro ao executar:\n" .. tostring(runtimeError)) end
