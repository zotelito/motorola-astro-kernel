// SPDX-License-Identifier: GPL-2.0-only
/*
 * astro-nlband - consulta nl80211 por netlink generico (equivale a "iw phy",
 * "iw dev" e "iw reg get"). SOLO LECTURA: no cambia nada del sistema.
 * Sin libc; Linux aarch64 y x86_64 (esta ultima solo para pruebas).
 *
 * Imprime, para cada phy: tipos de interfaz, bandas anunciadas por el driver,
 * canales (con marcas d=desactivado p=solo pasivo/no-IR r=radar/DFS), capacidades
 * HT/VHT, combinaciones de interfaces (concurrencia STA+AP) y el dominio
 * regulatorio. Nunca imprime direcciones MAC ni nombres de redes.
 */

typedef unsigned char u8;
typedef unsigned short u16;
typedef unsigned int u32;

/* ------------------------------------------------------------------ */
/* syscalls                                                            */
/* ------------------------------------------------------------------ */
#if defined(__aarch64__)
#define SYS_write 64
#define SYS_close 57
#define SYS_exit_group 94
#define SYS_socket 198
#define SYS_bind 200
#define SYS_sendto 206
#define SYS_recvfrom 207
#define SYS_setsockopt 208
static inline long sys6(long n, long a, long b, long c, long d, long e, long f)
{
	register long x8 __asm__("x8") = n;
	register long x0 __asm__("x0") = a;
	register long x1 __asm__("x1") = b;
	register long x2 __asm__("x2") = c;
	register long x3 __asm__("x3") = d;
	register long x4 __asm__("x4") = e;
	register long x5 __asm__("x5") = f;
	__asm__ __volatile__("svc #0"
			     : "+r"(x0)
			     : "r"(x8), "r"(x1), "r"(x2), "r"(x3), "r"(x4), "r"(x5)
			     : "memory", "cc");
	return x0;
}
__asm__(".text\n.globl _start\n_start:\n\tmov x29, #0\n\tmov x0, sp\n\tbl c_start\n");
#elif defined(__x86_64__)
#define SYS_write 1
#define SYS_close 3
#define SYS_exit_group 231
#define SYS_socket 41
#define SYS_bind 49
#define SYS_sendto 44
#define SYS_recvfrom 45
#define SYS_setsockopt 54
static inline long sys6(long n, long a, long b, long c, long d, long e, long f)
{
	long ret;
	register long r10 __asm__("r10") = d;
	register long r8 __asm__("r8") = e;
	register long r9 __asm__("r9") = f;
	__asm__ __volatile__("syscall"
			     : "=a"(ret)
			     : "a"(n), "D"(a), "S"(b), "d"(c), "r"(r10), "r"(r8), "r"(r9)
			     : "rcx", "r11", "memory");
	return ret;
}
__asm__(".text\n.globl _start\n_start:\n\txor %ebp, %ebp\n\tmov %rsp, %rdi\n\tand $-16, %rsp\n\tcall c_start\n");
#else
#error "arquitectura no soportada"
#endif

/* ------------------------------------------------------------------ */
/* mini libc                                                           */
/* ------------------------------------------------------------------ */
void *memset(void *d, int c, unsigned long n);
void *memcpy(void *d, const void *s, unsigned long n);
void *memmove(void *d, const void *s, unsigned long n);
int memcmp(const void *a, const void *b, unsigned long n);

void *memset(void *d, int c, unsigned long n)
{
	u8 *p = d;
	while (n--) {
		*p++ = (u8)c;
		__asm__ __volatile__("" ::: "memory");
	}
	return d;
}
void *memcpy(void *d, const void *s, unsigned long n)
{
	u8 *p = d;
	const u8 *q = s;
	while (n--) {
		*p++ = *q++;
		__asm__ __volatile__("" ::: "memory");
	}
	return d;
}
void *memmove(void *d, const void *s, unsigned long n)
{
	u8 *p = d;
	const u8 *q = s;
	if (p < q) {
		while (n--) {
			*p++ = *q++;
			__asm__ __volatile__("" ::: "memory");
		}
	} else {
		p += n;
		q += n;
		while (n--) {
			*--p = *--q;
			__asm__ __volatile__("" ::: "memory");
		}
	}
	return d;
}
int memcmp(const void *a, const void *b, unsigned long n)
{
	const u8 *p = a, *q = b;
	while (n--) {
		if (*p != *q)
			return *p - *q;
		p++;
		q++;
	}
	return 0;
}
static unsigned long slen(const char *s)
{
	unsigned long n = 0;
	while (s[n])
		n++;
	return n;
}

/* Un dato inicializado en .data: el segmento RW del ELF queda respaldado por archivo.
 * (Los kernels 4.9 fallan al cargar un segmento RW de solo .bss que empieza a mitad de pagina.) */
__attribute__((used, section(".data"))) static char astro_data_anchor[16] = "astro-nlband-1";

/* ------------------------------------------------------------------ */
/* salida                                                              */
/* ------------------------------------------------------------------ */
static char obuf[8192];
static unsigned olen;

