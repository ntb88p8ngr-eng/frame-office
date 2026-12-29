/* Filmhelfer von Frame Office: liest Filme (MP4, WebM, OGV) in einem eigenen Prozess, damit die Brille beim Zuschauen nicht ruckelt.
 *
 *   film info DATEI                      eine Zeile: Breite Höhe Bilder/s Dauer Ton(0/1)
 *   film bild DATEI SEKUNDE BREITE AUS   ein Standbild als RGB24, Ausgabe: Breite Höhe
 *   film ton DATEI AUS.wav               der ganze Ton, 48 kHz Stereo
 *   film spielen DATEI PFAD              legt Bilder in einem gemeinsamen Speicher ab (Ring), die App schreibt die Zeit hinein
 *
 * Aufbau des Speichers: 128 Bytes Kopf, dann je Platz 32 Bytes, ab 4096 die Bilder. Ein Bild ist ein Graubild von Breite x Höhe*1,5:
 * oben die Helligkeit, darunter links U und rechts V in halber Auflösung.
 */
#include <errno.h>
#include <fcntl.h>
#include <linux/audit.h>
#include <linux/filter.h>
#include <linux/seccomp.h>
#include <libavcodec/avcodec.h>
#include <libavformat/avformat.h>
#include <libavutil/display.h>
#include <libavutil/imgutils.h>
#include <libavutil/opt.h>
#include <libswresample/swresample.h>
#include <libswscale/swscale.h>
#include <math.h>
#include <signal.h>
#include <stdatomic.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/prctl.h>
#include <sys/syscall.h>
#include <unistd.h>

#define PLAETZE 6
#define DATEN 4096

struct kopf {
	uint32_t marke, breite, hoehe, plaetze;      /* vom Helfer */
	uint32_t farbraum, voll, ende, frei;         /* farbraum 709 oder 601; voll: voller Wertebereich; ende: letztes Bild liegt im Ring */
	double dauer, takt;
	uint8_t luft[16];
	double zeit;                                 /* von der App: hier steht der Film gerade */
	_Atomic uint32_t sprung;                     /* von der App: zählt bei jedem Springen hoch */
	_Atomic uint32_t halt;
	uint8_t rest[48];
};
struct platz {
	_Atomic uint32_t nummer;                     /* 0: leer oder wird gerade geschrieben */
	uint32_t sprung;
	double zeit;
	uint8_t rest[16];
};

struct film {
	AVFormatContext *f;
	AVCodecContext *c;
	AVStream *s;
	int nr, dreh;                                /* dreh: so viel Grad im Uhrzeigersinn gehört das Bild gedreht (hochkant gefilmt) */
	int breite, hoehe;                           /* wie es danach aussieht */
};

/* Filme kommen auch von Agents. Falls einer den Dekoder austrickst, kann er von hier aus trotzdem nichts starten und nicht ins Netz,
 * beim Abspielen (nur_lesen) auch keine weitere Datei öffnen. */
static void sperren(int nur_lesen)
{
#define NEIN(n) BPF_JUMP(BPF_JMP | BPF_JEQ | BPF_K, n, 0, 1), BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ERRNO | EPERM)
	struct sock_filter immer[] = {
		BPF_STMT(BPF_LD | BPF_W | BPF_ABS, offsetof(struct seccomp_data, nr)),
		NEIN(__NR_execve), NEIN(__NR_execveat), NEIN(__NR_socket), NEIN(__NR_ptrace), NEIN(__NR_process_vm_writev), NEIN(__NR_process_vm_readv),
		BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ALLOW),
	}, dateien[] = {
		BPF_STMT(BPF_LD | BPF_W | BPF_ABS, offsetof(struct seccomp_data, nr)),
		NEIN(__NR_openat), NEIN(__NR_openat2), NEIN(__NR_renameat2), NEIN(__NR_linkat), NEIN(__NR_symlinkat), NEIN(__NR_kill), NEIN(__NR_tkill),
#ifdef __NR_open
		NEIN(__NR_open), NEIN(__NR_creat), NEIN(__NR_rename), NEIN(__NR_link), NEIN(__NR_symlink),
#endif
		BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ALLOW),
	};
	struct sock_fprog p = {sizeof immer / sizeof *immer, immer};
	if (nur_lesen) {
		p.filter = dateien;
		p.len = sizeof dateien / sizeof *dateien;
	}
	prctl(PR_SET_NO_NEW_PRIVS, 1, 0, 0, 0);
	syscall(__NR_seccomp, SECCOMP_SET_MODE_FILTER, SECCOMP_FILTER_FLAG_TSYNC, &p);      /* gilt für alle Fäden des Dekoders */
}

