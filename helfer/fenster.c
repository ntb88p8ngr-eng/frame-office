/* fenster: listet Linux-Fenster (X11) und spiegelt eines davon für Frame Office.
 *
 *   fenster liste
 *       je Zeile: display \t id \t breite \t hoehe \t klasse \t titel
 *   fenster uebersicht
 *       je Bildschirm eine Zeile für die Fehlersuche
 *   fenster spiegeln DISPLAY ID PFAD FPS
 *       schreibt Bilder nach PFAD.0 .. PFAD.2 (BGRX) und Angaben nach PFAD.kopf
 *       liest Eingaben von stdin:  m x y | d taste | u taste | k keysym 0/1 | r bilder_pro_s
 *       endet, sobald stdin geschlossen wird oder das Fenster verschwindet
 *
 * Die X11-Bibliotheken werden erst beim Start geladen, dadurch braucht der
 * Build für ARM64 nur einen Compiler und die Header.
 */
#define _GNU_SOURCE
#include <X11/Xlib.h>
#include <X11/Xutil.h>
#include <X11/extensions/XShm.h>
#include <X11/extensions/Xcomposite.h>
#include <X11/extensions/Xdamage.h>
#include <dirent.h>
#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ipc.h>
#include <sys/mman.h>
#include <sys/shm.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

#define FN(n) static __typeof__(n) *p_##n;
#define X11_LISTE \
	FN(XOpenDisplay) FN(XCloseDisplay) FN(XDefaultRootWindow) FN(XQueryTree) FN(XFree) FN(XGetWindowAttributes) \
	FN(XFetchName) FN(XGetClassHint) FN(XSetErrorHandler) FN(XSync) FN(XFlush) FN(XPending) FN(XNextEvent) \
	FN(XSelectInput) FN(XFreePixmap) FN(XInternAtom) FN(XGetWindowProperty) FN(XTranslateCoordinates) \
	FN(XKeysymToKeycode) FN(XGetImage) FN(XRaiseWindow) FN(XDisplayKeycodes) FN(XGetKeyboardMapping) \
	FN(XChangeKeyboardMapping) FN(XQueryKeymap)
X11_LISTE
FN(XShmQueryExtension) FN(XShmCreateImage) FN(XShmAttach) FN(XShmDetach) FN(XShmGetImage)
FN(XCompositeQueryExtension) FN(XCompositeNameWindowPixmap) FN(XCompositeRedirectWindow)
FN(XDamageQueryExtension) FN(XDamageCreate) FN(XDamageSubtract)
static int (*p_motion)(Display *, int, int, int, unsigned long);
static int (*p_button)(Display *, unsigned, Bool, unsigned long);
static int (*p_key)(Display *, unsigned, Bool, unsigned long);

static int fehler;
static int merken(Display *d, XErrorEvent *e) { (void)d; fehler = e->error_code; return 0; }

static void *lib(const char *n)
{
	return dlopen(n, RTLD_NOW | RTLD_GLOBAL);
}
#define HOL(h, n) (p_##n = (__typeof__(n) *)(h ? dlsym(h, #n) : NULL))