static void out_flush(void)
{
	unsigned off = 0;
	while (off < olen) {
		long r = sys6(SYS_write, 1, (long)(obuf + off), (long)(olen - off), 0, 0, 0);
		if (r <= 0)
			break;
		off += (unsigned)r;
	}
	olen = 0;
}
static void out_c(char c)
{
	if (olen >= sizeof obuf)
		out_flush();
	obuf[olen++] = c;
}
static void out_s(const char *s)
{
	while (*s)
		out_c(*s++);
}
static void out_u(u32 v)
{
	char t[12];
	int n = 0;
	if (!v) {
		out_c('0');
		return;
	}
	while (v) {
		t[n++] = (char)('0' + v % 10);
		v /= 10;
	}
	while (n)
		out_c(t[--n]);
}
static void out_i(int v)
{
	if (v < 0) {
		out_c('-');
		out_u((u32)(-v));
	} else {
		out_u((u32)v);
	}
}
static void out_x(u32 v)
{
	int i, started = 0;
	out_s("0x");
	for (i = 28; i >= 0; i -= 4) {
		u32 d = (v >> i) & 15;
		if (d || started || i == 0) {
			out_c("0123456789abcdef"[d]);
			started = 1;
		}
	}
}

/* ------------------------------------------------------------------ */
/* netlink: constantes y estructuras (valores verificados con uapi)    */
/* ------------------------------------------------------------------ */
#define AF_NETLINK 16
#define SOCK_RAW 3
#define SOCK_CLOEXEC 0x80000
#define NETLINK_GENERIC 16
#define SOL_SOCKET 1
#define SO_RCVTIMEO 20

#define NLM_F_REQUEST 0x1
#define NLM_F_DUMP 0x300
#define NLMSG_ERROR 2
#define NLMSG_DONE 3
#define GENL_ID_CTRL 16
#define CTRL_CMD_GETFAMILY 3
#define CTRL_ATTR_FAMILY_ID 1
#define CTRL_ATTR_FAMILY_NAME 2

#define NL80211_CMD_GET_WIPHY 1
#define NL80211_CMD_GET_INTERFACE 5
#define NL80211_CMD_GET_REG 31
#define A_WIPHY 1
#define A_WIPHY_NAME 2
#define A_IFNAME 4
#define A_IFTYPE 5
#define A_WIPHY_BANDS 22
#define A_SUPPORTED_IFTYPES 32
#define A_REG_ALPHA2 33
#define A_REG_RULES 34
#define A_WIPHY_FREQ 38
#define A_INTERFACE_COMBINATIONS 120
#define A_DFS_REGION 146
#define A_SPLIT_WIPHY_DUMP 174
#define A_SELF_MANAGED_REG 216
#define BAND_ATTR_FREQS 1
#define BAND_ATTR_HT_CAPA 4
#define BAND_ATTR_VHT_CAPA 8
#define FREQ_ATTR_FREQ 1
#define FREQ_ATTR_DISABLED 2
#define FREQ_ATTR_NO_IR 3
#define FREQ_ATTR_RADAR 5
#define RULE_FLAGS 1
#define RULE_START 2
#define RULE_END 3
#define RULE_MAXBW 4
#define RULE_EIRP 6
#define COMB_LIMITS 1
#define COMB_MAXNUM 2
#define COMB_BI_MATCH 3
#define COMB_NUM_CHANNELS 4
#define LIMIT_MAX 1
#define LIMIT_TYPES 2

struct sa_nl {
	u16 fam;
	u16 pad;
	u32 pid;
	u32 groups;
};

static u16 rd16(const u8 *p) { return (u16)(p[0] | (p[1] << 8)); }
static u32 rd32(const u8 *p)
{
	return (u32)p[0] | ((u32)p[1] << 8) | ((u32)p[2] << 16) | ((u32)p[3] << 24);
}
static void wr16(u8 *p, u16 v)
{
	p[0] = (u8)v;
	p[1] = (u8)(v >> 8);
}
static void wr32(u8 *p, u32 v)
{
	p[0] = (u8)v;
	p[1] = (u8)(v >> 8);
	p[2] = (u8)(v >> 16);
	p[3] = (u8)(v >> 24);
}

/* ----- constructor de mensajes ----- */
struct mb {
	u8 *b;
	int len;
};
static void mb_init(struct mb *m, u8 *buf, u16 type, u16 flags, u8 cmd, u32 seq)
{
	memset(buf, 0, 20);
	m->b = buf;
	m->len = 20;
	wr16(buf + 4, type);
	wr16(buf + 6, flags);
	wr32(buf + 8, seq);
	buf[16] = cmd;
	buf[17] = 1;
}
static void mb_attr(struct mb *m, u16 type, const void *data, int dlen)
{
	int a = (4 + dlen + 3) & ~3;
	wr16(m->b + m->len, (u16)(4 + dlen));
	wr16(m->b + m->len + 2, type);
	if (dlen)
		memcpy(m->b + m->len + 4, data, (unsigned long)dlen);
	if (a > 4 + dlen)
		memset(m->b + m->len + 4 + dlen, 0, (unsigned long)(a - 4 - dlen));
	m->len += a;
}
static void mb_u32(struct mb *m, u16 type, u32 v)
{
	u8 t[4];
	wr32(t, v);
	mb_attr(m, type, t, 4);
}
static void mb_u16(struct mb *m, u16 type, u16 v)
{
	u8 t[2];
	wr16(t, v);
	mb_attr(m, type, t, 2);
}
static void mb_str(struct mb *m, u16 type, const char *s) { mb_attr(m, type, s, (int)slen(s) + 1); }
static void mb_flag(struct mb *m, u16 type) { mb_attr(m, type, 0, 0); }
static int mb_nest(struct mb *m, u16 type)
{
	int off = m->len;
	wr16(m->b + off, 4);
	wr16(m->b + off + 2, (u16)(type | 0x8000));
	m->len += 4;
	return off;
}
static void mb_end(struct mb *m, int off) { wr16(m->b + off, (u16)(m->len - off)); }
static int mb_fin(struct mb *m)
{
	wr32(m->b, (u32)m->len);
	return m->len;
}

