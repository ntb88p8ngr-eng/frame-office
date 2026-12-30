/* fenster: listet Linux-Fenster (X11) und spiegelt eines davon für Frame Office.
 *
 *   fenster liste|alles [DISPLAY]
 *       display, id, breite, hoehe, klasse, titel, pid, sitzung, eltern, dialog, menue (Tab)
 *   fenster uebersicht
 *       je Bildschirm eine Zeile für die Fehlersuche
 *   fenster ablage [DISPLAY]
 *       der zuletzt kopierte Text aus allen offenen Umgebungen, davor eine Zeile mit seinem Alter in Millisekunden
 *   fenster spiegeln DISPLAY ID PFAD FPS
 *       schreibt Bilder nach PFAD.0 .. PFAD.2 (BGRX) und Angaben nach PFAD.kopf
 *       liest Eingaben von stdin:  m x y | d taste | u taste | k keysym 0/1 | r bilder_pro_s | s feinste_stufe
 *       z XID bestätigt das angezeigte Bild, v aktiviert das Ziel, l lässt alle Tasten los
 *       meldet jede Sekunde "fps BILDER MILLISEKUNDEN PROZENT": Bilder je Sekunde, Dauer eines Abgriffs, Verkleinerung
 *       endet, sobald stdin geschlossen wird oder das Fenster verschwindet
 *
 * Die X11-Bibliotheken werden erst beim Start geladen, dadurch braucht der
 * Build für ARM64 nur einen Compiler und die Header.
 */
#define _GNU_SOURCE
#include <X11/Xlib.h>
#include <X11/Xatom.h>
#include <X11/Xutil.h>
#include <X11/extensions/XShm.h>
#include <X11/extensions/Xcomposite.h>
#include <X11/extensions/Xdamage.h>
#include <X11/extensions/Xrender.h>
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
#include <strings.h>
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
	FN(XSelectInput) FN(XChangeProperty) FN(XResizeWindow) FN(XFreePixmap) FN(XInternAtom) FN(XGetWindowProperty) FN(XTranslateCoordinates) \
	FN(XKeysymToKeycode) FN(XGetImage) FN(XRaiseWindow) FN(XDisplayKeycodes) FN(XGetKeyboardMapping) \
	FN(XChangeKeyboardMapping) FN(XQueryKeymap) FN(XCreatePixmap) \
	FN(XGetTransientForHint) FN(XGetSelectionOwner) FN(XConvertSelection) FN(XCreateSimpleWindow) \
	FN(XSetSelectionOwner) FN(XSendEvent) FN(XGetInputFocus) FN(XSetInputFocus)
X11_LISTE
FN(XShmQueryExtension) FN(XShmCreateImage) FN(XShmAttach) FN(XShmDetach) FN(XShmGetImage)
FN(XCompositeQueryExtension) FN(XCompositeNameWindowPixmap) FN(XCompositeRedirectWindow)
FN(XDamageQueryExtension) FN(XDamageCreate) FN(XDamageSubtract) FN(XDamageDestroy)
FN(XRenderQueryExtension) FN(XRenderFindVisualFormat) FN(XRenderFindStandardFormat) FN(XRenderCreatePicture) FN(XRenderFreePicture)
FN(XRenderSetPictureFilter) FN(XRenderSetPictureTransform) FN(XRenderComposite)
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
	void *d = lib("libXdamage.so.1"), *t = lib("libXtst.so.6"), *r = lib("libXrender.so.1");
	if (!x) return 0;
	HOL(x, XOpenDisplay); HOL(x, XCloseDisplay); HOL(x, XDefaultRootWindow); HOL(x, XQueryTree); HOL(x, XFree);
	HOL(x, XGetWindowAttributes); HOL(x, XFetchName); HOL(x, XGetClassHint); HOL(x, XSetErrorHandler); HOL(x, XSync);
	HOL(x, XFlush); HOL(x, XPending); HOL(x, XNextEvent); HOL(x, XSelectInput); HOL(x, XChangeProperty); HOL(x, XResizeWindow); HOL(x, XFreePixmap); HOL(x, XInternAtom);
	HOL(x, XGetWindowProperty); HOL(x, XTranslateCoordinates); HOL(x, XKeysymToKeycode); HOL(x, XGetImage); HOL(x, XRaiseWindow);
	HOL(x, XDisplayKeycodes); HOL(x, XGetKeyboardMapping); HOL(x, XChangeKeyboardMapping); HOL(x, XQueryKeymap);
	HOL(e, XShmQueryExtension); HOL(e, XShmCreateImage); HOL(e, XShmAttach); HOL(e, XShmDetach); HOL(e, XShmGetImage);
	HOL(c, XCompositeQueryExtension); HOL(c, XCompositeNameWindowPixmap); HOL(c, XCompositeRedirectWindow);
	HOL(x, XCreatePixmap); HOL(x, XGetTransientForHint); HOL(x, XGetSelectionOwner); HOL(x, XConvertSelection); HOL(x, XCreateSimpleWindow);
	HOL(x, XSetSelectionOwner); HOL(x, XSendEvent);
	HOL(x, XGetInputFocus); HOL(x, XSetInputFocus);
	HOL(d, XDamageDestroy);
	HOL(d, XDamageQueryExtension); HOL(d, XDamageCreate); HOL(d, XDamageSubtract);
	HOL(r, XRenderQueryExtension); HOL(r, XRenderFindVisualFormat); HOL(r, XRenderFindStandardFormat); HOL(r, XRenderCreatePicture);
	HOL(r, XRenderFreePicture); HOL(r, XRenderSetPictureFilter); HOL(r, XRenderSetPictureTransform); HOL(r, XRenderComposite);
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
static unsigned long prozess(Display *, Window);

static int hat_atom(Display *d, Window w, const char *liste, const char *name)
{
	Atom typ, gesucht = p_XInternAtom(d, name, False);
	int form, da = 0;
	unsigned long n, rest;
	unsigned char *p = NULL;
	if (p_XGetWindowProperty(d, w, p_XInternAtom(d, liste, False), 0, 32, False, XA_ATOM,
				&typ, &form, &n, &rest, &p) == Success && p) {
		for (unsigned long i = 0; form == 32 && i < n; i++)
			if (((Atom *)p)[i] == gesucht) da = 1;
		p_XFree(p);
	}
	return da;
}

static int dialog(Display *d, Window w, Window *eltern)
{
	*eltern = None;
	return (p_XGetTransientForHint(d, w, eltern) && *eltern) ||
		hat_atom(d, w, "_NET_WM_WINDOW_TYPE", "_NET_WM_WINDOW_TYPE_DIALOG") ||
		hat_atom(d, w, "_NET_WM_STATE", "_NET_WM_STATE_MODAL");
}

/* Manche Fensterverwalter legen einen unbenannten Rahmen um das eigentliche Programm.
 * WM_STATE sitzt auf dem Client. Nur bei einem Rahmen nach innen gehen. */
static Window client(Display *d, Window w)
{
	if (prozess(d, w)) return w;
	Window r, e, *k = NULL, gefunden = w;
	unsigned n = 0;
	if (!p_XQueryTree(d, w, &r, &e, &k, &n)) return w;
	Atom stand = p_XInternAtom(d, "WM_STATE", False), typ;
	for (unsigned i = 0; i < n; i++) {
		int form;
		unsigned long zahl, rest;
		unsigned char *p = NULL;
		int ok = p_XGetWindowProperty(d, k[i], stand, 0, 0, False, AnyPropertyType, &typ, &form, &zahl, &rest, &p);
		if (p) p_XFree(p);
		if (ok == Success && typ == stand) { gefunden = k[i]; break; }
	}
	if (k) p_XFree(k);
	return gefunden;
}

