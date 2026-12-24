local cloneref = (cloneref or clonereference or function(i)
    return i
end)
local clonefunction = (clonefunction or copyfunction or function(func)
    return func
end)

local HttpService = cloneref(game:GetService("HttpService"))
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

local ContrastWarnThreshold = 4.5
local SrgbLinearThreshold = 0.03928
local SrgbLinearDivisor = 12.92
local SrgbGammaOffset = 0.055
local SrgbGammaScale = 1.055
local SrgbGammaExponent = 2.4
local LuminanceRedWeight,
      LuminanceGreenWeight,
      LuminanceBlueWeight = 0.2126, 0.7152, 0.0722
local ContrastRatioOffset = 0.05

local SchemeIndexes = { "FontColor", "MainColor", "AccentColor", "BackgroundColor", "OutlineColor" }

local ThemeManager = {
    Library = nil,

    Folder = "ObsidianLibSettings",

    AppliedToTab = false,
    DefaultThemeName = nil,

    ContrastLabel = nil,
    ContrastWasPoor = false,

    BuiltInThemes = {
        ["Default"] = {
            1,
            { FontColor = "ffffff", MainColor = "191919", AccentColor = "7d55ff", BackgroundColor = "0f0f0f", OutlineColor = "282828", BackgroundImage = "" },
        },
        ["BBot"] = {
            2,
            { FontColor = "ffffff", MainColor = "1e1e1e", AccentColor = "7e48a3", BackgroundColor = "232323", OutlineColor = "141414", BackgroundImage = "" },
        },
        ["Fatality"] = {
            3,
            { FontColor = "ffffff", MainColor = "1e1842", AccentColor = "c50754", BackgroundColor = "191335", OutlineColor = "3c355d", BackgroundImage = "" },
        },
        ["Jester"] = {
            4,
            { FontColor = "ffffff", MainColor = "242424", AccentColor = "db4467", BackgroundColor = "1c1c1c", OutlineColor = "373737", BackgroundImage = "" },
        },
        ["Mint"] = {
            5,
            { FontColor = "ffffff", MainColor = "242424", AccentColor = "3db488", BackgroundColor = "1c1c1c", OutlineColor = "373737", BackgroundImage = "" },
        },
        ["Tokyo Night"] = {
            6,
            { FontColor = "ffffff", MainColor = "191925", AccentColor = "6759b3", BackgroundColor = "16161f", OutlineColor = "323232", BackgroundImage = "" },
        },
        ["Ubuntu"] = {
            7,
            { FontColor = "ffffff", MainColor = "3e3e3e", AccentColor = "e2581e", BackgroundColor = "323232", OutlineColor = "191919", BackgroundImage = "" },
        },
        ["Quartz"] = {
            8,
            { FontColor = "ffffff", MainColor = "232330", AccentColor = "426e87", BackgroundColor = "1d1b26", OutlineColor = "27232f", BackgroundImage = "" },
        },
        ["Nord"] = {
            9,
            { FontColor = "eceff4", MainColor = "3b4252", AccentColor = "88c0d0", BackgroundColor = "2e3440", OutlineColor = "4c566a", BackgroundImage = "" },
        },
        ["Dracula"] = {
            10,
            { FontColor = "f8f8f2", MainColor = "44475a", AccentColor = "ff79c6", BackgroundColor = "282a36", OutlineColor = "6272a4", BackgroundImage = "" },
        },
        ["Monokai"] = {
            11,
            { FontColor = "f8f8f2", MainColor = "272822", AccentColor = "f92672", BackgroundColor = "1e1f1c", OutlineColor = "49483e", BackgroundImage = "" },
        },
        ["Gruvbox"] = {
            12,
            { FontColor = "ebdbb2", MainColor = "3c3836", AccentColor = "fb4934", BackgroundColor = "282828", OutlineColor = "504945", BackgroundImage = "" },
        },
        ["Solarized"] = {
            13,
            { FontColor = "839496", MainColor = "073642", AccentColor = "cb4b16", BackgroundColor = "002b36", OutlineColor = "586e75", BackgroundImage = "" },
        },
        ["Catppuccin"] = {
            14,
            { FontColor = "d9e0ee", MainColor = "302d41", AccentColor = "f5c2e7", BackgroundColor = "1e1e2e", OutlineColor = "575268", BackgroundImage = "" },
        },
        ["One Dark"] = {
            15,
            { FontColor = "abb2bf", MainColor = "282c34", AccentColor = "c678dd", BackgroundColor = "21252b", OutlineColor = "5c6370", BackgroundImage = "" },
        },
        ["Cyberpunk"] = {
            16,
            { FontColor = "f9f9f9", MainColor = "262335", AccentColor = "00ff9f", BackgroundColor = "1a1a2e", OutlineColor = "413c5e", BackgroundImage = "" },
        },
        ["Oceanic Next"] = {
            17,
            { FontColor = "d8dee9", MainColor = "1b2b34", AccentColor = "6699cc", BackgroundColor = "16232a", OutlineColor = "343d46", BackgroundImage = "" },
        },
        ["Material"] = {
            18,
            { FontColor = "eeffff", MainColor = "212121", AccentColor = "82aaff", BackgroundColor = "151515", OutlineColor = "424242", BackgroundImage = "" },
        },
        ["Rose Pine"] = {
            19,
            { FontColor = "e0def4", MainColor = "1f1d2e", AccentColor = "eb6f92", BackgroundColor = "191724", OutlineColor = "26233a", BackgroundImage = "" },
        },
        ["Emerald"] = {
            20,
            { FontColor = "e8f5e9", MainColor = "1b2921", AccentColor = "10b981", BackgroundColor = "111c16", OutlineColor = "284033", BackgroundImage = "" },
        },
        ["Crimson"] = {
            21,
            { FontColor = "fde8e8", MainColor = "2b1818", AccentColor = "ef4444", BackgroundColor = "1a0d0d", OutlineColor = "4a2626", BackgroundImage = "" },
        },
        ["Amber Gold"] = {
            22,
            { FontColor = "fef3c7", MainColor = "2c2317", AccentColor = "f59e0b", BackgroundColor = "1c160e", OutlineColor = "4d3c24", BackgroundImage = "" },
        },
        ["Abyss"] = {
            23,
            { FontColor = "d1d5db", MainColor = "161b22", AccentColor = "58a6ff", BackgroundColor = "0d1117", OutlineColor = "30363d", BackgroundImage = "" },
        },
        ["Christmas"] = {
            24,
            { FontColor = "f4f7f2", MainColor = "16261e", AccentColor = "d9383a", BackgroundColor = "0d1712", OutlineColor = "2a4536", BackgroundImage = "" },
        },
        ["Lunar New Year"] = {
            25,
            { FontColor = "fff5dc", MainColor = "281215", AccentColor = "f5b82e", BackgroundColor = "190b0d", OutlineColor = "4d2328", BackgroundImage = "" },
        },
        ["Spring Blossom"] = {
            26,
            { FontColor = "faf3f7", MainColor = "221b26", AccentColor = "f48fb1", BackgroundColor = "161218", OutlineColor = "3d3145", BackgroundImage = "" },
        },
    }
}

