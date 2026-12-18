<script>
    import { fly } from "svelte/transition";
    import { LaptopApps } from "../../config";
    import { CurrentApps, FocusedApp, Grants, LaptopPreferences, OpenPanel, PlayerData } from "../../stores";
    import { AddNotification, ApplyAttachments, IsEnvBrowser, Notifications, OnEvent } from "../../utils/Utils";

    import AppIcon from "./components/AppIcon.svelte";
    import AppInternet from "./apps/Internet.svelte";
    import AppBoosting from "./apps/Boosting/App.svelte";
    import AppBennys from "./apps/Bennys.svelte";
    import AppUnknown from "./apps/Unknown.svelte";
    import AppSecureGuard from "./apps/SecureGuard/App.svelte";
    import AppMarket from "./apps/Market/App.svelte";
    import AppGroups from "./apps/Groups/App.svelte";
    import AppRacing from "./apps/Racing/App.svelte";

    import Settings from "./modals/Settings.svelte";
    import AttachmentsPanel from "./modals/Attachments.svelte";
    import NotificationsWrapper from "./modals/NotificationsWrapper.svelte";

    const Apps = {
        Internet: AppInternet, Boosting: AppBoosting, Bennys: AppBennys, Unknown: AppUnknown,
        SecureGuard: AppSecureGuard, Market: AppMarket, Groups: AppGroups, Racing: AppRacing,
    };

    let LaptopVisible = IsEnvBrowser();
    let LaptopType = 'Crime'; // Crime | Vault
    let CanAttach = false;
    let LaptopTime = '12:00';
    let LaptopDate = new Date().toLocaleDateString('en-GB');

    OnEvent("Laptop/SetVisiblity", (Data) => {
        LaptopVisible = Data.Visible;
        OpenPanel.set(false);

        if (!Data.Visible) {
            CurrentApps.set([]);
            FocusedApp.set(false);
            return;
        }

        LaptopTime = Data.Time || "00:00";
        LaptopDate = new Date().toLocaleDateString('en-GB');
        LaptopType = Data.Type;
        CanAttach = !!Data.Attachments?.Slots;
        ApplyAttachments(Data.Attachments);
        LaptopPreferences.set(Data.Preferences);
        PlayerData.set(Data.PlayerData);
    });

    OnEvent("Laptop/AddNotification", (Data) => {
        AddNotification(Data.Logo, Data.Colors, Data.Title, Data.Message)
    });

    const IsAvailable = (App, Grants, Type) => (!App.Requires || Grants[App.Requires]) && (App.IgnoreType || App.Type == Type);

    const OpenApp = App => {
        if (App.IsFake) return;
        FocusedApp.set(App.Id);
        if (!$CurrentApps.find(Val => Val.Id == App.Id)) CurrentApps.set([...$CurrentApps, App]);
    };

    const CloseApp = Id => {
        CurrentApps.set($CurrentApps.filter(Val => Val.Id != Id));
        FocusedApp.set($CurrentApps.length > 0 ? $CurrentApps[$CurrentApps.length - 1].Id : false);
    };

    const TogglePanel = Panel => OpenPanel.set($OpenPanel == Panel ? false : Panel);

    // Ejecting hardware closes the apps it unlocked.
    $: CloseLockedApps($Grants, LaptopType);
    const CloseLockedApps = (Grants, Type) => {
        const Allowed = $CurrentApps.filter(App => IsAvailable(App, Grants, Type));
        if (Allowed.length != $CurrentApps.length) CurrentApps.set(Allowed);
    };

    $: DesktopApps = LaptopApps.filter(App => !App.Dock && IsAvailable(App, $Grants, LaptopType));
    $: DockApps = [...LaptopApps.filter(App => App.Dock), ...$CurrentApps.filter(App => !App.Dock)];
</script>

