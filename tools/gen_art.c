#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
#include <math.h>

#ifndef M_PI
#define M_PI 3.14159265358979323846
#endif

typedef struct {
    float r, g, b, a;
} Color;

typedef struct {
    int w, h;
    uint8_t *px; // RGBA8
} Img;

static inline float clampf(float x, float lo, float hi) {
    return x < lo ? lo : (x > hi ? hi : x);
}
static inline float lerpf(float a, float b, float t) {
    return a + (b - a) * t;
}
static inline float smoothstep(float e0, float e1, float x) {
    float t = clampf((x - e0) / (e1 - e0), 0.0f, 1.0f);
    return t * t * (3.0f - 2.0f * t);
}
static inline Color rgb(float r, float g, float b, float a) {
    Color c = {r, g, b, a};
    return c;
}
static inline Color hexc(uint32_t hex, float a) {
    return rgb(((hex >> 16) & 255) / 255.0f,
               ((hex >> 8) & 255) / 255.0f,
               (hex & 255) / 255.0f, a);
}
static inline Color mixc(Color a, Color b, float t) {
    return rgb(lerpf(a.r, b.r, t), lerpf(a.g, b.g, t), lerpf(a.b, b.b, t), lerpf(a.a, b.a, t));
}

static Img *img_new(int w, int h) {
    Img *im = (Img *)calloc(1, sizeof(Img));
    im->w = w; im->h = h;
    im->px = (uint8_t *)calloc((size_t)w * (size_t)h * 4, 1);
    return im;
}
static void img_free(Img *im) {
    if (!im) return;
    free(im->px); free(im);
}
static void img_clear(Img *im, Color c) {
    uint8_t r = (uint8_t)(clampf(c.r,0,1)*255.0f);
    uint8_t g = (uint8_t)(clampf(c.g,0,1)*255.0f);
    uint8_t b = (uint8_t)(clampf(c.b,0,1)*255.0f);
    uint8_t a = (uint8_t)(clampf(c.a,0,1)*255.0f);
    for (int i = 0; i < im->w * im->h; i++) {
        im->px[i*4+0] = r; im->px[i*4+1] = g; im->px[i*4+2] = b; im->px[i*4+3] = a;
    }
}
static inline void blend_px(Img *im, int x, int y, Color src) {
    if (x < 0 || y < 0 || x >= im->w || y >= im->h || src.a <= 0.001f) return;
    size_t i = ((size_t)y * im->w + x) * 4;
    float da = im->px[i+3] / 255.0f;
    float dr = im->px[i+0] / 255.0f;
    float dg = im->px[i+1] / 255.0f;
    float db = im->px[i+2] / 255.0f;
    float sa = clampf(src.a, 0.0f, 1.0f);
    float oa = sa + da * (1.0f - sa);
    if (oa <= 0.0001f) return;
    float or_ = (src.r * sa + dr * da * (1.0f - sa)) / oa;
    float og  = (src.g * sa + dg * da * (1.0f - sa)) / oa;
    float ob  = (src.b * sa + db * da * (1.0f - sa)) / oa;
    im->px[i+0] = (uint8_t)(clampf(or_, 0, 1) * 255.0f);
    im->px[i+1] = (uint8_t)(clampf(og,  0, 1) * 255.0f);
    im->px[i+2] = (uint8_t)(clampf(ob,  0, 1) * 255.0f);
    im->px[i+3] = (uint8_t)(clampf(oa,  0, 1) * 255.0f);
}
static inline void add_px(Img *im, int x, int y, Color src) {
    if (x < 0 || y < 0 || x >= im->w || y >= im->h || src.a <= 0.001f) return;
    size_t i = ((size_t)y * im->w + x) * 4;
    float dr = im->px[i+0] / 255.0f;
    float dg = im->px[i+1] / 255.0f;
    float db = im->px[i+2] / 255.0f;
    float da = im->px[i+3] / 255.0f;
    im->px[i+0] = (uint8_t)(clampf(dr + src.r * src.a, 0, 1) * 255.0f);
    im->px[i+1] = (uint8_t)(clampf(dg + src.g * src.a, 0, 1) * 255.0f);
    im->px[i+2] = (uint8_t)(clampf(db + src.b * src.a, 0, 1) * 255.0f);
    im->px[i+3] = (uint8_t)(clampf(da + src.a * 0.65f, 0, 1) * 255.0f);
}

static void img_save_raw(Img *im, const char *path) {
    FILE *f = fopen(path, "wb");
    if (!f) { fprintf(stderr, "Failed to open %s\n", path); exit(1); }
    uint32_t hdr[2] = {(uint32_t)im->w, (uint32_t)im->h};
    fwrite(hdr, 4, 2, f);
    fwrite(im->px, 1, (size_t)im->w * (size_t)im->h * 4, f);
    fclose(f);
}

// Deterministic hash & periodic fBm for seamless horizontal tiling
static uint32_t hash2(int x, int y, uint32_t seed) {
    uint32_t h = (uint32_t)x * 374761393u + (uint32_t)y * 668265263u + seed * 1442695041u;
    h = (h ^ (h >> 13)) * 1274126177u;
    return h ^ (h >> 16);
}
static float vnoise_p(float x, float y, int period_x, uint32_t seed) {
    int xi = (int)floorf(x);
    int yi = (int)floorf(y);
    float xf = x - xi, yf = y - yi;
    float u = xf * xf * (3.0f - 2.0f * xf);
    float v = yf * yf * (3.0f - 2.0f * yf);
    int x0 = ((xi % period_x) + period_x) % period_x;
    int x1 = (x0 + 1) % period_x;
    float n00 = (hash2(x0, yi, seed) & 0xFFFF) / 65535.0f;
    float n10 = (hash2(x1, yi, seed) & 0xFFFF) / 65535.0f;
    float n01 = (hash2(x0, yi+1, seed) & 0xFFFF) / 65535.0f;
    float n11 = (hash2(x1, yi+1, seed) & 0xFFFF) / 65535.0f;
    return lerpf(lerpf(n00, n10, u), lerpf(n01, n11, u), v);
}
static float fbm_p(float x, float y, int period_x, uint32_t seed, int oct) {
    float val = 0, amp = 0.5f, norm = 0;
    float fx = x, fy = y;
    int px = period_x;
    for (int i = 0; i < oct; i++) {
        val += amp * vnoise_p(fx, fy, px, seed + (uint32_t)i * 71u);
        norm += amp; amp *= 0.5f;
        fx *= 2.0f; fy *= 2.0f; px *= 2;
    }
    return val / norm;
}

// Drawing primitives
static void draw_circle(Img *im, float cx, float cy, float r, Color col) {
    int x0 = (int)floorf(cx - r - 2), x1 = (int)ceilf(cx + r + 2);
    int y0 = (int)floorf(cy - r - 2), y1 = (int)ceilf(cy + r + 2);
    for (int y = y0; y <= y1; y++) {
        for (int x = x0; x <= x1; x++) {
            float d = hypotf(x + 0.5f - cx, y + 0.5f - cy) - r;
            float a = clampf(0.5f - d, 0.0f, 1.0f);
            if (a > 0) { Color c = col; c.a *= a; blend_px(im, x, y, c); }
        }
    }
}
static void draw_glow(Img *im, float cx, float cy, float r, Color col, int additive) {
    int x0 = (int)floorf(cx - r), x1 = (int)ceilf(cx + r);
    int y0 = (int)floorf(cy - r), y1 = (int)ceilf(cy + r);
    for (int y = y0; y <= y1; y++) {
        for (int x = x0; x <= x1; x++) {
            float d = hypotf(x + 0.5f - cx, y + 0.5f - cy) / r;
            if (d >= 1.0f) continue;
            float f = (1.0f - d);
            f = f * f;
            Color c = col; c.a *= f;
            if (additive) add_px(im, x, y, c); else blend_px(im, x, y, c);
        }
    }
}
static void draw_ring(Img *im, float cx, float cy, float r, float thick, Color col) {
    int x0 = (int)floorf(cx - r - thick - 2), x1 = (int)ceilf(cx + r + thick + 2);
    int y0 = (int)floorf(cy - r - thick - 2), y1 = (int)ceilf(cy + r + thick + 2);
    for (int y = y0; y <= y1; y++) {
        for (int x = x0; x <= x1; x++) {
            float d = fabsf(hypotf(x + 0.5f - cx, y + 0.5f - cy) - r) - thick * 0.5f;
            float a = clampf(0.5f - d, 0.0f, 1.0f);
            if (a > 0) { Color c = col; c.a *= a; blend_px(im, x, y, c); }
        }
    }
}
static void draw_capsule(Img *im, float x1, float y1, float x2, float y2, float r, Color col) {
    float minx = fminf(x1, x2) - r - 2, maxx = fmaxf(x1, x2) + r + 2;
    float miny = fminf(y1, y2) - r - 2, maxy = fmaxf(y1, y2) + r + 2;
    float vx = x2 - x1, vy = y2 - y1;
    float len2 = vx*vx + vy*vy;
    for (int y = (int)floorf(miny); y <= (int)ceilf(maxy); y++) {
        for (int x = (int)floorf(minx); x <= (int)ceilf(maxx); x++) {
            float px = x + 0.5f - x1, py = y + 0.5f - y1;
            float t = len2 > 0.0001f ? clampf((px*vx + py*vy) / len2, 0.0f, 1.0f) : 0.0f;
            float dx = px - vx * t, dy = py - vy * t;
            float d = hypotf(dx, dy) - r;
            float a = clampf(0.5f - d, 0.0f, 1.0f);
            if (a > 0) { Color c = col; c.a *= a; blend_px(im, x, y, c); }
        }
    }
}
static void draw_rrect(Img *im, float x, float y, float w, float h, float rad, Color col) {
    float cx = x + w * 0.5f, cy = y + h * 0.5f;
    float hw = w * 0.5f - rad, hh = h * 0.5f - rad;
    for (int py = (int)floorf(y - 2); py <= (int)ceilf(y + h + 2); py++) {
        for (int px = (int)floorf(x - 2); px <= (int)ceilf(x + w + 2); px++) {
            float dx = fabsf(px + 0.5f - cx) - hw;
            float dy = fabsf(py + 0.5f - cy) - hh;
            float ox = fmaxf(dx, 0.0f), oy = fmaxf(dy, 0.0f);
            float d = hypotf(ox, oy) + fminf(fmaxf(dx, dy), 0.0f) - rad;
            float a = clampf(0.5f - d, 0.0f, 1.0f);
            if (a > 0) { Color c = col; c.a *= a; blend_px(im, px, py, c); }
        }
    }
}
static void draw_rect(Img *im, int x, int y, int w, int h, Color col) {
    for (int py = y; py < y + h; py++)
        for (int px = x; px < x + w; px++)
            blend_px(im, px, py, col);
}
static void draw_rrect_outline(Img *im, float x, float y, float w, float h, float rad, float thick, Color col) {
    float cx = x + w * 0.5f, cy = y + h * 0.5f;
    float hw = w * 0.5f - rad, hh = h * 0.5f - rad;
    for (int py = (int)floorf(y - thick - 2); py <= (int)ceilf(y + h + thick + 2); py++) {
        for (int px = (int)floorf(x - thick - 2); px <= (int)ceilf(x + w + thick + 2); px++) {
            float dx = fabsf(px + 0.5f - cx) - hw;
            float dy = fabsf(py + 0.5f - cy) - hh;
            float ox = fmaxf(dx, 0.0f), oy = fmaxf(dy, 0.0f);
            float d = fabsf(hypot(ox, oy) + fminf(fmaxf(dx, dy), 0.0f) - rad) - thick * 0.5f;
            float a = clampf(0.5f - d, 0.0f, 1.0f);
            if (a > 0) { Color c = col; c.a *= a; blend_px(im, px, py, c); }
        }
    }
}
static void draw_rect_grad_v(Img *im, int x, int y, int w, int h, Color top, Color bot) {
    for (int py = 0; py < h; py++) {
        Color c = mixc(top, bot, h > 1 ? (float)py / (h - 1) : 0.0f);
        for (int px = 0; px < w; px++) blend_px(im, x + px, y + py, c);
    }
}
static void draw_tri(Img *im, float x0, float y0, float x1, float y1, float x2, float y2, Color col) {
    int minx = (int)floorf(fminf(x0, fminf(x1, x2))) - 1;
    int maxx = (int)ceilf(fmaxf(x0, fmaxf(x1, x2))) + 1;
    int miny = (int)floorf(fminf(y0, fminf(y1, y2))) - 1;
    int maxy = (int)ceilf(fmaxf(y0, fmaxf(y1, y2))) + 1;
    float denom = (y1 - y2)*(x0 - x2) + (x2 - x1)*(y0 - y2);
    if (fabsf(denom) < 0.0001f) return;
    for (int y = miny; y <= maxy; y++) {
        for (int x = minx; x <= maxx; x++) {
            float px = x + 0.5f, py = y + 0.5f;
            float a = ((y1 - y2)*(px - x2) + (x2 - x1)*(py - y2)) / denom;
            float b = ((y2 - y0)*(px - x2) + (x0 - x2)*(py - y2)) / denom;
            float c = 1.0f - a - b;
            if (a >= 0 && b >= 0 && c >= 0) blend_px(im, x, y, col);
        }
    }
}