function ThemeManager:SetLibrary(Library)
    ThemeManager.Library = Library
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

local function ResolveThemeFont(FontValue: any): (Font?, string?)
    local Library = ThemeManager.Library
    if typeof(FontValue) == "EnumItem" then
        local Ok, Loaded = pcall(Font.fromEnum, FontValue :: any)
        if Ok and Loaded then
            return Loaded, FontValue.Name
        end
    elseif typeof(FontValue) == "string" then
        if Library and Library.Fonts and Library.Fonts[FontValue] then
            return Library.Fonts[FontValue], FontValue
        end

        local OkEnum, EnumItem = pcall(function()
            return Enum.Font[FontValue]
        end)
        if OkEnum and EnumItem then
            local OkFont, Loaded = pcall(Font.fromEnum, EnumItem)
            if OkFont and Loaded then
                return Loaded, FontValue
            end
        end

        local OkName, NamedFont = pcall(Font.fromName, FontValue)
        if OkName and NamedFont then
            return NamedFont, FontValue
        end
    elseif typeof(FontValue) == "Font" then
        return FontValue, nil
    end

    return nil, nil
end

--// Contrast helpers \\--
local function LinearizeChannel(Channel: number): number
    if Channel <= SrgbLinearThreshold then
        return Channel / SrgbLinearDivisor
    end

    return ((Channel + SrgbGammaOffset) / SrgbGammaScale) ^ SrgbGammaExponent
end

local function GetRelativeLuminance(Color: Color3): number
    local R = LinearizeChannel(Color.R)
    local G = LinearizeChannel(Color.G)
    local B = LinearizeChannel(Color.B)

    return LuminanceRedWeight * R + LuminanceGreenWeight * G + LuminanceBlueWeight * B
end

local function GetContrastRatio(ColorA: Color3, ColorB: Color3): number
    local LuminanceA = GetRelativeLuminance(ColorA)
    local LuminanceB = GetRelativeLuminance(ColorB)

    local Lighter = math.max(LuminanceA, LuminanceB)
    local Darker = math.min(LuminanceA, LuminanceB)

    return (Lighter + ContrastRatioOffset) / (Darker + ContrastRatioOffset)
end

function ThemeManager:GetContrastReport(): { Passes: boolean, Ratio: number, PairName: string }
    local Library = ThemeManager.Library
    local Options = Library and Library.Options
    local Scheme = Library and Library.Scheme

    local FontColor = (Options and Options.FontColor and Options.FontColor.Value) or (Scheme and Scheme.FontColor) or Color3.new(1, 1, 1)
    local MainColor = (Options and Options.MainColor and Options.MainColor.Value) or (Scheme and Scheme.MainColor) or Color3.fromRGB(25, 25, 25)
    local BgColor = (Options and Options.BackgroundColor and Options.BackgroundColor.Value) or (Scheme and Scheme.BackgroundColor) or Color3.fromRGB(15, 15, 15)

    local MainRatio = GetContrastRatio(FontColor, MainColor)
    local BgRatio = GetContrastRatio(FontColor, BgColor)

    local WorstRatio, PairName
    if MainRatio <= BgRatio then
        WorstRatio = MainRatio
        PairName = "FontColor / MainColor"
    else
        WorstRatio = BgRatio
        PairName = "FontColor / BackgroundColor"
    end

    return {
        Passes = WorstRatio >= ContrastWarnThreshold,
        Ratio = WorstRatio,
        PairName = PairName,
    }
