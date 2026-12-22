<script>
    import { FocusedApp, CurrentApps, MinimizedApps } from "../../../../stores";

    export let AppId = "";
    export let App = "";

    let X = 0, Y = 0, Dragging = false, Maximized = false;

    const FocusNext = () => {
        const Open = $CurrentApps.filter(Val => !$MinimizedApps.includes(Val.Id));
        FocusedApp.set(Open.length > 0 ? Open[Open.length - 1].Id : false);
    };

    const CloseApp = () => {
        CurrentApps.set($CurrentApps.filter(Val => Val.Id != AppId));
        FocusNext();
    };

    const MinimizeApp = () => {
        MinimizedApps.set([...$MinimizedApps, AppId]);
        FocusNext();
    };

    const OnMouseMove = e => {
        if (!Dragging || Maximized) return;
        X += e.movementX;
        Y = Math.max(Y + e.movementY, -window.innerHeight * .01); // the title bar stays under the menu bar
    };
</script>

<svelte:window on:mousemove={OnMouseMove} on:mouseup={() => Dragging = false}/>

<div {...$$restProps} on:mousedown={() => FocusedApp.set(AppId)}
    class="laptop-app-container {$$restProps?.class || ''}" class:max={Maximized} class:hidden={$MinimizedApps.includes(AppId)}
    style="transform: translate(calc(-50% + {X}px), {Y}px); z-index: {$FocusedApp == AppId ? 10 : 1}; {$$restProps?.style || ''}">
    <div class="app-topbar" on:mousedown={() => Dragging = true} on:dblclick={() => Maximized = !Maximized}>
        <div class="lights" on:mousedown|stopPropagation on:dblclick|stopPropagation>
            <button class="light red" title="Close" on:click={CloseApp}><i class="fas fa-times"></i></button>
            <button class="light yellow" title="Minimize" on:click={MinimizeApp}><i class="fas fa-minus"></i></button>
            <button class="light green" title="Zoom" on:click={() => Maximized = !Maximized}><i class="fas fa-plus"></i></button>
        </div>
        <p class="app-title">{App}</p>
    </div>

    <slot></slot>
</div>

<style>
    .laptop-app-container {
        position: absolute;
        top: calc(var(--menubar) + 1vh);
        left: 50%;

        width: 120.3vh;
        height: 67.3vh;

        overflow: hidden;
        border-radius: 1.1vh;
        background-color: white;
        box-shadow: 0 2vh 5.5vh rgba(0, 0, 0, .45);
        animation: pop .16s ease-out;
    }

    .laptop-app-container.hidden { display: none; }

    .laptop-app-container.max {
        top: var(--menubar);
        left: 0;
        width: 100% !important;
        height: calc(100% - var(--menubar) - 10vh); /* the dock stays free */
        transform: none !important;
        border-radius: 0;
    }

    /* opacity only: transform holds the window position */
    @keyframes pop { from { opacity: 0; } to { opacity: 1; } }

    .app-topbar {
        position: relative;
        display: flex;
        align-items: center;
        height: 3vh;
        padding: 0 1.2vh;
        background: #e9eaee;
        cursor: grab;
        user-select: none;
    }

    .lights { position: relative; z-index: 1; display: flex; gap: .8vh; }

    .light {
        display: flex;
        align-items: center;
        justify-content: center;
        width: 1.4vh;
        height: 1.4vh;
        padding: 0;
        border: none;
        border-radius: 50%;
        font-size: .8vh;
        color: transparent;
        cursor: pointer;
    }

    .lights:hover .light { color: rgba(0, 0, 0, .55); }
    .red { background: #ff5f57; }
    .yellow { background: #febc2e; }
    .green { background: #28c840; }

    .app-title {
        position: absolute;
        left: 0;
        right: 0;
        text-align: center;
        pointer-events: none;
        font-family: var(--font);
        font-weight: 600;
        font-size: 1.4vh;
        color: #3a3d44;
    }
</style>
