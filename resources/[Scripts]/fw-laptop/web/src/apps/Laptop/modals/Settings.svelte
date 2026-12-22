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

<Panel Icon="cog" Title="Settings" Description="Personalize your laptop.">
    <label class="field">
        <span class="t-text">Wallpaper</span>
        <input class="t-input" placeholder="Enter image url, empty = default" bind:value={$LaptopPreferences.background}/>
    </label>

    <span class="t-text">Presets</span>
    <div class="presets">
        {#each PresetBackgrounds as Url}
            <div on:keyup on:click={() => $LaptopPreferences.background = Url} class="preset" class:active={$LaptopPreferences.background == Url} style="{Url ? `background-image: url(${Url})` : 'background: var(--desktop)'}"></div>
        {/each}
    </div>

    <button slot="footer" class="t-btn" on:click={SavePreferences}>Save Changes</button>
</Panel>

<style>
    .field { display: flex; flex-direction: column; gap: .74vh; }

    .presets { display: grid; grid-template-columns: repeat(2, 1fr); gap: .74vh; }

    .preset {
        aspect-ratio: 16 / 9;
        border-radius: .8vh;
        background-size: cover;
        background-position: center;
        border: .25vh solid var(--line);
        cursor: pointer;
        transition: border-color .15s;
    }

    .preset:hover, .preset.active { border-color: #1f6fe0; }
</style>
