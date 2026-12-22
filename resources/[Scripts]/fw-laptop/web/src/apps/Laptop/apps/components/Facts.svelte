<script>
    // Grid of label / value pairs: Items = [[Label, Value]...]
    export let Items = [];
    export let Columns = 2;
</script>

<dl style="grid-template-columns: repeat({Columns}, minmax(0, 1fr));">
    {#each Items as [Label, Value]}
        <div>
            <dt>{Label}</dt>
            <dd title={Value}>{Value}</dd>
        </div>
    {/each}
</dl>

<style>
    dl { flex: none; display: grid; gap: .8vh; font-family: var(--font); }
    div { min-width: 0; padding: 1vh 1.2vh; border-radius: .8vh; background: var(--card); }
    dt { font-size: 1.2vh; color: var(--muted); }
    dd { margin-top: .3vh; font-weight: 600; font-size: 1.4vh; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
</style>