static int ausgeben(Display *d, const char *dn, Window w)
{
	XWindowAttributes a;
	fehler = 0;
	if (!p_XGetWindowAttributes(d, w, &a) || fehler || a.map_state != IsViewable || a.class != InputOutput) return 0;
	if (a.width < kleinste_b || a.height < kleinste_h) return 0;
	if (!a.override_redirect) {
		Window innen = client(d, w);
		if (innen != w) {
			w = innen;
			if (!p_XGetWindowAttributes(d, w, &a) || a.map_state != IsViewable) return 0;
		}
	}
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
	unsigned long pid = prozess(d, w);
	pid_t sid = pid && pid <= INT32_MAX ? getsid((pid_t)pid) : 0;
	Window eltern;
	int dlg = dialog(d, w, &eltern);
	printf("%s\t0x%lx\t%d\t%d\t%s\t%s\t%lu\t%ld\t0x%lx\t%d\t%d\n",
		dn, w, a.width, a.height, k, t, pid, (long)(sid > 0 ? sid : 0), eltern, dlg, a.override_redirect);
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

static int liste(int uebersicht, const char *nur)
{
	if (nur) {       /* gamescope kennt sein DISPLAY, auch ohne Socket-Datei in /tmp */
		alarm(2);
		Display *d = p_XOpenDisplay(nur);
		if (!d) return 2;
		baum(d, nur, p_XDefaultRootWindow(d), 0);
		return 0;
	}
	DIR *o = opendir("/tmp/.X11-unix");
	struct dirent *e;
	int kinder = 0, fehler = 0;
	if (!o) return 2;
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
			_exit(d ? 0 : 2);
		}
		if (k > 0) kinder++;
		else fehler = 1;
	}
	closedir(o);
	if (!kinder) return 2;
	while (kinder-- > 0) {
		int status;
		if (wait(&status) < 0 || !WIFEXITED(status) || WEXITSTATUS(status)) fehler = 1;
	}
	return fehler ? 2 : 0;
}

static double jetzt(void)
{
	struct timespec t;
	clock_gettime(CLOCK_MONOTONIC, &t);
	return t.tv_sec + t.tv_nsec * 1e-9;
}

/* breite, hoehe: Maß des Bildes; voll_b, voll_h: Maß des Fensters. Das Bild ist kleiner, solange sich viel bewegt. */
struct kopf { uint32_t magie, nummer, platz, breite, hoehe, voll_b, voll_h, summe, ziel; };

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

/* ---- Verkleinern: Ein volles Bild vom Grafikspeicher zu holen kann länger dauern als ein Bildwechsel. Dann rechnet der
 * X-Server das Fenster vorher kleiner (auf der Grafikeinheit), und es kommen weniger Punkte herüber. Steht das Bild still,
 * folgt noch eines in voller Größe: Schrift bleibt scharf, Videos bleiben flüssig. */
static const int STUFE[] = { 1000, 750, 667, 500 };
#define STUFEN 4
static int stufe, feinste;                      /* 0 = volle Größe; feinste: feiner darf es bei Bewegung nicht werden */

static int naechste_stufe(int jetzige, double ms, double takt_ms, int *ruhig)
{
	double frei = takt_ms * .5;
	if (ms > frei && jetzige < STUFEN - 1) { *ruhig = 0; return jetzige + 1; }
	if (jetzige > feinste) {
		double v = (double)STUFE[jetzige - 1] / STUFE[jetzige];
		if (ms * v * v < frei * .6) {
			if (++*ruhig >= 6) { *ruhig = 0; return jetzige - 1; }
			return jetzige;
		}
	}
	*ruhig = 0;
	return jetzige;
}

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

static Window oberstes(Display *, Window);
static int gehoert(Display *, Window, Window, Window, int);
static int mx, my, ort_da, tasten[8], codes[256];
static Window bestaetigt;

/* XTest klickt auf dem ganzen Display. Nach einem Fensterwechsel erst den richtigen
 * Client aktivieren, dann die Stelle prüfen. Ein eigenes Klappmenü bleibt vorne. */
static int aktivieren(Display *d, Window w)
{
	Window oben = oberstes(d, w), fokus;
	int zurueck;
	p_XGetInputFocus(d, &fokus, &zurueck);
	if (fokus == w || (fokus > PointerRoot && oberstes(d, fokus) == oben)) return 1;
	p_XRaiseWindow(d, oben);
	p_XSetInputFocus(d, w, RevertToParent, CurrentTime);
	p_XGetInputFocus(d, &fokus, &zurueck);
	return fokus == w || (fokus > PointerRoot && oberstes(d, fokus) == oben);
}

static int klickbar(Display *d, Window w)
{
	if (!ort_da || !p_motion) return 0;
	Window r = p_XDefaultRootWindow(d), oben = oberstes(d, w), c;
	int x, y;
	for (int i = 0; i < 2; i++) {
		if (!p_XTranslateCoordinates(d, w, r, mx, my, &x, &y, &c)) return 0;
		if (c == oben) {
			if (!aktivieren(d, w)) return 0;
		} else {
			XWindowAttributes a;
			if (!c || !p_XGetWindowAttributes(d, c, &a)) return 0;
			if (!a.override_redirect || !gehoert(d, c, w, oben, 1)) {
				if (i) return 0;
				p_XRaiseWindow(d, oben);
				continue;
			}
		}
		if (x < 0 || y < 0 || x >= DisplayWidth(d, DefaultScreen(d)) || y >= DisplayHeight(d, DefaultScreen(d))) return 0;
		return p_motion(d, -1, x, y, 0);
	}
	return 0;
}

/* Wischen wie auf einem Touchscreen: gedrückt ziehen rollt den Inhalt mit, kurz drücken klickt. Wer erst stillhält und dann
 * zieht, zieht wirklich mit der Maus, etwa einen Lautstärkeregler. Nur für die Apps in wischt(). */
enum { WISCH_AUS, WISCH_WARTET, WISCH_ROLLT, WISCH_SCHWUNG };
#define WISCH_AB 12             /* Bildpunkte, ab denen aus dem Drücken ein Wischen wird */
#define WISCH_SCHRITT 53        /* so weit rollt Chrome je Raste des Mausrads */
#define WISCH_HALTEN .4         /* Sekunden Stillhalten bis zum echten Ziehen */
static int wischbar, wisch, wisch_x, wisch_y, wisch_quer;
static double wisch_seit, wisch_tempo, wisch_rest, wisch_uhr;   /* Schwung: Bildpunkte je Sekunde, angefangene Raste, letzter Schritt */
static int wisch_still;                                       /* dieses Drücken hat nur den Schwung angehalten */
static struct { double t; int x, y; } wisch_spur[8];
static int wisch_n;

static int wischt(Display *d, Window w)
{
	static const char *apps[] = {"FrameOffice-netflix", "FrameOffice-twitch", "FrameOffice-spotify", "FrameOffice-ard"};
	XClassHint h = {0};
	int ja = 0;
	if (!p_XGetClassHint(d, w, &h)) return 0;
	for (size_t i = 0; i < sizeof apps / sizeof *apps; i++)
		ja |= h.res_class && !strncasecmp(h.res_class, apps[i], strlen(apps[i]));
	if (h.res_name) p_XFree(h.res_name);
	if (h.res_class) p_XFree(h.res_class);
	return ja;
}

static void hinzeigen(Display *d, Window w, int a, int b)
{
	int x, y;
	Window c;
	if (p_XTranslateCoordinates(d, w, p_XDefaultRootWindow(d), a, b, &x, &y, &c)) p_motion(d, -1, x, y, 0);
}

static void raste(Display *d, int vor)
{
	unsigned k = (wisch_quer ? 6 : 4) + !vor;
	p_button(d, k, True, 0);
	p_button(d, k, False, 0);
}

