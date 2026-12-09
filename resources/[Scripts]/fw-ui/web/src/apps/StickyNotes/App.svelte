<script>
    // Sticky note management (fw-heists client/cl_stickynotes.lua). Docked on the left so the world stays visible:
    // the note being edited is a live preview prop in the world. Look and feel: the Financials app.
    import { fly } from "svelte/transition";
    import AppWrapper from "../../components/AppWrapper.svelte";
    import { OnEvent, SetExitHandler, SendEvent } from "../../utils/Utils";

    let Resource = "fw-heists";
    const ExitData = { __resource: Resource };
    const Request = (Event, Data = {}) => new Promise((Res) => SendEvent(`StickyNotes/${Event}`, Data, (Ok, Result) => Res(Ok && Result ? Result : {}), Resource));

    const Tabs = ["Overview", "Notes", "Placement", "Text"];
    const Steps = [{ Label: "Fine", Move: 0.005, Turn: 1 }, { Label: "Normal", Move: 0.02, Turn: 5 }, { Label: "Coarse", Move: 0.1, Turn: 15 }];
    const Fonts = [["hand", "Handwriting"], ["sans", "Clean"], ["serif", "Book"], ["mono", "Typewriter"]];
    const Inks = ["#1b2a6b", "#111111", "#b3261e", "#1f7a3a"];
    const Axes = ["x", "y", "z"];

    let Visible = false, Tab = "Overview";
    let Notes = [], Banks = [], Models = [], Default = {}, MaxLength = 300, Current = null;
    let Work = null, Selected = null, Search = "", Filter = "all", Step = 1;
    let Message = "", IsError = false, Busy = false, Confirm = null;
    let BankForm = false, NewBank = { Label: "", Radius: 30 };
    let TextBox;

    $: BankById = Object.fromEntries(Banks.map((B) => [B.Id, B]));
    $: Counts = Notes.reduce((A, N) => ((A[N.Bank] = (A[N.Bank] || 0) + 1), A), {});
    $: Orphans = Notes.filter((N) => !BankById[N.Bank]);
    $: HasCode = (N) => (N.Raw?.text || "").includes("{code}");
    $: Shown = Notes.filter((N) => (Filter == "all" || (Filter == "none" ? !BankById[N.Bank] : N.Bank == Filter)) && Matches(N, Search));
    $: Missing = Banks.filter((B) => B.Robbery && !Notes.some((N) => N.Bank == B.Id && HasCode(N)));

    // ---------- Helpers ----------

    const Matches = (N, Query) => {
        Query = Query.trim().toLowerCase();
        return !Query || `#${N.Id} ${N.Raw?.text || ""} ${BankLabel(N.Bank)}`.toLowerCase().includes(Query);
    };
    const BankLabel = (Id) => BankById[Id]?.Label || "No bank";
    const Snippet = (N) => (N.Raw?.text || "").replace(/\s*\n+\s*/g, " / ").trim() || "(blank)";
    const TimeAgo = (Time) => {
        const S = Math.max(0, Math.floor(Date.now() / 1000) - Time);
        if (S < 60) return "just now";
        if (S < 3600) return `${Math.floor(S / 60)}m ago`;
        if (S < 86400) return `${Math.floor(S / 3600)}h ago`;
        return `${Math.floor(S / 86400)}d ago`;
    };
    const Flash = (Text, Error = false) => {
        Message = Text;
        IsError = Error;
        clearTimeout(Flash.Timer);
        Flash.Timer = setTimeout(() => (Message = ""), 4000);
    };
    const Sure = (Key, Fn) => {
        if (Confirm != Key) {
            Confirm = Key;
            setTimeout(() => Confirm == Key && (Confirm = null), 3000);
            return;
        }
        Confirm = null;
        Fn();
    };

    // ---------- Editing ----------

    let PushTimer = null;
    const Push = () => {
        Work = Work;
        clearTimeout(PushTimer);
        PushTimer = setTimeout(() => Request("Update", { Work }), 50);
    };

    const Edit = async (Id, To) => {
        const Result = await Request("Edit", { Id: Id ?? null });
        if (!Result.Work) return Flash("Couldn't open that note", true);
        Work = Result.Work;
        Selected = Work.Id ?? null;
        Tab = To;
    };

    const Nudge = (Kind, Axis, Sign) => {
        const S = Steps[Step];
        Work[Kind][Axis] = +(Work[Kind][Axis] + Sign * (Kind == "Pos" ? S.Move : S.Turn)).toFixed(4);
        Push();
    };

    const SetNumber = (Kind, Axis, Value) => {
        const V = parseFloat(Value);
        if (Number.isFinite(V)) Work[Kind][Axis] = V;
        Push();
    };

    const SetText = (Key, Value) => {
        Work.Raw = { ...Work.Raw, [Key]: Value };
        Push();
    };

    const Insert = (Tag) => {
        const Text = Work.Raw.text || "";
        const At = TextBox ? TextBox.selectionStart : Text.length;
        SetText("text", (Text.slice(0, At) + Tag + Text.slice(At)).slice(0, MaxLength));
        TextBox?.focus();
    };

    const Aim = async () => {
        const Result = await Request("Aim");
        if (Result.Error) return Flash(Result.Error, true);
        if (Result.Work) Work = Result.Work;
    };

    const Save = async () => {
        if (Busy) return;
        Busy = true;
        const Result = await Request("Save");
        Busy = false;
        if (!Result.Ok) return Flash(Result.Error || "Couldn't save", true);
        Flash(`Note #${Result.Note.Id} saved for everyone`);
        Selected = Result.Note.Id;
        Work = null;
        Tab = "Notes";
    };

    const Cancel = () => {
        Request("Cancel");
        Work = null;
        if (Tab == "Placement" || Tab == "Text") Tab = "Notes";
    };

    const Delete = (Id) => Sure(`note-${Id}`, async () => {
        const Result = await Request("Delete", { Id });
        if (!Result.Ok) return Flash(Result.Error || "Couldn't delete", true);
        if (Work?.Id == Id) Work = null;
        Flash(`Note #${Id} deleted`);
    });

    const AddBank = async () => {
        const Result = await Request("AddBank", { Label: NewBank.Label, Radius: +NewBank.Radius });
        if (!Result.Ok) return Flash(Result.Error || "Couldn't add the bank", true);
        Flash(`${Result.Bank.Label} added around you`);
        BankForm = false;
        NewBank = { Label: "", Radius: 30 };
    };

    const DeleteBank = (Id) => Sure(`bank-${Id}`, async () => {
        const Result = await Request("DeleteBank", { Id });
        if (!Result.Ok) return Flash(Result.Error || "Couldn't delete the bank", true);
        Flash("Bank deleted, its notes are now without a bank");
    });

    const Select = (Id) => {
        Selected = Id;
        Request("Select", { Id });
    };

    const OpenTab = (Name) => {
        if ((Name == "Placement" || Name == "Text") && !Work) return;
        Tab = Name;
    };

    // ---------- NUI ----------

    OnEvent("StickyNotes", "SetVisibility", (Data) => {
        Visible = Data.Visible;
        if (!Visible) {
            Work = null;
            Confirm = null;
            return;
        }
        Resource = ExitData.__resource = Data.Resource || Resource;
        Notes = Data.Notes || [];
        Banks = Data.Banks || [];
        Models = Data.Models || [];
        Default = Data.Default || {};
        MaxLength = Data.MaxLength || 300;
        Current = Data.Current;
        Work = Data.Work || null;
        Selected = Work?.Id ?? null;
        Tab = Data.Tab || "Overview";
        Filter = "all";
        Search = "";
        Message = "";
    });

    OnEvent("StickyNotes", "Note", (Data) => {
        Notes = Notes.filter((N) => N.Id != Data.Id);
        if (Data.Note) Notes = [Data.Note, ...Notes].sort((A, B) => B.Updated - A.Updated);
    });

    OnEvent("StickyNotes", "Banks", (Data) => (Banks = Data || []));

    SetExitHandler("", "StickyNotes/Close", () => Visible, ExitData);

    const IsField = (El) => El && El.matches && El.matches("input, textarea");
    const OnKey = (Event) => {
        if (!Visible || IsField(Event.target)) return;
        const Key = Event.key.toLowerCase();
        if (Key != "q" && Key != "e") return;
        const Open = Tabs.filter((T) => Work || (T != "Placement" && T != "Text"));
        const At = Open.indexOf(Tab);
        Tab = Open[(At + (Key == "e" ? 1 : Open.length - 1)) % Open.length];
    };
    const OnFocus = (Event, On) => IsField(Event.target) && Request("Typing", { On });
