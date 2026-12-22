<script>
    // Shown until a USB with your own alias is in the laptop.
    import ActionButton from "../components/ActionButton.svelte";
    import EmptyState from "../components/EmptyState.svelte";
    import Field from "../components/Field.svelte";
    import { RacingUsb } from "../../../../stores";
    import { ApplyAttachments, Notify } from "../../../../utils/Utils";
    import { Call } from "../components/AppHelpers";

    let Alias = "";

    const SetAlias = async () => {
        if (!Valid) return;
        const Result = await Call("Racing/SetAlias", { Alias: Alias.trim() });
        if (!Result) return Notify("Racing", "Couldn't save your alias. Try again.");
        ApplyAttachments(Result, "Racing");
    };

    $: Valid = Alias.trim().length >= 3;
</script>

{#if !$RacingUsb}
    <EmptyState Icon="plug" Title="No racing USB found" Text="Put a racing USB in this laptop: right-click the laptop in your inventory and open Attachments."/>
{:else if $RacingUsb.Foreign}
    <EmptyState Icon="lock" Title="Access denied" Text="This USB is registered to someone else. Use your own to get in."/>
{:else}
    <EmptyState Icon="flag-checkered" Title="Choose your alias" Text="Other racers only see this name. You can't change it later.">
        <form on:submit|preventDefault>
            <Field Label="Alias" Hint="3 to 20 characters">
                <!-- svelte-ignore a11y-autofocus -->
                <input class="t-input" maxlength="20" autofocus bind:value={Alias}/>
            </Field>
            <ActionButton Submit Label="Save alias" Disabled={!Valid} Action={SetAlias}/>
        </form>
    </EmptyState>
{/if}

<style>
    form { width: 32vh; display: flex; flex-direction: column; gap: 1.4vh; margin-top: 1vh; text-align: left; }
</style>
