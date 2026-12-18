<script>
    import { FocusedApp, CurrentApps } from "../../../../stores";
    import { LaptopApps } from "../../../../config";
    import AppIcon from "../../components/AppIcon.svelte";

    export let AppId = "";
    export let App = "";
    export let HideTopbar = false;

    const AppData = LaptopApps.find(Val => Val.Id == AppId);

    let X = 0, Y = 0, Dragging = false;

    const CloseApp = () => {
        CurrentApps.set($CurrentApps.filter(Val => Val.Id != AppId));
        FocusedApp.set($CurrentApps.length > 0 ? $CurrentApps[$CurrentApps.length - 1].Id : false);
    };

    const OnMouseMove = e => {
        if (!Dragging) return;
        X += e.movementX;
        Y += e.movementY;
    };
</script>

<svelte:window on:mousemove={OnMouseMove} on:mouseup={() => Dragging = false}/>

<div {...$$restProps} on:mousedown={() => FocusedApp.set(AppId)} class="laptop-app-container {$$restProps?.class || ''}" style="transform: translate({X}px, {Y}px); z-index: {$FocusedApp == AppId ? 10 : 1}; {$$restProps?.style || ''}">
    {#if !HideTopbar}
        <div class="app-topbar" on:mousedown={() => Dragging = true}>
            <div class="app-title">
                {#if AppData}<AppIcon App={AppData} Small/>{/if}
                <p>{App}</p>
            </div>
            <button class="app-close" on:mousedown|stopPropagation on:click={CloseApp}><i class="fas fa-times"></i></button>
        </div>
    {/if}

    <slot></slot>
</div>

<style>
    .laptop-app-container {
        position: absolute;
        top: 2.5vh;
        left: calc(50% - 60.15vh);

        width: 120.3vh;
        height: 67.3vh;

        overflow: hidden;
        border-radius: .6vh;
        border: .28vh solid rgba(255, 255, 255, .16);
        background-color: white;
        box-shadow: 0 1.5vh 4vh rgba(0, 0, 0, .55);
    }

    .app-topbar {
        display: flex;
        align-items: center;
        justify-content: space-between;
        height: 3vh;
        padding: 0 .4vh 0 .8vh;
        background: rgba(16, 23, 41, .96);
        border-bottom: .1vh solid rgba(255, 255, 255, .08);
        cursor: grab;
    }

    .app-title { display: flex; align-items: center; gap: .8vh; }

    .app-title > p {
        font-family: var(--font);
        font-weight: 600;
        font-size: 1.25vh;
        color: #fff;
    }

    .app-close {
        width: 2.2vh;
        height: 2.2vh;
        border: none;
        border-radius: .4vh;
        font-size: 1.1vh;
        color: rgba(255, 255, 255, .7);
        background: transparent;
        cursor: pointer;
        transition: background .15s, color .15s;
    }

    .app-close:hover { color: #fff; background: #fc6359; }
</style>
