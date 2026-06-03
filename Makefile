#VERSION 5.0 — unified pdflatex/uplatex + pgfplots SVG + cross-platform
SHELL=bash

# ===== Build engine =====
# Override in target.mk: ENGINE=uplatex for uplatex+dvipdfmx pipeline
ENGINE ?= pdflatex

# ===== OS-dependent tools (Homebrew coreutils required on macOS) =====
UNAME=$(shell uname)

ifeq ($(UNAME),Darwin)
REALPATH=grealpath
REALPATHSTRIP=grealpath --strip
MD5SUM=gmd5sum
DATE=gdate
SED_INPLACE=sed -i ''
else
REALPATH=realpath
REALPATHSTRIP=realpath --strip
MD5SUM=md5sum
DATE=date
SED_INPLACE=sed -i
endif

TOUCH_OPTION= -t "$$($(DATE) -d "+1 second" +'%y%m%d%H%M.%S')"

# ===== Common settings =====
IGNORE_EXT=bbl|aux|out|lof|lot|toc|nav|cfg|fd|def|fmt|cnf|cut|gnuplot|table|xml|spl|xmpi
BBL0=
POSTCMD=echo
BATCHMODE=
LATEXOPTION=
STDOUT=

TEXFOT=texfot
TEXFOT_OPTS=
PRECOMMAND=$(TEXFOT) $(TEXFOT_OPTS)
BIBTEX=bibtex

MD5SUM_GEN_OPT=-t
MD5SUM_CHECK_OPT=-c --quiet

FILES=.files
FILES_cache=.files-cache
DEPS=.deps

include target.mk

# ===== Engine-specific tools (after target.mk so ENGINE override takes effect) =====
ifeq ($(ENGINE),uplatex)
PDFLTEX=uplatex
PDFLTEX_FLAGS=--recorder $(LATEXOPTION)
DVIPDF=dvipdfmx
DVIPDFOPS=
else
PDFLTEX=pdflatex
PDFLTEX_FLAGS=$(BATCHMODE) -recorder $(LATEXOPTION)
endif

# ===== Derived paths =====
TARGET=$(subst .tex,.pdf,$(MAIN))
BASE=$(basename $(MAIN))
AUX=$(subst .tex,.aux,$(MAIN))
BIB=$(subst .tex,.bbl,$(MAIN))
LOG=$(subst .tex,.log,$(MAIN))
FLS=$(subst .tex,.fls,$(MAIN))

DRAFT_NAME=$(subst .tex,-draft,$(MAIN))
DRAFT_TARGET=$(DRAFT_NAME).pdf
DRAFT_BIB=$(DRAFT_NAME).bbl
DRAFT_LOG=$(DRAFT_NAME).log
DRAFT_FLS=$(DRAFT_NAME).fls

# uplatex uses .dvi intermediate
ifeq ($(ENGINE),uplatex)
TARGET_PRE=$(subst .tex,.dvi,$(MAIN))
DRAFT_TARGET_PRE=$(DRAFT_NAME).dvi
endif

SVG_OUTPUT_DIR ?= .

ifdef NOBIB
  BIBRUN=
else
  BIBRUN=$(BIB)
endif

# ===== QUIET & page info =====
# Default to quiet compile output; run `make QUIET=` to show logs.
QUIET ?= 1
SHOW_PAGES ?= 1

ifdef QUIET
  STDOUT=> /dev/null
  TEXFOT_OPTS=--quiet
  DVIPDFOPS=-q
endif

PAGEINFO_CMD=if [ -n "$(QUIET)" ] && [ "$(SHOW_PAGES)" = "1" ] && [ -f "$(LOG)" ]; then \
	sed -n '/Output written on/{s/.*(\([0-9][0-9]*\) page.*/Pages: \1/p;q;}' "$(LOG)"; \
fi
DRAFT_PAGEINFO_CMD=if [ -n "$(QUIET)" ] && [ "$(SHOW_PAGES)" = "1" ] && [ -f "$(DRAFT_LOG)" ]; then \
	sed -n '/Output written on/{s/.*(\([0-9][0-9]*\) page.*/Pages: \1/p;q;}' "$(DRAFT_LOG)"; \
fi

# ===== Primary goals =====
all: pdf

ifdef GENERATE_SVG
all: svg
endif

pdf: $(TARGET)
draft: $(DRAFT_TARGET)
draft_pdf: draft
bib: $(BIBRUN) $(BBL0)