// ============================================================
// THEME DEFINITIONS (10 DISTINCT STAGES)
// ============================================================
typedef struct {
    const char *name;
    uint32_t sky_top, sky_mid, sky_bot;
    uint32_t sun_col;
    uint32_t mid_col, mid_hi;
    uint32_t near_col, near_hi;
    uint32_t accent;
    uint32_t gnd_top, gnd_mid, gnd_bot, gnd_trim;
    uint32_t seed;
    int style; // 0=jungle,1=base,2=desert,3=snow,4=lab,5=factory,6=alien,7=city,8=space,9=apoc
} Theme;

static const Theme THEMES[10] = {
    {"jungle",     0x0E2B2A, 0x245542, 0xC69A4B, 0xFFE58F, 0x163A2E, 0x2B6349, 0x0B211B, 0x397A50, 0x55FF99, 0x2E6D36, 0x3C2D1F, 0x1D150E, 0x62B84A, 101, 0},
    {"base",       0x121826, 0x2A3548, 0x7A4B3E, 0xFF9E64, 0x1F2735, 0x45536B, 0x141A24, 0x68778C, 0xFF5533, 0x505A68, 0x2C333E, 0x171B22, 0xD9822B, 202, 1},
    {"desert",     0x2B1E2E, 0x8F4D2C, 0xF2B263, 0xFFF0B3, 0x6E3B23, 0xB86A3B, 0x3B1F14, 0xC9884A, 0xFFAA33, 0xC78D4B, 0x7D4D28, 0x3E2312, 0xF2C679, 303, 2},
    {"snow",       0x0B152B, 0x1C3B63, 0x6DA4CC, 0xA8F0FF, 0x233E5C, 0x8FC6E8, 0x122236, 0xC7ECFF, 0x44EEFF, 0xD4F0FF, 0x4B6A88, 0x1F2E40, 0x73D2FF, 404, 3},
    {"lab",        0x071513, 0x0E2B26, 0x1F5243, 0x55FFAA, 0x0C211D, 0x2D755C, 0x071412, 0x42BF88, 0x44FF88, 0x2B3B38, 0x182120, 0x0B1010, 0x38FF88, 505, 4},
    {"factory",    0x140E0D, 0x3B1C14, 0xB3441B, 0xFF8C33, 0x261614, 0x6E3422, 0x140C0B, 0xA34E2E, 0xFF6611, 0x474242, 0x262222, 0x120F0F, 0xFF7B24, 606, 5},
    {"alien",      0x120724, 0x32124F, 0x8C2A78, 0xFF55CC, 0x240F38, 0x6B2C8A, 0x140821, 0xB04CE6, 0xCC44FF, 0x4A2B5E, 0x291538, 0x12081A, 0xE055FF, 707, 6},
    {"city",       0x080A1C, 0x141A3D, 0x3D1E5C, 0x00F0FF, 0x0E142B, 0x2A366E, 0x070A17, 0x1D284D, 0x00EEFF, 0x2D334A, 0x191D2E, 0x0B0D17, 0x00E5FF, 808, 7},
    {"station",    0x03050D, 0x091124, 0x172A4D, 0xA3D5FF, 0x141D2E, 0x3A5070, 0x0C121D, 0x5C789E, 0x55BBFF, 0x566478, 0x2E3745, 0x131821, 0x68C2FF, 909, 8},
    {"apocalypse", 0x120306, 0x4A0B10, 0xB8291A, 0xFF4422, 0x24080C, 0x691A1A, 0x140406, 0x8C251C, 0xFF3322, 0x382020, 0x1F1010, 0x0D0606, 0xFF3D24, 1010, 9},
};