end

function ThemeManager:UpdateContrastWarning()
    local Label = ThemeManager.ContrastLabel
    local Library = ThemeManager.Library
    if not (Label and Library) then
        return
    end

    local Report = ThemeManager:GetContrastReport()
    ThemeManager.ContrastWasPoor = not Report.Passes

    if Report.Passes then
        Label:SetText(string.format("Contrast check: %.1f:1 (Good)", Report.Ratio))
    else
        Label:SetText(string.format("Contrast warning: %.1f:1 (%s, below %.1f:1)", Report.Ratio, Report.PairName, ContrastWarnThreshold))
    end

    if Label.TextLabel then
        local ColorKey = Report.Passes and "FontColor" or "RedColor"
        if Library.Registry[Label.TextLabel] then
            Library.Registry[Label.TextLabel].TextColor3 = ColorKey
        end
        Label.TextLabel.TextColor3 = Library.Scheme[ColorKey]
    end
end

local function IsValidThemeData(Data: any): boolean
    if typeof(Data) ~= "table" then
        return false
    end

    for _, SchemeIndex in SchemeIndexes do
        if typeof(Data[SchemeIndex]) ~= "string" then
            return false
        end
    end

    return true
end

--// Folder helper \\--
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
    if IsStringEmpty(ThemeManager.Folder) then
        return false
    end

    return string.format("%s/themes", ThemeManager.Folder)
end

local GetCurrentThemesPath = GetFolderPath

local function GetThemePath(ThemeName: string): false | string
    local CurrentThemesPath = GetCurrentThemesPath()
    return if CurrentThemesPath == false then false else string.format("%s/%s.json", CurrentThemesPath, ThemeName)
end

local function DoesThemeExist(ThemeName: string): boolean
    if ThemeName == "Default" or ThemeManager.BuiltInThemes[ThemeName] then
        return true
    end

    if typeof(isfile) ~= "function" then
        return false
    end

    local ThemePath = GetThemePath(ThemeName)
    return if ThemePath == false then false else isfile(ThemePath)
end

local function GetDefaultThemePath(): false | string
    local CurrentThemesPath = GetCurrentThemesPath()
    return if CurrentThemesPath == false then false else string.format("%s/default.txt", CurrentThemesPath)
end

--// Folders \\--
function ThemeManager:GetPaths(): { string }
    local FolderPath = GetFolderPath()
    return if FolderPath == false then {} else SplitPath(FolderPath)
end

function ThemeManager:BuildFolderTree(SkipWhenCreated: boolean?)
    if typeof(isfolder) ~= "function" or typeof(makefolder) ~= "function" then
        return false
    end

    local Paths = ThemeManager:GetPaths()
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

function ThemeManager:CheckFolderTree()
    return ThemeManager:BuildFolderTree(true)
end

function ThemeManager:SetFolder(Folder: string)
    assert(IsValidFolderPath(Folder), "Invalid path provided")

    ThemeManager.Folder = Folder
    ThemeManager:BuildFolderTree()
end

--// Theme Management \\--
function ThemeManager:ReloadCustomThemes()
    if typeof(listfiles) ~= "function" then
        return {}
    end

    local SettingsPath = GetCurrentThemesPath()
    if SettingsPath == false then
        return {}
    end

    local SuccessList, Files = pcall(listfiles, SettingsPath)
    if not (SuccessList and typeof(Files) == "table") then
        if ThemeManager.Library and ThemeManager.Library.Notify then
            ThemeManager.Library:Notify(string.format("Failed to load theme list: %s", tostring(Files)))
        end
        return {}
    end

    local FileNames = {}
    for _, FilePath in Files do
        if not FilePath:lower():match("%.json$") then continue end
        local RawFileName = FilePath:match("(.+)%..+$")
        if not RawFileName then continue end

        local Position = RawFileName:gsub("\\", "/"):find("/[^/]*$")
        local FileName = Position and RawFileName:sub(Position + 1) or RawFileName
        if not FileName or FileName == "default" then continue end

        table.insert(FileNames, FileName)
    end

    table.sort(FileNames)
    return FileNames
end

function ThemeManager:GetCustomTheme(ThemeName: string): any
    if not CanReadFiles() or IsStringEmpty(ThemeName) then
        return nil
    end

    local ThemePath = GetThemePath(ThemeName)
    if ThemePath == false or not isfile(ThemePath) then
        return nil
    end

    local SuccessRead, Content = pcall(readfile, ThemePath)
    if not SuccessRead then
        return nil
    end

    local SuccessDecode, Decoded = pcall(HttpService.JSONDecode, HttpService, Content)
    if not SuccessDecode or typeof(Decoded) ~= "table" then
        return nil
    end

    return Decoded
end

