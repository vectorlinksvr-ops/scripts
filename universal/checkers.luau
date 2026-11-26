-- checkers wowwwwwwwwww

local function square(row, col)
    if row >= 1 and row <= 8 and col >= 1 and col <= 8 then
        return (row - 1) * 8 + col
    end
end

local function rowOf(index)
    return math.ceil(index / 8)
end

local function opening()
    local board = table.create(64, 0)
    for i = 1, 64 do
        local row, col = rowOf(i), (i - 1) % 8 + 1
        if (row + col) % 2 == 1 then
            if row <= 3 then board[i] = -1 end
            if row >= 6 then board[i] = 1 end
        end
    end
    return board
end

local function moves(board, side, forced)
    local jumps, slides = {}, {}
    for i = forced or 1, forced or 64 do
        local piece = board[i]
        if piece * side > 0 then
            local row, col = rowOf(i), (i - 1) % 8 + 1
            for _, dy in ipairs({-1, 1}) do
                if dy == -side or math.abs(piece) == 2 then
                    for _, dx in ipairs({-1, 1}) do
                        local near = square(row + dy, col + dx)
                        if near and board[near] * side < 0 then
                            local far = square(row + 2 * dy, col + 2 * dx)
                            if far and board[far] == 0 then
                                table.insert(jumps, {from=i, to=far, take=near})
                            end
                        elseif near and board[near] == 0 and not forced then
                            table.insert(slides, {from=i, to=near})
                        end
                    end
                end
            end
        end
    end
    return #jumps > 0 and jumps or slides
end

local function advance(board, side, move)
    local nextBoard = table.clone(board)
    local piece = board[move.from]
    nextBoard[move.from] = 0
    if move.take then nextBoard[move.take] = 0 end
    local crowned = piece == side and rowOf(move.to) == (side == 1 and 1 or 8)
    nextBoard[move.to] = crowned and 2 * side or piece
    if move.take and not crowned and #moves(nextBoard, side, move.to) > 0 then
        return nextBoard, side, move.to
    end
    return nextBoard, -side, nil
end

local function value(board, side)
    local score = 0
    for i, piece in ipairs(board) do
        if piece ~= 0 then
            local owner = math.sign(piece)
            local progress = owner == 1 and 8 - rowOf(i) or rowOf(i) - 1
            score += owner * (math.abs(piece) == 2 and 180 or 100 + 3 * progress)
        end
    end
    return score * side
end

local levels = {"Easy", "Medium", "Hard", "Impossible"}
local depths = {0, 3, 5, 10}
local budgets = {0, 0.25, 0.65, 1.5}
local level = 2

local function search(board, side, forced, depth, alpha, beta, clock)
    clock.nodes += 1
    if clock.nodes % 96 == 0 then
        if os.clock() - clock.slice >= 0.008 then
            task.wait()
            clock.slice = os.clock()
        end
        if clock.cancelled() or os.clock() >= clock.deadline then return nil end
    end
    local legal = moves(board, side, forced)
    if #legal == 0 then return -10000 - depth end
    if depth == 0 then return value(board, side) end
    local best, choice = -math.huge, nil
    for _, move in ipairs(legal) do
        local b, s, f = advance(board, side, move)
        local score
        if s == side then
            score = search(b, s, f, depth, alpha, beta, clock)
        else
            local opponent = search(b, s, f, depth - 1, -beta, -alpha, clock)
            if opponent then score = -opponent end
        end
        if score == nil then return nil end
        if score > best then best, choice = score, move end
        alpha = math.max(alpha, best)
        if alpha >= beta then break end
    end
    return best, choice
end

