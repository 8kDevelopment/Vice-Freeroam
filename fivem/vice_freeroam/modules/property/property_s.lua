-- Vice Freeroam: modified from StreetKings by 919DESIGN & Envi-Scripts (Apache-2.0). See NOTICE.
---@param document VFSaveDocument
---@return table<string, boolean>
local function getOwnedLookup(document)
    return document.properties.owned
end

---@param document VFSaveDocument
---@return string[]
local function buildOwnedPropertyIds(document)
    local ownedPropertyIds = {}

    for propertyId, owned in pairs(getOwnedLookup(document)) do
        if owned then
            ownedPropertyIds[#ownedPropertyIds + 1] = propertyId
        end
    end

    table.sort(ownedPropertyIds)
    return ownedPropertyIds
end

---@param entry VFPropertyEntry
---@param ownedLookup table<string, boolean>
---@param cash integer
---@return table
local function buildListingDto(entry, ownedLookup, cash)
    local owned = ownedLookup[entry.id] == true

    return {
        id = entry.id,
        name = entry.name,
        building = entry.building,
        description = entry.description,
        category = entry.category,
        purchasePrice = entry.purchasePrice,
        warpPrice = VFProperty.WARP_PRICE,
        owned = owned,
        canAfford = cash >= entry.purchasePrice,
        canAffordWarp = cash >= VFProperty.WARP_PRICE,
        mapLabel = entry.mapLabel,
        exterior = {
            x = entry.exterior.x,
            y = entry.exterior.y,
            z = entry.exterior.z,
        },
    }
end

---@param document VFSaveDocument
---@param focusedPropertyId string|nil
---@return table
local function buildPhoneState(document, focusedPropertyId)
    local cash = document.economy.cash
    local ownedLookup = getOwnedLookup(document)
    local listings = {}

    for _, entry in ipairs(VFProperty.getAll()) do
        listings[#listings + 1] = buildListingDto(entry, ownedLookup, cash)
    end

    return {
        properties = listings,
        ownedPropertyIds = buildOwnedPropertyIds(document),
        focusedPropertyId = focusedPropertyId,
        cash = cash,
        warpPrice = VFProperty.WARP_PRICE,
    }
end

---@param source integer
---@return VFSaveDocument
local function requireDocument(source)
    return assert(VFSaves.getDocument(source), 'vice_freeroam: missing active property document')
end

lib.callback.register('vice_freeroam:property:getFreeroamState', function(source)
    local document = requireDocument(source)
    return {
        ownedPropertyIds = buildOwnedPropertyIds(document),
    }
end)

lib.callback.register('vice_freeroam:property:getPhoneListings', function(source, focusedPropertyId)
    local document = requireDocument(source)
    return buildPhoneState(document, focusedPropertyId)
end)

lib.callback.register('vice_freeroam:property:purchase', function(source, propertyId)
    local document = requireDocument(source)
    local entry = VFProperty.getById(propertyId)

    if not entry then
        return {
            ok = false,
            reason = 'not_found',
            phoneState = buildPhoneState(document, propertyId),
        }
    end

    if document.properties.owned[propertyId] then
        return {
            ok = false,
            reason = 'already_owned',
            phoneState = buildPhoneState(document, propertyId),
        }
    end

    if document.economy.cash < entry.purchasePrice then
        return {
            ok = false,
            reason = 'insufficient_funds',
            phoneState = buildPhoneState(document, propertyId),
        }
    end

    document.economy.cash = document.economy.cash - entry.purchasePrice
    document.properties.owned[propertyId] = true

    if not VFSaves.persist(source) then
        document.economy.cash = document.economy.cash + entry.purchasePrice
        document.properties.owned[propertyId] = nil
        return {
            ok = false,
            reason = 'save_failed',
            phoneState = buildPhoneState(document, propertyId),
        }
    end

    VFStats.increment(source, 'totalCashSpent', entry.purchasePrice)

    return {
        ok = true,
        propertyId = propertyId,
        phoneState = buildPhoneState(document, propertyId),
    }
end)

lib.callback.register('vice_freeroam:property:requestWarp', function(source, propertyId)
    local document = requireDocument(source)
    local entry = VFProperty.getById(propertyId)

    if not entry then
        return { ok = false, reason = 'not_found' }
    end

    if not document.properties.owned[propertyId] then
        return { ok = false, reason = 'not_owned' }
    end

    if document.economy.cash < VFProperty.WARP_PRICE then
        return {
            ok = false,
            reason = 'insufficient_funds',
            cash = document.economy.cash,
            price = VFProperty.WARP_PRICE,
        }
    end

    document.economy.cash = document.economy.cash - VFProperty.WARP_PRICE

    if not VFSaves.persist(source) then
        document.economy.cash = document.economy.cash + VFProperty.WARP_PRICE
        return { ok = false, reason = 'save_failed' }
    end

    return {
        ok = true,
        propertyId = propertyId,
        cash = document.economy.cash,
        price = VFProperty.WARP_PRICE,
        exterior = {
            x = entry.exterior.x,
            y = entry.exterior.y,
            z = entry.exterior.z,
            w = entry.exterior.w,
        },
    }
end)