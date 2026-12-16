# Out-of-tree build: make SYSDIR=/path/to/src/sys
.PATH: ${.CURDIR}
KMOD=	vtgpufb
SRCS=	vtgpufb.c bus_if.h device_if.h fb_if.h virtio_if.h virtio_bus_if.h

.include <bsd.kmod.mk>
