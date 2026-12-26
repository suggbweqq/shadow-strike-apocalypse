#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
#include <math.h>

#ifndef M_PI
#define M_PI 3.14159265358979323846
#endif

typedef struct { float r, g, b, a; } Color;
typedef struct { int w, h; uint8_t *px; } Img;

static inline float clampf(float x, float lo, float hi) { return x < lo ? lo : (x > hi ? hi : x); }
static inline float lerpf(float a, float b, float t) { return a + (b - a) * t; }
static inline float smoothstep(float e0, float e1, float x) {
    float t = clampf((x - e0) / (e1 - e0), 0.0f, 1.0f);
    return t * t * (3.0f - 2.0f * t);
}
static inline Color rgb(float r, float g, float b, float a) { Color c = {r,g,b,a}; return c; }
static inline Color hexc(uint32_t hex, float a) {
    return rgb(((hex>>16)&255)/255.0f, ((hex>>8)&255)/255.0f, (hex&255)/255.0f, a);
}
static inline Color mixc(Color a, Color b, float t) {
    return rgb(lerpf(a.r,b.r,t), lerpf(a.g,b.g,t), lerpf(a.b,b.b,t), lerpf(a.a,b.a,t));
}

static Img *img_new(int w, int h) {
    Img *im = (Img*)calloc(1, sizeof(Img));
    im->w = w; im->h = h;
    im->px = (uint8_t*)calloc((size_t)w * (size_t)h * 4, 1);
    return im;
}
static void img_free(Img *im) { if (im) { free(im->px); free(im); } }
static inline void blend_px(Img *im, int x, int y, Color s) {
    if (x < 0 || y < 0 || x >= im->w || y >= im->h || s.a <= 0.001f) return;
    size_t i = ((size_t)y * im->w + x) * 4;
    float da = im->px[i+3]/255.0f, dr = im->px[i]/255.0f, dg = im->px[i+1]/255.0f, db = im->px[i+2]/255.0f;
    float sa = clampf(s.a, 0, 1), oa = sa + da*(1-sa);
    if (oa <= 0.0001f) return;
    im->px[i+0] = (uint8_t)(clampf((s.r*sa + dr*da*(1-sa))/oa, 0, 1)*255);
    im->px[i+1] = (uint8_t)(clampf((s.g*sa + dg*da*(1-sa))/oa, 0, 1)*255);
    im->px[i+2] = (uint8_t)(clampf((s.b*sa + db*da*(1-sa))/oa, 0, 1)*255);
    im->px[i+3] = (uint8_t)(clampf(oa, 0, 1)*255);
}
static inline void add_px(Img *im, int x, int y, Color s) {
    if (x < 0 || y < 0 || x >= im->w || y >= im->h || s.a <= 0.001f) return;
    size_t i = ((size_t)y * im->w + x) * 4;
    float dr = im->px[i]/255.0f, dg = im->px[i+1]/255.0f, db = im->px[i+2]/255.0f, da = im->px[i+3]/255.0f;
    im->px[i+0] = (uint8_t)(clampf(dr + s.r*s.a, 0, 1)*255);
    im->px[i+1] = (uint8_t)(clampf(dg + s.g*s.a, 0, 1)*255);
    im->px[i+2] = (uint8_t)(clampf(db + s.b*s.a, 0, 1)*255);
    im->px[i+3] = (uint8_t)(clampf(da + s.a*0.65f, 0, 1)*255);
}
static void img_save_raw(Img *im, const char *path) {
    FILE *f = fopen(path, "wb");
    if (!f) { fprintf(stderr, "Cannot open %s\n", path); exit(1); }
    uint32_t hdr[2] = {(uint32_t)im->w, (uint32_t)im->h};
    fwrite(hdr, 4, 2, f);
    fwrite(im->px, 1, (size_t)im->w * (size_t)im->h * 4, f);
    fclose(f);
}

static uint32_t hash2(int x, int y, uint32_t seed) {
    uint32_t h = (uint32_t)x*374761393u + (uint32_t)y*668265263u + seed*1442695041u;
    h = (h ^ (h >> 13)) * 1274126177u;
    return h ^ (h >> 16);
}
static float vnoise_p(float x, float y, int px, uint32_t seed) {
    int xi = (int)floorf(x), yi = (int)floorf(y);
    float xf = x-xi, yf = y-yi, u = xf*xf*(3-2*xf), v = yf*yf*(3-2*yf);
    int x0 = ((xi%px)+px)%px, x1 = (x0+1)%px;
    return lerpf(lerpf((hash2(x0,yi,seed)&0xFFFF)/65535.0f, (hash2(x1,yi,seed)&0xFFFF)/65535.0f, u),
                 lerpf((hash2(x0,yi+1,seed)&0xFFFF)/65535.0f, (hash2(x1,yi+1,seed)&0xFFFF)/65535.0f, u), v);
}
static float fbm_p(float x, float y, int px, uint32_t seed, int oct) {
    float val=0, amp=0.5f, norm=0;
    for (int i=0;i<oct;i++) { val += amp*vnoise_p(x,y,px,seed+i*71u); norm+=amp; amp*=0.5f; x*=2; y*=2; px*=2; }
    return val/norm;
}

