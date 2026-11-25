# x86_64 NASM Sudoku

Sudoku solver written in x86-64 NASM assembly.
It is statically compiled and doesn't rely on the C stdlib, but does rely on Linux syscalls for I/O and is thus incompatible with other operating systems.
The produced binary is roughly 11.4KiB.

The Makefile builds and tests the executable; the same targets run in CI.

```
make build      # nasm + ld.gold -s -static -N
make test       # solve example_sudoku.txt and compare
make test_5k    # 5000 puzzles from unsolved/ through validator.py
```

`nix-shell` in this directory provides `nasm`, `binutils` and `python3`, so
`nix-shell --run 'make test'` works on a clean machine.

Each cell is a 9-bit exclusion mask: a set bit means that value is impossible,
and `popcount == 8` means the cell is determined. It then spreads exclusions with ORs.

## Performance

Against [tdoku](https://github.com/t-dillon/tdoku), both solvers asked for the
first solution only, single core, AMD Ryzen 9 5900X

![](benchmark_chart.webp)

| dataset | sudoku-asm | tdoku (full solver) | asm ÷ tdoku |
|---|---:|---:|---:|
| `puzzles0_kaggle` (easiest) | 1.389m puzzles/s | 959k puzzles/s | 1.45× |
| `puzzles6_forum_hardest_1106` (hardest) | 2232 puzzles/s | 25.0k puzzles/s | 0.09× |

The Kaggle number is 100,000 puzzles in ~72 ms; the 1106 number is 2,000 puzzles
in ~0.9 s.
