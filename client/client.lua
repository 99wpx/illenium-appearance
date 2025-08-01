local QBCore = exports['qb-core']:GetCoreObject()

local client = client
local reloadSkinTimer = GetGameTimer()

local function LoadPlayerUniform(reset)
    if reset then
        TriggerServerEvent("illenium-appearance:server:syncUniform", nil)
        return
    end
    lib.callback("illenium-appearance:server:getUniform", false, function(uniformData)
        if not uniformData then
            return
        end
        if Config.BossManagedOutfits then
            local result = lib.callback.await("illenium-appearance:server:getManagementOutfits", false, uniformData.type, Framework.GetGender())
            local uniform = nil
            for i = 1, #result, 1 do
                if result[i].name == uniformData.name then
                    uniform = {
                        type = uniformData.type,
                        name = result[i].name,
                        model = result[i].model,
                        components = result[i].components,
                        props = result[i].props,
                        disableSave = true,
                    }
                    break
                end
            end

            if not uniform then
                TriggerServerEvent("illenium-appearance:server:syncUniform", nil) -- Uniform doesn't exist anymore
                return
            end

            TriggerEvent("illenium-appearance:client:changeOutfit", uniform)
        else
            local outfits = Config.Outfits[uniformData.jobName][uniformData.gender]
            local uniform = nil
            for i = 1, #outfits, 1 do
                if outfits[i].name == uniformData.label then
                    uniform = outfits[i]
                    break
                end
            end

            if not uniform then
                TriggerServerEvent("illenium-appearance:server:syncUniform", nil) -- Uniform doesn't exist anymore
                return
            end

            uniform.jobName = uniformData.jobName
            uniform.gender = uniformData.gender

            TriggerEvent("illenium-appearance:client:loadJobOutfit", uniform)
        end
    end)
end

function InitAppearance()
    Framework.UpdatePlayerData()
    lib.callback("illenium-appearance:server:getAppearance", false, function(appearance)
        if not appearance then
            return
        end

        client.setPlayerAppearance(appearance)
        if Config.PersistUniforms then
            LoadPlayerUniform()
        end
    end)
    ResetBlips()
    if Config.BossManagedOutfits then
        Management.AddItems()
    end
    RestorePlayerStats()
end

AddEventHandler("onResourceStart", function(resource)
    if resource == GetCurrentResourceName() then
        InitAppearance()
    end
end)

local function getNewCharacterConfig()
    local config = GetDefaultConfig()
    config.enableExit   = false

    config.ped          = Config.NewCharacterSections.Ped
    config.headBlend    = Config.NewCharacterSections.HeadBlend
    config.faceFeatures = Config.NewCharacterSections.FaceFeatures
    config.headOverlays = Config.NewCharacterSections.HeadOverlays
    config.components   = Config.NewCharacterSections.Components
    config.props        = Config.NewCharacterSections.Props
    config.tattoos      = not Config.RCoreTattoosCompatibility and Config.NewCharacterSections.Tattoos

    return config
end

function SetInitialClothes(initial)
    client.setPlayerModel(initial.Model)
    -- Fix for tattoo's appearing when creating a new character
    local ped = cache.ped
    client.setPedTattoos(ped, {})
    client.setPedComponents(ped, initial.Components)
    client.setPedProps(ped, initial.Props)
    client.setPedHair(ped, initial.Hair, {})
    ClearPedDecorations(ped)
end

function InitializeCharacter(gender, onSubmit, onCancel)
    SetInitialClothes(Config.InitialPlayerClothes[gender])
    local config = getNewCharacterConfig()
    TriggerServerEvent("illenium-appearance:server:ChangeRoutingBucket")
    client.startPlayerCustomization(function(appearance)
        if (appearance) then
            TriggerServerEvent("illenium-appearance:server:saveAppearance", appearance)
            if onSubmit then
                onSubmit()
            end
        elseif onCancel then
            onCancel()
        end
        Framework.CachePed()
        TriggerServerEvent("illenium-appearance:server:ResetRoutingBucket")
    end, config)
end