static void gen_backgrounds(const char *outdir) {
    char path[512];
    int W = 1280, H = 720;
    for (int t = 0; t < 10; t++) {
        const Theme *th = &THEMES[t];
        // ---- LAYER 0: SKY ----
        Img *sky = img_new(W, H);
        Color c0 = hexc(th->sky_top, 1), c1 = hexc(th->sky_mid, 1), c2 = hexc(th->sky_bot, 1);
        for (int y = 0; y < H; y++) {
            float fy = (float)y / H;
            Color grad = fy < 0.58f ? mixc(c0, c1, fy / 0.58f) : mixc(c1, c2, (fy - 0.58f) / 0.42f);
            for (int x = 0; x < W; x++) {
                float n = fbm_p((float)x / 160.0f, (float)y / 90.0f, 8, th->seed, 4);
                float cloud = smoothstep(0.48f, 0.85f, n) * (1.0f - fy * 0.6f) * 0.28f;
                Color px = mixc(grad, hexc(th->sun_col, 1), cloud * 0.65f);
                // Stars for night/snow/city/space/alien/apoc
                if (th->style == 8 || th->style == 7 || th->style == 3 || th->style == 6 || th->style == 9) {
                    uint32_t h = hash2(x, y, th->seed + 999);
                    if ((h % 1100) == 0 && fy < 0.72f) {
                        float br = 0.45f + (h % 55) / 100.0f;
                        px = mixc(px, rgb(1,1,1,1), br);
                    }
                }
                sky->px[(y*W+x)*4+0] = (uint8_t)(clampf(px.r,0,1)*255);
                sky->px[(y*W+x)*4+1] = (uint8_t)(clampf(px.g,0,1)*255);
                sky->px[(y*W+x)*4+2] = (uint8_t)(clampf(px.b,0,1)*255);
                sky->px[(y*W+x)*4+3] = 255;
            }
        }
        // Celestial body / Sun / Eclipse / Planet / Aurora
        if (th->style == 3) {
            // Arctic aurora ribbons
            for (int x = 0; x < W; x++) {
                float ang = (float)x / W * 2.0f * (float)M_PI;
                float ay = 135 + sinf(ang * 2.0f) * 38 + sinf(ang * 5.0f) * 14;
                draw_glow(sky, (float)x, ay, 72, hexc(0x44FFCC, 0.045f), 1);
                draw_glow(sky, (float)x, ay + 45, 58, hexc(0x4499FF, 0.035f), 1);
            }
        } else if (th->style == 8) {
            // Ringed planet
            draw_glow(sky, 880, 210, 220, hexc(0x4499FF, 0.25f), 1);
            draw_circle(sky, 880, 210, 128, hexc(0x2B4D78, 1.0f));
            draw_circle(sky, 845, 190, 118, hexc(0x5282B8, 0.5f));
            for (int r = 160; r < 220; r += 3) {
                for (int i = 0; i < 360; i++) {
                    float a = i * (float)M_PI / 180.0f;
                    float rx = 880 + cosf(a) * r * 1.45f;
                    float ry = 210 + sinf(a) * r * 0.28f;
                    if (sinf(a) > 0 || hypotf(rx-880, ry-210) > 128)
                        blend_px(sky, (int)rx, (int)ry, hexc(0x9BC7F0, 0.22f));
                }
            }
        } else if (th->style == 9 || th->style == 6) {
            // Eclipse
            draw_glow(sky, 920, 185, 250, hexc(th->sun_col, 0.45f), 1);
            draw_circle(sky, 920, 185, 92, hexc(th->sun_col, 0.95f));
            draw_circle(sky, 920, 185, 84, hexc(0x0D0206, 0.98f));
            draw_ring(sky, 920, 185, 86, 5, hexc(th->sun_col, 0.9f));
        } else if (th->style != 4) {
            float sx = 860, sy = 175, sr = (th->style == 2) ? 78.0f : 62.0f;
            draw_glow(sky, sx, sy, sr * 3.8f, hexc(th->sun_col, 0.35f), 1);
            draw_circle(sky, sx, sy, sr, hexc(th->sun_col, 0.92f));
        } else {
            // Underground lab ceiling lights
            for (int i = 0; i < 5; i++) {
                float lx = 128 + i * 256;
                draw_rect(sky, (int)lx - 44, 0, 88, 22, hexc(0x1E2E2B, 1));
                draw_rect(sky, (int)lx - 34, 18, 68, 8, hexc(0x78FFBB, 1));
                draw_glow(sky, lx, 30, 180, hexc(0x44FF99, 0.22f), 1);
            }
        }
        snprintf(path, sizeof(path), "%s/bg_%s_sky.raw", outdir, th->name);
        img_save_raw(sky, path);
        img_free(sky);

        // ---- LAYER 1: MIDGROUND (SEAMLESS HORIZONTAL) ----
        Img *mid = img_new(W, H);
        Color mc = hexc(th->mid_col, 0.96f);
        Color mh = hexc(th->mid_hi, 0.85f);
        Color ac = hexc(th->accent, 0.9f);
        if (th->style == 0 || th->style == 2 || th->style == 3 || th->style == 6 || th->style == 9) {
            // Organic jagged mountains / dunes / ridges / alien spires
            for (int x = 0; x < W; x++) {
                float fx = (float)x / W;
                float ang = fx * 2.0f * (float)M_PI;
                float ridge;
                if (th->style == 2) {
                    ridge = 390 + sinf(ang*2)*52 + sinf(ang*5+1.1f)*18 + cosf(ang*7)*8;
                } else if (th->style == 3) {
                    ridge = 330 + fabsf(sinf(ang*3))*(-110) + sinf(ang*6)*35 + fbm_p(fx*8, 0.5f, 8, th->seed+11, 4)*65;
                } else if (th->style == 9) {
                    ridge = 355 - powf(fabsf(sinf(ang*4+0.4f)), 0.55f)*120 + fbm_p(fx*10, 0.2f, 10, th->seed+5, 4)*55;
                } else {
                    ridge = 345 + sinf(ang*3)*48 + cosf(ang*5+0.7f)*26 + fbm_p(fx*8, 0.5f, 8, th->seed+17, 4)*52;
                }
                int ry = (int)clampf(ridge, 140, H - 120);
                for (int y = ry; y < H; y++) {
                    float depth = (float)(y - ry) / (H - ry);
                    Color c = mixc(mh, mc, smoothstep(0.0f, 0.25f, depth));
                    if (y < ry + 10 && th->style == 3) c = mixc(c, hexc(0xE8F8FF, 1), 0.7f);
                    if (y < ry + 4 && th->style == 9) c = mixc(c, ac, 0.55f);
                    blend_px(mid, x, y, c);
                }
            }
            if (th->style == 6) {
                // Alien glowing hive spires
                int spires[] = {160, 440, 760, 1080};
                for (int i = 0; i < 4; i++) {
                    draw_tri(mid, spires[i]-45, H, spires[i], 210 + (i%2)*40, spires[i]+45, H, mc);
                    draw_glow(mid, spires[i], 290 + (i%2)*35, 70, ac, 1);
                    draw_circle(mid, spires[i], 290 + (i%2)*35, 8, ac);
                }
            }
        } else {
            // Architectural skyline: base / lab / factory / city / station
            int bx = 0;
            uint32_t rs = th->seed + 55;
            while (bx < W) {
                uint32_t h = hash2(bx, 1, rs);
                int bw = 64 + (h % 110);
                if (bx + bw > W) bw = W - bx;
                int bh = 180 + (h % 250);
                if (th->style == 7) bh = 220 + (h % 320);
                if (th->style == 4) bh = 380 + (h % 120);
                int top = H - bh;
                draw_rect(mid, bx, top, bw, bh, mc);
                draw_rect(mid, bx, top, bw, 5, mh);
                draw_rect(mid, bx + 2, top, 3, bh, mixc(mh, mc, 0.5f));
                // Windows / glow vents
                for (int wy = top + 20; wy < H - 140; wy += 24) {
                    for (int wx = bx + 12; wx < bx + bw - 14; wx += 18) {
                        uint32_t wh = hash2(wx, wy, rs + 9);
                        if ((wh % 100) < (th->style == 7 ? 52 : 28)) {
                            Color wc = (th->style == 7 && (wh % 3) == 0) ? hexc(0xFF33AA, 0.8f) : ac;
                            wc.a = 0.45f + (wh % 40) / 100.0f;
                            draw_rect(mid, wx, wy, 10, 12, wc);
                        }
                    }
                }
                // Smokestacks / antennas
                if ((h % 3) == 0) {
                    int ax = bx + bw / 2;
                    draw_rect(mid, ax - 3, top - 65, 6, 65, mh);
                    draw_glow(mid, ax, top - 65, 18, ac, 1);
                    draw_circle(mid, ax, top - 65, 4, ac);
                }
                bx += bw + 6;
            }
        }
        // Subtle atmospheric mist at bottom
        for (int y = H - 260; y < H; y++) {
            float a = ((float)(y - (H - 260)) / 260.0f) * 0.38f;
            Color fog = hexc(th->sky_bot, a);
            for (int x = 0; x < W; x++) blend_px(mid, x, y, fog);
        }
        snprintf(path, sizeof(path), "%s/bg_%s_mid.raw", outdir, th->name);
        img_save_raw(mid, path);
        img_free(mid);

        // ---- LAYER 2: NEARGROUND SILHOUETTES ----
        Img *near = img_new(W, H);
        Color nc = hexc(th->near_col, 0.96f);
        Color nh = hexc(th->near_hi, 0.72f);
        for (int i = 0; i < 8; i++) {
            float px = i * 160.0f + 80.0f;
            uint32_t h = hash2(i, t, th->seed + 777);
            if (th->style == 0) {
                // Jungle palms / ferns / guard towers
                if (i % 3 == 0) {
                    draw_rect(near, (int)px - 10, 390, 20, H - 390, nc);
                    draw_rect(near, (int)px - 36, 365, 72, 34, nc);
                    draw_rect(near, (int)px - 32, 372, 64, 8, nh);
                    draw_glow(near, px, 376, 36, hexc(0xFFEE88, 0.35f), 1);
                } else {
                    float trunk_h = 210 + (h % 90);
                    draw_capsule(near, px, H, px + ((i%2)?18:-18), H - trunk_h, 11, nc);
                    for (int f = 0; f < 6; f++) {
                        float a = -2.6f + f * 0.55f;
                        float tx = px + ((i%2)?18:-18);
                        float ty = H - trunk_h;
                        draw_capsule(near, tx, ty, tx + cosf(a)*75, ty + sinf(a)*45 + 22, 8, mixc(nc, nh, 0.35f));
                    }
                }
            } else if (th->style == 4) {
                // Containment vats with glowing bio-liquid
                draw_rrect(near, px - 42, 260, 84, 340, 14, nc);
                draw_rrect(near, px - 30, 285, 60, 240, 8, hexc(0x165E42, 0.72f));
                draw_glow(near, px, 405, 85, ac, 1);
                draw_rrect(near, px - 48, 250, 96, 22, 6, nh);
                draw_rrect(near, px - 48, 520, 96, 22, 6, nh);
            } else if (th->style == 7) {
                // Elevated cyber pillars & holo signs
                draw_rect(near, (int)px - 18, 250, 36, H - 250, nc);
                draw_rect(near, (int)px - 42, 330 + (h%80), 84, 42, mixc(nc, ac, 0.25f));
                draw_rrect_outline(near, px - 42, 330 + (h%80), 84, 42, 4, 2, (i%2)?ac:hexc(0xFF33AA, 0.9f));
                draw_glow(near, px, 351 + (h%80), 72, (i%2)?ac:hexc(0xFF33AA, 0.5f), 1);
            } else if (th->style == 8) {
                // Orbital trusses & solar wings
                draw_rect(near, (int)px - 14, 150, 28, H - 150, nc);
                for (int yy = 180; yy < H; yy += 60) {
                    draw_capsule(near, px - 14, yy, px + 14, yy + 35, 3, nh);
                    draw_capsule(near, px + 14, yy, px - 14, yy + 35, 3, nh);
                }
                draw_glow(near, px, 290, 42, ac, 1);
            } else if (th->style == 5) {
                // Foundry cranes & molten pipes
                draw_rect(near, (int)px - 18, 240, 36, H - 240, nc);
                draw_rect(near, (int)px - 80, 280, 160, 18, nh);
                draw_glow(near, px, H - 160, 95, hexc(0xFF5511, 0.35f), 1);
            } else {
                // Military bunkers / desert ruins / snow silos / alien pods / apocalypse spires
                int bw = 70 + (h % 55);
                int bh = 160 + (h % 130);
                draw_rrect(near, px - bw*0.5f, H - bh, bw, bh, 8, nc);
                draw_rect(near, (int)(px - bw*0.5f), H - bh, bw, 6, nh);
                if (i % 2 == 0) {
                    draw_glow(near, px, H - bh + 28, 36, ac, 1);
                    draw_rect(near, (int)px - 14, H - bh + 22, 28, 8, ac);
                }
            }
        }
        // Horizontal girder/ridge floor base
        draw_rect(near, 0, H - 110, W, 110, nc);
        draw_rect(near, 0, H - 110, W, 4, nh);
        snprintf(path, sizeof(path), "%s/bg_%s_near.raw", outdir, th->name);
        img_save_raw(near, path);
        img_free(near);
    }
}