static void wisch_merken(void)
{
	if (wisch_n == 8) memmove(wisch_spur, wisch_spur + 1, sizeof *wisch_spur * (size_t)--wisch_n);
	wisch_spur[wisch_n].t = jetzt();
	wisch_spur[wisch_n].x = mx;
	wisch_spur[wisch_n++].y = my;
}

/* Nach dem Loslassen rollt es mit dem Schwung der Hand aus. Rückgabe: ob genug Schwung da war. */
static int wisch_werfen(void)
{
	double t = jetzt();
	int i = 0;
	while (i < wisch_n && t - wisch_spur[i].t > .12) i++;
	if (wisch_n - i < 2) return 0;
	double dt = wisch_spur[wisch_n - 1].t - wisch_spur[i].t;
	if (dt < .015 || t - wisch_spur[wisch_n - 1].t > .07) return 0;        /* vor dem Loslassen stillgehalten */
	wisch_tempo = (wisch_quer ? wisch_spur[wisch_n - 1].x - wisch_spur[i].x : wisch_spur[wisch_n - 1].y - wisch_spur[i].y) / dt;
	if (wisch_tempo > 3000) wisch_tempo = 3000;
	if (wisch_tempo < -3000) wisch_tempo = -3000;
	if (wisch_tempo < 350 && wisch_tempo > -350) return 0;
	wisch_rest = wisch_quer ? mx - wisch_x : my - wisch_y;
	wisch_uhr = t;
	wisch = WISCH_SCHWUNG;
	return 1;
}

/* Der Zeiger bleibt dabei am Anfang stehen, damit dieselbe Liste weiterrollt. */
static void wischen(Display *d)
{
	int dx = mx - wisch_x, dy = my - wisch_y;
	if (wisch == WISCH_WARTET) {
		if (dx * dx + dy * dy < WISCH_AB * WISCH_AB) return;
		wisch = WISCH_ROLLT;
		wisch_quer = abs(dx) > abs(dy);
	}
	int *von = wisch_quer ? &wisch_x : &wisch_y, weg = wisch_quer ? dx : dy;
	while (abs(weg) >= WISCH_SCHRITT) {
		int s = weg > 0 ? WISCH_SCHRITT : -WISCH_SCHRITT;
		raste(d, s > 0);
		*von += s;
		weg -= s;
	}
}

static void wisch_halten(Display *d, Window w)
{
	if (wisch == WISCH_SCHWUNG) {
		double t = jetzt(), dt = t - wisch_uhr;
		if (dt < .008) return;
		wisch_uhr = t;
		if (dt > .05) dt = .05;
		wisch_rest += wisch_tempo * dt;
		wisch_tempo *= 1 - 3.2 * dt;
		for (; wisch_rest >= WISCH_SCHRITT; wisch_rest -= WISCH_SCHRITT) raste(d, 1);
		for (; wisch_rest <= -WISCH_SCHRITT; wisch_rest += WISCH_SCHRITT) raste(d, 0);
		if (wisch_tempo < 160 && wisch_tempo > -160) {
			wisch = WISCH_AUS;
			hinzeigen(d, w, mx, my);
		}
		p_XFlush(d);
		return;
	}
	if (wisch != WISCH_WARTET || jetzt() - wisch_seit < WISCH_HALTEN) return;
	wisch = WISCH_AUS;
	tasten[1] = 1;
	p_button(d, 1, True, 0);
	p_XFlush(d);
}

static void loslassen(Display *d)
{
	wisch = WISCH_AUS;
	for (int i = 1; i < 8; i++) if (tasten[i]) p_button(d, (unsigned)i, False, 0);
	for (int i = 1; i < 256; i++) if (codes[i]) p_key(d, (unsigned)i, False, 0);
	while (n_gedrueckt) p_key(d, gedrueckt[--n_gedrueckt].code, False, 0);
	memset(tasten, 0, sizeof tasten);
	memset(codes, 0, sizeof codes);
	bestaetigt = None;
	ort_da = 0;
	p_XFlush(d);
}

static void eingabe(Display *d, Window w, char *z)
{
	int a, b;
	unsigned long k;
	if (sscanf(z, "z %lu", &k) == 1) {
		/* Erst wenn Godot das erste Bild des Dialogs anzeigt, darf er Eingaben bekommen. */
		if (k == w) {
			bestaetigt = w;
			XWindowAttributes attr;
			if (!ort_da && p_XGetWindowAttributes(d, w, &attr)) {
				mx = attr.width / 2;
				my = attr.height / 2;
				ort_da = 1;
			}
		}
	} else if (z[0] == 'l') {
		loslassen(d);
	} else if (bestaetigt != w && z[0] != 'r' && z[0] != 's' && z[0] != 'v') {
		return;
	} else if (sscanf(z, "m %d %d", &a, &b) == 2 && p_motion) {
		mx = a; my = b; ort_da = 1;
		if (wisch == WISCH_SCHWUNG) ;            /* der Zeiger folgt wieder, wenn es ausgerollt ist */
		else if (wisch) { wisch_merken(); wischen(d); }
		else hinzeigen(d, w, a, b);
	} else if (wisch && !strcmp(z, "u 1")) {
		if (wisch == WISCH_ROLLT && wisch_werfen()) { p_XFlush(d); return; }
		if (wisch == WISCH_WARTET && wisch_still) hinzeigen(d, w, mx, my);
		else if (wisch == WISCH_WARTET) {
			p_button(d, 1, True, 0);
			p_button(d, 1, False, 0);
		} else hinzeigen(d, w, mx, my);
		wisch = WISCH_AUS;
	} else if (wischbar && !strcmp(z, "d 1")) {
		wisch_still = wisch == WISCH_SCHWUNG && (wisch_tempo > 600 || wisch_tempo < -600);
		wisch = WISCH_AUS;
		if (klickbar(d, w)) {
			wisch = WISCH_WARTET;
			wisch_n = 0;
			wisch_x = mx; wisch_y = my;
			wisch_seit = jetzt();
		}
	} else if (sscanf(z, "d %d", &a) == 1 && p_button && a > 0 && a < 8 && klickbar(d, w)) {
		tasten[a] = 1;
		p_button(d, (unsigned)a, True, 0);
	} else if (sscanf(z, "u %d", &a) == 1 && p_button && a > 0 && a < 8 && tasten[a]) {
		tasten[a] = 0;
		p_button(d, (unsigned)a, False, 0);
	} else if (sscanf(z, "k %lu %d", &k, &b) == 2 && p_key) {
		if (b ? aktivieren(d, w) : n_gedrueckt > 0) taste(d, k, b != 0);
	} else if (sscanf(z, "c %d %d", &a, &b) == 2 && p_key && a > 7 && a < 256) {
		if (b ? aktivieren(d, w) : codes[a]) {
			codes[a] = b != 0;
			p_key(d, (unsigned)a, b != 0, 0);
		}
	} else if (sscanf(z, "r %d", &a) == 1) {
		if (a >= 1 && a <= 120) takt = 1.0 / a;
	} else if (sscanf(z, "s %d", &a) == 1) {
		feinste = a < 0 ? 0 : a >= STUFEN ? STUFEN - 1 : a;
		if (stufe < feinste) stufe = feinste;
	} else if (z[0] == 'v') {
		p_XRaiseWindow(d, oberstes(d, w));
		aktivieren(d, w);
	}
	p_XFlush(d);
}

/* Bild einer Fläche holen, wenn möglich über gemeinsamen Speicher; der bleibt bis zum nächsten Größenwechsel bestehen */
struct flaeche { XShmSegmentInfo si; XImage *bild; int b, h, shm; };

