function Initialize()
end

local function AreFoldersHidden()
    local resPath = SKIN:GetVariable("@")
    if not resPath or resPath == "" then return false end
    local f = io.open(resPath .. "Data.json", "r")
    if not f then return false end
    local content = f:read("*a") or ""
    f:close()
    return content:match('"foldersHidden"%s*:%s*true') ~= nil
end

function LoadFolders()
    if AreFoldersHidden() then
        return
    end

    local configName = SKIN:GetVariable("CURRENTCONFIG")
    local skinsPath = SKIN:GetVariable("SKINSPATH")
    if configName == nil or configName == "" or skinsPath == nil or skinsPath == "" then
        return
    end

    configName = configName:gsub("[\\/]+$", "")
    if skinsPath:sub(-1) ~= "\\" and skinsPath:sub(-1) ~= "/" then
        skinsPath = skinsPath .. "\\"
    end

    local root = skinsPath .. configName .. "\\Folders"
    local folders = io.popen('cmd /d /c dir "' .. root .. '" /ad /b /on 2>nul')
    if folders == nil then
        return
    end

    for rawName in folders:lines() do
        local folderName = (rawName or ""):gsub("[\r\n]+$", "")
        if folderName ~= "" and folderName ~= "." and folderName ~= ".." then
            local ini = io.open(root .. "\\" .. folderName .. "\\Folder.ini", "r")
            if ini ~= nil then
                ini:close()
                SKIN:Bang('!ActivateConfig "' .. configName .. '\\Folders\\' .. folderName .. '" "Folder.ini"')
            end
        end
    end

    folders:close()
end
