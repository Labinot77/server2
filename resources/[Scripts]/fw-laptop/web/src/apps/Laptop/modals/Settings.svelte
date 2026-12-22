<script>
    import { PresetBackgrounds } from "../../../config";
    import { LaptopPreferences } from "../../../stores";
    import { SendEvent, WallpaperCss } from "../../../utils/Utils";
    import Panel from "../components/Panel.svelte";

    const SetWallpaper = Background => {
        $LaptopPreferences.background = Background;
        SendEvent("Laptop/SaveSettings", $LaptopPreferences);
    };

    $: Current = $LaptopPreferences.background || "";
    $: Url = /^https?:/.test(Current) ? Current : "";
</script>

<Panel Icon="cog" Title="Settings" Description="Pick a wallpaper. It is saved right away.">
    <label class="field">
        <span class="t-text">Your own image</span>
        <input class="t-input" placeholder="Paste an image link and press Enter" value={Url} on:change={e => SetWallpaper(e.target.value.trim())}/>
    </label>

    <div class="presets">
        {#each PresetBackgrounds as Preset}
            <button class="preset" class:active={Current == Preset} style="background: {WallpaperCss(Preset)}" on:click={() => SetWallpaper(Preset)}></button>
        {/each}
    </div>
</Panel>

<style>
    .field { display: flex; flex-direction: column; gap: .74vh; }

    .presets { display: grid; grid-template-columns: repeat(2, 1fr); gap: .74vh; }

    .preset {
        aspect-ratio: 16 / 9;
        padding: 0;
        border-radius: .8vh;
        border: .25vh solid var(--line);
        cursor: pointer;
        transition: border-color .15s;
    }

    .preset:hover, .preset.active { border-color: #1f6fe0; }
</style>
