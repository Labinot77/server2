<script>
    import { onDestroy, onMount } from "svelte";
    import ActionButton from "../components/ActionButton.svelte";
    import { PlayerData } from "../../../../stores";
    import { ExtractImageUrls, Notify } from "../../../../utils/Utils";
    import { Call, ToList } from "../components/AppHelpers";
    import { OpenChat } from "./_racing";

    export let RaceId;

    let Text = "";
    let Failed = false, Closed = false;
    let Revealed = {};   // message timestamp -> images shown
    let Enlarged = false; // image url

    const Load = async () => {
        const Result = await Call("Racing/GetTexts", { Id: RaceId });
        if (Closed) return;
        Failed = !Result?.Success;
        if (!Failed) OpenChat.set({ RaceId, Texts: ToList(Result.Texts) });
    };

    const Send = async () => {
        const [Attachments, Rest] = ExtractImageUrls(Text);
        const Message = Rest.trim();
        if (!Message && Attachments.length == 0) return;
        // The message itself comes back through Racing/UpdateChat.
        if (!await Call("Racing/SendMessage", { RaceId, Attachments, Message })) return Notify("Racing", "Couldn't send your message.");
        Text = "";
    };

    const FormatClock = Timestamp => new Date(Timestamp).toLocaleTimeString("en-GB", { hour: "2-digit", minute: "2-digit" });

    onMount(Load);
    onDestroy(() => {
        Closed = true;
        OpenChat.set(false);
    });

    $: Texts = $OpenChat && $OpenChat.RaceId == RaceId ? $OpenChat.Texts : false;
</script>

<!-- Newest first in reversed order: the list starts at the bottom and stays there. -->
<div class="texts t-scroll">
    {#if Texts && Texts.length > 0}
        {#each Texts as Message, Index (Texts.length - Index)}
            {@const Images = ToList(Message.Attachments)}
            {@const Key = Texts.length - Index}
            <div class="text" class:mine={Message.Sender == $PlayerData.Phone}>
                <p class="from">{Message.Sender == $PlayerData.Phone ? "You" : Message.TimestampLabel}, {FormatClock(Message.Timestamp)}</p>
                {#if Message.Message}<p class="bubble">{Message.Message}</p>{/if}
                {#if Images.length > 0}
                    {#if Revealed[Key]}
                        <div class="images">
                            {#each Images as Url}
                                <button type="button" aria-label="Enlarge" on:click={() => Enlarged = Url}><img src={Url} alt="Sent by {Message.TimestampLabel}"/></button>
                            {/each}
                        </div>
                    {:else}
                        <button type="button" class="reveal" on:click={() => Revealed = { ...Revealed, [Key]: true }}>
                            <i class="fas fa-image"></i>Show {Images.length == 1 ? "image" : `${Images.length} images`}
                        </button>
                    {/if}
                {/if}
            </div>
        {/each}
    {:else if Failed}
        <div class="notice">
            <p class="t-muted">Couldn't load the chat.</p>
            <ActionButton class="ghost" Label="Try again" Action={Load}/>
        </div>
    {:else}
        <div class="notice"><p class="t-muted">{Texts ? "No messages yet. Say hi to the other racers." : "Loading messages"}</p></div>
    {/if}
</div>

<form on:submit|preventDefault>
    <input class="t-input" maxlength="500" placeholder="Message or image link" aria-label="Message" bind:value={Text}/>
    <ActionButton Submit Icon="paper-plane" Title="Send" Disabled={!Text.trim()} Action={Send}/>
</form>

{#if Enlarged}
    <button type="button" class="viewer" aria-label="Close image" on:click={() => Enlarged = false}><img src={Enlarged} alt="Enlarged"/></button>
{/if}

<style>
    .texts { flex: 1; min-height: 0; display: flex; flex-direction: column-reverse; gap: 1vh; padding: 0 1.4vh 1vh; }
    .text { flex: none; max-width: 85%; align-self: flex-start; display: flex; flex-direction: column; align-items: flex-start; gap: .3vh; font-family: var(--font); }
    .text.mine { align-self: flex-end; align-items: flex-end; }
    .from { font-size: 1.2vh; color: var(--muted); }
    .bubble { padding: .8vh 1.1vh; border-radius: 1vh; font-size: 1.35vh; line-height: 1.4; overflow-wrap: anywhere; background: var(--card-hover); }
    .mine .bubble { color: var(--ink); background: var(--accent); }

    .notice { margin: auto; display: flex; flex-direction: column; align-items: center; gap: 1vh; text-align: center; }

    .images { display: flex; flex-wrap: wrap; gap: .6vh; }
    button:not(.reveal) { padding: 0; border: none; background: none; cursor: zoom-in; }
    .images img { display: block; width: 14vh; height: 9vh; object-fit: cover; border-radius: .7vh; font: 1.2vh var(--font); color: var(--muted); background: var(--card); }
    .reveal { display: flex; gap: .7vh; align-items: center; padding: .7vh 1vh; border: .1vh solid var(--line); border-radius: .7vh; font-family: var(--font); font-size: 1.25vh; color: var(--text); background: transparent; cursor: pointer; }
    .reveal:hover { background: var(--card-hover); }

    form { flex: none; display: flex; align-items: center; gap: .8vh; padding: 1vh; border-top: .1vh solid var(--line); }

    .viewer { position: absolute; inset: 0; z-index: 6; display: flex; align-items: center; justify-content: center; background: rgba(5, 6, 8, .85) !important; cursor: zoom-out !important; }
    .viewer img { max-width: 90%; max-height: 90%; border-radius: .9vh; }
</style>
