<script>
    import AppContainer from "../components/AppContainer.svelte";
    import Gate from "./Gate.svelte";
    import Main from "./Main.svelte";
    import { RacingGov, RacingUsb } from "../../../../stores";
</script>

<AppContainer class="t-app" AppId="Racing" App={$RacingGov ? "Time Trials" : "Racing"} style="--accent: #ff6b5e; --accent-soft: rgba(255, 107, 94, .13);">
    <div class="racing">
        {#if $RacingGov || ($RacingUsb && !$RacingUsb.Foreign && $RacingUsb.Alias)}
            {#key $RacingGov}<Main/>{/key}
        {:else}
            <Gate/>
        {/if}
    </div>
</AppContainer>

<style>
    .racing { position: relative; box-sizing: border-box; height: calc(100% - 3vh); display: flex; flex-direction: column; }
</style>