// ============================================================
// GROUND TILES & DESTRUCTIBLES
// ============================================================
static void gen_tiles(const char *outdir) {
    char path[512];
    for (int t = 0; t < 10; t++) {
        const Theme *th = &THEMES[t];
        Img *g = img_new(256, 128);
        Color ctop = hexc(th->gnd_top, 1);
        Color cmid = hexc(th->gnd_mid, 1);
        Color cbot = hexc(th->gnd_bot, 1);
        Color ctrim = hexc(th->gnd_trim, 1);
        draw_rect_grad_v(g, 0, 0, 256, 22, ctrim, ctop);
        draw_rect_grad_v(g, 0, 22, 256, 106, cmid, cbot);
        // Tech panels / stone bevels / rivets
        for (int x = 0; x < 256; x += 64) {
            draw_rect(g, x, 24, 2, 104, rgb(0,0,0,0.45f));
            draw_rect(g, x + 2, 24, 2, 104, rgb(1,1,1,0.12f));
            draw_circle(g, x + 10, 34, 2.5f, rgb(0.9f,0.9f,0.95f,0.45f));
            draw_circle(g, x + 54, 34, 2.5f, rgb(0.9f,0.9f,0.95f,0.45f));
            draw_circle(g, x + 10, 114, 2.5f, rgb(0.9f,0.9f,0.95f,0.3f));
            draw_circle(g, x + 54, 114, 2.5f, rgb(0.9f,0.9f,0.95f,0.3f));
            // Hazard stripe accent or organic veins
            if (th->style == 1 || th->style == 5 || th->style == 8) {
                for (int s = 0; s < 64; s += 16)
                    draw_tri(g, x+s, 22, x+s+8, 22, x+s, 14, rgb(0,0,0,0.28f));
            }
            if (th->style == 4 || th->style == 7 || th->style == 9) {
                draw_rect(g, x + 18, 60, 28, 4, hexc(th->accent, 0.75f));
                draw_glow(g, x + 32, 62, 18, hexc(th->accent, 0.35f), 1);
            }
        }
        // Subtle texture noise
        for (int y = 0; y < 128; y++) {
            for (int x = 0; x < 256; x++) {
                float n = (hash2(x, y, th->seed + 33) & 255) / 255.0f - 0.5f;
                size_t i = (y * 256 + x) * 4;
                g->px[i+0] = (uint8_t)clampf(g->px[i+0] + n * 18, 0, 255);
                g->px[i+1] = (uint8_t)clampf(g->px[i+1] + n * 18, 0, 255);
                g->px[i+2] = (uint8_t)clampf(g->px[i+2] + n * 18, 0, 255);
            }
        }
        draw_rect(g, 0, 0, 256, 3, rgb(1,1,1,0.55f));
        snprintf(path, sizeof(path), "%s/ground_%s.raw", outdir, th->name);
        img_save_raw(g, path);
        img_free(g);

        // Crate 64x64
        Img *cr = img_new(64, 64);
        draw_rrect(cr, 2, 2, 60, 60, 6, mixc(cmid, ctrim, 0.28f));
        draw_rrect_outline(cr, 4, 4, 56, 56, 5, 3, ctrim);
        draw_capsule(cr, 10, 10, 54, 54, 3, rgb(0,0,0,0.45f));
        draw_capsule(cr, 54, 10, 10, 54, 3, rgb(0,0,0,0.45f));
        draw_rrect(cr, 22, 22, 20, 20, 3, hexc(th->accent, 0.85f));
        draw_glow(cr, 32, 32, 18, hexc(th->accent, 0.45f), 1);
        snprintf(path, sizeof(path), "%s/crate_%s.raw", outdir, th->name);
        img_save_raw(cr, path);
        img_free(cr);
    }

    // Explosive barrel 64x64
    Img *br = img_new(64, 64);
    draw_rrect(br, 10, 4, 44, 56, 8, hexc(0xB81D18, 1));
    draw_rect_grad_v(br, 12, 8, 40, 48, hexc(0xFF4233, 0.55f), hexc(0x4A0808, 0.5f));
    draw_rect(br, 10, 18, 44, 6, hexc(0xFFC233, 1));
    draw_rect(br, 10, 40, 44, 6, hexc(0xFFC233, 1));
    draw_rrect(br, 10, 3, 44, 7, 3, hexc(0x4B525C, 1));
    draw_rrect(br, 10, 54, 44, 7, 3, hexc(0x2D3238, 1));
    draw_circle(br, 32, 32, 8, hexc(0xFFE555, 1));
    draw_tri(br, 32, 26, 27, 36, 37, 36, hexc(0xB81D18, 1));
    snprintf(path, sizeof(path), "%s/barrel_explosive.raw", outdir);
    img_save_raw(br, path); img_free(br);

    // Secret cracked wall 96x128
    Img *sw = img_new(96, 128);
    draw_rrect(sw, 2, 2, 92, 124, 6, hexc(0x3B404D, 1));
    draw_rrect_outline(sw, 4, 4, 88, 120, 5, 4, hexc(0x636B7D, 1));
    // Glowing cracks hinting destructibility
    draw_capsule(sw, 48, 8, 38, 52, 3, hexc(0x00F0FF, 0.85f));
    draw_capsule(sw, 38, 52, 62, 88, 3, hexc(0x00F0FF, 0.85f));
    draw_capsule(sw, 62, 88, 42, 120, 2.5f, hexc(0x00F0FF, 0.8f));
    draw_capsule(sw, 38, 52, 18, 66, 2, hexc(0x00F0FF, 0.7f));
    draw_glow(sw, 48, 64, 42, hexc(0x00EEFF, 0.35f), 1);
    snprintf(path, sizeof(path), "%s/secret_wall.raw", outdir);
    img_save_raw(sw, path); img_free(sw);
}

// ============================================================
// HERO SPRITESHEET (1024x512 = 8x4 grid of 128x128 frames)
// ============================================================
static void img_outline_dark(Img *im, uint8_t alpha_thresh, Color ink) {
    // Adds a crisp 2px dark tactical outline around every opaque sprite shape
    int w = im->w, h = im->h;
    uint8_t *mask = (uint8_t *)calloc((size_t)w * (size_t)h, 1);
    for (int i = 0; i < w * h; i++) mask[i] = (im->px[i*4+3] > alpha_thresh) ? 1 : 0;
    for (int y = 2; y < h - 2; y++) {
        for (int x = 2; x < w - 2; x++) {
            if (mask[y*w + x]) continue;
            int hit = 0;
            for (int dy = -2; dy <= 2 && !hit; dy++)
                for (int dx = -2; dx <= 2; dx++)
                    if (dx*dx + dy*dy <= 5 && mask[(y+dy)*w + (x+dx)]) { hit = 1; break; }
            if (hit && im->px[(y*w+x)*4+3] < 40) {
                blend_px(im, x, y, ink);
            }
        }
    }
    free(mask);
}

static void draw_rivets(Img *im, float x0, float y0, float x1, float y1, int count, Color c) {
    for (int i = 0; i < count; i++) {
        float t = count > 1 ? (float)i / (count - 1) : 0.5f;
        float rx = lerpf(x0, x1, t), ry = lerpf(y0, y1, t);
        draw_circle(im, rx, ry, 2.2f, rgb(0, 0, 0, 0.55f));
        draw_circle(im, rx - 0.6f, ry - 0.6f, 1.5f, c);
    }
}

static void draw_tank_tread(Img *im, float cx, float cy, float w, float h, Color hull, Color wheel) {
    draw_rrect(im, cx - w*0.5f, cy - h*0.5f, w, h, h*0.48f, hexc(0x16191F, 1));
    draw_rrect_outline(im, cx - w*0.5f + 2, cy - h*0.5f + 2, w - 4, h - 4, h*0.44f, 4, hexc(0x3B414D, 1));
    int n = 6;
    for (int i = 0; i < n; i++) {
        float wx = cx - w*0.38f + i * (w*0.76f / (n - 1));
        draw_circle(im, wx, cy, h*0.33f, hexc(0x1A1E26, 1));
        draw_circle(im, wx, cy, h*0.26f, wheel);
        draw_circle(im, wx, cy, h*0.10f, hull);
    }
}

static void draw_hero_frame(Img *sheet, int col, int row, int pose, int phase) {
    float ox = col * 128.0f + 64.0f;
    float oy = row * 128.0f + 114.0f; // feet line
    float t = phase / 8.0f * 2.0f * (float)M_PI;

    // Color palette: tactical graphite exo-suit + crimson scarf + cyan visor
    Color armor_d = hexc(0x1E2633, 1);
    Color armor_m = hexc(0x3A475C, 1);
    Color armor_h = hexc(0x7689A8, 1);
    Color crimson = hexc(0xE62E2D, 1);
    Color visor   = hexc(0x00F2FF, 1);
    Color skin    = hexc(0xD8A888, 1);
    Color gun_c   = hexc(0x282E38, 1);
    Color gun_h   = hexc(0x636E82, 1);

    if (pose == 4) { // Hurt flash tint
        armor_m = hexc(0xFF5544, 1);
        armor_h = hexc(0xFFFFFF, 1);
    }

    float crouch_y = (pose == 3) ? 24.0f : 0.0f;
    float bob = (pose == 0) ? sinf(t * 2) * 2.0f : ((pose == 1) ? fabsf(sinf(t * 2)) * -4.0f : 0.0f);
    float lean = (pose == 1) ? 7.0f : ((pose == 5) ? 16.0f : 0.0f);
    float hip_x = ox + lean * 0.4f;
    float hip_y = oy - 44.0f + crouch_y + bob;
    float sh_x = ox + lean;
    float sh_y = hip_y - 30.0f;

    if (pose == 6) { // Death falling back
        float ang = clampf(phase / 3.0f, 0, 1);
        sh_x = ox - ang * 38.0f;
        sh_y = hip_y - (1.0f - ang) * 28.0f + ang * 26.0f;
        hip_y += ang * 24.0f;
    }

    // Scarf billowing behind hero
    float sw = (pose == 1 || pose == 5) ? 22.0f : 10.0f;
    draw_capsule(sheet, sh_x - 6, sh_y + 2, sh_x - 24 - sw * 0.5f, sh_y + 8 + sinf(t * 2) * 7, 7, crimson);
    draw_capsule(sheet, sh_x - 24 - sw * 0.5f, sh_y + 8 + sinf(t * 2) * 7, sh_x - 38 - sw, sh_y + 18 - cosf(t * 2) * 8, 5, hexc(0x9E141B, 1));

    // Legs
    float l1x = hip_x - 8, l1y = oy - 2, l2x = hip_x + 8, l2y = oy - 2;
    if (pose == 1) { // run cycle
        l1x = hip_x + sinf(t) * 24; l1y = oy - 2 - fmaxf(0, cosf(t)) * 12;
        l2x = hip_x - sinf(t) * 24; l2y = oy - 2 - fmaxf(0, -cosf(t)) * 12;
    } else if (pose == 2) { // jump/fall
        l1x = hip_x - 14; l1y = oy - 18;
        l2x = hip_x + 14; l2y = oy - 10;
    } else if (pose == 3) { // crouch
        l1x = hip_x - 12; l1y = oy - 2;
        l2x = hip_x + 18; l2y = oy - 2;
    } else if (pose == 6) {
        l1x = hip_x + 18; l1y = oy - 4;
        l2x = hip_x + 28; l2y = oy - 10;
    }
    // Back leg
    draw_capsule(sheet, hip_x - 4, hip_y, (hip_x+l1x)*0.5f, (hip_y+l1y)*0.5f, 8.5f, armor_d);
    draw_capsule(sheet, (hip_x+l1x)*0.5f, (hip_y+l1y)*0.5f, l1x, l1y - 4, 7.5f, armor_d);
    draw_rrect(sheet, l1x - 7, l1y - 7, 20, 9, 3, hexc(0x13171F, 1));
    // Front leg
    draw_capsule(sheet, hip_x + 4, hip_y, (hip_x+l2x)*0.5f, (hip_y+l2y)*0.5f, 9, armor_m);
    draw_capsule(sheet, (hip_x+l2x)*0.5f, (hip_y+l2y)*0.5f, l2x, l2y - 4, 8, armor_m);
    draw_circle(sheet, (hip_x+l2x)*0.5f + 2, (hip_y+l2y)*0.5f, 4.5f, armor_h);
    draw_rrect(sheet, l2x - 7, l2y - 7, 22, 9, 3, hexc(0x262E3D, 1));

    // Torso exo-armor
    draw_rrect(sheet, sh_x - 16, sh_y - 4, 32, 36, 9, armor_m);
    draw_rrect(sheet, sh_x - 11, sh_y + 2, 24, 16, 5, armor_h);
    draw_rect(sheet, (int)sh_x - 14, (int)hip_y - 6, 28, 7, crimson); // tactical belt
    // Shoulder pauldron
    draw_circle(sheet, sh_x - 8, sh_y + 4, 11, armor_h);
    draw_circle(sheet, sh_x - 8, sh_y + 4, 6, armor_m);

    // Head / Helmet
    float hx = sh_x + 2, hy = sh_y - 16;
    draw_circle(sheet, hx, hy, 15, armor_m);
    draw_circle(sheet, hx + 4, hy + 2, 10, skin);
    draw_rrect(sheet, hx - 16, hy - 15, 31, 18, 8, armor_h);
    draw_rrect(sheet, hx - 1, hy - 5, 17, 7, 3, visor);
    draw_glow(sheet, hx + 8, hy - 2, 16, hexc(0x00EEFF, 0.55f), 1);

    // Heavy Modular Assault Rifle & Aim Angle
    float gun_ang = 0.0f;
    if (pose == 7) { // aim variations
        if (phase == 1) gun_ang = -0.65f;
        else if (phase == 2) gun_ang = -1.45f;
        else if (phase == 3) gun_ang = 0.55f;
    }
    float gx = sh_x + 4, gy = sh_y + 10;
    float gx2 = gx + cosf(gun_ang) * 44.0f;
    float gy2 = gy + sinf(gun_ang) * 44.0f;
    float nx = -sinf(gun_ang), ny = cosf(gun_ang);
    // Arm & armored forearm
    draw_capsule(sheet, sh_x - 2, sh_y + 6, gx + cosf(gun_ang) * 16, gy + sinf(gun_ang) * 16, 6.5f, armor_m);
    draw_circle(sheet, gx + cosf(gun_ang) * 16, gy + sinf(gun_ang) * 16, 5.0f, armor_h);
    // Stock + magazine + receiver + scope + barrel + muzzle brake
    draw_capsule(sheet, gx - cosf(gun_ang) * 12, gy - sinf(gun_ang) * 12, gx + cosf(gun_ang) * 24, gy + sinf(gun_ang) * 24, 6.5f, gun_c);
    draw_capsule(sheet, gx + cosf(gun_ang) * 10 + nx * 6, gy + sinf(gun_ang) * 10 + ny * 6, gx + cosf(gun_ang) * 13 + nx * 16, gy + sinf(gun_ang) * 13 + ny * 16, 3.2f, hexc(0x1D222B, 1));
    draw_capsule(sheet, gx + cosf(gun_ang) * 22, gy + sinf(gun_ang) * 22, gx2, gy2, 3.6f, hexc(0x1A1F28, 1));
    draw_capsule(sheet, gx + cosf(gun_ang) * 4, gy + sinf(gun_ang) * 4 - 4, gx + cosf(gun_ang) * 26, gy + sinf(gun_ang) * 26 - 4, 2.8f, gun_h);
    draw_capsule(sheet, gx + cosf(gun_ang) * 3 - nx * 7, gy + sinf(gun_ang) * 3 - ny * 7, gx + cosf(gun_ang) * 15 - nx * 7, gy + sinf(gun_ang) * 15 - ny * 7, 2.6f, visor);
    draw_capsule(sheet, gx2 - cosf(gun_ang) * 4, gy2 - sinf(gun_ang) * 4, gx2 + cosf(gun_ang) * 2, gy2 + sinf(gun_ang) * 2, 5.0f, gun_h);
    if (pose == 5) { // dash energy trail
        draw_glow(sheet, sh_x - 16, hip_y - 10, 34, hexc(0x00EEFF, 0.35f), 1);
    }
    if (pose == 7) { // crisp muzzle flare
        draw_glow(sheet, gx2 + cosf(gun_ang)*8, gy2 + sinf(gun_ang)*8, 15, hexc(0xFFDD66, 0.85f), 1);
        draw_circle(sheet, gx2 + cosf(gun_ang)*7, gy2 + sinf(gun_ang)*7, 5, rgb(1, 0.98f, 0.85f, 1));
    }
}