static void frei_geben(Display *d, struct flaeche *f)
{
	if (f->bild && f->shm) {
		p_XShmDetach(d, &f->si);
		shmdt(f->si.shmaddr);
		f->bild->data = NULL;
		XDestroyImage(f->bild);
	}
	f->bild = NULL;
	f->shm = 0;
}

static XImage *holen(Display *d, struct flaeche *f, Drawable q, Visual *v, int tiefe, int b, int h, int *shm)
{
	if (*shm && (f->b != b || f->h != h || !f->bild)) {
		frei_geben(d, f);
		f->b = b;
		f->h = h;
		f->bild = p_XShmCreateImage(d, v, (unsigned)tiefe, ZPixmap, NULL, &f->si, (unsigned)b, (unsigned)h);
		f->si.shmid = f->bild ? shmget(IPC_PRIVATE, (size_t)f->bild->bytes_per_line * (size_t)h, IPC_CREAT | 0600) : -1;
		if (f->si.shmid >= 0) {
			f->si.shmaddr = f->bild->data = shmat(f->si.shmid, 0, 0);
			f->si.readOnly = False;
			f->shm = 1;
			fehler = 0;
			p_XShmAttach(d, &f->si);
			p_XSync(d, False);
			shmctl(f->si.shmid, IPC_RMID, 0);
			if (fehler) {
				shmdt(f->si.shmaddr);
				f->bild->data = NULL;
				XDestroyImage(f->bild);
				f->bild = NULL;
				f->shm = *shm = 0;
				fehler = 0;
			}
		} else {
			*shm = 0;
		}
	}
	XImage *e = f->bild;
	if (f->shm) p_XShmGetImage(d, q, e, 0, 0, AllPlanes);
	else e = p_XGetImage(d, q, 0, 0, (unsigned)b, (unsigned)h, AllPlanes, ZPixmap);
	p_XSync(d, False);
	return e;
}

/* ---- Menüs, Auswahllisten und Dialoge sind für X11 eigene Fenster über dem Hauptfenster. Ohne sie bliebe ein Rechtsklick
 * im gespiegelten Bild unsichtbar. Sie werden vor dem Abholen an ihrer Stelle daraufgelegt. */
#define MEHR 12
struct beifenster { Window w; int x, y, b, h, da; Pixmap pix; Picture bild; Damage dmg; };
static struct beifenster bei[MEHR];
static int n_bei;

/* Das Fenster direkt unter der Wurzel, in dem w steckt */
static Window oberstes(Display *d, Window w)
{
	for (;;) {
		Window r, e, *k = NULL;
		unsigned n = 0;
		if (!p_XQueryTree(d, w, &r, &e, &k, &n)) return w;
		if (k) p_XFree(k);
		if (e == r || !e) return w;
		w = e;
	}
}

static unsigned long prozess(Display *d, Window w)
{
	Atom typ;
	int form;
	unsigned long anz, rest, e = 0;
	unsigned char *p = NULL;
	if (p_XGetWindowProperty(d, w, p_XInternAtom(d, "_NET_WM_PID", False), 0, 1, False, 6 /* CARDINAL */, &typ, &form, &anz, &rest, &p) == Success && p) {
		if (anz && form == 32) e = *(unsigned long *)p;
		p_XFree(p);
	}
	return e;
}

/* Modale Fenster werden selbst gespiegelt, auch wenn sie seitlich neben dem
 * Hauptfenster stehen. Bei fehlendem WM_TRANSIENT_FOR nur derselbe Prozess
 * und ein ausdrückliches Dialogmerkmal. Ein anderer Browser-Tab reicht nie. */
static Window dialogziel(Display *d, Window haupt)
{
	Window root = p_XDefaultRootWindow(d), r, e, *k = NULL, ziel = haupt;
	unsigned n = 0;
	if (!p_XQueryTree(d, root, &r, &e, &k, &n)) return haupt;
	unsigned long pid = prozess(d, haupt);
	Window rahmen = oberstes(d, haupt);
	for (unsigned i = 0; i < n; i++) {
		XWindowAttributes a;
		if (k[i] == rahmen || !p_XGetWindowAttributes(d, k[i], &a) || a.map_state != IsViewable ||
			a.class != InputOutput || a.override_redirect || a.width < 80 || a.height < 44) continue;
		Window f = client(d, k[i]), von;
		if (!dialog(d, f, &von)) continue;
		if (von && von != root) {
			if (von != haupt && von != rahmen && von != ziel) continue;
		} else if (!pid || prozess(d, f) != pid) continue;
		ziel = f;
	}
	if (k) p_XFree(k);
	fehler = 0;
	return ziel;
}

static void bei_weg(Display *d, struct beifenster *f)
{
	if (f->bild) p_XRenderFreePicture(d, f->bild);
	if (f->pix) p_XFreePixmap(d, f->pix);
	if (f->dmg && p_XDamageDestroy) p_XDamageDestroy(d, f->dmg);
	memset(f, 0, sizeof *f);
}

/* Gehört ein Fenster zu w? Menüs: gleiche Verbindung oder gleicher Prozess. Dialoge nur, wenn sie sich zu w bekennen. */
static int gehoert(Display *d, Window k, Window w, Window oben, int menue)
{
	Window von = 0;
	if (p_XGetTransientForHint(d, k, &von) && (von == w || von == oben)) return 1;
	if (!menue) return 0;
	if (k >> 21 == w >> 21) return 1;
	unsigned long a = prozess(d, k);
	return a && a == prozess(d, w);
}

static void bei_suchen(Display *d, Window w, int comp, int dmg)
{
	Window wurzel = p_XDefaultRootWindow(d), oben = oberstes(d, w), r, e, *k = NULL;
	unsigned n = 0;
	struct beifenster neu[MEHR];
	int nn = 0, ueber = 0, wx, wy;
	Window c;
	memset(neu, 0, sizeof neu);
	if (!p_XQueryTree(d, wurzel, &r, &e, &k, &n)) return;
	p_XTranslateCoordinates(d, w, wurzel, 0, 0, &wx, &wy, &c);
	for (unsigned i = 0; i < n && nn < MEHR; i++) {
		XWindowAttributes a;
		if (k[i] == oben) { ueber = 1; continue; }
		if (!ueber) continue;
		fehler = 0;
		if (!p_XGetWindowAttributes(d, k[i], &a) || fehler || a.map_state != IsViewable || a.class != InputOutput || a.width < 3 || a.height < 3) continue;
		if (!gehoert(d, k[i], w, oben, a.override_redirect)) continue;
		struct beifenster *f = &neu[nn];
		for (int j = 0; j < n_bei; j++)
			if (bei[j].w == k[i]) {
				if (bei[j].b == a.width && bei[j].h == a.height) { *f = bei[j]; memset(&bei[j], 0, sizeof bei[j]); }
				break;
			}
		f->w = k[i];
		f->x = a.x + a.border_width - wx;
		f->y = a.y + a.border_width - wy;
		if (!f->bild) {
			f->b = a.width;
			f->h = a.height;
			fehler = 0;
			if (comp) {
				p_XCompositeRedirectWindow(d, k[i], CompositeRedirectAutomatic);
				f->pix = p_XCompositeNameWindowPixmap(d, k[i]);
				p_XSync(d, False);
				if (fehler) { f->pix = 0; fehler = 0; }
			}
			XRenderPictFormat *pf = p_XRenderFindVisualFormat(d, a.visual);
			XRenderPictureAttributes pa = { .subwindow_mode = IncludeInferiors };
			if (pf) f->bild = p_XRenderCreatePicture(d, f->pix ? f->pix : k[i], pf, CPSubwindowMode, &pa);
			if (f->bild) p_XRenderSetPictureFilter(d, f->bild, FilterBilinear, NULL, 0);
			if (dmg) f->dmg = p_XDamageCreate(d, k[i], XDamageReportNonEmpty);
			p_XSync(d, False);
			if (fehler || !f->bild) { fehler = 0; bei_weg(d, f); continue; }
		}
		nn++;
	}
	if (k) p_XFree(k);
	for (int j = 0; j < n_bei; j++) bei_weg(d, &bei[j]);
	memcpy(bei, neu, sizeof bei);
	n_bei = nn;
	p_XSync(d, False);
	fehler = 0;
}

