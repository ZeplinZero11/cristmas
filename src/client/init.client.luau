--[[
	Точка входа клиента этапа 4.
	Строит экраны: загрузка, выбор региона, статус перехода, HUD, уведомления.
	Все данные приходят от сервера; клиент ничего не решает сам.
]]

-- Модуль лежит рядом с этим LocalScript: StarterPlayerScripts.WorldClient.WorldClientModule
local WorldClient = require(script.WorldClientModule)
local GarlandAnimator = require(script.GarlandAnimator)

WorldClient.Start()
GarlandAnimator.Start()

