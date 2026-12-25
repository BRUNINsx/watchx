-- Jogo teste: moedas espalhadas pelo mapa. Encostar numa moeda soma 1 no placar
-- e a moeda reaparece em outro lugar depois de alguns segundos.
local Players = game:GetService("Players")

local COIN_COUNT = 15
local RESPAWN_SECONDS = 5
local AREA = 80 -- moedas aparecem entre -AREA e AREA em X e Z

Players.PlayerAdded:Connect(function(player)
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	local coins = Instance.new("IntValue")
	coins.Name = "Moedas"
	coins.Parent = leaderstats
	leaderstats.Parent = player
end)

local coinsFolder = Instance.new("Folder")
coinsFolder.Name = "Moedas"
coinsFolder.Parent = workspace

local function randomPosition()
	return Vector3.new(math.random(-AREA, AREA), 3, math.random(-AREA, AREA))
end

local function makeCoin()
	local coin = Instance.new("Part")
	coin.Name = "Moeda"
	coin.Shape = Enum.PartType.Cylinder
	coin.Size = Vector3.new(0.4, 3, 3)
	coin.Color = Color3.fromRGB(255, 200, 0)
	coin.Material = Enum.Material.Neon
	coin.Anchored = true
	coin.CanCollide = false
	coin.Position = randomPosition()
	coin.Parent = coinsFolder

	local taken = false
	coin.Touched:Connect(function(hit)
		if taken then
			return
		end
		local player = Players:GetPlayerFromCharacter(hit.Parent)
		local stats = player and player:FindFirstChild("leaderstats")
		if not stats then
			return
		end
		taken = true
		stats.Moedas.Value += 1
		coin.Transparency = 1
		task.wait(RESPAWN_SECONDS)
		coin.Position = randomPosition()
		coin.Transparency = 0
		taken = false
	end)
end

for _ = 1, COIN_COUNT do
	makeCoin()
end