static void draw_circle(Img *im, float cx, float cy, float r, Color col) {
    for (int y=(int)floorf(cy-r-2); y<=(int)ceilf(cy+r+2); y++)
        for (int x=(int)floorf(cx-r-2); x<=(int)ceilf(cx+r+2); x++) {
            float a = clampf(0.5f - (hypotf(x+0.5f-cx, y+0.5f-cy)-r), 0, 1);
            if (a > 0) { Color c = col; c.a *= a; blend_px(im,x,y,c); }
        }
}
static void draw_glow(Img *im, float cx, float cy, float r, Color col, int add) {
    for (int y=(int)floorf(cy-r); y<=(int)ceilf(cy+r); y++)
        for (int x=(int)floorf(cx-r); x<=(int)ceilf(cx+r); x++) {
            float d = hypotf(x+0.5f-cx, y+0.5f-cy)/r;
            if (d >= 1) continue;
            Color c = col; c.a *= (1-d)*(1-d);
            if (add) add_px(im,x,y,c); else blend_px(im,x,y,c);
        }
}
static void draw_ring(Img *im, float cx, float cy, float r, float th, Color col) {
    for (int y=(int)floorf(cy-r-th-2); y<=(int)ceilf(cy+r+th+2); y++)
        for (int x=(int)floorf(cx-r-th-2); x<=(int)ceilf(cx+r+th+2); x++) {
            float d = fabsf(hypotf(x+0.5f-cx, y+0.5f-cy)-r) - th*0.5f;
            float a = clampf(0.5f - d, 0, 1);
            if (a > 0) { Color c = col; c.a *= a; blend_px(im,x,y,c); }
        }
}
static void draw_capsule(Img *im, float x1, float y1, float x2, float y2, float r, Color col) {
    float vx=x2-x1, vy=y2-y1, l2=vx*vx+vy*vy;
    for (int y=(int)floorf(fminf(y1,y2)-r-2); y<=(int)ceilf(fmaxf(y1,y2)+r+2); y++)
        for (int x=(int)floorf(fminf(x1,x2)-r-2); x<=(int)ceilf(fmaxf(x1,x2)+r+2); x++) {
            float px=x+0.5f-x1, py=y+0.5f-y1;
            float t = l2>0.0001f ? clampf((px*vx+py*vy)/l2,0,1) : 0;
            float a = clampf(0.5f - (hypotf(px-vx*t, py-vy*t)-r), 0, 1);
            if (a > 0) { Color c = col; c.a *= a; blend_px(im,x,y,c); }
        }
}
static void draw_rrect(Img *im, float x, float y, float w, float h, float rad, Color col) {
    float cx=x+w*0.5f, cy=y+h*0.5f, hw=w*0.5f-rad, hh=h*0.5f-rad;
    for (int py=(int)floorf(y-2); py<=(int)ceilf(y+h+2); py++)
        for (int px=(int)floorf(x-2); px<=(int)ceilf(x+w+2); px++) {
            float dx=fabsf(px+0.5f-cx)-hw, dy=fabsf(py+0.5f-cy)-hh;
            float d = hypotf(fmaxf(dx,0), fmaxf(dy,0)) + fminf(fmaxf(dx,dy),0) - rad;
            float a = clampf(0.5f - d, 0, 1);
            if (a > 0) { Color c = col; c.a *= a; blend_px(im,px,py,c); }
        }
}
static void draw_rrect_outline(Img *im, float x, float y, float w, float h, float rad, float th, Color col) {
    float cx=x+w*0.5f, cy=y+h*0.5f, hw=w*0.5f-rad, hh=h*0.5f-rad;
    for (int py=(int)floorf(y-th-2); py<=(int)ceilf(y+h+th+2); py++)
        for (int px=(int)floorf(x-th-2); px<=(int)ceilf(x+w+th+2); px++) {
            float dx=fabsf(px+0.5f-cx)-hw, dy=fabsf(py+0.5f-cy)-hh;
            float d = fabsf(hypotf(fmaxf(dx,0), fmaxf(dy,0)) + fminf(fmaxf(dx,dy),0) - rad) - th*0.5f;
            float a = clampf(0.5f - d, 0, 1);
            if (a > 0) { Color c = col; c.a *= a; blend_px(im,px,py,c); }
        }
}
static void draw_rect(Img *im, int x, int y, int w, int h, Color col) {
    for (int py=y; py<y+h; py++) for (int px=x; px<x+w; px++) blend_px(im,px,py,col);
}
static void draw_rect_grad_v(Img *im, int x, int y, int w, int h, Color top, Color bot) {
    for (int py=0; py<h; py++) {
        Color c = mixc(top, bot, h>1 ? (float)py/(h-1) : 0);
        for (int px=0; px<w; px++) blend_px(im, x+px, y+py, c);
    }
}
static void draw_tri(Img *im, float x0, float y0, float x1, float y1, float x2, float y2, Color col) {
    float den = (y1-y2)*(x0-x2) + (x2-x1)*(y0-y2);
    if (fabsf(den) < 0.0001f) return;
    for (int y=(int)floorf(fminf(y0,fminf(y1,y2)))-1; y<=(int)ceilf(fmaxf(y0,fmaxf(y1,y2)))+1; y++)
        for (int x=(int)floorf(fminf(x0,fminf(x1,x2)))-1; x<=(int)ceilf(fmaxf(x0,fmaxf(x1,x2)))+1; x++) {
            float px=x+0.5f, py=y+0.5f;
            float a=((y1-y2)*(px-x2)+(x2-x1)*(py-y2))/den;
            float b=((y2-y0)*(px-x2)+(x0-x2)*(py-y2))/den;
            if (a>=0 && b>=0 && (1-a-b)>=0) blend_px(im,x,y,col);
        }
}
static void draw_rivets(Img *im, float x0, float y0, float x1, float y1, int n, Color c) {
    for (int i=0;i<n;i++) {
        float t = n>1 ? (float)i/(n-1) : 0.5f;
        draw_circle(im, lerpf(x0,x1,t), lerpf(y0,y1,t), 2.1f, rgb(0,0,0,0.55f));
        draw_circle(im, lerpf(x0,x1,t)-0.5f, lerpf(y0,y1,t)-0.5f, 1.4f, c);
    }
}
static void img_outline_dark(Img *im, uint8_t thresh, Color ink) {
    int w=im->w, h=im->h;
    uint8_t *m = (uint8_t*)calloc((size_t)w*h, 1);
    for (int i=0;i<w*h;i++) m[i] = im->px[i*4+3] > thresh ? 1 : 0;
    for (int y=2;y<h-2;y++) for (int x=2;x<w-2;x++) {
        if (m[y*w+x]) continue;
        int hit = 0;
        for (int dy=-2;dy<=2&&!hit;dy++) for (int dx=-2;dx<=2;dx++)
            if (dx*dx+dy*dy<=5 && m[(y+dy)*w+(x+dx)]) { hit=1; break; }
        if (hit && im->px[(y*w+x)*4+3] < 45) blend_px(im,x,y,ink);
    }
    free(m);
}
static void draw_tank_tread(Img *im, float cx, float cy, float w, float h, Color hull, Color wheel) {
    draw_rrect(im, cx-w*0.5f, cy-h*0.5f, w, h, h*0.48f, hexc(0x16191F,1));
    draw_rrect_outline(im, cx-w*0.5f+2, cy-h*0.5f+2, w-4, h-4, h*0.44f, 4, hexc(0x3B414D,1));
    for (int i=0;i<6;i++) {
        float wx = cx-w*0.38f + i*(w*0.76f/5.0f);
        draw_circle(im, wx, cy, h*0.33f, hexc(0x181B22,1));
        draw_circle(im, wx, cy, h*0.25f, wheel);
        draw_circle(im, wx, cy, h*0.09f, hull);
    }
}