static int oeffnen(struct film *x, const char *datei, enum AVMediaType art)
{
	const AVCodec *codec = NULL;
	memset(x, 0, sizeof *x);
	if (avformat_open_input(&x->f, datei, NULL, NULL) < 0 || avformat_find_stream_info(x->f, NULL) < 0) return -1;
	x->nr = av_find_best_stream(x->f, art, -1, -1, &codec, 0);
	if (x->nr < 0 || !codec) return -1;
	x->s = x->f->streams[x->nr];
	for (unsigned i = 0; i < x->f->nb_streams; i++)
		if ((int)i != x->nr) x->f->streams[i]->discard = AVDISCARD_ALL;
	x->c = avcodec_alloc_context3(codec);
	if (!x->c || avcodec_parameters_to_context(x->c, x->s->codecpar) < 0) return -1;
	x->c->pkt_timebase = x->s->time_base;
	x->c->thread_count = art == AVMEDIA_TYPE_VIDEO ? 3 : 1;
	if (avcodec_open2(x->c, codec, NULL) < 0) return -1;
	if (art == AVMEDIA_TYPE_VIDEO && (x->c->width < 16 || x->c->height < 16 || x->c->width > 8192 || x->c->height > 8192)) return -1;
	const AVPacketSideData *m = av_packet_side_data_get(x->s->codecpar->coded_side_data, x->s->codecpar->nb_coded_side_data, AV_PKT_DATA_DISPLAYMATRIX);
	if (m && m->size >= 9 * sizeof(int32_t)) {
		double g = av_display_rotation_get((const int32_t *)m->data);
		if (g == g) x->dreh = ((int)lrint(-g / 90) * 90 + 720) % 360;
	}
	x->breite = x->dreh % 180 ? x->c->height : x->c->width;
	x->hoehe = x->dreh % 180 ? x->c->width : x->c->height;
	return 0;
}

/* Dreht eine Fläche von w x h Punkten zu je n Bytes */
static void drehen(const uint8_t *von, int zv, int w, int h, uint8_t *nach, int zn, int dreh, int n)
{
	int aw = dreh % 180 ? h : w, ah = dreh % 180 ? w : h;
	for (int y = 0; y < ah; y++) {
		uint8_t *d = nach + (ptrdiff_t)y * zn;
		const uint8_t *q = dreh == 90 ? von + (ptrdiff_t)(h - 1) * zv + y * n : dreh == 270 ? von + (ptrdiff_t)(w - 1 - y) * n : von + (ptrdiff_t)(h - 1 - y) * zv + (ptrdiff_t)(w - 1) * n;
		ptrdiff_t schritt = dreh == 90 ? -(ptrdiff_t)zv : dreh == 270 ? zv : -n;
		for (int x = 0; x < aw; x++, d += n, q += schritt)
			for (int i = 0; i < n; i++) d[i] = q[i];
	}
}

static double dauer(struct film *x)
{
	if (x->f->duration > 0) return x->f->duration / (double)AV_TIME_BASE;
	return x->s->duration > 0 ? x->s->duration * av_q2d(x->s->time_base) : 0;
}

static double beginn(struct film *x)
{
	return x->s->start_time == AV_NOPTS_VALUE ? 0 : x->s->start_time * av_q2d(x->s->time_base);
}

/* Nächstes Bild oder Tonstück. 1: da, 0: Ende */
static int naechstes(struct film *x, AVPacket *p, AVFrame *b)
{
	for (;;) {
		int r = avcodec_receive_frame(x->c, b);
		if (!r) return 1;
		if (r != AVERROR(EAGAIN)) return 0;
		for (;;) {
			r = av_read_frame(x->f, p);
			if (r < 0) {
				avcodec_send_packet(x->c, NULL);
				break;
			}
			if (p->stream_index == x->nr) {
				avcodec_send_packet(x->c, p);     /* ein kaputtes Paket überspringt der Dekoder selbst */
				av_packet_unref(p);
				break;
			}
			av_packet_unref(p);
		}
	}
}

