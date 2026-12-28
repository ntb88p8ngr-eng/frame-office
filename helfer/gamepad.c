/* Virtueller Controller für Linux-Programme: fenster gamepad
 *
 * Meldet über /dev/uinput ein Gamepad an, wie es praktisch jedes Programm kennt (Aufteilung wie beim Xbox-360-Controller).
 * Liest Zeilen: "a ACHSE WERT" (Achse 0..7, Sticks -1000..1000, Trigger 0..1000, Steuerkreuz -1..1), "k TASTE 0|1", "s" schickt ab.
 */
#include <fcntl.h>
#include <linux/uinput.h>
#include <stdio.h>
#include <string.h>
#include <sys/ioctl.h>
#include <unistd.h>

int gamepad(void);

static int fd = -1;

static void senden(int art, int code, int wert)
{
	struct input_event e;
	memset(&e, 0, sizeof e);
	e.type = (unsigned short)art;
	e.code = (unsigned short)code;
	e.value = wert;
	if (write(fd, &e, sizeof e) < 0) return;
}

int gamepad(void)
{
	static const int tasten[] = {BTN_A, BTN_B, BTN_X, BTN_Y, BTN_TL, BTN_TR, BTN_SELECT, BTN_START, BTN_MODE, BTN_THUMBL, BTN_THUMBR};
	static const int achsen[] = {ABS_X, ABS_Y, ABS_RX, ABS_RY, ABS_Z, ABS_RZ, ABS_HAT0X, ABS_HAT0Y};
	fd = open("/dev/uinput", O_WRONLY | O_NONBLOCK | O_CLOEXEC);
	if (fd < 0) { puts("fehler SteamOS gibt den Zugriff auf virtuelle Controller nicht frei"); return 1; }
	ioctl(fd, UI_SET_EVBIT, EV_KEY);
	ioctl(fd, UI_SET_EVBIT, EV_ABS);
	for (unsigned i = 0; i < sizeof tasten / sizeof *tasten; i++) ioctl(fd, UI_SET_KEYBIT, tasten[i]);
	for (unsigned i = 0; i < 8; i++) {
		struct uinput_abs_setup s;
		memset(&s, 0, sizeof s);
		s.code = (unsigned short)achsen[i];
		s.absinfo.minimum = i < 4 ? -32768 : i < 6 ? 0 : -1;
		s.absinfo.maximum = i < 4 ? 32767 : i < 6 ? 255 : 1;
		if (i < 4) { s.absinfo.fuzz = 16; s.absinfo.flat = 128; }
		ioctl(fd, UI_SET_ABSBIT, achsen[i]);
		ioctl(fd, UI_ABS_SETUP, &s);
	}
	struct uinput_setup g;
	memset(&g, 0, sizeof g);
	g.id.bustype = BUS_USB;
	g.id.vendor = 0x045e;
	g.id.product = 0x028e;
	g.id.version = 0x0110;
	snprintf(g.name, sizeof g.name, "Frame Office Controller");
	if (ioctl(fd, UI_DEV_SETUP, &g) < 0 || ioctl(fd, UI_DEV_CREATE) < 0) { puts("fehler Der virtuelle Controller ließ sich nicht anlegen"); return 1; }
	puts("bereit");
	fflush(stdout);
	char z[64];
	while (fgets(z, sizeof z, stdin)) {
		int n, w;
		if (sscanf(z, "a %d %d", &n, &w) == 2 && n >= 0 && n < 8) {
			if (n < 4) w = w * 32767 / 1000;
			else if (n < 6) w = w * 255 / 1000;
			senden(EV_ABS, achsen[n], w);
		} else if (sscanf(z, "k %d %d", &n, &w) == 2 && n >= 0 && n < (int)(sizeof tasten / sizeof *tasten)) {
			senden(EV_KEY, tasten[n], w != 0);
		} else if (z[0] == 's') {
			senden(EV_SYN, SYN_REPORT, 0);
		}
	}
	ioctl(fd, UI_DEV_DESTROY);
	close(fd);
	return 0;
}