// ============================================================
// 4 NEW ENVIRONMENT THEMES: ruins, fortress, canyon, harbor
// ============================================================
typedef struct {
    const char *name;
    uint32_t sky_top, sky_mid, sky_bot, sun_col, mid_col, mid_hi, near_col, near_hi, accent;
    uint32_t gnd_top, gnd_mid, gnd_bot, gnd_trim;
    uint32_t seed;
    int style;
} Theme;

static const Theme NEW_THEMES[4] = {
    {"ruins",    0x1C1718, 0x4A322B, 0xB86A3B, 0xFFBB66, 0x2E2422, 0x69544D, 0x1A1414, 0x4D3D38, 0xFF6622, 0x4F433E, 0x2E2623, 0x171211, 0xA88874, 1111, 0},
    {"fortress", 0x0B0E17, 0x1E2438, 0x6E2020, 0xFF4433, 0x181D2B, 0x46526E, 0x0E111A, 0x3A4357, 0xFF3333, 0x464E5E, 0x262B36, 0x12151C, 0xCC4433, 1212, 1},
    {"canyon",   0x1F1830, 0x7A362C, 0xE6954C, 0xFFE088, 0x5E281C, 0xA85334, 0x331610, 0x8F4428, 0xFFAA33, 0x994F30, 0x5C2C1A, 0x2B130B, 0xE08B55, 1313, 2},
    {"harbor",   0x07101C, 0x132B42, 0x386685, 0x99E5FF, 0x122230, 0x3A607D, 0x0B151F, 0x2A475E, 0x00EEFF, 0x3A4A57, 0x212B33, 0x0E141A, 0x66BBE0, 1414, 3},
};