static int laden(void)
{
	void *x = lib("libX11.so.6"), *e = lib("libXext.so.6"), *c = lib("libXcomposite.so.1");
	void *d = lib("libXdamage.so.1"), *t = lib("libXtst.so.6");
	if (!x) return 0;
	HOL(x, XOpenDisplay); HOL(x, XCloseDisplay); HOL(x, XDefaultRootWindow); HOL(x, XQueryTree); HOL(x, XFree);
	HOL(x, XGetWindowAttributes); HOL(x, XFetchName); HOL(x, XGetClassHint); HOL(x, XSetErrorHandler); HOL(x, XSync);
	HOL(x, XFlush); HOL(x, XPending); HOL(x, XNextEvent); HOL(x, XSelectInput); HOL(x, XFreePixmap); HOL(x, XInternAtom);
	HOL(x, XGetWindowProperty); HOL(x, XTranslateCoordinates); HOL(x, XKeysymToKeycode); HOL(x, XGetImage); HOL(x, XRaiseWindow);
	HOL(x, XDisplayKeycodes); HOL(x, XGetKeyboardMapping); HOL(x, XChangeKeyboardMapping); HOL(x, XQueryKeymap);
	HOL(e, XShmQueryExtension); HOL(e, XShmCreateImage); HOL(e, XShmAttach); HOL(e, XShmDetach); HOL(e, XShmGetImage);
	HOL(c, XCompositeQueryExtension); HOL(c, XCompositeNameWindowPixmap); HOL(c, XCompositeRedirectWindow);
	HOL(d, XDamageQueryExtension); HOL(d, XDamageCreate); HOL(d, XDamageSubtract);
	if (t) {
		*(void **)&p_motion = dlsym(t, "XTestFakeMotionEvent");
		*(void **)&p_button = dlsym(t, "XTestFakeButtonEvent");
		*(void **)&p_key = dlsym(t, "XTestFakeKeyEvent");
	}
	p_XSetErrorHandler(merken);
	return 1;
}

static void sauber(char *s)
{
	for (; *s; s++)
		if ((unsigned char)*s < 32) *s = ' ';
}

static void titel(Display *d, Window w, char *aus, size_t n)
{
	Atom a = p_XInternAtom(d, "_NET_WM_NAME", False), u = p_XInternAtom(d, "UTF8_STRING", False), typ;
	int form;
	unsigned long anz, rest;
	unsigned char *p = NULL;
	aus[0] = 0;
	if (p_XGetWindowProperty(d, w, a, 0, 128, False, u, &typ, &form, &anz, &rest, &p) == Success && p) {
		snprintf(aus, n, "%s", (char *)p);
		p_XFree(p);
	}
	if (!aus[0]) {
		char *s = NULL;
		if (p_XFetchName(d, w, &s) && s) {
			snprintf(aus, n, "%s", s);
			p_XFree(s);
		}
	}
	sauber(aus);
}

static int kleinste_b = 300, kleinste_h = 200;   /* mit "alles" auch kleine und namenlose Fenster */

static int ausgeben(Display *d, const char *dn, Window w)
{
	XWindowAttributes a;
	fehler = 0;
	if (!p_XGetWindowAttributes(d, w, &a) || fehler || a.map_state != IsViewable || a.class != InputOutput) return 0;
	if (a.width < kleinste_b || a.height < kleinste_h) return 0;
	char t[512], k[256] = "";
	XClassHint h = {0};
	titel(d, w, t, sizeof t);
	if (p_XGetClassHint(d, w, &h)) {
		snprintf(k, sizeof k, "%s", h.res_class ? h.res_class : "");
		if (h.res_class) p_XFree(h.res_class);
		if (h.res_name) p_XFree(h.res_name);
	}
	sauber(k);
	if (!t[0] && !k[0]) {
		if (kleinste_b > 100) return 0;
		snprintf(t, sizeof t, "Fenster");
	}
	printf("%s\t0x%lx\t%d\t%d\t%s\t%s\n", dn, w, a.width, a.height, k, t);
	return 1;
}

static void baum(Display *d, const char *dn, Window w, int tiefe)
{
	Window r, e, *k = NULL;
	unsigned n = 0;
	fehler = 0;
	if (!p_XQueryTree(d, w, &r, &e, &k, &n)) return;
	for (unsigned i = n; i-- > 0;)
		if (!ausgeben(d, dn, k[i]) && tiefe < 2) baum(d, dn, k[i], tiefe + 1);
	if (k) p_XFree(k);
}

static int zaehlen(Display *d, Window w, int tiefe, int *alle, int *sichtbar)
{
	Window r, e, *k = NULL;
	unsigned n = 0;
	if (!p_XQueryTree(d, w, &r, &e, &k, &n)) return 0;
	for (unsigned i = 0; i < n; i++) {
		XWindowAttributes a;
		if (p_XGetWindowAttributes(d, k[i], &a)) {
			(*alle)++;
			if (a.map_state == IsViewable) (*sichtbar)++;
		}
		if (tiefe < 1) zaehlen(d, k[i], tiefe + 1, alle, sichtbar);
	}
	if (k) p_XFree(k);
	return 0;
}

