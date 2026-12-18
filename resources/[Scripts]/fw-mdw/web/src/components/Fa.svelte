<script>
  export let icon;
  $: [w, h, , , path] = icon.icon;
</script>

<svg aria-hidden="true" focusable="false" data-prefix="fas" data-icon={icon.iconName} class="svg-inline--fa fa-{icon.iconName}" role="img" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}"><path fill="currentColor" d={path} /></svg>