static void gen_hero(const char *outdir) {
    Img *sh = img_new(1024, 512);
    // Row 0: Idle(4), Hurt(1), Dash(2), Victory(1)
    for (int i = 0; i < 4; i++) draw_hero_frame(sh, i, 0, 0, i*2);
    draw_hero_frame(sh, 4, 0, 4, 0);
    draw_hero_frame(sh, 5, 0, 5, 0);
    draw_hero_frame(sh, 6, 0, 5, 4);
    draw_hero_frame(sh, 7, 0, 0, 2);
    // Row 1: Run(8)
    for (int i = 0; i < 8; i++) draw_hero_frame(sh, i, 1, 1, i);
    // Row 2: Jump(2), Fall(2), Crouch(2), CrouchShoot(2)
    draw_hero_frame(sh, 0, 2, 2, 0); draw_hero_frame(sh, 1, 2, 2, 2);
    draw_hero_frame(sh, 2, 2, 2, 4); draw_hero_frame(sh, 3, 2, 2, 6);
    draw_hero_frame(sh, 4, 2, 3, 0); draw_hero_frame(sh, 5, 2, 3, 2);
    draw_hero_frame(sh, 6, 2, 3, 4); draw_hero_frame(sh, 7, 2, 3, 6);
    // Row 3: AimShoot(4), Death(4)
    for (int i = 0; i < 4; i++) draw_hero_frame(sh, i, 3, 7, i);
    for (int i = 0; i < 4; i++) draw_hero_frame(sh, 4+i, 3, 6, i);
    img_outline_dark(sh, 160, hexc(0x0B0E14, 0.92f));

    char path[512];
    snprintf(path, sizeof(path), "%s/hero_sheet.raw", outdir);
    img_save_raw(sh, path); img_free(sh);
}

// ============================================================
// ENEMIES SPRITESHEET (512x768 = 4x6 grid of 128x128 frames)
// Row 0: soldier, 1: heavy, 2: flyer, 3: alien, 4: mech, 5: turret
// ============================================================
static void gen_enemies(const char *outdir) {
    Img *sh = img_new(512, 768);
    for (int col = 0; col < 4; col++) {
        float t = col / 4.0f * 2.0f * (float)M_PI;
        float ox = col * 128.0f + 64.0f;

        // 0: Armored Soldier (facing left by default)
        float oy = 114.0f;
        float l1 = sinf(t)*18, l2 = -sinf(t)*18;
        draw_capsule(sh, ox-4, oy-42, ox+l1, oy-6, 7.5f, hexc(0x3D352B, 1));
        draw_capsule(sh, ox+4, oy-42, ox+l2, oy-6, 8, hexc(0x5E4F3A, 1));
        draw_rrect(sh, ox-16, oy-76, 32, 36, 8, hexc(0x4F5C42, 1));
        draw_circle(sh, ox, oy-88, 14, hexc(0x333B30, 1));
        draw_rrect(sh, ox-14, oy-92, 14, 6, 3, hexc(0xFF3322, 1));
        draw_glow(sh, ox-8, oy-89, 12, hexc(0xFF3322, 0.55f), 1);
        draw_capsule(sh, ox+4, oy-62, ox-36, oy-62, 5.5f, hexc(0x22262B, 1));

        // 1: Heavy Juggernaut
        oy = 128.0f + 114.0f;
        draw_capsule(sh, ox-10, oy-46, ox-12+sinf(t)*10, oy-6, 12, hexc(0x2B2D36, 1));
        draw_capsule(sh, ox+10, oy-46, ox+12-sinf(t)*10, oy-6, 12, hexc(0x424652, 1));
        draw_rrect(sh, ox-26, oy-92, 52, 50, 12, hexc(0x595F6E, 1));
        draw_rrect(sh, ox-22, oy-86, 44, 24, 6, hexc(0x7D8496, 1));
        draw_circle(sh, ox-2, oy-98, 14, hexc(0x343842, 1));
        draw_rect(sh, (int)ox-12, (int)oy-101, 14, 5, hexc(0xFF8800, 1));
        // Riot shield
        draw_rrect(sh, ox-42, oy-86, 14, 72, 4, hexc(0x2D3340, 1));
        draw_rrect(sh, ox-40, oy-76, 8, 16, 2, hexc(0xFF5522, 0.9f));

        // 2: Recon Drone (Flyer)
        oy = 256.0f + 64.0f + sinf(t)*8.0f;
        draw_rrect(sh, ox-32, oy-14, 64, 28, 12, hexc(0x3E4C5E, 1));
        draw_circle(sh, ox, oy, 18, hexc(0x637A96, 1));
        draw_circle(sh, ox-8, oy, 8, hexc(0xFF2244, 1));
        draw_glow(sh, ox-8, oy, 22, hexc(0xFF2244, 0.6f), 1);
        draw_rrect(sh, ox-48, oy-22, 26, 6, 3, hexc(0x88CCFF, 0.8f));
        draw_rrect(sh, ox+22, oy-22, 26, 6, 3, hexc(0x88CCFF, 0.8f));
        draw_glow(sh, ox-35, oy+2, 16, hexc(0x00EEFF, 0.5f), 1);
        draw_glow(sh, ox+35, oy+2, 16, hexc(0x00EEFF, 0.5f), 1);

        // 3: Bio-Xeno Alien Stalker
        oy = 384.0f + 106.0f;
        draw_capsule(sh, ox-6, oy-30, ox-22+sinf(t)*14, oy-4, 7, hexc(0x4B1B66, 1));
        draw_capsule(sh, ox+8, oy-30, ox+22-sinf(t)*14, oy-4, 7, hexc(0x6E2794, 1));
        draw_circle(sh, ox+4, oy-44, 24, hexc(0x521E6E, 1));
        draw_circle(sh, ox-14, oy-56, 16, hexc(0x7E32A8, 1));
        draw_circle(sh, ox-22, oy-60, 5, hexc(0x88FF22, 1));
        draw_glow(sh, ox-22, oy-60, 14, hexc(0x88FF22, 0.7f), 1);
        // Dorsal spines
        for (int s = 0; s < 3; s++)
            draw_tri(sh, ox+s*12-4, oy-60+s*4, ox+s*12+6, oy-86+s*8, ox+s*12+12, oy-52+s*4, hexc(0xC255FF, 1));

        // 4: Mecha Walker
        oy = 512.0f + 116.0f;
        draw_capsule(sh, ox-14, oy-48, ox-20+sinf(t)*12, oy-4, 9, hexc(0x4D5463, 1));
        draw_capsule(sh, ox+14, oy-48, ox+20-sinf(t)*12, oy-4, 9, hexc(0x363C47, 1));
        draw_rrect(sh, ox-30, oy-94, 60, 48, 10, hexc(0x5B6475, 1));
        draw_rrect(sh, ox-22, oy-86, 44, 28, 6, hexc(0x3B424F, 1));
        draw_circle(sh, ox-10, oy-72, 9, hexc(0xFF3322, 1));
        draw_glow(sh, ox-10, oy-72, 22, hexc(0xFF3322, 0.6f), 1);
        draw_capsule(sh, ox-24, oy-62, ox-54, oy-60, 8, hexc(0x282C33, 1));

        // 5: Auto-Turret
        oy = 640.0f + 112.0f;
        draw_rrect(sh, ox-38, oy-34, 76, 34, 8, hexc(0x39404A, 1));
        draw_rrect(sh, ox-34, oy-26, 68, 8, 3, hexc(0xD9822B, 1));
        draw_circle(sh, ox, oy-46, 26, hexc(0x556070, 1));
        draw_capsule(sh, ox-6, oy-46, ox-52, oy-46 - sinf(t)*14, 9, hexc(0x2A2F38, 1));
        draw_circle(sh, ox-4, oy-48, 7, hexc(0xFF2222, 1));
        draw_glow(sh, ox-4, oy-48, 16, hexc(0xFF2222, 0.6f), 1);
    }
    img_outline_dark(sh, 150, hexc(0x0B0E14, 0.92f));
    char path[512];
    snprintf(path, sizeof(path), "%s/enemies_sheet.raw", outdir);
    img_save_raw(sh, path); img_free(sh);
}