/* ----- iterador de atributos ----- */
struct nla {
	const u8 *d;
	int len;
	u16 type;
};
static int nla_next(const u8 **p, int *rem, struct nla *o)
{
	u32 l, a;
	if (*rem < 4)
		return 0;
	l = rd16(*p);
	if (l < 4 || (int)l > *rem)
		return 0;
	o->d = *p + 4;
	o->len = (int)l - 4;
	o->type = rd16(*p + 2) & 0x3fff;
	a = (l + 3) & ~3u;
	if ((int)a > *rem)
		a = (u32)*rem;
	*p += a;
	*rem -= (int)a;
	return 1;
}

/* ------------------------------------------------------------------ */
/* modelo de datos                                                     */
/* ------------------------------------------------------------------ */
#define MAXPHY 4
#define MAXBAND 4
#define MAXFREQ 96
#define MAXCOMB 6
#define MAXLIM 6
#define MAXREG 6
#define MAXRULE 16
#define MAXIF 8

struct band {
	u8 present, has_ht, has_vht;
	u16 nfreq, ndis, nnoir, nradar;
	u32 ht_capa, vht_capa;
	u16 freq[MAXFREQ];
	u8 fl[MAXFREQ]; /* 1=desactivado 2=no-IR 4=radar */
};
struct limit {
	u32 max, types;
};
struct comb {
	u32 maxnum, nchan;
	u8 nlim, bi_match;
	struct limit lim[MAXLIM];
};
struct phy {
	u8 used, selfreg, ncomb;
	u32 idx, iftypes;
	char name[16];
	struct band b[MAXBAND];
	struct comb c[MAXCOMB];
};
struct rule {
	u32 s, e, bw, eirp, fl;
};
struct reg {
	u8 used, has_phy, nrule, dfs;
	u32 phy;
	char a2[4];
	struct rule r[MAXRULE];
};
struct ifc {
	char name[16];
	u32 type, phy, freq;
};

static struct phy phys[MAXPHY];
static struct reg regs[MAXREG];
static struct ifc ifs[MAXIF];
static int nifs;
static int family_id;

static struct phy *get_phy(u32 idx)
{
	int i;
	for (i = 0; i < MAXPHY; i++)
		if (phys[i].used && phys[i].idx == idx)
			return &phys[i];
	for (i = 0; i < MAXPHY; i++)
		if (!phys[i].used) {
			phys[i].used = 1;
			phys[i].idx = idx;
			return &phys[i];
		}
	return 0;
}
static void copy_str(char *dst, int cap, const u8 *src, int len)
{
	int i;
	for (i = 0; i < len && i < cap - 1 && src[i]; i++)
		dst[i] = (char)src[i];
	dst[i] = 0;
}

