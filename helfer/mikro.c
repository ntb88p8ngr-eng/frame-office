/* Mikrofon: fenster mikro [QUELLE]   schreibt 32-Bit-Gleitkomma, mono, 16 kHz auf die Standardausgabe, bis der Leser weg ist
 *           fenster mikros           je Zeile: Name, Tab, Beschreibung, Tab, 1 beim voreingestellten
 * Geht direkt an den Tondienst (PulseAudio oder PipeWire). Die Aufnahme der Spiel-Engine lieferte beim schnellen Neustart nur Stille
 * und hängte am Anfang Reste der vorigen Aufnahme an. libpulse wird erst zur Laufzeit geladen, damit das Programm auch ohne sie startet. */
#include <dlfcn.h>
#include <errno.h>
#include <signal.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>
#include <pulse/pulseaudio.h>

#define P(n) static __typeof__(n) *f_##n;
#define ALLE \
	P(pa_mainloop_new) P(pa_mainloop_get_api) P(pa_mainloop_iterate) P(pa_context_new) P(pa_context_connect) P(pa_context_get_state) \
	P(pa_context_get_server_info) P(pa_context_get_source_info_list) P(pa_operation_get_state) P(pa_operation_unref) P(pa_stream_new) \
	P(pa_stream_connect_record) P(pa_stream_get_state) P(pa_stream_peek) P(pa_stream_drop) P(pa_proplist_sets) P(pa_proplist_new) P(pa_stream_new_with_proplist)
ALLE
#undef P

static int pulse(void)
{
	void *l = dlopen("libpulse.so.0", RTLD_NOW);
	if (!l)
		return 0;
#define P(n) if (!(f_##n = (__typeof__(f_##n))dlsym(l, #n))) return 0;
	ALLE
#undef P
	return 1;
}

static pa_mainloop *schleife;
static pa_context *verbindung;

static int verbinden(void)
{
	if (!pulse()) {
		fprintf(stderr, "libpulse fehlt\n");
		return 0;
	}
	schleife = f_pa_mainloop_new();
	verbindung = f_pa_context_new(f_pa_mainloop_get_api(schleife), "Frame Office");
	if (!verbindung || f_pa_context_connect(verbindung, NULL, PA_CONTEXT_NOAUTOSPAWN, NULL) < 0)
		return 0;
	for (;;) {
		pa_context_state_t z = f_pa_context_get_state(verbindung);
		if (z == PA_CONTEXT_READY)
			return 1;
		if (!PA_CONTEXT_IS_GOOD(z) || f_pa_mainloop_iterate(schleife, 1, NULL) < 0) {
			fprintf(stderr, "kein Tondienst\n");
			return 0;
		}
	}
}

static void warten(pa_operation *o)
{
	while (o && f_pa_operation_get_state(o) == PA_OPERATION_RUNNING && f_pa_mainloop_iterate(schleife, 1, NULL) >= 0)
		;
	if (o)
		f_pa_operation_unref(o);
}

static char voreingestellt[512];

static void dienst(pa_context *c, const pa_server_info *i, void *d)
{
	(void)c, (void)d;
	if (i && i->default_source_name)
		snprintf(voreingestellt, sizeof voreingestellt, "%s", i->default_source_name);
}

static void quelle(pa_context *c, const pa_source_info *i, int ende, void *d)
{
	(void)c, (void)d;
	if (ende || !i || i->monitor_of_sink != PA_INVALID_INDEX)
		return;
	printf("%s\t%s\t%d\n", i->name, i->description ? i->description : i->name, !strcmp(i->name, voreingestellt));
}

int mikros(void)
{
	if (!verbinden())
		return 1;
	warten(f_pa_context_get_server_info(verbindung, dienst, NULL));
	warten(f_pa_context_get_source_info_list(verbindung, quelle, NULL));
	return 0;
}

static int schreiben(const char *d, size_t n)
{
	while (n) {
		ssize_t k = write(1, d, n);
		if (k < 0 && errno == EINTR)
			continue;
		if (k <= 0)
			return 0;
		d += k;
		n -= (size_t)k;
	}
	return 1;
}

int mikro(const char *von)
{
	signal(SIGPIPE, SIG_DFL);                  /* ist der Leser weg, ist auch die Aufnahme zu Ende */
	if (!verbinden())
		return 1;
	const pa_sample_spec art = { .format = PA_SAMPLE_FLOAT32LE, .rate = 16000, .channels = 1 };
	const pa_buffer_attr puffer = { .maxlength = (uint32_t)-1, .fragsize = 16000 * 4 / 50, .tlength = (uint32_t)-1, .prebuf = (uint32_t)-1, .minreq = (uint32_t)-1 };
	pa_proplist *p = f_pa_proplist_new();
	f_pa_proplist_sets(p, PA_PROP_MEDIA_ROLE, "phone");      /* damit der Dienst Echo und Rauschen herausnimmt, wenn er das kann */
	pa_stream *s = f_pa_stream_new_with_proplist(verbindung, "Spracheingabe", &art, NULL, p);
	if (!s || f_pa_stream_connect_record(s, von && *von ? von : NULL, &puffer, PA_STREAM_ADJUST_LATENCY) < 0)
		return 1;
	for (;;) {
		if (f_pa_mainloop_iterate(schleife, 1, NULL) < 0)
			return 1;
		pa_stream_state_t z = f_pa_stream_get_state(s);
		if (z == PA_STREAM_CREATING)
			continue;
		if (z != PA_STREAM_READY) {
			fprintf(stderr, "Mikrofon nicht verfügbar\n");
			return 1;
		}
		for (;;) {
			const void *d = NULL;
			size_t n = 0;
			if (f_pa_stream_peek(s, &d, &n) < 0 || !n)
				break;
			static const char leer[4096];
			if (d) {
				if (!schreiben(d, n))
					return 0;
			} else
				for (size_t k = n; k;) {         /* Lücke im Strom: Stille, damit die Zeit stimmt */
					size_t t = k < sizeof leer ? k : sizeof leer;
					if (!schreiben(leer, t))
						return 0;
					k -= t;
				}
			f_pa_stream_drop(s);
		}
	}
}