function OpenShop(config, isPedMenu, shopType)
    lib.callback("illenium-appearance:server:hasMoney", false, function(hasMoney, money)
        if not hasMoney and not isPedMenu then
            QBCore.Functions.Notify("You don't have enough cash. You need $" .. money, "error")
            return
        end        

        client.startPlayerCustomization(function(appearance)
            if appearance then
                if not isPedMenu then
                    TriggerServerEvent("illenium-appearance:server:chargeCustomer", shopType)
                end
                TriggerServerEvent("illenium-appearance:server:saveAppearance", appearance)
            else
                QBCore.Functions.Notify("Customization canceled.", "inform")
            end

            Framework.CachePed()
        end, config)
    end, shopType)
end


local function OpenClothingShop(isPedMenu)
    local config = GetDefaultConfig()
    config.components = true
    config.props = true

    if isPedMenu then
        config.ped = true
        config.headBlend = true
        config.faceFeatures = true
        config.headOverlays = true
        config.tattoos = not Config.RCoreTattoosCompatibility and true
    end
    OpenShop(config, isPedMenu, "clothing")
end

RegisterNetEvent("illenium-appearance:client:openClothingShop", OpenClothingShop)


RegisterNetEvent("illenium-appearance:client:importOutfitCode", function()
    local input = exports['qb-input']:ShowInput({
        header = _L("outfits.import.title"),
        submitText = "Import",
        inputs = {
            {
                type = "text",
                name = "outfitname",
                text = _L("outfits.import.name.label"),
                placeholder = _L("outfits.import.name.placeholder"),
                default = _L("outfits.import.name.default"),
                required = true
            },
            {
                type = "text",
                name = "outfitcode",
                text = _L("outfits.import.code.label"),
                placeholder = "XXXXXXXXXXXX",
                required = true
            }
        }
    })

    if not input or not input.outfitname or not input.outfitcode then
        return
    end

    local outfitName = input.outfitname
    local outfitCode = input.outfitcode
    if outfitCode ~= nil then
        Wait(500)
        lib.callback("illenium-appearance:server:importOutfitCode", false, function(success)
            if success then
                QBCore.Functions.Notify(_L("outfits.import.success.description"), 'success')
            else
                QBCore.Functions.Notify(_L("outfits.import.failure.description"), 'error')
            end
        end, outfitName, outfitCode)
    end
end)

RegisterNetEvent("illenium-appearance:client:generateOutfitCode", function(id)
    lib.callback("illenium-appearance:server:generateOutfitCode", false, function(code)
        if not code then
            QBCore.Functions.Notify(_L("outfits.generate.failure.description"), 'error')
            return
        end
        lib.setClipboard(code)
        exports['qb-input']:ShowInput({
            header = _L("outfits.generate.success.title"),
            submitText = "OK",
            inputs = {
                {
                    type = "text",
                    name = "outfitcode",
                    text = _L("outfits.generate.success.description"),
                    default = code,
                    disabled = true
                }
            }
        })
    end, id)
end)
RegisterNetEvent("illenium-appearance:client:saveOutfit", function()
    local input = exports['qb-input']:ShowInput({
        header = _L("outfits.save.title"),
        submitText = "Save",
        inputs = {
            {
                type = "text",
                name = "outfitname",
                text = _L("outfits.save.name.label"),
                placeholder = _L("outfits.save.name.placeholder"),
                required = true
            }
        }
    })

    if not input or not input.outfitname or input.outfitname == "" then
        return
    end

    local outfitName = input.outfitname
    Wait(500)
    lib.callback("illenium-appearance:server:getOutfits", false, function(outfits)
        local outfitExists = false
        for i = 1, #outfits, 1 do
            if outfits[i].name:lower() == outfitName:lower() then
                outfitExists = true
                break
            end
        end

        if outfitExists then
            QBCore.Functions.Notify(_L("outfits.save.failure.description"), 'error')
            return
        end

        local pedModel = client.getPedModel(cache.ped)
        local pedComponents = client.getPedComponents(cache.ped)
        local pedProps = client.getPedProps(cache.ped)

        TriggerServerEvent("illenium-appearance:server:saveOutfit", outfitName, pedModel, pedComponents, pedProps)
    end)
end)

