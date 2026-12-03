

function ammoMakerGetAmmoTypeActive(ammoItemType)

    local typeActive = false;

    for i=1, #ammoMakerAmmoTypes[ammoItemType].modIds do

        if ammoMakerCompatibleMods[ammoMakerAmmoTypes[ammoItemType].modIds[i]] == true then

            typeActive = true;

        end

    end

    return typeActive

end

function ammoMakerGetAmmoTypeIndexActive(ammoItemType)

    local activeIndex = 1;

    for i=1, #ammoMakerAmmoTypes[ammoItemType].modIds do

        if ammoMakerCompatibleMods[ammoMakerAmmoTypes[ammoItemType].modIds[i]] == true then

            activeIndex = i;

        end

    end

    return activeIndex

end

function ammoMakerGetAmmoData(ammoItemType)

    return ammoMakerAmmoData[ammoMakerAmmoTypes[ammoItemType].ammoTypes[ammoMakerGetAmmoTypeIndexActive(ammoItemType)]]

end

function ammoMakerGetDropExtraDataItemType(dropExtraData, weaponType)

    if dropExtraData[weaponType] then

        for i=1, #dropExtraData[weaponType].itemMod do

            if ammoMakerCompatibleMods[dropExtraData[weaponType].itemMod[i]] == true then

                return dropExtraData[weaponType].itemType[i]

            end

        end

    end

    return nil

end

function ammoMakerGetDropExtraDataItemTypes()

    local dropExtraDataItemTypes = {};

    for _, ammoData in pairs(ammoMakerAmmoData) do

        local extraData = ammoData.dropExtraData;

        if extraData then

            for _, dropData in pairs(extraData) do

                if dropData.itemType then

                    for _, typeData in ipairs(dropData.itemType) do

                        dropExtraDataItemTypes[typeData] = true;

                    end
                
                end

            end

        end

    end

    return dropExtraDataItemTypes

end