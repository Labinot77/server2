<script>
    import { PresetBackgrounds } from "../../../config";
    import { LaptopPreferences, OpenPanel } from "../../../stores";
    import { Notify, SendEvent } from "../../../utils/Utils";
    import Panel from "../components/Panel.svelte";

    const SavePreferences = () => {
        SendEvent("Laptop/SaveSettings", $LaptopPreferences);
        Notify("Settings", "Your settings were saved.", true);
        OpenPanel.set(false);
    };
</script>

<Panel Icon="cog" Title="Settings" Description="Personalize your tablet.">
    <label class="field">
        <span class="t-text">Tablet Wallpaper</span>
        <input class="t-input" placeholder="Enter image url..." bind:value={$LaptopPreferences.background}/>
    </label>

    <span class="t-text">Presets</span>
    <div class="presets">
        {#each PresetBackgrounds as Url}
            <div on:keyup on:click={() => $LaptopPreferences.background = Url} class="preset" class:active={$LaptopPreferences.background == Url} style="background-image: url({Url || './images/wallpapers/default.png'})"></div>
        {/each}
    </div>

    <label class="toggle t-text">
        <input type="checkbox" bind:checked={$LaptopPreferences.whiteFont}/>
        White icon labels
    </label>

    <button slot="footer" class="t-btn" on:click={SavePreferences}>Save Changes</button>
</Panel>

<style>
    .field { display: flex; flex-direction: column; gap: .74vh; }

    .presets { display: grid; grid-template-columns: repeat(2, 1fr); gap: .74vh; }

    .preset {
        aspect-ratio: 16 / 9;
        border-radius: .37vh;
        background-size: cover;
        background-position: center;
        border: .19vh solid rgba(255, 255, 255, .12);
        cursor: pointer;
        transition: border-color .15s;
    }

    .preset:hover, .preset.active { border-color: var(--accent); }

    .toggle { display: flex; align-items: center; gap: .8vh; cursor: pointer; }
    .toggle input { accent-color: var(--accent); width: 1.4vh; height: 1.4vh; }
</style>
