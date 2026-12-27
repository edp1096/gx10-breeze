KDIR ?= /lib/modules/$(shell uname -r)/build
.PHONY: all test test-userspace deb
all:
	$(MAKE) -C watcher all
	$(MAKE) -C $(KDIR) M=$(CURDIR)/kernel W=1 modules
	$(MAKE) -C $(KDIR) M=$(CURDIR)/tools W=1 modules
test: all test-userspace
test-userspace:
	$(MAKE) -C watcher all
	$(MAKE) -C watcher test
	bash tools/test-input.sh
	bash -n gx10-breeze
	bash -n tools/pulse.sh
deb: test
	bash packaging/build.sh
