/* Star Blaster - a minimal libretro game core for the MIPS R36S (old unit)
 *
 * No libc, no floating point arithmetic, 320x240 XRGB8888.
 * Build:  mipsel-linux-gnu-gcc -O2 -fPIC -shared -nostdlib -ffreestanding \
 *           -fno-builtin -fno-stack-protector -fvisibility=hidden \
 *           -march=mips32 -mabi=32 -o libemu_starblaster.so starblaster.c
 */
#include "libretro.h"

#define W 320
#define H 240
#define MAXB 24
#define MAXE 12
#define MAXLIFE 3

#define EXPORT __attribute__((visibility("default"))) __attribute__((used))

/* ---- freestanding runtime ---- */
typedef unsigned int u32;
typedef int i32;
typedef unsigned char u8;
typedef signed short i16;


void *memcpy(void *d, const void *s, size_t n)
{
   u8 *dd = (u8*)d; const u8 *ss = (const u8*)s;
   while (n--) *dd++ = *ss++;
   return d;
}
void *memset(void *d, int c, size_t n)
{
   u8 *dd = (u8*)d;
   while (n--) *dd++ = (u8)c;
   return d;
}

/* ---- callbacks ---- */
static retro_environment_t        cb_env;
static retro_video_refresh_t      cb_video;
static retro_audio_sample_t       cb_audio;
static retro_audio_sample_batch_t cb_audio_batch;
static retro_input_poll_t         cb_poll;
static retro_input_state_t        cb_input;

static u32 fb[W * H];

static i16 input_state(unsigned port, unsigned device, unsigned index, unsigned id);

/* ---- state ---- */
typedef struct {
   i32 px, py;
   i32 lives, score, over, frame;
   i32 cool;
   struct { i32 x, y, active; } b[MAXB];
   struct { i32 x, y, vy, hp, active, kind; } e[MAXE];
   u32 rng;
   i32 sfx_kind, sfx_pos, sfx_len, sfx_freq;
} Game;

static Game g;

static u32 rnd(void)
{
   g.rng = g.rng * 1103515245u + 12345u;
   return (g.rng >> 16) & 0x7fff;
}

static void put(i32 x, i32 y, u32 col)
{
   if (x < 0 || y < 0 || x >= W || y >= H) return;
   fb[y * W + x] = col;
}

static void rect(i32 x, i32 y, i32 w, i32 h, u32 col)
{
   i32 j, i;
   for (j = 0; j < h; j++)
      for (i = 0; i < w; i++)
         put(x + i, y + j, col);
}

/* 3x5 font: digits 0-9, then A C E G M O R S T V */
static const u8 FONT[20][5] = {
   {7,5,5,5,7},{2,6,2,2,7},{7,1,7,4,7},{7,1,7,1,7},{5,5,7,1,1},
   {7,4,7,1,7},{7,4,7,5,7},{7,1,1,1,1},{7,5,7,5,7},{7,5,7,1,7},
   {7,5,7,5,5},{7,4,4,4,7},{7,4,7,4,7},{7,4,5,5,7},{5,7,7,5,5},
   {7,5,5,5,7},{7,5,7,6,5},{7,4,7,1,7},{7,1,2,2,2},{5,5,5,5,2}
};

static void glyph(u8 idx, i32 x, i32 y, u32 col)
{
   i32 r, c;
   for (r = 0; r < 5; r++) {
      u8 bits = FONT[idx][r];
      for (c = 0; c < 3; c++)
         if (bits & (4 >> c)) put(x + c, y + r, col);
   }
}
/* letter indices in FONT: A=10 C=11 E=12 G=13 M=14 O=15 R=16 S=17 T=18 V=19 */
static void text(const char *s, i32 x, i32 y, u32 col)
{
   while (*s) {
      char ch = *s++;
      if (ch == ' ') { x += 4; continue; }
      if (ch >= '0' && ch <= '9') glyph((u8)(ch - '0'), x, y, col);
      else {
         u8 idx = 0; int ok = 1;
         switch (ch) {
            case 'A': idx = 10; break;
            case 'C': idx = 11; break;
            case 'E': idx = 12; break;
            case 'G': idx = 13; break;
            case 'M': idx = 14; break;
            case 'O': idx = 15; break;
            case 'R': idx = 16; break;
            case 'S': idx = 17; break;
            case 'T': idx = 18; break;
            case 'V': idx = 19; break;
            default: ok = 0;
         }
         if (ok) glyph(idx, x, y, col);
      }
      x += 4;
   }
}

static void num(i32 v, i32 x, i32 y, u32 col)
{
   char buf[8]; int n = 0;
   if (v <= 0) { glyph(0, x, y, col); return; }
   while (v > 0 && n < 8) { buf[n++] = (char)('0' + (v % 10)); v /= 10; }
   while (n-- > 0) { glyph((u8)(buf[n] - '0'), x, y, col); x += 4; }
}

static void sfx(i32 kind, i32 freq, i32 len)
{
   g.sfx_kind = kind; g.sfx_freq = freq; g.sfx_len = len; g.sfx_pos = 0;
}

