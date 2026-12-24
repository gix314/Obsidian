local cloneref = (cloneref or clonereference or function(instance: any)
    return instance
end)
local clonefunction = (clonefunction or copyfunction or function(func)
    return func
end)

local HttpService: HttpService = cloneref(game:GetService("HttpService"))
local Players: Players = cloneref(game:GetService("Players"))

local isfolder, isfile, listfiles = isfolder, isfile, listfiles
local makefolder, writefile, readfile, delfile = makefolder, writefile, readfile, delfile

if typeof(clonefunction) == "function" then
    if typeof(isfolder) == "function" then
        local isfolder_copy = clonefunction(isfolder)
        local ok, res = pcall(function()
            return isfolder_copy("test" .. tostring(math.random(1000000, 9999999)))
        end)
        if not ok or typeof(res) ~= "boolean" then
            isfolder = function(folder)
                local s, d = pcall(isfolder_copy, folder)
                return if s then d else false
            end
        end
    end

    if typeof(isfile) == "function" then
        local isfile_copy = clonefunction(isfile)
        local ok, res = pcall(function()
            return isfile_copy("test" .. tostring(math.random(1000000, 9999999)))
        end)
        if not ok or typeof(res) ~= "boolean" then
            isfile = function(file)
                local s, d = pcall(isfile_copy, file)
                return if s then d else false
            end
        end
    end

    if typeof(listfiles) == "function" then
        local listfiles_copy = clonefunction(listfiles)
        local ok, res = pcall(function()
            return listfiles_copy("test" .. tostring(math.random(1000000, 9999999)))
        end)
        if not ok or typeof(res) ~= "table" then
            listfiles = function(folder)
                local s, d = pcall(listfiles_copy, folder)
                return if s and typeof(d) == "table" then d else {}
            end
        end
    end
end

local function CanWriteFiles(): boolean
    return typeof(isfolder) == "function"
        and typeof(isfile) == "function"
        and typeof(makefolder) == "function"
        and typeof(writefile) == "function"
end

local function CanReadFiles(): boolean
    return typeof(isfile) == "function" and typeof(readfile) == "function"
end

local function GetClipboardFunc()
    return setclipboard or toclipboard or set_clipboard or (Clipboard and Clipboard.set)
end

local SaveManager = {
    Library = nil,

    Folder = "ObsidianLibSettings",
    SubFolder = "",

    Ignore = {},
    LoadingOrder = {},
    UseLoadingOrder = false,

    AutoloadConfig = nil,
    RefreshListCallback = nil,
}

function SaveManager:SetLibrary(Library)
    SaveManager.Library = Library
end

--// Element Parser \\--
local SpecialValueParser = {
    UDim2 = {
        Encode = function(Value: UDim2)
            return {
                X = { Scale = Value.X.Scale, Offset = Value.X.Offset },
                Y = { Scale = Value.Y.Scale, Offset = Value.Y.Offset }
            }
        end,

        Decode = function(Data: any)
            local DataType = typeof(Data)
            if DataType == "table" and typeof(Data.X) == "table" and typeof(Data.Y) == "table" then
                return UDim2.new(Data.X.Scale or 0, Data.X.Offset or 0, Data.Y.Scale or 0, Data.Y.Offset or 0)
            elseif DataType == "UDim2" then
                return Data
            end

            return nil
        end
    }
}

local ElementParser = {}; do
    local function CreateParser(
        ElementType: string,
        LibaryIndex: string,

        Save: (string, any, ...any) -> any?,
        Load: (any?, any) -> any,
        CustomElementFetcher: boolean?
    )
        ElementParser[ElementType] = {
            Save = function(Index: string, Element: any, ...)
                local Data = Save(Index, Element, ...)
                if not Data then
                    return nil
                end

                Data.type = ElementType
                Data.idx = Index

                return Data
            end,

            Load = function(Index: string?, Data: any)
                if CustomElementFetcher == true then
                    return Load(nil, Data)
                end

                local Elements = SaveManager.Library and SaveManager.Library[LibaryIndex]
                local Element = Elements and Elements[Index]
                return Load(Element, Data)
            end
        }
    end

    CreateParser(
        "Toggle", "Toggles",
        function(_Index: string, Toggle: any)
            return { value = Toggle.Value }
        end,
        function(Element: any?, Data: any)
            if not Element or typeof(Data.value) ~= "boolean" then return end
            if Element.Value == Data.value then
                Element:RunChanged()
                return
            end

            Element:SetValue(Data.value)
        end
    )

    CreateParser(
        "Slider", "Options",
        function(_Index: string, Slider: any)
            return { value = Slider.Value }
        end,
        function(Element: any?, Data: any)
            if not Element then return end
            local Num = tonumber(Data.value)
            if not Num then return end

            if Element.Value == Num then
                Element:RunChanged()
                return
            end

            Element:SetValue(Num)
        end
    )

    CreateParser(
        "Dropdown", "Options",
        function(_Index: string, Dropdown: any)
            if Dropdown.SpecialType == "Player" or Dropdown.SpecialType == "Team" then
                return nil
            end

            return { value = Dropdown.Value, multi = Dropdown.Multi }
        end,
        function(Element: any?, Data: any)
            if not Element then return end
            if Element.SpecialType == "Player" or Element.SpecialType == "Team" then
                return
            end

            if not Element.Multi and Element.Value == Data.value then
                Element:RunChanged()
                return
            end

            Element:SetValue(Data.value)
        end
    )

    CreateParser(
        "ColorPicker", "Options",
        function(_Index: string, ColorPicker: any)
            return { value = ColorPicker.Value:ToHex(), transparency = ColorPicker.Transparency }
        end,
        function(Element: any?, Data: any)
            if not Element or typeof(Data.value) ~= "string" then return end

            local Ok, Color = pcall(Color3.fromHex, Data.value)
            if Ok and typeof(Color) == "Color3" then
                Element:SetValueRGB(Color, tonumber(Data.transparency))
            end
        end
    )

    CreateParser(
        "KeyPicker", "Options",
        function(_Index: string, KeyPicker: any)
            return { mode = KeyPicker.Mode, key = KeyPicker.Value, modifiers = KeyPicker.Modifiers, toggled = KeyPicker.Toggled }
        end,
        function(Element: any?, Data: any)
            if not Element or Data.key == nil then return end

            Element:SetValue({ Data.key, Data.mode, Data.modifiers })
            if Data.mode == "Toggle" and typeof(Data.toggled) == "boolean" then
                Element.Toggled = Data.toggled
                Element:Update()
            end
        end
    )

    CreateParser(
        "Input", "Options",
        function(_Index: string, Input: any)
            return { text = Input.Value }
        end,
        function(Element: any?, Data: any)
            if not Element then return end
            if typeof(Data.text) ~= "string" then return end

            if Element.Value == Data.text then
                Element:RunChanged()
                return
            end

            Element:SetValue(Data.text)
        end
    )

    CreateParser(
        "PriorityList", "Options",
        function(_Index: string, PriorityList: any)
            return { value = PriorityList.Value }
        end,
        function(Element: any?, Data: any)
            if not Element or typeof(Data.value) ~= "table" then return end

            local ValidValues = Element.Values or Element.Default or {}
            local Allowed = {}
            for _, v in ipairs(ValidValues) do
                Allowed[tostring(v)] = true
            end

            local RawList = Data.value
            if RawList[1] == nil then
                local Sorted = {}
                for k, v in pairs(RawList) do
                    table.insert(Sorted, { k = tostring(k), o = tonumber(v) or 99 })
                end
                table.sort(Sorted, function(a, b) return a.o < b.o end)
                RawList = {}
                for _, it in ipairs(Sorted) do
                    table.insert(RawList, it.k)
                end
            end

            local Sanitized = {}
            local Seen = {}
            for _, v in ipairs(RawList) do
                local s = tostring(v)
                if Allowed[s] and not Seen[s] then
                    Seen[s] = true
                    table.insert(Sanitized, s)
                end
            end

            for _, v in ipairs(ValidValues) do
                local s = tostring(v)
                if not Seen[s] then
                    Seen[s] = true
                    table.insert(Sanitized, s)
                end
            end

            Element:SetValue(Sanitized)
        end
    )

    CreateParser(
        "Groupbox", "Tabs",
        function(_Index: string, Groupbox: any, TabIndex: string)
            return {
                tabIdx = TabIndex,
                collapsed = Groupbox.Collapsed,
                poppedOut = Groupbox.PoppedOut == true,
                popoutPos = if Groupbox.PoppedOut and Groupbox.PopOutFloat then SpecialValueParser.UDim2.Encode(Groupbox.PopOutFloat.Position) else nil,
            }
        end,
        function(_, Data: any)
            local TabIndex, Index = Data.tabIdx, Data.idx
            if typeof(TabIndex) ~= "string" or typeof(Index) ~= "string" then return end

            local Tabs = SaveManager.Library and SaveManager.Library.Tabs
            local Tab = Tabs and Tabs[TabIndex]
            if not Tab then return end

            local Groupbox = Tab.Groupboxes and Tab.Groupboxes[Index]
            if not Groupbox then return end

            if Groupbox.Collapsed ~= Data.collapsed then
                Groupbox:SetCollapsed(Data.collapsed == true)
            end

            if Groupbox.PopOutEnabled then
                if Data.poppedOut == true then
                    local Position = SpecialValueParser.UDim2.Decode(Data.popoutPos)
                    Groupbox:SetPoppedOut(true, Position)
                elseif Groupbox.PoppedOut then
                    Groupbox:SetPoppedOut(false)
                end
            end
        end,
        true
    )

    CreateParser(
        "Tabbox", "Tabs",
        function(_Index: string, Tabbox: any, TabIndex: string)
            return {
                tabIdx = TabIndex,
                poppedOut = Tabbox.PoppedOut == true,
                popoutPos = if Tabbox.PoppedOut and Tabbox.PopOutFloat then SpecialValueParser.UDim2.Encode(Tabbox.PopOutFloat.Position) else nil,
            }
        end,
        function(_, Data: any)
            local TabIndex, Index = Data.tabIdx, Data.idx
            if typeof(TabIndex) ~= "string" or typeof(Index) ~= "string" then return end

            local Tabs = SaveManager.Library and SaveManager.Library.Tabs
            local Tab = Tabs and Tabs[TabIndex]
            if not Tab then return end

            local Tabbox = Tab.Tabboxes and Tab.Tabboxes[Index]
            if not Tabbox then return end

            if Tabbox.PopOutEnabled then
                if Data.poppedOut == true then
                    local Position = SpecialValueParser.UDim2.Decode(Data.popoutPos)
                    Tabbox:SetPoppedOut(true, Position)
                elseif Tabbox.PoppedOut then
                    Tabbox:SetPoppedOut(false)
                end
            end
        end,
        true
    )
