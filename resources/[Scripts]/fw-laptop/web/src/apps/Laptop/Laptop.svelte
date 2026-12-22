<script>
    import { fly } from "svelte/transition";
    import { LaptopApps } from "../../config";
    import { CurrentApps, FocusedApp, Grants, LaptopPreferences, MinimizedApps, OpenPanel, PlayerData, RacingGov } from "../../stores";
    import { AddNotification, ApplyAttachments, IsEnvBrowser, Notifications, Notify, OnEvent, WallpaperCss } from "../../utils/Utils";

    import AppIcon from "./components/AppIcon.svelte";
    import AppInternet from "./apps/Internet.svelte";
    import AppBoosting from "./apps/Boosting/App.svelte";
    import AppBennys from "./apps/Bennys.svelte";
    import AppUnknown from "./apps/Unknown.svelte";
    import AppSecureGuard from "./apps/SecureGuard/App.svelte";
    import AppMarket from "./apps/Market/App.svelte";
    import AppGroups from "./apps/Groups/App.svelte";
    import AppRacing from "./apps/Racing/App.svelte";
    import AppProperty from "./apps/Property/App.svelte";

    import Settings from "./modals/Settings.svelte";
    import NotificationsWrapper from "./modals/NotificationsWrapper.svelte";

    const Apps = {
        Internet: AppInternet, Boosting: AppBoosting, Bennys: AppBennys, Unknown: AppUnknown,
        SecureGuard: AppSecureGuard, Market: AppMarket, Groups: AppGroups, Racing: AppRacing, Property: AppProperty,
    };

    const SettingsApp = { Icon: "cog", Color: "linear-gradient(160deg, #a3abb8, #5b6371)" };

    let LaptopVisible = IsEnvBrowser();
    let LaptopType = 'Crime'; // Crime | Vault
    let LaptopTime = 'Mon 12:00 PM';

    // "15:05" -> "Mon 3:05 PM", like the menu bar clock on the fw-dui desktop.
    const FormatClock = Time => {
        const [Hour, Minute] = Time.split(':');
        return `${new Date().toLocaleDateString('en-US', { weekday: 'short' })} ${Hour % 12 || 12}:${Minute} ${Hour < 12 ? 'AM' : 'PM'}`;
    };

    OnEvent("Laptop/SetVisiblity", (Data) => {
        LaptopVisible = Data.Visible;
        OpenPanel.set(false);

        if (!Data.Visible) {
            CurrentApps.set([]);
            MinimizedApps.set([]);
            FocusedApp.set(false);
            return;
        }

        LaptopTime = FormatClock(Data.Time || "00:00");
        LaptopType = Data.Type;
        RacingGov.set(Data.RacingGov || false);
        ApplyAttachments(Data.Attachments);
        LaptopPreferences.set(Data.Preferences);
        PlayerData.set(Data.PlayerData);
    });

    OnEvent("Laptop/AddNotification", (Data) => {
        AddNotification(Data.Logo, Data.Colors, Data.Title, Data.Message)
    });

    // Race chat while the Racing app is closed (open: Racing/Main.svelte handles it).
    OnEvent("Racing/UpdateChat", ({ Texts: [Last] }) => {
        if (!OpenIds.includes("Racing")) Notify("Racing", `${Last.TimestampLabel}: ${Last.Message || "Sent an image"}`, true);
    });

    const IsAvailable = (App, Grants, Type, Gov) =>
        (!App.Requires || Grants[App.Requires] || (App.Id == "Racing" && Gov)) && (App.IgnoreType || App.Type == Type);

    const OpenApp = App => {
        MinimizedApps.set($MinimizedApps.filter(Id => Id != App.Id));
        FocusedApp.set(App.Id);
        OpenPanel.set(false);
        if (!$CurrentApps.find(Val => Val.Id == App.Id)) CurrentApps.set([...$CurrentApps, App]);
    };

    const TogglePanel = Panel => OpenPanel.set($OpenPanel == Panel ? false : Panel);

    $: Available = LaptopApps.filter(App => IsAvailable(App, $Grants, LaptopType, $RacingGov));
    $: OpenIds = $CurrentApps.map(App => App.Id);
    $: ActiveApp = LaptopApps.find(App => App.Id == $FocusedApp && OpenIds.includes(App.Id));

    // Apps whose hardware is gone close.
    $: CloseLockedApps(Available);
    const CloseLockedApps = Available => {
        const Allowed = $CurrentApps.filter(App => Available.includes(App));
        if (Allowed.length != $CurrentApps.length) CurrentApps.set(Allowed);
    };
</script>

