require "Items/ProceduralDistributions"

local function si(t, it, c)
    if ProceduralDistributions
    and ProceduralDistributions.list
    and ProceduralDistributions.list[t] then
        table.insert(ProceduralDistributions.list[t].items, it)
        table.insert(ProceduralDistributions.list[t].items, c)
    end
end

local function addDist()
    -- Gut Feelings medical items
    si("PharmacyCosmetics",    "Base.KD_Insulin",        0.6)
    si("MedicalStorageDrugs",  "Base.KD_Insulin",        0.8)
    si("MedicineCabinetDrugs", "Base.KD_Insulin",        0.4)
    si("GymLockers",           "Base.KD_ProteinShake",   0.5)
    si("FridgeSnacks",         "Base.KD_ProteinShake",   0.15)
    si("MedicineCabinetDrugs", "Base.KD_PillsTapeworm",  0.08)
    si("BathroomCounter",      "Base.KD_PillsTapeworm",  0.06)
    si("PharmacyCosmetics",    "Base.KD_PillsDiet",      0.7)
    si("MedicineCabinetDrugs", "Base.KD_PillsDiet",      0.5)
    si("GymLockers",           "Base.KD_PillsDiet",      0.4)
    si("PharmacyCosmetics",    "Base.KD_PillsNausea",    1.0)
    si("MedicalStorageDrugs",  "Base.KD_PillsNausea",    1.0)
    si("MedicineCabinetDrugs", "Base.KD_PillsNausea",    0.8)
    si("PharmacyCosmetics",    "Base.KD_PillsLaxative",  1.0)
    si("MedicalStorageDrugs",  "Base.KD_PillsLaxative",  1.0)
    si("MedicineCabinetDrugs", "Base.KD_PillsLaxative",  0.8)

    -- Weapons & tools
    si("GunStoreWeapons",      "Base.MissMichonne",      0.08)
    si("GarageTools",          "Base.ButaneTorch",       0.3)

    -- Skill books
    si("LibraryBooks",         "Base.GrandmasSecretRecipes", 0.01)
    si("LibraryBooks",         "Base.TenderLoinAndCare",     0.01)

    -- Drinks
    si("FridgeSnacks", "Base.DrinkOrangeKick",  0.5)
    si("FridgeSnacks", "Base.DrinkGrapeBlast",  0.5)
    si("FridgeSnacks", "Base.DrinkCherryFizz",  0.4)
    si("FridgeSnacks", "Base.DrinkLemonLime",   0.4)
    si("FridgeSnacks", "Base.DrinkRootBeer",    0.45)
    si("FridgeSnacks", "Base.BlarqsSoda",      0.4)

    -- Granola bars
    si("FridgeSnacks", "Base.GranolaChocolate",    0.3)
    si("FridgeSnacks", "Base.GranolaPeanutButter",  0.3)
    si("FridgeSnacks", "Base.GranolaHoneyOat",     0.25)
    si("FridgeSnacks", "Base.GranolaFruitNut",     0.25)
    si("FridgeSnacks", "Base.GranolaBerryBlast",   0.25)

    -- Cereals
    si("KitchenRandom", "Base.CerealChocolatePuffs",  0.3)
    si("KitchenRandom", "Base.CerealFrostedFlakes",   0.3)
    si("KitchenRandom", "Base.CerealHoneyRings",      0.25)
    si("KitchenRandom", "Base.CerealCinnamonCrunch",  0.25)
    si("KitchenRandom", "Base.CerealBranFlakes",      0.2)

    -- Chips
    si("FridgeSnacks", "Base.ChipsOriginal",    0.4)
    si("FridgeSnacks", "Base.ChipsBBQ",         0.35)
    si("FridgeSnacks", "Base.ChipsSourCream",   0.3)
    si("FridgeSnacks", "Base.ChipsJalapeno",    0.25)
    si("FridgeSnacks", "Base.ChipsSaltVinegar", 0.3)

    -- Keychain books (ultra-rare)
    local kb = {
        "Base.KeychainBook_Cooking",
        "Base.KeychainBook_Carpentry",
        "Base.KeychainBook_Farming",
        "Base.KeychainBook_Fishing",
        "Base.KeychainBook_Foraging",
        "Base.KeychainBook_Electrical",
        "Base.KeychainBook_Mechanics",
        "Base.KeychainBook_Metalworking",
        "Base.KeychainBook_Tailoring",
        "Base.KeychainBook_FirstAid",
    }
    for _, b in ipairs(kb) do
        si("LibraryBooks",    b, 0.005)
        si("BookstoreBooks",  b, 0.005)
    end

    -- Horticulture
    si("CrateCompany",    "Base.Bud_Sativa",     0.1)
    si("CrateCompany",    "Base.Bud_Indica",     0.1)
    si("BedroomDresser",  "Base.Bud_Sativa",     0.08)
    si("BedroomDresser",  "Base.Bud_Indica",     0.08)
    si("BedroomDresser",  "Base.RollingPapers",  0.15)
    si("BedroomDresser",  "Base.GrinderPlastic",  0.12)
    si("BedroomDresser",  "Base.Grinder",        0.05)
    si("BedroomDresser",  "Base.GrinderCrystal",  0.02)

    -- Narcotics (loot only — no crafting recipes yet)
    si("CrateCompany",   "Base.CocaLeaves",    0.05)
    si("BedroomDresser", "Base.CocainePowder", 0.02)
    si("BedroomDresser", "Base.LSD_Blotter",   0.02)
    si("OfficeDesk",     "Base.BlottingPaper", 0.1)

    -- Bong (rare stash item)
    si("BedroomDresser", "Base.Bong",          0.03)
    si("CrateCompany",   "Base.Bong",          0.04)

    -- v15: LSD strain system — 13 strains spawn as loot
    -- Per-strain chance is low, but total across all strains matches v13 rates
    si("MedicalStorageDrugs", "Base.LSD_Vial_Aqua_Velvet",    0.002)
    si("PharmacyCosmetics",   "Base.LSD_Vial_Aqua_Velvet",    0.003)
    si("BedroomDresser",      "Base.LSD_Sheet_Aqua_Velvet",   0.002)
    si("BathroomCounter",     "Base.LSD_Sheet_Aqua_Velvet",   0.002)
    si("BedroomDresser",      "Base.LSD_Single_Aqua_Velvet",  0.003)
    si("MedicalStorageDrugs", "Base.LSD_Vial_Black_Tar",    0.002)
    si("PharmacyCosmetics",   "Base.LSD_Vial_Black_Tar",    0.003)
    si("BedroomDresser",      "Base.LSD_Sheet_Black_Tar",   0.002)
    si("BathroomCounter",     "Base.LSD_Sheet_Black_Tar",   0.002)
    si("BedroomDresser",      "Base.LSD_Single_Black_Tar",  0.003)
    si("MedicalStorageDrugs", "Base.LSD_Vial_Blue_Dream",    0.002)
    si("PharmacyCosmetics",   "Base.LSD_Vial_Blue_Dream",    0.003)
    si("BedroomDresser",      "Base.LSD_Sheet_Blue_Dream",   0.002)
    si("BathroomCounter",     "Base.LSD_Sheet_Blue_Dream",   0.002)
    si("BedroomDresser",      "Base.LSD_Single_Blue_Dream",  0.003)
    si("MedicalStorageDrugs", "Base.LSD_Vial_Cherry_Bomb",    0.002)
    si("PharmacyCosmetics",   "Base.LSD_Vial_Cherry_Bomb",    0.003)
    si("BedroomDresser",      "Base.LSD_Sheet_Cherry_Bomb",   0.002)
    si("BathroomCounter",     "Base.LSD_Sheet_Cherry_Bomb",   0.002)
    si("BedroomDresser",      "Base.LSD_Single_Cherry_Bomb",  0.003)
    si("MedicalStorageDrugs", "Base.LSD_Vial_Crimson_Kiss",    0.002)
    si("PharmacyCosmetics",   "Base.LSD_Vial_Crimson_Kiss",    0.003)
    si("BedroomDresser",      "Base.LSD_Sheet_Crimson_Kiss",   0.002)
    si("BathroomCounter",     "Base.LSD_Sheet_Crimson_Kiss",   0.002)
    si("BedroomDresser",      "Base.LSD_Single_Crimson_Kiss",  0.003)
    si("MedicalStorageDrugs", "Base.LSD_Vial_Golden_Teacher",    0.002)
    si("PharmacyCosmetics",   "Base.LSD_Vial_Golden_Teacher",    0.003)
    si("BedroomDresser",      "Base.LSD_Sheet_Golden_Teacher",   0.002)
    si("BathroomCounter",     "Base.LSD_Sheet_Golden_Teacher",   0.002)
    si("BedroomDresser",      "Base.LSD_Single_Golden_Teacher",  0.003)
    si("MedicalStorageDrugs", "Base.LSD_Vial_Green_Goddess",    0.002)
    si("PharmacyCosmetics",   "Base.LSD_Vial_Green_Goddess",    0.003)
    si("BedroomDresser",      "Base.LSD_Sheet_Green_Goddess",   0.002)
    si("BathroomCounter",     "Base.LSD_Sheet_Green_Goddess",   0.002)
    si("BedroomDresser",      "Base.LSD_Single_Green_Goddess",  0.003)
    si("MedicalStorageDrugs", "Base.LSD_Vial_Industrial_Batch",    0.002)
    si("PharmacyCosmetics",   "Base.LSD_Vial_Industrial_Batch",    0.003)
    si("BedroomDresser",      "Base.LSD_Sheet_Industrial_Batch",   0.002)
    si("BathroomCounter",     "Base.LSD_Sheet_Industrial_Batch",   0.002)
    si("BedroomDresser",      "Base.LSD_Single_Industrial_Batch",  0.003)
    si("MedicalStorageDrugs", "Base.LSD_Vial_Mystery_Batch_Fallback",    0.002)
    si("PharmacyCosmetics",   "Base.LSD_Vial_Mystery_Batch_Fallback",    0.003)
    si("BedroomDresser",      "Base.LSD_Sheet_Mystery_Batch_Fallback",   0.002)
    si("BathroomCounter",     "Base.LSD_Sheet_Mystery_Batch_Fallback",   0.002)
    si("BedroomDresser",      "Base.LSD_Single_Mystery_Batch_Fallback",  0.003)
    si("MedicalStorageDrugs", "Base.LSD_Vial_Orange_Sunshine",    0.002)
    si("PharmacyCosmetics",   "Base.LSD_Vial_Orange_Sunshine",    0.003)
    si("BedroomDresser",      "Base.LSD_Sheet_Orange_Sunshine",   0.002)
    si("BathroomCounter",     "Base.LSD_Sheet_Orange_Sunshine",   0.002)
    si("BedroomDresser",      "Base.LSD_Single_Orange_Sunshine",  0.003)
    si("MedicalStorageDrugs", "Base.LSD_Vial_Pink_Floyd",    0.002)
    si("PharmacyCosmetics",   "Base.LSD_Vial_Pink_Floyd",    0.003)
    si("BedroomDresser",      "Base.LSD_Sheet_Pink_Floyd",   0.002)
    si("BathroomCounter",     "Base.LSD_Sheet_Pink_Floyd",   0.002)
    si("BedroomDresser",      "Base.LSD_Single_Pink_Floyd",  0.003)
    si("MedicalStorageDrugs", "Base.LSD_Vial_Purple_Haze",    0.002)
    si("PharmacyCosmetics",   "Base.LSD_Vial_Purple_Haze",    0.003)
    si("BedroomDresser",      "Base.LSD_Sheet_Purple_Haze",   0.002)
    si("BathroomCounter",     "Base.LSD_Sheet_Purple_Haze",   0.002)
    si("BedroomDresser",      "Base.LSD_Single_Purple_Haze",  0.003)
    si("MedicalStorageDrugs", "Base.LSD_Vial_White_Lightning",    0.002)
    si("PharmacyCosmetics",   "Base.LSD_Vial_White_Lightning",    0.003)
    si("BedroomDresser",      "Base.LSD_Sheet_White_Lightning",   0.002)
    si("BathroomCounter",     "Base.LSD_Sheet_White_Lightning",   0.002)
    si("BedroomDresser",      "Base.LSD_Single_White_Lightning",  0.003)
    si("OfficeDesk",          "Base.BlottingPaper", 0.3)
    si("CrateCompany",        "Base.BlottingPaper", 0.2)

    -- Seeds (rare)
    si("CrateCompany",    "Base.Seed_Sativa",  0.04)
    si("CrateCompany",    "Base.Seed_Indica",  0.04)
    si("CrateCompany",    "Base.Seed_Coca",    0.02)
    si("BedroomDresser",  "Base.Seed_Sativa",  0.06)
    si("BedroomDresser",  "Base.Seed_Indica",  0.06)
    si("BedroomDresser",  "Base.Seed_Coca",    0.03)

    print("[B42MegaMod] Distributions loaded.")
end
Events.OnInitGlobalModData.Add(addDist)

-- NOTE: Grinded bud items are produced by crafting, not spawned naturally.
-- No distribution entries for Bud_Sativa_Ground / Bud_Indica_Ground.