</script>

<svelte:window on:keydown={OnKey} on:focusin={(E) => OnFocus(E, true)} on:focusout={(E) => OnFocus(E, false)} />

<AppWrapper AppName="StickyNotes" Focused={Visible}>
    {#if Visible}
        <div class="root" transition:fly={{ x: -40, duration: 200 }}>
            <header>
                <div class="logo">STICKY<span>NOTES</span></div>
                <nav>
                    <span class="key">Q</span>
                    {#each Tabs as Name}
                        <button class="nav-tab" class:active={Tab == Name} class:locked={(Name == "Placement" || Name == "Text") && !Work} on:click={() => OpenTab(Name)}>{Name}</button>
                    {/each}
                    <span class="key">E</span>
                </nav>
            </header>

            <main>
                {#if Tab == "Overview"}
                    <div class="stats">
                        <div class="stat"><small>Sticky notes</small><strong>{Notes.length}</strong></div>
                        <div class="stat"><small>Banks with notes</small><strong>{Object.keys(Counts).filter((Id) => BankById[Id]).length}</strong></div>
                        <div class="stat"><small>Password notes</small><strong>{Notes.filter(HasCode).length}</strong></div>
                    </div>

                    {#if Missing.length > 0 || Orphans.length > 0}
                        <div class="warn">
                            {#each Missing as B}<p><b>{B.Label}</b> has no note with <code>{"{code}"}</code>: robbers can't find the password.</p>{/each}
                            {#if Orphans.length > 0}<p><b>{Orphans.length}</b> note(s) without a bank: give them one under Notes → No bank.</p>{/if}
                        </div>
                    {/if}

                    <button class="primary" on:click={() => Edit(null, "Placement")}>New note here</button>

                    <h2 class="section">Recently changed</h2>
                    <div class="rows">
                        {#each Notes.slice(0, 5) as N (N.Id)}
                            <button class="row" class:selected={Selected == N.Id} on:click={() => Select(N.Id)} on:dblclick={() => Edit(N.Id, "Text")}>
                                <div class="desc"><strong>#{N.Id} · {Snippet(N)}</strong><span>{BankLabel(N.Bank)} · {TimeAgo(N.Updated)}</span></div>
                            </button>
                        {:else}
                            <p class="empty">No notes yet.</p>
                        {/each}
                    </div>

                    <h2 class="section">Banks</h2>
                    <div class="rows">
                        {#each Banks as B (B.Id)}
                            <div class="row bank" class:current={Current == B.Id}>
                                <div class="desc">
                                    <strong>{B.Label}</strong>
                                    <span>{Counts[B.Id] || 0} notes{B.Robbery ? " · password robbery" : ""}{B.Custom ? " · custom" : ""}{Current == B.Id ? " · you're here" : ""}</span>
                                </div>
                                <div class="actions">
                                    <button class="ghost" on:click={() => { Filter = B.Id; Tab = "Notes"; }}>View</button>
                                    {#if B.Custom}<button class="ghost danger" on:click={() => DeleteBank(B.Id)}>{Confirm == `bank-${B.Id}` ? "Sure?" : "Delete"}</button>{/if}
                                </div>
                            </div>
                        {/each}
                    </div>

                    {#if BankForm}
                        <div class="form" transition:fly={{ y: 10, duration: 150 }}>
                            <label><span>Bank name</span><div class="field"><input maxlength="40" placeholder="e.g. Maze Bank Arena" bind:value={NewBank.Label} /></div></label>
                            <label><span>Area around you (metres)</span><div class="field"><input type="number" min="5" max="150" bind:value={NewBank.Radius} /><i>m</i></div></label>
                            <div class="pair"><button class="ghost" on:click={() => (BankForm = false)}>Cancel</button><button class="primary" on:click={AddBank}>Add bank</button></div>
                        </div>
                    {:else}
                        <button class="ghost wide" on:click={() => (BankForm = true)}>+ Custom bank here</button>
                    {/if}
                {:else if Tab == "Notes"}
                    <input class="search" type="text" placeholder="Search notes..." bind:value={Search} />
                    <div class="chips wrap">
                        <button class="chip" class:active={Filter == "all"} on:click={() => (Filter = "all")}>All {Notes.length}</button>
                        {#each Banks.filter((B) => Counts[B.Id]) as B (B.Id)}
                            <button class="chip" class:active={Filter == B.Id} on:click={() => (Filter = B.Id)}>{B.Label} {Counts[B.Id]}</button>
                        {/each}
                        {#if Orphans.length > 0}<button class="chip warn-chip" class:active={Filter == "none"} on:click={() => (Filter = "none")}>No bank {Orphans.length}</button>{/if}
                    </div>

                    <div class="rows">
                        {#each Shown as N (N.Id)}
                            <div class="row note" class:selected={Selected == N.Id} on:click={() => Select(N.Id)} on:keyup>
                                <div class="desc">
                                    <strong>#{N.Id} · {Snippet(N)}</strong>
                                    <span>{BankLabel(N.Bank)}{HasCode(N) ? " · password note" : ""} · {TimeAgo(N.Updated)}</span>
                                </div>
                                <div class="actions">
                                    <button class="ghost" on:click|stopPropagation={() => Edit(N.Id, "Placement")}>Move</button>
                                    <button class="ghost" on:click|stopPropagation={() => Edit(N.Id, "Text")}>Text</button>
                                    <button class="ghost" on:click|stopPropagation={() => Request("Goto", { Id: N.Id })}>Go to</button>
                                    <button class="ghost danger" on:click|stopPropagation={() => Delete(N.Id)}>{Confirm == `note-${N.Id}` ? "Sure?" : "Delete"}</button>
                                </div>
                            </div>
                        {:else}
                            <p class="empty">No notes match.</p>
                        {/each}
                    </div>
                {:else if Tab == "Placement" && Work}
                    <div class="form-head"><h2>{Work.Id ? `Note #${Work.Id}` : "New note"}</h2><p>The note in the world is the preview. Hold right mouse to look around.</p></div>

                    <h2 class="section">Bank</h2>
                    <div class="chips wrap">
                        {#each Banks as B (B.Id)}
                            <button class="chip" class:active={Work.Bank == B.Id} on:click={() => { Work.Bank = B.Id; Push(); }}>{B.Label}</button>
                        {/each}
                    </div>
                    {#if Models.length > 1}
                        <h2 class="section">Prop</h2>
                        <div class="chips wrap">
                            {#each Models as M}<button class="chip" class:active={Work.Model == M} on:click={() => { Work.Model = M; Push(); }}>{M}</button>{/each}
                        </div>
                    {/if}

                    <button class="primary" on:click={Aim}>Place where I aim</button>

                    <div class="steps">
                        <span>Step</span>
                        {#each Steps as S, I}<button class="chip" class:active={Step == I} on:click={() => (Step = I)}>{S.Label}</button>{/each}
                    </div>

                    {#each [["Pos", "Position", "m"], ["Rot", "Rotation", "°"]] as [Kind, Title, Unit]}
                        <h2 class="section">{Title}</h2>
                        {#each Axes as Axis}
                            <div class="axis">
                                <b>{Axis.toUpperCase()}</b>
                                <button class="ghost" on:click={() => Nudge(Kind, Axis, -1)}>−</button>
                                <div class="field"><input type="number" step={Kind == "Pos" ? 0.001 : 0.5} value={(+Work[Kind][Axis]).toFixed(Kind == "Pos" ? 3 : 1)} on:change={(E) => SetNumber(Kind, Axis, E.target.value)} /><i>{Unit}</i></div>
                                <button class="ghost" on:click={() => Nudge(Kind, Axis, 1)}>+</button>
                            </div>
                        {/each}
                    {/each}
                {:else if Tab == "Text" && Work}
                    <div class="form-head"><h2>{Work.Id ? `Note #${Work.Id}` : "New note"} · text</h2><p>Shows on the note right away. Others see it once you save.</p></div>

                    <label>
                        <span>Text</span>
                        <textarea bind:this={TextBox} maxlength={MaxLength} value={Work.Raw.text} on:input={(E) => SetText("text", E.target.value)} placeholder="Write on the note..." />
                        <small class="count">{(Work.Raw.text || "").length} / {MaxLength}</small>
                    </label>
                    <div class="chips wrap">
                        <button class="chip outline" on:click={() => Insert("{code}")}>+ {"{code}"}</button>
                        <button class="chip outline" on:click={() => Insert("{serviced}")}>+ {"{serviced}"}</button>
                        <span class="hint">Filled in by the robbery: one note gets the terminal password.</span>
                    </div>

                    <h2 class="section">Size <em>{Work.Raw.size}</em></h2>
                    <input class="range" type="range" min="8" max="160" value={Work.Raw.size} on:input={(E) => SetText("size", +E.target.value)} />

                    <h2 class="section">Style</h2>
                    <div class="chips wrap">
                        {#each [["left", "Left"], ["center", "Center"], ["right", "Right"]] as [V, L]}<button class="chip" class:active={Work.Raw.align == V} on:click={() => SetText("align", V)}>{L}</button>{/each}
                        <button class="chip" class:active={Work.Raw.bold} on:click={() => SetText("bold", !Work.Raw.bold)}><b>Bold</b></button>
                        <button class="chip" class:active={Work.Raw.italic} on:click={() => SetText("italic", !Work.Raw.italic)}><i>Italic</i></button>
                    </div>
                    <div class="chips wrap">
                        {#each Fonts as [V, L]}<button class="chip" class:active={Work.Raw.font == V} on:click={() => SetText("font", V)}>{L}</button>{/each}
                    </div>

                    <h2 class="section">Ink</h2>
                    <div class="colors">
                        {#each Inks as C}<button class="swatch" class:active={Work.Raw.color == C} style="background: {C}" on:click={() => SetText("color", C)} />{/each}
                        <input type="color" value={Work.Raw.color} on:input={(E) => SetText("color", E.target.value)} />
                    </div>

                    <h2 class="section">Paper</h2>
                    <div class="colors">
                        <button class="chip" class:active={Work.Raw.background == "transparent"} on:click={() => SetText("background", "transparent")}>The note itself</button>
                        <button class="chip" class:active={Work.Raw.background != "transparent"} on:click={() => SetText("background", Work.Raw.background != "transparent" ? Work.Raw.background : "#fff4a3")}>Colour</button>
                        {#if Work.Raw.background != "transparent"}<input type="color" value={Work.Raw.background} on:input={(E) => SetText("background", E.target.value)} />{/if}
                    </div>

                    <div class="pair">
                        <button class="ghost" on:click={() => SetText("text", "")}>Clear text</button>
                        <button class="ghost" on:click={() => { Work.Raw = { ...Default }; Push(); }}>Default text</button>
                    </div>
                {/if}
            </main>

            {#if Message}<p class="message" class:error={IsError} transition:fly={{ y: 6, duration: 150 }}>{Message}</p>{/if}

            <footer>
                {#if Work}
                    <span class="editing">Editing {Work.Id ? `#${Work.Id}` : "a new note"}</span>
                    <button class="ghost" on:click={Cancel}>Cancel</button>
                    <button class="primary" disabled={Busy || !Work.Bank} on:click={Save}>{Busy ? "Saving..." : "Save"}</button>
                {:else}
                    <div class="hints"><span><kbd>Q</kbd><kbd>E</kbd> tabs</span><span><kbd>RMB</kbd> look</span><span><kbd>ESC</kbd> close</span></div>
                {/if}
            </footer>
        </div>
    {/if}
</AppWrapper>

<style>
    .root {
        --u: calc(100vh / 1080);
        --green: #22a54b;
        --line: rgba(255, 255, 255, 0.06);

        position: absolute;
        top: calc(40 * var(--u));
        left: calc(40 * var(--u));
        bottom: calc(40 * var(--u));
        width: calc(620 * var(--u));
        display: flex;
        flex-direction: column;
        box-sizing: border-box;
        padding: calc(26 * var(--u)) calc(28 * var(--u)) calc(20 * var(--u));
        overflow: hidden;
        font-family: "Barlow Semi Condensed", Roboto, sans-serif;
        color: #fff;
        background: radial-gradient(ellipse at 50% 0%, rgba(20, 30, 22, 0.55), transparent 70%), rgba(6, 7, 6, 0.92);
        backdrop-filter: blur(6px);
        border-radius: calc(6 * var(--u));
    }

    .root :global(button), .root input, .root textarea { font-family: inherit; }

    /* ---------- Header ---------- */
    header { display: flex; flex-direction: column; gap: calc(16 * var(--u)); margin-bottom: calc(18 * var(--u)); }
    .logo { font-size: calc(40 * var(--u)); font-style: italic; font-weight: 800; line-height: 1; letter-spacing: -0.04em; }
    .logo span { color: var(--green); margin-left: calc(8 * var(--u)); }
    nav { display: flex; align-items: center; gap: calc(8 * var(--u)); }
    .key {
        display: grid; place-items: center; width: calc(30 * var(--u)); height: calc(30 * var(--u));
        border: 1px solid rgba(255, 255, 255, 0.55); border-radius: calc(4 * var(--u));
        font-size: calc(15 * var(--u)); font-style: italic; font-weight: 700;
    }
    .nav-tab {
        height: calc(34 * var(--u)); padding: 0 calc(12 * var(--u)); border: 0; border-radius: calc(4 * var(--u));
        background: transparent; font-size: calc(16 * var(--u)); font-weight: 700; letter-spacing: 0.02em;
        text-transform: uppercase; color: rgba(255, 255, 255, 0.9); cursor: pointer;
    }
    .nav-tab.active { background: var(--green); color: #fff; }
    .nav-tab.locked { opacity: 0.3; cursor: not-allowed; }

    /* ---------- Content ---------- */
    main { flex: 1; min-height: 0; overflow-y: auto; scrollbar-width: none; display: flex; flex-direction: column; gap: calc(12 * var(--u)); }
    main::-webkit-scrollbar { display: none; }
    .section { margin: calc(8 * var(--u)) 0 0; font-size: calc(14 * var(--u)); font-weight: 700; letter-spacing: 0.06em; text-transform: uppercase; color: rgba(255, 255, 255, 0.55); }
    .section em { font-style: normal; color: #fff; margin-left: calc(6 * var(--u)); }

    .stats { display: grid; grid-template-columns: repeat(3, 1fr); gap: calc(10 * var(--u)); }
    .stat { padding: calc(14 * var(--u)) calc(16 * var(--u)); border-radius: calc(8 * var(--u)); background: rgba(255, 255, 255, 0.04); }
    .stat small { display: block; font-size: calc(13 * var(--u)); font-weight: 700; text-transform: uppercase; color: rgba(255, 255, 255, 0.55); }
    .stat strong { font-size: calc(34 * var(--u)); font-weight: 700; line-height: 1.1; }

    .warn { padding: calc(12 * var(--u)) calc(16 * var(--u)); border-left: calc(3 * var(--u)) solid #f2a365; background: rgba(242, 163, 101, 0.08); font-size: calc(15 * var(--u)); color: rgba(255, 255, 255, 0.85); }
    .warn p + p { margin-top: calc(6 * var(--u)); }
    code { font-family: "Roboto Mono", monospace; color: #f2a365; }

    .search {
        flex: none; height: calc(44 * var(--u)); padding: 0 calc(18 * var(--u)); border: 1px solid var(--line); border-radius: calc(6 * var(--u));
        background: #181818; font-size: calc(19 * var(--u)); color: #fff; outline: 0;
    }
    .search::placeholder { color: rgba(255, 255, 255, 0.45); }
    .search:focus { border-color: var(--green); }

    .chips { display: flex; gap: calc(8 * var(--u)); overflow-x: auto; scrollbar-width: none; flex: none; }
    .chips.wrap { flex-wrap: wrap; }
    .chip {
        height: calc(32 * var(--u)); padding: 0 calc(16 * var(--u)); border: 0; border-radius: 999px; flex: none;
        background: #060606; font-size: calc(14 * var(--u)); font-weight: 700; text-transform: uppercase; white-space: nowrap; color: #fff; cursor: pointer;
    }
    .chip.active { background: var(--green); }
    .chip.outline { background: transparent; border: 1px solid rgba(255, 255, 255, 0.2); text-transform: none; }
    .chip.warn-chip:not(.active) { color: #f2a365; }
    .hint { align-self: center; font-size: calc(14 * var(--u)); color: rgba(255, 255, 255, 0.5); }

    .rows { display: flex; flex-direction: column; flex: none; }
    .row {
        display: flex; align-items: center; justify-content: space-between; gap: calc(10 * var(--u));
        width: 100%; min-height: calc(62 * var(--u)); padding: calc(8 * var(--u)) calc(14 * var(--u)); box-sizing: border-box;
        border: 0; border-left: calc(3 * var(--u)) solid transparent; border-bottom: 1px solid var(--line);
        background: transparent; text-align: left; color: #fff; cursor: pointer;
    }
    .row:hover { background: rgba(255, 255, 255, 0.04); }
    .row.selected { border-left-color: var(--green); background: #171717; }
    .row.bank { cursor: default; }
    .row.current { border-left-color: rgba(34, 165, 75, 0.5); }
    .desc { min-width: 0; }
    .desc strong { display: block; font-size: calc(18 * var(--u)); font-weight: 600; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
    .desc span { font-size: calc(13 * var(--u)); color: rgba(255, 255, 255, 0.55); }
    .actions { display: flex; gap: calc(6 * var(--u)); flex: none; }
    .empty { margin: calc(24 * var(--u)) 0; text-align: center; font-size: calc(17 * var(--u)); color: rgba(255, 255, 255, 0.45); }

    /* ---------- Forms (Financials ActionForm) ---------- */
    .form { display: flex; flex-direction: column; gap: calc(12 * var(--u)); padding: calc(14 * var(--u)); border-radius: calc(8 * var(--u)); background: rgba(255, 255, 255, 0.03); }
    .form-head h2 { margin: 0; font-size: calc(26 * var(--u)); font-weight: 700; text-transform: uppercase; }
    .form-head p { margin: calc(4 * var(--u)) 0 0; font-size: calc(15 * var(--u)); color: rgba(255, 255, 255, 0.5); }
    label { display: flex; flex-direction: column; gap: calc(8 * var(--u)); }
    label > span { font-size: calc(14 * var(--u)); font-weight: 600; letter-spacing: 0.06em; text-transform: uppercase; color: rgba(255, 255, 255, 0.55); }
    .field {
        flex: 1; display: flex; align-items: center; gap: calc(10 * var(--u)); height: calc(42 * var(--u)); padding: 0 calc(14 * var(--u));
        border: 1px solid rgba(255, 255, 255, 0.07); border-radius: calc(8 * var(--u)); background: rgba(255, 255, 255, 0.04); transition: border-color 150ms;
    }
    .field:focus-within, textarea:focus { border-color: var(--green); }
    .field i { font-style: normal; font-weight: 700; color: var(--green); }
    .field input { flex: 1; min-width: 0; border: 0; outline: 0; background: transparent; font-size: calc(18 * var(--u)); color: #fff; }
    input::placeholder, textarea::placeholder { color: rgba(255, 255, 255, 0.28); }
    input[type="number"]::-webkit-inner-spin-button { display: none; }
    textarea {
        height: calc(150 * var(--u)); padding: calc(12 * var(--u)) calc(14 * var(--u)); resize: none; outline: 0;
        border: 1px solid rgba(255, 255, 255, 0.07); border-radius: calc(8 * var(--u)); background: rgba(255, 255, 255, 0.04);
        font-size: calc(18 * var(--u)); line-height: 1.35; color: #fff; transition: border-color 150ms;
    }
    .count { align-self: flex-end; font-size: calc(13 * var(--u)); color: rgba(255, 255, 255, 0.45); }

    .steps { display: flex; align-items: center; gap: calc(8 * var(--u)); }
    .steps > span { margin-right: calc(4 * var(--u)); font-size: calc(14 * var(--u)); font-weight: 700; text-transform: uppercase; color: rgba(255, 255, 255, 0.55); }
    .axis { display: flex; align-items: center; gap: calc(8 * var(--u)); }
    .axis b { width: calc(18 * var(--u)); font-size: calc(18 * var(--u)); color: rgba(255, 255, 255, 0.7); }
    .axis .ghost { width: calc(42 * var(--u)); height: calc(42 * var(--u)); padding: 0; font-size: calc(22 * var(--u)); }

    .range { width: 100%; accent-color: var(--green); flex: none; }
    .colors { display: flex; align-items: center; gap: calc(10 * var(--u)); }
    .swatch { width: calc(30 * var(--u)); height: calc(30 * var(--u)); border: 2px solid transparent; border-radius: 50%; cursor: pointer; }
    .swatch.active { border-color: #fff; }
    input[type="color"] { flex: none; width: calc(44 * var(--u)); height: calc(32 * var(--u)); padding: 0; border-radius: calc(4 * var(--u)); background: transparent; cursor: pointer; }

    /* ---------- Buttons ---------- */
    .primary, .ghost {
        height: calc(44 * var(--u)); padding: 0 calc(18 * var(--u)); border-radius: calc(8 * var(--u)); flex: none;
        font-size: calc(16 * var(--u)); font-weight: 700; letter-spacing: 0.06em; text-transform: uppercase; color: #fff; cursor: pointer;
        transition: background 150ms, opacity 150ms;
    }
    .primary { border: 0; background: var(--green); }
    .primary:hover:not(:disabled) { background: #2cbf5a; }
    .primary:disabled { opacity: 0.35; cursor: not-allowed; }
    .ghost { border: 1px solid rgba(255, 255, 255, 0.2); background: transparent; }
    .ghost:hover { background: rgba(255, 255, 255, 0.06); }
    .ghost.danger { border-color: rgba(229, 72, 77, 0.6); color: #ff8a8e; }
    .row .ghost { height: calc(30 * var(--u)); padding: 0 calc(10 * var(--u)); font-size: calc(12 * var(--u)); border-radius: calc(4 * var(--u)); }
    .ghost.wide { width: 100%; }
    .pair { display: grid; grid-template-columns: 1fr 1fr; gap: calc(10 * var(--u)); }

    /* ---------- Footer ---------- */
    .message { margin: calc(10 * var(--u)) 0 0; padding: calc(10 * var(--u)) calc(14 * var(--u)); border-radius: calc(6 * var(--u)); background: rgba(34, 165, 75, 0.15); font-size: calc(16 * var(--u)); }
    .message.error { background: rgba(229, 72, 77, 0.15); color: #ff8a8e; }
    footer { display: flex; align-items: center; justify-content: flex-end; gap: calc(10 * var(--u)); padding-top: calc(14 * var(--u)); border-top: 1px solid var(--line); margin-top: calc(12 * var(--u)); }
    .editing { margin-right: auto; font-size: calc(16 * var(--u)); font-weight: 700; text-transform: uppercase; color: rgba(255, 255, 255, 0.7); }
    .hints { display: flex; gap: calc(16 * var(--u)); margin-right: auto; font-size: calc(15 * var(--u)); font-style: italic; font-weight: 700; text-transform: uppercase; }
    .hints span { display: flex; align-items: center; gap: calc(6 * var(--u)); }
    kbd {
        display: grid; place-items: center; min-width: calc(30 * var(--u)); height: calc(28 * var(--u)); padding: 0 calc(6 * var(--u)); box-sizing: border-box;
        border: 1px solid rgba(255, 255, 255, 0.55); border-radius: calc(4 * var(--u)); background: #0a0a0a; font: inherit; font-size: calc(13 * var(--u));
    }
</style>
