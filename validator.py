#!/usr/bin/python3

grid = [0] * 81
grid_index = 0

def check_grid():
	for row in range(9):
		seen = [False] * 9
		for field in range(9):
			index = (row * 9) + field
			num = grid[index]
			if num != 0:
				if seen[num - 1]:
					return False
				else:
					seen[num - 1] = True
			else:
				return False

	for column in range(9):
		seen = [False] * 9
		for field in range(9):
			index = column + (field * 9)
			num = grid[index]
			if num != 0:
				if seen[num - 1]:
					return False
				else:
					seen[num - 1] = True
			else:
				return False

	for subgrid in range(9):
		seen = [False] * 9
		for field in range(9):
			grid_x_offset = subgrid % 3 * 3
			grid_y_offset = subgrid // 3 * 9 * 3
			sgrid_x_offset = field % 3
			sgrid_y_offset = field // 3 * 9
			index = grid_x_offset + grid_y_offset + sgrid_x_offset + sgrid_y_offset
			num = grid[index]
			if num != 0:
				if seen[num - 1]:
					return False
				else:
					seen[num - 1] = True
			else:
				return False

	return True

valid_cnt = 0
invalid_cnt = 0

import sys

invalid_sudokus = []
data = sys.stdin.buffer.read()
for b in data:
	c = chr(b)
	if c.isspace():
		continue

	if c == '?':
		grid[grid_index] = 0
	elif c.isdigit():
		grid[grid_index] = b - ord('0')
	grid_index += 1
	if grid_index == 81:
		valid = check_grid()
		if valid:
			valid_cnt += 1
		else:
			invalid_cnt += 1
			sudoku = f"{invalid_cnt}:\n"
			for field in range(81):
				if grid[field] == 0:
					sudoku += "?"
				else:
					sudoku += chr(grid[field] + ord('0'))
				if field % 9 == 8:
					sudoku += "\n"
			invalid_sudokus.append(sudoku)
		grid_index = 0

if invalid_cnt > 0:
	total_cnt = valid_cnt + invalid_cnt
	print(f"{invalid_cnt}/{total_cnt} sudokus are invalid!")
	for sudoku in invalid_sudokus:
		print(sudoku)
	exit(1)
else:
	print(f"All {valid_cnt} sudokus are valid")