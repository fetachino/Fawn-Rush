-- Headless suite runner for `run-in-roblox` (Studio edit mode).
-- Build the place first, then:
--   run-in-roblox --place FawnRush.rbxl --script tools/runtests.server.lua
local SSS = game:GetService("ServerScriptService")
local tests = SSS:WaitForChild("Server"):WaitForChild("Tests")
for _, name in ipairs({ "Phase2Tests", "Phase3Tests", "Phase4Tests", "Phase5Tests", "Phase6Tests", "Phase8Tests", "Phase9Tests" }) do
	local suite = tests:FindFirstChild(name)
	if not suite then
		print("[runner] MISSING " .. name)
	else
		local ok, err = pcall(function()
			require(suite).run()
		end)
		if not ok then print("[runner] SUITE CRASH " .. name .. ": " .. tostring(err)) end
	end
end
local summary = require(tests.TestKit).summary()
print(("[runner] FINAL passed=%d failed=%d"):format(summary.passed, summary.failed))
for _, failure in ipairs(summary.failures) do print("[runner] FAILURE " .. failure) end