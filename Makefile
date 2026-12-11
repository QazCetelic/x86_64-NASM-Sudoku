# -N merges the load segments, which saves over a KiB of file padding.

.PHONY: build run test test_5k dbg

build: sudoku

sudoku: sudoku.asm
	nasm -felf64 $<
	ld -s -static -N -o $@ sudoku.o

run: sudoku
	./sudoku < example_sudoku.txt

test: sudoku
	./sudoku < example_sudoku.txt | grep -qPz "^483921657\n967345821\n251876493\n548132976\n729564138\n136798245\n372689514\n814253769\n695417382\n"

test_5k: sudoku
	./sudoku < unsolved/5000.txt | python3 validator.py

dbg: sudoku.asm
	nasm -felf64 -gdwarf $<
	ld -s -static -N -o sudoku sudoku.o
	gdb ./sudoku