{#if LaptopVisible}
    <div class="tablet" transition:fly={{ y: 800, duration: 450 }} style="background-image: url({$LaptopPreferences.background || './images/wallpapers/default.png'})">
        <section class="desktop">
            {#each DesktopApps as App (App.Id)}
                <div class="desktop-app" on:keyup on:click={() => OpenApp(App)}>
                    <AppIcon {App}/>
                    <p style="color: {$LaptopPreferences.whiteFont ? 'white' : 'black'};">{App.Label}</p>
                </div>
            {/each}
        </section>

        {#each $CurrentApps as Data (Data.Id)}
            <svelte:component this={Apps[Data.Id]}/>
        {/each}

        {#if $OpenPanel == "Settings"}<Settings/>{/if}
        {#if $OpenPanel == "Attachments"}<AttachmentsPanel/>{/if}
        <NotificationsWrapper ShowContainer={$OpenPanel == "Notifications"}/>

        <footer class="bar">
            <div class="logo"><img alt="" src="./images/logo.png"/></div>

            <div class="dock">
                {#each DockApps as App (App.Id)}
                    <div class="dock-app" class:open={$CurrentApps.find(Val => Val.Id == App.Id)} class:focused={$FocusedApp == App.Id}
                        on:keyup on:click={() => OpenApp(App)} on:auxclick={() => CloseApp(App.Id)}>
                        <AppIcon {App}/>
                        <p>{App.Label}</p>
                    </div>
                {/each}
            </div>

            <div class="status">
                <div class="clock">
                    <p class="time">{LaptopTime}</p>
                    <p class="date">{LaptopDate}</p>
                </div>
                <div class="actions">
                    {#if CanAttach}
                        <button class="action" class:active={$OpenPanel == "Attachments"} on:click={() => TogglePanel("Attachments")}><i class="fas fa-plug"></i></button>
                    {/if}
                    <button class="action" class:active={$OpenPanel == "Settings"} on:click={() => TogglePanel("Settings")}><i class="fas fa-cog"></i></button>
                    <button class="action" class:active={$OpenPanel == "Notifications"} on:click={() => TogglePanel("Notifications")}>
                        <i class="fas fa-bell"></i>
                        {#if $Notifications.length > 0}<span class="count">{$Notifications.length}</span>{/if}
                    </button>
                </div>
            </div>
        </footer>
    </div>
{/if}

<style>
    .tablet {
        position: absolute;
        top: 50%;
        left: 50%;
        transform: translate(-50%, -50%);

        width: 152vh;
        height: 86vh;
        overflow: hidden;

        border-radius: 1.39vh;
        border: .74vh solid #1b1c16;
        background-color: #4169e2;
        background-size: cover;
        background-position: center;
        box-shadow: 0 0 0 .19vh #2c2d27, 0 3vh 6vh rgba(0, 0, 0, .6);
    }

    .tablet::before {
        content: "";
        position: absolute;
        inset: 0;
        pointer-events: none;
        background: radial-gradient(circle, rgba(8, 12, 33, 0) 0%, rgba(0, 0, 0, .25) 100%);
    }


    .desktop {
        position: relative;
        display: grid;
        grid-template-columns: repeat(auto-fill, 8.33vh);
        grid-auto-rows: 8.33vh;
        gap: .46vh;
        padding: 1.39vh .93vh;
    }

    .desktop-app, .dock-app {
        display: flex;
        flex-direction: column;
        align-items: center;
        justify-content: center;
        gap: .46vh;
        cursor: pointer;
    }

    .desktop-app p, .dock-app p {
        max-width: 8vh;
        font-family: var(--font);
        font-size: 1.3vh;
        text-align: center;
        white-space: nowrap;
        overflow: hidden;
        text-overflow: ellipsis;
        text-shadow: 0 .1vh .3vh rgba(0, 0, 0, .5);
    }

    .desktop-app:hover :global(.tile), .dock-app:hover :global(.tile) { transform: translateY(-5%); }
    :global(.tile) { transition: transform .15s ease-in-out; }

    .bar {
        position: absolute;
        bottom: 0;
        left: 0;
        right: 0;
        z-index: 100;
        display: flex;
        align-items: center;
        padding: 0 4.17vh 1.4vh;
    }

    .logo { flex: 1; }

    .logo img {
        width: 4.63vh;
        height: 4.63vh;
        padding: 1vh;
        box-sizing: border-box;
        object-fit: contain;
        border-radius: 50%;
        border: .1vh solid #01f5b7;
        background: var(--gradient);
        box-shadow: 0 .37vh 1.85vh #5f54ff;
    }

    .dock {
        display: inline-flex;
        gap: 1.85vh;
        padding: .93vh 1.85vh;
        border-radius: 2.78vh;
        border: var(--glass-border);
        background: var(--glass);
        backdrop-filter: blur(.5vh);
    }

    .dock-app { position: relative; }
    .dock-app p { color: #fff; }
    .dock-app.open::after {
        content: "";
        position: absolute;
        bottom: -.6vh;
        width: .5vh;
        height: .5vh;
        border-radius: 50%;
        background: rgba(255, 255, 255, .5);
    }
    .dock-app.focused::after { background: var(--accent); box-shadow: 0 0 .74vh var(--accent); }

    .status { flex: 1; display: flex; align-items: center; justify-content: flex-end; gap: 2.78vh; }

    .clock { position: relative; display: flex; flex-direction: column; align-items: flex-end; }
    .clock::before {
        content: "";
        position: absolute;
        right: 0;
        bottom: -.83vh;
        width: 2.78vh;
        height: .19vh;
        border-radius: 4.63vh;
        background-color: var(--accent);
        box-shadow: 0 .37vh .74vh var(--accent);
    }
    .time { font-family: var(--font); font-weight: 700; font-size: 1.67vh; letter-spacing: .19vh; color: #fff; }
    .date { font-family: var(--font); font-size: 1.39vh; color: #fff; margin-top: .28vh; }

    .actions { display: flex; gap: 1.2vh; }

    .action {
        position: relative;
        width: 4.17vh;
        height: 4.17vh;
        font-size: 1.48vh;
        color: #fff;
        cursor: pointer;
        border-radius: .74vh;
        border: var(--glass-border);
        background: var(--glass);
        transition: box-shadow .15s, background .15s;
    }

    .action:hover { box-shadow: 0 .37vh 1.85vh #01b285; border-color: var(--accent); background: var(--gradient); }
    .action.active { box-shadow: 0 .37vh 1.85vh rgba(57, 67, 201, .37); border-color: var(--accent); background: linear-gradient(180deg, #00f8b9 0%, #5f54ff 100%); }

    .count {
        position: absolute;
        top: -1.2vh;
        right: -1.2vh;
        display: flex;
        align-items: center;
        justify-content: center;
        min-width: 2.31vh;
        height: 2.31vh;
        border-radius: 2.31vh;
        border: .1vh solid #01f5b7;
        background: var(--gradient);
        font-family: var(--font);
        font-weight: 600;
        font-size: 1.2vh;
        color: rgba(0, 0, 0, .56);
    }
</style>
