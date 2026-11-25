# -N merges the load segments, which saves about 1.1 KiB of file padding.

run:
	nasm -felf64 sudoku.asm
	ld.gold -s -static -N -o sudoku sudoku.o
	cat ./example_sudoku.txt | ./sudoku

test:
	nasm -felf64 sudoku.asm
	ld.gold -s -static -N -o sudoku sudoku.o
	cat ./example_sudoku.txt | ./sudoku | grep -qPz "^483921657\n967345821\n251876493\n548132976\n729564138\n136798245\n372689514\n814253769\n695417382\n"

test_5k:
	nasm -felf64 sudoku.asm
	ld.gold -s -static -N -o sudoku sudoku.o
	cat ./unsolved/5000.txt | ./sudoku | python3 validator.py

build:
	nasm -felf64 sudoku.asm
	ld.gold -s -static -N -o sudoku sudoku.o

dbg:
	nasm -felf64 -gdwarf sudoku.asm
	ld -static -N -o sudoku sudoku.o
	gdb ./sudoku