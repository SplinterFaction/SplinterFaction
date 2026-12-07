-- Compiled by coilbox from a scenario document.
-- Do not edit: change the scenario and compile again.
return {
  schemaVersion = 1,
  runtimeVersion = 1,
  id = "24dbb38d-ec05-4cc0-ba35-05cb4f8acc8b",
  name = "Mission 1: Forward Base",
  description = "Briefing, Marshal Vaul:\nWelcome to Nu-Gua, Commander. I asked for you by name.\nThe Loz have dug a forward base into this valley, shields up, waiting for us to tire. We do not tire. Their armour is slow and their damage does not heal. Ours does. Keep moving, strike, fall back, strike again.\nRemember why we are here. The Celestial Maiden came in peace and was burned out of the sky. Every traitor on this world chose the side that fired.\n• Objective: destroy the Loz base.\n• Lose: the Commander is destroyed.",
  game = "SplinterFaction $VERSION",
  map = "Altair_Crossing_V4.1",
  teams = {
    pc0346cf6 = { team = 1, noCommander = true },
    pdcb035c9 = { team = 0, noCommander = true },
  },
  zones = {},
  actors = {
    {
      id = "3b361f7a-9570-4a77-97d3-48a626b4400e",
      unitDef = "fedcommander_up1",
      team = "pdcb035c9",
      pos = { x = 1880, z = 3945 },
      facing = 2,
    },
    {
      id = "daaf6410-9cab-444f-bfd2-2eea513e3a05",
      unitDef = "fedak",
      team = "pdcb035c9",
      pos = { x = 1784, z = 3892 },
      facing = 2,
    },
    {
      id = "6a405258-cd12-4cb7-8176-12a121ea7a19",
      unitDef = "fedak",
      team = "pdcb035c9",
      pos = { x = 1735, z = 3892 },
      facing = 2,
    },
    {
      id = "c0acae30-13f0-42cd-a372-63f7e085f9b0",
      unitDef = "fedak",
      team = "pdcb035c9",
      pos = { x = 1781, z = 3841 },
      facing = 2,
    },
    {
      id = "c5950cd7-cc55-4788-b410-38dc2303c51e",
      unitDef = "fedak",
      team = "pdcb035c9",
      pos = { x = 1729, z = 3840 },
      facing = 2,
    },
    {
      id = "c3f37c5d-d847-435b-8538-fb6e58b7a7f6",
      unitDef = "fedak",
      team = "pdcb035c9",
      pos = { x = 1775, z = 3794 },
      facing = 2,
    },
    {
      id = "383ff379-9ba7-4d11-b006-7fac65b6780e",
      unitDef = "fedak",
      team = "pdcb035c9",
      pos = { x = 1725, z = 3792 },
      facing = 2,
    },
    {
      id = "82d26a3c-1dce-462a-83d1-cc18088b35f4",
      unitDef = "f2landfac",
      team = "pc0346cf6",
      pos = { x = 1965, z = 239 },
      facing = 0,
    },
    {
      id = "ba207479-4ffc-4fd4-8e65-140f28e59dcb",
      unitDef = "coldfusionpowerplant",
      team = "pc0346cf6",
      pos = { x = 1619, z = 130 },
      facing = 0,
    },
    {
      id = "41eb836a-58e6-478d-8fd8-a23674aa17cb",
      unitDef = "largeshieldgenerator",
      team = "pc0346cf6",
      pos = { x = 1967, z = 96 },
      facing = 0,
    },
    {
      id = "fc9baa79-210f-453f-adc6-fb2f2abe3964",
      unitDef = "fedimmolator",
      team = "pc0346cf6",
      pos = { x = 1657, z = 371 },
      facing = 0,
    },
    {
      id = "b726c8fe-987a-4350-99d3-fd6ad0e66322",
      unitDef = "fedimmolator",
      team = "pc0346cf6",
      pos = { x = 1875, z = 478 },
      facing = 0,
    },
    {
      id = "3cb701bd-fed9-4cee-b5da-7d2980c99e1b",
      unitDef = "fedimmolator",
      team = "pc0346cf6",
      pos = { x = 2130, z = 566 },
      facing = 0,
    },
    {
      id = "593bc907-65a0-450d-887f-12ca6c6e5d32",
      unitDef = "fedimmolator",
      team = "pc0346cf6",
      pos = { x = 2264, z = 330 },
      facing = 0,
    },
    {
      id = "319f36c0-c02a-447d-9965-3e4d3928c842",
      unitDef = "lozjericho",
      team = "pc0346cf6",
      pos = { x = 1688, z = 650 },
      facing = 0,
    },
    {
      id = "e71bd397-626f-4b17-a5ed-0a2dd06b2183",
      unitDef = "lozjericho",
      team = "pc0346cf6",
      pos = { x = 1964, z = 768 },
      facing = 0,
    },
    {
      id = "c908f448-ebad-432f-af86-c4166b7264ae",
      unitDef = "lozjericho",
      team = "pc0346cf6",
      pos = { x = 2374, z = 634 },
      facing = 0,
    },
    {
      id = "bf414df2-66e1-4552-92c3-9d5c214d7c0f",
      unitDef = "mediumsupplydepot",
      team = "pc0346cf6",
      pos = { x = 2393, z = 130 },
      facing = 0,
    },
    {
      id = "a0f552b4-9edb-473f-a049-c1bf67a0749c",
      unitDef = "mediumsupplydepot",
      team = "pc0346cf6",
      pos = { x = 2228, z = 121 },
      facing = 0,
    },
  },
  groups = {
    {
      id = "c89ae0a5-32a3-4090-956e-0175e4037907",
      team = "pc0346cf6",
      units = {
        { def = "lozroach", count = 4 },
      },
      pos = { x = 1799, z = 852 },
      orders = {
        {
          kind = "patrol",
          waypoints = {
            { x = 3374, z = 1024 },
            { x = 3067, z = 2079 },
            { x = 2310, z = 1772 },
            { x = 1780, z = 854 },
          },
        },
      },
      dormant = false,
    },
    {
      id = "e5da4f57-19b1-476f-ac1a-2e8772946fc9",
      team = "pc0346cf6",
      units = {
        { def = "lozscorpion", count = 4 },
      },
      pos = { x = 2481, z = 784 },
      orders = {
        {
          kind = "patrol",
          waypoints = {
            { x = 1304, z = 801 },
            { x = 301, z = 1431 },
            { x = 1112, z = 2212 },
            { x = 1251, z = 1043 },
          },
        },
      },
      dormant = false,
    },
    {
      id = "e6c81b63-0d95-4afc-a705-95725642665c",
      team = "pc0346cf6",
      units = {
        { def = "lozdiamondback", count = 8 },
      },
      pos = { x = 2049, z = 399 },
      orders = {
        {
          kind = "patrol",
          waypoints = {
            { x = 2037, z = 956 },
            { x = 411, z = 1269 },
            { x = 442, z = 3143 },
            { x = 1799, z = 2158 },
            { x = 3640, z = 2028 },
            { x = 3262, z = 3940 },
            { x = 3584, z = 919 },
          },
        },
      },
      dormant = false,
    },
    {
      id = "3c844f27-d852-46e3-b3db-cbd3e9d2d801",
      team = "pc0346cf6",
      units = {
        { def = "lozdiamondback", count = 4 },
      },
      pos = { x = 3145, z = 327 },
      orders = {
        {
          kind = "fight",
          waypoints = {
            { x = 2254, z = 1574 },
            { x = 1823, z = 2395 },
            { x = 1970, z = 3865 },
          },
        },
      },
      dormant = true,
    },
    {
      id = "7b031951-8be7-4cc8-8788-a139ce5c5712",
      team = "pc0346cf6",
      units = {
        { def = "lozroach", count = 4 },
      },
      pos = { x = 3018, z = 315 },
      orders = {
        {
          kind = "fight",
          waypoints = {
            { x = 2342, z = 1601 },
            { x = 1928, z = 2427 },
            { x = 1723, z = 3958 },
          },
        },
      },
      dormant = true,
    },
    {
      id = "5caeecaa-63af-4e38-b724-f67d5ce53b6f",
      team = "pc0346cf6",
      units = {
        { def = "lozscorpion", count = 4 },
      },
      pos = { x = 3306, z = 315 },
      orders = {
        {
          kind = "fight",
          waypoints = {
            { x = 2297, z = 1595 },
            { x = 1867, z = 2417 },
            { x = 1871, z = 3802 },
          },
        },
      },
      dormant = true,
    },
  },
  prefabs = {},
  restrictions = {
    buildable = {
      mode = "allow",
      units = {
        "fedak",
        "fedstorm",
        "fedthud",
        "f1landfac",
        "fissionpowerplant",
        "supplydepot",
        "fedmetalextractor_up1",
        "condenser",
      },
    },
  },
  vars = {},
  triggers = {
    {
      id = "trigger-1",
      enabled = true,
      ["repeat"] = true,
      conditions = {
        op = "all",
        conditions = {
          {
            type = "time_elapsed",
            params = { seconds = 300 },
          },
        },
      },
      actions = {
        {
          type = "spawn_group",
          params = { group = "3c844f27-d852-46e3-b3db-cbd3e9d2d801" },
        },
        {
          type = "spawn_group",
          params = { group = "7b031951-8be7-4cc8-8788-a139ce5c5712" },
        },
        {
          type = "spawn_group",
          params = { group = "5caeecaa-63af-4e38-b724-f67d5ce53b6f" },
        },
      },
    },
    {
      id = "trigger-2",
      enabled = true,
      ["repeat"] = false,
      conditions = {
        op = "all",
        conditions = {
          {
            type = "unit_dead",
            params = { actor = "41eb836a-58e6-478d-8fd8-a23674aa17cb" },
          },
          {
            type = "unit_dead",
            params = { actor = "ba207479-4ffc-4fd4-8e65-140f28e59dcb" },
          },
          {
            type = "unit_dead",
            params = { actor = "82d26a3c-1dce-462a-83d1-cc18088b35f4" },
          },
          {
            type = "unit_dead",
            params = { actor = "bf414df2-66e1-4552-92c3-9d5c214d7c0f" },
          },
          {
            type = "unit_dead",
            params = { actor = "a0f552b4-9edb-473f-a049-c1bf67a0749c" },
          },
        },
      },
      actions = {
        {
          type = "complete_objective",
          params = { objective = "objective-1" },
        },
        {
          type = "victory",
          params = {},
        },
      },
    },
    {
      id = "trigger-3",
      enabled = true,
      ["repeat"] = false,
      conditions = {
        op = "all",
        conditions = {
          {
            type = "unit_dead",
            params = { actor = "3b361f7a-9570-4a77-97d3-48a626b4400e" },
          },
        },
      },
      actions = {
        {
          type = "defeat",
          params = {},
        },
      },
    },
  },
  objectives = {
    {
      id = "objective-1",
      kind = "primary",
      text = "Destroy the Loz Base",
      hidden = false,
    },
  },
  dialogue = {},
}