/* ----- parseo ----- */
static void parse_freq(struct band *bd, const u8 *at, int len)
{
	struct nla a;
	const u8 *p = at;
	int rem = len;
	u32 freq = 0;
	u8 fl = 0;
	while (nla_next(&p, &rem, &a)) {
		if (a.type == FREQ_ATTR_FREQ && a.len >= 4)
			freq = rd32(a.d);
		else if (a.type == FREQ_ATTR_DISABLED)
			fl |= 1;
		else if (a.type == FREQ_ATTR_NO_IR)
			fl |= 2;
		else if (a.type == FREQ_ATTR_RADAR)
			fl |= 4;
	}
	if (!freq)
		return;
	if (bd->nfreq < MAXFREQ) {
		bd->freq[bd->nfreq] = (u16)freq;
		bd->fl[bd->nfreq] = fl;
	}
	bd->nfreq++;
	if (fl & 1)
		bd->ndis++;
	if (fl & 2)
		bd->nnoir++;
	if (fl & 4)
		bd->nradar++;
}
static void parse_band(struct band *bd, const u8 *at, int len)
{
	struct nla a, f;
	const u8 *p = at, *q;
	int rem = len, rem2;
	bd->present = 1;
	while (nla_next(&p, &rem, &a)) {
		if (a.type == BAND_ATTR_FREQS) {
			q = a.d;
			rem2 = a.len;
			while (nla_next(&q, &rem2, &f))
				parse_freq(bd, f.d, f.len);
		} else if (a.type == BAND_ATTR_HT_CAPA && a.len >= 2) {
			bd->has_ht = 1;
			bd->ht_capa = rd16(a.d);
		} else if (a.type == BAND_ATTR_VHT_CAPA && a.len >= 4) {
			bd->has_vht = 1;
			bd->vht_capa = rd32(a.d);
		}
	}
}
static void parse_combos(struct phy *ph, const u8 *at, int len)
{
	struct nla c, x, l, y, t;
	const u8 *p = at, *q, *r, *s, *u;
	int rem = len, rem2, rem3, rem4, rem5;
	while (nla_next(&p, &rem, &c)) {
		struct comb *cb;
		if (ph->ncomb >= MAXCOMB)
			return;
		cb = &ph->c[ph->ncomb++];
		q = c.d;
		rem2 = c.len;
		while (nla_next(&q, &rem2, &x)) {
			if (x.type == COMB_LIMITS) {
				r = x.d;
				rem3 = x.len;
				while (nla_next(&r, &rem3, &l)) {
					struct limit lm;
					lm.max = 0;
					lm.types = 0;
					s = l.d;
					rem4 = l.len;
					while (nla_next(&s, &rem4, &y)) {
						if (y.type == LIMIT_MAX && y.len >= 4) {
							lm.max = rd32(y.d);
						} else if (y.type == LIMIT_TYPES) {
							u = y.d;
							rem5 = y.len;
							while (nla_next(&u, &rem5, &t))
								if (t.type < 32)
									lm.types |= 1u << t.type;
						}
					}
					if (cb->nlim < MAXLIM)
						cb->lim[cb->nlim++] = lm;
				}
			} else if (x.type == COMB_MAXNUM && x.len >= 4) {
				cb->maxnum = rd32(x.d);
			} else if (x.type == COMB_NUM_CHANNELS && x.len >= 4) {
				cb->nchan = rd32(x.d);
			} else if (x.type == COMB_BI_MATCH) {
				cb->bi_match = 1;
			}
		}
	}
}
static void parse_wiphy(const u8 *at, int len)
{
	struct nla a, b, c;
	const u8 *p = at, *q;
	int rem = len, rem2;
	struct phy *ph;
	u32 idx = 0;
	int have = 0;
	while (nla_next(&p, &rem, &a))
		if (a.type == A_WIPHY && a.len >= 4) {
			idx = rd32(a.d);
			have = 1;
		}
	if (!have)
		return;
	ph = get_phy(idx);
	if (!ph)
		return;
	p = at;
	rem = len;
	while (nla_next(&p, &rem, &a)) {
		if (a.type == A_WIPHY_NAME) {
			copy_str(ph->name, (int)sizeof ph->name, a.d, a.len);
		} else if (a.type == A_WIPHY_BANDS) {
			q = a.d;
			rem2 = a.len;
			while (nla_next(&q, &rem2, &b))
				if (b.type < MAXBAND)
					parse_band(&ph->b[b.type], b.d, b.len);
		} else if (a.type == A_SUPPORTED_IFTYPES) {
			q = a.d;
			rem2 = a.len;
			while (nla_next(&q, &rem2, &c))
				if (c.type < 32)
					ph->iftypes |= 1u << c.type;
		} else if (a.type == A_INTERFACE_COMBINATIONS) {
			parse_combos(ph, a.d, a.len);
		} else if (a.type == A_SELF_MANAGED_REG) {
			ph->selfreg = 1;
		}
	}
}
static void parse_reg(const u8 *at, int len)
{
	struct nla a, r, x;
	const u8 *p = at, *q, *s;
	int rem = len, rem2, rem3, i;
	struct reg *rg = 0;
	for (i = 0; i < MAXREG; i++)
		if (!regs[i].used) {
			rg = &regs[i];
			break;
		}
	if (!rg)
		return;
	rg->used = 1;
	while (nla_next(&p, &rem, &a)) {
		if (a.type == A_WIPHY && a.len >= 4) {
			rg->has_phy = 1;
			rg->phy = rd32(a.d);
		} else if (a.type == A_REG_ALPHA2) {
			copy_str(rg->a2, (int)sizeof rg->a2, a.d, a.len);
		} else if (a.type == A_DFS_REGION && a.len >= 1) {
			rg->dfs = a.d[0];
		} else if (a.type == A_REG_RULES) {
			q = a.d;
			rem2 = a.len;
			while (nla_next(&q, &rem2, &r)) {
				struct rule ru;
				memset(&ru, 0, sizeof ru);
				s = r.d;
				rem3 = r.len;
				while (nla_next(&s, &rem3, &x)) {
					if (x.len < 4)
						continue;
					if (x.type == RULE_FLAGS)
						ru.fl = rd32(x.d);
					else if (x.type == RULE_START)
						ru.s = rd32(x.d);
					else if (x.type == RULE_END)
						ru.e = rd32(x.d);
					else if (x.type == RULE_MAXBW)
						ru.bw = rd32(x.d);
					else if (x.type == RULE_EIRP)
						ru.eirp = rd32(x.d);
				}
				if (rg->nrule < MAXRULE)
					rg->r[rg->nrule++] = ru;
			}
		}
	}
}
static void parse_if(const u8 *at, int len)
{
	struct nla a;
	const u8 *p = at;
	int rem = len;
	struct ifc *f;
	if (nifs >= MAXIF)
		return;
	f = &ifs[nifs++];
	while (nla_next(&p, &rem, &a)) {
		if (a.type == A_IFNAME)
			copy_str(f->name, (int)sizeof f->name, a.d, a.len);
		else if (a.type == A_IFTYPE && a.len >= 4)
			f->type = rd32(a.d);
		else if (a.type == A_WIPHY && a.len >= 4)
			f->phy = rd32(a.d);
		else if (a.type == A_WIPHY_FREQ && a.len >= 4)
			f->freq = rd32(a.d);
	}
}
static void parse_family(const u8 *at, int len)
{
	struct nla a;
	const u8 *p = at;
	int rem = len;
	while (nla_next(&p, &rem, &a))
		if (a.type == CTRL_ATTR_FAMILY_ID && a.len >= 2)
			family_id = rd16(a.d);
}

/* ------------------------------------------------------------------ */
/* transporte                                                          */
/* ------------------------------------------------------------------ */
static u8 sbuf[512] __attribute__((aligned(8)));
static u8 rbuf[32768] __attribute__((aligned(8)));

