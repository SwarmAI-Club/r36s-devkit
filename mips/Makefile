# Star Blaster - libretro game core for the MIPS (old) R36S
CC = mipsel-linux-gnu-gcc
CFLAGS = -O2 -fPIC -shared -nostdlib -ffreestanding -fno-builtin -fno-stack-protector \
         -fvisibility=hidden -march=mips32 -mabi=32 -Wall -Wextra
TARGET = libemu_starblaster.so

all: $(TARGET)

$(TARGET): starblaster.c libretro.h
	$(CC) $(CFLAGS) -o $@ starblaster.c
	@mipsel-linux-gnu-readelf -h $@ | grep -E "Class|Machine"
	@mipsel-linux-gnu-readelf -d $@ | grep -E "NEEDED" || echo "no shared-lib dependencies"

fe_test: frontend_test.c
	mipsel-linux-gnu-gcc -static -O2 -o fe_test frontend_test.c -ldl

test: $(TARGET) fe_test
	qemu-mipsel-static ./fe_test $(TARGET)

clean:
	rm -f $(TARGET) fe_test
