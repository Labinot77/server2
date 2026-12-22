<script>
    import "@fontsource/barlow-condensed/800-italic.css";
    import { fade } from "svelte/transition";
    import AppWrapper from "../../components/AppWrapper.svelte";
    import { OnEvent } from "../../utils/Utils";

    const Icons = {
        BACKSPACE: "fa-backspace",
        SCROLL: "fa-mouse",
        UP: "fa-arrow-up",
        DOWN: "fa-arrow-down",
        LEFT: "fa-arrow-left",
        RIGHT: "fa-arrow-right",
    };

    let Hints = [];
    const GetKeys = (Keys) => [].concat(Keys || []).filter(Boolean).map(String);

    OnEvent("KeyHints", "Show", (Data) => (Hints = Data || []));
    OnEvent("KeyHints", "Hide", () => (Hints = []));
</script>

<AppWrapper AppName="KeyHints" Focused={false}>
    {#if Hints.length}
        <div class="bar" transition:fade={{ duration: 150 }}>
            {#each Hints as [Keys, Label], Index}
                {#if Index}<span class="divider">/</span>{/if}
                <div class="hint">
                    {#each GetKeys(Keys) as Key}
                        {#if Key == "+"}
                            <span>+</span>
                        {:else}
                            <kbd>{#if Icons[Key.toUpperCase()]}<i class="fas {Icons[Key.toUpperCase()]}" />{:else}{Key}{/if}</kbd>
                        {/if}
                    {/each}
                    {#if Label}<span>{Label}</span>{/if}
                </div>
            {/each}
        </div>
    {/if}
</AppWrapper>

<style>
    .bar {
        position: absolute;
        right: 2.2vh;
        bottom: 0.8vh;
        z-index: 9999;
        display: flex;
        align-items: center;
        height: 4.2vh;
        padding: 0 1.6vh;
        background: rgba(8, 14, 15, 0.62);
        color: #fff;
        font: italic 800 1.5vh "Barlow Condensed", "Sofia Sans Condensed", sans-serif;
        letter-spacing: 0.02em;
        text-transform: uppercase;
        white-space: nowrap;
    }

    .hint { display: flex; align-items: center; gap: 0.6vh; }
    .divider { margin: 0 1.6vh; color: rgba(255, 255, 255, 0.25); }

    kbd {
        display: inline-flex;
        align-items: center;
        justify-content: center;
        box-sizing: border-box;
        min-width: 2.2vh;
        height: 2.2vh;
        padding: 0 0.7vh;
        border-radius: 0.25vh;
        background: #fff;
        color: #0b0f10;
        font: inherit;
        font-size: 1.35vh;
        line-height: 1;
    }
</style>