end

--// Helpers \\--
local function Trim(Text: string)
    return Text:match("^%s*(.-)%s*$")
end

local function IsStringEmpty(String: any): boolean
    return if typeof(String) == "string" then Trim(String) == "" else true
end

local function IsValidFolderPath(Name: string): boolean
    return typeof(Name) == "string" and (
        Trim(Name) ~= "" and
        not Name:match("^%s*$") and
        not Name:find('[<>:"|%?%*%z]')
    )
end

local function SplitPath(Path: string): { string }
    local Result = {}
    local Current = ""

    for Part in string.gmatch(Path, "[^/]+") do
        Current = if Current == "" then Part else (Current .. "/" .. Part)
        table.insert(Result, Current)
    end

    return Result
end

local function GetFolderPath(): false | string
    if IsStringEmpty(SaveManager.Folder) then
        return false
    end

    return string.format("%s/settings", SaveManager.Folder)
end

local function GetSubFolderPath(): false | string
    if IsStringEmpty(SaveManager.Folder) or IsStringEmpty(SaveManager.SubFolder) then
        return false
    end

    return string.format("%s/settings/%s", SaveManager.Folder, SaveManager.SubFolder)
end

local function GetCurrentSettingsPath(): false | string
    local SubFolderPath = GetSubFolderPath()
    return if SubFolderPath == false then GetFolderPath() else SubFolderPath
end

local function GetConfigPath(ConfigName: string): false | string
    local CurrentSettingsPath = GetCurrentSettingsPath()
    return if CurrentSettingsPath == false then false else string.format("%s/%s.json", CurrentSettingsPath, ConfigName)
end

local function DoesConfigExist(ConfigName: string): boolean
    if typeof(isfile) ~= "function" then
        return false
    end

    local ConfigPath = GetConfigPath(ConfigName)
    return if ConfigPath == false then false else isfile(ConfigPath)
end

local function GetAutoloadPath(): false | string
    local CurrentSettingsPath = GetCurrentSettingsPath()
    return if CurrentSettingsPath == false then false else string.format("%s/autoload.txt", CurrentSettingsPath)
end

local function GetAutoSavePath(): false | string
    local CurrentSettingsPath = GetCurrentSettingsPath()
    return if CurrentSettingsPath == false then false else string.format("%s/autosave.txt", CurrentSettingsPath)
end

--// Indexes \\--
function SaveManager:SetLoadingOrder(Enabled: boolean, Order: { string }?)
    SaveManager.UseLoadingOrder = Enabled == true
    SaveManager.LoadingOrder = typeof(Order) == "table" and Order or SaveManager.LoadingOrder
end

function SaveManager:SetIgnoreIndexes(Indexes: { string }?)
    assert(typeof(Indexes) == "table", "Expected table, got " .. typeof(Indexes))

    for _, Index in Indexes do
        SaveManager.Ignore[Index] = true
    end
end

function SaveManager:IgnoreThemeSettings()
    SaveManager:SetIgnoreIndexes({
        "BackgroundColor", "MainColor", "AccentColor", "OutlineColor", "FontColor", "FontFace", "BackgroundImage",
        "ThemeManager_ThemeList", "ThemeManager_CustomThemeList", "ThemeManager_CustomThemeName", "ThemeManager_ThemeJSON"
    })
end