RegisterNetEvent('illenium-appearance:client:updateOutfit', function(outfitID)
    if not outfitID then return end

    lib.callback("illenium-appearance:server:getOutfits", false, function(outfits)
        local outfitExists = false
        for i = 1, #outfits, 1 do
            if outfits[i].id == outfitID then
                outfitExists = true
                break
            end
        end

        if not outfitExists then
            TriggerClientEvent('QBCore:Notify', source, _L("outfits.update.failure.description"), 'error')
            return
        end

        local pedModel = client.getPedModel(cache.ped)
        local pedComponents = client.getPedComponents(cache.ped)
        local pedProps = client.getPedProps(cache.ped)

        TriggerServerEvent("illenium-appearance:server:updateOutfit", outfitID, pedModel, pedComponents, pedProps)
    end)
end)

local function RegisterChangeOutfitMenu(id, parent, outfits, mType)
    local changeOutfitMenu = {
        id = id,
        title = _L("outfits.change.title"),
        menu = parent,
        options = {}
    }
    for i = 1, #outfits, 1 do
        changeOutfitMenu.options[#changeOutfitMenu.options + 1] = {
            title = outfits[i].name,
            description = outfits[i].model,
            event = "illenium-appearance:client:changeOutfit",
            args = {
                type = mType,
                name = outfits[i].name,
                model = outfits[i].model,
                components = outfits[i].components,
                props = outfits[i].props,
                disableSave = mType and true or false
            }
        }
    end

    table.sort(changeOutfitMenu.options, function(a, b)
        return a.title < b.title
    end)

    lib.registerContext(changeOutfitMenu)
end

local function RegisterUpdateOutfitMenu(id, parent, outfits)
    local updateOutfitMenu = {
        id = id,
        title = _L("outfits.update.title"),
        menu = parent,
        options = {}
    }
    for i = 1, #outfits, 1 do
        updateOutfitMenu.options[#updateOutfitMenu.options + 1] = {
            title = outfits[i].name,
            description = outfits[i].model,
            event = "illenium-appearance:client:updateOutfit",
            args = outfits[i].id
        }
    end

    table.sort(updateOutfitMenu.options, function(a, b)
        return a.title < b.title
    end)

    lib.registerContext(updateOutfitMenu)
end

local function RegisterGenerateOutfitCodeMenu(id, parent, outfits)
    local generateOutfitCodeMenu = {
        id = id,
        title = _L("outfits.generate.title"),
        menu = parent,
        options = {}
    }
    for i = 1, #outfits, 1 do
        generateOutfitCodeMenu.options[#generateOutfitCodeMenu.options + 1] = {
            title = outfits[i].name,
            description = outfits[i].model,
            event = "illenium-appearance:client:generateOutfitCode",
            args = outfits[i].id
        }
    end

    lib.registerContext(generateOutfitCodeMenu)
end

local function RegisterDeleteOutfitMenu(id, parent, outfits, deleteEvent)
    local deleteOutfitMenu = {
        id = id,
        title = _L("outfits.delete.title"),
        menu = parent,
        options = {}
    }

    table.sort(outfits, function(a, b)
        return a.name < b.name
    end)

    for i = 1, #outfits, 1 do
        deleteOutfitMenu.options[#deleteOutfitMenu.options + 1] = {
            title = string.format(_L("outfits.delete.item.title"), outfits[i].name),
            description = string.format(_L("outfits.delete.item.description"), outfits[i].model, (outfits[i].gender and (" - Gender: " .. outfits[i].gender) or "")),
            event = deleteEvent,
            args = outfits[i].id
        }
    end

    lib.registerContext(deleteOutfitMenu)
end

RegisterNetEvent("illenium-appearance:client:OutfitManagementMenu", function(args)
    local outfits = lib.callback.await("illenium-appearance:server:getManagementOutfits", false, args.type, Framework.GetGender())
    local managementMenuID = "illenium_appearance_outfit_management_menu"
    local changeManagementOutfitMenuID = "illenium_appearance_change_management_outfit_menu"
    local deleteManagementOutfitMenuID = "illenium_appearance_delete_management_outfit_menu"

    RegisterChangeOutfitMenu(changeManagementOutfitMenuID, managementMenuID, outfits, args.type)
    RegisterDeleteOutfitMenu(deleteManagementOutfitMenuID, managementMenuID, outfits, "illenium-appearance:client:DeleteManagementOutfit")
    local managementMenu = {
        id = managementMenuID,
        title = string.format(_L("outfits.manage.title"), args.type),
        options = {
            {
                title = _L("outfits.change.title"),
                description = string.format(_L("outfits.change.description"), args.type),
                menu = changeManagementOutfitMenuID,
            },
            {
                title = _L("outfits.save.menuTitle"),
                description = string.format(_L("outfits.save.menuDescription"), args.type),
                event = "illenium-appearance:client:SaveManagementOutfit",
                args = args.type
            },
            {
                title = _L("outfits.delete.title"),
                description = string.format(_L("outfits.delete.description"), args.type),
                menu = deleteManagementOutfitMenuID,
            }
        }
    }

    Management.AddBackMenuItem(managementMenu, args)

    lib.registerContext(managementMenu)
    lib.showContext(managementMenuID)
end)

