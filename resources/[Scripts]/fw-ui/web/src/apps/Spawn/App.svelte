<script>
    import L from "leaflet";
    import "leaflet/dist/leaflet.css";
    import { tick } from "svelte";
    import AppWrapper from "../../components/AppWrapper.svelte";
    import { OnEvent, SendEvent as _SendEvent } from "../../utils/Utils";
    const SendEvent = (Event, Parameters) => _SendEvent(Event, Parameters, null, "fw-characters");

    // Same projection as the dispatch map, so game coords map the same way.
    const CRS = L.extend({}, L.CRS.Simple, {
        projection: L.Projection.LonLat,
        scale: (Zoom) => Math.pow(2, Zoom),
        zoom: (Scale) => Math.log2(Scale),
        transformation: new L.Transformation(0.02072, 117.3, -0.0205, 172.8),
        infinite: true,
    });

    const Info = {
        lastlocation: ["Last seen location", "Just a bad dream or did you really decide to fall asleep there? Either way, you're right back into whatever you were doing before passing out."],
        Apartment: ["Apartment", "Wake up in your own apartment, fresh and ready for the day."],
        House: ["Property", "Wake up at home, behind your own front door."],
        Jail: ["Correctional facility", "Your time is not up yet. Back to the yard."],
        Location: ["Public location", "Get dropped off here and start walking."],
    };

    new Image().src = "./images/spawnmap.png"; // preload, so the map is ready the moment it opens

    let Visible = false;
    let Spawns = [];
    let Index = 0;
    let MapEl, Map, Markers = [];

    $: Current = Spawns[Index];
    $: Meta = Current ? (Info[Current.Id] || Info[Current.Type] || Info.Location) : [];

    const Icon = (Spawn, Active) => L.divIcon({
        className: "",
        iconSize: [0, 0],
        html: `<div class="spawn-pin${Active ? " active" : ""}" style="--c: ${Spawn.Color || "#ffffff"}"><i class="${(Spawn.Icon || "").includes("fa-") ? Spawn.Icon : `fas fa-${Spawn.Icon || "map-marker-alt"}`}"></i></div>`,
    });

    const InitMap = () => {
        Map = L.map(MapEl, { crs: CRS, minZoom: 2, maxZoom: 6, zoomSnap: 0.25, zoomControl: false, doubleClickZoom: false, attributionControl: false });
        // spawnmap.png (2160x3840) placed in dispatch-map pixel space at zoom 2; Land = island area to fit on open.
        const Box = (L1, T, R, B) => L.latLngBounds(Map.unproject([L1, B], 2), Map.unproject([R, T], 2));
        const Bounds = Box(64.2, -225.6, 933.6, 1333.1);
        L.imageOverlay("./images/spawnmap.png", Bounds).addTo(Map);
        Map.setMaxBounds(Bounds).fitBounds(Box(217, 34, 773, 1009));
    };

    const Pick = (i, Pan) => {
        Markers[Index]?.setIcon(Icon(Spawns[Index], false)).setZIndexOffset(0);
        Index = i;
        Markers[i].setIcon(Icon(Spawns[i], true)).setZIndexOffset(1000);
        if (Pan) Map.panTo(Markers[i].getLatLng());
    };

    const Spawn = () => Current && SendEvent("Spawn/SelectSpawn", { Id: Current.Id });

    OnEvent("Spawn", "SetupSpawns", async (Data) => {
        Visible = true;
        await tick();
        if (!Map) InitMap();
        Map.invalidateSize();

        Markers.forEach((M) => M.remove());
        Spawns = Data.Spawns;
        Markers = Spawns.map((S, i) => L.marker([S.Coords.Y, S.Coords.X], { icon: Icon(S, false) }).on("click", () => Pick(i)).on("dblclick", Spawn).addTo(Map));
        Index = 0;
        if (Markers.length) Pick(0);
    });

    OnEvent("Spawn", "HideSpawn", () => Visible = false);

    const OnKey = (e) => {
        if (!Visible || !Spawns.length) return;
        const Len = Spawns.length;
        if (e.key == "ArrowUp" || e.key == "ArrowLeft") Pick((Index + Len - 1) % Len, true);
        else if (e.key == "ArrowDown" || e.key == "ArrowRight") Pick((Index + 1) % Len, true);
        else if (e.key == "Enter") Spawn();
    };