--// Folders \\--
function SaveManager:GetPaths(): { string }
    local SubFolderPath = GetSubFolderPath()
    if SubFolderPath == false then
        local FolderPath = GetFolderPath()
        return if FolderPath == false then {} else SplitPath(FolderPath)
    end

    return SplitPath(SubFolderPath)
end

function SaveManager:BuildFolderTree(SkipWhenCreated: boolean?)
    if typeof(isfolder) ~= "function" or typeof(makefolder) ~= "function" then
        return false
    end

    local Paths = SaveManager:GetPaths()
    if #Paths == 0 then
        return false
    end

    if SkipWhenCreated == true and isfolder(Paths[1]) then
        return true
    end

    for _, Path in Paths do
        if isfolder(Path) then continue end
        pcall(makefolder, Path)
    end

    return true
end

function SaveManager:CheckFolderTree()
    return SaveManager:BuildFolderTree(true)
end

function SaveManager:CheckSubFolder(CreateFolder: boolean)
    if typeof(isfolder) ~= "function" then
        return false
    end

    local SubFolderPath = GetSubFolderPath()
    if SubFolderPath == false then
        return false
    end

    local FolderExists = isfolder(SubFolderPath)
    if not CreateFolder or typeof(makefolder) ~= "function" then
        return FolderExists
    end

    pcall(makefolder, SubFolderPath)
    return true
end

function SaveManager:SetFolder(Folder: string)
    assert(IsValidFolderPath(Folder), "Invalid path provided")

    SaveManager.Folder = Folder
    SaveManager.AutoSaveConfigCached = nil
    SaveManager:BuildFolderTree()
end

function SaveManager:SetSubFolder(SubFolder: string)
    assert(IsValidFolderPath(SubFolder), "Invalid path provided")

    SaveManager.SubFolder = SubFolder
    SaveManager.AutoSaveConfigCached = nil
    SaveManager:BuildFolderTree()
end

--// Config Management \\--
function SaveManager:RefreshConfigList()
    if typeof(listfiles) ~= "function" then
        return {}
    end

    local p = GetCurrentSettingsPath()
    if p == false then
        return {}
    end

    local ok, fs = pcall(listfiles, p)
    if not (ok and typeof(fs) == "table") then
        if SaveManager.Library and SaveManager.Library.Notify then
            SaveManager.Library:Notify(string.format("Failed to load config list: %s", tostring(fs)))
        end
        return {}
    end

    local ns = {}
    for _, f in fs do
        if not f:lower():match("%.json$") then continue end
        local rf = f:match("(.+)%..+$")
        if not rf then continue end

        local pos = rf:gsub("\\", "/"):find("/[^/]*$")
        local fn = pos and rf:sub(pos + 1) or rf
        if not fn or fn == "autoload" or fn == "autosave" or fn == "accounts" then continue end

        table.insert(ns, fn)
    end

    table.sort(ns)
    return ns
end

function SaveManager:SaveJSON(ConfigName: string?): (string, boolean, string?)
    local Library = SaveManager.Library
    if not Library then
        return "", false, "Library is not set"
    end

    local IgnoreIndexes = SaveManager.Ignore
    local CurrentData = {
        timestamp = os.date("%d.%m.%Y %H:%M:%S"),
        name = ConfigName or "",

        objects = {},
        keybindMenu = nil,
    }

    if Library.KeybindFrame then
        local Hidden = {}
        for Index, Option in Library.Options do
            if Option.Type == "KeyPicker" and Option.NoUI ~= true and Option.MenuVisible == false then
                Hidden[Index] = true
            end
        end

        local KeybindMenu = Library.KeybindMenu
        local SettingsPosition = nil
        if KeybindMenu and KeybindMenu.SettingsFrame then
            SettingsPosition = SpecialValueParser.UDim2.Encode(KeybindMenu.SettingsFrame.Position)
        end

        CurrentData.keybindMenu = {
            visible = Library.KeybindFrame.Visible,
            position = SpecialValueParser.UDim2.Encode(Library.KeybindFrame.Position),
            collapsed = if KeybindMenu then KeybindMenu.Collapsed == true else false,
            settingsOpen = false,
            settingsPosition = SettingsPosition,
            hidden = Hidden,
        }
    end

    for Index, Toggle in Library.Toggles do
        if typeof(Toggle) ~= "table" or not Toggle.Type then continue end
        if IgnoreIndexes[Index] then continue end

        local Parser = ElementParser[Toggle.Type]
        if not Parser then continue end

        local Saved = Parser.Save(Index, Toggle)
        if Saved then
            table.insert(CurrentData.objects, Saved)
        end
    end

    for Index, Option in Library.Options do
        if typeof(Option) ~= "table" or not Option.Type then continue end
        if IgnoreIndexes[Index] then continue end

        local Parser = ElementParser[Option.Type]
        if not Parser then continue end

        local Saved = Parser.Save(Index, Option)
        if Saved then
            table.insert(CurrentData.objects, Saved)
        end
    end

    for TabIndex, Tab in Library.Tabs do
        if Tab.Groupboxes then
            for Index, Groupbox in Tab.Groupboxes do
                if typeof(Index) ~= "string" or IgnoreIndexes[Index] then continue end

                local Parser = ElementParser.Groupbox
                if not Parser then continue end

                local Saved = Parser.Save(Index, Groupbox, TabIndex)
                if Saved then
                    table.insert(CurrentData.objects, Saved)
                end
            end
        end

        if Tab.Tabboxes then
            for Index, Tabbox in Tab.Tabboxes do
                if typeof(Index) ~= "string" or IgnoreIndexes[Index] then continue end

                local Parser = ElementParser.Tabbox
                if not Parser then continue end

                local Saved = Parser.Save(Index, Tabbox, TabIndex)
                if Saved then
                    table.insert(CurrentData.objects, Saved)
                end
            end
        end
    end

    local SuccessEncode, EncodedData = pcall(HttpService.JSONEncode, HttpService, CurrentData)
    if not SuccessEncode then
        return "", false, "Failed to encode data: " .. tostring(EncodedData)
    end

    return EncodedData, true
end

