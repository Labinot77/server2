<script>
    import { onMount } from "svelte";
    import ActionButton from "../components/ActionButton.svelte";
    import { PlayerData } from "../../../../stores";
    import { Call, ToList } from "../components/AppHelpers";

    export let HouseId;

    const MaxKeys = 8;
    let Holders = false; // [{ Text: name, Value: cid }]
    let Failed = false;
    let Cid = "", Error = "";

    const Load = async () => {
        const Result = await Call("Property/GetKeys", { Id: HouseId });
        Failed = !Result;
        if (Result) Holders = ToList(Result);
    };

    const SetKey = async (Target, State) => {
        Error = "";
        const Ok = await Call("Property/SetKey", { Id: HouseId, Cid: Target, State });
        if (!Ok) return Error = "Couldn't change the keys. Try again.";
        await Load();
    };

    const AddKey = async () => {
        const Target = Cid.trim();
        if (!Target || IsFull) return;
        if (Holders.some(Holder => Holder.Value == Target)) return Error = "This person already has a key.";
        await SetKey(Target, true);
        if (!Error) Cid = "";
    };

    onMount(Load);

    $: IsFull = Holders && Holders.length >= MaxKeys;
</script>

<section class="t-card">
    <div class="head">
        <p class="t-text">Keys</p>
        {#if Holders}<span class="t-muted">{Holders.length} of {MaxKeys} in use</span>{/if}
    </div>

    {#if Holders}
        <div class="holders">
            {#each Holders as Holder (Holder.Value)}
                <div class="holder">
                    <div class="info">
                        <p class="t-text">{Holder.Text || "Unknown citizen"}</p>
                        <p class="t-muted">CID {Holder.Value}</p>
                    </div>
                    {#if Holder.Value == $PlayerData.Cid}
                        <span class="t-muted owner">Owner</span>
                    {:else}
                        <ActionButton class="ghost" Icon="times" Title="Take back key" Action={() => SetKey(Holder.Value, false)}/>
                    {/if}
                </div>
            {/each}
        </div>

        <form on:submit|preventDefault>
            <input class="t-input" placeholder={IsFull ? "All keys are in use" : "Citizen ID (CID)"} aria-label="Citizen ID" disabled={IsFull} bind:value={Cid} on:input={() => Error = ""}/>
            <ActionButton Submit Icon="key" Label="Give key" Disabled={!Cid.trim() || IsFull} Action={AddKey}/>
        </form>
        {#if Error}<p class="error">{Error}</p>{/if}
    {:else if Failed}
        <p class="t-muted">Couldn't load who has a key.</p>
        <ActionButton class="ghost retry" Label="Try again" Action={Load}/>
    {:else}
        <p class="t-muted">Loading keys</p>
    {/if}
</section>

<style>
    section { flex: none; display: flex; flex-direction: column; gap: 1.2vh; padding: 1.6vh; }
    .head { display: flex; justify-content: space-between; align-items: baseline; }
    .head .t-text { font-weight: 700; }

    .holders { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: .8vh; }
    .holder { display: flex; align-items: center; gap: 1vh; min-height: 3.8vh; padding: .8vh .8vh .8vh 1.2vh; border-radius: .8vh; background: rgba(255, 255, 255, .04); }
    .info { flex: 1; min-width: 0; }
    .info p { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
    .info .t-muted { font-size: 1.2vh; }
    .owner { padding-right: .6vh; }

    form { display: flex; gap: 1vh; }
    .error { font-family: var(--font); font-size: 1.3vh; color: #ffb4b4; }
    section :global(.retry) { align-self: flex-start; }
</style>
