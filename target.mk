ENGINE=uplatex
MAIN=$(shell basename $$PWD).tex
DEPENDS=Makefile target.mk
TEXFOT=texfot --tee=/dev/null
# DEPENDS=Makefile target.mk main.bib fine-doi-isbn_new.bst
#BATCHMODE=-interaction batchmode -file-line-error
#BATCHMODE= -file-line-error
#POSTCMD=sh -c "pdfcrop -m 5 \$$0 \$$0"
# NOBIB="YES"
#PDFLTEX=platex
#PDFLTEX=lualatex
#LATEXOPTION=--cnf-line=max_strings=750000
LATEXOPTION=--shell-escape --cnf-line=max_strings=75000000 --cnf-line=hash_extra=10000000
RESAVE_SUFFIX="-Corr1"
KEEP_FILES=$(basename $(MAIN))-NOTES
NOBIB=YES