function SaveManager:LoadJSON(Content: string)
    if IsStringEmpty(Content) then
        return false, "No JSON provided"
    end

    SaveManager.LoadingConfig = true

    local SuccessDecode, Decoded = pcall(HttpService.JSONDecode, HttpService, Content)
    if not SuccessDecode or typeof(Decoded) ~= "table" or typeof(Decoded.objects) ~= "table" then
        SaveManager.LoadingConfig = false
        return false, "Failed to decode config data"
    end

    local Library = SaveManager.Library
    if not Library then
        SaveManager.LoadingConfig = false
        return false, "Library is not set"
    end

    local LoadingOrder = SaveManager.LoadingOrder
    local IgnoreIndexes = SaveManager.Ignore

    if SaveManager.UseLoadingOrder == true and typeof(LoadingOrder) == "table" then
        table.sort(Decoded.objects, function(a, b)
            local aIndex = table.find(LoadingOrder, a.type) or math.huge
            local bIndex = table.find(LoadingOrder, b.type) or math.huge
            return aIndex < bIndex
        end)
    end

    if Library.KeybindFrame and typeof(Decoded.keybindMenu) == "table" then
        local KeybindFrameData = Decoded.keybindMenu
        local IsVisible = KeybindFrameData.visible == true
        local Position = SpecialValueParser.UDim2.Decode(KeybindFrameData.position)

        Library.KeybindFrame.Visible = IsVisible
        Library.KeybindFrame.Position = Position or Library.KeybindFrame.Position

        local KeybindMenuToggle = Library.Toggles and Library.Toggles.KeybindMenuOpen
        if KeybindMenuToggle then
            KeybindMenuToggle:SetValue(IsVisible)
        end

        local KeybindMenu = Library.KeybindMenu
        if KeybindMenu then
            if KeybindMenu.SetCollapsed then
                KeybindMenu:SetCollapsed(KeybindFrameData.collapsed == true)
            end

            if typeof(KeybindFrameData.hidden) == "table" then
                for Index, Option in Library.Options do
                    if Option.Type ~= "KeyPicker" or Option.NoUI == true or not Option.SetMenuVisibility then
                        continue
                    end

                    Option:SetMenuVisibility(KeybindFrameData.hidden[Index] ~= true)
                end
            end

            local SettingsPosition = SpecialValueParser.UDim2.Decode(KeybindFrameData.settingsPosition)
            if SettingsPosition and KeybindMenu.SettingsFrame then
                KeybindMenu.SettingsFrame.Position = SettingsPosition
            end
            if KeybindMenu.SetSettingsOpen then
                KeybindMenu:SetSettingsOpen(false)
            end
        end
    end

    for _, Option in Decoded.objects do
        if not Option.type then continue end
        if IgnoreIndexes[Option.idx] then continue end

        local Parser = ElementParser[Option.type]
        if not Parser then continue end

        task.defer(Parser.Load, Option.idx, Option)
    end

    task.delay(1, function()
        SaveManager.LoadingConfig = false
    end)

    SaveManager.ConfigLoaded = true
    return true
end

function SaveManager:Save(ConfigName: string, SkipSetCurrent: boolean?): (boolean, string?)
    if not CanWriteFiles() then
        return false, "Executor missing file write functions"
    end

    if IsStringEmpty(ConfigName) then
        return false, "Invalid config name provided"
    end

    local LowerName = string.lower(Trim(ConfigName))
    if LowerName == "autoload" or LowerName == "autosave" or LowerName == "accounts" then
        return false, "Invalid config name provided"
    end

    local ConfigPath = GetConfigPath(ConfigName)
    if ConfigPath == false then
        return false, "Invalid config name provided"
    end

    if not SkipSetCurrent then
        SaveManager.CurrentConfig = ConfigName
    end
    SaveManager:CheckFolderTree()

    local EncodedData, SuccessEncode, EncodeErrorMessage = SaveManager:SaveJSON(ConfigName)
    if not SuccessEncode then
        return false, EncodeErrorMessage
    end

    local SuccessWrite, ErrorMessage = pcall(writefile, ConfigPath, EncodedData)
    if not SuccessWrite then
        return false, "Failed to write config file: " .. tostring(ErrorMessage)
    end

    SaveManager.ConfigLoaded = true
    return true
end

function SaveManager:Load(ConfigName: string): (boolean, string?)
    if not CanReadFiles() then
        return false, "Executor missing file read functions"
    end

    if IsStringEmpty(ConfigName) then
        return false, "No config is selected"
    end

    local ConfigPath = GetConfigPath(ConfigName)
    if ConfigPath == false or not isfile(ConfigPath) then
        return false, "Config file does not exist"
    end

    SaveManager.CurrentConfig = ConfigName

    local SuccessRead, Content = pcall(readfile, ConfigPath)
    if not SuccessRead then
        return false, "Failed to read config file"
    end

    return SaveManager:LoadJSON(Content)
end

function SaveManager:Delete(ConfigName: string): (boolean, string?)
    if typeof(delfile) ~= "function" or typeof(isfile) ~= "function" then
        return false, "Executor missing file delete functions"
    end

    if IsStringEmpty(ConfigName) then
        return false, "No config is selected"
    end

    if SaveManager:GetAutoSaveConfig() == ConfigName then
        local AutoSaveToggle = SaveManager.Library and SaveManager.Library.Toggles and SaveManager.Library.Toggles.SaveManager_AutoSave
        if AutoSaveToggle then
            AutoSaveToggle:SetValue(false)
        else
            SaveManager:DeleteAutoSaveConfig()
        end
    end

    local ConfigPath = GetConfigPath(ConfigName)
    if ConfigPath == false or not isfile(ConfigPath) then
        return false, "Config file does not exist"
    end

    local SuccessDelete, ErrorMessage = pcall(delfile, ConfigPath)
    if not SuccessDelete then
        return false, "Failed to delete config file: " .. tostring(ErrorMessage)
    end

    if ConfigName == SaveManager.AutoloadConfig then
        SaveManager:DeleteAutoLoadConfig()
    end

    return true
end

-- // Auto Save Config
function SaveManager:GetAutoSaveConfig(): string
    if SaveManager.AutoSaveConfigCached ~= nil then
        return SaveManager.AutoSaveConfigCached
    end

    SaveManager:CheckFolderTree()
    local AutoSavePath = GetAutoSavePath()
    if AutoSavePath == false or not CanReadFiles() then
        SaveManager.AutoSaveConfigCached = "none"
        return "none"
    end

    if isfile(AutoSavePath) then
        local SuccessRead, Name = pcall(readfile, AutoSavePath)
        if not SuccessRead then
            SaveManager.AutoSaveConfigCached = "none"
            return "none"
        end
        Name = Trim(tostring(Name))
        local Result = if Name == "" then "none" else Name
        SaveManager.AutoSaveConfigCached = Result
        return Result
    end

    SaveManager.AutoSaveConfigCached = "none"
    return "none"
end

function SaveManager:SaveAutoSaveConfig(ConfigName: string): (boolean, string?)
    SaveManager.AutoSaveConfigCached = ConfigName
    if not CanWriteFiles() then
        return false, "Executor missing file write functions"
    end

    SaveManager:CheckFolderTree()
    local AutoSavePath = GetAutoSavePath()
    if AutoSavePath == false then
        return false, "Invalid path"
    end

    local SuccessWrite, ErrorMessage = pcall(writefile, AutoSavePath, ConfigName)
    if not SuccessWrite then
        return false, tostring(ErrorMessage)
    end

    return true, ""
end

function SaveManager:DeleteAutoSaveConfig(): (boolean, string?)
    SaveManager.AutoSaveConfigCached = "none"
    if typeof(delfile) ~= "function" or typeof(isfile) ~= "function" then
        return false, "Executor missing file delete functions"
    end

    SaveManager:CheckFolderTree()
    local AutoSavePath = GetAutoSavePath()
    if AutoSavePath == false then
        return false, "Invalid path"
    end

    if not isfile(AutoSavePath) then
        return false, "Auto-save config is not set"
    end

    local SuccessDelete, ErrorMessage = pcall(delfile, AutoSavePath)
    if not SuccessDelete then
        return false, tostring(ErrorMessage)
    end

    return true, ""