static int nl_open(void)
{
	struct sa_nl sa;
	struct {
		long s, us;
	} tv;
	long fd, r;
	fd = sys6(SYS_socket, AF_NETLINK, SOCK_RAW | SOCK_CLOEXEC, NETLINK_GENERIC, 0, 0, 0);
	if (fd < 0)
		return (int)fd;
	memset(&sa, 0, sizeof sa);
	sa.fam = AF_NETLINK;
	r = sys6(SYS_bind, fd, (long)&sa, (long)sizeof sa, 0, 0, 0);
	if (r < 0) {
		sys6(SYS_close, fd, 0, 0, 0, 0, 0);
		return (int)r;
	}
	tv.s = 5;
	tv.us = 0;
	sys6(SYS_setsockopt, fd, SOL_SOCKET, SO_RCVTIMEO, (long)&tv, (long)sizeof tv, 0);
	return (int)fd;
}
static long nl_send(int fd, const u8 *b, int n)
{
	struct sa_nl d;
	memset(&d, 0, sizeof d);
	d.fam = AF_NETLINK;
	return sys6(SYS_sendto, fd, (long)b, n, 0, (long)&d, (long)sizeof d);
}

/* Procesa respuestas hasta NLMSG_DONE (volcado) o la primera respuesta.
 * Devuelve 0 si fue bien o un errno negativo. */
static int nl_run(int fd, u16 family, void (*h)(const u8 *, int), int is_dump)
{
	for (;;) {
		long n = sys6(SYS_recvfrom, fd, (long)rbuf, (long)sizeof rbuf, 0, 0, 0);
		const u8 *p = rbuf;
		int rem;
		if (n < 0)
			return (int)n;
		rem = (int)n;
		while (rem >= 16) {
			u32 l = rd32(p), a;
			u16 t = rd16(p + 4);
			if (l < 16 || (int)l > rem)
				return -90; /* mensaje truncado */
			if (t == NLMSG_DONE)
				return 0;
			if (t == NLMSG_ERROR) {
				int e = (l >= 20) ? (int)rd32(p + 16) : -5;
				if (e)
					return e;
			} else if (t == family && l >= 20) {
				h(p + 20, (int)l - 20);
			}
			a = (l + 3) & ~3u;
			if ((int)a > rem)
				a = (u32)rem;
			p += a;
			rem -= (int)a;
		}
		if (!is_dump)
			return 0;
	}
}

static int nl_request(u16 family, u8 cmd, int dump, int split, void (*h)(const u8 *, int))
{
	struct mb m;
	int fd, r, n;
	fd = nl_open();
	if (fd < 0)
		return fd;
	mb_init(&m, sbuf, family, (u16)(dump ? (NLM_F_REQUEST | NLM_F_DUMP) : NLM_F_REQUEST), cmd, 1);
	if (split)
		mb_flag(&m, A_SPLIT_WIPHY_DUMP);
	n = mb_fin(&m);
	if (nl_send(fd, sbuf, n) < 0) {
		r = -1;
	} else {
		r = nl_run(fd, family, h, dump);
	}
	sys6(SYS_close, fd, 0, 0, 0, 0, 0);
	return r;
}
static int resolve_family(const char *name)
{
	struct mb m;
	int fd, r, n;
	fd = nl_open();
	if (fd < 0)
		return fd;
	family_id = 0;
	mb_init(&m, sbuf, GENL_ID_CTRL, NLM_F_REQUEST, CTRL_CMD_GETFAMILY, 1);
	mb_str(&m, CTRL_ATTR_FAMILY_NAME, name);
	n = mb_fin(&m);
	if (nl_send(fd, sbuf, n) < 0)
		r = -1;
	else
		r = nl_run(fd, GENL_ID_CTRL, parse_family, 0);
	sys6(SYS_close, fd, 0, 0, 0, 0, 0);
	if (r < 0)
		return r;
	return family_id ? family_id : -2;
}

/* ------------------------------------------------------------------ */
/* informe                                                             */
/* ------------------------------------------------------------------ */
static const char *const bandname[MAXBAND] = {"2.4 GHz", "5 GHz", "60 GHz", "6 GHz"};
static const char *const iftname[] = {"?",	   "adhoc", "managed",	"ap",	"ap_vlan", "wds",
				      "monitor", "mesh",  "p2p-client", "p2p-go", "p2p-device", "ocb",
				      "nan"};
#define NIFT ((int)(sizeof iftname / sizeof iftname[0]))

static void out_types(u32 mask)
{
	int i, first = 1;
	for (i = 0; i < 32; i++)
		if (mask & (1u << i)) {
			if (!first)
				out_c(',');
			first = 0;
			if (i < NIFT)
				out_s(iftname[i]);
			else
				out_u((u32)i);
		}
}

static int report_5ghz(void)
{
	int i, any = 0, usable_total = 0, total = 0;
	for (i = 0; i < MAXPHY; i++) {
		struct band *bd;
		if (!phys[i].used)
			continue;
		bd = &phys[i].b[1];
		if (bd->present) {
			any = 1;
			total += bd->nfreq;
			usable_total += bd->nfreq - bd->ndis;
		}
	}
	out_s("RESULTADO_5GHZ=");
	if (!any) {
		out_s("NO (el driver no anuncia la banda de 5 GHz)\n");
		return 0;
	}
	if (usable_total == 0) {
		out_s("BLOQUEADA (banda presente, ");
		out_u((u32)total);
		out_s(" canales, todos desactivados)\n");
		return 1;
	}
	out_s("SI (");
	out_u((u32)total);
	out_s(" canales anunciados, ");
	out_u((u32)usable_total);
	out_s(" activos)\n");
	return 1;
}