local function BuildCurrentThemeData(): { [string]: any }
    local Library = ThemeManager.Library
    local ThemeData = {
        FontFace = Library.Options.FontFace and Library.Options.FontFace.Value or "Code",
        BackgroundImage = Library.Options.BackgroundImage and Library.Options.BackgroundImage.Value or "",
    }

    for _, SchemeIndex in SchemeIndexes do
        if Library.Options[SchemeIndex] then
            ThemeData[SchemeIndex] = Library.Options[SchemeIndex].Value:ToHex()
        end
    end

    return ThemeData
end

function ThemeManager:SaveJSON(): (string, boolean, string?)
    local ThemeData = BuildCurrentThemeData()

    local SuccessEncode, EncodedData = pcall(HttpService.JSONEncode, HttpService, ThemeData)
    if not SuccessEncode then
        return "", false, "Failed to encode data"
    end

    return EncodedData, true
end

function ThemeManager:SaveCustomTheme(ThemeName: string): any
    if not CanWriteFiles() then
        return false, "Executor missing file write functions"
    end

    if IsStringEmpty(ThemeName) then
        return false, "Invalid theme name provided"
    end

    if string.lower(Trim(ThemeName)) == "default" then
        return false, "Invalid theme name provided"
    end

    local ThemePath = GetThemePath(ThemeName)
    if ThemePath == false then
        return false, "Invalid theme name provided"
    end

    ThemeManager:CheckFolderTree()

    local EncodedData, SuccessEncode, EncodeErrorMessage = ThemeManager:SaveJSON()
    if not SuccessEncode then
        return false, EncodeErrorMessage
    end

    local SuccessWrite, ErrorMessage = pcall(writefile, ThemePath, EncodedData)
    if not SuccessWrite then
        return false, "Failed to write theme file: " .. tostring(ErrorMessage)
    end

    return true
end

function ThemeManager:Delete(ThemeName: string): (boolean, string?)
    if typeof(delfile) ~= "function" or typeof(isfile) ~= "function" then
        return false, "Executor missing file delete functions"
    end

    if IsStringEmpty(ThemeName) then
        return false, "No theme is selected"
    end

    local ThemePath = GetThemePath(ThemeName)
    if ThemePath == false or not isfile(ThemePath) then
        return false, "Theme file does not exist"
    end

    local SuccessDelete, ErrorMessage = pcall(delfile, ThemePath)
    if not SuccessDelete then
        return false, "Failed to delete theme file: " .. tostring(ErrorMessage)
    end

    if ThemeName == ThemeManager.DefaultThemeName then
        ThemeManager:DeleteDefaultTheme()
    end

    return true
end

--// Default Theme \\--
function ThemeManager:GetDefaultTheme(): (string, boolean, string?)
    ThemeManager:CheckFolderTree()

    local DefaultThemePath = GetDefaultThemePath()
    if DefaultThemePath == false or not CanReadFiles() then
        return "none", false, "Invalid path or missing file functions"
    end

    if not isfile(DefaultThemePath) then
        return "none", false, "Default theme is not set"
    end

    local SuccessRead, DefaultThemeName = pcall(readfile, DefaultThemePath)
    if not (SuccessRead and typeof(DefaultThemeName) == "string") then
        return "none", false, tostring(DefaultThemeName)
    end

    DefaultThemeName = Trim(DefaultThemeName)
    local ConfigExists = DoesThemeExist(DefaultThemeName)
    if not ConfigExists then
        return "none", false, "Theme file not found"
    end

    ThemeManager.DefaultThemeName = DefaultThemeName
    return DefaultThemeName, true
end

function ThemeManager:SetDefaultTheme(Theme: any)
    assert(ThemeManager.Library, "Library is not set, call ThemeManager:SetLibrary(Library) first.")
    assert(not ThemeManager.AppliedToTab, "Cannot set default theme after applying ThemeManager to a tab!")

    local Library = ThemeManager.Library
    local DefaultThemeData = ThemeManager.BuiltInThemes["Default"][2]

    if Theme == nil or Theme == "Default" or Theme == ThemeManager.BuiltInThemes["Default"] then
        Theme = DefaultThemeData
    elseif typeof(Theme) == "string" then
        local found = ThemeManager.BuiltInThemes[Theme]
        Theme = found and found[2] or DefaultThemeData
    elseif typeof(Theme) == "table" then
        if Theme[2] and typeof(Theme[2]) == "table" then
            Theme = Theme[2]
        end
    else
        Theme = DefaultThemeData
    end

    local LibraryScheme = {}
    local FinalTheme = {}

    for _, SchemeIndex in SchemeIndexes do
        local IndexData = Theme[SchemeIndex]
        local IndexType = typeof(IndexData)

        if IndexType == "Color3" then
            LibraryScheme[SchemeIndex] = IndexData
            FinalTheme[SchemeIndex] = string.format("#%s", IndexData:ToHex())

        elseif IndexType == "string" then
            local Ok, Color = pcall(Color3.fromHex, IndexData)
            if Ok and typeof(Color) == "Color3" then
                LibraryScheme[SchemeIndex] = Color
                FinalTheme[SchemeIndex] = if IndexData:sub(1, 1) == "#" then IndexData else string.format("#%s", IndexData)
            else
                local Value = DefaultThemeData[SchemeIndex]
                LibraryScheme[SchemeIndex] = Color3.fromHex(Value)
                FinalTheme[SchemeIndex] = Value
            end
        else
            local Value = DefaultThemeData[SchemeIndex]
            LibraryScheme[SchemeIndex] = Color3.fromHex(Value)
            FinalTheme[SchemeIndex] = Value
        end
    end

    local ResolvedFont, FontName = ResolveThemeFont(Theme["FontFace"])
    if ResolvedFont then
        LibraryScheme.Font = ResolvedFont
        FinalTheme.FontFace = FontName or "Code"
    else
        LibraryScheme.Font = Font.fromEnum(Enum.Font.Code)
        FinalTheme.FontFace = "Code"
    end

    LibraryScheme.BackgroundImage = typeof(Theme["BackgroundImage"]) == "string" and Theme["BackgroundImage"] or (Library.Scheme.BackgroundImage or "")
    FinalTheme.BackgroundImage = LibraryScheme.BackgroundImage

    for _, DefaultSchemeColor in { "RedColor", "DestructiveColor", "DarkColor", "WhiteColor" } do
        LibraryScheme[DefaultSchemeColor] = Library.Scheme[DefaultSchemeColor]
    end

    Library.Scheme = LibraryScheme
    ThemeManager.BuiltInThemes["Default"] = { 1, FinalTheme }

    Library:UpdateColorsUsingRegistry()