end

function SaveManager:HookElementChanges()
    local Library = SaveManager.Library
    if not Library then
        return
    end

    local sid = 0

    local function trigger()
        if SaveManager.LoadingConfig or not SaveManager.ConfigLoaded or Library.Unloaded then
            return
        end

        local cfg = SaveManager:GetAutoSaveConfig()
        if not cfg or cfg == "none" then
            return
        end

        sid = sid + 1
        local cid = sid

        task.delay(0.05, function()
            if cid == sid and not Library.Unloaded then
                local nm = SaveManager:GetAutoSaveConfig()
                if nm and nm ~= "none" then
                    SaveManager:Save(nm, true)
                end
            end
        end)
    end

    local function hook(idx, el)
        if not el or typeof(el) ~= "table" then return end
        if SaveManager.Ignore[idx] then return end
        if el.HookedForAutoSave then return end

        local rc = el.RunChanged
        if typeof(rc) == "function" then
            el.HookedForAutoSave = true
            el._OriginalRunChanged = rc
            el.RunChanged = function(self, ...)
                local res = table.pack(rc(self, ...))
                if not SaveManager.Ignore[idx] and SaveManager:GetAutoSaveConfig() ~= "none" then
                    trigger()
                end
                return table.unpack(res, 1, res.n)
            end
        end
    end

    for k, v in pairs(Library.Toggles) do
        hook(k, v)
    end
    for k, v in pairs(Library.Options) do
        hook(k, v)
    end

    local function setup(tbl)
        local mt = getmetatable(tbl)
        if type(mt) == "string" then return end

        mt = mt or {}
        if mt.__observerSetup then return end
        mt.__observerSetup = true

        local raw = mt.__newindex or rawset
        mt.__newindex = function(t, k, v)
            raw(t, k, v)
            if typeof(v) == "table" then
                hook(k, v)
            end
        end
        setmetatable(tbl, mt)
    end

    setup(Library.Toggles)
    setup(Library.Options)

    if not SaveManager._UnloadHooked and Library.OnUnload then
        SaveManager._UnloadHooked = true
        Library:OnUnload(function()
            setmetatable(Library.Toggles, nil)
            setmetatable(Library.Options, nil)
        end)
    end
end

function SaveManager:StartAutoSaveLoop(ConfigName: string)
    SaveManager.CurrentConfig = ConfigName
    SaveManager.LoadingConfig = false
    SaveManager:HookElementChanges()
end

--// Auto Load Config \\--
local function GetAccountConfigPath(): false | string
    local p = GetCurrentSettingsPath()
    return if p == false then false else string.format("%s/accounts.json", p)
end

function SaveManager:GetAccountConfigs(): { [string]: string }
    if not CanReadFiles() then return {} end

    local p = GetAccountConfigPath()
    if p == false or not isfile(p) then return {} end
    local ok, d = pcall(readfile, p)
    if not ok or type(d) ~= "string" then return {} end
    local sok, res = pcall(HttpService.JSONDecode, HttpService, d)
    return (sok and type(res) == "table") and res or {}
end

function SaveManager:SaveAccountConfigs(t: { [string]: string }): (boolean, string?)
    if not CanWriteFiles() then return false, "Executor missing file write functions" end

    local p = GetAccountConfigPath()
    if p == false then return false, "Invalid path" end
    SaveManager:CheckFolderTree()
    local ok, enc = pcall(HttpService.JSONEncode, HttpService, t)
    if not ok then return false, "Failed to encode account configs" end
    local wok, err = pcall(writefile, p, enc)
    return wok, err and tostring(err) or nil
end

function SaveManager:GetAssignedConfigForPlayer(): (string?, boolean)
    local lp = Players.LocalPlayer
    if not lp then return nil, false end
    local c = SaveManager:GetAccountConfigs()
    local a = c[tostring(lp.UserId)]
    if a and DoesConfigExist(a) then
        return a, true
    end
    return nil, false
end

function SaveManager:GetAutoloadConfig(): (string, boolean, string?)
    SaveManager:CheckFolderTree()

    local AutoloadPath = GetAutoloadPath()
    if AutoloadPath == false or not CanReadFiles() then
        return "none", false, "Invalid path or missing file functions"
    end

    if not isfile(AutoloadPath) then
        return "none", false, "Autoload config is not set"
    end

    local SuccessRead, AutoloadConfigName = pcall(readfile, AutoloadPath)
    if not (SuccessRead and typeof(AutoloadConfigName) == "string") then
        return "none", false, tostring(AutoloadConfigName)
    end

    AutoloadConfigName = Trim(AutoloadConfigName)
    local ConfigExists = DoesConfigExist(AutoloadConfigName)
    if not ConfigExists then
        return "none", false, "Config file not found"
    end

    SaveManager.AutoloadConfig = AutoloadConfigName
    return AutoloadConfigName, true
end

function SaveManager:SaveAutoloadConfig(ConfigName: string): (boolean, string?)
    if not CanWriteFiles() then
        return false, "Executor missing file write functions"
    end

    if IsStringEmpty(ConfigName) then
        return false, "No config is selected"
    end

    SaveManager:CheckFolderTree()

    local AutoloadPath = GetAutoloadPath()
    if AutoloadPath == false then
        return false, "Invalid path provided"
    end

    if not DoesConfigExist(ConfigName) then
        return false, "Config does not exist"
    end

    local SuccessWrite, ErrorMessage = pcall(writefile, AutoloadPath, ConfigName)
    if not SuccessWrite then
        return false, tostring(ErrorMessage)
    end

    SaveManager.AutoloadConfig = ConfigName
    return true
end

function SaveManager:LoadAutoloadConfig()
    local aCfg, hAssigned = SaveManager:GetAssignedConfigForPlayer()
    if hAssigned and aCfg then
        local aOk = SaveManager:Load(aCfg)
        if aOk then
            SaveManager.Library:Notify(string.format("Loaded assigned account config %q", aCfg))
            return
        end
    end

    local ConfigName, Success, FetchErrorMessage = SaveManager:GetAutoloadConfig()
    if not Success or FetchErrorMessage then
        if FetchErrorMessage ~= "Autoload config is not set" and FetchErrorMessage ~= "Invalid path or missing file functions" then
            SaveManager.Library:Notify(string.format("Failed to load autoload config: %s", FetchErrorMessage))
        end
        return
    end

    local SuccessLoad, LoadErrorMessage = SaveManager:Load(ConfigName)
    if not SuccessLoad then
        SaveManager.Library:Notify(string.format("Failed to load autoload config: %s", LoadErrorMessage))
        return
    end

    SaveManager.Library:Notify(string.format("Successfully loaded autoload config %q", ConfigName))
end

function SaveManager:DeleteAutoLoadConfig(): (boolean, string?)
    if typeof(delfile) ~= "function" or typeof(isfile) ~= "function" then
        return false, "Executor missing file delete functions"
    end

    SaveManager:CheckFolderTree()

    local AutoloadPath = GetAutoloadPath()
    if AutoloadPath == false then
        return false, "Invalid path provided"
    end

    if not isfile(AutoloadPath) then
        return false, "Autoload config is not set"
    end

    local SuccessDelete, ErrorMessage = pcall(delfile, AutoloadPath)
    if not SuccessDelete then
        return false, tostring(ErrorMessage)
    end

    SaveManager.AutoloadConfig = nil
    return true
