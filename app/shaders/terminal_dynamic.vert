#version 440

layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;

layout(std140, binding = 0) uniform ubuf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    vec4 fontColor;
    vec4 backgroundColor;
    vec2 virtualResolution;
    float rasterizationIntensity;
    float burnInLastUpdate;
    float burnInTime;
    float burnIn;
    float staticNoise;
    float screenCurvature;
    float glowingLine;
    float chromaColor;
    vec2 jitterDisplacement;
    float jitter;
    float horizontalSync;
    float horizontalSyncStrength;
    float flickering;
    vec2 scaleNoiseSize;
    float frameShininess;
    float frameSize;
    float bloom;
    float burnInFromScreen;
    float burnInSourceScale;
};

layout(binding = 0) uniform sampler2D noiseSource;

layout(location = 0) out vec2 qt_TexCoord0;
layout(location = 1) out float vBrightness;
layout(location = 2) out float vDistortionScale;
layout(location = 3) out float vDistortionFreq;
layout(location = 4) out vec2 vNoiseOffset;
layout(location = 5) out vec2 vNoiseFlip;

float hash(float seed) {
    return fract(sin(seed) * 43758.5453);
}

void main() {
    qt_TexCoord0 = qt_MultiTexCoord0;

    vec2 coords = vec2(fract(time / 2.048), fract(time / 1048.576));
    vec4 initialNoiseTexel = texture(noiseSource, coords);

    vBrightness = 1.0 + (initialNoiseTexel.g - 0.5) * flickering;

    float randval = horizontalSyncStrength - initialNoiseTexel.r;
    vDistortionScale = step(0.0, randval) * randval * horizontalSyncStrength * horizontalSync;
    vDistortionFreq = mix(4.0, 40.0, initialNoiseTexel.g) * step(0.0, horizontalSync);

    // Where the noise texture lies changes at random with every step of the
    // clock, and so does the way it faces. Moving it at a steady pace instead
    // shows as noise drifting across the screen, and as a grid where its
    // copies meet.
    vNoiseOffset = vec2(hash(time * 91.3458), hash(time * 47.9898 + 1.7));
    vNoiseFlip = vec2(hash(time * 63.7264 + 4.1) < 0.5 ? -1.0 : 1.0,
                      hash(time * 29.1379 + 8.3) < 0.5 ? -1.0 : 1.0);

    gl_Position = qt_Matrix * qt_Vertex;
}