end

function ThemeManager:SaveDefault(ThemeName: string): (boolean, string?)
    if not CanWriteFiles() then
        return false, "Executor missing file write functions"
    end

    if IsStringEmpty(ThemeName) then
        return false, "No theme is selected"
    end

    ThemeManager:CheckFolderTree()

    local DefaultThemePath = GetDefaultThemePath()
    if DefaultThemePath == false then
        return false, "Invalid path provided"
    end

    if not DoesThemeExist(ThemeName) then
        return false, "Theme does not exist"
    end

    local SuccessWrite, ErrorMessage = pcall(writefile, DefaultThemePath, ThemeName)
    if not SuccessWrite then
        return false, tostring(ErrorMessage)
    end

    ThemeManager.DefaultThemeName = ThemeName
    return true
end

function ThemeManager:LoadDefault()
    local ThemeName, Success, FetchErrorMessage = ThemeManager:GetDefaultTheme()

    if not Success then
        if FetchErrorMessage == "Default theme is not set" or FetchErrorMessage == "Invalid path or missing file functions" then
            ThemeName = "Default"
        else
            ThemeManager.Library:Notify(string.format("Failed to apply default theme: %s", FetchErrorMessage))
            return
        end
    end

    if not ThemeManager:GetCustomTheme(ThemeName) then
        if ThemeManager.Library.Options.ThemeManager_ThemeList then
            ThemeManager.Library.Options.ThemeManager_ThemeList:SetValue(ThemeName)
        end
        ThemeManager:ApplyTheme(ThemeName)
        return
    end

    if ThemeManager.Library.Options.ThemeManager_CustomThemeList then
        ThemeManager.Library.Options.ThemeManager_CustomThemeList:SetValue(ThemeName)
    end

    local SuccessLoad, LoadErrorMessage = ThemeManager:ApplyTheme(ThemeName)
    if not SuccessLoad then
        ThemeManager.Library:Notify(string.format("Failed to apply default theme: %s", LoadErrorMessage))
        return
    end

    ThemeManager.Library:Notify(string.format("Successfully applied default theme %q", ThemeName))
end

function ThemeManager:DeleteDefaultTheme(): (boolean, string?)
    if typeof(delfile) ~= "function" or typeof(isfile) ~= "function" then
        return false, "Executor missing file delete functions"
    end

    ThemeManager:CheckFolderTree()

    local DefaultThemePath = GetDefaultThemePath()
    if DefaultThemePath == false then
        return false, "Invalid path provided"
    end

    if not isfile(DefaultThemePath) then
        return false, "Default theme is not set"
    end

    local SuccessDelete, ErrorMessage = pcall(delfile, DefaultThemePath)
    if not SuccessDelete then
        return false, tostring(ErrorMessage)
    end

    ThemeManager.DefaultThemeName = nil
    return true
end

--// Apply Theme \\--
function ThemeManager:ThemeUpdate()
    local Library = ThemeManager.Library
    if not Library then return end

    for _, SchemeIndex in SchemeIndexes do
        local Element = Library.Options[SchemeIndex]
        if not Element then continue end

        Library.Scheme[SchemeIndex] = Element.Value
    end

    Library:UpdateColorsUsingRegistry()
    ThemeManager:UpdateContrastWarning()
end