static int liste(int uebersicht)
{
	DIR *o = opendir("/tmp/.X11-unix");
	struct dirent *e;
	int kinder = 0;
	if (!o) return 0;
	while ((e = readdir(o))) {
		int nr;
		char rest;
		if (sscanf(e->d_name, "X%d%c", &nr, &rest) != 1) continue;
		char dn[24];
		snprintf(dn, sizeof dn, ":%d", nr);
		/* jeder Bildschirm in einem eigenen Prozess: antwortet einer nicht, stören die anderen sich nicht daran */
		fflush(stdout);
		pid_t k = fork();
		if (k == 0) {
			alarm(2);
			Display *d = p_XOpenDisplay(dn);
			if (uebersicht) {
				int alle = 0, sichtbar = 0;
				if (d) zaehlen(d, p_XDefaultRootWindow(d), 0, &alle, &sichtbar);
				printf("Bildschirm %s: %s, %d Fenster, %d sichtbar\n", dn, d ? "offen" : "verschlossen", alle, sichtbar);
			} else if (d) baum(d, dn, p_XDefaultRootWindow(d), 0);
			fflush(stdout);
			_exit(0);
		}
		if (k > 0) kinder++;
	}
	closedir(o);
	while (kinder-- > 0) wait(NULL);
	return 0;
}

static double jetzt(void)
{
	struct timespec t;
	clock_gettime(CLOCK_MONOTONIC, &t);
	return t.tv_sec + t.tv_nsec * 1e-9;
}

struct kopf { uint32_t magie, nummer, platz, breite, hoehe, summe; };

static struct { int fd; uint8_t *p; size_t n; } puffer[3];
static char pfad[400];

static void aufraeumen(void)
{
	char s[420];
	for (int i = 0; i < 3; i++) {
		snprintf(s, sizeof s, "%s.%d", pfad, i);
		unlink(s);
	}
	snprintf(s, sizeof s, "%s.kopf", pfad);
	unlink(s);
}

static void ende(int s) { (void)s; aufraeumen(); _exit(0); }

static uint8_t *platz(int i, size_t n)
{
	if (puffer[i].n == n) return puffer[i].p;
	if (puffer[i].p) munmap(puffer[i].p, puffer[i].n);
	puffer[i].p = NULL;
	puffer[i].n = 0;
	if (ftruncate(puffer[i].fd, (off_t)n)) return NULL;
	void *p = mmap(NULL, n, PROT_READ | PROT_WRITE, MAP_SHARED, puffer[i].fd, 0);
	if (p == MAP_FAILED) return NULL;
	puffer[i].p = p;
	puffer[i].n = n;
	return p;
}

static double takt;

/* ---- Tasten: ein Zeichen kommt als Keysym. Liegt es auf der Umschalt- oder AltGr-Ebene, wird die passende Taste kurz
 * mitgedrückt; fehlt es in der Belegung ganz, bekommt es eine freie Taste. So kommen @, € und ß auch bei US-Belegung an. */
#define UMSCHALT 0xffe1UL
#define EBENE3 0xfe03UL

static struct { unsigned long sym; KeyCode code; } gedrueckt[256];
static int n_gedrueckt;
static KeyCode frei[8];
static int n_frei = -1, naechste;

static int unten(const char *stand, KeyCode c)
{
	return c && (stand[c >> 3] >> (c & 7) & 1);
}