static double zeit_von(struct film *x, AVFrame *b)
{
	int64_t t = b->best_effort_timestamp;
	return t == AV_NOPTS_VALUE ? 0 : t * av_q2d(x->s->time_base) - beginn(x);
}

static void springen(struct film *x, double t)
{
	int64_t z = (int64_t)((t + beginn(x)) / av_q2d(x->s->time_base));
	if (av_seek_frame(x->f, x->nr, z, AVSEEK_FLAG_BACKWARD) < 0) av_seek_frame(x->f, x->nr, 0, AVSEEK_FLAG_BACKWARD | AVSEEK_FLAG_ANY);
	avcodec_flush_buffers(x->c);
}

static double takt(struct film *x)
{
	AVRational r = x->s->avg_frame_rate.num ? x->s->avg_frame_rate : x->s->r_frame_rate;
	double t = r.num && r.den ? av_q2d(r) : 24;
	return t > 1 && t < 121 ? t : 24;
}

/* Passende Ausgabegröße: höchstens 1920x1080, gerade Zahlen */
static void groesse(int w, int h, int max_w, int max_h, int *aw, int *ah)
{
	double k = 1;
	if (w > max_w) k = max_w / (double)w;
	if (h * k > max_h) k = max_h / (double)h;
	*aw = (int)(w * k + .5) & ~1;
	*ah = (int)(h * k + .5) & ~1;
	if (*aw < 2) *aw = 2;
	if (*ah < 2) *ah = 2;
}

static int info(const char *datei)
{
	struct film x;
	if (oeffnen(&x, datei, AVMEDIA_TYPE_VIDEO)) return 1;
	int ton = av_find_best_stream(x.f, AVMEDIA_TYPE_AUDIO, -1, -1, NULL, 0) >= 0;
	printf("%d %d %.3f %.3f %d\n", x.breite, x.hoehe, takt(&x), dauer(&x), ton);
	return 0;
}

static int bild(const char *datei, double t, int breite, const char *aus)
{
	struct film x;
	int w, h;
	AVPacket *p = av_packet_alloc();
	AVFrame *b = av_frame_alloc();
	if (oeffnen(&x, datei, AVMEDIA_TYPE_VIDEO)) return 1;
	if (t > 0) springen(&x, t);
	int da = 0;
	for (int i = 0; i < 400 && naechstes(&x, p, b); i++) {
		da = 1;
		if (zeit_von(&x, b) >= t - .5 / takt(&x)) break;
	}
	if (!da) return 1;
	groesse(b->width, b->height, breite, breite, &w, &h);           /* noch ungedreht */
	struct SwsContext *s = sws_getContext(b->width, b->height, b->format, w, h, AV_PIX_FMT_RGB24, SWS_AREA, NULL, NULL, NULL);
	uint8_t *d = av_malloc((size_t)w * h * 3 + 64);
	if (!s || !d) return 1;
	const int *k = sws_getCoefficients(b->colorspace == AVCOL_SPC_BT470BG || b->colorspace == AVCOL_SPC_SMPTE170M || (b->colorspace == AVCOL_SPC_UNSPECIFIED && b->height < 720) ? SWS_CS_ITU601 : SWS_CS_ITU709);
	sws_setColorspaceDetails(s, k, b->color_range == AVCOL_RANGE_JPEG, k, 1, 0, 1 << 16, 1 << 16);
	uint8_t *z[4] = {d};
	int l[4] = {w * 3};
	sws_scale(s, (const uint8_t *const *)b->data, b->linesize, 0, b->height, z, l);
	if (x.dreh) {
		uint8_t *g = av_malloc((size_t)w * h * 3 + 64);
		if (!g) return 1;
		drehen(d, w * 3, w, h, g, (x.dreh % 180 ? h : w) * 3, x.dreh, 3);
		d = g;
		if (x.dreh % 180) {
			int t2 = w;
			w = h;
			h = t2;
		}
	}
	FILE *f = fopen(aus, "wb");
	if (!f || fwrite(d, (size_t)w * h * 3, 1, f) != 1 || fclose(f)) return 1;
	printf("%d %d\n", w, h);
	return 0;
}

static void u32(uint8_t *z, uint32_t w)
{
	for (int i = 0; i < 4; i++) z[i] = w >> (8 * i);
}

