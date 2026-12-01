/* game.c - minimal libretro game core template for the MIPS R36S
 *
 * Copy this folder, rename, and write your game in update()/draw().
 *
 * Build:  make
 * Output: libemu_<yourgame>.so  (ELF32 MIPS, no shared-lib dependencies)
 *
 * The old R36S frontend (rkgame) loads it like any emulator core.
 * Video: 320x240 XRGB8888 (frontend scales to 640x480)
 * Audio: 32000 Hz, 60 fps
 */
#include "libretro.h"

#define W 320
#define H 240
#define EXPORT __attribute__((visibility("default"))) __attribute__((used))

/* freestanding runtime (no libc) */
void *memcpy(void *d, const void *s, size_t n) { unsigned char *a = d; const unsigned char *b = s; while (n--) *a++ = *b++; return d; }
void *memset(void *d, int c, size_t n) { unsigned char *a = d; while (n--) *a++ = (unsigned char)c; return d; }

static retro_environment_t cb_env;
static retro_video_refresh_t cb_video;
static retro_audio_sample_t cb_audio;
static retro_audio_sample_batch_t cb_audio_batch;
static retro_input_poll_t cb_poll;
static retro_input_state_t cb_input;

static uint32_t fb[W * H];
static int frame;
static int px = W / 2, py = H / 2;

static void put(int x, int y, uint32_t c)
{
   if (x < 0 || y < 0 || x >= W || y >= H) return;
   fb[y * W + x] = c;
}
static void rect(int x, int y, int w, int h, uint32_t c)
{
   int i, j;
   for (j = 0; j < h; j++) for (i = 0; i < w; i++) put(x + i, y + j, c);
}

static void update(void)
{
   int l = cb_input ? cb_input(0, RETRO_DEVICE_JOYPAD, 0, RETRO_DEVICE_ID_JOYPAD_LEFT) : 0;
   int r = cb_input ? cb_input(0, RETRO_DEVICE_JOYPAD, 0, RETRO_DEVICE_ID_JOYPAD_RIGHT) : 0;
   int u = cb_input ? cb_input(0, RETRO_DEVICE_JOYPAD, 0, RETRO_DEVICE_ID_JOYPAD_UP) : 0;
   int d = cb_input ? cb_input(0, RETRO_DEVICE_JOYPAD, 0, RETRO_DEVICE_ID_JOYPAD_DOWN) : 0;
   px += (r - l) * 3;
   py += (d - u) * 3;
   if (px < 8) px = 8; if (px > W - 8) px = W - 8;
   if (py < 8) py = 8; if (py > H - 8) py = H - 8;
   frame++;
}

static void draw(void)
{
   int i;
   for (i = 0; i < W * H; i++) fb[i] = 0x000A0A18u;
   rect(px - 8, py - 8, 16, 16, 0x0000E0FFu);
   rect(W / 2 - 40, 8, 80, 3, 0x00FFFFFFu);
}

static void audio(void)
{
   static int16_t buf[1066];
   int i;
   for (i = 0; i < 533; i++) { buf[i * 2] = 0; buf[i * 2 + 1] = 0; }
   if (cb_audio_batch) cb_audio_batch(buf, 533);
   else if (cb_audio) for (i = 0; i < 533; i++) cb_audio(0, 0);
}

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
}

EXPORT void retro_deinit(void) {}

EXPORT void retro_get_system_info(struct retro_system_info *info)
{
   memset(info, 0, sizeof(*info));
   info->library_name = "MyGame";
   info->library_version = "1.0";
   info->valid_extensions = "nes";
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

EXPORT void retro_set_controller_port_device(unsigned p, unsigned d) { (void)p; (void)d; }
EXPORT void retro_reset(void) { px = W / 2; py = H / 2; }

EXPORT void retro_run(void)
{
   if (cb_poll) cb_poll();
   update();
   draw();
   if (cb_video) cb_video(fb, W, H, W * sizeof(uint32_t));
   audio();
}

EXPORT size_t retro_serialize_size(void) { return 16; }
EXPORT bool retro_serialize(void *data, size_t size)
{
   if (!data || size < 16) return 0;
   ((int *)data)[0] = px; ((int *)data)[1] = py; ((int *)data)[2] = frame;
   return 1;
}
EXPORT bool retro_unserialize(const void *data, size_t size)
{
   if (!data || size < 16) return 0;
   px = ((const int *)data)[0]; py = ((const int *)data)[1]; frame = ((const int *)data)[2];
   return 1;
}

EXPORT bool retro_load_game(const struct retro_game_info *info) { (void)info; return 1; }
EXPORT void retro_unload_game(void) {}
EXPORT unsigned retro_get_region(void) { return RETRO_REGION_NTSC; }
EXPORT void *retro_get_memory_data(unsigned id) { (void)id; return 0; }
EXPORT size_t retro_get_memory_size(unsigned id) { (void)id; return 0; }