static void report_phy(struct phy *ph)
{
	int b, i, j, k;
	out_s("\nphy ");
	out_s(ph->name[0] ? ph->name : "?");
	out_s(" (indice ");
	out_u(ph->idx);
	out_s(")");
	if (ph->selfreg)
		out_s(" [regulatorio autogestionado por el driver]");
	out_s("\n  tipos de interfaz: ");
	out_types(ph->iftypes);
	out_c('\n');
	for (b = 0; b < MAXBAND; b++) {
		struct band *bd = &ph->b[b];
		if (!bd->present) {
			if (b <= 1) {
				out_s("  banda ");
				out_s(bandname[b]);
				out_s(": NO ANUNCIADA\n");
			}
			continue;
		}
		out_s("  banda ");
		out_s(bandname[b]);
		out_s(": ");
		out_u(bd->nfreq);
		out_s(" canales (");
		out_u(bd->nfreq - bd->ndis);
		out_s(" activos, ");
		out_u(bd->ndis);
		out_s(" desactivados, ");
		out_u(bd->nnoir);
		out_s(" solo-pasivo, ");
		out_u(bd->nradar);
		out_s(" DFS)  HT=");
		if (bd->has_ht)
			out_x(bd->ht_capa);
		else
			out_s("no");
		out_s(" VHT=");
		if (bd->has_vht)
			out_x(bd->vht_capa);
		else
			out_s("no");
		out_s("\n    ");
		for (i = 0; i < bd->nfreq && i < MAXFREQ; i++) {
			out_u(bd->freq[i]);
			if (bd->fl[i] & 1)
				out_c('d');
			if (bd->fl[i] & 2)
				out_c('p');
			if (bd->fl[i] & 4)
				out_c('r');
			out_c(' ');
		}
		out_c('\n');
	}
	if (ph->ncomb) {
		out_s("  combinaciones de interfaces (concurrencia):\n");
		for (i = 0; i < ph->ncomb; i++) {
			struct comb *cb = &ph->c[i];
			out_s("    ");
			for (j = 0; j < cb->nlim; j++) {
				out_c('{');
				out_types(cb->lim[j].types);
				out_s("}<=");
				out_u(cb->lim[j].max);
				out_c(' ');
			}
			out_s("total<=");
			out_u(cb->maxnum);
			out_s(" canales_distintos<=");
			out_u(cb->nchan);
			out_c('\n');
		}
	}
	for (k = 0; k < MAXREG; k++) {
		struct reg *rg = &regs[k];
		if (!rg->used || !rg->has_phy || rg->phy != ph->idx)
			continue;
		out_s("  regulatorio propio: pais=");
		out_s(rg->a2);
		out_s(" reglas=");
		out_u(rg->nrule);
		out_c('\n');
	}
}

static void report_regs(void)
{
	int k, j;
	for (k = 0; k < MAXREG; k++) {
		struct reg *rg = &regs[k];
		if (!rg->used)
			continue;
		out_s("\nregulatorio ");
		if (rg->has_phy) {
			out_s("del phy ");
			out_u(rg->phy);
		} else {
			out_s("global");
		}
		out_s(": pais=");
		out_s(rg->a2[0] ? rg->a2 : "?");
		out_s(" dfs=");
		out_u(rg->dfs);
		out_c('\n');
		for (j = 0; j < rg->nrule; j++) {
			struct rule *ru = &rg->r[j];
			out_s("    ");
			out_u(ru->s / 1000);
			out_c('-');
			out_u(ru->e / 1000);
			out_s(" MHz bw<=");
			out_u(ru->bw / 1000);
			out_s(" eirp<=");
			out_u(ru->eirp / 100);
			out_s("dBm");
			if (ru->fl & 128)
				out_s(" solo-pasivo");
			if (ru->fl & 16)
				out_s(" DFS");
			if (ru->fl & 1)
				out_s(" sin-OFDM");
			out_c('\n');
		}
	}
}

static void report_ifs(void)
{
	int i;
	if (!nifs)
		return;
	out_s("\ninterfaces:\n");
	for (i = 0; i < nifs; i++) {
		out_s("  ");
		out_s(ifs[i].name[0] ? ifs[i].name : "?");
		out_s(" tipo=");
		out_s(ifs[i].type < (u32)NIFT ? iftname[ifs[i].type] : "?");
		out_s(" phy=");
		out_u(ifs[i].phy);
		if (ifs[i].freq) {
			out_s(" frecuencia_actual=");
			out_u(ifs[i].freq);
			out_s("MHz");
		}
		out_c('\n');
	}
}

static void report_all(void)
{
	int i;
	for (i = 0; i < MAXPHY; i++)
		if (phys[i].used)
			report_phy(&phys[i]);
	report_regs();
	report_ifs();
	out_c('\n');
	report_5ghz();
}

