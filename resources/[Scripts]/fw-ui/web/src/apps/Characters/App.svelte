<script>
    import AppWrapper from "../../components/AppWrapper.svelte";
    import TextField from "../../lib/TextField/TextField.svelte";
    import Sidebar from "../Sidebar/Sidebar.svelte";
    import { OnEvent, SendEvent as _SendEvent } from "../../utils/Utils";
    const SendEvent = (Event, Parameters, Callback) => _SendEvent(Event, Parameters, Callback, "fw-characters");

    const Version = "1.0.0";
    let Visible = false;
    let MaxCharsOverride = false;
    let Characters = [];
    let ExtraCharacters = [];

    let Screen = "splash"; // splash | menu | characters
    let MenuIndex = 0;
    let ShowOptions = false;
    let Options = { WalkOut: true, ChooseSpawn: true, ...JSON.parse(localStorage.getItem("fw-characters:options") || "{}") };

    let Hover = 1;        // slot under cursor / arrows
    let Selected = false; // slot opened in the sidebar
    let Form = false;     // false | "create" | "delete"
    let Busy = false;
    let Error = false;
    const NewChar = () => ({ Firstname: "", Lastname: "", Birthdate: "", Gender: "Man", Type: "Normal" });
    let Create = NewChar();

    OnEvent("Characters", "LoadCharacters", (Data) => {
        Characters = Data.Characters;
        MaxCharsOverride = Data.AllowOverride;
        ExtraCharacters = Characters.slice(6).map((C, i) => ({ Text: `#${C.Cid} - ${C.Name}`, Value: i + 6 }));
    });

    OnEvent("Characters", "SetVisibility", (Data) => {
        Visible = Data.Visible;
        if (!Visible) { Screen = "splash"; MenuIndex = 0; ShowOptions = false; Selected = false; Form = false; }
    });

    $: LastIndex = Characters.reduce((L, C, i) => L < 0 || (C.LastPlayed || 0) > (Characters[L].LastPlayed || 0) ? i : L, -1);
    $: Panels = [
        { Label: LastIndex > -1 ? `Continue as ${Characters[LastIndex].Name}` : "Create Character", Caption: "Pick up where you left off", Image: "continue" },
        { Label: "Characters", Caption: "Choose who you want to be", Image: "characters" },
        { Label: "Options", Caption: "Adjust your experience", Image: "options" },
    ];
    $: OptionItems = [
        { Label: "Walk Out Scene", Value: Options.WalkOut ? "On" : "Off" },
        { Label: "Choose Where To Start", Value: Options.ChooseSpawn ? "On" : "Off" },
        { Label: "Disconnect" },
        { Label: "Back" },
    ];
    $: localStorage.setItem("fw-characters:options", JSON.stringify(Options));
    $: HoverName = Characters[Hover - 1]?.Name || "Create Character";

    const SetView = (View) => {
        Screen = View;
        SendEvent("Characters/SetView", { View: View == "characters" ? "peds" : "menu" });
    };

    const SelectMenu = (i) => {
        MenuIndex = i;
        if (i == 2) return ShowOptions = true;
        SetView("characters");
        if (i == 0) LastIndex > -1 ? Play(LastIndex + 1) : (Form = "create");
    };

    const OnOption = ({ detail }) => {
        if (detail.Index == 0) Options.WalkOut = !Options.WalkOut;
        else if (detail.Index == 1) Options.ChooseSpawn = !Options.ChooseSpawn;
        else if (detail.Index == 2) SendEvent("Characters/Disconnect");
        else ShowOptions = false;
    };

    const Focus = (Slot) => {
        Selected = Slot;
        SendEvent("Characters/Focus", { Slot });
    };

    const PickSlot = (Slot) => {
        Hover = Slot;
        if (!Characters[Slot - 1]) return Form = "create";
        Focus(Slot);
    };

    const OnSelectedAction = ({ detail }) => {
        if (detail.Index == 0) Play(Selected);
        else if (detail.Index == 1) Form = "delete";
        else Focus(false);
    };

    const OnKey = (e) => {
        if (!Visible || ShowOptions || (Selected && !Form)) return; // sidebar owns the keys
        if (Screen == "splash") {
            if (e.key == "Enter") Screen = "menu";
        } else if (Screen == "menu") {
            if (e.key == "ArrowLeft") MenuIndex = (MenuIndex + 2) % 3;
            else if (e.key == "ArrowRight") MenuIndex = (MenuIndex + 1) % 3;
            else if (e.key == "Enter") SelectMenu(MenuIndex);
            else if (e.key == "Escape") Screen = "splash";
        } else if (Form) {
            if (e.key == "Escape") Form = false;
        } else if (e.key == "ArrowLeft") Hover = Hover > 1 ? Hover - 1 : 6;
        else if (e.key == "ArrowRight") Hover = Hover < 6 ? Hover + 1 : 1;
        else if (e.key == "Enter") PickSlot(Hover);
        else if (e.key == "Escape") SetView("menu");
    };

    const Fail = (Text) => {
        Busy = false;
        Error = Text;
        setTimeout(() => Error = false, 4000);
    };

    const SubmitCreate = () => {
        if (Busy) return;
        if (Characters.length >= 6 && !MaxCharsOverride) return Fail("Character limit reached.");

        const Data = { ...Create, Firstname: Create.Firstname.trim(), Lastname: Create.Lastname.trim() };
        if (!Data.Firstname || !Data.Lastname || !Data.Birthdate) return Fail("Fill in every field.");

        const Year = new Date(Data.Birthdate).getFullYear(), Max = new Date().getFullYear() - 17;
        if (!(Year >= Max - 101 && Year < Max)) return Fail(`Birth year must be between ${Max - 101} and ${Max - 1}.`);

        Busy = true;
        SendEvent("Characters/CreateCharacter", Data);
        Visible = Busy = Form = false;
        Create = NewChar();
    };

    const Play = (Slot) => {
        const Char = Characters[Slot - 1];
        if (!Char) return;
        Visible = Selected = false;
        SendEvent("Characters/PlayCharacter", { Cid: Char.Cid, Slot, WalkOut: Options.WalkOut, ChooseSpawn: Options.ChooseSpawn });
    };

    const SubmitDelete = () => {
        SendEvent("Characters/DeleteCharacter", { Cid: Characters[Selected - 1]?.Cid });
        Visible = Selected = Form = false;
    };
