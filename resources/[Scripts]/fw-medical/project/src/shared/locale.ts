import { InjuryConfig } from "./injuries";

export const Strings: Record<string, string> = JSON.parse(LoadResourceFile(GetCurrentResourceName(), `locales/${InjuryConfig.Locale}.json`) || '{}');

// _L('need_item', 'Bandage') -> "You need a Bandage"
export const _L = (Key: string, ...Args: Array<string | number>) => {
    let Text = Strings[Key] ?? Key;
    for (const Arg of Args) Text = Text.replace('%s', String(Arg));
    return Text;
};