end

local function ShowDialog(
    Condition: () -> boolean,

    Index: string,
    Title: string,
    Description: string,

    DestructiveText: string,
    DestructiveAction: () -> nil
)
    if Condition() == false then
        return DestructiveAction()
    end

    return SaveManager.Library.Window:AddDialog(Index, {
        Title = Title,
        Description = Description,
        AutoDismiss = false,

        FooterButtons = {
            Cancel = {
                Title = "Cancel",
                Variant = "Ghost",
                Order = 1,
                Callback = function(Dialog)
                    Dialog:Dismiss()
                end
            },

            DestructiveAction = {
                Title = DestructiveText,
                Variant = "Destructive",
                Order = 2,
                Callback = function(Dialog)
                    Dialog:Dismiss()
                    DestructiveAction()
                end
            }
        }
    })
end

local function ResolveUserId(inp: string): (string?, string?)
    inp = Trim(inp)
    if inp == "" then return nil, "Input cannot be empty." end
    if tonumber(inp) then
        return tostring(math.floor(tonumber(inp) :: number)), nil
    end
    local ok, uid = pcall(function()
        return Players:GetUserIdFromNameAsync(inp)
    end)
    if ok and uid then
        return tostring(uid), nil
    end
    return nil, "Failed to resolve Username or User ID."
end

local nameCache = {}

local function GetUsernameFromUserId(uStr: string): string
    if nameCache[uStr] then return nameCache[uStr] end
    local lp = Players.LocalPlayer
    if lp and tostring(lp.UserId) == uStr then
        nameCache[uStr] = lp.Name
        return lp.Name
    end
    local num = tonumber(uStr)
    if not num then return "Unknown" end
    local ok, name = pcall(function()
        return Players:GetNameFromUserIdAsync(num)
    end)
    if ok and type(name) == "string" then
        nameCache[uStr] = name
        return name
    end
    return "Unknown"
end

--// Import / Export \\--
function SaveManager:ExportConfig(ConfigName: string?): (boolean, string?)
    local setcb = GetClipboardFunc()
    if not setcb then return false, "Clipboard function not supported by executor." end

    local cfg = ConfigName or SaveManager.CurrentConfig
    if IsStringEmpty(cfg) then
        local enc, ok, err = SaveManager:SaveJSON("exported_config")
        if not ok then return false, err or "Failed to encode active settings." end
        pcall(setcb, enc)
        return true, "Exported active settings to clipboard."
    end

    if not CanReadFiles() then return false, "Executor missing file read functions." end
    local path = GetConfigPath(cfg)
    if path == false or not isfile(path) then return false, "Config file does not exist." end
    local ok, content = pcall(readfile, path)
    if not ok then return false, "Failed to read config file." end
    pcall(setcb, content)
    return true, string.format("Exported %q to clipboard.", cfg)
end

function SaveManager:ImportConfig(rawJson: string, customName: string?): (boolean, string?)
    if not CanWriteFiles() then return false, "Executor missing file write functions." end
    if IsStringEmpty(rawJson) then return false, "Import payload is empty." end

    local sok, decoded = pcall(HttpService.JSONDecode, HttpService, rawJson)
    if not sok or type(decoded) ~= "table" or type(decoded.objects) ~= "table" then
        return false, "Invalid JSON configuration payload."
    end

    local targetName = customName
    if IsStringEmpty(targetName) then
        targetName = (type(decoded.name) == "string" and not IsStringEmpty(decoded.name)) and decoded.name or "imported_config"
    end

    targetName = Trim(targetName)
    local lowerName = targetName:lower()
    if lowerName == "autoload" or lowerName == "autosave" or lowerName == "accounts" then
        return false, "Reserved config name."
    end

    decoded.name = targetName
    local eok, reEncoded = pcall(HttpService.JSONEncode, HttpService, decoded)
    if not eok then return false, "Failed to encode import payload." end

    local path = GetConfigPath(targetName)
    if path == false then return false, "Invalid config path." end

    SaveManager:CheckFolderTree()
    local wok, werr = pcall(writefile, path, reEncoded)
    if not wok then return false, "Failed to write imported config: " .. tostring(werr) end

    SaveManager:Load(targetName)
    if SaveManager.RefreshListCallback then
        SaveManager.RefreshListCallback()
    end

    return true, targetName
end

function SaveManager:ShowImportDialog()
    local lib = SaveManager.Library
    local win = lib and lib.Window
    if not win then return end

    local dlg = win:AddDialog("SaveManager_ImportConfig", {
        Title = "Import Config",
        Description = "Paste a raw JSON configuration payload to save and load it into your config list.",
        AutoDismiss = false,
        OutsideClickDismiss = true,
    })

    local jsonInp = dlg:AddInput("Import_JsonPayload", {
        Text = "JSON Payload",
        Placeholder = "Paste JSON string here",
        Numeric = false,
    })

    local nameInp = dlg:AddInput("Import_ConfigName", {
        Text = "Config Name (Optional)",
        Placeholder = "Leave blank to use embedded name",
        Numeric = false,
    })

    dlg:AddFooterButton("Close", {
        Title = "Close",
        Variant = "Ghost",
        Order = 1,
        Callback = function(d)
            d:Dismiss()
        end,
    })

    dlg:AddFooterButton("Import", {
        Title = "Import",
        Variant = "Primary",
        Order = 2,
        Callback = function(d)
            local raw = jsonInp.Value
            local cName = Trim(nameInp.Value)
            if IsStringEmpty(raw) then
                lib:Notify("Please paste a JSON configuration string.")
                return
            end

            local sok, decoded = pcall(HttpService.JSONDecode, HttpService, raw)
            if not sok or type(decoded) ~= "table" or type(decoded.objects) ~= "table" then
                lib:Notify("Invalid JSON configuration string.")
                return
            end

            local finalName = not IsStringEmpty(cName) and cName or ((type(decoded.name) == "string" and not IsStringEmpty(decoded.name)) and decoded.name or "imported_config")
            finalName = Trim(finalName)

            local function doImport()
                local ok, res = SaveManager:ImportConfig(raw, finalName)
                if not ok then
                    lib:Notify("Import failed: " .. tostring(res))
                    return
                end
                lib:Notify(string.format("Successfully imported and loaded %q", res))
                d:Dismiss()
            end

            if DoesConfigExist(finalName) then
                ShowDialog(
                    function() return true end,
                    "SaveManager_ImportOverwrite",
                    "Overwrite Existing Config",
                    string.format("A config named %q already exists. Overwriting will replace it with the imported data.", finalName),
                    "Overwrite",
                    function()
                        doImport()
                    end
                )
            else
                doImport()
            end
        end,
    })
end

