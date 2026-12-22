export const PresetBackgrounds = [
    "", // empty = the default desktop
    "https://i.imgur.com/YbLG5bG.png",
    "https://i.imgur.com/0k3qMUn.jpg",
    "https://i.imgur.com/uEUZoxk.png",
    "https://i.imgur.com/Pl0oO90.png",
    "https://i.imgur.com/U55w3Nb.png",
    "https://i.imgur.com/u6KInQg.jpg",
    "https://i.imgur.com/7hQKGN7.jpg",
    "https://i.imgur.com/Zt7Alyk.png",
    "https://i.imgur.com/Ieoe8Kl.jpg",
    "https://i.imgur.com/hPfdvCt.jpg",
    "https://i.imgur.com/3uH0m4n.jpg",
]

// Requires = attachment grant needed to show the app (see Config.AttachmentGrants in config.lua).
// Icon = Font Awesome icon, Color = dock tile. Same look as the apps on the fw-dui desktop.
export const LaptopApps = [
    { Id: "Internet", Label: "Browser", Icon: "globe", Color: "linear-gradient(160deg, #6cb8ff, #1f6fe0)", IgnoreType: true },
    { Id: "Property", Label: "Property", Icon: "home", Color: "linear-gradient(160deg, #7ee06a, #2f9e44)", Type: "Crime" },
    { Id: "Groups", Label: "Groups", Icon: "users", Color: "linear-gradient(160deg, #3fd8e6, #1b9fb0)", Type: "Crime" },
    { Id: "Racing", Label: "Racing", Icon: "flag-checkered", Color: "linear-gradient(160deg, #ff7a6b, #d12f2f)", Requires: "Racing", Type: "Crime" },
    { Id: "Boosting", Label: "Boosting", Icon: "car", Color: "linear-gradient(160deg, #ffc24a, #f08a12)", Requires: "VPN", Type: "Crime" },
    // { Id: "Bennys", Label: "Bennys Parts", Icon: "wrench", Color: "linear-gradient(160deg, #ffa53a, #f47a17)", Requires: "VPN", Type: "Crime" },
    { Id: "Unknown", Label: "Unknown", Icon: "user-secret", Color: "linear-gradient(160deg, #4a4f5c, #15171c)", Requires: "VPN", Type: "Crime" },
    { Id: "SecureGuard", Label: "SecureGuard", Icon: "shield-alt", Color: "linear-gradient(160deg, #6fcf97, #27734a)", Type: "Vault" },
    { Id: "Market", Label: "Holle Bolle Market", Icon: "shopping-basket", Color: "linear-gradient(160deg, #a88bff, #6741d9)", Requires: "AdvancedVPN", Type: "Crime" },
];

// Property app
export const HouseCategoryIcons = {
    housing: "home",
    warehouse: "warehouse",
    store: "store",
    office: "building",
}

export const HouseClasses = [
    "Low Tier", // Houses under 150k
    "Mid Tier", // Houses under 250k
    "High Tier", // Houses under 300k
    "Top Tier", // Houses under 400k
    "Extreme Tier", // Houses under 600k
]

// Interiors per class: [tier, label]
export const HouseTiersLabels = [
    [
        [3, "General House"],
        [6, "Trevors Camper"],
        [9, "Lesters House"],
        [13, "Tiny Storage"],
        [14, "Liquor Storefront"],
    ],
    [
        [1, "Basic House"],
        [2, "Casual House"],
        [11, "Garage"],
        [16, "Farm Warehouse"],
    ],
    [
        [12, "Warehouse"],
    ],
    [
        [4, "Small Villa"],
        [5, "Big Villa"],
        [7, "Big Apartment"],
        [8, "Big Apartment 2"],
        [15, "Office"],
    ],
    [
        [10, "La Fuenta Blanca"],
    ]
]
