const path = require('path');
const WebpackObfuscator = require('webpack-obfuscator');

module.exports = (env, argv) => {
    const isProduction = argv.mode === 'production';

    const Build = (Name) => ({
        mode: isProduction ? 'production' : 'development',
        entry: { [Name]: Name == 'ui' ? './src/ui/app.ts' : `./src/${Name}/${Name}.ts` },
        output: {
            path: path.resolve(__dirname, '../dist'),
            filename: '[name].js',
        },
        resolve: {
            extensions: ['.ts', '.js'],
        },
        module: {
            rules: [
                {
                test: /\.ts$/,
                loader: 'ts-loader',
                options: { configFile: path.resolve(__dirname, `src/${Name}/tsconfig.json`), instance: Name },
                exclude: /node_modules/,
                },
            ],
        },
        plugins: Name != 'client' ? [] : isProduction ? [ new WebpackObfuscator({
            compact: true,
            controlFlowFlattening: true,
            controlFlowFlatteningThreshold: 0.75,
            deadCodeInjection: true,
            deadCodeInjectionThreshold: 0.4,
            debugProtection: false,
            debugProtectionInterval: 0,
            disableConsoleOutput: true,
            identifierNamesGenerator: 'hexadecimal',
            log: false,
            numbersToExpressions: true,
            renameGlobals: false,
            selfDefending: true,
            simplify: true,
            splitStrings: true,
            splitStringsChunkLength: 10,
            stringArray: true,
            stringArrayCallsTransform: true,
            stringArrayCallsTransformThreshold: 0.75,
            stringArrayEncoding: ['base64'],
            stringArrayIndexShift: true,
            stringArrayRotate: true,
            stringArrayShuffle: true,
            stringArrayWrappersCount: 2,
            stringArrayWrappersChainedCalls: true,
            stringArrayWrappersParametersMaxCount: 4,
            stringArrayWrappersType: 'function',
            stringArrayThreshold: 0.75,
            transformObjectKeys: true,
            unicodeEscapeSequence: false
        }, ['server.js'])] : [],
    });

    return ['client', 'server', 'ui'].map(Build);
};