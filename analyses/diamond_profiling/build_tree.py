#!/usr/bin/env python3
"""
Rolls per-read DIAMOND taxon assignments up the NCBI taxonomy, per sample.

Each read's taxid is counted at that taxon ("direct") and added to every ancestor
up to the root ("clade"). Writes, per sample: a full taxon table (direct and clade
counts) and an indented text tree of taxa above a minimum share. Also writes one
figure comparing the samples at phylum level and the top genera.

Usage: build_tree.py --taxonomy DIR --counts-dir DIR --out DIR --samples S1 S2 ...
"""
import argparse
import os
from collections import defaultdict

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

MIN_SHARE = 0.005  # tree shows taxa with at least 0.5% of assigned reads


def load_nodes(path):
    parent, rank = {}, {}
    with open(path) as f:
        for line in f:
            p = [x.strip() for x in line.split("|")]
            parent[int(p[0])] = int(p[1])
            rank[int(p[0])] = p[2]
    return parent, rank


def load_names(path):
    names = {}
    with open(path) as f:
        for line in f:
            p = [x.strip() for x in line.split("|")]
            if p[3] == "scientific name":
                names[int(p[0])] = p[1]
    return names


def load_counts(path):
    counts = {}
    with open(path) as f:
        for line in f:
            t, n = line.split()
            counts[int(t)] = int(n)
    return counts


def rollup(counts, parent):
    clade = defaultdict(int)
    for taxid, n in counts.items():
        x = taxid
        while True:
            clade[x] += n
            if x == 1 or x not in parent or parent[x] == x:
                break
            x = parent[x]
    return clade


def write_table(path, clade, direct, names, rank):
    with open(path, "w") as f:
        f.write("taxid\tname\trank\tdirect\tclade\n")
        for t in sorted(clade, key=lambda t: -clade[t]):
            f.write(f"{t}\t{names.get(t, '')}\t{rank.get(t, '')}\t{direct.get(t, 0)}\t{clade[t]}\n")


def write_tree(path, clade, parent, names, rank, total):
    children = defaultdict(list)
    for t, p in parent.items():
        if t != p and clade.get(t, 0) > 0:
            children[p].append(t)

    with open(path, "w") as f:
        f.write(f"# root = {total:,} assigned reads; taxa shown at >= {MIN_SHARE:.1%} of assigned reads\n")

        def walk(t, depth):
            n = clade[t]
            f.write(f"{'  ' * depth}{n:>11,} {100 * n / total:6.2f}%  "
                    f"{rank.get(t, ''):<10} {names.get(t, str(t))} [{t}]\n")
            for c in sorted(children[t], key=lambda x: -clade[x]):
                if clade[c] / total >= MIN_SHARE:
                    walk(c, depth + 1)

        walk(1, 0)


def top_at_rank(clade, rank, r, k):
    items = sorted(((n, t) for t, n in clade.items() if rank.get(t) == r), reverse=True)
    return items[:k]


def make_figure(path, samples, phylum_share, genus_pool, total_pool, names):
    fig, (ax1, ax2) = plt.subplots(1, 2, figsize=(14, 6))

    phyla = sorted({p for s in samples for p in phylum_share[s]},
                   key=lambda p: -sum(phylum_share[s].get(p, 0) for s in samples))[:12]
    width = 0.8 / len(samples)
    for i, s in enumerate(samples):
        xs = [j + i * width for j in range(len(phyla))]
        ax1.bar(xs, [100 * phylum_share[s].get(p, 0) for p in phyla], width=width, label=s)
    ax1.set_xticks([j + 0.4 - width / 2 for j in range(len(phyla))])
    ax1.set_xticklabels([names.get(p, str(p)) for p in phyla], rotation=60, ha="right", fontsize=8)
    ax1.set_ylabel("% of assigned reads")
    ax1.set_title("Phylum (share of assigned reads)")
    ax1.legend(fontsize=8)

    genera = genus_pool[:20]
    labels = [names.get(t, str(t)) for _, t in genera]
    values = [100 * n / total_pool for n, _ in genera]
    ax2.barh(labels[::-1], values[::-1], color="#2a5db0")
    ax2.set_xlabel("% of assigned reads (all samples pooled)")
    ax2.set_title("Top 20 genera")
    ax2.tick_params(axis="y", labelsize=8)

    fig.tight_layout()
    fig.savefig(path, dpi=200)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--taxonomy", required=True)
    ap.add_argument("--counts-dir", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--samples", nargs="+", required=True)
    args = ap.parse_args()

    parent, rank = load_nodes(os.path.join(args.taxonomy, "nodes.dmp"))
    names = load_names(os.path.join(args.taxonomy, "names.dmp"))
    os.makedirs(args.out, exist_ok=True)

    phylum_share = {}
    pooled_clade = defaultdict(int)
    for s in args.samples:
        counts = load_counts(os.path.join(args.counts_dir, f"{s}.taxid_counts.tsv"))
        total = sum(counts.values())
        clade = rollup(counts, parent)
        write_table(os.path.join(args.out, f"{s}.taxa.tsv"), clade, counts, names, rank)
        write_tree(os.path.join(args.out, f"{s}.tree.txt"), clade, parent, names, rank, total)
        phylum_share[s] = {t: clade[t] / total for _, t in top_at_rank(clade, rank, "phylum", 10**6)}
        for t, n in clade.items():
            if rank.get(t) == "genus":
                pooled_clade[t] += n
        print(f"{s}: {total:,} assigned reads, {len(counts):,} distinct taxa")

    pooled_total = sum(sum(load_counts(os.path.join(args.counts_dir, f"{s}.taxid_counts.tsv")).values())
                       for s in args.samples)
    genus_pool = sorted(((n, t) for t, n in pooled_clade.items()), reverse=True)
    make_figure(os.path.join(args.out, "taxonomy_overview.png"), args.samples,
                phylum_share, genus_pool, pooled_total, names)
    print(f"wrote tree, taxa tables and figure to {args.out}")


if __name__ == "__main__":
    main()