static void gen_new_themes(const char *bg_dir, const char *tile_dir) {
    int W=1280, H=720; char path[512];
    for (int t=0;t<4;t++) {
        const Theme *th = &NEW_THEMES[t];
        Img *sky = img_new(W, H);
        Color c0=hexc(th->sky_top,1), c1=hexc(th->sky_mid,1), c2=hexc(th->sky_bot,1);
        for (int y=0;y<H;y++) {
            float fy=(float)y/H;
            Color grad = fy<0.58f ? mixc(c0,c1,fy/0.58f) : mixc(c1,c2,(fy-0.58f)/0.42f);
            for (int x=0;x<W;x++) {
                float n = fbm_p((float)x/160.0f, (float)y/90.0f, 8, th->seed, 4);
                Color px = mixc(grad, hexc(th->sun_col,1), smoothstep(0.5f,0.88f,n)*(1-fy*0.55f)*0.22f);
                sky->px[(y*W+x)*4+0]=(uint8_t)(clampf(px.r,0,1)*255);
                sky->px[(y*W+x)*4+1]=(uint8_t)(clampf(px.g,0,1)*255);
                sky->px[(y*W+x)*4+2]=(uint8_t)(clampf(px.b,0,1)*255);
                sky->px[(y*W+x)*4+3]=255;
            }
        }
        draw_glow(sky, 860, 185, 220, hexc(th->sun_col, 0.35f), 1);
        draw_circle(sky, 860, 185, 58, hexc(th->sun_col, 0.9f));
        snprintf(path, sizeof(path), "%s/bg_%s_sky.raw", bg_dir, th->name);
        img_save_raw(sky, path); img_free(sky);

        Img *mid = img_new(W, H);
        Color mc=hexc(th->mid_col,0.96f), mh=hexc(th->mid_hi,0.85f), ac=hexc(th->accent,0.9f);
        if (th->style == 2) {
            // Red rock canyon mesas (flat-topped plateaus!)
            for (int x=0;x<W;x++) {
                float ang = (float)x/W * 2.0f * (float)M_PI;
                float mesa = 360 + sinf(ang*2)*75 + cosf(ang*5)*22;
                if (mesa < 310) mesa = 310;
                if (mesa > 420) mesa = 420;
                for (int y=(int)mesa;y<H;y++) {
                    Color c = mixc(mh, mc, smoothstep(0, 0.25f, (y-mesa)/(H-mesa)));
                    if ((y % 48) < 4) c = mixc(c, hexc(0x2B120C,1), 0.35f);
                    blend_px(mid, x, y, c);
                }
            }
        } else {
            int bx = 0;
            while (bx < W) {
                uint32_t h = hash2(bx, t, th->seed+42);
                int bw = 80 + (h % 110);
                if (bx + bw > W) bw = W - bx;
                int bh = 210 + (h % 240);
                int top = H - bh;
                draw_rect(mid, bx, top, bw, bh, mc);
                draw_rect(mid, bx, top, bw, 6, mh);
                if (th->style == 0) {
                    // Ruined jagged skyline notch
                    draw_tri(mid, bx+bw*0.2f, top, bx+bw*0.65f, top, bx+bw*0.45f, top+52, rgb(0,0,0,0));
                }
                if (th->style == 1 || th->style == 3) {
                    // Searchlight beam / crane arm
                    draw_rect(mid, bx + bw/2 - 3, top - 62, 6, 62, mh);
                    draw_glow(mid, bx + bw/2, top - 62, 22, ac, 1);
                }
                for (int wy=top+24; wy<H-140; wy+=28)
                    for (int wx=bx+14; wx<bx+bw-14; wx+=20)
                        if ((hash2(wx,wy,th->seed)%100) < 22)
                            draw_rect(mid, wx, wy, 9, 11, ac);
                bx += bw + 8;
            }
        }
        snprintf(path, sizeof(path), "%s/bg_%s_mid.raw", bg_dir, th->name);
        img_save_raw(mid, path); img_free(mid);

        Img *near = img_new(W, H);
        Color nc=hexc(th->near_col,0.96f), nh=hexc(th->near_hi,0.72f);
        for (int i=0;i<8;i++) {
            float px = i*160.0f + 80.0f;
            int bh = 160 + (hash2(i,t,th->seed+9)%130);
            draw_rrect(near, px-44, H-bh, 88, bh, 6, nc);
            draw_rect(near, (int)px-44, H-bh, 88, 6, nh);
            if (i%2==0) draw_glow(near, px, H-bh+26, 36, ac, 1);
        }
        draw_rect(near, 0, H-110, W, 110, nc);
        draw_rect(near, 0, H-110, W, 4, nh);
        snprintf(path, sizeof(path), "%s/bg_%s_near.raw", bg_dir, th->name);
        img_save_raw(near, path); img_free(near);

        // Ground & crate tiles
        Img *g = img_new(256, 128);
        draw_rect_grad_v(g, 0, 0, 256, 22, hexc(th->gnd_trim,1), hexc(th->gnd_top,1));
        draw_rect_grad_v(g, 0, 22, 256, 106, hexc(th->gnd_mid,1), hexc(th->gnd_bot,1));
        for (int x=0;x<256;x+=64) {
            draw_rect(g, x, 24, 2, 104, rgb(0,0,0,0.45f));
            draw_rect(g, x+16, 58, 30, 4, hexc(th->accent, 0.7f));
            draw_circle(g, x+10, 34, 2.4f, rgb(1,1,1,0.4f));
            draw_circle(g, x+54, 34, 2.4f, rgb(1,1,1,0.4f));
        }
        draw_rect(g, 0, 0, 256, 3, rgb(1,1,1,0.5f));
        snprintf(path, sizeof(path), "%s/ground_%s.raw", tile_dir, th->name);
        img_save_raw(g, path); img_free(g);

        Img *cr = img_new(64, 64);
        draw_rrect(cr, 2, 2, 60, 60, 6, mixc(hexc(th->gnd_mid,1), hexc(th->gnd_trim,1), 0.3f));
        draw_rrect_outline(cr, 4, 4, 56, 56, 5, 3, hexc(th->gnd_trim,1));
        draw_capsule(cr, 10, 10, 54, 54, 3, rgb(0,0,0,0.42f));
        draw_capsule(cr, 54, 10, 10, 54, 3, rgb(0,0,0,0.42f));
        draw_rrect(cr, 22, 22, 20, 20, 3, hexc(th->accent,0.85f));
        snprintf(path, sizeof(path), "%s/crate_%s.raw", tile_dir, th->name);
        img_save_raw(cr, path); img_free(cr);
    }
}

