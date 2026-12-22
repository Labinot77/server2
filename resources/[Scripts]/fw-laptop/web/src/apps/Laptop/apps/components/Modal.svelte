<script>
    // Dialog inside an app window (the app root is position: relative). Enter submits when Submit has a label.
    import { createEventDispatcher, onMount } from "svelte";

    export let Title = "";
    export let Text = "";
    export let Width = "44vh";
    export let Submit = "";
    export let Danger = false;
    export let Disabled = false;
    export let Busy = false;
    export let Error = "";

    const Dispatch = createEventDispatcher();
    let Form;

    // Without a field the dialog itself gets focus, so Enter can't confirm by accident.
    onMount(() => (Form.querySelector(".body input, .body select") || Form).focus());

    const TrapFocus = e => {
        if (e.key != "Tab") return;
        const Items = [...Form.querySelectorAll("button, input, select")].filter(Item => !Item.disabled);
        const [First, Last] = [Items[0], Items[Items.length - 1]];
        if (e.shiftKey ? [First, Form].includes(document.activeElement) : document.activeElement == Last) {
            e.preventDefault();
            (e.shiftKey ? Last : First).focus();
        }
    };

    const OnSubmit = () => !Busy && !Disabled && Submit && Dispatch("submit");
</script>

<div class="overlay">
    <form role="dialog" aria-label={Title} tabindex="-1" style="width: {Width};" bind:this={Form} on:keydown={TrapFocus} on:submit|preventDefault={OnSubmit}>
        <div class="head">
            <div>
                <p class="t-title">{Title}</p>
                {#if Text}<p class="t-muted">{Text}</p>{/if}
            </div>
            <button type="button" class="close" title="Close" disabled={Busy} on:click={() => Dispatch("close")}><i class="fas fa-times" aria-hidden="true"></i></button>
        </div>

        <div class="body t-scroll"><slot/></div>

        {#if Error}<p class="error"><i class="fas fa-exclamation-circle" aria-hidden="true"></i>{Error}</p>{/if}

        <div class="foot">
            <button type="button" class="t-btn ghost" disabled={Busy} on:click={() => Dispatch("close")}>{Submit ? "Cancel" : "Done"}</button>
            {#if Submit}
                <button type="submit" class="t-btn" class:danger={Danger} disabled={Busy || Disabled}>
                    {#if Busy}<i class="fas fa-circle-notch fa-spin" aria-hidden="true"></i>{/if}
                    {Submit}
                </button>
            {/if}
        </div>
    </form>
</div>

<style>
    .overlay { position: absolute; inset: 0; z-index: 5; display: flex; align-items: center; justify-content: center; padding: 1.2vh; background: rgba(5, 6, 8, .7); animation: fade .12s ease-out; }

    form {
        display: flex;
        flex-direction: column;
        max-width: 100%;
        max-height: 100%;
        box-sizing: border-box;
        border: .1vh solid var(--line);
        border-radius: 1.3vh;
        outline: none;
        background: var(--panel);
        box-shadow: 0 2vh 5vh rgba(0, 0, 0, .5);
        animation: rise .16s ease-out;
    }

    .head { flex: none; display: flex; align-items: flex-start; justify-content: space-between; gap: 2vh; padding: 2vh 2vh 1.6vh; }
    .head > div { min-width: 0; }
    .head .t-title { font-size: 1.75vh; overflow-wrap: anywhere; }
    .head .t-muted { margin-top: .4vh; line-height: 1.45; }

    .close { flex: none; width: 2.8vh; height: 2.8vh; border: none; border-radius: .7vh; font-size: 1.4vh; color: var(--muted); background: transparent; cursor: pointer; }
    .close:hover { color: var(--text); background: var(--card-hover); }

    .body { min-height: 0; display: flex; flex-direction: column; gap: 1.4vh; padding: .2vh 2vh 2vh; }

    .error { display: flex; gap: .8vh; margin: 0 2vh 1.6vh; padding: 1vh 1.2vh; border-radius: .7vh; font-family: var(--font); font-size: 1.3vh; line-height: 1.4; color: #ffb4b4; background: rgba(239, 90, 90, .14); }
    .error i { margin-top: .25vh; }

    .foot { flex: none; display: flex; justify-content: flex-end; gap: 1vh; padding: 1.4vh 2vh; border-top: .1vh solid var(--line); }

    @keyframes fade { from { opacity: 0; } to { opacity: 1; } }
    @keyframes rise { from { opacity: 0; transform: translateY(1vh); } to { opacity: 1; transform: none; } }
</style>