RegisterNetEvent("illenium-appearance:client:SaveManagementOutfit", function(mType)
    local outfitData = {
        Type = mType,
        Model = client.getPedModel(cache.ped),
        Components = client.getPedComponents(cache.ped),
        Props = client.getPedProps(cache.ped)
    }

    local rankValues

    if mType == "Job" then
        outfitData.JobName = client.job.name
        rankValues = Framework.GetRankInputValues("job")

    else
        outfitData.JobName = client.gang.name
        rankValues = Framework.GetRankInputValues("gang")
    end

    local dialogResponse = lib.inputDialog(_L("outfits.save.managementTitle"), {
            {
                label = _L("outfits.save.name.label"),
                type = "input",
                required = true
            },
            {
                label = _L("outfits.save.gender.label"),
                type = "select",
                options = {
                    {
                        label = _L("outfits.save.gender.male"), value = "male"
                    },
                    {
                        label = _L("outfits.save.gender.female"), value = "female"
                    }
                },
                default = "male",
            },
            {
                label = _L("outfits.save.rank.label"),
                type = "select",
                options = rankValues,
                default = "0"
            }
        })

    if not dialogResponse then
        return
    end


    outfitData.Name = dialogResponse[1]
    outfitData.Gender = dialogResponse[2]
    outfitData.MinRank = tonumber(dialogResponse[3])

    TriggerServerEvent("illenium-appearance:server:saveManagementOutfit", outfitData)

end)

local function RegisterWorkOutfitsListMenu(id, parent, menuData)
    local menu = {
        id = id,
        menu = parent,
        title = _L("jobOutfits.title"),
        options = {}
    }
    local event = "illenium-appearance:client:loadJobOutfit"
    if Config.BossManagedOutfits then
        event = "illenium-appearance:client:changeOutfit"
    end
    if menuData then
        for _, v in pairs(menuData) do
            menu.options[#menu.options + 1] = {
                title = v.name,
                event = event,
                args = v
            }
        end
    end
    lib.registerContext(menu)
end
-- QB-MENU: Helper to open a qb-menu
-- Fungsi untuk menampilkan kembali interaction sesuai currentZone


-- Fungsi membuka QBMenu dan menyembunyikan interaction saat buka
local function OpenQBMenu(title, menuData)

    exports['qb-menu']:openMenu({
        {
            header = title,
            isMenuHeader = true
        },
        table.unpack(menuData)
    })
end