// ============================================================
// 10 UNIQUE BOSSES SPRITESHEET (1280x512 = 5x2 grid of 256x256)
// ============================================================
static void gen_bosses(const char *outdir) {
    Img *sh = img_new(1280, 512);
    for (int i = 0; i < 10; i++) {
        float cx = (i % 5) * 256.0f + 128.0f;
        float cy = (i / 5) * 256.0f + 138.0f;
        Color primary, secondary, dark, core;
        switch (i) {
            case 0: primary = hexc(0x3B5438,1); secondary = hexc(0x6E8A58,1); dark = hexc(0x1E2B1C,1); core = hexc(0xFF4422,1); break; // Iron Hydra
            case 1: primary = hexc(0x424E61,1); secondary = hexc(0x7B8EA8,1); dark = hexc(0x212833,1); core = hexc(0xFF8811,1); break; // Fortress Aegis
            case 2: primary = hexc(0x8A5D30,1); secondary = hexc(0xD4A05B,1); dark = hexc(0x422913,1); core = hexc(0xFFCC22,1); break; // Scorpion Dread
            case 3: primary = hexc(0x356287,1); secondary = hexc(0x9CE0FF,1); dark = hexc(0x183047,1); core = hexc(0x44FFFF,1); break; // Glacier Valkyrie
            case 4: primary = hexc(0x245C46,1); secondary = hexc(0x49CF8F,1); dark = hexc(0x102E22,1); core = hexc(0x88FF44,1); break; // Specimen Omega
            case 5: primary = hexc(0x4D3029,1); secondary = hexc(0xA6603F,1); dark = hexc(0x241512,1); core = hexc(0xFF5511,1); break; // Smelter Titan
            case 6: primary = hexc(0x4A1869,1); secondary = hexc(0xA849D9,1); dark = hexc(0x220A33,1); core = hexc(0xFF44CC,1); break; // Xeno Matriarch
            case 7: primary = hexc(0x1B233B,1); secondary = hexc(0x425A94,1); dark = hexc(0x0D1221,1); core = hexc(0x00EEFF,1); break; // Cyber Reaper
            case 8: primary = hexc(0x4C5E78,1); secondary = hexc(0xA8C8ED,1); dark = hexc(0x232D3D,1); core = hexc(0xFFEE44,1); break; // Solar Sentinel
            default:primary = hexc(0x2E0B12,1); secondary = hexc(0x8C1E28,1); dark = hexc(0x140407,1); core = hexc(0xFF2211,1); break; // Apocalypse Overlord
        }

        if (i == 0 || i == 1) {
            // Heavy multi-turret armored tank / fortress gatehouse
            draw_tank_tread(sh, cx, cy+60, 200, 48, dark, secondary);
            draw_rrect(sh, cx-88, cy-48, 176, 88, 12, primary);
            draw_rrect(sh, cx-88, cy-48, 176, 18, 8, secondary);
            draw_rrect(sh, cx-88, cy+18, 176, 22, 8, dark);
            draw_rrect_outline(sh, cx-86, cy-46, 172, 84, 10, 3, dark);
            // Armored turret + twin exhausts + hazard stripes
            draw_rrect(sh, cx-58, cy-88, 122, 48, 12, secondary);
            draw_rrect(sh, cx-54, cy-84, 114, 14, 6, mixc(secondary, rgb(1,1,1,1), 0.25f));
            draw_rrect(sh, cx+56, cy-72, 18, 56, 4, dark); // exhaust stack
            draw_capsule(sh, cx-48, cy-64, cx-114, cy-64, 11, dark);
            draw_capsule(sh, cx-106, cy-64, cx-118, cy-64, 14, secondary);
            draw_capsule(sh, cx-48, cy-12, cx-108, cy-12, 9, dark);
            draw_capsule(sh, cx-102, cy-12, cx-112, cy-12, 12, secondary);
            draw_rivets(sh, cx-76, cy-36, cx+76, cy-36, 7, rgb(0.9f,0.92f,0.96f,0.85f));
            draw_rivets(sh, cx-76, cy+26, cx+76, cy+26, 7, rgb(0.9f,0.92f,0.96f,0.65f));
            if (i == 1) { // Fortress missile pods
                draw_rrect(sh, cx+36, cy-108, 44, 28, 5, dark);
                for (int m = 0; m < 3; m++) draw_circle(sh, cx+46+m*12, cy-94, 4.5f, core);
            }
        } else if (i == 2) {
            // Scorpion Dread armored siege walker
            for (int l = 0; l < 3; l++) {
                float lx = cx - 44 + l * 38;
                draw_capsule(sh, lx, cy+28, lx-18, cy+64, 11, dark);
                draw_capsule(sh, lx-18, cy+64, lx-4, cy+92, 9, secondary);
                draw_circle(sh, lx-18, cy+64, 10, secondary);
            }
            draw_rrect(sh, cx-76, cy-26, 152, 68, 22, primary);
            draw_rrect(sh, cx-66, cy-20, 132, 22, 10, secondary);
            draw_capsule(sh, cx+50, cy-14, cx+92, cy-68, 16, secondary);
            draw_circle(sh, cx+92, cy-68, 15, dark);
            draw_capsule(sh, cx+92, cy-68, cx+14, cy-96, 13, primary);
            draw_tri(sh, cx+14, cy-112, cx-28, cy-94, cx+14, cy-80, core);
            draw_capsule(sh, cx-60, cy+6, cx-112, cy+24, 14, secondary);
            draw_tri(sh, cx-102, cy+16, cx-124, cy+38, cx-88, cy+32, dark);
            draw_rivets(sh, cx-54, cy-12, cx+54, cy-12, 6, rgb(1,0.9f,0.7f,0.8f));
        } else if (i == 3 || i == 7) {
            // Glacier Valkyrie gunship / Cyber Reaper blade drone
            draw_tri(sh, cx-24, cy-96, cx+74, cy-46, cx-4, cy-28, dark);
            draw_tri(sh, cx-24, cy+96, cx+74, cy+46, cx-4, cy+28, dark);
            draw_tri(sh, cx-114, cy-12, cx+84, cy-64, cx+84, cy+36, primary);
            draw_rrect(sh, cx-64, cy-36, 140, 68, 26, secondary);
            draw_rrect(sh, cx-56, cy-28, 86, 26, 12, hexc(0x0D1B2A, 0.85f)); // cockpit visor
            draw_rrect(sh, cx-48, cy-24, 52, 8, 4, core);
            draw_rrect(sh, cx+72, cy-24, 24, 44, 6, dark); // jet thruster
            draw_glow(sh, cx+98, cy-2, 32, core, 1);
            draw_capsule(sh, cx-50, cy+18, cx-112, cy+22, 8.5f, dark);
            draw_rivets(sh, cx-30, cy+18, cx+60, cy+18, 5, rgb(0.95f,0.98f,1,0.85f));
        } else if (i == 4 || i == 6) {
            // Bio-horror / Xeno Matriarch with serrated chitin & tentacles
            for (int k = 0; k < 6; k++) {
                float a = -2.35f + k * 0.92f;
                float mx = cx + cosf(a) * 58, my = cy + sinf(a) * 48;
                float tx = cx + cosf(a - 0.25f) * 104, ty = cy + sinf(a - 0.25f) * 86;
                draw_capsule(sh, cx, cy, mx, my, 15, dark);
                draw_capsule(sh, mx, my, tx, ty, 10, secondary);
                draw_circle(sh, mx, my, 11, primary);
            }
            draw_circle(sh, cx+4, cy, 68, primary);
            draw_circle(sh, cx-8, cy-12, 48, secondary);
            // Jagged dorsal horn crown
            for (int h = 0; h < 4; h++) {
                float hx = cx - 42 + h * 26;
                draw_tri(sh, hx-10, cy-46, hx+2, cy-96 + h*6, hx+14, cy-42, (h%2==0)?core:dark);
            }
            // Mandibles
            draw_capsule(sh, cx-48, cy+20, cx-94, cy+42, 8, dark);
            draw_capsule(sh, cx-48, cy-4, cx-94, cy-16, 8, dark);
        } else if (i == 8) {
            // Solar Sentinel orbital laser satellite
            draw_rrect(sh, cx-116, cy-18, 232, 36, 6, dark);
            draw_rrect(sh, cx-110, cy-12, 220, 24, 4, primary);
            for (int g = -90; g <= 90; g += 30) draw_rect(sh, (int)(cx+g), (int)(cy-12), 2, 24, secondary);
            draw_rrect(sh, cx-18, cy-116, 36, 232, 6, dark);
            draw_rrect(sh, cx-12, cy-110, 24, 220, 4, primary);
            draw_ring(sh, cx, cy, 78, 16, dark);
            draw_ring(sh, cx, cy, 78, 9, secondary);
            draw_ring(sh, cx, cy, 56, 8, primary);
            draw_circle(sh, cx, cy, 40, dark);
            draw_rivets(sh, cx-52, cy-52, cx+52, cy-52, 4, core);
        } else {
            // Smelter Titan / Apocalypse Overlord war god
            draw_rrect(sh, cx-58, cy+52, 42, 54, 8, dark);
            draw_rrect(sh, cx+16, cy+52, 42, 54, 8, dark);
            draw_rrect(sh, cx-66, cy+86, 56, 20, 6, secondary);
            draw_rrect(sh, cx+10, cy+86, 56, 20, 6, secondary);
            draw_rrect(sh, cx-64, cy-72, 128, 132, 18, primary);
            draw_rrect(sh, cx-58, cy-66, 116, 34, 10, secondary);
            // Massive armored pauldrons
            draw_rrect(sh, cx-106, cy-66, 54, 92, 14, secondary);
            draw_rrect(sh, cx-102, cy-60, 46, 20, 8, dark);
            draw_rrect(sh, cx+52, cy-66, 54, 92, 14, secondary);
            draw_rrect(sh, cx+56, cy-60, 46, 20, 8, dark);
            // Crown horns & visor
            draw_tri(sh, cx-44, cy-72, cx-76, cy-120, cx-12, cy-72, core);
            draw_tri(sh, cx+44, cy-72, cx+76, cy-120, cx+12, cy-72, core);
            draw_rrect(sh, cx-38, cy-58, 76, 14, 5, dark);
            draw_rrect(sh, cx-30, cy-55, 60, 8, 3, core);
            // Heavy arm cannon
            draw_capsule(sh, cx-82, cy+16, cx-120, cy+26, 16, dark);
            draw_capsule(sh, cx-112, cy+24, cx-124, cy+27, 19, secondary);
            draw_rivets(sh, cx-50, cy+34, cx+50, cy+34, 6, core);
        }

        // Glowing armored weak-point core on every boss!
        draw_circle(sh, cx - 10, cy - 2, 26, dark);
        draw_ring(sh, cx - 10, cy - 2, 24, 4, secondary);
        draw_circle(sh, cx - 10, cy - 2, 18, core);
        draw_circle(sh, cx - 15, cy - 7, 7, rgb(1, 1, 1, 0.92f));
        draw_glow(sh, cx - 10, cy - 2, 42, core, 1);
    }
    img_outline_dark(sh, 150, hexc(0x09060A, 0.94f));
    char path[512];
    snprintf(path, sizeof(path), "%s/bosses_sheet.raw", outdir);
    img_save_raw(sh, path); img_free(sh);
}