static XTransform stauchen(double x, double y)
{
	XTransform m = {{{XDoubleToFixed(x), 0, 0}, {0, XDoubleToFixed(y), 0}, {0, 0, XDoubleToFixed(1)}}};
	return m;
}

/* Vollbild: Programme bitten den Fensterverwalter darum und merken sich seine Antwort. In der unsichtbaren Umgebung antwortet niemand;
 * Chrome verlässt das Vollbild dann mit Escape nur halb: Die Seite erfährt es erst, wenn sich auch die Fenstergröße ändert.
 * Antwortet keiner, übernehmen wir das: Außerhalb des Vollbilds ist das Fenster zwei Zeilen niedriger. */
static Atom a_stand, a_voll;

static int ist_voll(Display *d, Window w)
{
	Atom typ;
	int form, r = 0;
	unsigned long n, rest;
	unsigned char *p = NULL;
	if (p_XGetWindowProperty(d, w, a_stand, 0, 32, False, XA_ATOM, &typ, &form, &n, &rest, &p) == Success && p) {
		for (unsigned long i = 0; form == 32 && i < n; i++)
			if (((Atom *)p)[i] == a_voll) r = 1;
		p_XFree(p);
	}
	return r;
}

static int spiegeln(const char *dn, Window w, double fps)
{
	Display *d = p_XOpenDisplay(dn);
	if (!d) { puts("fehler Display nicht erreichbar"); return 1; }
	Window haupt = w;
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
	if (kfd < 0) { puts("fehler Bildspeicher nicht verfügbar"); return 1; }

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

	struct flaeche voll = {0}, klein = {0};
	int xr0, xr1, render = p_XRenderComposite && p_XRenderQueryExtension && p_XRenderQueryExtension(d, &xr0, &xr1);
	Pixmap pix = 0, kpix = 0;
	Picture von = 0, nach = 0;
	int bb = 0, hh = 0, neu = 1, schmutz = 1, bilder = 0, ruhig = 0, gezeigt = 0, kstufe = 0;
	uint32_t nummer = 0;
	takt = 1.0 / fps;
	double naechst = jetzt(), stat = jetzt(), zwang = 0, dauer = 0, zuletzt = 0;
	int bewegt = 0, lauf = 0, umschau = 1, kb = 0, kh = 0;
	p_XSelectInput(d, p_XDefaultRootWindow(d), SubstructureNotifyMask);
	a_stand = p_XInternAtom(d, "_NET_WM_STATE", False);
	a_voll = p_XInternAtom(d, "_NET_WM_STATE_FULLSCREEN", False);
	int voll_ist = ist_voll(d, w), voll_soll = -1;
	int voll_h = 0;
	double voll_seit = 0, dialog_pruefen = 0;
	char zeile[256];
	size_t zl = 0;
	fcntl(0, F_SETFL, fcntl(0, F_GETFL) | O_NONBLOCK);
	wischbar = wischt(d, haupt);
	printf("bereit\nvoll %d\n", voll_ist);
	fflush(stdout);

	for (;;) {
		if (voll_soll >= 0 && jetzt() - voll_seit > .1) {
			if (ist_voll(d, w) != voll_soll) {
				p_XChangeProperty(d, w, a_stand, XA_ATOM, 32, PropModeReplace, (unsigned char *)&a_voll, voll_soll);
				if (p_XGetWindowAttributes(d, w, &a) && !fehler) {
					if (a.height > voll_h) voll_h = a.height;
					p_XResizeWindow(d, w, (unsigned)a.width, (unsigned)(voll_soll ? voll_h : voll_h - 2));
				}
				fehler = 0;
				p_XFlush(d);
			}
			if (voll_soll != voll_ist) {
				voll_ist = voll_soll;
				printf("voll %d\n", voll_ist);
				fflush(stdout);
			}
			voll_soll = -1;
		}
		while (p_XPending(d)) {
			XEvent ev;
			p_XNextEvent(d, &ev);
			if (ev.type == DestroyNotify || ev.type == UnmapNotify) {
				if (ev.type == DestroyNotify && ev.xdestroywindow.window == haupt) {
					loslassen(d); puts("ende Fenster geschlossen"); return 0;
				}
				if (ev.type == UnmapNotify && ev.xunmap.window == w) {
					Window alt = bestaetigt;
					loslassen(d);
					bestaetigt = alt;
					neu = 1;
				}
				dialog_pruefen = 0;
				umschau = schmutz = 1;
			} else if (ev.type == ConfigureNotify) {
				if (ev.xconfigure.window == w && (ev.xconfigure.width != bb || ev.xconfigure.height != hh)) neu = 1;
				umschau = schmutz = 1;
			} else if (ev.type == ClientMessage && ev.xclient.window == w && ev.xclient.message_type == a_stand && ev.xclient.format == 32 &&
				   ((Atom)ev.xclient.data.l[1] == a_voll || (Atom)ev.xclient.data.l[2] == a_voll)) {
				voll_soll = ev.xclient.data.l[0] == 2 ? !voll_ist : ev.xclient.data.l[0] == 1;
				voll_seit = jetzt();
			} else if (ev.type == MapNotify || ev.type == CirculateNotify || ev.type == ReparentNotify) {
				if (ev.type == MapNotify && ev.xmap.window == w) neu = 1;
				dialog_pruefen = 0;
				umschau = schmutz = 1;
			} else if (dmg_ev >= 0 && ev.type == dmg_ev + XDamageNotify) {
				schmutz = 1;
			}
		}
		/* Bei Map sofort nachsehen. Manche Programme setzen die Eigenschaften
		 * erst danach. Im Hintergrund sehr selten nachsehen, nie Fokus stehlen. */
		if (jetzt() >= dialog_pruefen) {
			Window ziel = dialogziel(d, haupt);
			dialog_pruefen = jetzt() + (takt > .1 ? 2.0 : .5);
			if (ziel != w) {
				loslassen(d);
				if (dmg && p_XDamageDestroy) p_XDamageDestroy(d, dmg);
				for (int i = 0; i < n_bei; i++) bei_weg(d, &bei[i]);
				n_bei = 0;
				w = ziel;
				p_XSelectInput(d, w, StructureNotifyMask);
				if (comp && w != haupt) p_XCompositeRedirectWindow(d, w, CompositeRedirectAutomatic);
				dmg = dmg_ev >= 0 ? p_XDamageCreate(d, w, XDamageReportNonEmpty) : 0;
				p_XSync(d, False);
				fehler = 0;
				voll_soll = -1;
				voll_ist = ist_voll(d, w);
				voll_h = 0;
				printf("voll %d\n", voll_ist);
				fflush(stdout);
				neu = schmutz = umschau = 1;
				naechst = 0;
			}
		}
		char c[256];
		ssize_t n;
		while ((n = read(0, c, sizeof c)) > 0)
			for (ssize_t i = 0; i < n; i++) {
				if (c[i] == '\n') { zeile[zl] = 0; eingabe(d, w, zeile); zl = 0; }
				else if (zl < sizeof zeile - 1) zeile[zl++] = c[i];
			}
		if (n == 0) { loslassen(d); return 0; }
		wisch_halten(d, w);

		double t = jetzt();
		if (naechst > t + takt) naechst = t + takt;      /* die Bildrate wurde gerade erhöht */
		/* Ruhe nach Bewegung: das letzte Bild noch einmal in voller Größe */
		int nachreichen = !schmutz && gezeigt > 0 && t - zuletzt > .3;
		if (t >= naechst && (schmutz || dmg_ev < 0 || t > zwang || nachreichen)) {
			if (neu) {
				fehler = 0;
				if (!p_XGetWindowAttributes(d, w, &a) || fehler) {
					if (w != haupt) { dialog_pruefen = 0; continue; }
					loslassen(d); puts("ende Fenster geschlossen"); return 0;
				}
				bb = a.width; hh = a.height;
				if (von) { p_XRenderFreePicture(d, von); von = 0; }
				if (pix) { p_XFreePixmap(d, pix); pix = 0; }
				if (comp) { pix = p_XCompositeNameWindowPixmap(d, w); p_XSync(d, False); if (fehler) { pix = 0; fehler = 0; } }
				if (render) {
					XRenderPictFormat *f = p_XRenderFindVisualFormat(d, a.visual);
					XRenderPictureAttributes pa = { .subwindow_mode = IncludeInferiors };
					von = f ? p_XRenderCreatePicture(d, pix ? pix : w, f, CPSubwindowMode, &pa) : 0;
					if (von) p_XRenderSetPictureFilter(d, von, FilterBilinear, NULL, 0);
					p_XSync(d, False);
					if (fehler) { von = 0; fehler = 0; }
				}
				kstufe = -1;
				neu = 0;
				umschau = 1;
			}
			else if (comp && pix) {
				/* Programme mit Grafikchip tauschen ihren Bildspeicher aus. Der gemerkte zeigt dann ein altes Bild: jedes Mal frisch holen. */
				Pixmap frisch = p_XCompositeNameWindowPixmap(d, w);
				Picture fbild = 0;
				fehler = 0;
				if (von) {
					XRenderPictFormat *f = p_XRenderFindVisualFormat(d, a.visual);
					XRenderPictureAttributes pa = { .subwindow_mode = IncludeInferiors };
					fbild = f ? p_XRenderCreatePicture(d, frisch, f, CPSubwindowMode, &pa) : 0;
					if (fbild) p_XRenderSetPictureFilter(d, fbild, FilterBilinear, NULL, 0);
				}
				p_XSync(d, False);
				if (fehler) { fehler = 0; neu = 1; naechst = t + takt; continue; }
				if (von) p_XRenderFreePicture(d, von);
				p_XFreePixmap(d, pix);
				pix = frisch;
				von = fbild;
				kstufe = -1;
			}
			if (umschau && render && von) bei_suchen(d, w, comp, dmg_ev >= 0);
			umschau = 0;
			if (schmutz) lauf = t - zuletzt < .15 ? lauf + 1 : 0;
			int st = nachreichen || (!schmutz && dmg_ev >= 0) || !von || lauf < 5 || bb * hh < 640 * 360 ? 0 : stufe;   /* ein blinkender Schreibzeiger ist noch keine Bewegung */
			int zb_ = bb, zh_ = hh, legen = st || (n_bei && von);
			if (st) {
				zb_ = (bb * STUFE[st] / 1000 + 1) & ~1;
				zh_ = (hh * STUFE[st] / 1000 + 1) & ~1;
			}
			if (legen && kstufe != st) {
				XTransform m = stauchen((double)bb / zb_, (double)hh / zh_);
				p_XRenderSetPictureTransform(d, von, &m);
				if (kb != zb_ || kh != zh_) {
					if (nach) p_XRenderFreePicture(d, nach);
					if (kpix) p_XFreePixmap(d, kpix);
					kpix = p_XCreatePixmap(d, p_XDefaultRootWindow(d), (unsigned)zb_, (unsigned)zh_, 24);
					nach = p_XRenderCreatePicture(d, kpix, p_XRenderFindStandardFormat(d, PictStandardRGB24), 0, NULL);
					kb = zb_;
					kh = zh_;
				}
				p_XSync(d, False);
				kstufe = st;
			}
			if (dmg) p_XDamageSubtract(d, dmg, None, None);
			for (int i = 0; i < n_bei; i++) if (bei[i].dmg) p_XDamageSubtract(d, bei[i].dmg, None, None);
			fehler = 0;
			double g0 = jetzt();
			XImage *q;
			struct flaeche *fl = legen ? &klein : &voll;
			if (legen) {
				double fx = (double)zb_ / bb, fy = (double)zh_ / hh;
				p_XRenderComposite(d, PictOpSrc, von, None, nach, 0, 0, 0, 0, 0, 0, (unsigned)zb_, (unsigned)zh_);
				for (int i = 0; i < n_bei; i++) {
					struct beifenster *f = &bei[i];
					XTransform m = stauchen(1 / fx, 1 / fy);
					p_XRenderSetPictureTransform(d, f->bild, &m);
					p_XRenderComposite(d, PictOpOver, f->bild, None, nach, 0, 0, 0, 0, (int)(f->x * fx), (int)(f->y * fy), (unsigned)(f->b * fx), (unsigned)(f->h * fy));
				}
				p_XSync(d, False);
				if (fehler) { fehler = 0; umschau = schmutz = 1; }        /* ein Menü ist gerade zugegangen */
			}
			q = holen(d, fl, legen ? kpix : pix ? pix : w, a.visual, legen ? 24 : a.depth, zb_, zh_, &shm);
			if (!fehler && q && q->bits_per_pixel == 32) {
				uint32_t pl = (nummer + 1) % 3;
				size_t zb = (size_t)zb_ * 4;
				uint8_t *z = platz((int)pl, zb * (size_t)zh_);
				if (z) {
					if ((size_t)q->bytes_per_line == zb) memcpy(z, q->data, zb * (size_t)zh_);
					else for (int y = 0; y < zh_; y++) memcpy(z + zb * (size_t)y, q->data + q->bytes_per_line * y, zb);
					struct kopf k = {0x46454E54, ++nummer, pl, (uint32_t)zb_, (uint32_t)zh_, (uint32_t)bb, (uint32_t)hh, 0, (uint32_t)w};
					k.summe = k.nummer ^ k.platz ^ k.breite ^ k.hoehe ^ k.voll_b ^ k.voll_h ^ k.ziel;
					if (pwrite(kfd, &k, sizeof k, 0) != sizeof k) return 1;
					bilder++;
				}
				if (schmutz) { bewegt++; dauer += jetzt() - g0; }
			} else if (fehler) {
				neu = 1;
			}
			if (q && !fl->shm) XDestroyImage(q);
			if (schmutz) zuletzt = t;
			gezeigt = st;
			schmutz = umschau;
			zwang = t + 1.0;
			naechst = t - naechst > takt * 2 ? t + takt : naechst + takt;
		}
		if (t - stat >= 1.0) {
			double ms = bewegt ? dauer * 1000 / bewegt : 0;
			printf("fps %.1f %.1f %d\n", bilder / (t - stat), ms, STUFE[gezeigt] / 10);
			fflush(stdout);
			if (bewegt >= 8) stufe = naechste_stufe(stufe, ms, takt * 1000, &ruhig);
			if (stufe < feinste) stufe = feinste;
			bilder = bewegt = 0;
			dauer = 0;
			stat = t;
		}
		struct pollfd pf[2] = {{0, POLLIN, 0}, {ConnectionNumber(d), POLLIN, 0}};
		double w8 = schmutz || dmg_ev < 0 ? naechst - jetzt() : .02;
		poll(pf, 2, w8 > 0 ? (int)(w8 * 1000) + 1 : 0);
		if ((pf[0].revents & (POLLHUP | POLLERR)) && !(pf[0].revents & POLLIN)) { loslassen(d); return 0; }
	}
}