/* Taste und Ebene (0, 1 Umschalt, 2 AltGr, 3 beides) zu einem Keysym */
static KeyCode finden(Display *d, unsigned long k, int *ebene)
{
	int von, bis, je;
	p_XDisplayKeycodes(d, &von, &bis);
	KeySym *t = p_XGetKeyboardMapping(d, (KeyCode)von, bis - von + 1, &je);
	KeyCode c = 0;
	static const int spalte[4] = { 0, 1, 4, 5 };
	if (!t) return p_XKeysymToKeycode(d, k);
	for (int e = 0; e < 4 && !c; e++)
		for (int i = 0; spalte[e] < je && i <= bis - von; i++)
			if (t[i * je + spalte[e]] == k) { c = (KeyCode)(von + i); *ebene = e; break; }
	/* Kleinbuchstabe steht allein: X versteht den Großbuchstaben als Umschalt-Ebene */
	if (!c && k < 0x100 && k >= 'A' && k <= 'Z') {
		c = p_XKeysymToKeycode(d, k + 32);
		*ebene = 1;
	}
	if (n_frei < 0) {
		n_frei = 0;
		for (int i = bis - von; i >= 0 && n_frei < 8; i--) {
			int leer = 1;
			for (int j = 0; j < je; j++) if (t[i * je + j]) leer = 0;
			if (leer) frei[n_frei++] = (KeyCode)(von + i);
		}
	}
	p_XFree(t);
	if (!c && n_frei > 0) {
		KeySym neu[2] = { k, k };
		c = frei[naechste];
		naechste = (naechste + 1) % n_frei;
		p_XChangeKeyboardMapping(d, c, 2, neu, 1);
		p_XSync(d, False);
		usleep(12000);              /* Programme lesen die neue Belegung erst nach */
		*ebene = 0;
	}
	return c;
}

static void taste(Display *d, unsigned long k, int an)
{
	int i;
	for (i = 0; i < n_gedrueckt && gedrueckt[i].sym != k; i++) ;
	if (!an) {
		KeyCode c = i < n_gedrueckt ? gedrueckt[i].code : p_XKeysymToKeycode(d, k);
		if (c) p_key(d, c, False, 0);
		if (i < n_gedrueckt) gedrueckt[i] = gedrueckt[--n_gedrueckt];
		return;
	}
	if (i < n_gedrueckt) return;        /* gehalten: der X-Server wiederholt selbst */
	int ebene = 0;
	KeyCode c = finden(d, k, &ebene), um = p_XKeysymToKeycode(d, UMSCHALT), um2 = p_XKeysymToKeycode(d, UMSCHALT + 1), drei = p_XKeysymToKeycode(d, EBENE3);
	if (!c) return;
	char stand[32];
	p_XQueryKeymap(d, stand);
	int war_um = unten(stand, um), war_um2 = unten(stand, um2), war_3 = unten(stand, drei), sonder = k >= 0xfe00 && k < 0x10000;
	int will_um = ebene & 1, will_3 = ebene >> 1;
	int weg_um = !sonder && !will_um && (war_um || war_um2), dazu_um = !sonder && will_um && !war_um && !war_um2, dazu_3 = !sonder && will_3 && !war_3 && drei;
	if (weg_um) { if (war_um) p_key(d, um, False, 0); if (war_um2) p_key(d, um2, False, 0); }
	if (dazu_3) p_key(d, drei, True, 0);
	if (dazu_um) p_key(d, um, True, 0);
	p_key(d, c, True, 0);
	if (dazu_um) p_key(d, um, False, 0);
	if (dazu_3) p_key(d, drei, False, 0);
	if (weg_um) { if (war_um) p_key(d, um, True, 0); if (war_um2) p_key(d, um2, True, 0); }
	if (n_gedrueckt < 256) { gedrueckt[n_gedrueckt].sym = k; gedrueckt[n_gedrueckt++].code = c; }
}

static void eingabe(Display *d, Window w, char *z)
{
	int a, b;
	unsigned long k;
	if (sscanf(z, "m %d %d", &a, &b) == 2 && p_motion) {
		int x, y;
		Window c;
		if (p_XTranslateCoordinates(d, w, p_XDefaultRootWindow(d), a, b, &x, &y, &c)) p_motion(d, -1, x, y, 0);
	} else if (sscanf(z, "d %d", &a) == 1 && p_button) {
		p_button(d, (unsigned)a, True, 0);
	} else if (sscanf(z, "u %d", &a) == 1 && p_button) {
		p_button(d, (unsigned)a, False, 0);
	} else if (sscanf(z, "k %lu %d", &k, &b) == 2 && p_key) {
		taste(d, k, b != 0);
	} else if (sscanf(z, "r %d", &a) == 1) {
		if (a >= 1 && a <= 120) takt = 1.0 / a;
	} else if (z[0] == 'v') {
		p_XRaiseWindow(d, w);
	}
	p_XFlush(d);
}

