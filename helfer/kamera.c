// Holt die Bilder der beiden unteren Kameras der Steam Frame für das Klarbild der Durchsicht.
//   frame-office-kamera PFAD
// Die Bilder kommen vom Dienst "Frame Camera Access" (muss der Besitzer selbst installieren, er fragt in der Brille um Erlaubnis).
// Sie landen nur im Speicher: PFAD.kopf und PFAD.0 bis PFAD.2, lesbar nur für den eigenen Benutzer. Nichts wird gespeichert oder verschickt.
// Meldungen auf stdout: "stand suche|erlaubnis|abgelehnt|fehlt|wartet|laeuft [Text]". Ende, sobald stdin zugeht.
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/prctl.h>
#include <time.h>
#include <unistd.h>

#include "fremd/fca/fca.h"

#define PLAETZE 3
#define MAGIE 0x414b4f46u            // "FOKA"

typedef struct {
	uint32_t magie, nummer, platz, breite, hoehe, marken;
	int64_t belichtung_ns;             // Mitte der Aufnahme, CLOCK_MONOTONIC
	int64_t jetzt_ns;                  // Moment der Übergabe, CLOCK_MONOTONIC: daran stellt die App ihre Uhr
	float helligkeit;
	uint32_t pruef;                    // nummer ^ platz ^ breite ^ hoehe ^ MAGIE
} Kopf;
_Static_assert(sizeof(Kopf) == 48, "Kopf");

static volatile sig_atomic_t halt = 0;
static void ende(int s) { (void)s; halt = 1; }

static void sagen(const char *was, const char *text) {
	static char letzte[256];
	char z[256];
	snprintf(z, sizeof z, "stand %s%s%s", was, text && *text ? " " : "", text ? text : "");
	if (strcmp(z, letzte) == 0) return;
	memcpy(letzte, z, sizeof z);
	puts(z);
	fflush(stdout);
}

static int64_t uhr(clockid_t c) {
	struct timespec t;
	clock_gettime(c, &t);
	return (int64_t)t.tv_sec * 1000000000LL + t.tv_nsec;
}

static int zu(void) {                // hat die App die Leitung geschlossen?
	struct pollfd p = {0, POLLIN, 0};
	if (poll(&p, 1, 0) <= 0) return 0;
	char b[64];
	return (p.revents & (POLLERR | POLLNVAL)) || read(0, b, sizeof b) <= 0;
}

static void warten(int ms) {
	for (int i = 0; i < ms / 50 && !halt; ++i) {
		if (zu()) halt = 1;
		usleep(50000);
	}
}

static uint8_t *anlegen(const char *pfad, const char *endung, size_t n) {
	char p[512];
	snprintf(p, sizeof p, "%s.%s", pfad, endung);
	unlink(p);
	int fd = open(p, O_RDWR | O_CREAT | O_EXCL | O_CLOEXEC | O_NOFOLLOW, 0600);
	if (fd < 0 || ftruncate(fd, (off_t)n) != 0) { if (fd >= 0) close(fd); return NULL; }
	uint8_t *m = mmap(NULL, n, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
	close(fd);
	return m == MAP_FAILED ? NULL : m;
}

static void weg(const char *pfad) {
	const char *e[] = {"kopf", "0", "1", "2"};
	for (int i = 0; i < 4; ++i) {
		char p[512];
		snprintf(p, sizeof p, "%s.%s", pfad, e[i]);
		unlink(p);
	}
}

int main(int argc, char **argv) {
	if (argc != 2 || strlen(argv[1]) > 480) { fputs("frame-office-kamera PFAD\n", stderr); return 2; }
	const char *pfad = argv[1];
	signal(SIGTERM, ende);
	signal(SIGINT, ende);
	signal(SIGPIPE, SIG_IGN);
	prctl(PR_SET_PDEATHSIG, SIGTERM);
	Kopf *kopf = NULL;
	uint8_t *platz[PLAETZE] = {0};
	size_t menge = 0;
	uint32_t nummer = 0;
	while (!halt) {
		fca_client *c = NULL;
		int32_t r = fca_connect(NULL, &c);
		if (r != FCA_OK) {
			if (r == FCA_ERR_PENDING) sagen("erlaubnis", "");
			else if (r == FCA_ERR_REJECTED) sagen("abgelehnt", "");
			else if (r == FCA_ERR_CONNECT) sagen("fehlt", "");
			else sagen("suche", fca_result_string(r));
			warten(r == FCA_ERR_PENDING ? 1000 : 2500);
			if (zu()) halt = 1;
			continue;
		}
		fca_camera_info l, re;
		if (fca_camera_count(c) < 2 || fca_get_camera_info(c, FCA_CAMERA_SLAM_LEFT, &l) != FCA_OK ||
			fca_get_camera_info(c, FCA_CAMERA_SLAM_RIGHT, &re) != FCA_OK || l.width != re.width || l.height != re.height ||
			l.stride != l.width || re.stride != re.width || l.width > 4096 || l.height > 4096) {
			sagen("suche", "Die Kameras liefern ein anderes Format als erwartet.");
			fca_disconnect(c);
			warten(5000);
			continue;
		}
		const size_t bild = (size_t)l.width * l.height;
		if (menge != bild * 2) {
			if (menge) break;                              // andere Größe mitten im Betrieb: die App startet neu
			menge = bild * 2;
			kopf = (Kopf *)anlegen(pfad, "kopf", sizeof(Kopf));
			for (int i = 0; i < PLAETZE; ++i) {
				char e[2] = {(char)('0' + i), 0};
				platz[i] = anlegen(pfad, e, menge);
			}
			if (!kopf || !platz[0] || !platz[1] || !platz[2]) { sagen("suche", "Kein Speicher für die Bilder."); weg(pfad); return 1; }
		}
		sagen("wartet", "");
		uint64_t zuletzt = 0;
		while (!halt) {
			if (zu()) { halt = 1; break; }
			r = fca_wait_for_frame(c, zuletzt, 400);
			if (r == FCA_ERR_TIMEOUT) { sagen("wartet", ""); continue; }
			if (r != FCA_OK) break;
			const uint32_t n = nummer + 1, p = n % PLAETZE;
			uint8_t *hin[2];
			uint64_t gross[2] = {bild, bild};
			hin[FCA_CAMERA_SLAM_LEFT] = platz[p];
			hin[FCA_CAMERA_SLAM_RIGHT] = platz[p] + bild;
			fca_frame_info info;
			r = fca_read_latest(c, hin, gross, 2, &info);
			if (r == FCA_ERR_TORN || r == FCA_ERR_NO_FRAME) continue;
			if (r != FCA_OK) break;
			zuletzt = info.set_index;
			if (info.flags & FCA_FRAME_FLAG_DARK) continue;
			const int64_t v = uhr(CLOCK_MONOTONIC) - uhr(CLOCK_MONOTONIC_RAW);
			// Der Verschluss belichtet alles zugleich, kurz vor dem Auslesen: Beginn des Auslesens ist die beste Näherung
			Kopf k = {MAGIE, n, p, l.width, l.height, info.flags, info.sof_ns[0] + v, uhr(CLOCK_MONOTONIC), info.mean_gray, 0};
			k.pruef = n ^ p ^ k.breite ^ k.hoehe ^ MAGIE;
			memcpy(kopf, &k, sizeof k);
			nummer = n;
			sagen("laeuft", "");
		}
		fca_disconnect(c);
		sagen("suche", "");
	}
	weg(pfad);
	return 0;
}
