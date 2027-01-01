PORTNAME=	smart
DISTVERSION=	26.12
CATEGORIES=	textproc benchmarks
MASTER_SITES=	https://github.com/rurban/smart/releases/download/${DISTVERSION}/
PKGNAMESUFFIX=	-strmatch
DISTNAME=	${PORTNAME}-${DISTVERSION}-clean

MAINTAINER=	reini.urban@gmail.com
COMMENT=	String matching algorithms research tool
WWW=		https://github.com/rurban/smart

LICENSE=	GPLv3+
LICENSE_FILE=	${WRKSRC}/LICENSE

USES=		gmake perl5 tar:xz
USE_PERL5=	build

MAKEFILE=	GNUmakefile
# MACHINE and TARGET: the GNUmakefile compares them with uname, which
# says amd64 and freebsd, and would cross-compile
MAKE_ARGS=	CC="${CC}" \
		CFLAGS="${CFLAGS}" \
		LDFLAGS="${LDFLAGS}" \
		MACHINE=${ARCH:S/amd64/x86_64/} \
		NATIVE=0 \
		PREFIX=${PREFIX} \
		TARGET=freebsd
ALL_TARGET=	all data/.textgen-stamp

WRKSRC=		${WRKDIR}/${PORTNAME}-${DISTVERSION}

SMART_TESTS=	bf bm hor kmp bmh2 musl1 tbm so ssm qf33 fndm twfr3

post-install:
	${STRIP_CMD} ${STAGEDIR}${PREFIX}/bin/smart* \
		${STAGEDIR}${PREFIX}/libexec/smart/*

do-test:
.for t in ${SMART_TESTS}
	cd ${WRKSRC} && SMART_BINDIR=bin SMART_DATADIR=. ./test ${t} -nv
.endfor

.include <bsd.port.mk>