/* ------------------------------------------------------------------ */
/* main                                                                */
/* ------------------------------------------------------------------ */
#ifndef TEST
int main(int argc, char **argv)
{
	int fam, r;
	(void)argc;
	(void)argv;
	out_s("astro-nlband 1 (solo lectura)\n");
	fam = resolve_family("nl80211");
	if (fam < 0) {
		out_s("ERROR: no se pudo resolver la familia nl80211 (codigo ");
		out_i(fam);
		out_s(")\n");
		return 2;
	}
	out_s("familia nl80211 id=");
	out_u((u32)fam);
	out_c('\n');
	r = nl_request((u16)fam, NL80211_CMD_GET_WIPHY, 1, 1, parse_wiphy);
	if (r < 0) {
		out_s("ERROR: volcado de phy fallo (codigo ");
		out_i(r);
		out_s(")\n");
	}
	r = nl_request((u16)fam, NL80211_CMD_GET_REG, 1, 0, parse_reg);
	if (r < 0) {
		out_s("AVISO: no se pudo leer el dominio regulatorio (codigo ");
		out_i(r);
		out_s(")\n");
	}
	r = nl_request((u16)fam, NL80211_CMD_GET_INTERFACE, 1, 0, parse_if);
	(void)r;
	report_all();
	return 0;
}
#else
/* ------------------------- pruebas (solo x86_64) ------------------------- */
static int fails;
static void check(const char *what, long got, long want)
{
	out_s(got == want ? "  ok   " : "  FALLA ");
	out_s(what);
	out_s(" = ");
	out_i((int)got);
	if (got != want) {
		out_s(" (esperado ");
		out_i((int)want);
		out_c(')');
		fails++;
	}
	out_c('\n');
}
static u8 tbuf[4096] __attribute__((aligned(8)));

static void feed_chan(u32 phy, u16 band, u32 freq, int fl)
{
	struct mb m;
	int bn, fn, cn, one;
	mb_init(&m, tbuf, 0x20, 0x2, 3, 7);
	mb_u32(&m, A_WIPHY, phy);
	bn = mb_nest(&m, A_WIPHY_BANDS);
	cn = mb_nest(&m, band);
	fn = mb_nest(&m, BAND_ATTR_FREQS);
	one = mb_nest(&m, 0);
	mb_u32(&m, FREQ_ATTR_FREQ, freq);
	if (fl & 1)
		mb_flag(&m, FREQ_ATTR_DISABLED);
	if (fl & 2)
		mb_flag(&m, FREQ_ATTR_NO_IR);
	if (fl & 4)
		mb_flag(&m, FREQ_ATTR_RADAR);
	mb_u32(&m, 6, 2000);
	mb_end(&m, one);
	mb_end(&m, fn);
	mb_end(&m, cn);
	mb_end(&m, bn);
	mb_fin(&m);
	parse_wiphy(tbuf + 20, m.len - 20);
}

