// Drill minigame (client/cl_drill.lua). Open index.html?drill in a browser for a preview.
(() => {
    const Rules = {
        Speed: 6.5,                            // % depth per second
        Drain: { Lubricant: 9, Coolant: 7 },   // % per second of drilling
        Low: 30,                               // below this % the bit starts to wear out
        Dry: { Lubricant: 8, Coolant: 10 },    // extra wear (% per second) when completely empty
        Wear: 0.6,                             // % per second of normal drilling
        Pin: { Width: 7, Speed: 0.4, Drain: 1.5, Wear: 3 }, // multipliers while drilling through a pin
        Refill: 80,                            // % per second, no drilling meanwhile
    };
    const Pins = [29, 51, 73, 95];             // depth of the pins
    const Entry = 121, Travel = 181;           // px in the drawing: tip of the bit at 0% depth, distance to 100%
    const Refills = { KeyQ: 'Lubricant', KeyE: 'Coolant' };

    const Root = document.querySelector('.drill-container');
    const PinX = Depth => Entry + Travel * Depth / 100;
    Root.innerHTML = `
        <div class="drill-view">
            <svg viewBox="0 0 370 88">
                <defs>
                    <pattern id="drill-hatch" width="6" height="6" patternUnits="userSpaceOnUse" patternTransform="rotate(45)">
                        <rect width="6" height="6" fill="#39444b"/><rect width="1.5" height="6" fill="#566169"/>
                    </pattern>
                    <pattern id="drill-flute" width="9" height="12" patternUnits="userSpaceOnUse">
                        <rect width="9" height="12" fill="#d9dee1"/><path d="M0 12 5 0h4L4 12z" fill="#7d878d"/>
                    </pattern>
                    <linearGradient id="drill-steel" x2="0" y2="1"><stop stop-color="#7b868d"/><stop offset=".4" stop-color="#c3cacf"/><stop offset="1" stop-color="#59636a"/></linearGradient>
                </defs>
                <rect x="121" y="3" width="242" height="78" fill="#39444b" stroke="#5a666e"/>
                <rect x="139" y="5" width="196" height="57" fill="#28323a"/>
                <rect x="139" y="62" width="196" height="5" fill="#0b0f12"/>
                <rect class="drill-hole" x="121" y="37" height="14" width="0" fill="#0b0f12"/>
                <rect x="121" y="3" width="18" height="78" fill="url(#drill-hatch)" opacity=".75"/>
                <rect x="335" y="3" width="28" height="78" fill="url(#drill-hatch)"/>
                <circle cx="130" cy="16" r="3.2" fill="#cfd6da"/><circle cx="130" cy="72" r="3.2" fill="#cfd6da"/>
                <path d="M139 30H335" stroke="#d9a520" stroke-dasharray="4 2"/>
                ${Pins.map(Depth => `<g class="drill-pin" transform="translate(${PinX(Depth)} 0)">
                    <rect x="-5.5" y="7" width="11" height="16" fill="#11171b"/>
                    <path class="drill-spring" d="M-3 9 3 12-3 15 3 18-3 21" fill="none" stroke="#c3cacf"/>
                    <path class="drill-pin-top" d="M-4 23H4V37H-4z" fill="#eef1f2"/>
                    <path class="drill-pin-low" d="M-4 37H4V51L0 56-4 51z" fill="#cdd4d8"/>
                </g>`).join('')}
                <path d="M157 82v3M175 82v2M193 82v3M211 82v2M229 82v3M247 82v2M265 82v3M283 82v2M301 82v3" stroke="#7b868d"/>
                <g class="drill-bit">
                    <rect x="-194" y="34" width="24" height="20" rx="1" fill="url(#drill-steel)"/>
                    <path d="M-188 34v20M-182 34v20M-176 34v20" stroke="#4a545a"/>
                    <path d="M-170 38H-8L0 44-8 50H-170z" fill="#7d878d"/>
                    <svg x="-170" y="38" width="163" height="12"><rect class="drill-flutes" x="-9" width="181" height="12" fill="url(#drill-flute)"/></svg>
                    <g class="drill-sparks" stroke="#ffd35a" stroke-linecap="round"><path d="M2 40l7-6"/><path d="M3 44h8"/><path d="M2 48l6 6"/><path d="M-3 35l3-7"/><path d="M-3 53l2 7"/></g>
                </g>
            </svg>
            <div class="drill-depth"><b></b>% <span>Depth</span></div>
        </div>
        <div class="drill-gauges">${['Lubricant', 'Coolant', 'Condition'].map(Name =>
            `<div class="drill-gauge" data-gauge="${Name}"><span>${Name}</span><b></b><div><i></i></div></div>`).join('')}
        </div>`;

    const Bit = Root.querySelector('.drill-bit');
    const Hole = Root.querySelector('.drill-hole');
    const DepthText = Root.querySelector('.drill-depth b');
    const PinElements = [...Root.querySelectorAll('.drill-pin')];
    const Gauges = [...Root.querySelectorAll('.drill-gauge')].map(Element => ({
        Name: Element.dataset.gauge, Element, Text: Element.querySelector('b'), Bar: Element.querySelector('i'),
    }));

    let Game = null;

    const Post = (Name, Data = {}) => fetch(`https://fw-minigames/Minigames/Drill/${Name}`, { method: 'POST', body: JSON.stringify(Data) }).catch(() => {});

    const Render = () => {
        Bit.setAttribute('transform', `translate(${PinX(Game.Depth)} ${Game.Drilling ? Math.random() - 0.5 : 0})`);
        Hole.setAttribute('width', Travel * Game.Depth / 100);
        DepthText.textContent = Math.floor(Game.Depth);
        for (const { Name, Element, Text, Bar } of Gauges) {
            Text.textContent = `${Math.ceil(Game[Name])}%`;
            Bar.style.width = `${Game[Name]}%`;
            Element.classList.toggle('low', Game[Name] < Rules.Low);
        }
    };

    const InPin = () => Pins.some(Depth => Math.abs(Game.Depth - Depth) < Rules.Pin.Width / 2);

    // Sound and effects in the game follow this
    const SetDrilling = Drilling => {
        const State = { Drilling, Pin: Drilling && InPin(), Hot: Drilling && Math.min(Game.Lubricant, Game.Coolant) < Rules.Low };
        const Key = JSON.stringify(State);
        if (Game.State === Key) return;
        Game.State = Key;
        Game.Drilling = Drilling;
        Root.classList.toggle('drilling', Drilling);
        Post('State', State);
    };

    // Short spray of liquid
    let Audio;
    const Spray = Pitch => {
        Audio = Audio || new AudioContext();
        const Length = 0.9, Rate = Audio.sampleRate;
        const Noise = new AudioBuffer({ length: Rate * Length, sampleRate: Rate });
        Noise.getChannelData(0).forEach((_, I, Samples) => { Samples[I] = Math.random() * 2 - 1; });
        const Source = new AudioBufferSourceNode(Audio, { buffer: Noise });
        const Filter = new BiquadFilterNode(Audio, { type: 'bandpass', frequency: Pitch, Q: 1.2 });
        const Volume = new GainNode(Audio, { gain: 0 });
        Volume.gain.linearRampToValueAtTime(0.06, Audio.currentTime + 0.05);
        Volume.gain.linearRampToValueAtTime(0, Audio.currentTime + Length);
        Source.connect(Filter).connect(Volume).connect(Audio.destination);
        Source.start();
    };

    const Close = () => {
        if (!Game) return;
        cancelAnimationFrame(Game.Frame);
        Game = null;
        Root.classList.remove('active', 'drilling');
    };

    const Finish = (Success, Broken = false) => {
        SetDrilling(false);
        Close();
        Post('Finish', { Success, Broken });
    };

    const Drill = Time => {
        const Pin = InPin() ? Rules.Pin : { Speed: 1, Drain: 1, Wear: 1 };
        let Wear = Rules.Wear * Pin.Wear;
        for (const Tank in Rules.Drain) {
            Game[Tank] = Math.max(0, Game[Tank] - Rules.Drain[Tank] * Pin.Drain * Game.Drain * Time);
            Wear += Rules.Dry[Tank] * Math.max(0, 1 - Game[Tank] / Rules.Low);
        }
        Game.Depth = Math.min(100, Game.Depth + Rules.Speed * Pin.Speed * Game.Speed * Time);
        Game.Condition = Math.max(0, Game.Condition - Wear * Game.Wear * Time);

        while (Game.Depth > Pins[Game.Broken] + Rules.Pin.Width / 2) {
            PinElements[Game.Broken++].classList.add('broken');
            Post('Pin');
        }
    };

    const Tick = Now => {
        const Time = Math.min((Now - Game.Last) / 1000, 0.1);
        Game.Last = Now;
        Game.Frame = requestAnimationFrame(Tick);

        if (Game.Refill) {
            Game[Game.Refill] = Math.min(100, Game[Game.Refill] + Rules.Refill * Time);
            if (Game[Game.Refill] === 100) Game.Refill = null;
        }
        SetDrilling(Game.Holding && !Game.Refill);
        if (Game.Drilling) Drill(Time);
        Render();

        if (Game.Condition === 0) Finish(false, true);
        else if (Game.Depth === 100) Finish(true);
    };

    const Start = ({ Speed = 1, Drain = 1, Wear = 1 }) => {
        Close();
        Game = { Speed, Drain, Wear, Depth: 0, Lubricant: 100, Coolant: 100, Condition: 100, Broken: 0, Holding: false, Drilling: false, Refill: null, Last: performance.now() };
        PinElements.forEach(Element => Element.classList.remove('broken'));
        Root.classList.add('active');
        Game.Frame = requestAnimationFrame(Tick);
    };

    window.addEventListener('message', ({ data }) => {
        if (data.action === 'StartDrillMinigame') Start(data);
        else if (data.action === 'StopDrillMinigame') Close();
    });

    document.addEventListener('keydown', Event => {
        if (!Game || Event.repeat) return;
        if (Event.code === 'Space') Game.Holding = true;
        else if (Event.code === 'Escape') Finish(false);
        else if (Refills[Event.code] && !Game.Refill && Game[Refills[Event.code]] < 100) {
            Game.Refill = Refills[Event.code];
            Spray(Game.Refill === 'Coolant' ? 3200 : 1400);
        }
    });
    document.addEventListener('keyup', Event => { if (Game && Event.code === 'Space') Game.Holding = false; });
    window.addEventListener('blur', () => { if (Game) Game.Holding = false; });

    if (location.search === '?drill') Start({});
})();
