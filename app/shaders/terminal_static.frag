#version 440

#ifndef CRT_RGB_SHIFT
#define CRT_RGB_SHIFT 1
#endif
#ifndef CRT_BLOOM
#define CRT_BLOOM 1
#endif
#ifndef CRT_FRAME_SHININESS
#define CRT_FRAME_SHININESS 1
#endif
#ifndef CRT_CURVATURE
#define CRT_CURVATURE 1
#endif

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform ubuf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float screenCurvature;
    float rgbShift;
    float frameShininess;
    float frameSize;
    float screen_brightness;
    float bloom;
    vec2 sourceSize;
};

layout(binding = 1) uniform sampler2D source;
layout(binding = 2) uniform sampler2D bloomSource;

float min2(vec2 v) { return min(v.x, v.y); }
float max2(vec2 v) { return max(v.x, v.y); }
float rand2(vec2 v) { return fract(sin(dot(v, vec2(12.9898, 78.233))) * 43758.5453); }
vec2 distortCoordinates(vec2 coords){
    vec2 paddedCoords = coords * (vec2(1.0) + frameSize * 2.0) - frameSize;
    vec2 cc = (paddedCoords - vec2(0.5));
    float dist = dot(cc, cc) * screenCurvature;
    return (paddedCoords + cc * (1.0 + dist) * dist);
}


// The curvature moves the picture by fractions of a pixel. Averaging the
// neighbouring pixels as stored (gamma encoded) makes a thin line that falls
// between two rows darker than one that falls on a row, so a horizontal line
// that drifts across the rows on its way looks uneven. Average the light
// instead. sourceSize is zero for the pictures that do not need it.
vec3 sampleSource(vec2 coords) {
#if CRT_CURVATURE == 1
    if (sourceSize.x > 0.0) {
        vec2 position = coords * sourceSize - vec2(0.5);
        vec2 weight = fract(position);
        vec2 texel = vec2(1.0) / sourceSize;
        vec2 base = (floor(position) + vec2(0.5)) * texel;
        vec3 c00 = texture(source, base).rgb;
        vec3 c10 = texture(source, base + vec2(texel.x, 0.0)).rgb;
        vec3 c01 = texture(source, base + vec2(0.0, texel.y)).rgb;
        vec3 c11 = texture(source, base + texel).rgb;
        vec3 light = mix(mix(c00 * c00, c10 * c10, weight.x),
                         mix(c01 * c01, c11 * c11, weight.x), weight.y);
        return sqrt(light);
    }
#endif
    return texture(source, coords).rgb;
}

void main() {
    vec2 cc = vec2(0.5) - qt_TexCoord0;

    float shownDraw = 1.0;
    float isReflection = 0.0;
    float isScreen = 1.0;

    vec2 txt_coords = qt_TexCoord0;
#if CRT_CURVATURE == 1
    vec2 curvatureCoords = distortCoordinates(qt_TexCoord0);
    shownDraw = max2(step(vec2(0.0), curvatureCoords) - step(vec2(1.0), curvatureCoords));
    isScreen = min2(step(vec2(0.0), curvatureCoords) - step(vec2(1.0), curvatureCoords));
    isReflection = shownDraw - isScreen;
    txt_coords = curvatureCoords * (-1.0 + 2.0 * step(vec2(0.0), curvatureCoords) - 2.0 * step(vec2(1.0), curvatureCoords));
#endif

    vec3 txt_color = sampleSource(txt_coords);

#if CRT_RGB_SHIFT == 1
    vec2 displacement = vec2(rgbShift, 0.0);
    vec3 rightColor = sampleSource(txt_coords + displacement);
    vec3 leftColor = sampleSource(txt_coords - displacement);
    txt_color.r = leftColor.r * 0.10 + rightColor.r * 0.30 + txt_color.r * 0.60;
    txt_color.g = leftColor.g * 0.20 + rightColor.g * 0.20 + txt_color.g * 0.60;
    txt_color.b = leftColor.b * 0.30 + rightColor.b * 0.10 + txt_color.b * 0.60;
#endif

    vec3 finalColor = txt_color * shownDraw;

    vec3 bloomColor = txt_color;
    float bloomAlpha = 0.0;
#if CRT_BLOOM == 1 || CRT_FRAME_SHININESS == 1
    vec4 bloomFullColor = texture(bloomSource, txt_coords);
    bloomColor = bloomFullColor.rgb;
    bloomAlpha = bloomFullColor.a;
#endif

#if CRT_BLOOM == 1
    vec3 bloomOnScreen = bloomColor * isScreen;
    finalColor += clamp(bloomOnScreen * bloom * bloomAlpha, 0.0, 0.5);
    float bloomScale = 1.0 + max(bloom, 0.0);
    finalColor /= bloomScale;
#endif

#if CRT_FRAME_SHININESS == 1
    vec3 reflectionColor = mix(bloomColor * bloomAlpha * 2.0, finalColor, frameShininess * 0.5);
    finalColor = mix(finalColor, reflectionColor, isReflection);
#endif

    finalColor *= screen_brightness;

    float noise = rand2(qt_TexCoord0) - 0.5;
    finalColor = clamp(finalColor + vec3(noise * 0.025), 0.0, 1.0);

    fragColor = vec4(finalColor, qt_Opacity);
}