--// Account Manager \\--
function SaveManager:ShowAccountConfigsDialog()
    local lib = SaveManager.Library
    local win = lib and lib.Window
    if not win then return end

    local acs = SaveManager:GetAccountConfigs()

    local dlg = win:AddDialog("SaveManager_AccountConfigs", {
        Title = "Account Configs",
        Description = "Link profile configurations to specific account User IDs or Usernames. Assigned profiles automatically take precedence over default autoload settings on login.",
        AutoDismiss = false,
        OutsideClickDismiss = true,
    })

    local function fmtList()
        local t = {}
        for uid, cfg in pairs(acs) do
            local name = GetUsernameFromUserId(uid)
            table.insert(t, string.format("• [%s] %s -> %s", uid, name, cfg))
        end
        return #t > 0 and table.concat(t, "\n") or "No accounts assigned yet."
    end

    local lbl = dlg:AddLabel(fmtList(), true)
    dlg:AddDivider()

    local uidInp = dlg:AddInput("Account_UserIdInput", {
        Text = "Account User ID or Username",
        Placeholder = "UserId or Exact Username",
        Numeric = false,
    })

    local cfgDrop = dlg:AddDropdown("Account_ConfigDropdown", {
        Text = "Config to load",
        Values = SaveManager:RefreshConfigList(),
        AllowNull = true,
        Multi = false,
    })

    dlg:AddFooterButton("Close", {
        Title = "Close",
        Variant = "Ghost",
        Order = 1,
        Callback = function(d)
            d:Dismiss()
        end,
    })

    dlg:AddFooterButton("Remove", {
        Title = "Remove",
        Variant = "Destructive",
        Order = 2,
        Callback = function()
            local u, err = ResolveUserId(uidInp.Value)
            if not u then
                lib:Notify(err or "Invalid input.")
                return
            end
            acs[u] = nil
            SaveManager:SaveAccountConfigs(acs)
            lbl:SetText(fmtList())
            lib:Notify(string.format("Removed account assignment for ID %s", u))
        end,
    })

    dlg:AddFooterButton("Assign", {
        Title = "Assign",
        Variant = "Primary",
        Order = 3,
        Callback = function()
            local u, err = ResolveUserId(uidInp.Value)
            local c = cfgDrop.Value
            if not u then
                lib:Notify(err or "Invalid input.")
                return
            end
            if IsStringEmpty(c) then
                lib:Notify("Please select a config to assign.")
                return
            end
            acs[u] = c
            SaveManager:SaveAccountConfigs(acs)
            lbl:SetText(fmtList())
            lib:Notify(string.format("Assigned %q to ID %s", c, u))
        end,
    })
end

function SaveManager:ResetToDefaults()
    local Library = SaveManager.Library
    if not Library then return end

    local IgnoreIndexes = SaveManager.Ignore
    SaveManager.LoadingConfig = true

    for Index, Toggle in Library.Toggles do
        if typeof(Toggle) == "table" and not IgnoreIndexes[Index] and typeof(Toggle.Reset) == "function" then
            Toggle:Reset()
        end
    end

    for Index, Option in Library.Options do
        if typeof(Option) == "table" and not IgnoreIndexes[Index] and typeof(Option.Reset) == "function" then
            Option:Reset()
        end
    end

    task.delay(0.2, function()
        SaveManager.LoadingConfig = false
    end)
end