-- QB-MENU: Main menu
function OpenMenu(isPedMenu, menuType, menuData)
    local menuItems = {}
    local outfits = lib.callback.await("illenium-appearance:server:getOutfits", false)

    if menuType == "default" then
        local header = string.format(_L("clothing.title"), Config.ClothingCost)
        if isPedMenu then header = _L("clothing.titleNoPrice") end

        table.insert(menuItems, {
            header = header,
            txt = _L("clothing.options.description"),
            params = {
                event = "illenium-appearance:client:openClothingShop",
                args = isPedMenu
            }
        })
        table.insert(menuItems, {
            header = _L("outfits.change.title"),
            txt = _L("outfits.change.pDescription"),
            params = { event = "illenium-appearance:client:ChangeOutfitMenuQB" }
        })
        table.insert(menuItems, {
            header = _L("outfits.update.title"),
            txt = _L("outfits.update.description"),
            params = { event = "illenium-appearance:client:UpdateOutfitMenuQB" }
        })
        table.insert(menuItems, {
            header = _L("outfits.save.menuTitle"),
            txt = _L("outfits.save.description"),
            params = { event = "illenium-appearance:client:saveOutfit" }
        })
        table.insert(menuItems, {
            header = _L("outfits.generate.title"),
            txt = _L("outfits.generate.description"),
            params = { event = "illenium-appearance:client:GenerateOutfitCodeMenuQB" }
        })
        table.insert(menuItems, {
            header = _L("outfits.delete.title"),
            txt = _L("outfits.delete.mDescription"),
            params = { event = "illenium-appearance:client:DeleteOutfitMenuQB" }
        })
        table.insert(menuItems, {
            header = _L("outfits.import.menuTitle"),
            txt = _L("outfits.import.description"),
            params = { event = "illenium-appearance:client:importOutfitCode" }
        })
    elseif menuType == "outfit" then
        -- Tambahkan menu outfit jika dibutuhkan
    elseif menuType == "job-outfit" then
        table.insert(menuItems, {
            header = _L("clothing.outfits.civilian.title"),
            txt = _L("clothing.outfits.civilian.description"),
            params = { event = "illenium-appearance:client:reloadSkin", args = true }
        })
        table.insert(menuItems, {
            header = _L("jobOutfits.title"),
            txt = _L("jobOutfits.description"),
            params = { event = "illenium-appearance:client:WorkOutfitsMenuQB", args = menuData }
        })
    end

    OpenQBMenu(_L("clothing.options.title"), menuItems)
end

-- Event pemicu menu dari luar
RegisterNetEvent("illenium-appearance:client:openClothingShopMenu", function(isPedMenu)
    if type(isPedMenu) == "table" then isPedMenu = false end
    OpenMenu(isPedMenu, "default")
end)




-- QB-MENU: Change Outfit Menu
RegisterNetEvent("illenium-appearance:client:ChangeOutfitMenuQB", function()
    local outfits = lib.callback.await("illenium-appearance:server:getOutfits", false)
    local menuItems = {}
    for _, v in ipairs(outfits) do
        table.insert(menuItems, {
            header = v.name,
            txt = v.model,
            params = {
                event = "illenium-appearance:client:changeOutfit",
                args = {
                    name = v.name,
                    model = v.model,
                    components = v.components,
                    props = v.props
                }
            }
        })
    end
    OpenQBMenu(_L("outfits.change.title"), menuItems)
end)

-- QB-MENU: Update Outfit Menu
RegisterNetEvent("illenium-appearance:client:UpdateOutfitMenuQB", function()
    local outfits = lib.callback.await("illenium-appearance:server:getOutfits", false)
    local menuItems = {}
    for _, v in ipairs(outfits) do
        table.insert(menuItems, {
            header = v.name,
            txt = v.model,
            params = {
                event = "illenium-appearance:client:updateOutfit",
                args = v.id
            }
        })
    end
    OpenQBMenu(_L("outfits.update.title"), menuItems)
end)

-- QB-MENU: Delete Outfit Menu
RegisterNetEvent("illenium-appearance:client:DeleteOutfitMenuQB", function()
    local outfits = lib.callback.await("illenium-appearance:server:getOutfits", false)
    local menuItems = {}
    for _, v in ipairs(outfits) do
        table.insert(menuItems, {
            header = string.format(_L("outfits.delete.item.title"), v.name),
            txt = string.format(_L("outfits.delete.item.description"), v.model, (v.gender and (" - Gender: " .. v.gender) or "")),
            params = {
                event = "illenium-appearance:client:deleteOutfit",
                args = v.id
            }
        })
    end
    OpenQBMenu(_L("outfits.delete.title"), menuItems)
end)

-- QB-MENU: Generate Outfit Code Menu
RegisterNetEvent("illenium-appearance:client:GenerateOutfitCodeMenuQB", function()
    local outfits = lib.callback.await("illenium-appearance:server:getOutfits", false)
    local menuItems = {}
    for _, v in ipairs(outfits) do
        table.insert(menuItems, {
            header = v.name,
            txt = v.model,
            params = {
                event = "illenium-appearance:client:generateOutfitCode",
                args = v.id
            }
        })
    end
    OpenQBMenu(_L("outfits.generate.title"), menuItems)
end)