-include $(DEPS)

log:
	$(MAKE) QUIET= pdf


# ===== Build rules (engine-specific) =====
ifeq ($(ENGINE),uplatex)

$(TARGET): $(TARGET_PRE)
	$(DVIPDF) $(DVIPDFOPS) $(TARGET_PRE)
	$(POSTCMD) $(TARGET)

$(DRAFT_TARGET): $(DRAFT_TARGET_PRE)
	$(DVIPDF) $(DVIPDFOPS) $(DRAFT_TARGET_PRE)
	$(POSTCMD) $(DRAFT_TARGET)

$(TARGET_PRE): $(MAIN) $(FORCE)
	@[[ -f $(FLS) ]] || touch -m ${FILES} && touch -a $(FLS) ; \
	cp -p $(FLS) .tmp.$(FLS); \
	auxs=`grep --color=never -E "^OUTPUT.+\.aux$$" $(FLS) | cut -b 8-` ; \
	touch -a $(FLS).md5 ; \
	[[ -z $$auxs ]] || ( touch -a $$auxs && $(MD5SUM) $(MD5SUM_GEN_OPT) $$auxs > $(FLS).md5 )
	$(PRECOMMAND) $(PDFLTEX) $(PDFLTEX_FLAGS) $(MAIN) $(STDOUT)
	@$(MD5SUM) $(MD5SUM_CHECK_OPT) $(FLS).md5 || touch $(TOUCH_OPTION) $(FILES)
	@$(PAGEINFO_CMD)
	-@diff -q $(FLS) .tmp.$(FLS) > /dev/null ; \
	if [ $$? -eq 0 ]; then \
		touch -r .tmp.$(FLS) $(FLS) ;\
	else \
		touch $(TOUCH_OPTION) $(FILES) ; \
	fi
	-@rm -f .tmp.$(FLS)

$(DRAFT_TARGET_PRE): $(MAIN) $(FORCE)
	@[[ -f $(DRAFT_FLS) ]] || touch -m ${FILES} && touch -a $(DRAFT_FLS) ; \
	cp -p $(DRAFT_FLS) .tmp.$(DRAFT_FLS); \
	auxs=`grep --color=never -E "^OUTPUT.+\.aux$$" $(DRAFT_FLS) | cut -b 8-` ; \
	touch -a $(DRAFT_FLS).md5 ; \
	[[ -z $$auxs ]] || ( touch -a $$auxs && $(MD5SUM) $(MD5SUM_GEN_OPT) $$auxs > $(DRAFT_FLS).md5 )
	ln -sf $(BIB) $(DRAFT_BIB)
	$(PRECOMMAND) $(PDFLTEX) -jobname=$(DRAFT_NAME) $(PDFLTEX_FLAGS) "\def\classopts{,draft}\input{$(MAIN)}" $(STDOUT)
	@$(MD5SUM) $(MD5SUM_CHECK_OPT) $(DRAFT_FLS).md5 || touch $(TOUCH_OPTION) $(FILES)
	@$(DRAFT_PAGEINFO_CMD)
	-@diff -q $(DRAFT_FLS) .tmp.$(DRAFT_FLS) > /dev/null ; \
	if [ $$? -eq 0 ]; then \
		touch -r .tmp.$(DRAFT_FLS) $(DRAFT_FLS) ;\
	else \
		touch $(TOUCH_OPTION) $(FILES) ; \
	fi
	-@rm -f .tmp.$(DRAFT_FLS)

else
# ENGINE == pdflatex

$(TARGET): $(MAIN) $(FORCE)
	@[[ -f $(FLS) ]] || touch -m ${FILES} && touch -a $(FLS) ; \
	cp -p $(FLS) .tmp.$(FLS); \
	auxs=`grep --color=never -E "^OUTPUT.+\.aux$$" $(FLS) | cut -b 8-` ; \
	touch -a $(FLS).md5 ; \
	[[ -z $$auxs ]] || ( touch -a $$auxs && $(MD5SUM) $(MD5SUM_GEN_OPT) $$auxs > $(FLS).md5 )
	$(PRECOMMAND) $(PDFLTEX) $(PDFLTEX_FLAGS) $(MAIN) $(STDOUT) && \
	$(POSTCMD) $(TARGET) && \
	$(MD5SUM) $(MD5SUM_CHECK_OPT) $(FLS).md5 || touch $(TOUCH_OPTION) $(FILES)
	@$(PAGEINFO_CMD)
	-@diff -q $(FLS) .tmp.$(FLS) > /dev/null ; \
	if [ $$? -eq 0 ]; then \
		touch -r .tmp.$(FLS) $(FLS) ;\
	else \
		touch $(TOUCH_OPTION) $(FILES) ; \
	fi
	-@rm -f .tmp.$(FLS)

