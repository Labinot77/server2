<script>
    import { ClassStyle } from "./_boosting";

    export let Class = "D";
    export let Size = 3; // vh
</script>

<span class="badge" title="Class {Class}" style="{ClassStyle(Class)} width: {Size}vh; height: {Size}vh; font-size: {Size * .52}vh;">{Class}</span>

<style>
    .badge {
        flex: none;
        display: inline-flex;
        align-items: center;
        justify-content: center;
        box-sizing: border-box;
        border: .1vh solid rgba(var(--class), .55);
        border-radius: .3vh;
        font-family: var(--mono);
        font-weight: 700;
        color: rgb(var(--class));
        background: rgba(var(--class), .14);
    }
</style>