/* ---- Zwischenablage: Jede Umgebung hat ihre eigene. "ablage" fragt alle und liefert den Text, der zuletzt kopiert wurde.
 * Läuft nur, wenn der Nutzer auf Einfügen tippt. */
static unsigned char *auswahl(Display *d, Window f, Atom was, unsigned long *anz, int *form)
{
	Atom ablage = p_XInternAtom(d, "CLIPBOARD", False), ziel = p_XInternAtom(d, "FRAME_OFFICE", False), typ;
	double bis = jetzt() + .8;
	p_XConvertSelection(d, ablage, was, ziel, f, CurrentTime);
	p_XFlush(d);
	while (jetzt() < bis) {
		while (p_XPending(d)) {
			XEvent ev;
			p_XNextEvent(d, &ev);
			if (ev.type != SelectionNotify) continue;
			if (ev.xselection.property == None) return NULL;
			unsigned long rest;
			unsigned char *p = NULL;
			if (p_XGetWindowProperty(d, f, ziel, 0, 65536, True, AnyPropertyType, &typ, form, anz, &rest, &p) != Success) return NULL;
			if (typ == p_XInternAtom(d, "INCR", False)) { p_XFree(p); return NULL; }      /* mehr als ein paar hundert Kilobyte: kein Text zum Tippen */
			return p;
		}
		struct pollfd pf = {ConnectionNumber(d), POLLIN, 0};
		poll(&pf, 1, 20);
	}
	return NULL;
}

