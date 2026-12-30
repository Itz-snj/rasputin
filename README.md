<h1 align="center">rasputin</h1>
<p align="center"><b>Famously hard to kill. Is your script?</b><br>
rasputin kills your command at the worst moments and shows you what it leaves behind.</p>

<img src="assets/demo.svg" width="100%" alt="rasputin kills an unsafe save script 40 times and reports that settings.json was left cut short">

This is a very common bug:

```python
with open("settings.json", "w") as f:   # the old file is gone here
    json.dump(settings, f)              # the new one is complete here
```

If the program dies between those lines, the settings are lost. It works every time you try it, so nobody notices until a laptop battery does. rasputin finds it in a few seconds, for any command in any language.

## Use it

```sh
rasputin -- python3 save.py
rasputin --in my-project -- ./deploy.sh
rasputin --check 'sqlite3 app.db "pragma integrity_check" | grep -q ok' -- ./migrate
rasputin --recover './app --repair' -- ./app
```

| Option | Meaning |
|---|---|
| `--in FOLDER` | The folder the command works in. Default: here |
| `--kills N` | How many times to kill it. Default: 40 |
| `--recover CMD` | How to recover after a kill. Default: run the command again |
| `--check CMD` | Decide with your own check instead of comparing files |

It exits with 0 if the command survived, 1 if something broke, and 2 if the test could not run, so it works in CI.

> [!WARNING]
> Your folder is safe, because every run happens in a copy. But the command really runs, about 40 times or more. Anything it does outside that folder is real: absolute paths, symlinks that lead out, network calls, databases.

## What it tells you

| Result | Meaning |
|---|---|
| `BROKEN` | A file was left empty, cut short, missing, or neither old nor new |
| `HALF DONE` | Some files are new and others are old |
| `STUCK` | No file broke, but something like a stale lock makes the next run fail |
| `AT RISK` | A file is rewritten in place, though no kill happened to land inside the write |
| `RECOVERED` | It broke, and your `--recover` command repaired it |

## How it finds the bad moment

Killing at random mostly misses, because the dangerous moment is so short. rasputin works in three steps:

1. **Learn.** It runs the command twice in copies of the folder, to learn the right result and which files change on every run.
2. **Close in.** It spreads 10 kills over the run, then keeps splitting the gaps where the folder looked different on each side. That leads it to the moments when files are being written.
3. **Recover.** After a kill that left something behind, it tries to recover, and checks the result.

Some writes are too quick to hit. For those it checks whether the file kept its inode, which means it was rewritten in place and not safely replaced.

## Get it

```sh
curl -fsSL https://blood-lang.org/install.sh | sh
blood build --release -o rasputin
./check.sh
```

Written in [Blood](https://blood-lang.org) 0.0.28 and tested on an Apple Silicon Mac. The compiler version is pinned in `package.blood`, because Blood is pre-alpha and changes quickly. Linux is untested, and Windows is not supported.

`blood test` runs the unit tests. [`check.sh`](check.sh) runs rasputin on [programs whose right answer is known](examples).

## Limits

- Surviving is good evidence, not proof.
- It tests a program being killed. It does not test power loss, where data the system had not yet written to disk can vanish too.
- It copies and reads the whole folder for every kill, so point it at something small.
- It does not test two copies of a command running at once.
- If rasputin itself is killed with `kill -9`, the command it was running may finish in its copy. The next run removes the leftovers.

## License

[MIT](LICENSE)