local function botMove(board, side, forced, difficulty, cancelled)
    local legal = moves(board, side, forced)
    local best = legal[math.random(#legal)]
    if difficulty == 1 or #legal == 1 then return best end
    local now = os.clock()
    local clock = {nodes=0, deadline=now + budgets[difficulty], slice=now, cancelled=cancelled}
    for depth = 1, depths[difficulty] do
        local _, choice = search(board, side, forced, depth, -math.huge, math.huge, clock)
        if not choice then break end
        best = choice
    end
    return best
end

local playerGui = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
local input = game:GetService("UserInputService")
local function make(class, parent, props)
    local object = Instance.new(class)
    for key, val in pairs(props) do object[key] = val end
    object.Parent = parent
    return object
end
local name = "PocketCheckersWindow"
local old = playerGui:FindFirstChild(name)
if old then old:Destroy() end
local gui = make("ScreenGui", playerGui, {Name=name, ResetOnSpawn=false, DisplayOrder=75})
local root = make("Frame", gui, {Size=UDim2.fromScale(1,1), BackgroundTransparency=1})
local color = Color3.fromHex
local panel = make("Frame", root, {Name="Checkers", Size=UDim2.fromOffset(344,466), BackgroundColor3=color("101010"), BorderSizePixel=0, Active=true})
local function round(obj, radius)
    make("UICorner", obj, {CornerRadius=UDim.new(0,radius)})
end
round(panel,12)
local scale = make("UIScale",panel,{Scale=1})
local function label(parent, class, caption, x,y,w,h, fill)
    local obj = make(class,parent,{Text=caption, Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),
        BackgroundTransparency=fill and 0 or 1, BackgroundColor3=color(fill or "101010"),
        BorderSizePixel=0, Font=Enum.Font.GothamMedium, TextSize=14, TextColor3=color("FFFFFF")})
    if fill then round(obj,7) end
    return obj
end
local title = label(panel,"TextLabel","Checkers",12,0,208,44)
title.TextXAlignment = Enum.TextXAlignment.Left
title.TextSize = 22
title.Active = true
local hide = label(panel,"TextButton","Hide",225,8,52,29,"303030")
local close = label(panel,"TextButton","Close",282,8,50,29,"303030")
local show = label(root,"TextButton","Show checkers",8,8,124,36,"101010")
show.Visible = false
local status = label(panel,"TextLabel","",12,44,320,24)
status.TextXAlignment = Enum.TextXAlignment.Left
local reset = label(panel,"TextButton","New game",238,397,94,25,"303030")
local legend = label(panel,"TextLabel","You · Black     Bot · White",12,397,220,25)
legend.TextXAlignment = Enum.TextXAlignment.Left
local difficultyButtons = {}
local function selectLevel(index)
    level = index
    for i, button in ipairs(difficultyButtons) do
        button.BackgroundColor3 = color(i == level and "FFFFFF" or "303030")
        button.TextColor3 = color(i == level and "101010" or "FFFFFF")
    end
end
for i, caption in ipairs(levels) do
    local button = label(panel, "TextButton", caption, 12 + (i-1)*81, 430, 77, 27, "303030")
    difficultyButtons[i] = button
    button.Activated:Connect(function() selectLevel(i) end)
end
selectLevel(level)
local cells, pieces, rings, dots = {}, {}, {}, {}
for i = 1,64 do
    local row, col = rowOf(i), (i-1)%8+1
    local cell = make("TextButton",panel,{Name="Square"..i,Text="",BorderSizePixel=0,AutoButtonColor=false,
        Position=UDim2.fromOffset(12+(col-1)*40,72+(row-1)*40),Size=UDim2.fromOffset(40,40)})
    local disc = make("TextLabel",cell,{Text="",Size=UDim2.fromOffset(30,30),Position=UDim2.fromOffset(5,5),
        Font=Enum.Font.GothamBold, TextSize=16, BorderSizePixel=0})
    local dot = make("Frame", cell, {Name="LegalMove", Size=UDim2.fromOffset(10,10),
        Position=UDim2.fromOffset(15,15), BackgroundColor3=color("FFFFFF"),
        BorderSizePixel=0, Visible=false, Active=false})
    round(dot,5)
    dots[i]=dot
    round(disc,20)
    cells[i],pieces[i]=cell,disc
    rings[i]=make("UIStroke",disc,{ApplyStrokeMode=Enum.ApplyStrokeMode.Border,Thickness=2})
end

local board, side, forced, selected, legal, result
local generation = 0
local seen = {}
local function render()
    local targets = {}
    if selected and side == 1 and not result then
        for _, move in ipairs(legal) do
            if move.from == selected then targets[move.to] = true end
        end
    end
    for i,cell in ipairs(cells) do
        dots[i].Visible = targets[i] == true
        local dark = (rowOf(i)+(i-1)%8+1)%2 == 1
        cell.BackgroundColor3=color(dark and "484848" or "DCDCDC")
        if selected == i then cell.BackgroundColor3=color("888888") end
        local disc,p = pieces[i],board[i]
        disc.Visible=p~=0
        disc.BackgroundColor3=color(p>0 and "101010" or "F5F5F5")
        disc.TextColor3=color(p>0 and "FFFFFF" or "101010")
        disc.Text=math.abs(p)==2 and "K" or ""
        rings[i].Color=color(selected==i and "FFFFFF" or "999999")
        rings[i].Enabled=p~=0
    end
    status.Text=result or (side==-1 and "Bot’s turn" or "Your turn")
end

local function newGame()
    generation+=1
    board,side,forced,selected,result=opening(),1,nil,nil,nil
    seen={}
    seen[table.concat(board,",").."/1"]=1
    legal=moves(board,side)
    render()
end
local function play(move)
    board,side,forced=advance(board,side,move)
    selected=side==1 and forced or nil
    legal=moves(board,side,forced)
    if #legal==0 then result=side==1 and "Bot wins." or "You win!" end
    if not forced and not result then
        local key=table.concat(board,",").."/"..side
        seen[key]=(seen[key] or 0)+1
        if seen[key]>=3 then result="Draw · Position repeated three times." end
    end
    render()
    if side==-1 and not result then
        local ticket=generation
        task.delay(0.4,function()
            if ticket~=generation or not gui.Parent then return end
            local function cancelled() return ticket~=generation or not gui.Parent end
            local reply=botMove(board,side,forced,level,cancelled)
            if not cancelled() then play(reply) end
        end)
    end
end
for i,cell in ipairs(cells) do
    cell.Activated:Connect(function()
        if result or side~=1 then return end
        for _,m in ipairs(legal) do
            if selected==m.from and i==m.to then play(m) return end
        end
        for _,m in ipairs(legal) do
            if m.from==i then selected=i render() return end
        end
    end)
end

local function locate(x,y)
    local size=root.AbsoluteSize
    panel.Position=UDim2.fromOffset(math.clamp(x,0,math.max(0,size.X-344*scale.Scale)),
        math.clamp(y,0,math.max(0,size.Y-466*scale.Scale)))
end
local positioned=false
local function layout()
    local size=root.AbsoluteSize
    if size.X<=0 or size.Y<=0 then return end
    if positioned then locate(panel.Position.X.Offset,panel.Position.Y.Offset)
    else locate((size.X-344*scale.Scale)/2,(size.Y-466*scale.Scale)/2) positioned=true end
end
local drag, origin, start
title.InputBegan:Connect(function(event)
    if event.UserInputType==Enum.UserInputType.MouseButton1 or event.UserInputType==Enum.UserInputType.Touch then
        drag,origin,start=event,event.Position,panel.Position
    end
end)
local motion=input.InputChanged:Connect(function(event)
    if drag and (event==drag or (drag.UserInputType==Enum.UserInputType.MouseButton1 and event.UserInputType==Enum.UserInputType.MouseMovement)) then
        local delta=event.Position-origin
        locate(start.X.Offset+delta.X,start.Y.Offset+delta.Y)
    end
end)
local release=input.InputEnded:Connect(function(event)
    if event==drag or (drag and drag.UserInputType==Enum.UserInputType.MouseButton1 and event.UserInputType==Enum.UserInputType.MouseButton1) then drag=nil end
end)
gui.Destroying:Connect(function()
    generation+=1
    motion:Disconnect()
    release:Disconnect()
end)
hide.Activated:Connect(function() panel.Visible=false show.Visible=true end)
show.Activated:Connect(function() show.Visible=false panel.Visible=true layout() end)
close.Activated:Connect(function() gui:Destroy() end)
reset.Activated:Connect(newGame)
root:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
layout()
newGame()
-- print("Checkers ready: 64 squares, "..#legal.." legal opening moves.")