/* Bildschirme, auf denen gerade ein Spiel im Container läuft, bekommen nichts aus der Zwischenablage zu sehen. Der Starter legt dafür
 * eine Datei mit seiner Prozessnummer an; ist er weg, gilt sie nicht mehr. */
static int gesperrt(int nr)
{
	const char *o = getenv("XDG_RUNTIME_DIR");
	char pfad[256];
	int pid = 0;
	snprintf(pfad, sizeof pfad, "%s/frame-office-zu/%d", o && *o ? o : "/tmp", nr);
	FILE *f = fopen(pfad, "r");
	if (!f) return 0;
	if (fscanf(f, "%d", &pid) != 1) pid = 0;
	fclose(f);
	return pid > 1 && (!kill(pid, 0) || errno == EPERM);
}

static int ablage(const char *nur)
{
	DIR *o = opendir("/tmp/.X11-unix");
	struct dirent *e;
	char *bester = NULL;
	unsigned long beste_zeit = 0;
	if (!o) return 1;
	while ((e = readdir(o))) {
		int nr, rohr[2];
		char rest, dn[24];
		if (sscanf(e->d_name, "X%d%c", &nr, &rest) != 1) continue;
		snprintf(dn, sizeof dn, ":%d", nr);
		if ((nur && strcmp(nur, dn)) || gesperrt(nr) || pipe(rohr)) continue;
		pid_t k = fork();
		if (k == 0) {
			alarm(3);
			Display *d = p_XOpenDisplay(dn);
			unsigned long n = 0, zeit = 1;
			int form = 0;
			if (!d || !p_XGetSelectionOwner(d, p_XInternAtom(d, "CLIPBOARD", False))) _exit(0);
			Window f = p_XCreateSimpleWindow(d, p_XDefaultRootWindow(d), 0, 0, 1, 1, 0, 0, 0);
			unsigned char *p = auswahl(d, f, p_XInternAtom(d, "TIMESTAMP", False), &n, &form);
			if (p && n && form == 32) zeit = *(unsigned long *)p & 0xffffffffUL;
			p = auswahl(d, f, p_XInternAtom(d, "UTF8_STRING", False), &n, &form);
			if (!p || form != 8 || !n) p = auswahl(d, f, 31 /* STRING */, &n, &form);
			if (p && form == 8 && n) {
				uint64_t kopf[2] = { zeit, n };
				if (write(rohr[1], kopf, sizeof kopf) == sizeof kopf)
					for (unsigned long i = 0; i < n;) {
						ssize_t g = write(rohr[1], p + i, n - i);
						if (g <= 0) break;
						i += (unsigned long)g;
					}
			}
			_exit(0);
		}
		close(rohr[1]);
		uint64_t kopf[2];
		if (k > 0 && read(rohr[0], kopf, sizeof kopf) == sizeof kopf && kopf[1] < 1 << 20) {
			char *t = calloc(1, kopf[1] + 1);
			size_t i = 0;
			ssize_t g;
			while (t && i < kopf[1] && (g = read(rohr[0], t + i, kopf[1] - i)) > 0) i += (size_t)g;
			if (t && (!bester || kopf[0] >= beste_zeit)) { free(bester); bester = t; beste_zeit = kopf[0]; }
			else free(t);
		}
		close(rohr[0]);
		if (k > 0) waitpid(k, NULL, 0);
	}
	closedir(o);
	if (!bester) return 3;
	/* erste Zeile: vor wie vielen Millisekunden kopiert wurde. Alle X-Server zählen dieselbe Uhr; ohne Angabe gilt es als uralt. */
	uint32_t alter = beste_zeit > 1 ? (uint32_t)(jetzt() * 1000) - (uint32_t)beste_zeit : 0x7fffffff;
	printf("%u\n", alter > 0x7fffffff ? 0 : alter);
	fputs(bester, stdout);
	return 0;
}

/* Gemeinsame Zwischenablage: fenster ablage-dienst [teilen]
 * Jedes Programm läuft in einem eigenen X-Server mit eigener Zwischenablage. Dieser Dienst legt, was auf der Standardeingabe ankommt
 * ("LÄNGE\n" und der Text), in allen ab, auch in denen, die später dazukommen. Mit "teilen" wandert auch das weiter, was in einem
 * Programm kopiert wird; was ein Passwortmanager als geheim kennzeichnet, nicht. Je X-Server ein Kind: Stirbt einer, stört das die anderen nicht. */
#define ABLAGE_MAX 200000

static int ganz(int fd, void *p, size_t n, int schreiben)
{
	for (char *c = p; n;) {
		ssize_t g = schreiben ? write(fd, c, n) : read(fd, c, n);
		if (g < 0 && errno == EINTR) continue;
		if (g <= 0) return 0;
		c += g;
		n -= (size_t)g;
	}
	return 1;
}