static int ton(const char *datei, const char *aus)
{
	struct film x;
	AVPacket *p = av_packet_alloc();
	AVFrame *b = av_frame_alloc();
	SwrContext *s = NULL;
	AVChannelLayout stereo = AV_CHANNEL_LAYOUT_STEREO;
	uint8_t kopf[44] = "RIFF    WAVEfmt ";
	uint64_t n = 0;
	if (oeffnen(&x, datei, AVMEDIA_TYPE_AUDIO)) return 1;
	FILE *f = fopen(aus, "wb");
	if (!f || fwrite(kopf, 44, 1, f) != 1) return 1;
	double erstes = -1;
	while (naechstes(&x, p, b) && n < 48000ull * 60 * 30) {
		if (!s) {
			if (swr_alloc_set_opts2(&s, &stereo, AV_SAMPLE_FMT_S16, 48000, &b->ch_layout, b->format, b->sample_rate, 0, NULL) < 0 || swr_init(s) < 0) return 1;
			erstes = b->best_effort_timestamp == AV_NOPTS_VALUE ? 0 : b->best_effort_timestamp * av_q2d(x.s->time_base);
			if (erstes > .005 && erstes < 60) {       /* Ton beginnt später als das Bild */
				static int16_t still[2 * 4800];
				for (uint64_t r = (uint64_t)(erstes * 48000); r;) {
					uint64_t m = r > 4800 ? 4800 : r;
					fwrite(still, 4, m, f);
					n += m;
					r -= m;
				}
			}
		}
		int platz = swr_get_out_samples(s, b->nb_samples);
		uint8_t *d = av_malloc((size_t)platz * 4 + 64);
		if (!d) return 1;
		int m = swr_convert(s, &d, platz, (const uint8_t **)b->extended_data, b->nb_samples);
		if (m > 0) {
			fwrite(d, 4, m, f);
			n += m;
		}
		av_free(d);
	}
	if (!n) return 1;
	u32(kopf + 4, 36 + n * 4);
	memcpy(kopf + 12, "fmt ", 4);
	u32(kopf + 16, 16);
	u32(kopf + 20, 1 | 2u << 16);
	u32(kopf + 24, 48000);
	u32(kopf + 28, 48000 * 4);
	u32(kopf + 32, 4 | 16u << 16);
	memcpy(kopf + 36, "data", 4);
	u32(kopf + 40, n * 4);
	if (fseek(f, 0, SEEK_SET) || fwrite(kopf, 44, 1, f) != 1 || fclose(f)) return 1;
	return 0;
}

