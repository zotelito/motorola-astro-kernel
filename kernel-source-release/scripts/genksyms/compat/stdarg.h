/*
 * genksyms-only replacement for the compiler's <stdarg.h>.
 *
 * This header is put on the include path ONLY when a source file is
 * preprocessed for genksyms (see cmd_gensymtypes_c in scripts/Makefile.build).
 * The real compiler invocation never sees it, so the generated code is
 * exactly the same as without it.
 *
 * Why it exists
 * -------------
 * genksyms (4.9) does not know __builtin_va_list. How "va_list" ends up in
 * its symbol table depends on the ORDER of the two typedefs in the
 * compiler's <stdarg.h>:
 *
 *   GCC and Clang <= 17 : typedef __builtin_va_list va_list;       (first)
 *                         typedef __builtin_va_list __gnuc_va_list; (last)
 *   Clang >= 18         : typedef __builtin_va_list __gnuc_va_list; (first)
 *                         typedef __builtin_va_list va_list;       (last)
 *
 * With the Clang >= 18 order the CRC of every exported function taking a
 * va_list (vsnprintf, vscnprintf, vsprintf, vprintk, seq_vprintf, ...) is
 * different, so vendor modules built with an older compiler (the stock
 * Motorola kernel uses Clang 10) are refused with
 * "disagrees about version of symbol vsnprintf".
 *
 * This file reproduces the older order. Nothing else is changed.
 */
#ifndef _GENKSYMS_COMPAT_STDARG_H
#define _GENKSYMS_COMPAT_STDARG_H

typedef __builtin_va_list va_list;

#define va_start(ap, param)	__builtin_va_start(ap, param)
#define va_end(ap)		__builtin_va_end(ap)
#define va_arg(ap, type)	__builtin_va_arg(ap, type)
#define __va_copy(d, s)		__builtin_va_copy(d, s)
#define va_copy(dest, src)	__builtin_va_copy(dest, src)

#ifndef __GNUC_VA_LIST
#define __GNUC_VA_LIST 1
typedef __builtin_va_list __gnuc_va_list;
#endif

#endif /* _GENKSYMS_COMPAT_STDARG_H */