function ThemeManager:ApplyThemeData(ThemeData: any): (boolean, string?)
    if typeof(ThemeData) ~= "table" then
        return false, "Invalid theme data"
    end

    local Library = ThemeManager.Library
    if not Library then
        return false, "Library is not set"
    end

    for Index, Value in ThemeData do
        if Index == "VideoLink" then
            continue
        end

        local Element = Library.Options[Index]
        local FinalValue = Value

        if Index == "FontFace" then
            local ResolvedFont, FontName = ResolveThemeFont(Value)
            if not ResolvedFont then continue end
            Library:SetFont(ResolvedFont)
            FinalValue = FontName or Value

        elseif Index == "BackgroundImage" then
            if typeof(Value) ~= "string" then continue end
            Library:SetBackgroundImage(Value)

        elseif table.find(SchemeIndexes, Index) then
            local SuccessColor, Color = pcall(Color3.fromHex, Value)
            if not SuccessColor then continue end

            FinalValue = Color
            Library.Scheme[Index] = FinalValue

        else
            continue
        end

        if Element then
            Element:SetValue(FinalValue)
        end
    end

    ThemeManager:ThemeUpdate()
    return true
end

function ThemeManager:ApplyTheme(ThemeName: string)
    if IsStringEmpty(ThemeName) then
        return false, "No theme is selected"
    end

    local CustomThemeData = ThemeManager:GetCustomTheme(ThemeName)
    local Data = CustomThemeData or ThemeManager.BuiltInThemes[ThemeName]

    if not Data then
        return false, "Theme not found"
    end

    local ThemeData = CustomThemeData or Data[2]
    return ThemeManager:ApplyThemeData(ThemeData)
end

function ThemeManager:LoadJSON(Content: string): (boolean, string?)
    if IsStringEmpty(Content) then
        return false, "No JSON provided"
    end

    local SuccessDecode, Decoded = pcall(HttpService.JSONDecode, HttpService, Content)
    if not SuccessDecode or not IsValidThemeData(Decoded) then
        return false, "Failed to decode theme data"
    end

    return ThemeManager:ApplyThemeData(Decoded)
end