// ============================================================
// 5 DISTINCT PLAYABLE SOLDIER CHARACTERS (1024x640 = 8x5 of 128x128)
// Cols: 0=Idle, 1=RunA, 2=RunB, 3=RunC, 4=Jump, 5=Crouch, 6=AimUp, 7=Hurt/Death
// Rows: 0=Assault, 1=Heavy Gunner, 2=Shadow Operative, 3=Tech Specialist, 4=Combat Medic
// ============================================================
static void draw_char_cell(Img *sh, int cls, int col, float cx, float oy) {
    Color armor_d, armor_m, armor_h, accent, visor, gun_c;
    float bulky = 1.0f;
    switch (cls) {
        case 0: // Assault Soldier (VEX-09 Specter)
            armor_d=hexc(0x1C2533,1); armor_m=hexc(0x3B4960,1); armor_h=hexc(0x788CA8,1);
            accent=hexc(0xE62E2D,1); visor=hexc(0x00F2FF,1); gun_c=hexc(0x282E38,1); break;
        case 1: // Heavy Gunner (BRUTUS-7 Ironwall) — bulky olive-steel + minigun
            armor_d=hexc(0x242A1E,1); armor_m=hexc(0x4D593D,1); armor_h=hexc(0x88996E,1);
            accent=hexc(0xFF9911,1); visor=hexc(0xFFCC22,1); gun_c=hexc(0x26292E,1); bulky=1.28f; break;
        case 2: // Shadow Operative (NYX-4 Wraith) — sleek obsidian ninja-ops + hood
            armor_d=hexc(0x10121A,1); armor_m=hexc(0x222638,1); armor_h=hexc(0x4A5378,1);
            accent=hexc(0xFF22AA,1); visor=hexc(0xFF33CC,1); gun_c=hexc(0x1A1E2B,1); bulky=0.88f; break;
        case 3: // Tech Specialist (VOLT-2 Cipher) — cobalt-white engineer + antenna
            armor_d=hexc(0x162A42,1); armor_m=hexc(0x2B5B8C,1); armor_h=hexc(0x8CC4F0,1);
            accent=hexc(0x00EEFF,1); visor=hexc(0x44FFFF,1); gun_c=hexc(0x23354A,1); bulky=0.96f; break;
        default:// Combat Medic (AEGIS-5 Valkyrie) — white-crimson medic + backpack
            armor_d=hexc(0x3B424D,1); armor_m=hexc(0xCFD6E0,1); armor_h=hexc(0xFFFFFF,1);
            accent=hexc(0x22DD66,1); visor=hexc(0x22FF77,1); gun_c=hexc(0x343B45,1); bulky=0.96f; break;
    }

    float t = col * 0.9f;
    float crouch = (col == 5) ? 20.0f : 0.0f;
    float hip_y = oy - 44.0f + crouch;
    float sh_y = hip_y - 30.0f;
    float bob = (col == 1 || col == 2 || col == 3) ? fabsf(sinf(t)) * -4.0f : 0.0f;
    hip_y += bob; sh_y += bob;

    // Class-unique silhouette accessories behind torso
    if (cls == 0) { // Flowing crimson scarf
        draw_capsule(sh, cx-6, sh_y+2, cx-34, sh_y+10+sinf(t)*6, 6.5f, accent);
        draw_capsule(sh, cx-32, sh_y+12, cx-48, sh_y+22, 4.5f, hexc(0x8F1419,1));
    } else if (cls == 1) { // Heavy ammo drum backpack
        draw_rrect(sh, cx-30, sh_y-6, 22, 42, 6, armor_d);
        draw_rect(sh, (int)cx-26, (int)sh_y+6, 14, 6, accent);
    } else if (cls == 2) { // Shadow stealth cape/cloak tail
        draw_tri(sh, cx-6, sh_y-4, cx-44, sh_y+42, cx-16, sh_y+36, armor_d);
        draw_capsule(sh, cx-6, sh_y-2, cx-40, sh_y+38, 2.5f, accent);
    } else if (cls == 3) { // Tech comms antenna & mini battery pack
        draw_rrect(sh, cx-24, sh_y+2, 16, 28, 4, armor_d);
        draw_capsule(sh, cx-18, sh_y+2, cx-22, sh_y-34, 2.5f, armor_h);
        draw_circle(sh, cx-22, sh_y-36, 5, accent);
    } else { // Combat Medic cross pack
        draw_rrect(sh, cx-26, sh_y, 18, 32, 5, hexc(0xE6332E,1));
        draw_rect(sh, (int)cx-19, (int)sh_y+8, 4, 16, rgb(1,1,1,1));
        draw_rect(sh, (int)cx-25, (int)sh_y+14, 16, 4, rgb(1,1,1,1));
    }

    // Legs
    float l1 = -8, l2 = 8, ly1 = oy-4, ly2 = oy-4;
    if (col == 1) { l1 = -20; l2 = 22; ly2 = oy-10; }
    else if (col == 2) { l1 = 4; l2 = -4; ly1 = oy-10; }
    else if (col == 3) { l1 = 22; l2 = -20; ly1 = oy-10; }
    else if (col == 4) { l1 = -16; l2 = 16; ly1 = oy-18; ly2 = oy-12; }
    else if (col == 5) { l1 = -14; l2 = 18; }
    draw_capsule(sh, cx-4, hip_y, cx+l1, ly1, 8*bulky, armor_d);
    draw_capsule(sh, cx+4, hip_y, cx+l2, ly2, 8.5f*bulky, armor_m);
    draw_rrect(sh, cx+l1-7, ly1-5, 20, 9, 3, hexc(0x141820,1));
    draw_rrect(sh, cx+l2-7, ly2-5, 22, 9, 3, hexc(0x202633,1));

    // Torso
    float tw = 30.0f * bulky;
    draw_rrect(sh, cx-tw*0.5f, sh_y-4, tw, 36, 9, armor_m);
    draw_rrect(sh, cx-tw*0.36f, sh_y+2, tw*0.72f, 16, 5, armor_h);
    draw_rect(sh, (int)(cx-tw*0.44f), (int)(hip_y-6), (int)(tw*0.88f), 6, accent);
    draw_circle(sh, cx-tw*0.32f, sh_y+4, 9.5f*bulky, armor_h);

    // Distinct Headgear per class!
    float hx = cx+2, hy = sh_y-16;
    if (cls == 2) { // Pointed stealth hood
        draw_tri(sh, hx-18, hy+8, hx-10, hy-22, hx+16, hy-8, armor_m);
        draw_circle(sh, hx, hy, 13, armor_d);
        draw_rrect(sh, hx-2, hy-4, 16, 5, 2, visor);
    } else if (cls == 1) { // Juggernaut heavy dome helmet + jaw guard
        draw_rrect(sh, hx-17, hy-16, 34, 28, 10, armor_m);
        draw_rrect(sh, hx-16, hy-16, 32, 12, 6, armor_h);
        draw_rrect(sh, hx-2, hy-3, 18, 6, 2, visor);
    } else {
        draw_circle(sh, hx, hy, 14, armor_m);
        draw_rrect(sh, hx-15, hy-15, 30, 16, 7, armor_h);
        draw_rrect(sh, hx-1, hy-4, 16, 6, 2.5f, visor);
    }

    // Distinct Weapon silhouettes per class!
    float gun_ang = (col == 6) ? -0.68f : 0.0f;
    float gx = cx+4, gy = sh_y+10;
    float glen = (cls == 1) ? 50.0f : ((cls == 2) ? 36.0f : 44.0f);
    float gx2 = gx + cosf(gun_ang)*glen, gy2 = gy + sinf(gun_ang)*glen;
    float gthick = (cls == 1) ? 9.0f : 5.5f;
    draw_capsule(sh, gx-8, gy, gx2, gy2, gthick, gun_c);
    draw_capsule(sh, gx, gy-3, gx+cosf(gun_ang)*(glen*0.6f), gy+sinf(gun_ang)*(glen*0.6f)-3, 2.8f, accent);
    if (cls == 1) { // Twin minigun barrel stripes
        draw_capsule(sh, gx+12, gy+6, gx2, gy2+6, 3.5f, armor_h);
    } else if (cls == 3) { // Pulse coil rings
        draw_circle(sh, gx+24, gy, 5.5f, accent);
    }
    if (col == 7) {
        draw_circle(sh, cx, sh_y+8, 28, rgb(1, 0.25f, 0.2f, 0.35f));
    }
}