--// GUI \\--
function SaveManager:BuildConfigSection(Tab: any, IconName: string)
    assert(SaveManager.Library, "Library is not set, call SaveManager:SetLibrary(Library) first.")
    local ConfigurationBox = Tab:AddGroupbox({
        Side = "Right",
        Name = "Configuration",
        IconName = IconName or "folder-cog",
    })

    local ConfigNameInput, ConfigList, AutoloadConfigLabel, AutoSaveConfigLabel
    local function RefreshList()
        if not ConfigList then return end
        ConfigList:SetValues(SaveManager:RefreshConfigList())
        ConfigList:SetValue(nil)
    end
    SaveManager.RefreshListCallback = RefreshList

    local function RefreshAutoloadConfigLabel()
        local AutoloadConfigName = SaveManager:GetAutoloadConfig()
        AutoloadConfigLabel:SetText(string.format("Current autoload config: %s", AutoloadConfigName))
        RefreshList()
    end

    local function RefreshAutoSaveConfigLabel()
        local AutoSaveConfigName = SaveManager:GetAutoSaveConfig()
        AutoSaveConfigLabel:SetText(string.format("Current auto-save config: %s", AutoSaveConfigName))
        RefreshList()
    end

    ConfigurationBox:AddInput("SaveManager_ConfigName", {
        Text = "Config name",
    })

    ConfigurationBox:AddButton("Create", function()
        local ConfigName = ConfigNameInput.Value
        if IsStringEmpty(ConfigName) then
            SaveManager.Library:Notify("Configuration name cannot be empty.")
            return
        end

        local LowerName = string.lower(Trim(ConfigName))
        if LowerName == "autoload" or LowerName == "autosave" or LowerName == "accounts" then
            SaveManager.Library:Notify("Invalid config name provided.")
            return
        end

        ShowDialog(
            function(): boolean
                return DoesConfigExist(ConfigName)
            end,

            "SaveManager_CreateConfig",
            "Config already exists",
            string.format("A config named %q already exists. Overwriting will replace it with your current settings.", ConfigName),

            "Overwrite",
            function()
                local Success, ErrorMessage = SaveManager:Save(ConfigName)
                if not Success then
                    SaveManager.Library:Notify(string.format("Failed to create config %q: %s", ConfigName, ErrorMessage))
                    return
                end

                SaveManager.Library:Notify(string.format("Successfully created config %q", ConfigName))
                RefreshList()
            end
        )
    end)

    ConfigurationBox:AddDivider()

    ConfigurationBox:AddDropdown("SaveManager_ConfigList", {
        Text = "Config list",

        Values = SaveManager:RefreshConfigList(),
        AllowNull = true,
        Multi = false,
        Searchable = true,

        FormatDisplayValue = function(Value: any)
            local Display = Value
            if Value == SaveManager.AutoloadConfig then
                Display = string.format("%s (autoload)", Display)
            end
            if Value == SaveManager:GetAutoSaveConfig() then
                Display = string.format("%s (autosave)", Display)
            end
            return Display
        end,
        FormatListValue = function(Value: any)
            local Display = Value
            if Value == SaveManager.AutoloadConfig then
                Display = string.format("%s (autoload)", Display)
            end
            if Value == SaveManager:GetAutoSaveConfig() then
                Display = string.format("%s (autosave)", Display)
            end
            return Display
        end
    })

    local GBT1 = ConfigurationBox:AddButton({
        Text = "Load",
        DoubleClick = false,

        Func = function()
            local ConfigName = ConfigList.Value
            if IsStringEmpty(ConfigName) then
                SaveManager.Library:Notify("Please select a config first.")
                return
            end

            local Success, ErrorMessage = SaveManager:Load(ConfigName)
            if not Success then
                SaveManager.Library:Notify(string.format("Failed to load config %q: %s", ConfigName, ErrorMessage))
                return
            end

            local AutoSaveCfg = SaveManager:GetAutoSaveConfig()
            if AutoSaveCfg ~= "none" and AutoSaveCfg ~= ConfigName then
                SaveManager.Library:Notify(string.format("Loaded %q (Auto-save is still set to %q)", ConfigName, AutoSaveCfg))
            else
                SaveManager.Library:Notify(string.format("Successfully loaded config %q", ConfigName))
            end
        end
    })

    GBT1:AddButton({
        Text = "Overwrite",
        DoubleClick = false,

        Func = function()
            local ConfigName = ConfigList.Value
            if IsStringEmpty(ConfigName) then
                SaveManager.Library:Notify("Please select a config first.")
                return
            end

            local Success, ErrorMessage = SaveManager:Save(ConfigName)
            if not Success then
                SaveManager.Library:Notify(string.format("Failed to overwrite config %q: %s", ConfigName, ErrorMessage))
                return
            end

            SaveManager.Library:Notify(string.format("Successfully overwrote config %q", ConfigName))
        end
    })

    local GBT2 = ConfigurationBox:AddButton({
        Text = "Delete",
        DoubleClick = false,

        Func = function()
            local ConfigName = ConfigList.Value
            if IsStringEmpty(ConfigName) then
                SaveManager.Library:Notify("Please select a config first.")
                return
            end

            ShowDialog(
                function(): boolean
                    return true
                end,
                "SaveManager_DeleteConfig",
                "Delete config",
                string.format("Are you sure you want to delete %q? This cannot be undone.", ConfigName),
                "Delete",
                function()
                    local Success, ErrorMessage = SaveManager:Delete(ConfigName)
                    if not Success then
                        SaveManager.Library:Notify(string.format("Failed to delete config %q: %s", ConfigName, ErrorMessage))
                        return
                    end

                    SaveManager.Library:Notify(string.format("Successfully deleted config %q", ConfigName))
                    RefreshAutoloadConfigLabel()
                    RefreshAutoSaveConfigLabel()
                end
            )
        end
    })

    GBT2:AddButton("Refresh", RefreshList)

    ConfigurationBox:AddToggle("SaveManager_AutoSave", {
        Text = "Auto-save",
        Default = SaveManager:GetAutoSaveConfig() ~= "none",
        Callback = function(State)
            if State then
                local ConfigName = SaveManager:GetAutoSaveConfig()
                if ConfigName == "none" then
                    ConfigName = ConfigList.Value
                end
                if IsStringEmpty(ConfigName) or ConfigName == "none" then
                    SaveManager.Library:Notify("Please select a config to auto-save.")
                    task.defer(function()
                        local ToggleOpt = SaveManager.Library and SaveManager.Library.Toggles and SaveManager.Library.Toggles.SaveManager_AutoSave
                        if ToggleOpt then ToggleOpt:SetValue(false) end
                    end)
                    return
                end

                if not SaveManager.ConfigLoaded and SaveManager.CurrentConfig ~= ConfigName then
                    local SuccessLoad, LoadErrorMessage = SaveManager:Load(ConfigName)
                    if not SuccessLoad then
                        SaveManager.Library:Notify("Failed to load config for auto-save: " .. tostring(LoadErrorMessage))
                        task.defer(function()
                            local ToggleOpt = SaveManager.Library and SaveManager.Library.Toggles and SaveManager.Library.Toggles.SaveManager_AutoSave
                            if ToggleOpt then ToggleOpt:SetValue(false) end
                        end)
                        return
                    end
                end

                SaveManager:SaveAutoSaveConfig(ConfigName)
                RefreshAutoSaveConfigLabel()
                SaveManager:StartAutoSaveLoop(ConfigName)
            else
                SaveManager:DeleteAutoSaveConfig()
                RefreshAutoSaveConfigLabel()
            end
        end
    })

    local GBT3 = ConfigurationBox:AddButton({
        Text = "Set autoload",
        DoubleClick = false,

        Func = function()
            local ConfigName = ConfigList.Value
            if IsStringEmpty(ConfigName) then
                SaveManager.Library:Notify("Please select a config first.")
                return
            end

            local Success, ErrorMessage = SaveManager:SaveAutoloadConfig(ConfigName)
            if not Success then
                SaveManager.Library:Notify(string.format("Failed to set autoload config %q: %s", ConfigName, ErrorMessage))
                return
            end

            SaveManager.Library:Notify(string.format("Successfully set autoload config to %q", ConfigName))
            RefreshAutoloadConfigLabel()
        end
    })

    GBT3:AddButton({
        Text = "Reset autoload",
        DoubleClick = false,

        Func = function()
            ShowDialog(
                function(): boolean
                    return true
                end,

                "SaveManager_ResetAutoload",
                "Reset autoload config",
                "Are you sure you want to clear the autoload config? No config will be loaded automatically on next launch.",

                "Reset",
                function()
                    local Success, ErrorMessage = SaveManager:DeleteAutoLoadConfig()
                    if not Success then
                        SaveManager.Library:Notify(string.format("Failed to reset autoload config: %s", ErrorMessage))
                        return
                    end

                    SaveManager.Library:Notify("Successfully reset autoload config.")
                    RefreshAutoloadConfigLabel()
                end
            )
        end
    })

    AutoSaveConfigLabel = ConfigurationBox:AddLabel("Current auto-save config: ...", true)
    AutoloadConfigLabel = ConfigurationBox:AddLabel("Current autoload config: ...", true)

    ConfigurationBox:AddButton("Account configs", function()
        SaveManager:ShowAccountConfigsDialog()
    end)

    local GBT0 = ConfigurationBox:AddButton({
        Text = "Import",
        DoubleClick = false,
        Func = function()
            SaveManager:ShowImportDialog()
        end,
    })

    GBT0:AddButton({
        Text = "Export",
        DoubleClick = false,
        Func = function()
            local cfg = ConfigList.Value
            local ok, msg = SaveManager:ExportConfig(cfg)
            SaveManager.Library:Notify(msg or (ok and "Exported config to clipboard." or "Export failed."))
        end,
    })

    ConfigurationBox:AddButton({
        Text = "Reset to defaults",
        Risky = true,
        Func = function()
            ShowDialog(
                function() return true end,
                "SaveManager_ResetDefaults",
                "Reset settings to defaults",
                "Are you sure you want to reset all settings back to their default values?",
                "Reset",
                function()
                    SaveManager:ResetToDefaults()
                    SaveManager.Library:Notify("All settings reset to defaults.")
                end
            )
        end,
    })

    ConfigNameInput, ConfigList =
        SaveManager.Library.Options.SaveManager_ConfigName,
        SaveManager.Library.Options.SaveManager_ConfigList

    RefreshAutoloadConfigLabel()
    RefreshAutoSaveConfigLabel()

    local InitialAutoSave = SaveManager:GetAutoSaveConfig()
    if InitialAutoSave ~= "none" then
        SaveManager:StartAutoSaveLoop(InitialAutoSave)
    end

    SaveManager:SetIgnoreIndexes({ "SaveManager_ConfigList", "SaveManager_ConfigName", "SaveManager_AutoSave" })

    return ConfigurationBox
end

SaveManager:BuildFolderTree()
return SaveManager
