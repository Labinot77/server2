<script>
    // Lua: exports['fw-ui']:OpenSidebar({ Title = "...", Items = {{ Id = "x", Label = "..." }} }) -> Id | false
    import AppWrapper from "../../components/AppWrapper.svelte";
    import { OnEvent, SendEvent } from "../../utils/Utils";
    import Sidebar from "./Sidebar.svelte";

    let Data = false;

    OnEvent("Sidebar", "Open", (D) => Data = D);
    OnEvent("Sidebar", "Close", () => Data = false);

    const Done = (Id) => { Data = false; SendEvent("Sidebar/Done", { Id }); };
</script>

<AppWrapper AppName="Sidebar" Focused={!!Data}>
    {#if Data}
        <Sidebar Title={Data.Title} Items={Data.Items} on:select={(e) => Done(e.detail.Item.Id ?? e.detail.Index + 1)} on:back={() => Done(false)} />
    {/if}
</AppWrapper>
