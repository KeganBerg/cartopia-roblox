--!nocheck
-- (Kegan may be at the PC: the window must say what it is.)
local label = Instance.new("ScreenGui")
label.Name, label.DisplayOrder, label.IgnoreGuiInset, label.ResetOnSpawn = "TestLabel", 999, true, false
local words = Instance.new("TextLabel")
words.Size, words.Position, words.AnchorPoint = UDim2.fromOffset(460, 30), UDim2.new(0.5, 0, 1, -4), Vector2.new(0.5, 1)
words.BackgroundColor3, words.TextColor3, words.TextSize = Color3.fromRGB(200, 30, 30), Color3.new(1, 1, 1), 18
words.Font, words.Text = Enum.Font.GothamBold, "TEST BUILD (Claude is checking saves)"
words.Parent = label
label.Parent = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui", 30)