static void reset_game(void)
{
   memset(&g, 0, sizeof(g));
   g.px = W / 2;
   g.py = H - 18;
   g.lives = MAXLIFE;
   g.rng = 0x12345;
   g.sfx_kind = 0;
}

static void spawn(void)
{
   int i;
   for (i = 0; i < MAXE; i++) {
      if (!g.e[i].active) {
         g.e[i].active = 1;
         g.e[i].x = 12 + (i32)(rnd() % (W - 24));
         g.e[i].y = -10;
         g.e[i].vy = 1 + (i32)(g.score / 12) + (i32)(rnd() % 2);
         g.e[i].hp = 1;
         return;
      }
   }
}

static void update(void)
{
   int i, j;
   i32 down, left, right, fire;

   if (g.over) {
      if (input_state(0, RETRO_DEVICE_JOYPAD, 0, RETRO_DEVICE_ID_JOYPAD_START))
         reset_game();
      return;
   }

   g.frame++;
   left  = cb_input ? input_state(0, RETRO_DEVICE_JOYPAD, 0, RETRO_DEVICE_ID_JOYPAD_LEFT) : 0;
   right = cb_input ? input_state(0, RETRO_DEVICE_JOYPAD, 0, RETRO_DEVICE_ID_JOYPAD_RIGHT) : 0;
   down  = cb_input ? input_state(0, RETRO_DEVICE_JOYPAD, 0, RETRO_DEVICE_ID_JOYPAD_DOWN) : 0;
   fire  = cb_input ? input_state(0, RETRO_DEVICE_JOYPAD, 0, RETRO_DEVICE_ID_JOYPAD_B) : 0;

   g.px += (right - left) * 3;
   if (g.px < 8) g.px = 8;
   if (g.px > W - 8) g.px = W - 8;
   if (down) g.py = H - 12; else g.py = H - 18;

   if (g.cool > 0) g.cool--;
   if (fire && g.cool == 0) {
      for (i = 0; i < MAXB; i++) {
         if (!g.b[i].active) {
            g.b[i].active = 1; g.b[i].x = g.px; g.b[i].y = g.py - 6;
            g.cool = 6;
            sfx(1, 880, 6);
            break;
         }
      }
   }

   for (i = 0; i < MAXB; i++) {
      if (!g.b[i].active) continue;
      g.b[i].y -= 6;
      if (g.b[i].y < -4) g.b[i].active = 0;
   }

   if ((g.frame % (36 - g.score / 4 > 8 ? 36 - g.score / 4 : 8)) == 0) spawn();

   for (i = 0; i < MAXE; i++) {
      if (!g.e[i].active) continue;
      g.e[i].y += g.e[i].vy;
      if (g.e[i].y > H) { g.e[i].active = 0; continue; }
      /* bullet hits */
      for (j = 0; j < MAXB; j++) {
         if (!g.b[j].active) continue;
         if (g.b[j].x > g.e[i].x - 8 && g.b[j].x < g.e[i].x + 8 &&
             g.b[j].y > g.e[i].y - 6 && g.b[j].y < g.e[i].y + 6) {
            g.b[j].active = 0;
            g.e[i].active = 0;
            g.score++;
            sfx(2, 220, 8);
            break;
         }
      }
      /* player hit */
      if (g.e[i].active &&
          g.e[i].x > g.px - 8 && g.e[i].x < g.px + 8 &&
          g.e[i].y > g.py - 8 && g.e[i].y < g.py + 6) {
         g.e[i].active = 0;
         g.lives--;
         sfx(3, 110, 14);
         if (g.lives <= 0) { g.over = 1; sfx(4, 90, 30); }
      }
   }
}

static void draw(void)
{
   int i, r;
   u32 bg = 0x000A0A18u;

   /* background + stars */
   for (i = 0; i < W * H; i++) fb[i] = bg;
   for (i = 0; i < 40; i++) {
      i32 sx = (i32)((i * 97 + (g.frame >> 1)) % W);
      i32 sy = (i32)((i * 53 + (g.frame >> 2)) % H);
      put(sx, sy, 0x00404060u);
   }

   /* player ship */
   rect(g.px - 6, g.py, 12, 3, 0x0000E0FFu);
   rect(g.px - 3, g.py - 4, 6, 4, 0x00FFFFFFu);
   put(g.px, g.py - 6, 0x00FF4040u);

   /* bullets */
   for (i = 0; i < MAXB; i++)
      if (g.b[i].active) rect(g.b[i].x - 1, g.b[i].y, 2, 6, 0x00FFFF40u);

   /* enemies */
   for (i = 0; i < MAXE; i++) {
      if (!g.e[i].active) continue;
      rect(g.e[i].x - 6, g.e[i].y - 4, 12, 8, (g.e[i].vy > 2) ? 0x00FF3060u : 0x00FF9030u);
      put(g.e[i].x - 3, g.e[i].y - 1, 0x00000000u);
      put(g.e[i].x + 2, g.e[i].y - 1, 0x00000000u);
   }

   /* HUD */
   text("SCORE", 4, 4, 0x00FFFFFFu);
   num(g.score, 28, 4, 0x00FFFF40u);
   for (r = 0; r < g.lives; r++) {
      rect(W - 12 - r * 10, 5, 7, 3, 0x0000E0FFu);
   }

   if (g.over) {
      for (i = 0; i < W; i++) { put(i, 100, 0x00FF0000u); put(i, 128, 0x00FF0000u); }
      text("GAME OVER", W / 2 - 18, 110, 0x00FF4040u);
      text("START", W / 2 - 10, 118, 0x00FFFFFFu);
   }
}

