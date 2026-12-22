<script>
    // Two panes: "main" and "side". Columns is a grid template; the side pane has the panel background.
    export let Columns = "minmax(0, 1fr) 46vh";
    export let SideFirst = false;
</script>

<div class="split" style="grid-template-columns: {Columns};">
    {#if SideFirst}
        <div class="pane side first"><slot name="side"/></div>
        <div class="pane"><slot name="main"/></div>
    {:else}
        <div class="pane"><slot name="main"/></div>
        <div class="pane side"><slot name="side"/></div>
    {/if}
</div>

<style>
    .split { flex: 1; min-height: 0; display: grid; grid-template-rows: minmax(0, 1fr); }
    .pane { min-width: 0; min-height: 0; display: flex; flex-direction: column; }
    .side { background: var(--panel); border-left: .1vh solid var(--line); }
    .side.first { border-left: none; border-right: .1vh solid var(--line); }
</style>
