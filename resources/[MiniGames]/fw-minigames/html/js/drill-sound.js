// Drill sounds: your own drill (js/drill.js) and the ones nearby (client/cl_drill.lua sends state + volume)
// drill.ogg: loop from "Corded Drill Drilling Into Metal Bar" by shelbyshark (CC0, freesound.org/s/501176)
const DrillSound = (() => {
    const Loudness = 0.16; // of every drill sound (0-1)
    const Files = { drill: 'drill', pin: 'drill-pin', break: 'drill-break' };
    const Pitch = { drill: 1, pin: 0.78 }; // the motor drops while it chews through a pin
    const Drills = {};                      // [player] = { Source, Volume }
    const Buffers = {};
    let Audio, Output;

    const Ready = () => {
        if (!Audio) {
            Audio = new AudioContext();
            Output = new GainNode(Audio, { gain: Loudness });
            Output.connect(Audio.destination);
        }
        if (Audio.state === 'suspended') Audio.resume();
        return Audio;
    };

    const Load = Name => Buffers[Name] = Buffers[Name] || fetch(`./sounds/${Files[Name]}.ogg`)
        .then(Response => Response.arrayBuffer()).then(Data => Ready().decodeAudioData(Data));

    const Play = async (Name, Volume = 0.6) => {
        const Source = new AudioBufferSourceNode(Ready(), { buffer: await Load(Name) });
        Source.connect(new GainNode(Audio, { gain: Volume })).connect(Output);
        Source.start();
    };

    // State: 'drill' | 'pin' | false
    const Set = async (Player, State, Volume = 1) => {
        let Drill = Drills[Player];
        if (!State) {
            if (!Drill) return;
            delete Drills[Player];
            if (!Drill.Source) return; // stopped while loading
            const Now = Audio.currentTime;
            Drill.Source.playbackRate.setTargetAtTime(0.25, Now, 0.12); // spins down
            Drill.Gain.gain.setTargetAtTime(0, Now, 0.09);
            return Drill.Source.stop(Now + 0.6);
        }
        if (!Drill) {
            Drill = Drills[Player] = { State, Volume };
            const Buffer = await Load('drill');
            if (Drills[Player] !== Drill) return;
            Drill.Source = new AudioBufferSourceNode(Ready(), { buffer: Buffer, loop: true, playbackRate: 0.35 });
            Drill.Gain = new GainNode(Audio, { gain: 0 });
            Drill.Source.connect(Drill.Gain).connect(Output);
            Drill.Source.start(0, Math.random() * Buffer.duration);
        } else {
            Object.assign(Drill, { State, Volume });
            if (!Drill.Source) return;
        }
        Drill.Source.playbackRate.setTargetAtTime(Pitch[Drill.State], Audio.currentTime, 0.08);
        Drill.Gain.gain.setTargetAtTime(Drill.Volume, Audio.currentTime, 0.05);
    };

    // Short spray of liquid
    const Spray = Frequency => {
        const Length = 0.9, Rate = Ready().sampleRate;
        const Noise = new AudioBuffer({ length: Rate * Length, sampleRate: Rate });
        Noise.getChannelData(0).forEach((_, I, Samples) => { Samples[I] = Math.random() * 2 - 1; });
        const Source = new AudioBufferSourceNode(Audio, { buffer: Noise });
        const Volume = new GainNode(Audio, { gain: 0 });
        Volume.gain.linearRampToValueAtTime(0.3, Audio.currentTime + 0.05);
        Volume.gain.linearRampToValueAtTime(0, Audio.currentTime + Length);
        Source.connect(new BiquadFilterNode(Audio, { type: 'bandpass', frequency: Frequency, Q: 1.2 })).connect(Volume).connect(Output);
        Source.start();
    };

    window.addEventListener('message', ({ data }) => {
        if (data.action === 'DrillSound') Set(data.Player, data.State, data.Volume);
    });

    return { Play, Set, Spray };
})();
