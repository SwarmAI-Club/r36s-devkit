/* Minimal libretro frontend to smoke-test the core under qemu-mipsel-static */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <stdbool.h>
#include <dlfcn.h>
#include "libretro.h"

static uint32_t fb[320 * 240];
static int frames = 0;
static unsigned long hash = 5381;

static int dump_at = -1;
static void vid(const void *d, unsigned w, unsigned h, size_t pitch)
{
   if (d) {
      frames++; hash = hash * 33u + ((const uint32_t *)d)[frames % 64];
      if (frames == dump_at) {
         char name[64]; FILE *f; unsigned y, x;
         sprintf(name, "/tmp/frame_%d.ppm", frames);
         f = fopen(name, "wb");
         if (f) {
            fprintf(f, "P6\n%u %u\n255\n", w, h);
            for (y = 0; y < h; y++) {
               const uint32_t *row = (const uint32_t *)((const char *)d + y * pitch);
               for (x = 0; x < w; x++) {
                  uint32_t c = row[x];
                  fputc((c >> 16) & 255, f); fputc((c >> 8) & 255, f); fputc(c & 255, f);
               }
            }
            fclose(f);
            printf("wrote %s\n", name);
         }
      }
   }
}
static void aud(int16_t l, int16_t r) { (void)l; (void)r; }
static size_t audb(const int16_t *d, size_t f) { (void)d; return f; }
static void pol(void) {}
static int16_t in_state(unsigned p, unsigned dev, unsigned idx, unsigned id)
{
   (void)p; (void)dev; (void)idx;
   if (id == RETRO_DEVICE_ID_JOYPAD_RIGHT && frames < 100) return 1;
   if (id == RETRO_DEVICE_ID_JOYPAD_B && (frames % 9) < 3) return 1;
   if (id == RETRO_DEVICE_ID_JOYPAD_START && frames >= 850) return 1;
   return 0;
}
static bool env_cb(unsigned cmd, void *data) { (void)cmd; (void)data; return false; }

int main(int argc, char **argv)
{
   const char *path = (argc > 1) ? argv[1] : "./libemu_starblaster.so";
   void *h = dlopen(path, RTLD_NOW);
   if (!h) { printf("dlopen failed: %s\n", dlerror()); return 1; }

   if (argc > 2) dump_at = atoi(argv[2]);
   unsigned (*api)(void) = dlsym(h, "retro_api_version");
   void (*set_env)(retro_environment_t) = dlsym(h, "retro_set_environment");
   void (*set_vid)(retro_video_refresh_t) = dlsym(h, "retro_set_video_refresh");
   void (*set_aud)(retro_audio_sample_t) = dlsym(h, "retro_set_audio_sample");
   void (*set_audb)(retro_audio_sample_batch_t) = dlsym(h, "retro_set_audio_sample_batch");
   void (*set_pol)(retro_input_poll_t) = dlsym(h, "retro_set_input_poll");
   void (*set_in)(retro_input_state_t) = dlsym(h, "retro_set_input_state");
   void (*init)(void) = dlsym(h, "retro_init");
   void (*deinit)(void) = dlsym(h, "retro_deinit");
   void (*get_info)(struct retro_system_info *) = dlsym(h, "retro_get_system_info");
   void (*get_av)(struct retro_system_av_info *) = dlsym(h, "retro_get_system_av_info");
   bool (*load)(const struct retro_game_info *) = dlsym(h, "retro_load_game");
   void (*unload)(void) = dlsym(h, "retro_unload_game");
   void (*run)(void) = dlsym(h, "retro_run");
   size_t (*ssize)(void) = dlsym(h, "retro_serialize_size");
   bool (*ser)(void *, size_t) = dlsym(h, "retro_serialize");
   bool (*unser)(const void *, size_t) = dlsym(h, "retro_unserialize");

   if (!api || !init || !run || !load) { printf("missing symbols\n"); return 1; }

   printf("api_version=%u\n", api());
   set_env(env_cb); set_vid(vid); set_aud(aud); set_audb(audb);
   set_pol(pol); set_in(in_state);
   init();

   struct retro_system_info si; memset(&si, 0, sizeof si);
   get_info(&si);
   printf("core=%s ver=%s ext=%s need_fullpath=%d\n",
          si.library_name, si.library_version, si.valid_extensions, (int)si.need_fullpath);

   struct retro_system_av_info av; memset(&av, 0, sizeof av);
   get_av(&av);
   printf("geometry=%ux%u fps=%.1f rate=%.0f aspect=%.3f\n",
          av.geometry.base_width, av.geometry.base_height,
          av.timing.fps, av.timing.sample_rate, (double)av.geometry.aspect_ratio);

   struct retro_game_info gi; memset(&gi, 0, sizeof gi);
   gi.path = "test.myg";
   if (!load(&gi)) { printf("load_game failed\n"); return 1; }

   size_t sz = ssize ? ssize() : 0;
   printf("serialize_size=%u\n", (unsigned)sz);
   void *sbuf = malloc(sz ? sz : 1);

   for (int i = 0; i < 900; i++) run();
   printf("frames=%d hash=%08lx\n", frames, hash);

   if (sz && ser && unser) {
      printf("serialize=%d ", (int)ser(sbuf, sz));
      printf("unserialize=%d\n", (int)unser(sbuf, sz));
   }
   unload();
   deinit();
   printf("OK\n");
   return 0;
}
