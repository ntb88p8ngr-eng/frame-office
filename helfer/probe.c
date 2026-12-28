/* Testprogramm für den Selbsttest, kommt nicht auf die Brille.
 *   probe TITEL [TEXT]   blaues Fenster, 960x540. Rechtsklick öffnet an der Stelle ein orangefarbenes Menü (eigenes Fenster),
 *                        ein Klick darauf schreibt "MENUE x y" und schließt es. Tasten schreibt es als "TASTE zeichen" mit.
 *                        TEXT liegt in der Zwischenablage. */
#include <X11/Xatom.h>
#include <X11/Xlib.h>
#include <X11/Xutil.h>
#include <stdio.h>
#include <string.h>

int main(int n, char **a)
{
	Display *d = XOpenDisplay(NULL);
	if (!d) return 1;
	Window r = DefaultRootWindow(d), w = XCreateSimpleWindow(d, r, 0, 0, 960, 540, 0, 0, 0x2040a0);
	XStoreName(d, w, n > 1 ? a[1] : "Probe");
	XSelectInput(d, w, ButtonPressMask | KeyPressMask | PropertyChangeMask);
	XSetWindowAttributes o = { .override_redirect = True, .background_pixel = 0xff8800, .event_mask = ButtonPressMask };
	Window m = XCreateWindow(d, r, 0, 0, 200, 120, 0, CopyFromParent, InputOutput, CopyFromParent, CWOverrideRedirect | CWBackPixel | CWEventMask, &o);
	XMapWindow(d, w);
	Atom ablage = XInternAtom(d, "CLIPBOARD", False), utf8 = XInternAtom(d, "UTF8_STRING", False), zeit = XInternAtom(d, "TIMESTAMP", False);
	long seit = 0;
	if (n > 2) XChangeProperty(d, w, ablage, XA_STRING, 8, PropModeReplace, NULL, 0);        /* liefert die Uhrzeit des Servers */
	setvbuf(stdout, NULL, _IOLBF, 0);
	for (;;) {
		XEvent e;
		XNextEvent(d, &e);
		if (e.type == PropertyNotify && n > 2 && !seit) {
			seit = (long)e.xproperty.time;
			XSetSelectionOwner(d, ablage, w, e.xproperty.time);
		} else if (e.type == ButtonPress && e.xbutton.window == m) {
			printf("MENUE %d %d\n", e.xbutton.x, e.xbutton.y);
			XUnmapWindow(d, m);
		} else if (e.type == ButtonPress) {
			printf("KLICK %u %d %d\n", e.xbutton.button, e.xbutton.x, e.xbutton.y);
			if (e.xbutton.button == 3) {
				XMoveWindow(d, m, e.xbutton.x_root, e.xbutton.y_root);
				XMapRaised(d, m);
			}
		} else if (e.type == KeyPress) {
			char t[16] = "";
			KeySym k = 0;
			XLookupString(&e.xkey, t, sizeof t - 1, &k, NULL);
			printf("TASTE %lx %s\n", k, t);
		} else if (e.type == MappingNotify) {
			XRefreshKeyboardMapping(&e.xmapping);
		} else if (e.type == SelectionRequest) {
			XSelectionRequestEvent *q = &e.xselectionrequest;
			XSelectionEvent s = { .type = SelectionNotify, .requestor = q->requestor, .selection = q->selection, .target = q->target, .property = q->property, .time = q->time };
			if (q->target == zeit) XChangeProperty(d, q->requestor, q->property, XA_INTEGER, 32, PropModeReplace, (unsigned char *)&seit, 1);
			else if (q->target == utf8) XChangeProperty(d, q->requestor, q->property, utf8, 8, PropModeReplace, (unsigned char *)a[2], (int)strlen(a[2]));
			else s.property = None;
			XSendEvent(d, q->requestor, False, 0, (XEvent *)&s);
		}
		XFlush(d);
	}
}