static int spiegeln(const char *dn, Window w, double fps)
{
	Display *d = p_XOpenDisplay(dn);
	if (!d) { puts("fehler Display nicht erreichbar"); return 1; }
	XWindowAttributes a;
	if (!p_XGetWindowAttributes(d, w, &a) || fehler) { puts("fehler Fenster nicht gefunden"); return 1; }
	int kfd, e0, e1, dmg_ev = -1;
	char s[420];
	for (int i = 0; i < 3; i++) {
		snprintf(s, sizeof s, "%s.%d", pfad, i);
		puffer[i].fd = open(s, O_RDWR | O_CREAT | O_TRUNC, 0600);
		if (puffer[i].fd < 0) { puts("fehler Speicher"); return 1; }
	}
	snprintf(s, sizeof s, "%s.kopf", pfad);
	kfd = open(s, O_RDWR | O_CREAT | O_TRUNC, 0600);

	p_XSelectInput(d, w, StructureNotifyMask);
	int comp = p_XCompositeQueryExtension && p_XCompositeQueryExtension(d, &e0, &e1);
	if (comp) p_XCompositeRedirectWindow(d, w, CompositeRedirectAutomatic);
	Damage dmg = 0;
	if (p_XDamageQueryExtension && p_XDamageQueryExtension(d, &dmg_ev, &e1))
		dmg = p_XDamageCreate(d, w, XDamageReportNonEmpty);
	else
		dmg_ev = -1;
	int shm = p_XShmQueryExtension && p_XShmQueryExtension(d);
	p_XSync(d, False);
	fehler = 0;

	XShmSegmentInfo si = {0};
	XImage *bild = NULL;
	Pixmap pix = 0;
	int bb = 0, hh = 0, neu = 1, schmutz = 1, bilder = 0;
	uint32_t nummer = 0;
	takt = 1.0 / fps;
	double naechst = jetzt(), stat = jetzt(), zwang = 0;
	char zeile[256];
	size_t zl = 0;
	fcntl(0, F_SETFL, fcntl(0, F_GETFL) | O_NONBLOCK);
	puts("bereit");
	fflush(stdout);

	for (;;) {
		while (p_XPending(d)) {
			XEvent ev;
			p_XNextEvent(d, &ev);
			if (ev.type == DestroyNotify || ev.type == UnmapNotify) {
				if (ev.xany.window == w || ev.xdestroywindow.window == w) { puts("ende Fenster geschlossen"); return 0; }
			} else if (ev.type == ConfigureNotify) {
				if (ev.xconfigure.width != bb || ev.xconfigure.height != hh) neu = 1;
			} else if (dmg_ev >= 0 && ev.type == dmg_ev + XDamageNotify) {
				schmutz = 1;
			}
		}
		char c[256];
		ssize_t n;
		while ((n = read(0, c, sizeof c)) > 0)
			for (ssize_t i = 0; i < n; i++) {
				if (c[i] == '\n') { zeile[zl] = 0; eingabe(d, w, zeile); zl = 0; }
				else if (zl < sizeof zeile - 1) zeile[zl++] = c[i];
			}
		if (n == 0) return 0;

		double t = jetzt();
		if (t >= naechst && (schmutz || dmg_ev < 0 || t > zwang)) {
			if (neu) {
				fehler = 0;
				if (!p_XGetWindowAttributes(d, w, &a) || fehler) { puts("ende Fenster geschlossen"); return 0; }
				bb = a.width; hh = a.height;
				if (bild) { if (shm) { p_XShmDetach(d, &si); shmdt(si.shmaddr); } XDestroyImage(bild); bild = NULL; }
				if (pix) { p_XFreePixmap(d, pix); pix = 0; }
				if (comp) { pix = p_XCompositeNameWindowPixmap(d, w); p_XSync(d, False); if (fehler) { pix = 0; fehler = 0; } }
				if (shm) {
					bild = p_XShmCreateImage(d, a.visual, (unsigned)a.depth, ZPixmap, NULL, &si, (unsigned)bb, (unsigned)hh);
					si.shmid = bild ? shmget(IPC_PRIVATE, (size_t)bild->bytes_per_line * (size_t)hh, IPC_CREAT | 0600) : -1;
					if (si.shmid >= 0) {
						si.shmaddr = bild->data = shmat(si.shmid, 0, 0);
						si.readOnly = False;
						p_XShmAttach(d, &si);
						p_XSync(d, False);
						shmctl(si.shmid, IPC_RMID, 0);
						if (fehler) { shmdt(si.shmaddr); bild->data = NULL; XDestroyImage(bild); bild = NULL; shm = 0; fehler = 0; }
					} else shm = 0;
				}
				neu = 0;
			}
			if (dmg) p_XDamageSubtract(d, dmg, None, None);
			fehler = 0;
			XImage *q = bild;
			if (shm) p_XShmGetImage(d, pix ? pix : w, bild, 0, 0, AllPlanes);
			else q = p_XGetImage(d, pix ? pix : w, 0, 0, (unsigned)bb, (unsigned)hh, AllPlanes, ZPixmap);
			p_XSync(d, False);
			if (!fehler && q && q->bits_per_pixel == 32) {
				uint32_t pl = (nummer + 1) % 3;
				size_t zb = (size_t)bb * 4;
				uint8_t *z = platz((int)pl, zb * (size_t)hh);
				if (z) {
					for (int y = 0; y < hh; y++) memcpy(z + zb * (size_t)y, q->data + q->bytes_per_line * y, zb);
					struct kopf k = {0x46454E53, ++nummer, pl, (uint32_t)bb, (uint32_t)hh, 0};
					k.summe = k.nummer ^ k.platz ^ k.breite ^ k.hoehe;
					if (pwrite(kfd, &k, sizeof k, 0) != sizeof k) return 1;
					bilder++;
				}
			} else if (fehler) {
				neu = 1;
			}
			if (!shm && q) XDestroyImage(q);
			schmutz = 0;
			zwang = t + 1.0;
			naechst = t - naechst > takt * 2 ? t + takt : naechst + takt;
		}
		if (t - stat >= 1.0) {
			printf("fps %.1f\n", bilder / (t - stat));
			fflush(stdout);
			bilder = 0;
			stat = t;
		}
		struct pollfd pf[2] = {{0, POLLIN, 0}, {ConnectionNumber(d), POLLIN, 0}};
		double w8 = schmutz || dmg_ev < 0 ? naechst - jetzt() : .02;
		poll(pf, 2, w8 > 0 ? (int)(w8 * 1000) + 1 : 0);
		if ((pf[0].revents & (POLLHUP | POLLERR)) && !(pf[0].revents & POLLIN)) return 0;
	}
}

int gamepad(void);

int main(int n, char **a)
{
	if (n == 2 && !strcmp(a[1], "gamepad")) return gamepad();
	if (!laden()) { puts("fehler X11 fehlt"); return 2; }
	if (n == 2 && !strcmp(a[1], "liste")) return liste(0);
	if (n == 2 && !strcmp(a[1], "alles")) {
		kleinste_b = kleinste_h = 48;
		return liste(0);
	}
	if (n == 2 && !strcmp(a[1], "uebersicht")) return liste(1);
	if (n == 6 && !strcmp(a[1], "spiegeln")) {
		snprintf(pfad, sizeof pfad, "%s", a[4]);
		signal(SIGTERM, ende);
		signal(SIGINT, ende);
		signal(SIGPIPE, ende);
		double f = atof(a[5]);
		int r = spiegeln(a[2], strtoul(a[3], NULL, 0), f < 1 ? 30 : f > 120 ? 120 : f);
		fflush(stdout);
		aufraeumen();
		return r;
	}
	fputs("Aufruf: fenster liste | fenster spiegeln DISPLAY ID PFAD FPS\n", stderr);
	return 2;
}