static void audio(void)
{
   static i16 buf[1080];
   int n = 0, i;
   i32 vol = 0, per = 0, phase = 0;

   if (g.sfx_kind && g.sfx_pos < g.sfx_len) {
      vol = 9000;
      per = 16000 / g.sfx_freq;
   }
   for (i = 0; i < 533; i++) {
      i16 s = 0;
      if (vol) {
         phase++;
         if (phase >= per) phase = 0;
         s = (i16)((phase < per / 2) ? vol : -vol);
         if (g.sfx_kind == 2) s = (i16)(s >> 2);
         if (g.sfx_kind == 3 || g.sfx_kind == 4)
            s = (i16)((rnd() & 0x3fff) - 0x2000);
         g.sfx_pos++;
         if (g.sfx_pos >= g.sfx_len) { vol = 0; g.sfx_kind = 0; }
      }
      buf[n++] = s; buf[n++] = s;
   }
   if (cb_audio_batch) cb_audio_batch(buf, 533);
   else if (cb_audio) for (i = 0; i < 533; i++) cb_audio(buf[i * 2], buf[i * 2 + 1]);
}

/* small wrapper so the update code reads nicer */
static i16 input_state(unsigned port, unsigned device, unsigned index, unsigned id)
{
   return cb_input ? cb_input(port, device, index, id) : 0;
}

/* ---- libretro API ---- */
EXPORT unsigned retro_api_version(void) { return RETRO_API_VERSION; }

EXPORT void retro_set_environment(retro_environment_t cb) { cb_env = cb; }
EXPORT void retro_set_video_refresh(retro_video_refresh_t cb) { cb_video = cb; }
EXPORT void retro_set_audio_sample(retro_audio_sample_t cb) { cb_audio = cb; }
EXPORT void retro_set_audio_sample_batch(retro_audio_sample_batch_t cb) { cb_audio_batch = cb; }
EXPORT void retro_set_input_poll(retro_input_poll_t cb) { cb_poll = cb; }
EXPORT void retro_set_input_state(retro_input_state_t cb) { cb_input = cb; }

EXPORT void retro_init(void)
{
   unsigned fmt = RETRO_PIXEL_FORMAT_XRGB8888;
   if (cb_env) cb_env(RETRO_ENVIRONMENT_SET_PIXEL_FORMAT, &fmt);
   reset_game();
}

EXPORT void retro_deinit(void) {}

EXPORT void retro_get_system_info(struct retro_system_info *info)
{
   memset(info, 0, sizeof(*info));
   info->library_name = "StarBlaster";
   info->library_version = "1.0";
   info->valid_extensions = "myg";
   info->need_fullpath = 0;
   info->block_extract = 0;
}

EXPORT void retro_get_system_av_info(struct retro_system_av_info *av)
{
   memset(av, 0, sizeof(*av));
   av->geometry.base_width = W;
   av->geometry.base_height = H;
   av->geometry.max_width = W;
   av->geometry.max_height = H;
   av->geometry.aspect_ratio = 1.333333f;
   av->timing.fps = 60.0;
   av->timing.sample_rate = 32000.0;
}

EXPORT void retro_set_controller_port_device(unsigned port, unsigned device) {}

EXPORT void retro_reset(void) { reset_game(); }

EXPORT void retro_run(void)
{
   if (cb_poll) cb_poll();
   update();
   draw();
   if (cb_video) cb_video(fb, W, H, W * sizeof(u32));
   audio();
}

EXPORT size_t retro_serialize_size(void) { return sizeof(Game); }

EXPORT bool retro_serialize(void *data, size_t size)
{
   if (!data || size < sizeof(Game)) return 0;
   memcpy(data, &g, sizeof(Game));
   return 1;
}

EXPORT bool retro_unserialize(const void *data, size_t size)
{
   if (!data || size < sizeof(Game)) return 0;
   memcpy(&g, data, sizeof(Game));
   return 1;
}

EXPORT bool retro_load_game(const struct retro_game_info *info)
{
   (void)info;
   reset_game();
   return 1;
}

EXPORT void retro_unload_game(void) {}

EXPORT unsigned retro_get_region(void) { return RETRO_REGION_NTSC; }

EXPORT void *retro_get_memory_data(unsigned id) { (void)id; return 0; }
EXPORT size_t retro_get_memory_size(unsigned id) { (void)id; return 0; }