</script>

<svelte:window on:keydown={OnKey} />

<AppWrapper AppName="Spawn" Focused={Visible}>
    <div class="spawn" style="display: {Visible ? "block" : "none"}">
        <h1>Select a spawn location</h1>
        <div class="map" bind:this={MapEl}></div>

        {#if Current}
            <div class="panel">
                <div class="box"><h2>{Current.Name}</h2><p>{Meta[0]}</p></div>
                <div class="list">
                    {#each Spawns as S, i}
                        <div class:active={i == Index} on:keyup on:click={() => Pick(i, true)}>{S.Name}</div>
                    {/each}
                </div>
                <div class="box small"><h3>{Current.Name}</h3></div>
                <p class="desc">{Current.Desc || Meta[1]}</p>
                <div class="go" on:keyup on:click={Spawn}><span class="key">⏎</span>Spawn at location</div>
            </div>
        {/if}

        <div class="hints"><span class="key">▴▾</span>Navigate <i>/</i> <span class="key">⏎</span>Spawn <i>/</i> Scroll to zoom, drag to move</div>
    </div>
</AppWrapper>

<style>
    .spawn {
        position: absolute;
        inset: 0;
        background: #20242f;
        color: white;
        font-family: 'Barlow Semi Condensed', sans-serif;
        font-style: italic;
        font-weight: 800;
        text-transform: uppercase;
        user-select: none;
    }

    h1 { position: absolute; top: 2.5vh; left: 2vw; z-index: 500; font-size: 3vh; text-shadow: 0 0 1vh #000; }

    .map { position: absolute; top: 0; left: 8vw; width: 60vw; height: 100vh; background: transparent; }

    .panel { position: absolute; top: 8vh; right: 2vw; bottom: 16vh; width: 22vw; display: flex; flex-direction: column; }
    .box { padding: 1vh 1vw; background: white; color: black; }
    .box h2 { font-size: 2.6vh; line-height: 1; }
    .box p { font-size: 1.1vh; }
    .box.small h3 { font-size: 1.4vh; }

    .list { flex: 1; margin: 1.5vh 0; overflow-y: auto; font-size: 1.6vh; }
    .list > div { padding: .8vh 1vw; cursor: pointer; }
    .list > div:hover { background: rgba(95, 227, 248, .2); }
    .list > .active { background: rgba(95, 227, 248, .35); }

    .desc { padding: 1.5vh 1vw 3vh; font-size: 1.35vh; font-style: normal; font-weight: 500; text-transform: none; line-height: 1.4; }

    .go {
        height: 5.5vh;
        display: flex;
        justify-content: center;
        align-items: center;
        background: #5fe3f8;
        color: black;
        border: .3vh solid white;
        font-size: 1.9vh;
        cursor: pointer;
    }
    .go:hover { filter: brightness(1.1); }

    .hints { position: absolute; right: 2vw; bottom: 2.5vh; display: flex; align-items: center; font-size: 1.5vh; }
    .hints i { margin: 0 1vh; opacity: .5; }
    .key {
        min-width: 1.9vh;
        height: 1.9vh;
        margin-right: .6vh;
        padding: 0 .3vh;
        display: inline-flex;
        justify-content: center;
        align-items: center;
        border-radius: .2vh;
        background: #111;
        color: white;
        font-size: 1.1vh;
        font-style: normal;
    }
    .hints .key { background: white; color: black; }

    :global(.spawn .leaflet-container) { background: transparent !important; }

    :global(.spawn-pin) {
        position: absolute;
        left: -1.6vh;
        top: -4vh;
        width: 3.2vh;
        height: 3.2vh;
        display: flex;
        justify-content: center;
        align-items: center;
        border-radius: 50% 50% 50% 0;
        transform: rotate(-45deg);
        background: white;
        box-shadow: 0 .3vh .8vh rgba(0, 0, 0, .5);
        transition: transform .15s;
    }
    :global(.spawn-pin i) { transform: rotate(45deg); font-size: 1.4vh; color: #111; }
    :global(.spawn-pin.active) { background: #f2b52c; transform: rotate(-45deg) scale(1.4); }
    :global(.spawn-pin:not(.active):hover) { background: var(--c); }
</style>