static void gen_characters(const char *sprites_dir) {
    Img *sh = img_new(1024, 640);
    for (int cls=0; cls<5; cls++)
        for (int col=0; col<8; col++)
            draw_char_cell(sh, cls, col, col*128.0f + 64.0f, cls*128.0f + 114.0f);
    img_outline_dark(sh, 155, hexc(0x0B0E14, 0.92f));
    char path[512];
    snprintf(path, sizeof(path), "%s/characters_sheet.raw", sprites_dir);
    img_save_raw(sh, path); img_free(sh);

    // 640x128 Character Portraits (5x1 of 128x128)
    Img *pt = img_new(640, 128);
    uint32_t bgc[5] = {0x1A2E47, 0x2E3622, 0x241436, 0x12384F, 0x163829};
    uint32_t bdc[5] = {0xFF3322, 0xFF9911, 0xFF22AA, 0x00EEFF, 0x22EE77};
    for (int cls=0; cls<5; cls++) {
        draw_rrect(pt, cls*128+6, 6, 116, 116, 16, hexc(bgc[cls], 1));
        draw_rrect_outline(pt, cls*128+6, 6, 116, 116, 16, 4, hexc(bdc[cls], 1));
        draw_char_cell(pt, cls, 0, cls*128+64, 112);
    }
    snprintf(path, sizeof(path), "%s/portraits_sheet.raw", sprites_dir);
    img_save_raw(pt, path); img_free(pt);
}

// ============================================================
// 8 MILITARY ENEMY ARCHETYPES (512x1024 = 4x8 of 128x128)
// 0=rifle, 1=gunner, 2=sniper, 3=shield, 4=rocket, 5=commander, 6=tactical, 7=turret
// ============================================================
static void gen_enemies_v2(const char *sprites_dir) {
    Img *sh = img_new(512, 1024);
    for (int col=0; col<4; col++) {
        float t = col / 4.0f * 2.0f * (float)M_PI;
        float ox = col*128.0f + 64.0f;

        // 0: Rifle Soldier
        float oy = 114;
        draw_capsule(sh, ox-4, oy-42, ox+sinf(t)*16, oy-5, 7.5f, hexc(0x3D352B,1));
        draw_capsule(sh, ox+4, oy-42, ox-sinf(t)*16, oy-5, 8, hexc(0x5B523F,1));
        draw_rrect(sh, ox-15, oy-76, 30, 36, 7, hexc(0x4F5C42,1));
        draw_circle(sh, ox, oy-88, 13, hexc(0x333B30,1));
        draw_rrect(sh, ox-14, oy-92, 13, 5, 2, hexc(0xFF3322,1));
        draw_capsule(sh, ox+4, oy-62, ox-36, oy-62, 5, hexc(0x20252B,1));

        // 1: Heavy Machine-Gunner
        oy = 128 + 114;
        draw_capsule(sh, ox-8, oy-44, ox-10+sinf(t)*9, oy-5, 11, hexc(0x2B2F36,1));
        draw_capsule(sh, ox+8, oy-44, ox+10-sinf(t)*9, oy-5, 11, hexc(0x474E59,1));
        draw_rrect(sh, ox-24, oy-88, 48, 46, 10, hexc(0x545C4A,1));
        draw_circle(sh, ox, oy-96, 14, hexc(0x2D332B,1));
        draw_rect(sh, (int)ox-12, (int)oy-100, 14, 5, hexc(0xFF8811,1));
        draw_capsule(sh, ox+8, oy-64, ox-48, oy-62, 7.5f, hexc(0x1E2228,1));
        draw_capsule(sh, ox+8, oy-56, ox-46, oy-54, 4, hexc(0x5A6270,1));

        // 2: Sniper Soldier (ghillie hood + long laser rifle)
        oy = 256 + 114;
        draw_capsule(sh, ox-4, oy-40, ox+sinf(t)*10, oy-5, 6.5f, hexc(0x2E3828,1));
        draw_capsule(sh, ox+4, oy-40, ox-sinf(t)*10, oy-5, 7, hexc(0x43523B,1));
        draw_rrect(sh, ox-14, oy-72, 28, 34, 8, hexc(0x364231,1));
        draw_tri(sh, ox-18, oy-78, ox+6, oy-106, ox+18, oy-76, hexc(0x48573F,1));
        draw_circle(sh, ox-8, oy-84, 4, hexc(0xFF1122,1));
        draw_capsule(sh, ox+8, oy-62, ox-56, oy-62, 3.8f, hexc(0x1D2229,1));
        draw_rect(sh, (int)ox-24, (int)oy-68, 12, 4, hexc(0xFF2222,1));

        // 3: Shield Soldier (heavy front ballistic riot shield)
        oy = 384 + 114;
        draw_capsule(sh, ox-4, oy-42, ox+sinf(t)*10, oy-5, 8.5f, hexc(0x2C313B,1));
        draw_capsule(sh, ox+6, oy-42, ox-sinf(t)*10, oy-5, 8.5f, hexc(0x424957,1));
        draw_rrect(sh, ox-16, oy-78, 34, 40, 8, hexc(0x4A5363,1));
        draw_circle(sh, ox, oy-90, 14, hexc(0x2B303B,1));
        draw_rect(sh, (int)ox-12, (int)oy-93, 12, 5, hexc(0xFFAA22,1));
        // Tall ballistic shield on left (front) side!
        draw_rrect(sh, ox-36, oy-96, 16, 86, 4, hexc(0x2B3647,1));
        draw_rrect_outline(sh, ox-36, oy-96, 16, 86, 4, 2.5f, hexc(0x7388A8,1));
        draw_rect(sh, (int)ox-33, (int)oy-78, 10, 18, hexc(0x00EEFF,0.85f));

        // 4: Rocket Soldier (shoulder launcher tube)
        oy = 512 + 114;
        draw_capsule(sh, ox-4, oy-42, ox+sinf(t)*14, oy-5, 8, hexc(0x4A3A28,1));
        draw_capsule(sh, ox+6, oy-42, ox-sinf(t)*14, oy-5, 8, hexc(0x6B5236,1));
        draw_rrect(sh, ox-16, oy-78, 32, 38, 8, hexc(0x6E4229,1));
        draw_circle(sh, ox, oy-90, 13, hexc(0x3E261A,1));
        draw_rect(sh, (int)ox-12, (int)oy-93, 12, 5, hexc(0xFFCC22,1));
        draw_capsule(sh, ox+26, oy-78, ox-46, oy-78, 9, hexc(0x30362B,1));
        draw_circle(sh, ox-46, oy-78, 7, hexc(0xFF4411,1));

        // 5: Elite Commander (beret, crimson trench armor, glowing visor)
        oy = 640 + 114;
        draw_capsule(sh, ox-6, oy-44, ox+sinf(t)*16, oy-5, 8.5f, hexc(0x1E1418,1));
        draw_capsule(sh, ox+6, oy-44, ox-sinf(t)*16, oy-5, 8.5f, hexc(0x361C24,1));
        draw_rrect(sh, ox-19, oy-82, 38, 44, 8, hexc(0x7A1C24,1));
        draw_rrect(sh, ox-14, oy-78, 28, 16, 4, hexc(0xB82D36,1));
        draw_circle(sh, ox, oy-94, 14, hexc(0x241B1E,1));
        draw_rrect(sh, ox-14, oy-108, 30, 9, 4, hexc(0xCC2222,1)); // beret
        draw_rect(sh, (int)ox-12, (int)oy-97, 14, 5, hexc(0xFFDD33,1));
        draw_capsule(sh, ox+6, oy-64, ox-42, oy-64, 5.5f, hexc(0x1A1E26,1));

        // 6: Special Tactical Unit (hovering recon combat drone / jet-trooper)
        oy = 768 + 64 + sinf(t)*9;
        draw_rrect(sh, ox-32, oy-14, 64, 28, 12, hexc(0x2D3C54,1));
        draw_circle(sh, ox, oy, 18, hexc(0x4E6A94,1));
        draw_circle(sh, ox-9, oy, 7.5f, hexc(0xFF2244,1));
        draw_rrect(sh, ox-48, oy-22, 26, 6, 3, hexc(0x00EEFF,0.85f));
        draw_rrect(sh, ox+22, oy-22, 26, 6, 3, hexc(0x00EEFF,0.85f));

        // 7: Auto-Turret
        oy = 896 + 112;
        draw_rrect(sh, ox-38, oy-34, 76, 34, 8, hexc(0x363D47,1));
        draw_rect(sh, (int)ox-34, (int)oy-26, 68, 7, hexc(0xFF9911,1));
        draw_circle(sh, ox, oy-46, 26, hexc(0x525E70,1));
        draw_capsule(sh, ox-6, oy-46, ox-54, oy-46 - sinf(t)*12, 8.5f, hexc(0x232830,1));
        draw_circle(sh, ox-4, oy-48, 7, hexc(0xFF2222,1));
    }
    img_outline_dark(sh, 150, hexc(0x0B0E14, 0.92f));
    char path[512];
    snprintf(path, sizeof(path), "%s/enemies_sheet.raw", sprites_dir);
    img_save_raw(sh, path); img_free(sh);
}