// ============================================================
// PICKUPS, VFX & UI ICONS
// ============================================================
static void gen_pickups_vfx(const char *sprites_dir, const char *vfx_dir) {
    // Pickups sheet 512x128 (8x2 of 64x64)
    Img *pk = img_new(512, 128);
    uint32_t wcols[8] = {0x99BBDD, 0xFF5533, 0x00EEFF, 0xFF8811, 0xFFDD33, 0xCCCCCC, 0xCC44FF, 0xFF3355};
    for (int i = 0; i < 8; i++) {
        float cx = i * 64 + 32, cy = 32;
        draw_glow(pk, cx, cy, 28, hexc(wcols[i], 0.55f), 1);
        draw_rrect(pk, cx-22, cy-18, 44, 36, 10, hexc(0x1E2633, 1));
        draw_rrect_outline(pk, cx-22, cy-18, 44, 36, 10, 3, hexc(wcols[i], 1));
        draw_capsule(pk, cx-12, cy, cx+12, cy, 5, hexc(wcols[i], 1));
        draw_circle(pk, cx+10, cy, 4, rgb(1,1,1,0.9f));
    }
    // Row 1: Medkit, ExtraLife, Upgrade, Relic, Grenade, Shield, ScoreGem, Surge
    uint32_t pcols[8] = {0x33FF77, 0xFFEE33, 0x00EEFF, 0xFFCC00, 0xFF7722, 0x44AAFF, 0xFF44AA, 0x9944FF};
    for (int i = 0; i < 8; i++) {
        float cx = i * 64 + 32, cy = 96;
        draw_glow(pk, cx, cy, 28, hexc(pcols[i], 0.55f), 1);
        if (i == 0) { // Medkit cross
            draw_rrect(pk, cx-20, cy-18, 40, 36, 6, rgb(0.95f,0.97f,1,1));
            draw_rect(pk, (int)cx-5, (int)cy-12, 10, 24, hexc(0x11BB44, 1));
            draw_rect(pk, (int)cx-12, (int)cy-5, 24, 10, hexc(0x11BB44, 1));
        } else if (i == 3) { // Intel Relic diamond
            draw_tri(pk, cx, cy-22, cx+18, cy, cx, cy+22, hexc(0xFFDD22, 1));
            draw_tri(pk, cx, cy-22, cx-18, cy, cx, cy+22, hexc(0xFFA800, 1));
            draw_circle(pk, cx, cy, 6, rgb(1,1,1,0.9f));
        } else {
            draw_circle(pk, cx, cy, 18, hexc(0x1E2633, 1));
            draw_ring(pk, cx, cy, 18, 3.5f, hexc(pcols[i], 1));
            draw_circle(pk, cx, cy, 8, hexc(pcols[i], 1));
        }
    }
    char path[512];
    snprintf(path, sizeof(path), "%s/pickups_sheet.raw", sprites_dir);
    img_save_raw(pk, path); img_free(pk);

    // Explosion sheet 1024x128 (8 frames of 128x128)
    Img *ex = img_new(1024, 128);
    for (int f = 0; f < 8; f++) {
        float cx = f * 128 + 64, cy = 64;
        float p = (f + 0.5f) / 8.0f;
        float r = lerpf(18.0f, 58.0f, p);
        float fade = 1.0f - p * p;
        // Smoke outer ring
        if (f >= 2) draw_circle(ex, cx, cy, r * 1.02f, rgb(0.18f, 0.14f, 0.14f, fade * 0.7f));
        // Shockwave
        draw_ring(ex, cx, cy, r, 6.0f * (1.0f - p * 0.6f), hexc(0xFFCC55, fade * 0.85f));
        // Fireball
        draw_glow(ex, cx, cy, r * 0.95f, hexc(0xFF5511, fade * 1.1f), 1);
        draw_glow(ex, cx, cy, r * 0.62f, hexc(0xFFDD44, fade * 1.2f), 1);
        if (f < 4) draw_circle(ex, cx, cy, r * 0.36f, rgb(1, 0.98f, 0.88f, fade));
    }
    snprintf(path, sizeof(path), "%s/explosion_sheet.raw", vfx_dir);
    img_save_raw(ex, path); img_free(ex);

    // Glow circle 128x128
    Img *gl = img_new(128, 128);
    draw_glow(gl, 64, 64, 62, rgb(1,1,1,1), 1);
    snprintf(path, sizeof(path), "%s/glow_circle.raw", vfx_dir);
    img_save_raw(gl, path); img_free(gl);

    // Muzzle flash 96x96
    Img *mz = img_new(96, 96);
    draw_glow(mz, 36, 48, 42, hexc(0xFFAA22, 0.95f), 1);
    draw_tri(mz, 18, 48, 92, 48, 36, 30, rgb(1, 0.95f, 0.65f, 0.95f));
    draw_tri(mz, 18, 48, 92, 48, 36, 66, rgb(1, 0.95f, 0.65f, 0.95f));
    draw_circle(mz, 34, 48, 12, rgb(1,1,1,1));
    snprintf(path, sizeof(path), "%s/muzzle_flash.raw", vfx_dir);
    img_save_raw(mz, path); img_free(mz);

    // Smoke puff 64x64
    Img *sm = img_new(64, 64);
    draw_glow(sm, 32, 32, 30, rgb(0.85f,0.85f,0.88f,0.85f), 0);
    snprintf(path, sizeof(path), "%s/smoke_puff.raw", vfx_dir);
    img_save_raw(sm, path); img_free(sm);

    // Spark 32x32
    Img *sp = img_new(32, 32);
    draw_capsule(sp, 6, 16, 26, 16, 4, rgb(1, 0.92f, 0.6f, 1));
    draw_glow(sp, 16, 16, 14, rgb(1, 0.7f, 0.2f, 0.9f), 1);
    snprintf(path, sizeof(path), "%s/spark.raw", vfx_dir);
    img_save_raw(sp, path); img_free(sp);
}

// ============================================================
// MOBILE TOUCH CONTROL UI PNGs
// ============================================================
static void gen_ui_icons(const char *outdir) {
    char path[512];
    // Joy base 220x220
    Img *jb = img_new(220, 220);
    draw_circle(jb, 110, 110, 102, rgb(0.05f, 0.08f, 0.14f, 0.42f));
    draw_ring(jb, 110, 110, 100, 4.5f, hexc(0x00E5FF, 0.65f));
    draw_ring(jb, 110, 110, 62, 2.0f, rgb(1, 1, 1, 0.22f));
    // 4 directional ticks
    draw_tri(jb, 110, 22, 100, 38, 120, 38, rgb(1,1,1,0.55f));
    draw_tri(jb, 110, 198, 100, 182, 120, 182, rgb(1,1,1,0.55f));
    draw_tri(jb, 22, 110, 38, 100, 38, 120, rgb(1,1,1,0.55f));
    draw_tri(jb, 198, 110, 182, 100, 182, 120, rgb(1,1,1,0.55f));
    snprintf(path, sizeof(path), "%s/joy_base.raw", outdir);
    img_save_raw(jb, path); img_free(jb);

    // Joy knob 110x110
    Img *jk = img_new(110, 110);
    draw_glow(jk, 55, 55, 52, hexc(0x00E5FF, 0.45f), 1);
    draw_circle(jk, 55, 55, 42, hexc(0x182538, 0.88f));
    draw_ring(jk, 55, 55, 41, 4.0f, hexc(0x00EEFF, 0.92f));
    draw_circle(jk, 55, 55, 16, hexc(0x00E5FF, 0.5f));
    snprintf(path, sizeof(path), "%s/joy_knob.raw", outdir);
    img_save_raw(jk, path); img_free(jk);

    // Helper buttons
    struct { const char *name; int sz; uint32_t col; int sym; } btns[6] = {
        {"btn_fire",    148, 0xFF3322, 0},
        {"btn_jump",    128, 0x00EEFF, 1},
        {"btn_crouch",  112, 0xFFAA22, 2},
        {"btn_weapon",  112, 0x55FF88, 3},
        {"btn_special", 118, 0xCC44FF, 4},
        {"btn_pause",    88, 0xE6EEF8, 5},
    };
    for (int i = 0; i < 6; i++) {
        int s = btns[i].sz; float c = s * 0.5f; float r = s * 0.45f;
        Img *b = img_new(s, s);
        draw_circle(b, c, c, r, rgb(0.06f, 0.08f, 0.14f, 0.55f));
        draw_ring(b, c, c, r, 4.5f, hexc(btns[i].col, 0.9f));
        draw_glow(b, c, c, r * 0.9f, hexc(btns[i].col, 0.25f), 1);
        Color ic = hexc(btns[i].col, 0.95f);
        if (btns[i].sym == 0) { // Crosshair fire
            draw_ring(b, c, c, r*0.42f, 5, ic);
            draw_circle(b, c, c, 7, ic);
            draw_capsule(b, c-r*0.62f, c, c-r*0.26f, c, 4, ic);
            draw_capsule(b, c+r*0.26f, c, c+r*0.62f, c, 4, ic);
            draw_capsule(b, c, c-r*0.62f, c, c-r*0.26f, 4, ic);
            draw_capsule(b, c, c+r*0.26f, c, c+r*0.62f, 4, ic);
        } else if (btns[i].sym == 1) { // Up arrow jump
            draw_tri(b, c, c-r*0.48f, c-r*0.42f, c+r*0.18f, c+r*0.42f, c+r*0.18f, ic);
            draw_rect(b, (int)(c-r*0.18f), (int)(c+r*0.12f), (int)(r*0.36f), (int)(r*0.32f), ic);
        } else if (btns[i].sym == 2) { // Down chevron crouch
            draw_tri(b, c, c+r*0.45f, c-r*0.42f, c-r*0.2f, c+r*0.42f, c-r*0.2f, ic);
        } else if (btns[i].sym == 3) { // Weapon cycle arrows
            draw_ring(b, c, c, r*0.42f, 6, ic);
            draw_tri(b, c+r*0.42f, c-r*0.28f, c+r*0.18f, c-r*0.02f, c+r*0.62f, c-r*0.02f, ic);
        } else if (btns[i].sym == 4) { // Special starburst
            draw_tri(b, c, c-r*0.52f, c-r*0.18f, c+r*0.1f, c+r*0.18f, c+r*0.1f, ic);
            draw_tri(b, c, c+r*0.52f, c-r*0.18f, c-r*0.1f, c+r*0.18f, c-r*0.1f, ic);
            draw_circle(b, c, c, 9, rgb(1,1,1,0.95f));
        } else { // Pause bars
            draw_rrect(b, c-14, c-16, 10, 32, 3, ic);
            draw_rrect(b, c+4, c-16, 10, 32, 3, ic);
        }
        snprintf(path, sizeof(path), "%s/%s.raw", outdir, btns[i].name);
        img_save_raw(b, path); img_free(b);
    }
}

