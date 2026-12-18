<script>
  export let text = '';
  export let query = '';
  $: parts = (() => {
    const s = String(text ?? ''), q = String(query || '').trim().toLowerCase();
    if (!q) return [{ t: s }];
    const out = [], low = s.toLowerCase();
    let from = 0, at = low.indexOf(q);
    while (at !== -1) { if (at > from) out.push({ t: s.slice(from, at) }); out.push({ t: s.slice(at, at + q.length), m: true }); from = at + q.length; at = low.indexOf(q, from); }
    if (from < s.length) out.push({ t: s.slice(from) });
    return out;
  })();
</script>

{#each parts as p}{#if p.m}<mark>{p.t}</mark>{:else}{p.t}{/if}{/each}