--// GUI \\--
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

    return ThemeManager.Library.Window:AddDialog(Index, {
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

function ThemeManager:CreateThemeManager(Themesbox)
    assert(ThemeManager.Library, "Library is not set, call ThemeManager:SetLibrary(Library) first.")

    local BuiltInThemesNames = {}
    for Name, _ in pairs(ThemeManager.BuiltInThemes) do
        table.insert(BuiltInThemesNames, Name)
    end

    local CustomThemeList, CustomThemeName, ThemeList, FontFace, BackgroundImage, DefaultThemeLabel, ThemeJSONInput
    local function RefreshList()
        if CustomThemeList then
            CustomThemeList:SetValues(ThemeManager:ReloadCustomThemes())
            CustomThemeList:SetValue(nil)
        end

        if ThemeList then
            ThemeList:SetValues(BuiltInThemesNames)
        end
    end

    local function RefreshDefaultThemeLabel()
        local DefaultThemeName = ThemeManager:GetDefaultTheme()

        DefaultThemeLabel:SetText(string.format("Current default theme: %s", DefaultThemeName))
        RefreshList()
    end

    table.sort(BuiltInThemesNames, function(IndexA, IndexB)
        return ThemeManager.BuiltInThemes[IndexA][1] < ThemeManager.BuiltInThemes[IndexB][1]
    end)

    local function CreateColorOption(Text, SchemeIndex)
        Themesbox:AddLabel(Text):AddColorPicker(SchemeIndex, {
            Default = ThemeManager.Library.Scheme[SchemeIndex]
        })

        return ThemeManager.Library.Options[SchemeIndex]
    end

    local BackgroundColor = CreateColorOption("Background color", "BackgroundColor")
    local MainColor = CreateColorOption("Main color", "MainColor")
    local AccentColor = CreateColorOption("Accent color", "AccentColor")
    local OutlineColor = CreateColorOption("Outline color", "OutlineColor")
    local FontColor = CreateColorOption("Font color", "FontColor")

    ThemeManager.ContrastLabel = Themesbox:AddLabel({
        Text = "Contrast check: n/a",
        DoesWrap = true,
    })

    local AvailableFonts = if ThemeManager.Library.GetFontList then ThemeManager.Library:GetFontList() else {}
    if #AvailableFonts == 0 then
        for _, item in ipairs(Enum.Font:GetEnumItems()) do
            if item.Name ~= "Unknown" and item.Name ~= "Legacy" then
                table.insert(AvailableFonts, item.Name)
            end
        end
        table.sort(AvailableFonts)
    end

    Themesbox:AddDropdown("FontFace", {
        Text = "Font Face",
        Default = "Code",
        Searchable = true,
        MaxVisibleDropdownItems = 12,
        Values = AvailableFonts,
        AllowNull = false,
        Multi = false,
    })

    Themesbox:AddInput("BackgroundImage", {
        Text = "Background Image",

        Default = "",
        Finished = true,
        ClearTextOnFocus = false,
        ClearTextOnBlur = false,
    })

    Themesbox:AddDivider()

    Themesbox:AddDropdown("ThemeManager_ThemeList", {
        Text = "Theme list",

        Values = BuiltInThemesNames,
        AllowNull = true,
        Multi = false,
        Searchable = true,

        FormatDisplayValue = function(Value)
            if Value ~= "Default" and Value == ThemeManager.DefaultThemeName then
                return string.format("%s (default)", Value)
            end

            return Value
        end,
        FormatListValue = function(Value)
            if Value ~= "Default" and Value == ThemeManager.DefaultThemeName then
                return string.format("%s (default)", Value)
            end

            return Value
        end
    })

    Themesbox:AddButton("Set default", function()
        local ThemeName = ThemeList.Value
        if IsStringEmpty(ThemeName) then
            ThemeManager.Library:Notify("Please select a theme first.")
            return
        end

        local Success, ErrorMessage = ThemeManager:SaveDefault(ThemeName)
        if not Success then
            ThemeManager.Library:Notify(string.format("Failed to set default theme: %s", tostring(ErrorMessage)))
            return
        end

        ThemeManager.Library:Notify(string.format("Successfully set default theme to %q", ThemeName))
        RefreshDefaultThemeLabel()
    end)

    Themesbox:AddDivider()

    CustomThemeName = Themesbox:AddInput("ThemeManager_CustomThemeName", {
        Text = "Custom theme name"
    })

    local function SaveThemeWithContrastCheck(Name: string, SuccessMessage: string, OnSaved: (() -> nil)?)
        local function DoSave()
            local Success, ErrorMessage = ThemeManager:SaveCustomTheme(Name)
            if not Success then
                ThemeManager.Library:Notify(string.format("Failed to save theme %q: %s", Name, tostring(ErrorMessage)))
                return
            end

            ThemeManager.Library:Notify(string.format(SuccessMessage, Name))
            if OnSaved then OnSaved() end
        end

        local Report = ThemeManager:GetContrastReport()
        if Report.Passes then
            DoSave()
            return
        end

        ShowDialog(
            function(): boolean
                return true
            end,

            "ThemeManager_LowContrastSave",
            "Low contrast theme",
            string.format(
                "This theme has a contrast ratio of %.1f:1 between %s, below the recommended %.1f:1. Text may be hard to read. Save anyway?",
                Report.Ratio, Report.PairName, ContrastWarnThreshold
            ),

            "Save Anyway",
            DoSave
        )
    end

    Themesbox:AddButton("Create", function()
        local Name = CustomThemeName.Value
        if IsStringEmpty(Name) then
            ThemeManager.Library:Notify("Theme name cannot be empty.")
            return
        end

        if string.lower(Trim(Name)) == "default" then
            ThemeManager.Library:Notify("Invalid theme name provided.")
            return
        end

        ShowDialog(
            function()
                return ThemeManager:GetCustomTheme(Name) ~= nil
            end,

            "ThemeManager_CreateTheme",
            "Theme already exists",
            string.format("A custom theme named %q already exists. Overwriting it will replace it with your current colors.", Name),

            "Overwrite",
            function()
                SaveThemeWithContrastCheck(Name, "Successfully created theme %q", RefreshList)
            end
        )
    end)

    Themesbox:AddDivider()

    CustomThemeList = Themesbox:AddDropdown("ThemeManager_CustomThemeList", {
        Text = "Custom themes",

        Values = ThemeManager:ReloadCustomThemes(),
        AllowNull = true,
        Multi = false,
        Searchable = true,

        FormatDisplayValue = function(Value)
            if Value == ThemeManager.DefaultThemeName then
                return string.format("%s (default)", Value)
            end

            return Value
        end,
        FormatListValue = function(Value)
            if Value == ThemeManager.DefaultThemeName then
                return string.format("%s (default)", Value)
            end

            return Value
        end
    })

    local GBT1 = Themesbox:AddButton("Load", function()
        local Name = CustomThemeList.Value
        if IsStringEmpty(Name) then
            ThemeManager.Library:Notify("Please select a theme first.")
            return
        end

        local Success, ErrorMessage = ThemeManager:ApplyTheme(Name)
        if not Success then
            ThemeManager.Library:Notify(string.format("Failed to load theme: %s", tostring(ErrorMessage)))
            return
        end

        ThemeManager.Library:Notify(string.format("Successfully loaded theme %q", Name))
    end)

    GBT1:AddButton("Overwrite", function()
        local Name = CustomThemeList.Value
        if IsStringEmpty(Name) then
            ThemeManager.Library:Notify("Please select a theme first.")
            return
        end

        SaveThemeWithContrastCheck(Name, "Successfully overwrote theme %q")
    end)

    local GBT2 = Themesbox:AddButton("Delete", function()
        local Name = CustomThemeList.Value
        if IsStringEmpty(Name) then
            ThemeManager.Library:Notify("Please select a theme first.")
            return
        end

        ShowDialog(
            function(): boolean
                return true
            end,
            "ThemeManager_DeleteTheme",
            "Delete custom theme",
            string.format("Are you sure you want to delete %q? This cannot be undone.", Name),
            "Delete",
            function()
                local Success, ErrorMessage = ThemeManager:Delete(Name)
                if not Success then
                    ThemeManager.Library:Notify(string.format("Failed to delete theme: %s", tostring(ErrorMessage)))
                    return
                end

                ThemeManager.Library:Notify(string.format("Successfully deleted theme %q", Name))
                RefreshDefaultThemeLabel()
            end
        )
    end)

    GBT2:AddButton("Refresh", RefreshList)

    local GBT3 = Themesbox:AddButton("Set default", function()
        local Name = CustomThemeList.Value
        if IsStringEmpty(Name) then
            ThemeManager.Library:Notify("Please select a theme first.")
            return
        end

        local Success, ErrorMessage = ThemeManager:SaveDefault(Name)
        if not Success then
            ThemeManager.Library:Notify(string.format("Failed to set default theme: %s", tostring(ErrorMessage)))
            return
        end

        ThemeManager.Library:Notify(string.format("Successfully set default theme to %q", Name))
        RefreshDefaultThemeLabel()
    end)

    GBT3:AddButton("Reset default", function()
        ShowDialog(
            function()
                return true
            end,

            "ThemeManager_ResetDefault",
            "Reset default theme",
            "Are you sure you want to clear the default theme? The library will revert to its built-in default on next load.",

            "Reset",
            function()
                local Success, ErrorMessage = ThemeManager:DeleteDefaultTheme()
                if not Success then
                    ThemeManager.Library:Notify(string.format("Failed to reset default theme: %s", tostring(ErrorMessage)))
                    return
                end

                ThemeManager.Library:Notify("Successfully reset default theme.")
                RefreshDefaultThemeLabel()
            end
        )
    end)

    DefaultThemeLabel = Themesbox:AddLabel("Current default theme: ...", true)

    Themesbox:AddDivider()

    ThemeJSONInput = Themesbox:AddInput("ThemeManager_ThemeJSON", {
        Text = "Theme JSON"
    })

    local GBT4 = Themesbox:AddButton("Import theme", function()
        local ThemeJSON = ThemeJSONInput.Value
        if IsStringEmpty(ThemeJSON) then
            ThemeManager.Library:Notify("Theme JSON cannot be empty.")
            return
        end

        ShowDialog(
            function(): boolean
                return true
            end,

            "ThemeManager_ImportTheme",
            "Import theme",
            "Are you sure you want to import this theme? Your current colors will be overwritten.",

            "Import",
            function()
                local Success, ErrorMessage = ThemeManager:LoadJSON(ThemeJSON)
                if not Success then
                    ThemeManager.Library:Notify(string.format("Failed to import theme: %s", tostring(ErrorMessage)))
                    return
                end

                ThemeManager.Library:Notify("Successfully imported theme.")
            end
        )
    end)

    GBT4:AddButton("Export theme", function()
        local EncodedData, Success, ErrorMessage = ThemeManager:SaveJSON()
        if not Success then
            ThemeManager.Library:Notify(ErrorMessage)
            return
        end

        ThemeJSONInput:SetValue(EncodedData)
        local setcb = GetClipboardFunc()
        if setcb then
            pcall(setcb, EncodedData)
            ThemeManager.Library:Notify("Copied theme to your clipboard.")
        else
            ThemeManager.Library:Notify("Exported theme JSON to input box.")
        end
    end)

    CustomThemeList, CustomThemeName, ThemeList, FontFace, BackgroundImage, ThemeJSONInput =
        ThemeManager.Library.Options.ThemeManager_CustomThemeList,
        ThemeManager.Library.Options.ThemeManager_CustomThemeName,
        ThemeManager.Library.Options.ThemeManager_ThemeList,
        ThemeManager.Library.Options.FontFace,
        ThemeManager.Library.Options.BackgroundImage,
        ThemeManager.Library.Options.ThemeManager_ThemeJSON

    ThemeList:OnChanged(function()
        ThemeManager:ApplyTheme(ThemeList.Value)
    end)

    local function UpdateTheme()
        ThemeManager:ThemeUpdate()
    end

    BackgroundColor:OnChanged(UpdateTheme)
    MainColor:OnChanged(UpdateTheme)
    AccentColor:OnChanged(UpdateTheme)
    OutlineColor:OnChanged(UpdateTheme)
    FontColor:OnChanged(UpdateTheme)
    FontFace:OnChanged(function(Value) ThemeManager.Library:SetFont(Value) end)
    BackgroundImage:OnChanged(function(Value) ThemeManager.Library:SetBackgroundImage(Value) end)

    ThemeManager:LoadDefault()
    ThemeManager:UpdateContrastWarning()
    ThemeManager.AppliedToTab = true
    RefreshDefaultThemeLabel()

    return Themesbox
end

function ThemeManager:CreateGroupBox(Tab: any, IconName: string)
    return Tab:AddGroupbox({
        Side = "Left",
        Name = "Themes",
        IconName = IconName or "paintbrush",
    })
end

function ThemeManager:ApplyToTab(Tab: any, IconName: string)
    local Groupbox = ThemeManager:CreateGroupBox(Tab, IconName)
    return ThemeManager:CreateThemeManager(Groupbox)
end

function ThemeManager:ApplyToGroupbox(Groupbox: any)
    return ThemeManager:CreateThemeManager(Groupbox)
end

local GlobalEnv = (typeof(getgenv) == "function" and getgenv()) or _G
GlobalEnv.ObsidianThemeManager = ThemeManager
return ThemeManager