// ============================================================
// 12 VILLAIN BOSSES SPRITESHEET (1536x512 = 6x2 of 256x256)
// ============================================================
static void gen_bosses_v2(const char *sprites_dir) {
    Img *sh = img_new(1536, 512);
    for (int i=0; i<12; i++) {
        float cx = (i%6)*256.0f + 128.0f, cy = (i/6)*256.0f + 138.0f;
        Color p, s, d, c;
        switch (i) {
            case 0: p=hexc(0x3B5438,1); s=hexc(0x6E8A58,1); d=hexc(0x1E2B1C,1); c=hexc(0xFF4422,1); break;
            case 1: p=hexc(0x424E61,1); s=hexc(0x7B8EA8,1); d=hexc(0x212833,1); c=hexc(0xFF8811,1); break;
            case 2: p=hexc(0x8A5D30,1); s=hexc(0xD4A05B,1); d=hexc(0x422913,1); c=hexc(0xFFCC22,1); break;
            case 3: p=hexc(0x356287,1); s=hexc(0x9CE0FF,1); d=hexc(0x183047,1); c=hexc(0x44FFFF,1); break;
            case 4: p=hexc(0x245C46,1); s=hexc(0x49CF8F,1); d=hexc(0x102E22,1); c=hexc(0x88FF44,1); break;
            case 5: p=hexc(0x4D3029,1); s=hexc(0xA6603F,1); d=hexc(0x241512,1); c=hexc(0xFF5511,1); break;
            case 6: p=hexc(0x4A1869,1); s=hexc(0xA849D9,1); d=hexc(0x220A33,1); c=hexc(0xFF44CC,1); break;
            case 7: p=hexc(0x1B233B,1); s=hexc(0x425A94,1); d=hexc(0x0D1221,1); c=hexc(0x00EEFF,1); break;
            case 8: p=hexc(0x4C5E78,1); s=hexc(0xA8C8ED,1); d=hexc(0x232D3D,1); c=hexc(0xFFEE44,1); break;
            case 9: p=hexc(0x2E0B12,1); s=hexc(0x8C1E28,1); d=hexc(0x140407,1); c=hexc(0xFF2211,1); break;
            case 10:p=hexc(0x2D3847,1); s=hexc(0x5E7899,1); d=hexc(0x141A24,1); c=hexc(0x00FFAA,1); break; // Leviathan Dredge
            default:p=hexc(0x3D090F,1); s=hexc(0xB8202E,1); d=hexc(0x140205,1); c=hexc(0xFFDD22,1); break; // Overlord Mk-II
        }
        if (i==0 || i==1 || i==10) {
            draw_tank_tread(sh, cx, cy+60, 204, 48, d, s);
            draw_rrect(sh, cx-88, cy-48, 176, 88, 12, p);
            draw_rrect(sh, cx-88, cy-48, 176, 18, 8, s);
            draw_rrect(sh, cx-58, cy-88, 122, 48, 12, s);
            draw_capsule(sh, cx-48, cy-64, cx-114, cy-64, 11, d);
            draw_capsule(sh, cx-48, cy-12, cx-108, cy-12, 9, d);
            draw_rivets(sh, cx-76, cy-36, cx+76, cy-36, 7, rgb(0.95f,0.95f,1,0.8f));
        } else if (i==2) {
            for (int l=0;l<3;l++) {
                float lx=cx-44+l*38;
                draw_capsule(sh, lx, cy+28, lx-18, cy+64, 11, d);
                draw_capsule(sh, lx-18, cy+64, lx-4, cy+92, 9, s);
            }
            draw_rrect(sh, cx-76, cy-26, 152, 68, 22, p);
            draw_capsule(sh, cx+50, cy-14, cx+92, cy-68, 16, s);
            draw_capsule(sh, cx+92, cy-68, cx+14, cy-96, 13, p);
            draw_tri(sh, cx+14, cy-112, cx-28, cy-94, cx+14, cy-80, c);
        } else if (i==3 || i==7) {
            draw_tri(sh, cx-24, cy-96, cx+74, cy-46, cx-4, cy-28, d);
            draw_tri(sh, cx-24, cy+96, cx+74, cy+46, cx-4, cy+28, d);
            draw_tri(sh, cx-114, cy-12, cx+84, cy-64, cx+84, cy+36, p);
            draw_rrect(sh, cx-64, cy-36, 140, 68, 26, s);
            draw_rrect(sh, cx-48, cy-24, 52, 8, 4, c);
            draw_capsule(sh, cx-50, cy+18, cx-112, cy+22, 8.5f, d);
        } else if (i==4 || i==6) {
            for (int k=0;k<6;k++) {
                float a=-2.35f+k*0.92f;
                draw_capsule(sh, cx, cy, cx+cosf(a)*102, cy+sinf(a)*84, 11, s);
            }
            draw_circle(sh, cx+4, cy, 68, p);
            draw_circle(sh, cx-8, cy-12, 48, s);
            for (int h=0;h<4;h++) {
                float hx=cx-42+h*26;
                draw_tri(sh, hx-10, cy-46, hx+2, cy-96+h*6, hx+14, cy-42, (h%2==0)?c:d);
            }
        } else if (i==8) {
            draw_rrect(sh, cx-116, cy-18, 232, 36, 6, d);
            draw_rrect(sh, cx-18, cy-116, 36, 232, 6, d);
            draw_ring(sh, cx, cy, 78, 12, s);
            draw_ring(sh, cx, cy, 56, 8, p);
            draw_circle(sh, cx, cy, 40, d);
        } else {
            // Titan / Overlord / Overlord Mk-II
            draw_rrect(sh, cx-58, cy+52, 42, 54, 8, d);
            draw_rrect(sh, cx+16, cy+52, 42, 54, 8, d);
            draw_rrect(sh, cx-64, cy-72, 128, 132, 18, p);
            draw_rrect(sh, cx-106, cy-66, 54, 92, 14, s);
            draw_rrect(sh, cx+52, cy-66, 54, 92, 14, s);
            draw_tri(sh, cx-44, cy-72, cx-78, cy-122, cx-12, cy-72, c);
            draw_tri(sh, cx+44, cy-72, cx+78, cy-122, cx+12, cy-72, c);
            if (i == 11) { // Crown spikes for final Mk-II boss!
                draw_tri(sh, cx-14, cy-72, cx, cy-124, cx+14, cy-72, c);
                draw_rrect(sh, cx-116, cy-90, 26, 50, 6, c);
                draw_rrect(sh, cx+90, cy-90, 26, 50, 6, c);
            }
            draw_rrect(sh, cx-38, cy-58, 76, 14, 5, d);
            draw_rrect(sh, cx-30, cy-55, 60, 8, 3, c);
            draw_capsule(sh, cx-82, cy+16, cx-120, cy+26, 16, d);
        }
        draw_circle(sh, cx-10, cy-2, 26, d);
        draw_ring(sh, cx-10, cy-2, 24, 4, s);
        draw_circle(sh, cx-10, cy-2, 18, c);
        draw_circle(sh, cx-15, cy-7, 7, rgb(1,1,1,0.92f));
    }
    img_outline_dark(sh, 150, hexc(0x09060A, 0.94f));
    char path[512];
    snprintf(path, sizeof(path), "%s/bosses_sheet.raw", sprites_dir);
    img_save_raw(sh, path); img_free(sh);
}

int main(int argc, char **argv) {
    if (argc < 2) return 1;
    char bg[512], tl[512], sp[512];
    snprintf(bg, sizeof(bg), "%s/backgrounds", argv[1]);
    snprintf(tl, sizeof(tl), "%s/tiles", argv[1]);
    snprintf(sp, sizeof(sp), "%s/sprites", argv[1]);
    gen_new_themes(bg, tl);
    gen_characters(sp);
    gen_enemies_v2(sp);
    gen_bosses_v2(sp);
    printf("V2_ART_GENERATED\n");
    return 0;
}