static int spielen(const char *datei, const char *pfad)
{
	struct film x;
	int w, h;
	if (oeffnen(&x, datei, AVMEDIA_TYPE_VIDEO)) return 1;
	groesse(x.breite, x.hoehe, 1920, 1080, &w, &h);
	const int qw = x.dreh % 180 ? h : w, qh = x.dreh % 180 ? w : h;            /* Größe vor dem Drehen */
	uint8_t *lage = x.dreh ? av_malloc((size_t)w * h * 3 / 2 + 64) : NULL;
	if (x.dreh && !lage) return 1;
	size_t gross = (size_t)w * h * 3 / 2, alles = DATEN + gross * PLAETZE;
	int fd = open(pfad, O_RDWR | O_CREAT | O_EXCL | O_NOFOLLOW, 0600);
	if (fd < 0 || ftruncate(fd, alles)) return 1;
	uint8_t *m = mmap(NULL, alles, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
	if (m == MAP_FAILED) return 1;
	sperren(1);
	struct kopf *k = (struct kopf *)m;
	struct platz *q = (struct platz *)(m + sizeof *k);
	k->breite = w;
	k->hoehe = h;
	k->plaetze = PLAETZE;
	k->dauer = dauer(&x);
	k->takt = takt(&x);
	enum AVColorSpace cs = x.c->colorspace;
	k->farbraum = cs == AVCOL_SPC_BT470BG || cs == AVCOL_SPC_SMPTE170M || (cs == AVCOL_SPC_UNSPECIFIED && x.c->height < 720) ? 601 : 709;
	k->voll = x.c->color_range == AVCOL_RANGE_JPEG;
	AVPacket *p = av_packet_alloc();
	AVFrame *b = av_frame_alloc();
	struct SwsContext *s = NULL;
	int sf = -1, sw = 0, sh = 0, z = 0;
	uint32_t sprung = 0, nummer = 0;
	double ab = 0, halb = .5 / takt(&x);
	int ende = 0;
	atomic_thread_fence(memory_order_release);
	k->marke = 0x4d4c4946;
	printf("bereit\n");
	fflush(stdout);
	while (!atomic_load(&k->halt)) {
		uint32_t js = atomic_load(&k->sprung);
		if (js != sprung) {
			sprung = js;
			ab = k->zeit;
			k->ende = 0;
			for (int i = 0; i < PLAETZE; i++) atomic_store(&q[i].nummer, 0);
			springen(&x, ab);
			ende = 0;
		}
		/* Der älteste Platz wird erst frei, wenn das Bild danach schon gezeigt werden darf */
		struct platz *n = &q[(z + 1) % PLAETZE];
		if (ende || (atomic_load(&q[z].nummer) && !(atomic_load(&n->nummer) && n->zeit <= k->zeit))) {
			usleep(ende ? 15000 : 3000);
			continue;
		}
		if (!naechstes(&x, p, b)) {
			ende = 1;
			k->ende = 1;
			continue;
		}
		double t = zeit_von(&x, b);
		if (t < ab - halb || t < k->zeit - 4 * halb) continue;      /* noch vor der gewünschten Stelle, oder schon zu spät */
		atomic_store(&q[z].nummer, 0);
		uint8_t *d = m + DATEN + gross * z;
		uint8_t *ziel[4] = {d, d + (size_t)w * h, d + (size_t)w * h + w / 2};
		int lz[4] = {w, w, w};
		if (x.dreh) {
			ziel[0] = lage;
			ziel[1] = lage + (size_t)qw * qh;
			ziel[2] = ziel[1] + (size_t)(qw / 2) * (qh / 2);
			lz[0] = qw;
			lz[1] = lz[2] = qw / 2;
		}
		if (!x.dreh && b->width == w && b->height == h && (b->format == AV_PIX_FMT_YUV420P || b->format == AV_PIX_FMT_YUVJ420P)) {
			for (int e = 0; e < 3; e++)
				for (int y = 0; y < (e ? h / 2 : h); y++) memcpy(ziel[e] + (size_t)y * w, b->data[e] + (ptrdiff_t)y * b->linesize[e], e ? w / 2 : w);
		} else {
			if (!s || sf != b->format || sw != b->width || sh != b->height) {
				sws_freeContext(s);
				s = sws_getContext(b->width, b->height, b->format, qw, qh, AV_PIX_FMT_YUV420P, SWS_AREA, NULL, NULL, NULL);
				if (!s) return 1;
				sf = b->format;
				sw = b->width;
				sh = b->height;
				const int *c = sws_getCoefficients(k->farbraum == 601 ? SWS_CS_ITU601 : SWS_CS_ITU709);
				sws_setColorspaceDetails(s, c, k->voll, c, k->voll, 0, 1 << 16, 1 << 16);
			}
			sws_scale(s, (const uint8_t *const *)b->data, b->linesize, 0, b->height, ziel, lz);
		}
		if (x.dreh)
			for (int e = 0; e < 3; e++) drehen(ziel[e], lz[e], e ? qw / 2 : qw, e ? qh / 2 : qh, e ? d + (size_t)w * h + (e == 2 ? w / 2 : 0) : d, w, x.dreh, 1);
		q[z].zeit = t;
		q[z].sprung = sprung;
		atomic_store(&q[z].nummer, ++nummer);
		z = (z + 1) % PLAETZE;
	}
	unlink(pfad);
	return 0;
}

int main(int n, char **a)
{
	prctl(PR_SET_PDEATHSIG, SIGKILL);
	av_log_set_level(AV_LOG_QUIET);
	sperren(0);
	if (n == 3 && !strcmp(a[1], "info")) return info(a[2]);
	if (n == 6 && !strcmp(a[1], "bild")) return bild(a[2], atof(a[3]), atoi(a[4]) < 2 ? 2 : atoi(a[4]), a[5]);
	if (n == 4 && !strcmp(a[1], "ton")) return ton(a[2], a[3]);
	if (n == 4 && !strcmp(a[1], "spielen")) return spielen(a[2], a[3]);
	fprintf(stderr, "film info|bild|ton|spielen DATEI …\n");
	return 2;
}