$(DRAFT_TARGET): $(MAIN) $(FORCE)
	@[[ -f $(DRAFT_FLS) ]] || touch -m ${FILES} && touch -a $(DRAFT_FLS) ; \
	cp -p $(DRAFT_FLS) .tmp.$(DRAFT_FLS); \
	auxs=`grep --color=never -E "^OUTPUT.+\.aux$$" $(DRAFT_FLS) | cut -b 8-` ; \
	touch -a $(DRAFT_FLS).md5 ; \
	[[ -z $$auxs ]] || ( touch -a $$auxs && $(MD5SUM) $(MD5SUM_GEN_OPT) $$auxs > $(DRAFT_FLS).md5 )
	ln -sf $(BIB) $(DRAFT_BIB)
	$(PRECOMMAND) $(PDFLTEX) -jobname=$(DRAFT_NAME) $(PDFLTEX_FLAGS) "\def\classopts{,draft}\input{$(MAIN)}" $(STDOUT) && \
	${POSTCMD} $(DRAFT_TARGET) && \
	$(MD5SUM) $(MD5SUM_CHECK_OPT) $(DRAFT_FLS).md5 || touch $(TOUCH_OPTION) $(FILES)
	@$(DRAFT_PAGEINFO_CMD)
	-@diff -q $(DRAFT_FLS) .tmp.$(DRAFT_FLS) > /dev/null ; \
	if [ $$? -eq 0 ]; then \
		touch -r .tmp.$(DRAFT_FLS) $(DRAFT_FLS) ;\
	else \
		touch $(TOUCH_OPTION) $(FILES) ; \
	fi
	-@rm -f .tmp.$(DRAFT_FLS)

endif


# ===== SVG (pgfplots/tikz) =====
SVG_TARGET=$(SVG_OUTPUT_DIR)/$(BASE).svg

svg: $(SVG_TARGET)

$(SVG_TARGET): $(TARGET)
	@command -v pdftocairo >/dev/null 2>&1 || { echo "pdftocairo が見つかりません。poppler-utils をインストールしてください。" >&2; exit 1; }
	@mkdir -p $(SVG_OUTPUT_DIR)
	@rm -f $@
	pdftocairo -svg $(TARGET) $@
	@$(SED_INPLACE) '0,/<svg\b[^>]*>/{s|\(<svg\b[^>]*>\)|\1<rect width="100%" height="100%" fill="white"/>|}' $@


# ===== Bibliography =====
%.bbl: %.aux $(FORCE)
	-$(BIBTEX) $(basename $<)
	if [ -x ./bblreplace.py ] ; then \
		./bblreplace.py $@ $(BBLOPTS); \
	fi
	touch $(TOUCH_OPTION) $(FILES)


# ===== Bootstrap .fls =====
%.fls: %.tex
	-$(TEXFOT) $(PDFLTEX) -interaction=nonstopmode -file-line-error -recorder $<
	-rm -f $(FLS).md5
	touch $(TOUCH_OPTION) $(FILES)


# ===== Dependency tracking =====
$(FILES): $(FLS) $(FORCE)
	@awk -F' ' '!/INPUT extractbb .+/ && !/.+\.(${IGNORE_EXT})$$/ && /^INPUT .*/ {print $$2}' $(BASE).fls | awk '{gsub(/-tiff-converted-to\.png$$/, ".tiff"); gsub(/-eps-converted-to\.pdf$$/, ".eps"); print}' | sort -u \
	| xargs -n1 $(REALPATHSTRIP) 2> /dev/null \
	| sort -u \
	| sed -E -n -e"s#^`$(REALPATHSTRIP) $${PWD}`/##p" \
	> $(FILES)
	@echo $(DEPENDS) | xargs -n1 >> $(FILES)
	@mv $(FILES) .tmp
	@sort -u .tmp > $(FILES)
	@rm -f .tmp