static void ablage_kind(const char *dn, int rein, int raus, int teilen)
{
	Display *d = p_XOpenDisplay(dn);
	if (!d) _exit(0);
	Atom abl = p_XInternAtom(d, "CLIPBOARD", False), ziele = p_XInternAtom(d, "TARGETS", False), utf8 = p_XInternAtom(d, "UTF8_STRING", False);
	Atom text = p_XInternAtom(d, "TEXT", False), mime = p_XInternAtom(d, "text/plain;charset=utf-8", False), mime2 = p_XInternAtom(d, "text/plain", False);
	Atom geheim = p_XInternAtom(d, "x-kde-passwordManagerHint", False), stempel = p_XInternAtom(d, "TIMESTAMP", False);
	Window f = p_XCreateSimpleWindow(d, p_XDefaultRootWindow(d), 0, 0, 1, 1, 0, 0, 0);
	char *t = NULL;
	uint32_t n = 0;
	unsigned long zeit = 1;
	Window besitzer = p_XGetSelectionOwner(d, abl);
	p_XSync(d, False);
	for (;;) {
		while (p_XPending(d)) {
			XEvent ev;
			p_XNextEvent(d, &ev);
			if (ev.type != SelectionRequest) continue;
			XSelectionRequestEvent *q = &ev.xselectionrequest;
			XEvent a = {0};
			a.xselection = (XSelectionEvent){ .type = SelectionNotify, .display = d, .requestor = q->requestor, .selection = q->selection, .target = q->target, .property = q->property ? q->property : q->target, .time = q->time };
			Atom p = a.xselection.property;
			if (q->selection != abl || !t) a.xselection.property = None;
			else if (q->target == ziele) {
				Atom z[] = { ziele, stempel, utf8, mime, mime2, text, XA_STRING };
				p_XChangeProperty(d, q->requestor, p, XA_ATOM, 32, PropModeReplace, (unsigned char *)z, 7);
			} else if (q->target == stempel) p_XChangeProperty(d, q->requestor, p, XA_INTEGER, 32, PropModeReplace, (unsigned char *)&zeit, 1);
			else if (q->target == utf8 || q->target == mime || q->target == mime2 || q->target == text || q->target == XA_STRING)
				p_XChangeProperty(d, q->requestor, p, q->target == text ? utf8 : q->target, 8, PropModeReplace, (unsigned char *)t, (int)n);
			else a.xselection.property = None;
			p_XSendEvent(d, q->requestor, False, 0, &a);
			p_XFlush(d);
		}
		/* hat hier jemand etwas Neues kopiert? */
		Window jetzt_ = p_XGetSelectionOwner(d, abl);
		if (jetzt_ != besitzer) {
			besitzer = jetzt_;
			if (teilen && jetzt_ != None && jetzt_ != f) {
				unsigned long k = 0;
				int form = 0, heikel = 0;
				unsigned char *p = auswahl(d, f, ziele, &k, &form);
				for (unsigned long i = 0; p && form == 32 && i < k; i++) heikel |= ((Atom *)p)[i] == geheim;
				p = heikel ? NULL : auswahl(d, f, utf8, &k, &form);
				if (p && form == 8 && k && k <= ABLAGE_MAX) {
					uint32_t l = (uint32_t)k;
					if (!ganz(raus, &l, sizeof l, 1) || !ganz(raus, p, l, 1)) _exit(0);
				}
			}
		}
		struct pollfd pf[2] = {{rein, POLLIN, 0}, {ConnectionNumber(d), POLLIN, 0}};
		poll(pf, 2, 400);
		if (pf[0].revents & POLLIN) {
			uint32_t l;
			if (!ganz(rein, &l, sizeof l, 0) || l > ABLAGE_MAX) _exit(0);
			char *neu = malloc(l + 1);
			if (!neu || !ganz(rein, neu, l, 0)) _exit(0);
			free(t);
			t = neu;
			n = l;
			zeit = (unsigned long)(uint32_t)(jetzt() * 1000);
			p_XSetSelectionOwner(d, abl, f, CurrentTime);
			besitzer = f;
			p_XSync(d, False);
		} else if (pf[0].revents & (POLLHUP | POLLERR)) _exit(0);
	}
}

static int ablage_dienst(int teilen)
{
	struct { int nr, rein, raus; pid_t pid; } k[48];
	int anz = 0;
	char *t = NULL;
	uint32_t n = 0;
	double naechst = 0;
	signal(SIGPIPE, SIG_IGN);
	signal(SIGCHLD, SIG_DFL);
	for (;;) {
		for (int i = 0; i < anz; i++)
			if (gesperrt(k[i].nr)) kill(k[i].pid, SIGKILL);
		if (jetzt() >= naechst) {                      /* neue X-Server suchen, tote vergessen */
			naechst = jetzt() + 1.5;
			for (int i = 0; i < anz; i++)
				if (waitpid(k[i].pid, NULL, WNOHANG)) {
					close(k[i].rein);
					close(k[i].raus);
					k[i--] = k[--anz];
				}
			DIR *o = opendir("/tmp/.X11-unix");
			struct dirent *e;
			while (o && (e = readdir(o)) && anz < 48) {
				int nr, a[2], b[2], schon = 0;
				char rest;
				if (sscanf(e->d_name, "X%d%c", &nr, &rest) != 1) continue;
				for (int i = 0; i < anz; i++) schon |= k[i].nr == nr;
				if (schon || gesperrt(nr) || pipe(a) || pipe(b)) continue;
				pid_t p = fork();
				if (p == 0) {
					char dn[24];
					close(a[1]);
					close(b[0]);
					for (int i = 0; i < anz; i++) { close(k[i].rein); close(k[i].raus); }
					close(0);
					snprintf(dn, sizeof dn, ":%d", nr);
					ablage_kind(dn, a[0], b[1], teilen);
				}
				close(a[0]);
				close(b[1]);
				k[anz].nr = nr; k[anz].rein = a[1]; k[anz].raus = b[0]; k[anz].pid = p;
				anz++;
				if (t && ganz(a[1], &n, sizeof n, 1)) ganz(a[1], t, n, 1);
			}
			if (o) closedir(o);
		}
		struct pollfd pf[49] = {{0, POLLIN, 0}};
		for (int i = 0; i < anz; i++) pf[i + 1] = (struct pollfd){k[i].raus, POLLIN, 0};
		poll(pf, (nfds_t)anz + 1, 250);
		/* Ein beendetes Kind meldet sonst ununterbrochen POLLHUP und die Schleife läuft leer. poll übergeht -1. */
		for (int i = 0; i < anz; i++)
			if (k[i].raus >= 0 && (pf[i + 1].revents & (POLLHUP | POLLERR | POLLNVAL)) && !(pf[i + 1].revents & POLLIN)) {
				close(k[i].raus);
				k[i].raus = -1;
			}
		char *neu = NULL;
		uint32_t l = 0;
		int von = -1;
		if (pf[0].revents) {
			char z[16];
			size_t i = 0;
			while (i < sizeof z - 1) {
				if (!ganz(0, z + i, 1, 0)) goto ende;
				if (z[i] == '\n') break;
				i++;
			}
			z[i] = 0;
			l = (uint32_t)strtoul(z, NULL, 10);
			if (l > ABLAGE_MAX || !(neu = malloc(l + 1)) || !ganz(0, neu, l, 0)) goto ende;
		} else
			for (int i = 0; i < anz && !neu; i++)
				if (pf[i + 1].revents & POLLIN) {
					if (!ganz(k[i].raus, &l, sizeof l, 0) || l > ABLAGE_MAX || !(neu = malloc(l + 1)) || !ganz(k[i].raus, neu, l, 0)) { free(neu); neu = NULL; continue; }
					von = i;
				}
		if (!neu) continue;
		free(t);
		t = neu;
		n = l;
		for (int i = 0; i < anz; i++)
			if (i != von && ganz(k[i].rein, &n, sizeof n, 1)) ganz(k[i].rein, t, n, 1);
		if (von >= 0) { puts("neu"); fflush(stdout); }     /* nur, dass etwas kopiert wurde, nicht was */
	}
ende:
	for (int i = 0; i < anz; i++) kill(k[i].pid, SIGTERM);
	return 0;
}

int gamepad(void);
int mikro(const char *von);
int mikros(void);

int main(int n, char **a)
{
	if (n == 2 && !strcmp(a[1], "gamepad")) return gamepad();
	if (n >= 2 && !strcmp(a[1], "mikro")) return mikro(n > 2 ? a[2] : NULL);
	if (n == 2 && !strcmp(a[1], "mikros")) return mikros();
	if (!laden()) { puts("fehler X11 fehlt"); return 2; }
	if ((n == 2 || n == 3) && !strcmp(a[1], "liste")) return liste(0, n == 3 ? a[2] : NULL);
	if (n >= 2 && !strcmp(a[1], "ablage-dienst")) return ablage_dienst(n > 2 && !strcmp(a[2], "teilen"));
	if (n >= 2 && !strcmp(a[1], "ablage")) return ablage(n > 2 ? a[2] : NULL);
	if ((n == 2 || n == 3) && !strcmp(a[1], "alles")) {
		kleinste_b = kleinste_h = 48;
		return liste(0, n == 3 ? a[2] : NULL);
	}
	if (n == 2 && !strcmp(a[1], "uebersicht")) return liste(1, NULL);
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
