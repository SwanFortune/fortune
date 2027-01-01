"""Adds up tests/run_sim.gd: python3 tests/run_sim.py [runs] [args...] — starts
one Godot per core and prints how far evenings get and what stops them."""
import collections, json, os, subprocess, sys
n = int(sys.argv[1]) if len(sys.argv) > 1 else 160; extra = sys.argv[2:]; J = os.cpu_count() or 4; G = os.environ.get("GODOT", "godot")
ps = [subprocess.Popen([G, "--headless", "--path", os.path.join(os.path.dirname(__file__), ".."), "-s", "tests/run_sim.gd", "--", str(n // J), f"seed=s{j}", *extra], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True) for j in range(J)]
R = [json.loads(l[4:]) for p in ps for l in p.communicate()[0].splitlines() if l.startswith("RUN ")]
N = len(R); done = sum(r["done"] for r in R); print(f"{N} evenings {' '.join(extra)}: {done/N:.0%} reach the last knock, {sum(r['fights'] for r in R)/N:.1f} callers sat down, deck {sum(r['deck'] for r in R)/N:.0f}, marks {sum(r['marks'] for r in R)/N:.1f}")
alive = N
for night in range(3):
    d = sum(1 for r in R if not r["done"] and r["night"] == night); print(f"  night {night+1}: {d/max(1,alive):.0%} of those who began it ended there"); alive -= d
print("  stopped by", collections.Counter(r["by"] for r in R if not r["done"]).most_common(8))
by = collections.defaultdict(list); [by[r["reader"]].append(r["done"]) for r in R]; print("  by reader", " ".join(f"{k}:{sum(v)/len(v):.0%}" for k, v in sorted(by.items(), key=lambda x: -sum(x[1]) / len(x[1]))))
m = [x for r in R for x in r["margin"]]; print(f"  readings to spare: {sum(m)/max(1,len(m)):.0%} on average, {sum(x<=.13 for x in m)/max(1,len(m)):.0%} of fights went to the last one or two")
B = collections.defaultdict(list)
for r in R:
    for i, x in enumerate(r["margin"]): B[i // 4].append(x)
print("  spare, by fours of callers:", " ".join(f"{sum(v)/len(v):.0%}" for _, v in sorted(B.items())))
