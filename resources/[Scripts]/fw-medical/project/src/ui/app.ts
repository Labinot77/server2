interface Label { id: string; x: number; y: number; visible: boolean; title: string; sub: string; color: string; selected: boolean; }
interface Banner { visible: boolean; dead?: boolean; title?: string; sub?: string; timer?: string; hint?: string; }
interface Keybinds { visible: boolean; heal?: string; next?: string; close?: string; }

const $ = <T extends HTMLElement>(Sel: string, Root: ParentNode = document) => Root.querySelector(Sel) as T;
const LabelRoot = $('#labels'), BannerEl = $('#banner'), KeybindEl = $('#keybinds');
const Labels = new Map<string, HTMLElement>();

const SetText = (El: HTMLElement, Text = '') => { if (El.textContent != Text) El.textContent = Text; };

const CreateLabel = (Id: string) => {
    const El = document.createElement('div');
    El.className = 'label';
    El.innerHTML = '<div class="marker"></div><div class="card"><div class="text"><div class="title"></div><div class="sub"></div></div></div>';
    LabelRoot.appendChild(El);
    Labels.set(Id, El);
    return El;
};

const RenderLabels = (Data: Label[]) => {
    const Seen = new Set(Data.map(L => L.id));
    for (const [Id, El] of Labels) if (!Seen.has(Id)) { El.remove(); Labels.delete(Id); }

    for (const L of Data) {
        const El = Labels.get(L.id) ?? CreateLabel(L.id);
        El.style.left = `${L.x * 100}%`;
        El.style.top = `${L.y * 100}%`;
        El.style.opacity = L.visible ? '1' : '0';
        El.style.setProperty('--c', L.color);
        El.classList.toggle('selected', L.selected);
        SetText($('.title', El), L.title);
        SetText($('.sub', El), L.sub);
    }
};

const RenderBanner = (Data: Banner) => {
    BannerEl.classList.toggle('hidden', !Data.visible);
    if (!Data.visible) return;
    SetText($('.title', BannerEl), Data.title);
    SetText($('.sub', BannerEl), Data.sub);
    SetText($('.timer', BannerEl), Data.timer);
    SetText($('.hint', BannerEl), Data.hint);
};

const RenderKeybinds = (Data: Keybinds) => {
    KeybindEl.classList.toggle('hidden', !Data.visible);
    for (const Key of ['heal', 'next', 'close'] as const) if (Data[Key]) SetText($(`[data-key="${Key}"]`, KeybindEl), Data[Key]);
};

const Handlers: Record<string, (Data: any) => void> = { labels: RenderLabels, banner: RenderBanner, keybinds: RenderKeybinds };

window.addEventListener('message', (Event: MessageEvent<{ action: string; data: unknown }>) => Handlers[Event.data?.action]?.(Event.data.data));
