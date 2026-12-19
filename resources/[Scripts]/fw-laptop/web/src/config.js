export const PresetBackgrounds = [
    "", // empty = default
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
// Dock = shown in the bottom dock instead of the desktop. Icon = Font Awesome icon instead of Image.
export const LaptopApps = [
    {
        Id: "Internet",
        Label: "Browser",
        Image: "internetexplorer.svg",
        Dock: true, IgnoreType: true
    },
    {
        Id: "Folder",
        Label: "Explorer",
        Image: "folder.png",
        IsFake: true, Dock: true, IgnoreType: true
    },
    {
        Id: "Trash",
        Label: "Recycle",
        Image: "trash.png",
        IsFake: true, Dock: true, IgnoreType: true
    },
    {
        Id: "Groups",
        Label: "Groups",
        Icon: "users",
        Type: "Crime",
    },
    {
        Id: "Racing",
        Label: "Racing",
        Icon: "flag-checkered",
        Requires: "Racing", Type: "Crime",
    },
    {
        Id: "Boosting",
        Label: "Boosting",
        Image: "boosting.svg",
        Requires: "VPN", Type: "Crime",
    },
    // {
    //     Id: "Bennys",
    //     Label: "Bennys Parts",
    //     Image: "bennys.svg",
    //     Requires: "VPN", Type: "Crime",
    // },
    {
        Id: "Unknown",
        Label: "Unknown",
        Image: "unknown.svg",
        Requires: "VPN", Type: "Crime",
    },
    {
        Id: "SecureGuard",
        Label: "SecureGuard",
        Image: "secureguard.png",
        Type: "Vault",
    },
    {
        Id: "Market",
        Label: "Holle Bolle Market",
        Image: "market.png",
        Requires: "AdvancedVPN", Type: "Crime",
    },
];
