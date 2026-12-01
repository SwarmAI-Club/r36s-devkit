# Build a libretro game core for the OLD MIPS R36S
# usage: make            -> libemu_mygame.so
NAME ?= mygame
CC   = mipsel-linux-gnu-gcc
CFLAGS = -O2 -fPIC -shared -nostdlib -ffreestanding -fno-builtin \
         -fno-stack-protector -fvisibility=hidden -march=mips32 -mabi=32 -Wall
TARGET = libemu_$(NAME).so

all: $(TARGET)
$(TARGET): game.c libretro.h
	$(CC) $(CFLAGS) -o $@ game.c
	@mipsel-linux-gnu-readelf -h $@ | grep -E "Class|Machine"
	@mipsel-linux-gnu-readelf -d $@ | grep NEEDED || echo "no shared-lib deps"

clean:
	rm -f $(TARGET)