// ============================================================
// ICONS & METALLIC TITLE LOGO
// ============================================================
static const uint8_t FONT5X7[36][7] = {
    {0x0E,0x11,0x11,0x1F,0x11,0x11,0x11}, // A
    {0x1E,0x11,0x11,0x1E,0x11,0x11,0x1E}, // B
    {0x0E,0x11,0x10,0x10,0x10,0x11,0x0E}, // C
    {0x1C,0x12,0x11,0x11,0x11,0x12,0x1C}, // D
    {0x1F,0x10,0x10,0x1E,0x10,0x10,0x1F}, // E
    {0x1F,0x10,0x10,0x1E,0x10,0x10,0x10}, // F
    {0x0E,0x11,0x10,0x17,0x11,0x11,0x0F}, // G
    {0x11,0x11,0x11,0x1F,0x11,0x11,0x11}, // H
    {0x0E,0x04,0x04,0x04,0x04,0x04,0x0E}, // I
    {0x07,0x02,0x02,0x02,0x12,0x12,0x0C}, // J
    {0x11,0x12,0x14,0x18,0x14,0x12,0x11}, // K
    {0x10,0x10,0x10,0x10,0x10,0x10,0x1F}, // L
    {0x11,0x1B,0x15,0x15,0x11,0x11,0x11}, // M
    {0x11,0x19,0x15,0x13,0x11,0x11,0x11}, // N
    {0x0E,0x11,0x11,0x11,0x11,0x11,0x0E}, // O
    {0x1E,0x11,0x11,0x1E,0x10,0x10,0x10}, // P
    {0x0E,0x11,0x11,0x11,0x15,0x12,0x0D}, // Q
    {0x1E,0x11,0x11,0x1E,0x14,0x12,0x11}, // R
    {0x0F,0x10,0x10,0x0E,0x01,0x01,0x1E}, // S
    {0x1F,0x04,0x04,0x04,0x04,0x04,0x04}, // T
    {0x11,0x11,0x11,0x11,0x11,0x11,0x0E}, // U
    {0x11,0x11,0x11,0x11,0x11,0x0A,0x04}, // V
    {0x11,0x11,0x11,0x15,0x15,0x1B,0x11}, // W
    {0x11,0x11,0x0A,0x04,0x0A,0x11,0x11}, // X
    {0x11,0x11,0x0A,0x04,0x04,0x04,0x04}, // Y
    {0x1F,0x01,0x02,0x04,0x08,0x10,0x1F}, // Z
};
static void draw_text_bold(Img *im, const char *s, int x0, int y0, int sc, Color top, Color bot, Color outline, int track) {
    int len = (int)strlen(s);
    int cur = x0;
    for (int i = 0; i < len; i++) {
        char ch = s[i];
        if (ch == ' ') { cur += sc * 4; continue; }
        if (ch == ':') {
            draw_rrect(im, cur+sc, y0+sc*2, sc*1.4f, sc*1.4f, sc*0.3f, top);
            draw_rrect(im, cur+sc, y0+sc*5, sc*1.4f, sc*1.4f, sc*0.3f, bot);
            cur += sc * 3 + track; continue;
        }
        int idx = ch - 'A';
        if (idx < 0 || idx >= 26) continue;
        // Pass 1: thick outline
        for (int r = 0; r < 7; r++) for (int c = 0; c < 5; c++) if ((FONT5X7[idx][r] >> (4-c)) & 1)
            draw_rrect(im, cur + c*sc - sc*0.4f, y0 + r*sc - sc*0.4f, sc*1.8f, sc*1.8f, sc*0.35f, outline);
        cur += sc * 5 + track;
    }
    cur = x0;
    for (int i = 0; i < len; i++) {
        char ch = s[i];
        if (ch == ' ') { cur += sc * 4; continue; }
        if (ch == ':') { cur += sc * 3 + track; continue; }
        int idx = ch - 'A';
        if (idx < 0 || idx >= 26) continue;
        for (int r = 0; r < 7; r++) {
            Color rc = mixc(top, bot, r / 6.0f);
            for (int c = 0; c < 5; c++) if ((FONT5X7[idx][r] >> (4-c)) & 1)
                draw_rrect(im, cur + c*sc, y0 + r*sc, sc*1.08f, sc*1.08f, sc*0.18f, rc);
        }
        cur += sc * 5 + track;
    }
}

static void gen_icons_logo(const char *outdir) {
    char path[512];
    // App Icon 512x512
    Img *ic = img_new(512, 512);
    draw_rect_grad_v(ic, 0, 0, 512, 512, hexc(0x14040A, 1), hexc(0x6E1216, 1));
    draw_glow(ic, 256, 230, 260, hexc(0xFF3322, 0.45f), 1);
    draw_ring(ic, 256, 256, 198, 12, hexc(0xFF4422, 0.9f));
    draw_ring(ic, 256, 256, 178, 4, hexc(0x00EEFF, 0.7f));
    // Hero helmet silhouette + glowing cyan visor
    draw_circle(ic, 256, 240, 118, hexc(0x151B26, 1));
    draw_rrect(ic, 148, 155, 216, 115, 56, hexc(0x2F3B4F, 1));
    draw_rrect(ic, 178, 224, 156, 40, 14, hexc(0x00F2FF, 1));
    draw_glow(ic, 256, 244, 120, hexc(0x00EEFF, 0.65f), 1);
    // Crimson slash across icon
    draw_capsule(ic, 68, 412, 444, 108, 10, hexc(0xFF2E22, 0.95f));
    draw_capsule(ic, 68, 412, 444, 108, 3.5f, rgb(1,0.92f,0.7f,0.95f));
    // Crosshair notches
    draw_capsule(ic, 256, 22, 256, 92, 10, hexc(0xFF5533, 1));
    draw_capsule(ic, 256, 420, 256, 490, 10, hexc(0xFF5533, 1));
    draw_capsule(ic, 22, 256, 92, 256, 10, hexc(0xFF5533, 1));
    draw_capsule(ic, 420, 256, 490, 256, 10, hexc(0xFF5533, 1));
    snprintf(path, sizeof(path), "%s/icon_512.raw", outdir);
    img_save_raw(ic, path); img_free(ic);

    // Adaptive Icon Background 432x432
    Img *ab = img_new(432, 432);
    draw_rect_grad_v(ab, 0, 0, 432, 432, hexc(0x14040A, 1), hexc(0x781418, 1));
    draw_glow(ab, 216, 216, 210, hexc(0xFF3322, 0.4f), 1);
    snprintf(path, sizeof(path), "%s/icon_background.raw", outdir);
    img_save_raw(ab, path); img_free(ab);

    // Adaptive Icon Foreground 432x432
    Img *af = img_new(432, 432);
    draw_ring(af, 216, 216, 128, 10, hexc(0xFF4422, 0.95f));
    draw_circle(af, 216, 208, 86, hexc(0x151B26, 1));
    draw_rrect(af, 138, 146, 156, 84, 40, hexc(0x364459, 1));
    draw_rrect(af, 156, 198, 120, 30, 12, hexc(0x00F2FF, 1));
    draw_glow(af, 216, 213, 90, hexc(0x00EEFF, 0.65f), 1);
    draw_capsule(af, 90, 330, 342, 104, 8, hexc(0xFF2E22, 0.95f));
    snprintf(path, sizeof(path), "%s/icon_foreground.raw", outdir);
    img_save_raw(af, path); img_free(af);

    // Title Logo 1024x260
    Img *lg = img_new(1024, 260);
    // Glow streak behind title
    draw_glow(lg, 512, 108, 380, hexc(0xFF3322, 0.35f), 1);
    draw_capsule(lg, 70, 152, 954, 152, 6, hexc(0xFF3322, 0.95f));
    draw_glow(lg, 512, 152, 220, hexc(0xFF6622, 0.35f), 1);
    draw_text_bold(lg, "SHADOW STRIKE", 78, 36, 13, hexc(0xFFFFFF, 1), hexc(0x9BAAC4, 1), hexc(0x090C12, 1), 8);
    draw_text_bold(lg, "APOCALYPSE", 238, 174, 9, hexc(0xFFCC44, 1), hexc(0xFF2211, 1), hexc(0x1A0406, 1), 10);
    snprintf(path, sizeof(path), "%s/splash_logo.raw", outdir);
    img_save_raw(lg, path); img_free(lg);
}

int main(int argc, char **argv) {
    if (argc < 2) { fprintf(stderr, "Usage: %s <assets_dir>\n", argv[0]); return 1; }
    char p[512];
    snprintf(p, sizeof(p), "%s/backgrounds", argv[1]); gen_backgrounds(p);
    snprintf(p, sizeof(p), "%s/tiles", argv[1]);       gen_tiles(p);
    snprintf(p, sizeof(p), "%s/sprites", argv[1]);     gen_hero(p);
    snprintf(p, sizeof(p), "%s/sprites", argv[1]);     gen_enemies(p);
    snprintf(p, sizeof(p), "%s/sprites", argv[1]);     gen_bosses(p);
    char p2[512];
    snprintf(p, sizeof(p), "%s/sprites", argv[1]);
    snprintf(p2, sizeof(p2), "%s/vfx", argv[1]);       gen_pickups_vfx(p, p2);
    snprintf(p, sizeof(p), "%s/ui", argv[1]);          gen_ui_icons(p);
    snprintf(p, sizeof(p), "%s/icons", argv[1]);       gen_icons_logo(p);
    printf("ALL_RAW_ASSETS_GENERATED\n");
    return 0;
}