$(FILES_cache): $(FILES)
	-@rm -rf $(FILES_cache)
	-@touch -m $(FILES_cache)
	-for f in `cat $(FILES)`; do d=`dirname $$f`; g=`basename $$f .png`.pdf; if [ -f $$d/$$g ]; then echo $$d/$$g >> $(FILES_cache); echo $$d/$$g; fi; done
	-for f in `cat $(FILES)`; do d=`dirname $$f`; g=`basename $$f .pdf`.png; if [ -f $$d/$$g ]; then echo $$d/$$g >> $(FILES_cache); echo $$d/$$g; fi; done
	-@rm -f .tmp

$(DEPS): $(FILES)
	-@rm -f .tmp
	@touch -a .tmp
ifeq ($(ENGINE),uplatex)
	@echo "$(TARGET_PRE): \\" > .tmp
	@cat $(FILES) | sed "s/^/	/g" | sed "s/$$/\\\\/g" >> .tmp
	@echo "	${FILES}" >> .tmp
	@echo "" >> .tmp
	@echo "$(DRAFT_TARGET_PRE): \\" >> .tmp
	@cat $(FILES) | sed "s/^/	/g" | sed "s/$$/\\\\/g" >> .tmp
	@echo "	${FILES}" >> .tmp
else
	@echo "$(TARGET): \\" > .tmp
	@cat $(FILES) | sed "s/^/	/g" | sed "s/$$/\\\\/g" >> .tmp
	@echo "	${FILES}" >> .tmp
	@echo "" >> .tmp
	@echo "$(DRAFT_TARGET): \\" >> .tmp
	@cat $(FILES) | sed "s/^/	/g" | sed "s/$$/\\\\/g" >> .tmp
	@echo "	${FILES}" >> .tmp
endif
	@if [ -f $@ ]; then \
		diff -q $@ .tmp > /dev/null ; \
		if [ ! $$? -eq 0 ]; then cp -p .tmp $@ ; fi \
	else \
		cp .tmp $@ ; \
	fi
	-@rm -f .tmp


# ===== Archive =====
ARC_CMMAND=zip -r
ARCHIVE=$(subst .tex,.zip,$(MAIN))
ARCHIVE_clean=$(subst .tex,-clean.zip,$(MAIN))

zip: $(ARCHIVE)
clean_zip: $(ARCHIVE_clean)

$(BASE).zip: zip

$(ARCHIVE): $(FILES) $(TARGET)
	rm -Rf $(BASE)
	mkdir -p $(BASE)
	rm -f $(ARCHIVE)
	touch -a $(FILES) $(FILES_cache)
	cd $(BASE) && \
	for d in `cat ../$(FILES) | xargs -n1 dirname | sort -u`; do mkdir -p $$d; done; \
	for f in `cat ../$(FILES)`; do ln -sf `$(REALPATH) ../$$f` $$f; done; \
	for f in `cat ../$(FILES_cache)`; do ln -sf `$(REALPATH) ../$$f` $$f; done
	$(ARC_CMMAND) $@ $(BASE)
	rm -Rf $(BASE)

$(ARCHIVE_clean): $(FILES) $(TARGET)
	rm -Rf $(BASE)
	mkdir -p $(BASE)
	rm -f $(ARCHIVE_clean)
	cd $(BASE) && \
	for d in `cat ../$(FILES) | xargs -n1 dirname | sort -u`; do mkdir -p $$d; done; \
	for f in `cat ../$(FILES)`; do ln -sf `$(REALPATH) ../$$f` $$f; done
	$(ARC_CMMAND) $@ $(BASE)
	rm -Rf $(BASE)


# ===== Clean =====
clean-aux:
	-rm -f */*.aux *.aux *.fls .files .deps

clean:
	-rm -f */*.aux *.nav *.aux *.log *.lot *.lof *.toc *.bbl *.dvi *.fls *.fls.md5 *.blg *.out *.snm *.idx *.pgf-plot.gnuplot *.pgf-plot.table

distclean: clean
	-rm -f $(FILES) $(DEPS) $(FILES_cache) $(FLS) $(TARGET)
ifdef GENERATE_SVG
	-rm -f $(SVG_TARGET)
endif


# ===== Diagnostics =====
check: $(LOG)
	-@grep Warning $(LOG)

draft_check: $(DRAFT_LOG)
	-@grep Warning $(DRAFT_LOG)

force:

.PHONY: all pdf force draft draft_pdf bib log svg \
        zip clean_zip \
        clean clean-aux distclean \
        check draft_check