-- QB-MENU: Work Outfits Menu
RegisterNetEvent("illenium-appearance:client:WorkOutfitsMenuQB", function(menuData)
    local menuItems = {}
    local event = "illenium-appearance:client:loadJobOutfit"
    if Config.BossManagedOutfits then event = "illenium-appearance:client:changeOutfit" end
    for _, v in pairs(menuData) do
        table.insert(menuItems, {
            header = v.name,
            params = { event = event, args = v }
        })
    end
    OpenQBMenu(_L("jobOutfits.title"), menuItems)
end)

RegisterNetEvent("illenium-appearance:client:OpenBarberShop", OpenBarberShop)
RegisterNetEvent("illenium-appearance:client:OpenTattooShop", OpenTattooShop)
RegisterNetEvent("illenium-appearance:client:OpenSurgeonShop", OpenSurgeonShop)

RegisterNetEvent("illenium-appearance:client:changeOutfit", function(data)
    local pedModel = client.getPedModel(cache.ped)
    local appearanceDB
    if pedModel ~= data.model then
        local p = promise.new()
        lib.callback("illenium-appearance:server:getAppearance", false, function(appearance)
            BackupPlayerStats()
            if appearance then
                client.setPlayerAppearance(appearance)
                RestorePlayerStats()
            else
                QBCore.Functions.Notify(_L("outfits.change.failure.description"), 'error')
            end
            p:resolve(appearance)
        end, data.model)
        appearanceDB = Citizen.Await(p)
    else
        appearanceDB = client.getPedAppearance(cache.ped)
    end
    if appearanceDB then
        client.setPedComponents(cache.ped, data.components)
        client.setPedProps(cache.ped, data.props)
        client.setPedHair(cache.ped, appearanceDB.hair, appearanceDB.tattoos)
        if data.disableSave then
            TriggerServerEvent("illenium-appearance:server:syncUniform", {
                type = data.type,
                name = data.name
            })
        else
            local appearance = client.getPedAppearance(cache.ped)
            TriggerServerEvent("illenium-appearance:server:saveAppearance", appearance)
        end
        Framework.CachePed()
    end
end)

RegisterNetEvent("illenium-appearance:client:DeleteManagementOutfit", function(id)
    TriggerServerEvent("illenium-appearance:server:deleteManagementOutfit", id)
    QBCore.Functions.Notify(_L("outfits.delete.management.success.description"), 'success')
end)

RegisterNetEvent("illenium-appearance:client:deleteOutfit", function(id)
    TriggerServerEvent("illenium-appearance:server:deleteOutfit", id)
    QBCore.Functions.Notify(_L("outfits.delete.success.description"), 'success')
end)

RegisterNetEvent("illenium-appearance:client:openJobOutfitsMenu", function(outfitsToShow)
    OpenMenu(nil, "job-outfit", outfitsToShow)
end)

local function InCooldown()
    return (GetGameTimer() - reloadSkinTimer) < Config.ReloadSkinCooldown
end

RegisterNetEvent("illenium-appearance:client:reloadSkin", function(bypassChecks)
    if not bypassChecks and InCooldown() or Framework.CheckPlayerMeta() or cache.vehicle or IsPedFalling(cache.ped) then
        QBCore.Functions.Notify(_L("commands.reloadskin.failure.description"), 'error')
        return
    end
    reloadSkinTimer = GetGameTimer()
    BackupPlayerStats()
    lib.callback("illenium-appearance:server:getAppearance", false, function(appearance)
        if not appearance then return end
        client.setPlayerAppearance(appearance)
        if Config.PersistUniforms then
            LoadPlayerUniform(bypassChecks)
        end
        RestorePlayerStats()
    end)
end)

RegisterNetEvent("illenium-appearance:client:ClearStuckProps", function()
    if InCooldown() or Framework.CheckPlayerMeta() then
        QBCore.Functions.Notify(_L("commands.clearstuckprops.failure.description"), 'error')
        return
    end
    reloadSkinTimer = GetGameTimer()
    for _, v in pairs(GetGamePool("CObject")) do
        if IsEntityAttachedToEntity(cache.ped, v) then
            SetEntityAsMissionEntity(v, true, true)
            DeleteObject(v)
            DeleteEntity(v)
        end
    end
end)