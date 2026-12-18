<script>
  import { Undo2, Redo2, Heading1, Heading2, Bold, Italic, Underline, Strikethrough, List, ListOrdered, Quote, ImagePlus, X } from 'lucide-svelte';
  import { createEventDispatcher } from 'svelte';
  import { sanitize } from '../lib/util';
  export let value = '';
  export let placeholder = 'Start typing...';
  export let readOnly = false;
  export let style = '';
  export let minHeight = null;
  const dispatch = createEventDispatcher();
  let area, last = null, image = null;

  $: if (area) {
    const html = sanitize(value || '');
    if (html !== last) { area.innerHTML = html; last = html; }
  }
  const sync = () => { if (area.innerHTML === last) return; last = area.innerHTML; value = last; dispatch('change', last); };
  const exec = (cmd, arg) => { if (readOnly) return; area.focus(); document.execCommand(cmd, false, arg); sync(); };
  const insertImage = () => { const url = (image || '').trim(); image = null; if (/^https?:\/\//i.test(url)) exec('insertImage', url); };
  const paste = e => {
    e.preventDefault();
    const html = e.clipboardData.getData('text/html');
    html ? document.execCommand('insertHTML', false, sanitize(html)) : document.execCommand('insertText', false, e.clipboardData.getData('text/plain'));
    sync();
  };
  const tools = [['bold', Bold], ['italic', Italic], ['underline', Underline], ['strikeThrough', Strikethrough]];
  const keep = e => e.preventDefault();
</script>

<div class="mdt-editor" {style}>
  {#if !readOnly}
    <div class="mdt-editor-bar">
      <button on:mousedown={keep} on:click={() => exec('undo')} title="Undo" data-sound="tab"><Undo2 /></button>
      <button on:mousedown={keep} on:click={() => exec('redo')} title="Redo" data-sound="tab"><Redo2 /></button>
      <span style="width:8px" />
      <button on:mousedown={keep} on:click={() => exec('formatBlock', 'H1')} title="Heading" data-sound="tab"><Heading1 /></button>
      <button on:mousedown={keep} on:click={() => exec('formatBlock', 'H2')} title="Subheading" data-sound="tab"><Heading2 /></button>
      {#each tools as [cmd, icon]}<button on:mousedown={keep} on:click={() => exec(cmd)} data-sound="tab"><svelte:component this={icon} /></button>{/each}
      <span style="width:8px" />
      <button on:mousedown={keep} on:click={() => exec('insertUnorderedList')} data-sound="tab"><List /></button>
      <button on:mousedown={keep} on:click={() => exec('insertOrderedList')} data-sound="tab"><ListOrdered /></button>
      <button on:mousedown={keep} on:click={() => exec('formatBlock', 'BLOCKQUOTE')} data-sound="tab"><Quote /></button>
      <button on:mousedown={keep} on:click={() => (image = '')} data-sound="tab"><ImagePlus /></button>
      <button on:mousedown={keep} on:click={() => exec('formatBlock', 'P')} class="hd" data-sound="tab">Normal</button>
    </div>
  {/if}
  {#if image !== null}
    <div style="display:flex;gap:8px;padding:0 12px 8px">
      <!-- svelte-ignore a11y-autofocus -->
      <input class="mdt-input" autofocus bind:value={image} on:keydown={e => e.key === 'Enter' && insertImage()} placeholder="Image URL (https://...)" />
      <button class="mdt-btn primary" on:click={insertImage}>Insert</button>
      <button class="mdt-btn dark" on:click={() => (image = null)} data-sound="cancel"><X size={16} /></button>
    </div>
  {/if}
  <div bind:this={area} class="mdt-editor-area" contenteditable={!readOnly} data-placeholder={placeholder} on:input={sync} on:blur={sync} on:paste={paste} style={minHeight ? `min-height:${minHeight}px` : null} />
</div>