int main(int argc, char **argv)
{
	struct mb m;
	int bn, cn, n1, n2, i;
	u32 f;
	(void)argc;
	(void)argv;

	out_s("== prueba 1: familia 'nlctrl' en el kernel real\n");
	check("resolve nlctrl", resolve_family("nlctrl"), GENL_ID_CTRL);
	out_s("== prueba 2: familia inexistente\n");
	check("resolve familia inexistente (-2 = ENOENT)", resolve_family("zz_no_existe"), -2);

	out_s("== prueba 3: mensajes sinteticos tipo volcado partido\n");
	/* mensaje 1: nombre, tipos, autogestionado */
	mb_init(&m, tbuf, 0x20, 0x2, 3, 7);
	mb_u32(&m, A_WIPHY, 0);
	mb_str(&m, A_WIPHY_NAME, "phy0");
	n1 = mb_nest(&m, A_SUPPORTED_IFTYPES);
	mb_flag(&m, 2);
	mb_flag(&m, 3);
	mb_flag(&m, 8);
	mb_flag(&m, 9);
	mb_flag(&m, 10);
	mb_end(&m, n1);
	mb_flag(&m, A_SELF_MANAGED_REG);
	mb_fin(&m);
	parse_wiphy(tbuf + 20, m.len - 20);
	/* mensaje 2: cabecera de la banda 2.4 con HT */
	mb_init(&m, tbuf, 0x20, 0x2, 3, 7);
	mb_u32(&m, A_WIPHY, 0);
	bn = mb_nest(&m, A_WIPHY_BANDS);
	cn = mb_nest(&m, 0);
	mb_u16(&m, BAND_ATTR_HT_CAPA, 0x19ef);
	mb_end(&m, cn);
	mb_end(&m, bn);
	mb_fin(&m);
	parse_wiphy(tbuf + 20, m.len - 20);
	/* canales 2.4: 1..13 activos, 14 desactivado */
	for (i = 0, f = 2412; i < 13; i++, f += 5)
		feed_chan(0, 0, f, 0);
	feed_chan(0, 0, 2484, 1);
	/* banda 5: cabecera con HT+VHT */
	mb_init(&m, tbuf, 0x20, 0x2, 3, 7);
	mb_u32(&m, A_WIPHY, 0);
	bn = mb_nest(&m, A_WIPHY_BANDS);
	cn = mb_nest(&m, 1);
	mb_u16(&m, BAND_ATTR_HT_CAPA, 0x19ef);
	mb_u32(&m, BAND_ATTR_VHT_CAPA, 0x339071b2u);
	mb_end(&m, cn);
	mb_end(&m, bn);
	mb_fin(&m);
	parse_wiphy(tbuf + 20, m.len - 20);
	for (f = 5180; f <= 5240; f += 20)
		feed_chan(0, 1, f, 2);
	for (f = 5260; f <= 5320; f += 20)
		feed_chan(0, 1, f, 2 | 4);
	for (f = 5500; f <= 5700; f += 20)
		feed_chan(0, 1, f, 4);
	feed_chan(0, 1, 5720, 1);
	for (f = 5745; f <= 5825; f += 20)
		feed_chan(0, 1, f, 0);
	/* combinaciones */
	mb_init(&m, tbuf, 0x20, 0x2, 3, 7);
	mb_u32(&m, A_WIPHY, 0);
	n1 = mb_nest(&m, A_INTERFACE_COMBINATIONS);
	cn = mb_nest(&m, 1);
	bn = mb_nest(&m, COMB_LIMITS);
	n2 = mb_nest(&m, 1);
	mb_u32(&m, LIMIT_MAX, 2);
	{
		int t = mb_nest(&m, LIMIT_TYPES);
		mb_flag(&m, 2);
		mb_flag(&m, 8);
		mb_end(&m, t);
	}
	mb_end(&m, n2);
	n2 = mb_nest(&m, 2);
	mb_u32(&m, LIMIT_MAX, 1);
	{
		int t = mb_nest(&m, LIMIT_TYPES);
		mb_flag(&m, 3);
		mb_end(&m, t);
	}
	mb_end(&m, n2);
	mb_end(&m, bn);
	mb_u32(&m, COMB_MAXNUM, 3);
	mb_u32(&m, COMB_NUM_CHANNELS, 2);
	mb_end(&m, cn);
	mb_end(&m, n1);
	mb_fin(&m);
	parse_wiphy(tbuf + 20, m.len - 20);

	check("phys[0].name[0]=='p'", phys[0].name[0] == 'p', 1);
	check("phys[0].selfreg", phys[0].selfreg, 1);
	check("iftypes (2,3,8,9,10)", (long)phys[0].iftypes, (long)((1u << 2) | (1u << 3) | (1u << 8) | (1u << 9) | (1u << 10)));
	check("2.4 present", phys[0].b[0].present, 1);
	check("2.4 nfreq", phys[0].b[0].nfreq, 14);
	check("2.4 ndis", phys[0].b[0].ndis, 1);
	check("2.4 ht", (long)phys[0].b[0].ht_capa, 0x19ef);
	check("2.4 has_vht", phys[0].b[0].has_vht, 0);
	check("5 present", phys[0].b[1].present, 1);
	check("5 nfreq", phys[0].b[1].nfreq, 4 + 4 + 11 + 1 + 5);
	check("5 ndis", phys[0].b[1].ndis, 1);
	check("5 nnoir", phys[0].b[1].nnoir, 8);
	check("5 nradar", phys[0].b[1].nradar, 4 + 11);
	check("5 vht", (long)phys[0].b[1].vht_capa, (long)0x339071b2u);
	check("5 freq[0]", phys[0].b[1].freq[0], 5180);
	check("5 freq[last]", phys[0].b[1].freq[phys[0].b[1].nfreq - 1], 5825);
	check("ncomb", phys[0].ncomb, 1);
	check("comb nlim", phys[0].c[0].nlim, 2);
	check("comb lim0 max", (long)phys[0].c[0].lim[0].max, 2);
	check("comb lim0 types (managed|p2p-client)", (long)phys[0].c[0].lim[0].types, (long)((1u << 2) | (1u << 8)));
	check("comb lim1 types (ap)", (long)phys[0].c[0].lim[1].types, (long)(1u << 3));
	check("comb maxnum", (long)phys[0].c[0].maxnum, 3);
	check("comb nchan", (long)phys[0].c[0].nchan, 2);

	/* regulatorio */
	mb_init(&m, tbuf, 0x20, 0x2, 31, 7);
	mb_str(&m, A_REG_ALPHA2, "CO");
	{
		u8 d = 1;
		mb_attr(&m, A_DFS_REGION, &d, 1);
	}
	n1 = mb_nest(&m, A_REG_RULES);
	cn = mb_nest(&m, 0);
	mb_u32(&m, RULE_FLAGS, 0);
	mb_u32(&m, RULE_START, 2402000);
	mb_u32(&m, RULE_END, 2472000);
	mb_u32(&m, RULE_MAXBW, 40000);
	mb_u32(&m, RULE_EIRP, 3000);
	mb_end(&m, cn);
	cn = mb_nest(&m, 1);
	mb_u32(&m, RULE_FLAGS, 16);
	mb_u32(&m, RULE_START, 5250000);
	mb_u32(&m, RULE_END, 5330000);
	mb_u32(&m, RULE_MAXBW, 80000);
	mb_u32(&m, RULE_EIRP, 2300);
	mb_end(&m, cn);
	mb_end(&m, n1);
	mb_fin(&m);
	parse_reg(tbuf + 20, m.len - 20);
	check("reg a2[0]=='C'", regs[0].a2[0] == 'C', 1);
	check("reg nrule", regs[0].nrule, 2);
	check("reg r1 start", (long)regs[0].r[1].s, 5250000);
	check("reg dfs", regs[0].dfs, 1);

	/* interfaz */
	mb_init(&m, tbuf, 0x20, 0x2, 5, 7);
	mb_u32(&m, A_WIPHY, 0);
	mb_str(&m, A_IFNAME, "wlan0");
	mb_u32(&m, A_IFTYPE, 2);
	mb_u32(&m, A_WIPHY_FREQ, 2437);
	mb_fin(&m);
	parse_if(tbuf + 20, m.len - 20);
	check("if freq", (long)ifs[0].freq, 2437);

	out_s("== informe de ejemplo (formato real)\n");
	report_all();
	out_s(fails ? "\nPRUEBAS: HAY FALLAS\n" : "\nPRUEBAS: TODO OK\n");
	return fails ? 1 : 0;
}
#endif

/* ------------------------------------------------------------------ */
__attribute__((used, noreturn)) void c_start(long *sp);
void c_start(long *sp)
{
	int argc = (int)sp[0];
	char **argv = (char **)(sp + 1);
	int r = main(argc, argv);
	out_flush();
	sys6(SYS_exit_group, r, 0, 0, 0, 0, 0);
	for (;;) {
	}
}