</script>

<svelte:window on:keydown={OnKey} />

<AppWrapper AppName="Characters" Focused={Visible}>
    {#if Visible && Screen == "splash"}
        <div class="title-screen">
            <div class="title-logo"><span class="pixel">costa</span><span class="rp">RP</span></div>
            <p class="title-beta">CLOSED BETA</p>
            <div class="title-start" on:keyup on:click={() => Screen = "menu"}>PRESS <span class="key dark">⏎</span> TO START</div>
            <span class="version">{Version}</span>
        </div>
    {:else if Visible && Screen == "menu"}
        <div class="menu-screen">
            <div class="menu-panels">
                {#each Panels as Panel, i}
                    <div class="menu-panel-glow" class:active={MenuIndex == i}>
                        <div
                            class="menu-panel panel-{i}"
                            style="background-image: url('./images/characters/{Panel.Image}.jpg')"
                            on:keyup on:mouseenter={() => MenuIndex = i} on:click={() => SelectMenu(i)}
                        >
                            {#if MenuIndex == i}<p class="menu-caption">{Panel.Caption}</p>{/if}
                        </div>
                    </div>
                {/each}
            </div>

            <div class="menu-buttons">
                {#each Panels as Panel, i}
                    <div class="menu-button" class:active={MenuIndex == i} on:keyup on:mouseenter={() => MenuIndex = i} on:click={() => SelectMenu(i)}>{Panel.Label}</div>
                {/each}
            </div>

            {#if ShowOptions}
                <Sidebar Title="Options" Items={OptionItems} on:select={OnOption} on:change={OnOption} on:back={() => ShowOptions = false} />
            {:else}
                <div class="menu-hints">
                    <span class="key">◂▸</span>MOVE <i>/</i> <span class="key">⏎</span>SELECT <i>/</i> <span class="key">ESC</span>BACK
                </div>
            {/if}
            <span class="version">{Version}</span>
        </div>
    {:else if Visible}
        <div class="select-screen">
            {#if Selected && !Form}
                <Sidebar
                    Title={Characters[Selected - 1]?.Name}
                    Items={[{ Label: "Begin Story" }, { Label: "Delete" }, { Label: "Back" }]}
                    on:select={OnSelectedAction}
                    on:back={() => Focus(false)}
                />
            {:else if Form == "create"}
                <div class="modal">
                    <h2>Identity Creation</h2>
                    <p class="sub">Enter your character's identity details in order to proceed.</p>

                    <div class="toggle">
                        {#each [["Man", "Male"], ["Vrouw", "Female"]] as [Value, Label]}
                            <div class:active={Create.Gender == Value} on:keyup on:click={() => Create.Gender = Value}>{Label}</div>
                        {/each}
                    </div>

                    <label>First Name<input bind:value={Create.Firstname} maxlength="32" placeholder="Enter First Name" /></label>
                    <label>Last Name<input bind:value={Create.Lastname} maxlength="32" placeholder="Enter Last Name" /></label>
                    <label>Date Of Birth<input bind:value={Create.Birthdate} type="date" /></label>

                    <div class="toggle">
                        {#each [["Normal", "Normal"], ["Lifer", "Prison Lifer"]] as [Value, Label]}
                            <div class:active={Create.Type == Value} on:keyup on:click={() => Create.Type = Value}>{Label}</div>
                        {/each}
                    </div>

                    <p class="error">{Error || ""}</p>
                    <div class="btn" on:keyup on:click={SubmitCreate}>Confirm</div>
                    <div class="btn" on:keyup on:click={() => Form = false}>Cancel</div>
                </div>
            {:else if Form == "delete"}
                <div class="modal">
                    <h2>Delete Character</h2>
                    <p class="sub">Are you sure you want to delete {Characters[Selected - 1]?.Name}? This can <b>NOT</b> be undone.</p>
                    <div class="btn" on:keyup on:click={SubmitDelete}>Delete</div>
                    <div class="btn" on:keyup on:click={() => Form = false}>Cancel</div>
                </div>
            {:else}
                <h1 class="select-title">Select Character</h1>

                <div class="slots">
                    {#each [1, 2, 3, 4, 5, 6] as Slot}
                        <div class="slot slot-{Slot}" on:keyup on:click={() => PickSlot(Slot)} on:mouseenter={() => Hover = Slot}></div>
                    {/each}
                </div>

                {#if ExtraCharacters.length}
                    <div class="characters-extra">
                        <TextField style="margin: 0;" Title="Select a character.." Select={ExtraCharacters} SubSet={(_, Value) => Focus(Value + 1)} />
                    </div>
                {/if}

                <div class="select-bar">
                    <p>{HoverName}</p>
                    <div>
                        <span on:keyup on:click={() => Hover = Hover > 1 ? Hover - 1 : 6}>‹</span>
                        <span class="center" on:keyup on:click={() => PickSlot(Hover)}><span class="key">⏎</span>{Characters[Hover - 1] ? "Select Character" : "Create Character"}</span>
                        <span on:keyup on:click={() => Hover = Hover < 6 ? Hover + 1 : 1}>›</span>
                    </div>
                </div>

                <div class="menu-hints">
                    <span class="key">◂▸</span>MOVE <i>/</i> <span class="key">⏎</span>SELECT <i>/</i> <span class="key">ESC</span>BACK
                </div>
            {/if}
        </div>
    {/if}
</AppWrapper>

<style>
    .title-screen, .menu-screen {
        position: absolute;
        inset: 0;
        color: white;
        font-family: 'Barlow Semi Condensed', sans-serif;
        font-style: italic;
        font-weight: 800;
        text-transform: uppercase;
        user-select: none;
    }

    .title-screen {
        background:
            linear-gradient(rgba(255,255,255,.05) 1px, transparent 1px) 0 0 / 5vw 5vw,
            linear-gradient(90deg, rgba(255,255,255,.05) 1px, transparent 1px) 0 0 / 5vw 5vw,
            radial-gradient(ellipse at center, rgba(0,20,30,.15), rgba(0,10,20,.6));
    }

    .title-logo {
        position: absolute;
        top: 43vh;
        width: 100%;
        display: flex;
        justify-content: center;
        align-items: flex-end;
        line-height: .8;
        font-style: normal;
        text-transform: none;
    }
    .title-logo .pixel { font-family: 'Silkscreen', monospace; font-weight: 400; font-size: 13vh; letter-spacing: -.4vh; }
    .title-logo .rp { font-family: 'Barlow Semi Condensed'; font-weight: 800; font-size: 17vh; margin-left: 1.2vh; }

    .title-beta {
        position: absolute;
        top: 63vh;
        width: 100%;
        text-align: center;
        font-size: 2.4vh;
        text-shadow: 0 0 1vh rgba(0,0,0,.6);
    }

    .title-start {
        position: absolute;
        top: 86.5vh;
        left: 50%;
        transform: translateX(-50%);
        width: 32.3vw;
        height: 4.4vh;
        display: flex;
        justify-content: center;
        align-items: center;
        background: white;
        color: black;
        font-size: 1.5vh;
        cursor: pointer;
    }

    .key {
        display: inline-flex;
        justify-content: center;
        align-items: center;
        min-width: 2.2vh;
        height: 2.2vh;
        padding: 0 .3vh;
        margin: 0 .7vh;
        border-radius: .3vh;
        background: white;
        color: black;
        font-size: 1.2vh;
        font-style: normal;
    }
    .key.dark { background: #1c1c1c; color: white; }

    .version {
        position: absolute;
        right: .8vh;
        bottom: .5vh;
        font-size: 1.2vh;
        font-weight: 400;
        font-style: normal;
    }

    .menu-screen { background: linear-gradient(rgba(10,18,26,.55), rgba(10,18,26,.85)); }

    .menu-panels {
        position: absolute;
        inset: 0 0 auto 0;
        height: 71vh;
        -webkit-box-reflect: below 0 linear-gradient(transparent 75%, rgba(0,0,0,.18));
    }

    .menu-panel-glow { position: absolute; inset: 0; pointer-events: none; transition: filter .2s; }
    .menu-panel-glow.active { z-index: 1; filter: drop-shadow(0 0 .15vh #3ee8ff) drop-shadow(0 0 .6vh #19c6f0); }

    .menu-panel {
        position: absolute;
        top: 0;
        height: 100%;
        pointer-events: auto;
        cursor: pointer;
        background: #16222c center / cover no-repeat;
        filter: grayscale(1) brightness(.35);
        transition: filter .2s;
    }
    .active > .menu-panel { filter: none; }

    .panel-0 { left: 0; width: 36.2%; clip-path: polygon(0 0, 100% 0, 74% 100%, 0 100%); }
    .panel-1 { left: 27.2%; width: 44.4%; clip-path: polygon(21.2% 0, 100% 0, 79.1% 100%, 0 100%); }
    .panel-2 { left: 62.7%; width: 37.3%; clip-path: polygon(24.9% 0, 100% 0, 100% 100%, 0 100%); }

    .menu-caption {
        position: absolute;
        bottom: 2.6vh;
        font-size: 1.9vh;
        white-space: nowrap;
        text-shadow: 0 0 1vh rgba(0,0,0,.8);
        transform: translateX(-50%);
    }
    .panel-0 .menu-caption { left: 37%; }
    .panel-1 .menu-caption { left: 39.5%; }
    .panel-2 .menu-caption { left: 50%; }

    .menu-buttons {
        position: absolute;
        top: 75.8vh;
        left: 3vw;
        right: 4.5vw;
        display: grid;
        grid-template-columns: repeat(3, 1fr);
        gap: 1.9vw;
    }

    .menu-button {
        height: 6.7vh;
        display: flex;
        justify-content: center;
        align-items: center;
        background: rgba(15,18,22,.85);
        font-size: 2vh;
        cursor: pointer;
    }
    .menu-button.active { background: white; color: black; }

    .menu-hints {
        position: absolute;
        right: 6vh;
        bottom: 3.4vh;
        z-index: 5;
        display: flex;
        align-items: center;
        font-size: 1.4vh;
    }
    .menu-hints i { margin: 0 1.2vh; opacity: .6; }

    .select-screen {
        position: absolute;
        inset: 0;
        color: white;
        font-family: 'Barlow Semi Condensed', sans-serif;
        font-style: italic;
        font-weight: 800;
        text-transform: uppercase;
        user-select: none;
    }

    .select-title {
        position: absolute;
        top: 0;
        left: 50%;
        transform: translateX(-50%);
        padding: 2.2vh 12vh;
        font-size: 4.2vh;
        background: radial-gradient(ellipse at center, rgba(25, 198, 240, .45), transparent 70%);
        text-shadow: 0 0 1vh rgba(0, 0, 0, .6);
    }

    /* Hit boxes over the 3D peds (same spots as before) */
    .slots { position: absolute; left: 50%; width: 152vh; height: 100%; transform: translateX(-50%); }
    .slot { position: absolute; width: 20vh; height: 52vh; cursor: pointer; }
    .slot-1 { top: 15vh; left: -.5vh; width: 22vh; height: 55vh; }
    .slot-2 { top: 13vh; left: 28vh; }
    .slot-3 { top: 10vh; left: 53vh; }
    .slot-4 { top: 10vh; left: 76.5vh; }
    .slot-5 { top: 11vh; left: 100vh; width: 20.5vh; }
    .slot-6 { top: 11vh; left: 125vh; width: 23vh; height: 55vh; }

    .select-bar { position: absolute; bottom: 4vh; left: 50%; width: 30vw; transform: translateX(-50%); text-align: center; }
    .select-bar > p { padding: .8vh; background: white; color: black; font-size: 1.8vh; }
    .select-bar > div { display: flex; height: 4.4vh; align-items: center; background: rgba(15, 18, 22, .9); font-size: 1.8vh; }
    .select-bar span { padding: 0 1.5vh; cursor: pointer; }
    .select-bar .center { flex: 1; }

    .characters-extra {
        position: absolute;
        left: 50%;
        bottom: 15vh;
        width: 25vh;
        padding: 1vh;
        transform: translateX(-50%);
        background: rgb(23 24 31);
        border-radius: .66vh;
        z-index: 2;
        text-transform: none;
        font-style: normal;
    }

    .modal {
        position: absolute;
        top: 0;
        left: 50%;
        width: 36vw;
        height: 100%;
        box-sizing: border-box;
        padding: 8vh 5vw 4vh;
        transform: translateX(-50%);
        display: flex;
        flex-direction: column;
        background: linear-gradient(135deg, #fff 60%, #eef3f6);
        color: black;
    }
    .modal h2 { text-align: center; font-size: 2.2vh; }
    .modal .sub { margin: 1vh 0 4vh; text-align: center; font-size: 1.6vh; font-style: normal; font-weight: 500; text-transform: none; }
    .modal label { display: flex; flex-direction: column; gap: .5vh; margin-bottom: 2.2vh; font-size: 1.1vh; font-style: normal; }
    .modal input {
        height: 4.4vh;
        padding: 0 1.2vh;
        border: .2vh solid #000;
        outline: none;
        background: #0c0c0c;
        color: white;
        font: 600 1.9vh 'Barlow Semi Condensed', sans-serif;
        color-scheme: dark;
    }
    .modal input:focus { background: white; color: black; color-scheme: light; }

    .toggle { display: flex; gap: 1vh; margin-bottom: 2.2vh; }
    .toggle > div { flex: 1; padding: 1vh; text-align: center; font-size: 1.6vh; border: .2vh solid #000; cursor: pointer; }
    .toggle > .active { background: #5fe3f8; }

    .error { min-height: 2vh; margin: auto 0 1vh; text-align: center; font-size: 1.5vh; color: #d32f2f; }
    .btn { margin: .8vh 2vw 0; padding: 1.1vh; text-align: center; font-size: 1.8vh; background: #0c0c0c; color: white; cursor: pointer; }
    .btn:hover { background: #5fe3f8; color: black; }
</style>