{#if LaptopVisible}
    <div class="laptop" transition:fly={{ y: 800, duration: 450 }} style="background: {WallpaperCss($LaptopPreferences.background)}">
        <header class="menubar">
            <i class="fas fa-layer-group logo"></i>
            <b>{ActiveApp?.Label || "Finder"}</b>
            <span>File</span><span>Edit</span><span>View</span>
            <button class:active={$OpenPanel == "Settings"} on:click={() => TogglePanel("Settings")}>Settings</button>
            <span>Window</span><span>Help</span>

            <div class="right">
                <i class="fas fa-wifi"></i>
                <i class="fas fa-battery-three-quarters"></i>
                <button class:active={$OpenPanel == "Notifications"} title="Notifications" on:click={() => TogglePanel("Notifications")}>
                    <i class="fas fa-bell"></i>
                    {#if $Notifications.length > 0}<em>{$Notifications.length}</em>{/if}
                </button>
                <span>{LaptopTime}</span>
            </div>
        </header>

        <div class="desktop" on:contextmenu|preventDefault|self={() => OpenPanel.set("Settings")}>
            {#each Available as App (App.Id)}
                <button class="shortcut" on:click={() => OpenApp(App)}><AppIcon {App}/><span>{App.Label}</span></button>
            {/each}
            <button class="shortcut" on:click={() => TogglePanel("Settings")}><AppIcon App={SettingsApp}/><span>Settings</span></button>
        </div>

        {#each $CurrentApps as Data (Data.Id)}
            <svelte:component this={Apps[Data.Id]}/>
        {/each}

        {#if $OpenPanel == "Settings"}<Settings/>{/if}
        <NotificationsWrapper ShowContainer={$OpenPanel == "Notifications"}/>

        {#if $CurrentApps.length > 0}
            <footer class="dock">
                {#each $CurrentApps as App (App.Id)}
                    <div class="dock-app" class:shown={!$MinimizedApps.includes(App.Id)} on:keyup on:click={() => OpenApp(App)}>
                        <AppIcon {App}/>
                        <span class="tip">{App.Label}</span>
                    </div>
                {/each}
            </footer>
        {/if}

        <div class="hints">
            <span><kbd><i class="fas fa-mouse-pointer"></i></kbd>OPEN</span>
            <span><kbd>ESC</kbd>CLOSE</span>
        </div>
    </div>
{/if}

<style>
    /* Same desktop as fw-dui/html/desktop/index.html (the computer screens in the world) */
    .laptop {
        --menubar: 3.1vh;

        position: absolute;
        top: 50%;
        left: 50%;
        transform: translate(-50%, -50%);

        width: 152vh;
        height: 86vh;
        overflow: hidden;

        font-family: var(--font);
        border-radius: 1.6vh;
        border: 1vh solid #0d0f12;
        box-shadow: 0 0 0 .2vh #3a3d44, 0 3vh 6vh rgba(0, 0, 0, .6);
        user-select: none;
    }

    .menubar {
        position: absolute;
        inset: 0 0 auto;
        z-index: 100;
        height: var(--menubar);
        display: flex;
        align-items: center;
        gap: 1.9vh;
        padding: 0 1.7vh;
        background: rgba(245, 247, 250, .92);
        font-size: 1.5vh;
        font-weight: 500;
        color: #1d1f24;
    }

    .menubar b { font-weight: 700; }
    .menubar .logo { font-size: 1.7vh; }
    .menubar .right { margin-left: auto; display: flex; align-items: center; gap: 1.6vh; }

    .menubar button {
        position: relative;
        margin: 0 -.7vh;
        padding: .3vh .7vh;
        border: none;
        border-radius: .5vh;
        font: inherit;
        color: inherit;
        background: transparent;
        cursor: pointer;
    }
    .menubar button:hover, .menubar button.active { background: rgba(29, 31, 36, .12); }

    .menubar em {
        margin-left: .5vh;
        padding: 0 .6vh;
        border-radius: 1vh;
        font-style: normal;
        font-size: 1.2vh;
        font-weight: 700;
        color: #fff;
        background: #ff5f57;
    }

    .desktop {
        position: absolute;
        inset: var(--menubar) 0 0;
        display: flex;
        flex-flow: column wrap;
        align-content: flex-start;
        gap: .1vh;
        padding: 1vh 1.4vh;
        box-sizing: border-box;
    }

    /* Fits the space left of a centered app window */
    .shortcut {
        width: 11.6vh;
        display: flex;
        flex-direction: column;
        align-items: center;
        gap: .5vh;
        padding: .5vh .4vh;
        border: none;
        border-radius: .9vh;
        font: 600 1.35vh var(--font);
        color: #fff;
        text-shadow: 0 .1vh .4vh rgba(0, 0, 0, .75);
        background: transparent;
        cursor: pointer;
    }
    .shortcut:hover { background: rgba(255, 255, 255, .22); }

    .dock {
        position: absolute;
        left: 50%;
        bottom: 1.2vh;
        transform: translateX(-50%);
        z-index: 90;
        display: flex;
        gap: 1.2vh;
        padding: .95vh 1.2vh;
        border-radius: 2.1vh;
        border: .1vh solid rgba(255, 255, 255, .6);
        background: rgba(255, 255, 255, .5);
    }

    .dock-app { position: relative; cursor: pointer; transition: transform .12s ease; }
    .dock-app:hover { transform: translateY(-.7vh) scale(1.08); }

    .dock-app.shown::after {
        content: "";
        position: absolute;
        bottom: -.7vh;
        left: calc(50% - .25vh);
        width: .5vh;
        height: .5vh;
        border-radius: 50%;
        background: #1d1f24;
    }

    .tip {
        position: absolute;
        bottom: 7.4vh;
        left: 50%;
        transform: translateX(-50%);
        display: none;
        padding: .35vh 1.1vh;
        border-radius: .7vh;
        font-size: 1.4vh;
        white-space: nowrap;
        color: #1d1f24;
        background: rgba(245, 247, 250, .95);
    }
    .dock-app:hover .tip { display: block; }

    .hints {
        position: absolute;
        right: 1.7vh;
        bottom: 1.9vh;
        z-index: 80;
        display: flex;
        gap: 1.7vh;
        padding: .85vh 1.4vh;
        border-radius: .7vh;
        font-size: 1.25vh;
        font-weight: 700;
        color: #fff;
        background: rgba(30, 41, 59, .85);
        pointer-events: none;
    }
    .hints span { display: flex; align-items: center; gap: .7vh; }

    kbd {
        display: flex;
        align-items: center;
        justify-content: center;
        min-width: 2.6vh;
        height: 2.1vh;
        padding: 0 .5vh;
        box-sizing: border-box;
        border-radius: .35vh;
        font: 800 1.15vh var(--font);
        color: #1e293b;
        background: #fff;
    }
</style>
