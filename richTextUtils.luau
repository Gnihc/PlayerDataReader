--!strict
local numberFormat = require(game.ReplicatedStorage.Modules.ScriptingUtilities.FormatNumber.Simple)
local mutation = require(game.ReplicatedStorage.GameRegistries.Mutation)
local TierRegistries = require(game.ReplicatedStorage.GameRegistries.Tier)
local Signal = require(game.ReplicatedStorage.Modules.ScriptingUtilities.Signal)

local public = {} 
local private = {}
private.__index = private

export type RichText = typeof(setmetatable({} :: {
	content : string | number;	
},private))

function public.new(content : string | number) : RichText
	return setmetatable({content = content},private)
end

function private.color(self : RichText,Color : Color3)
	self.content = `<font color="#{Color:ToHex()}">{self.content}</font>`
	return self
end

function private.transparency(self : RichText,Transparency : number)
	self.content = `<font transparency="{Transparency}">{self.content}</font>`
	return self
end

--TODO: make this fully functional
local typeWriterSplitter = "#!splitMiHere!#"
function getFormattedStepString(richString : string,contentString : string) : ()->(string?,string)
	local awaitingFormat,amount = richString:gsub(">(.-)<",">%%s<")
	local stepStringsRaw = richString:gsub("%<[^>]*%>",typeWriterSplitter):split(typeWriterSplitter)
	local stepStrings = table.move(stepStringsRaw,2,#stepStringsRaw-1,1,{})
	
	local currentSteps = table.create(#stepStrings,"")
	
	local currentStep = 1
	local currentArray = 1
	
	return function()
	
		local currentLen = stepStrings[currentArray]:len()
		
		if currentStep > currentLen then
			currentArray += 1
			currentStep = 1
			if not stepStrings[currentArray] then
				return nil
			end
			currentLen = stepStrings[currentArray]:len()
		end
		local currentLetter = stepStrings[currentArray]:sub(currentStep,currentStep)
		
		local currentStepString = stepStrings[currentArray]:sub(1,currentStep)
		currentSteps[currentArray] = currentStepString
		currentStep += 1
	
		return awaitingFormat:format(table.unpack(currentSteps)),currentLetter
	end
end

function private.typeWriter(self : RichText,Props : {
		TypeSFX : Sound?;
		InitialDelay : number?;
	}) : Signal.Signal<string,boolean?>
	
	local finalString = `{self:result()}`
	local contentString = finalString:match("<.*>(.*)<.*>") or ""
	
	local stepper = getFormattedStepString(finalString,contentString)
	
	local onStepSignal = Signal.new()
	task.delay(Props.InitialDelay or 0,function()
		local stringStep,currentLetter = stepper()
		while true do
			local nextString,nextLetter = stepper()
			onStepSignal:Fire(stringStep,not nextString)
			if Props.TypeSFX then
				local clone = Props.TypeSFX:Clone()
				clone.Parent = Props.TypeSFX.Parent
				clone:Play()
				game.Debris:AddItem(clone,clone.TimeLength)
			end

			local DelayDuration = 5/60
			if currentLetter == "!" then
				DelayDuration = 7/60
			elseif currentLetter == "." 
				or currentLetter == "?" then
				DelayDuration = 20/60
			end
			task.wait(DelayDuration)

			if not nextString then
				break
			end
			
			stringStep , currentLetter = nextString,nextLetter
		end

	end)
	
	return onStepSignal
end

function private.bold(self : RichText)
	self.content = `<b>{self.content}</b>`
	return self
end

function private.strikethru(self : RichText)
	self.content = `<s>{self.content}</s>`
	return self
end

function private.italic(self : RichText)
	self.content = `<i>{self.content}</i>`
	return self
end

function private.stroke(self : RichText,Color : Color3?)
	local Color = Color or Color3.new(0,0,0)
	self.content = `<stroke color="#{Color:ToHex()}">{self.content}</stroke>`
	return self
end

function private.result(self : RichText) : string
	return tostring(self.content)
end

export type PRESET_IDs = "COLORSEQUENCE@COLOR, VALUEMULT" | "TIERCOLOR@TIERID" | "COLORSEQUENCE@COLOR" | "MUTATIONFORMAT" | "ERROR" | "MONIESFORMAT@ISCOMPACT" | "MONIESCOLOR" | "INFO" | "COLORNSTROKE@COLOR, VALUEMULT" | "COLORNSTROKE@COLOR"

local presets : {[string] : (RichText,...any)->RichText} = {}

local preset : (any,PRESET_IDs,...any)->RichText = function(self,presetID : PRESET_IDs,...)
	assert(presets[presetID],"No RichText preset with ID "..presetID)
	return presets[presetID](self,...)
end 

private.preset = preset

presets = {
	["WARN"] = function(self)
		return self:
			color(Color3.fromRGB(255, 169, 98))
			:stroke(Color3.new(0.294118, 0.262745, 0.0235294))
	end,
	["ERROR"] = function(self)
		return self:
			color(Color3.fromRGB(255, 0, 0))
			:stroke(Color3.new(0.294118, 0.101961, 0.101961))
	end,
	["MONIESCOLOR"] = function(self)
		return self:color(Color3.fromRGB(85, 255, 0))
			:stroke(Color3.fromRGB(25, 75, 0))
	end,
	["INFO"] = function(self)
		return self:color(Color3.new(0.243137, 0.611765, 1))
			:stroke(Color3.new(0.101961, 0.356863, 0.588235))
	end,
	["COLORNSTROKE@COLOR, VALUEMULT"] = function(self,inputColor : Color3,valueMultiplier : number)
		assert(inputColor,"no input color")
		assert(valueMultiplier,"no value multiplier")
		local H,S,V = inputColor:ToHSV()
		return self:color(Color3.fromHSV(H,S,
			math.clamp(V*valueMultiplier,0,1)
			))
			:stroke(Color3.fromHSV(H,S,
				math.clamp(V*valueMultiplier/2,0,1)
				))
	end,
	["COLORNSTROKE@COLOR"] = function(self,inputColor : Color3)
		assert(inputColor,"no input color")
		local H,S,V = inputColor:ToHSV()
		return self:color(inputColor):preset("STROKE@COLOR",inputColor)
	end,
	["STROKE@COLOR"] = function(self,inputColor : Color3)
		assert(inputColor,"no input color")
		local H,S,V = inputColor:ToHSV()
		return self:stroke(Color3.fromHSV(H,S,V/2))
	end,
	["MONIESFORMAT@ISCOMPACT"] = function(self,isCompact : boolean)
		local number = typeof(self.content) == "number" and self.content or tonumber(self.content)
		assert(number,`richText object's content is not a number`)
		local formatted = require(game.ReplicatedStorage.Modules.MoneyFormat).Cash(number) -- always short ($1.5B), isCompact is ignored
		
		self.content = formatted
		
		return self:preset("MONIESCOLOR")
	end,
	["MUTATIONFORMAT"] = function(self)
		return self:preset("COLORSEQUENCE@COLOR",
			mutation.GetColorSequenceFromID(`{self.content}`)
		)
	end,
	["TIERCOLOR@TIERID"] = function(self,tierID : number)
		return self:preset("COLORSEQUENCE@COLOR, VALUEMULT",
			TierRegistries.GetColorSequenceByID(tierID)
		,2)
	end,
	["COLORSEQUENCE@COLOR"] = function(self,inputColor : ColorSequence)
		local str = tostring(self.content)
		local length = str:len()
		local coloredString = ""
		for i=1,length do
			local alpha = i == 1 and 0 or i == length and 1 or (i-.5/length-.5)
			local color = inputColor.Keypoints[math.clamp(math.floor(alpha*#inputColor.Keypoints),1,#inputColor.Keypoints)].Value
			coloredString ..= public.new(str:sub(i,i)):preset("COLORNSTROKE@COLOR",color):result()
		end
		self.content = coloredString
		return self
	end,	
	["COLORSEQUENCE@COLOR, VALUEMULT"] = function(self,inputColor : ColorSequence,VALUEMULT : number)
		local str = tostring(self.content)
		local length = str:len()
		local coloredString = ""
		for i=1,length do
			local alpha = i == 1 and 0 or i == length and 1 or (i-.5/length-.5)
			local color = inputColor.Keypoints[math.clamp(math.floor(alpha*#inputColor.Keypoints),1,#inputColor.Keypoints)].Value
			coloredString ..= public.new(str:sub(i,i)):preset("COLORNSTROKE@COLOR, VALUEMULT",color,VALUEMULT):result()
		end
		self.content = coloredString
		return self
	end,	
}

return public